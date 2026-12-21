import { loadConfig } from "./config.ts";
import { createPool } from "./db.ts";
import { migrate } from "./migrate.ts";
import { buildApp } from "./app.ts";
import { loadLevels } from "./domain/levels.ts";
import { ClaudeProvider } from "./ai/provider.ts";
import { pruneRateLimits } from "./lib/ratelimit.ts";

const config = loadConfig();
const db = createPool(config.DATABASE_URL, config.DATABASE_POOL_MAX);
const levels = loadLevels(config.LEVELS_FILE);
const ai = config.AI_ENABLED ? new ClaudeProvider(config) : null;
const app = buildApp({ config, db, levels, ai });

if (process.env.MIGRATE_ON_START === "true") {
  await migrate(db, (m) => app.log.info(m));
}

// Housekeeping: close rooms whose game server vanished, expire caches and rate-limit windows.
const housekeeping = setInterval(async () => {
  try {
    await db.query(
      `UPDATE rooms r SET status = 'closed', updated_at = now()
       FROM game_servers gs WHERE gs.id = r.server_id AND r.status <> 'closed'
         AND gs.last_seen < now() - make_interval(secs => $1)`, [config.GAME_SERVER_STALE_SEC * 3]);
    await db.query("DELETE FROM ai_cache WHERE created_at < now() - make_interval(hours => $1)", [Math.max(1, config.AI_CACHE_TTL_HOURS)]);
    await db.query("DELETE FROM refresh_tokens WHERE expires_at < now() - interval '7 days'");
    await pruneRateLimits(db);
  } catch (err) {
    app.log.error({ err }, "housekeeping failed");
  }
}, 30_000);
housekeeping.unref();

let shuttingDown = false;
async function shutdown(signal: string) {
  if (shuttingDown) return;
  shuttingDown = true;
  app.log.info({ signal }, "shutting down");
  clearInterval(housekeeping);
  await app.close();
  await db.end();
  process.exit(0);
}
process.on("SIGTERM", () => void shutdown("SIGTERM"));
process.on("SIGINT", () => void shutdown("SIGINT"));

await app.listen({ host: config.HOST, port: config.PORT });
app.log.info({ levels: levels.size, ai: ai ? config.AI_MODEL : "disabled" }, "ring rush backend ready");
