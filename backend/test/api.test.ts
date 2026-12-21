import { after, before, beforeEach, describe, test } from "node:test";
import assert from "node:assert/strict";
import type { FastifyInstance } from "fastify";
import { loadConfig } from "../src/config.ts";
import { createPool, type Db } from "../src/db.ts";
import { migrate } from "../src/migrate.ts";
import { buildApp } from "../src/app.ts";
import { loadLevels } from "../src/domain/levels.ts";
import { verifyTicket } from "../src/lib/tickets.ts";
import { AiError, type AiProvider, type AiRequest } from "../src/ai/provider.ts";

/** Deterministic stand-in for Claude so tests never make billed API calls. */
class FakeAi implements AiProvider {
  calls: AiRequest[] = [];
  mode: "ok" | "refuse" | "offline" = "ok";
  async stream(req: AiRequest, onText: (t: string) => void) {
    this.calls.push(req);
    if (this.mode === "refuse") throw new AiError("refused", "ORBIT can't help with that one.");
    if (this.mode === "offline") throw new AiError("unavailable", "ORBIT is offline right now.");
    for (const part of ["Hold **Down**, ", "tap **Jump**, ", "release to launch!"]) onText(part);
    return { text: "Hold **Down**, tap **Jump**, release to launch!", stopReason: "end_turn", model: "fake",
      usage: { inputTokens: 1200, outputTokens: 30, cacheReadTokens: 1000 } };
  }
}

const config = loadConfig({ ...process.env, APP_ENV: "test", AI_PER_MINUTE: "100", AI_DAILY_MESSAGES_GUEST: "5" });
let db: Db;
let app: FastifyInstance;
const ai = new FakeAi();
const SERVER = { "x-server-key": config.SERVER_API_KEY };

async function call(method: string, url: string, body?: unknown, token?: string, headers: Record<string, string> = {}) {
  const res = await app.inject({ method: method as "GET", url, payload: body as object,
    headers: { ...(token ? { authorization: `Bearer ${token}` } : {}), ...headers } });
  let json: any = {};
  try { json = res.json(); } catch { /* SSE / empty */ }
  return { status: res.statusCode, json, raw: res.body, headers: res.headers };
}

async function register(username: string, password = "hunter2hunter2") {
  const r = await call("POST", "/v1/auth/register", { username, password });
  assert.equal(r.status, 201, JSON.stringify(r.json));
  return r.json as { accessToken: string; refreshToken: string; user: { id: string; displayName: string } };
}

async function heartbeat(serverId: string, extra: Record<string, unknown> = {}) {
  return call("POST", "/internal/v1/servers/heartbeat", { serverId, host: "127.0.0.1", port: 7777, state: "idle",
    roomId: null, players: 0, maxPlayers: 6, version: "0.1.0", protocol: 1, ...extra }, undefined, SERVER);
}

before(async () => {
  db = createPool(config.DATABASE_URL, 4);
  await db.query("DROP SCHEMA public CASCADE; CREATE SCHEMA public;");
  await migrate(db, () => {});
  app = buildApp({ config, db, levels: loadLevels(), ai });
  await app.ready();
});

after(async () => {
  await app.close();
  await db.end();
});

beforeEach(async () => {
  await db.query(`TRUNCATE users, refresh_tokens, player_stats, user_achievements, runs, game_servers, rooms,
    room_members, matches, match_players, rate_limits, ai_usage, ai_cache CASCADE`);
  ai.calls = [];
  ai.mode = "ok";
});

describe("health", () => {
  test("liveness and readiness", async () => {
    assert.equal((await call("GET", "/healthz")).status, 200);
    const ready = await call("GET", "/readyz");
    assert.equal(ready.status, 200);
    assert.equal(ready.json.status, "ready");
    const nf = await call("GET", "/v1/nope");
    assert.equal(nf.status, 404);
    assert.equal(nf.json.error.code, "not_found");
    assert.equal(nf.headers["x-api-version"], "1");
  });
});

