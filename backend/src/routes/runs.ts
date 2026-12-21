import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { requireUser } from "../app.ts";
import { tx } from "../db.ts";
import { HttpError, notFound } from "../lib/errors.ts";
import { rateLimit } from "../lib/ratelimit.ts";
import { CHARACTERS, type LevelMeta } from "../domain/levels.ts";
import { computeScore, grade, xpFor } from "../domain/scoring.ts";
import { awardAchievements } from "../domain/progression.ts";

const RunBody = z.object({
  levelId: z.string().max(40),
  characterId: z.enum(CHARACTERS),
  finished: z.boolean(),
  timeMs: z.number().int().min(0).max(3_600_000),
  rings: z.number().int().min(0).max(10_000),
  enemies: z.number().int().min(0).max(1_000),
  rivals: z.number().int().min(0).max(5).optional(),
  clientVersion: z.string().max(32).optional(),
});
export type RunInput = z.infer<typeof RunBody>;

/** Returns why a result is physically impossible on this level, or null if plausible. */
export function implausible(level: LevelMeta, r: { finished: boolean; timeMs: number; rings: number; enemies: number }): string | null {
  if (r.rings > level.ringTotal) return "more rings than exist on the level";
  if (r.enemies > level.enemyTotal) return "more enemies than exist on the level";
  if (r.finished && r.timeMs < level.minTimeMs) return "faster than the course can be physically completed";
  if (r.timeMs > level.timeLimitSec * 1000 + 5000) return "longer than the level time limit";
  return null;
}

export default async function runRoutes(app: FastifyInstance) {
  const db = app.deps.db;

  /**
   * Solo runs are simulated on the player's machine, so they are NEVER trusted: the server
   * re-validates plausibility, recomputes the score itself (ignoring CPU-rival placement), stores
   * them as unverified and keeps them off the ranked board. Solo XP is halved and rate limited.
   */
  app.post("/", async (req, reply) => {
    const me = requireUser(app, req);
    await rateLimit(db, `runs:${me.sub}`, 30, 3600, "You've submitted a lot of runs — take a breather and try again later.");
    const run = RunBody.parse(req.body);
    const level = app.deps.levels.get(run.levelId);
    if (!level) throw notFound("Unknown level.");
    const why = implausible(level, run);
    if (why) {
      req.log.warn({ userId: me.sub, levelId: level.id, reason: why }, "implausible solo run rejected");
      throw new HttpError(422, "implausible_run", "This run failed validation and was not recorded.");
    }
    const score = computeScore(run.rings, run.enemies, run.finished ? run.timeMs : level.parTimeSec * 1500, level.parTimeSec);
    const xp = Math.trunc(xpFor(score, run.finished) / 2);
    const result = await tx(db, async (c) => {
      const ins = await c.query<{ id: string }>(
        `INSERT INTO runs (user_id, level_id, character_id, finished, time_ms, rings, enemies, score, verified, client_version)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,false,$9) RETURNING id`,
        [me.sub, level.id, run.characterId, run.finished, run.timeMs, run.rings, run.enemies, score, run.clientVersion ?? null]);
      await c.query(
        `UPDATE player_stats SET solo_runs = solo_runs + 1, total_rings = total_rings + $2, xp = xp + $3, updated_at = now()
         WHERE user_id = $1`, [me.sub, run.rings, xp]);
      const achievements = await awardAchievements(c, me.sub, { online: false, finished: run.finished, placement: 0, players: 1,
        rings: run.rings, timeMs: run.timeMs, parTimeSec: level.parTimeSec, levelId: level.id });
      return { runId: ins.rows[0].id, achievements };
    });
    return reply.status(201).send({ ...result, score, xp, grade: grade(run.timeMs, level.parTimeSec, run.finished), verified: false });
  });
}
