import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { requireServer } from "../app.ts";
import { tx } from "../db.ts";
import { HttpError, forbidden, notFound } from "../lib/errors.ts";
import { CHARACTERS } from "../domain/levels.ts";
import { computeScore, levelForXp, xpFor } from "../domain/scoring.ts";
import { awardAchievements, eloDeltas } from "../domain/progression.ts";
import { implausible } from "./runs.ts";

const STATES = ["idle", "lobby", "loading", "countdown", "racing", "results"] as const;

const Heartbeat = z.object({
  serverId: z.string().regex(/^[A-Za-z0-9._:-]{1,64}$/),
  host: z.string().min(1).max(255),
  port: z.number().int().min(1).max(65535),
  state: z.enum(STATES),
  roomId: z.uuid().nullable().optional(),
  players: z.number().int().min(0).max(16),
  maxPlayers: z.number().int().min(1).max(16),
  version: z.string().max(32).optional(),
  protocol: z.number().int().optional(),
});

const ResultPlayer = z.object({
  userId: z.uuid(),
  peer: z.number().int().optional(),
  name: z.string().max(64).optional(),
  characterId: z.enum(CHARACTERS),
  placement: z.number().int().min(1).max(16),
  finished: z.boolean(),
  timeMs: z.number().int().min(0).max(3_600_000),
  rings: z.number().int().min(0).max(10_000),
  enemies: z.number().int().min(0).max(1_000),
  score: z.number().int().optional(), // ignored: recomputed here
});
const MatchResult = z.object({
  serverId: z.string().max(64),
  levelId: z.string().max(40),
  startedAt: z.number().int().min(0),
  durationMs: z.number().int().min(0).max(3_600_000),
  players: z.array(ResultPlayer).min(1).max(6),
});

type Rewards = Record<string, { xp: number; ratingDelta: number; rating: number; level: number; achievements: string[] }>;

