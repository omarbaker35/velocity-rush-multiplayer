/**
 * Score rules — an exact mirror of game/core/scoring.gd. Both implementations are tested against
 * shared/scoring_vectors.json. The server always recomputes scores; client values are ignored.
 */
export const RING_POINTS = 100;
export const ENEMY_POINTS = 250;
export const TIME_POINTS_PER_SEC = 100;
export const PAR_MULTIPLIER = 1.5;
export const PLACEMENT_POINTS = 1000;

export function timeBonus(timeMs: number, parTimeSec: number): number {
  const limitMs = Math.round(parTimeSec * PAR_MULTIPLIER * 1000);
  // GDScript integer division truncates toward zero; the value is non-negative here.
  return Math.max(0, Math.trunc(((limitMs - timeMs) * TIME_POINTS_PER_SEC) / 1000));
}

export function computeScore(rings: number, enemies: number, timeMs: number, parTimeSec: number, placement = 0, players = 1): number {
  let s = rings * RING_POINTS + enemies * ENEMY_POINTS + timeBonus(timeMs, parTimeSec);
  if (placement > 0 && players > 1) s += (players - placement) * PLACEMENT_POINTS;
  return s;
}

export function grade(timeMs: number, parTimeSec: number, finished = true): string {
  if (!finished) return "-";
  const ratio = timeMs / (parTimeSec * 1000);
  if (ratio <= 0.8) return "S";
  if (ratio <= 1.0) return "A";
  if (ratio <= 1.25) return "B";
  if (ratio <= 1.6) return "C";
  return "D";
}

/** XP for a race, mirrors Scoring.xp_for in the client. */
export function xpFor(score: number, finished: boolean): number {
  return Math.trunc(score / 50) + (finished ? 100 : 10);
}

/** Player level from total XP, mirrors GameState.player_level. */
export function levelForXp(xp: number): number {
  return 1 + Math.floor(Math.sqrt(xp / 120));
}
