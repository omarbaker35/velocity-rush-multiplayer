import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { ipKey } from "../app.ts";
import { notFound } from "../lib/errors.ts";
import { rateLimit } from "../lib/ratelimit.ts";

const Query = z.object({
  type: z.enum(["ranked", "time_attack"]).default("ranked"),
  limit: z.coerce.number().int().min(1).max(100).default(50),
});

export default async function leaderboardRoutes(app: FastifyInstance) {
  const db = app.deps.db;

  /**
   * ranked:      each racer's best finishing time in server-verified online races on this level.
   * time_attack: each racer's best validated solo run (client-simulated; listed separately).
   */
  app.get<{ Params: { levelId: string } }>("/:levelId", async (req, reply) => {
    await rateLimit(db, `lb:${ipKey(req)}`, 120, 60);
    const level = app.deps.levels.get(req.params.levelId);
    if (!level) throw notFound("Unknown level.");
    const q = Query.parse(req.query);
    const source = q.type === "ranked"
      ? `SELECT DISTINCT ON (mp.user_id) mp.user_id, mp.character_id, mp.time_ms, mp.score, m.created_at
         FROM match_players mp JOIN matches m ON m.id = mp.match_id
         WHERE m.level_id = $1 AND mp.finished
         ORDER BY mp.user_id, mp.time_ms, m.created_at`
      : `SELECT DISTINCT ON (r.user_id) r.user_id, r.character_id, r.time_ms, r.score, r.created_at
         FROM runs r WHERE r.level_id = $1 AND r.finished
         ORDER BY r.user_id, r.time_ms, r.created_at`;
    const { rows } = await db.query(
      `SELECT b.*, u.display_name FROM (${source}) b JOIN users u ON u.id = b.user_id
       WHERE NOT u.banned ORDER BY b.time_ms, b.created_at LIMIT $2`, [level.id, q.limit]);
    reply.header("Cache-Control", "public, max-age=15");
    return {
      levelId: level.id, type: q.type,
      entries: rows.map((r, i) => ({ rank: i + 1, userId: r.user_id, displayName: r.display_name,
        characterId: r.character_id, timeMs: r.time_ms, score: r.score })),
    };
  });
}
