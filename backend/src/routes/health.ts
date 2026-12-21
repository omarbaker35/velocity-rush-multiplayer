import type { FastifyInstance } from "fastify";
import { latestMigration } from "../migrate.ts";

export default async function healthRoutes(app: FastifyInstance) {
  // Liveness: the process is up and serving.
  app.get("/healthz", async () => ({ status: "ok", apiVersion: 1 }));

  // Readiness: database reachable and schema at the version this build expects.
  app.get("/readyz", async (_req, reply) => {
    try {
      const want = await latestMigration();
      const { rows } = await app.deps.db.query<{ version: string }>("SELECT max(version) AS version FROM schema_migrations");
      if (rows[0]?.version !== want) {
        return reply.status(503).send({ status: "migrations_pending", have: rows[0]?.version ?? null, want });
      }
      return { status: "ready", schema: want, ai: aiStatus(app.deps.ai !== null) };
    } catch {
      return reply.status(503).send({ status: "database_unavailable" });
    }
  });
}

/**
 * "enabled" when an API key/token is in the environment; "enabled_profile" when relying on the SDK's
 * other credential sources (e.g. an `ant auth login` profile on a dev machine), which can't be
 * verified without a billed call; "disabled" otherwise. Never reveals the credential itself.
 */
function aiStatus(enabled: boolean): string {
  if (!enabled) return "disabled";
  return process.env.ANTHROPIC_API_KEY || process.env.ANTHROPIC_AUTH_TOKEN ? "enabled" : "enabled_profile";
}