describe("auth", () => {
  test("register, duplicate, login, wrong password", async () => {
    const a = await register("Ava_1");
    assert.equal(a.user.displayName, "Ava_1");
    assert.equal((await call("POST", "/v1/auth/register", { username: "ava_1", password: "another-pass" })).status, 409);
    assert.equal((await call("POST", "/v1/auth/register", { username: "x", password: "short" })).status, 400);
    const ok = await call("POST", "/v1/auth/login", { username: "AVA_1", password: "hunter2hunter2" });
    assert.equal(ok.status, 200);
    const bad = await call("POST", "/v1/auth/login", { username: "Ava_1", password: "wrong-password" });
    assert.equal(bad.status, 401);
    assert.equal(bad.json.error.message, "Invalid username or password.");
    const ghost = await call("POST", "/v1/auth/login", { username: "nobody", password: "wrong-password" });
    assert.equal(ghost.json.error.message, bad.json.error.message, "no user enumeration");
  });

  test("refresh tokens rotate and reuse revokes the family", async () => {
    const a = await register("Rotor");
    const r1 = await call("POST", "/v1/auth/refresh", { refreshToken: a.refreshToken });
    assert.equal(r1.status, 200);
    assert.notEqual(r1.json.refreshToken, a.refreshToken);
    // Replaying the old token = theft signal: both old and new tokens die.
    assert.equal((await call("POST", "/v1/auth/refresh", { refreshToken: a.refreshToken })).status, 401);
    assert.equal((await call("POST", "/v1/auth/refresh", { refreshToken: r1.json.refreshToken })).status, 401);
  });

  test("logout revokes, guest accounts work, protected routes need a token", async () => {
    const a = await register("Leaver");
    await call("POST", "/v1/auth/logout", { refreshToken: a.refreshToken });
    assert.equal((await call("POST", "/v1/auth/refresh", { refreshToken: a.refreshToken })).status, 401);
    const g = await call("POST", "/v1/auth/guest", {});
    assert.equal(g.status, 201);
    assert.match(g.json.user.displayName, /^Guest-[0-9A-F]{6}$/);
    assert.equal(g.json.user.isGuest, true);
    assert.equal((await call("GET", "/v1/profile/me")).status, 401);
    assert.equal((await call("GET", "/v1/profile/me", undefined, "garbage.token.here")).status, 401);
  });

  test("login is rate limited per account", async () => {
    await register("Target");
    let last = 0;
    for (let i = 0; i < 11; i++) last = (await call("POST", "/v1/auth/login", { username: "Target", password: "nope-nope-nope" })).status;
    assert.equal(last, 429);
  });
});

describe("profile & runs", () => {
  test("profile, rename, guest upgrade, achievements list", async () => {
    const a = await register("Profiler");
    const p = await call("GET", "/v1/profile/me", undefined, a.accessToken);
    assert.equal(p.json.stats.level, 1);
    assert.equal(p.json.stats.rating, 1000);
    const renamed = await call("PATCH", "/v1/profile/me", { displayName: "Speedy Ava" }, a.accessToken);
    assert.equal(renamed.json.displayName, "Speedy Ava");
    const g = (await call("POST", "/v1/auth/guest", {})).json;
    const up = await call("POST", "/v1/profile/upgrade", { username: "NowReal", password: "long-enough-pw" }, g.accessToken);
    assert.equal(up.status, 200);
    assert.equal(up.json.isGuest, false);
    assert.equal((await call("POST", "/v1/auth/login", { username: "NowReal", password: "long-enough-pw" })).status, 200);
    const ach = await call("GET", "/v1/achievements", undefined, a.accessToken);
    assert.ok(ach.json.achievements.length >= 9);
    assert.ok(ach.json.achievements.every((x: any) => x.unlockedAt === null));
  });

  test("solo runs: score recomputed server-side, implausible runs rejected, time-attack board", async () => {
    const a = await register("Soloist");
    const run = { levelId: "shores_1", characterId: "bolt", finished: true, timeMs: 28_000, rings: 50, enemies: 2, rivals: 2 };
    const r = await call("POST", "/v1/runs", { ...run, score: 999_999 }, a.accessToken);
    assert.equal(r.status, 201, JSON.stringify(r.json));
    // 50*100 + 2*250 + (45000-28000)*100/1000 = 7200 (client-claimed score and rival placement ignored)
    assert.equal(r.json.score, 7200);
    assert.equal(r.json.verified, false);
    assert.deepEqual(r.json.achievements, ["Time Attacker"]);
    for (const bad of [{ timeMs: 1000 }, { rings: 9999 }, { enemies: 500 }, { levelId: "nope" }]) {
      const res = await call("POST", "/v1/runs", { ...run, ...bad }, a.accessToken);
      assert.ok([404, 422].includes(res.status), `${JSON.stringify(bad)} -> ${res.status}`);
    }
    const lb = await call("GET", "/v1/leaderboards/shores_1?type=time_attack&limit=10");
    assert.equal(lb.json.entries.length, 1);
    assert.equal(lb.json.entries[0].timeMs, 28_000);
    assert.equal((await call("GET", "/v1/leaderboards/shores_1?type=ranked")).json.entries.length, 0, "solo runs never reach ranked");
  });
});

