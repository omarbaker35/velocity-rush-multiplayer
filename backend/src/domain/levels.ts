import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import path from "node:path";
import { z } from "zod";

/**
 * Level metadata exported from the Godot project (`godot --headless --path game -- --export-meta`).
 * Used for plausibility checks: ring/enemy totals and the fastest physically possible course time.
 */
const Level = z.object({
  id: z.string(),
  name: z.string(),
  order: z.number(),
  parTimeSec: z.number().positive(),
  timeLimitSec: z.number().positive(),
  minTimeMs: z.number().int().positive(),
  ringTotal: z.number().int().nonnegative(),
  enemyTotal: z.number().int().nonnegative(),
  checkpoints: z.number().int().nonnegative(),
  theme: z.string(),
  unlockAfter: z.string(),
});
export type LevelMeta = z.infer<typeof Level>;

export const CHARACTERS = ["bolt", "umbra"] as const;

const DEFAULT_FILE = path.join(path.dirname(fileURLToPath(import.meta.url)), "..", "..", "..", "shared", "levels.json");

export function loadLevels(file = DEFAULT_FILE): Map<string, LevelMeta> {
  const list = z.array(Level).parse(JSON.parse(readFileSync(file, "utf8")));
  return new Map(list.map((l) => [l.id, l]));
}
