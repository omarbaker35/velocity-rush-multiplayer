import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { computeScore, grade, levelForXp, xpFor } from "../src/domain/scoring.ts";
import { signTicket, verifyTicket } from "../src/lib/tickets.ts";
import { signAccess, verifyAccess } from "../src/lib/jwt.ts";
import { hashPassword, verifyPassword } from "../src/lib/passwords.ts";
import { eloDeltas } from "../src/domain/progression.ts";
import { loadConfig } from "../src/config.ts";
import { createHmac } from "node:crypto";

test("scoring matches the shared fixture used by the Godot client", () => {
  const vectors = JSON.parse(readFileSync(new URL("../../shared/scoring_vectors.json", import.meta.url), "utf8"));
  for (const v of vectors) {
    assert.equal(computeScore(v.rings, v.enemies, v.timeMs, v.parTimeSec, v.placement, v.players), v.expected, JSON.stringify(v));
  }
});

test("grades, xp and levels mirror the client", () => {
  assert.equal(grade(24000, 30), "S");
  assert.equal(grade(30000, 30), "A");
  assert.equal(grade(37000, 30), "B");
  assert.equal(grade(60000, 30), "D");
  assert.equal(grade(1000, 30, false), "-");
  assert.equal(xpFor(9000, true), 280);
  assert.equal(levelForXp(0), 1);
  assert.equal(levelForXp(480), 3);
});

test("ticket HMAC matches the known-answer vector verified by the game server", () => {
  const claims = '{"room":"room-1","user":"user-1","name":"Ava","level":"shores_1","max":4,"code":"ABCD","private":false,"exp":4102444800}';
  const body = Buffer.from(claims).toString("base64url");
  assert.equal(createHmac("sha256", "known-answer-secret-123").update(body).digest("base64url"), "aEjhuHMQrAgQnnjk9RRA6FcMMQWqd-mYkQFBWI-g-qQ");
  const t = signTicket({ room: "room-1", user: "user-1", name: "Ava", level: "shores_1", max: 4, code: "ABCD", private: false, exp: 4102444800 }, "known-answer-secret-123");
  assert.equal(t, `${body}.aEjhuHMQrAgQnnjk9RRA6FcMMQWqd-mYkQFBWI-g-qQ`);
});

test("tickets reject tampering and expiry", () => {
  const secret = "s".repeat(40);
  const t = signTicket({ room: "r", user: "u", name: "n", level: "shores_1", max: 4, code: "C", private: false, exp: 2000 }, secret);
  assert.ok(verifyTicket(t, secret, 1000));
  assert.equal(verifyTicket(t, secret, 3000), null);
  assert.equal(verifyTicket(t, "x".repeat(40), 1000), null);
  const forged = Buffer.from(JSON.stringify({ room: "r", user: "admin" })).toString("base64url") + "." + t.split(".")[1];
  assert.equal(verifyTicket(forged, secret, 1000), null);
});

test("access tokens: valid, expired, tampered, wrong alg", () => {
  const secret = "k".repeat(40);
  const tok = signAccess({ sub: "u1", name: "Ava", guest: false }, secret, 60, 1_000_000);
  assert.equal(verifyAccess(tok, secret, 1_000_000)?.sub, "u1");
  assert.equal(verifyAccess(tok, secret, 1_000_000 + 61_000), null);
  assert.equal(verifyAccess(tok, "z".repeat(40), 1_000_000), null);
  const [, p, s] = tok.split(".");
  const none = Buffer.from(JSON.stringify({ alg: "none", typ: "JWT" })).toString("base64url");
  assert.equal(verifyAccess(`${none}.${p}.${s}`, secret, 1_000_000), null);
});

test("scrypt password hashing", async () => {
  const h = await hashPassword("correct horse battery");
  assert.match(h, /^scrypt\$32768\$8\$1\$/);
  assert.ok(await verifyPassword("correct horse battery", h));
  assert.ok(!(await verifyPassword("wrong password!", h)));
});

test("elo: winners gain, losers lose, zero-sum-ish", () => {
  const d = eloDeltas([
    { userId: "a", rating: 1000, placement: 1 },
    { userId: "b", rating: 1000, placement: 2 },
    { userId: "c", rating: 1000, placement: 3 },
  ]);
  assert.ok(d.get("a")! > 0 && d.get("c")! < 0);
  assert.equal(d.get("b"), 0);
  assert.equal(eloDeltas([{ userId: "solo", rating: 1000, placement: 1 }]).get("solo"), 0);
});

test("config refuses weak or shared secrets in production", () => {
  const base = { APP_ENV: "production", DATABASE_URL: "postgres://db.internal/ringrush",
    JWT_SECRET: "a".repeat(40), MATCH_TICKET_SECRET: "b".repeat(40), SERVER_API_KEY: "c".repeat(40) };
  assert.ok(loadConfig(base));
  assert.throws(() => loadConfig({ ...base, JWT_SECRET: "change-me-" + "a".repeat(40) }), /placeholder/);
  assert.throws(() => loadConfig({ ...base, SERVER_API_KEY: base.JWT_SECRET }), /must all differ/);
  assert.throws(() => loadConfig({ ...base, JWT_SECRET: "short" }), /at least 32/);
  assert.throws(() => loadConfig({ ...base, DATABASE_URL: "postgres://localhost/x" }), /localhost/);
});