describe("matchmaking & authoritative results", () => {
  test("internal endpoints require the server key", async () => {
    const r = await call("POST", "/internal/v1/servers/heartbeat", {}, undefined, { "x-server-key": "wrong" });
    assert.equal(r.status, 403);
  });

  test("no servers -> 503; create/join/quick issue valid tickets; full flow to ranked results", async () => {
    const host = await register("HostAva");
    const guest = await register("JoinerBo");
    const stranger = await register("Stranger");
    assert.equal((await call("POST", "/v1/matchmaking/rooms", { levelId: "shores_1" }, host.accessToken)).status, 503);

    await heartbeat("gs-a");
    const created = await call("POST", "/v1/matchmaking/rooms", { levelId: "abyss_1", maxPlayers: 3, isPrivate: false }, host.accessToken);
    assert.equal(created.status, 201, JSON.stringify(created.json));
    const claims = verifyTicket(created.json.ticket, config.MATCH_TICKET_SECRET)!;
    assert.equal(claims.user, host.user.id);
    assert.equal(claims.level, "abyss_1");
    assert.equal(claims.room, created.json.roomId);
    assert.equal(created.json.serverId, "gs-a");

    // The idle server is handed its allocated room.
    const hb = await heartbeat("gs-a");
    assert.equal(hb.json.assignment.roomId, created.json.roomId);

    // Server adopts the room and reports a player; it appears in the public list.
    await heartbeat("gs-a", { state: "lobby", roomId: created.json.roomId, players: 1 });
    const list = await call("GET", "/v1/matchmaking/rooms", undefined, guest.accessToken);
    assert.equal(list.json.rooms.length, 1);
    assert.equal(list.json.rooms[0].hostName, "HostAva");

    const joined = await call("POST", "/v1/matchmaking/join", { code: created.json.code.toLowerCase() }, guest.accessToken);
    assert.equal(joined.status, 200, JSON.stringify(joined.json));
    assert.equal(joined.json.roomId, created.json.roomId);
    assert.equal((await call("POST", "/v1/matchmaking/join", { code: "ZZZZZ" }, guest.accessToken)).status, 404);

    // Results: a player without a ticket is refused.
    const startedAt = 1_800_000_000;
    const base = { serverId: "gs-a", levelId: "abyss_1", startedAt, durationMs: 50_000 };
    const p1 = { userId: host.user.id, characterId: "umbra", placement: 1, finished: true, timeMs: 30_000, rings: 40, enemies: 3, score: 1 };
    const p2 = { userId: guest.user.id, characterId: "bolt", placement: 2, finished: true, timeMs: 41_000, rings: 20, enemies: 0 };
    const url = `/internal/v1/matches/${created.json.roomId}/result`;
    const sneaky = await call("POST", url, { ...base, players: [p1, { ...p2, userId: stranger.user.id }] }, undefined, SERVER);
    assert.equal(sneaky.status, 422);
    const wrongServer = await call("POST", url, { ...base, serverId: "gs-evil", players: [p1, p2] }, undefined, SERVER);
    assert.equal(wrongServer.status, 403);
    const impossible = await call("POST", url, { ...base, players: [{ ...p1, timeMs: 100 }, p2] }, undefined, SERVER);
    assert.equal(impossible.status, 422);

    const res = await call("POST", url, { ...base, players: [p1, p2] }, undefined, SERVER);
    assert.equal(res.status, 200, JSON.stringify(res.json));
    const rw = res.json.rewards;
    assert.ok(rw[host.user.id].ratingDelta > 0 && rw[guest.user.id].ratingDelta < 0);
    assert.ok(rw[host.user.id].achievements.includes("Ring Leader"));
    // Idempotent retry returns the same match without double-counting.
    const again = await call("POST", url, { ...base, players: [p1, p2] }, undefined, SERVER);
    assert.equal(again.json.matchId, res.json.matchId);
    const prof = (await call("GET", "/v1/profile/me", undefined, host.accessToken)).json;
    assert.equal(prof.stats.races, 1);
    assert.equal(prof.stats.wins, 1);
    // Score recomputed: 40*100 + 3*250 + (60000-30000)/10 + (2-1)*1000 = 8750 (server-claimed 1 ignored)
    assert.equal(prof.stats.bestScore, 8750);

    const ranked = await call("GET", "/v1/leaderboards/abyss_1?type=ranked");
    assert.deepEqual(ranked.json.entries.map((e: any) => e.displayName), ["HostAva", "JoinerBo"]);

    // Server goes idle without the room: room closes once stale; quick match makes a new one.
    await heartbeat("gs-a", { state: "lobby", roomId: created.json.roomId, players: 2 });
    await db.query("UPDATE rooms SET status = 'closed'");
    assert.equal((await heartbeat("gs-a", { state: "lobby", roomId: created.json.roomId, players: 2 })).json.roomClosed, true);
    await heartbeat("gs-a");
    const quick = await call("POST", "/v1/matchmaking/quick", { levelId: "shores_2" }, stranger.accessToken);
    assert.equal(quick.status, 200, JSON.stringify(quick.json));
    assert.equal(quick.json.levelId, "shores_2");
  });

  test("a server that released its room (emptied) is immediately allocatable again", async () => {
    const a = await register("Cycler");
    await heartbeat("gs-c");
    const first = (await call("POST", "/v1/matchmaking/rooms", { levelId: "shores_1" }, a.accessToken)).json;
    await heartbeat("gs-c", { state: "lobby", roomId: first.roomId, players: 1 });   // adopted
    await heartbeat("gs-c");                                                         // emptied → idle
    const second = await call("POST", "/v1/matchmaking/rooms", { levelId: "shores_2" }, a.accessToken);
    assert.equal(second.status, 201, JSON.stringify(second.json));
    assert.notEqual(second.json.roomId, first.roomId);
    assert.equal((await call("POST", "/v1/matchmaking/join", { code: first.code }, a.accessToken)).status, 404, "released room is closed");
    // And an un-adopted fresh reservation is still handed to the idle server.
    assert.equal((await heartbeat("gs-c")).json.assignment.roomId, second.json.roomId);
  });

  test("full rooms and started races refuse newcomers but let members back in", async () => {
    const a = await register("FullA");
    const b = await register("FullB");
    await heartbeat("gs-b");
    const room = (await call("POST", "/v1/matchmaking/rooms", { levelId: "shores_1", maxPlayers: 2 }, a.accessToken)).json;
    await heartbeat("gs-b", { state: "racing", roomId: room.roomId, players: 1 });
    assert.equal((await call("POST", "/v1/matchmaking/join", { code: room.code }, b.accessToken)).json.error.code, "race_in_progress");
    assert.equal((await call("POST", "/v1/matchmaking/join", { code: room.code }, a.accessToken)).status, 200, "reconnect allowed");
  });
});

