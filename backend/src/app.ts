import Fastify, { type FastifyInstance, type FastifyRequest } from "fastify";
import { randomUUID, timingSafeEqual, createHash } from "node:crypto";
import { ZodError } from "zod";
import type { Config } from "./config.ts";
import type { Db } from "./db.ts";
import type { LevelMeta } from "./domain/levels.ts";
import { HttpError, unauthorized, forbidden, tooMany } from "./lib/errors.ts";
import { verifyAccess, type AccessClaims } from "./lib/jwt.ts";
import type { AiProvider } from "./ai/provider.ts";
import { installMetrics } from "./routes/metrics.ts";
import healthRoutes from "./routes/health.ts";
import authRoutes from "./routes/auth.ts";
import profileRoutes from "./routes/profile.ts";
import leaderboardRoutes from "./routes/leaderboards.ts";
import runRoutes from "./routes/runs.ts";
import matchmakingRoutes from "./routes/matchmaking.ts";
import internalRoutes from "./routes/internal.ts";
import aiRoutes from "./routes/ai.ts";

export interface Deps {
  config: Config;
  db: Db;
  levels: Map<string, LevelMeta>;
  ai: AiProvider | null;
}

declare module "fastify" {
  interface FastifyInstance {
    deps: Deps;
  }
}

export const API_VERSION = "1";

export function buildApp(deps: Deps): FastifyInstance {
  const app = Fastify({
    trustProxy: deps.config.TRUST_PROXY,
    bodyLimit: 64 * 1024,
    genReqId: () => randomUUID(),
    logger: {
      level: deps.config.LOG_LEVEL,
      // Never log credentials, tokens or chat content.
      redact: {
        paths: ["req.headers.authorization", "req.headers['x-server-key']", "req.headers.cookie",
          "*.password", "*.refreshToken", "*.accessToken", "*.ticket", "*.messages"],
        censor: "[redacted]",
      },
      base: { service: "ring-rush-backend", env: deps.config.APP_ENV },
    },
  });
  app.decorate("deps", deps);

  app.addHook("onSend", async (_req, reply) => {
    reply.header("X-Api-Version", API_VERSION);
    reply.header("X-Content-Type-Options", "nosniff");
    reply.header("X-Frame-Options", "DENY");
    reply.header("Referrer-Policy", "no-referrer");
    reply.header("Cache-Control", reply.getHeader("Cache-Control") ?? "no-store");
    if (deps.config.isProduction) reply.header("Strict-Transport-Security", "max-age=31536000; includeSubDomains");
  });

  app.setErrorHandler((err, req, reply) => {
    if (err instanceof HttpError) {
      for (const [k, v] of Object.entries(err.headers)) reply.header(k, v);
      return reply.status(err.status).send({ error: { code: err.code, message: err.message } });
    }
    if (err instanceof ZodError) {
      const first = err.issues[0];
      const where = first?.path.join(".") || "body";
      return reply.status(400).send({ error: { code: "validation", message: `Invalid ${where}: ${first?.message ?? "bad input"}` } });
    }
    const e = err as { statusCode?: number; message?: string; code?: string };
    if (e.statusCode && e.statusCode >= 400 && e.statusCode < 500) {
      return reply.status(e.statusCode).send({ error: { code: e.code ?? "bad_request", message: e.message ?? "Bad request." } });
    }
    req.log.error({ err }, "unhandled error");
    return reply.status(500).send({ error: { code: "internal", message: "Something went wrong on our side." } });
  });

  app.setNotFoundHandler((_req, reply) => reply.status(404).send({ error: { code: "not_found", message: "No such endpoint." } }));

  app.register(healthRoutes);
  installMetrics(app);
  installFloodGuard(app, deps.config.APP_ENV === "test" ? 100_000 : 600);
  app.register(authRoutes, { prefix: "/v1/auth" });
  app.register(profileRoutes, { prefix: "/v1" });
  app.register(leaderboardRoutes, { prefix: "/v1/leaderboards" });
  app.register(runRoutes, { prefix: "/v1/runs" });
  app.register(matchmakingRoutes, { prefix: "/v1/matchmaking" });
  app.register(aiRoutes, { prefix: "/v1/ai" });
  app.register(internalRoutes, { prefix: "/internal/v1" });
  return app;
}

// ------------------------------------------------------------------ request helpers

/** Returns the authenticated player's access-token claims, or throws 401. */
export function requireUser(app: FastifyInstance, req: FastifyRequest): AccessClaims {
  const h = req.headers.authorization;
  if (!h?.startsWith("Bearer ")) throw unauthorized();
  const claims = verifyAccess(h.slice(7), app.deps.config.JWT_SECRET);
  if (!claims) throw unauthorized("Your session has expired. Please sign in again.");
  return claims;
}

/** Authenticates a dedicated game server via the shared X-Server-Key. */
export function requireServer(app: FastifyInstance, req: FastifyRequest): void {
  const given = String(req.headers["x-server-key"] ?? "");
  const a = createHash("sha256").update(given).digest();
  const b = createHash("sha256").update(app.deps.config.SERVER_API_KEY).digest();
  if (!given || !timingSafeEqual(a, b)) throw forbidden("Invalid server credentials.");
}

/** Stable, non-reversible key for IP-based rate limits (raw IPs are not stored). */
export function ipKey(req: FastifyRequest): string {
  return createHash("sha256").update(req.ip).digest("base64url").slice(0, 22);
}

/**
 * Coarse per-IP flood guard (in-memory, per process) in front of the PostgreSQL-backed per-endpoint
 * limits, so request floods are shed before they cost a DB round trip. Game servers (internal
 * routes) and health probes are exempt.
 */
function installFloodGuard(app: FastifyInstance, perMinute: number) {
  const windows = new Map<string, { start: number; count: number }>();
  const sweep = setInterval(() => {
    const cutoff = Date.now() - 60_000;
    for (const [k, w] of windows) if (w.start < cutoff) windows.delete(k);
  }, 60_000);
  sweep.unref();
  app.addHook("onClose", async () => clearInterval(sweep));
  app.addHook("onRequest", async (req) => {
    if (req.url.startsWith("/internal/") || req.url === "/healthz" || req.url === "/readyz") return;
    const key = ipKey(req);
    const now = Date.now();
    const w = windows.get(key);
    if (!w || now - w.start >= 60_000) {
      windows.set(key, { start: now, count: 1 });
      return;
    }
    if (++w.count > perMinute) throw tooMany("Too many requests. Slow down.", (60_000 - (now - w.start)) / 1000);
  });
}