export default async function internalRoutes(app: FastifyInstance) {
  const { db, levels } = app.deps;

  app.addHook("onRequest", async (req) => requireServer(app, req));

  /**
   * Game servers report every few seconds. The response may assign a room to an idle server (it also
   * learns rooms from the first join ticket) or tell it that its room was closed.
   */
  app.post("/servers/heartbeat", async (req) => {
    const hb = Heartbeat.parse(req.body);
    return tx(db, async (c) => {
      await c.query(
        `INSERT INTO game_servers (id, host, port, state, room_id, players, max_players, version, protocol, last_seen)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9, now())
         ON CONFLICT (id) DO UPDATE SET host = $2, port = $3, state = $4, room_id = $5, players = $6,
           max_players = $7, version = $8, protocol = $9, last_seen = now()`,
        [hb.serverId, hb.host, hb.port, hb.state, hb.roomId ?? null, hb.players, hb.maxPlayers, hb.version ?? null, hb.protocol ?? null]);
      if (hb.roomId) {
        const status = ["loading", "countdown", "racing"].includes(hb.state) ? "racing" : "open";
        const r = await c.query(
          `UPDATE rooms SET player_count = $3, status = $4, updated_at = now(), adopted_at = coalesce(adopted_at, now())
           WHERE id = $1 AND server_id = $2 AND status <> 'closed'`, [hb.roomId, hb.serverId, hb.players, status]);
        return { ok: true, roomClosed: r.rowCount === 0 };
      }
      // Idle server, no room. Rooms it adopted earlier were released (emptied / finished): close them.
      await c.query(
        `UPDATE rooms SET status = 'closed', updated_at = now()
         WHERE server_id = $1 AND status <> 'closed' AND adopted_at IS NOT NULL`, [hb.serverId]);
      // A fresh reservation nobody has joined yet is handed to the server; a stale one is closed.
      const { rows } = await c.query(
        `SELECT id, code, level_id, max_players, is_private, created_at > now() - interval '2 minutes' AS fresh
         FROM rooms WHERE server_id = $1 AND status <> 'closed' ORDER BY created_at DESC LIMIT 1`, [hb.serverId]);
      const room = rows[0];
      if (room?.fresh) {
        return { ok: true, assignment: { roomId: room.id, code: room.code, levelId: room.level_id,
          maxPlayers: room.max_players, isPrivate: room.is_private } };
      }
      if (room) await c.query("UPDATE rooms SET status = 'closed', updated_at = now() WHERE id = $1", [room.id]);
      return { ok: true };
    });
  });

  /**
   * Authoritative race results from the game server. Still sanity-checked: every racer must hold a
   * ticket for this room, placements must be a permutation, results must be physically plausible.
   * Scores are recomputed; idempotent per (room, startedAt) so server retries are safe.
   */
  app.post<{ Params: { roomId: string } }>("/matches/:roomId/result", async (req) => {
    const roomId = z.uuid().parse(req.params.roomId);
    const body = MatchResult.parse(req.body);
    const level = levels.get(body.levelId);
    if (!level) throw notFound("Unknown level.");
    const n = body.players.length;
    const placements = body.players.map((p) => p.placement).sort((a, b) => a - b);
    if (placements.some((p, i) => p !== i + 1)) throw new HttpError(422, "bad_placements", "Placements must be 1..n.");
    if (new Set(body.players.map((p) => p.userId)).size !== n) throw new HttpError(422, "duplicate_players", "Duplicate player.");
    for (const p of body.players) {
      const why = implausible(level, p);
      if (why) {
        req.log.warn({ roomId, userId: p.userId, reason: why, serverId: body.serverId }, "implausible match result rejected");
        throw new HttpError(422, "implausible_result", `Result rejected: ${why}.`);
      }
    }

    return tx(db, async (c) => {
      const room = (await c.query("SELECT id, server_id FROM rooms WHERE id = $1 FOR UPDATE", [roomId])).rows[0];
      if (!room) throw notFound("Unknown room.");
      if (room.server_id !== body.serverId) throw forbidden("This server does not host that room.");
      const members = new Set((await c.query("SELECT user_id FROM room_members WHERE room_id = $1", [roomId])).rows.map((r) => r.user_id));
      const strangers = body.players.filter((p) => !members.has(p.userId));
      if (strangers.length) throw new HttpError(422, "unknown_players", "Result contains players without a ticket for this room.");

      const existing = (await c.query("SELECT id FROM matches WHERE room_id = $1 AND started_at = $2", [roomId, body.startedAt])).rows[0];
      if (existing) return { matchId: existing.id, rewards: await rewardsFor(c, existing.id), duplicate: true };

      const match = (await c.query<{ id: string }>(
        `INSERT INTO matches (room_id, server_id, level_id, started_at, duration_ms) VALUES ($1,$2,$3,$4,$5) RETURNING id`,
        [roomId, body.serverId, level.id, body.startedAt, body.durationMs])).rows[0];
      const ratings = new Map((await c.query<{ user_id: string; rating: number }>(
        "SELECT user_id, rating FROM player_stats WHERE user_id = ANY($1::uuid[]) FOR UPDATE",
        [body.players.map((p) => p.userId)])).rows.map((r) => [r.user_id, r.rating]));
      const deltas = eloDeltas(body.players.map((p) => ({ userId: p.userId, rating: ratings.get(p.userId) ?? 1000, placement: p.placement })));

      const rewards: Rewards = {};
      for (const p of body.players) {
        const score = p.finished
          ? computeScore(p.rings, p.enemies, p.timeMs, level.parTimeSec, p.placement, n)
          : computeScore(p.rings, p.enemies, Number.MAX_SAFE_INTEGER, level.parTimeSec);
        const xp = xpFor(score, p.finished);
        const before = ratings.get(p.userId) ?? 1000;
        const delta = n > 1 ? deltas.get(p.userId) ?? 0 : 0;
        await c.query(
          `INSERT INTO match_players (match_id, user_id, character_id, placement, finished, time_ms, rings, enemies, score, xp_gained, rating_before, rating_after)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)`,
          [match.id, p.userId, p.characterId, p.placement, p.finished, p.timeMs, p.rings, p.enemies, score, xp, before, before + delta]);
        const st = (await c.query<{ xp: number; rating: number }>(
          `UPDATE player_stats SET races = races + 1, wins = wins + $2, total_rings = total_rings + $3,
             best_score = GREATEST(best_score, $4), xp = xp + $5, rating = rating + $6, updated_at = now()
           WHERE user_id = $1 RETURNING xp, rating`,
          [p.userId, p.finished && p.placement === 1 && n > 1 ? 1 : 0, p.rings, score, xp, delta])).rows[0];
        const achievements = await awardAchievements(c, p.userId, { online: true, finished: p.finished, placement: p.placement,
          players: n, rings: p.rings, timeMs: p.timeMs, parTimeSec: level.parTimeSec, levelId: level.id });
        rewards[p.userId] = { xp, ratingDelta: delta, rating: st?.rating ?? before + delta, level: levelForXp(st?.xp ?? 0), achievements };
      }
      req.log.info({ matchId: match.id, roomId, players: n, levelId: level.id }, "match recorded");
      return { matchId: match.id, rewards };
    });
  });

  async function rewardsFor(c: { query: typeof db.query }, matchId: string): Promise<Rewards> {
    const { rows } = await c.query(
      `SELECT mp.user_id, mp.xp_gained, mp.rating_before, mp.rating_after, s.xp
       FROM match_players mp JOIN player_stats s ON s.user_id = mp.user_id WHERE mp.match_id = $1`, [matchId]);
    return Object.fromEntries(rows.map((r) => [r.user_id, { xp: r.xp_gained, ratingDelta: r.rating_after - r.rating_before,
      rating: r.rating_after, level: levelForXp(r.xp), achievements: [] }]));
  }

}