describe("ORBIT AI", () => {
  test("streams SSE deltas, sends context as a system message, caches first questions", async () => {
    const a = await register("Chatter");
    const body = { messages: [{ role: "user", content: "How do I Charge Roll?" }], personality: "coach",
      context: { character: "bolt", level: "shores_1", playerLevel: 2, unlocked: ["shores_1"], best: { shores_1: { timeMs: 28000 } }, races: 3, language: "en" } };
    const r = await call("POST", "/v1/ai/chat", body, a.accessToken);
    assert.equal(r.status, 200);
    assert.match(String(r.headers["content-type"]), /text\/event-stream/);
    const events = r.raw.split("\n\n").filter(Boolean).map((e) => JSON.parse(e.replace(/^data: /, "")));
    assert.equal(events.filter((e) => e.type === "delta").map((e) => e.text).join(""), "Hold **Down**, tap **Jump**, release to launch!");
    assert.equal(events.at(-1).type, "done");
    assert.equal(ai.calls.length, 1);
    assert.match(ai.calls[0].system, /You are ORBIT/);
    assert.match(ai.calls[0].context, /Solar Shores Act 1 28\.00s/);
    // Same first question again: served from cache, no model call.
    const again = await call("POST", "/v1/ai/chat", body, a.accessToken);
    assert.match(again.raw, /"cached":true/);
    assert.equal(ai.calls.length, 1);
    // JSON fallback mode.
    const json = await call("POST", "/v1/ai/chat", { ...body, messages: [{ role: "user", content: "Different question" }], stream: false }, a.accessToken);
    assert.equal(json.json.reply, "Hold **Down**, tap **Jump**, release to launch!");
  });

  test("validation, refusals, offline provider and guest daily caps", async () => {
    const g = (await call("POST", "/v1/auth/guest", {})).json;
    const ask = (content: string, extra = {}) => call("POST", "/v1/ai/chat", { messages: [{ role: "user", content }], stream: false, ...extra }, g.accessToken);
    assert.equal((await call("POST", "/v1/ai/chat", { messages: [{ role: "assistant", content: "hi" }] }, g.accessToken)).status, 400);
    assert.equal((await ask("x".repeat(5000))).status, 400);
    assert.equal((await ask("hi", { context: { character: "evil", level: "x", playerLevel: 1, unlocked: [], best: {}, language: "en" } })).status, 400);
    ai.mode = "refuse";
    assert.equal((await ask("bad question")).status, 422);
    ai.mode = "offline";
    assert.equal((await ask("anyone there?")).status, 503);
    ai.mode = "ok";
    for (let i = 0; i < 5; i++) await ask(`question ${i}`);
    const capped = await ask("one more");
    assert.equal(capped.status, 429);
    assert.match(capped.json.error.message, /guests/);
    assert.ok(Number(capped.headers["retry-after"]) > 0);
  });
});

