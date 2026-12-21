import type { FastifyInstance } from "fastify";
import { createHash, timingSafeEqual } from "node:crypto";
import { notFound, unauthorized } from "../lib/errors.ts";

/**
 * Prometheus text-format metrics. Disabled (404) unless METRICS_TOKEN is set; scrapers send
 * `Authorization: Bearer <METRICS_TOKEN>`. Request counters are per-process; gauges come from the DB.
 */
const BUCKETS = [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10];

/** Installed on the root instance (not via register) so the onResponse hook sees every route. */
export function installMetrics(app: FastifyInstance) {
  const { db, config } = app.deps;
  const requests = new Map<string, number>();
  const hist = new Map<string, { buckets: number[]; sum: number; count: number }>();

  app.addHook("onResponse", async (req, reply) => {
    const route = req.routeOptions.url ?? "unmatched";
    if (route === "/metrics") return;
    const key = `method="${req.method}",route="${route}",status="${reply.statusCode}"`;
    requests.set(key, (requests.get(key) ?? 0) + 1);
    const secs = reply.elapsedTime / 1000;
    const hk = `route="${route}"`;
    const h = hist.get(hk) ?? { buckets: BUCKETS.map(() => 0), sum: 0, count: 0 };
    BUCKETS.forEach((b, i) => { if (secs <= b) h.buckets[i]++; });
    h.sum += secs;
    h.count++;
    hist.set(hk, h);
  });

  app.get("/metrics", async (req, reply) => {
    if (!config.METRICS_TOKEN) throw notFound();
    const given = createHash("sha256").update(String(req.headers.authorization ?? "").replace(/^Bearer /, "")).digest();
    const want = createHash("sha256").update(config.METRICS_TOKEN).digest();
    if (!timingSafeEqual(given, want)) throw unauthorized("Bad metrics token.");

    const g = (await db.query(`SELECT
        (SELECT count(*) FROM game_servers WHERE last_seen > now() - make_interval(secs => $1)) AS servers_live,
        (SELECT count(*) FROM rooms WHERE status = 'open') AS rooms_open,
        (SELECT count(*) FROM rooms WHERE status = 'racing') AS rooms_racing,
        (SELECT coalesce(sum(players), 0) FROM game_servers WHERE last_seen > now() - make_interval(secs => $1)) AS players_online,
        (SELECT count(*) FROM matches WHERE created_at > now() - interval '1 hour') AS matches_last_hour,
        (SELECT count(*) FROM users) AS users_total,
        (SELECT coalesce(sum(requests), 0) FROM ai_usage WHERE day = current_date) AS ai_requests_today,
        (SELECT coalesce(sum(input_tokens), 0) FROM ai_usage WHERE day = current_date) AS ai_input_tokens_today,
        (SELECT coalesce(sum(output_tokens), 0) FROM ai_usage WHERE day = current_date) AS ai_output_tokens_today,
        (SELECT coalesce(sum(cache_hits), 0) FROM ai_usage WHERE day = current_date) AS ai_cache_hits_today`,
      [config.GAME_SERVER_STALE_SEC])).rows[0];

    const lines: string[] = [
      "# HELP ringrush_http_requests_total HTTP requests by route and status.",
      "# TYPE ringrush_http_requests_total counter",
      ...[...requests].map(([k, v]) => `ringrush_http_requests_total{${k}} ${v}`),
      "# HELP ringrush_http_request_duration_seconds Request latency.",
      "# TYPE ringrush_http_request_duration_seconds histogram",
    ];
    for (const [k, h] of hist) {
      BUCKETS.forEach((b, i) => lines.push(`ringrush_http_request_duration_seconds_bucket{${k},le="${b}"} ${h.buckets[i]}`));
      lines.push(`ringrush_http_request_duration_seconds_bucket{${k},le="+Inf"} ${h.count}`);
      lines.push(`ringrush_http_request_duration_seconds_sum{${k}} ${h.sum.toFixed(6)}`);
      lines.push(`ringrush_http_request_duration_seconds_count{${k}} ${h.count}`);
    }
    for (const [name, value] of Object.entries(g)) {
      lines.push(`# TYPE ringrush_${name} gauge`, `ringrush_${name} ${Number(value)}`);
    }
    lines.push("# TYPE ringrush_db_pool_waiting gauge", `ringrush_db_pool_waiting ${db.waitingCount}`);
    lines.push("# TYPE ringrush_process_resident_memory_bytes gauge", `ringrush_process_resident_memory_bytes ${process.memoryUsage().rss}`);
    reply.header("Content-Type", "text/plain; version=0.0.4").header("Cache-Control", "no-store");
    return lines.join("\n") + "\n";
  });
}
