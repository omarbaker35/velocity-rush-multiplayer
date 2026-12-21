import type { Queryable } from "../db.ts";
import { grade } from "./scoring.ts";

/** Multiplayer Elo: every pair of racers is a duel decided by finishing order. */
export function eloDeltas(placements: { userId: string; rating: number; placement: number }[], k = 32): Map<string, number> {
  const out = new Map<string, number>();
  const n = placements.length;
  if (n < 2) {
    for (const p of placements) out.set(p.userId, 0);
    return out;
  }
  const kPair = k / (n - 1);
  for (const a of placements) {
    let delta = 0;
    for (const b of placements) {
      if (a === b) continue;
      const expected = 1 / (1 + 10 ** ((b.rating - a.rating) / 400));
      const actual = a.placement < b.placement ? 1 : a.placement > b.placement ? 0 : 0.5;
      delta += kPair * (actual - expected);
    }
    out.set(a.userId, Math.round(delta));
  }
  return out;
}

export interface RaceFacts {
  online: boolean;
  finished: boolean;
  placement: number;
  players: number;
  rings: number;
  timeMs: number;
  parTimeSec: number;
  levelId: string;
}

/** Evaluates achievements after stats were updated; inserts new unlocks, returns their names. */
export async function awardAchievements(db: Queryable, userId: string, f: RaceFacts): Promise<string[]> {
  const { rows } = await db.query<{ races: number; total_rings: number }>(
    "SELECT races, total_rings FROM player_stats WHERE user_id = $1", [userId]);
  const st = rows[0] ?? { races: 0, total_rings: 0 };
  const ids: string[] = [];
  if (f.online && f.finished) ids.push("first_race");
  if (f.online && f.finished && f.placement === 1 && f.players > 1) ids.push("first_win");
  if (f.online && f.finished && f.placement === 1 && f.players >= 4) ids.push("untouchable");
  if (f.online && f.finished && f.rings >= 100) ids.push("ring_hoarder");
  if (st.races >= 25) ids.push("veteran");
  if (f.online && f.finished && grade(f.timeMs, f.parTimeSec) === "S") ids.push("speed_demon");
  if (!f.online) ids.push("time_attacker");
  if (f.finished && f.levelId === "abyss_2") ids.push("abyss_walker");
  if (st.total_rings >= 1000) ids.push("ring_millionaire");
  if (!ids.length) return [];
  const res = await db.query<{ name: string }>(
    `WITH ins AS (
       INSERT INTO user_achievements (user_id, achievement_id)
       SELECT $1, unnest($2::text[]) ON CONFLICT DO NOTHING RETURNING achievement_id)
     SELECT a.name FROM ins JOIN achievements a ON a.id = ins.achievement_id ORDER BY a.sort_order`,
    [userId, ids]);
  return res.rows.map((r) => r.name);
}