describe("metrics", () => {
  test("disabled without a token; token-protected Prometheus output when enabled", async () => {
    assert.equal((await call("GET", "/metrics")).status, 404);
    const token = "m".repeat(32);
    const metricsApp = buildApp({ config: { ...config, METRICS_TOKEN: token }, db, levels: loadLevels(), ai });
    await metricsApp.ready();
    try {
      await metricsApp.inject({ method: "GET", url: "/healthz" });
      assert.equal((await metricsApp.inject({ method: "GET", url: "/metrics", headers: { authorization: "Bearer nope" } })).statusCode, 401);
      const res = await metricsApp.inject({ method: "GET", url: "/metrics", headers: { authorization: `Bearer ${token}` } });
      assert.equal(res.statusCode, 200);
      assert.match(res.body, /ringrush_http_requests_total\{method="GET",route="\/healthz",status="200"\} 1/);
      assert.match(res.body, /ringrush_servers_live \d+/);
      assert.match(res.body, /ringrush_ai_output_tokens_today \d+/);
    } finally {
      await metricsApp.close();
    }
  });
});

describe("abuse limits", () => {
  test("guest upgrade (expensive scrypt) is throttled", async () => {
    const g = (await call("POST", "/v1/auth/guest", {})).json;
    const statuses: number[] = [];
    for (let i = 0; i < 6; i++) {
      statuses.push((await call("POST", "/v1/profile/upgrade", { username: "x", password: "short" }, g.accessToken)).status);
    }
    assert.deepEqual(statuses.slice(0, 5), [400, 400, 400, 400, 400]);
    assert.equal(statuses[5], 429);
  });

  test("per-IP flood guard sheds bursts before the database", async () => {
    const floodApp = buildApp({ config: { ...config, APP_ENV: "development" }, db, levels: loadLevels(), ai });
    await floodApp.ready();
    try {
      let last = 0;
      for (let i = 0; i < 601; i++) last = (await floodApp.inject({ method: "GET", url: "/v1/leaderboards/nope" })).statusCode;
      assert.equal(last, 429);
      assert.equal((await floodApp.inject({ method: "GET", url: "/healthz" })).statusCode, 200, "health stays reachable");
    } finally {
      await floodApp.close();
    }
  });
});
