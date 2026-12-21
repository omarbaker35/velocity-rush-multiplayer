import type { Queryable } from "../db.ts";
import { tooMany } from "./errors.ts";

/**
 * Fixed-window rate limiter stored in PostgreSQL, so limits hold across every backend instance.
 * Throws a 429 HttpError (with Retry-After) once `limit` hits within `windowSec`.
 */
export async function rateLimit(db: Queryable, key: string, limit: number, windowSec: number, message = "Too many requests. Please slow down."): Promise<void> {
  const nowMs = Date.now();
  const windowStart = new Date(Math.floor(nowMs / (windowSec * 1000)) * windowSec * 1000);
  const { rows } = await db.query<{ count: number }>(
    `INSERT INTO rate_limits (key, window_start, count) VALUES ($1, $2, 1)
     ON CONFLICT (key, window_start) DO UPDATE SET count = rate_limits.count + 1
     RETURNING count`, [key, windowStart]);
  if (rows[0].count > limit) {
    const retry = (windowStart.getTime() + windowSec * 1000 - nowMs) / 1000;
    throw tooMany(message, retry);
  }
}

/** Housekeeping: drop windows older than a day. */
export async function pruneRateLimits(db: Queryable): Promise<void> {
  await db.query("DELETE FROM rate_limits WHERE window_start < now() - interval '1 day'");
}
