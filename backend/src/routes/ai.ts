import type { FastifyInstance, FastifyReply } from "fastify";
import { createHash } from "node:crypto";
import { z } from "zod";
import { requireUser } from "../app.ts";
import { HttpError, tooMany, unavailable } from "../lib/errors.ts";
import { rateLimit } from "../lib/ratelimit.ts";
import { AiError, type AiResult } from "../ai/provider.ts";
import { contextMessage, systemPrompt, type Personality } from "../ai/orbit.ts";

const MAX_CHARS = 2400;

const Turn = z.object({ role: z.enum(["user", "assistant"]), content: z.string().trim().min(1).max(MAX_CHARS) });
const LevelId = z.string().regex(/^[a-z0-9_]{1,40}$/);
const Context = z.object({
  character: z.enum(["bolt", "umbra"]),
  level: LevelId,
  playerLevel: z.number().int().min(1).max(999),
  unlocked: z.array(LevelId).max(32),
  best: z.record(LevelId, z.object({ timeMs: z.number().int().min(0).max(3_600_000), score: z.number().int().min(0).max(10_000_000).optional() })),
  races: z.number().int().min(0).max(10_000_000),
  language: z.enum(["en", "es", "fr"]),
}).partial({ races: true }).transform((c) => ({ races: 0, ...c }));
const ChatBody = z.object({
  messages: z.array(Turn).min(1).max(12).refine((m) => m.at(-1)?.role === "user", "the last message must be from the user"),
  personality: z.enum(["coach", "hype", "chill"]).default("coach"),
  context: Context.optional(),
  stream: z.boolean().default(true),
});

export default async function aiRoutes(app: FastifyInstance) {
  const { db, config, levels } = app.deps;
  const levelList = [...levels.values()];

  /**
   * ORBIT chat. Server-side controls: auth, per-minute rate limit, daily message cap and token budget
   * (separate for guests), input size limits, a response cache for first questions, a hard output
   * token cap, timeouts, and no logging of chat content.
   */
  app.post("/chat", async (req, reply) => {
    const me = requireUser(app, req);
    const body = ChatBody.parse(req.body);
    if (!config.AI_ENABLED || !app.deps.ai) throw unavailable("ORBIT is offline right now.", "ai_disabled");
    await rateLimit(db, `ai:${me.sub}`, config.AI_PER_MINUTE, 60, "You're messaging ORBIT too fast — wait a few seconds.");

    const usage = (await db.query<{ requests: number; tokens: number }>(
      `SELECT requests, input_tokens + output_tokens AS tokens FROM ai_usage WHERE user_id = $1 AND day = current_date`,
      [me.sub])).rows[0] ?? { requests: 0, tokens: 0 };
    const msgCap = me.guest ? config.AI_DAILY_MESSAGES_GUEST : config.AI_DAILY_MESSAGES_USER;
    const tokenCap = me.guest ? config.AI_DAILY_TOKENS_GUEST : config.AI_DAILY_TOKENS_USER;
    if (usage.requests >= msgCap || usage.tokens >= tokenCap) {
      throw tooMany(me.guest
        ? "ORBIT's daily chat limit for guests is used up. Create an account for more, or come back tomorrow."
        : "You've reached today's ORBIT chat limit. It resets at midnight UTC.", secondsToMidnightUtc());
    }
    const remaining = Math.max(0, msgCap - usage.requests - 1);

    // Cache only context-light, single-question conversations (suggestion chips, FAQs).
    const question = body.messages.at(-1)!.content;
    const cacheKey = body.messages.length === 1 && config.AI_CACHE_TTL_HOURS > 0
      ? createHash("sha256").update(JSON.stringify([config.AI_MODEL, body.personality, body.context?.language ?? "en",
          body.context?.character ?? "", question.toLowerCase().replace(/\s+/g, " ")])).digest("hex")
      : null;
    if (cacheKey) {
      const hit = (await db.query<{ reply: string }>(
        `UPDATE ai_cache SET hits = hits + 1 WHERE key = $1 AND created_at > now() - make_interval(hours => $2) RETURNING reply`,
        [cacheKey, config.AI_CACHE_TTL_HOURS])).rows[0];
      if (hit) {
        await recordUsage(me.sub, 0, 0, true);
        const meta = { cached: true, remaining };
        if (!body.stream) return { reply: hit.reply, ...meta };
        startSse(reply);
        for (const chunk of hit.reply.match(/[\s\S]{1,48}/g) ?? []) sse(reply, { type: "delta", text: chunk });
        sse(reply, { type: "done", ...meta });
        reply.raw.end();
        return reply;
      }
    }

    const abort = new AbortController();
    req.raw.on("close", () => { if (!reply.raw.writableEnded) abort.abort(); });
    const aiReq = {
      system: systemPrompt(body.personality as Personality, levelList),
      messages: body.messages,
      context: contextMessage(body.context, levels),
      signal: abort.signal,
    };

    if (!body.stream) {
      const result = await run(() => app.deps.ai!.stream(aiReq, () => {}));
      await finish(result);
      return { reply: result.text, cached: false, remaining, truncated: result.stopReason === "max_tokens" };
    }

    startSse(reply);
    try {
      const result = await app.deps.ai.stream(aiReq, (text) => sse(reply, { type: "delta", text }));
      await finish(result);
      sse(reply, { type: "done", cached: false, remaining, truncated: result.stopReason === "max_tokens" });
    } catch (err) {
      const e = toAiError(err);
      if (e.kind !== "failed" || !abort.signal.aborted) req.log.warn({ kind: e.kind, userId: me.sub }, "orbit request failed");
      sse(reply, { type: "error", code: e.kind, message: e.message });
    }
    reply.raw.end();
    return reply;

    async function finish(result: AiResult) {
      await recordUsage(me.sub, result.usage.inputTokens, result.usage.outputTokens, false);
      req.log.info({ userId: me.sub, model: result.model, in: result.usage.inputTokens, out: result.usage.outputTokens,
        cacheRead: result.usage.cacheReadTokens, stop: result.stopReason }, "orbit reply");
      if (cacheKey && result.stopReason === "end_turn" && result.text.length > 0) {
        await db.query(
          `INSERT INTO ai_cache (key, reply) VALUES ($1, $2) ON CONFLICT (key) DO UPDATE SET reply = $2, created_at = now(), hits = 0`,
          [cacheKey, result.text]);
      }
    }
  });

  async function recordUsage(userId: string, input: number, output: number, cacheHit: boolean) {
    await db.query(
      `INSERT INTO ai_usage (user_id, day, requests, input_tokens, output_tokens, cache_hits)
       VALUES ($1, current_date, 1, $2, $3, $4)
       ON CONFLICT (user_id, day) DO UPDATE SET requests = ai_usage.requests + 1,
         input_tokens = ai_usage.input_tokens + $2, output_tokens = ai_usage.output_tokens + $3,
         cache_hits = ai_usage.cache_hits + $4`, [userId, input, output, cacheHit ? 1 : 0]);
  }
}

async function run(fn: () => Promise<AiResult>): Promise<AiResult> {
  try {
    return await fn();
  } catch (err) {
    const e = toAiError(err);
    const status = e.kind === "unavailable" || e.kind === "busy" ? 503 : e.kind === "timeout" ? 504 : e.kind === "refused" ? 422 : 502;
    throw new HttpError(status, e.kind, e.message);
  }
}

function toAiError(err: unknown): AiError {
  return err instanceof AiError ? err : new AiError("failed", "ORBIT hit a problem answering that. Try again.");
}

function startSse(reply: FastifyReply) {
  reply.hijack();
  reply.raw.writeHead(200, {
    "Content-Type": "text/event-stream; charset=utf-8",
    "Cache-Control": "no-store",
    "X-Accel-Buffering": "no",
    "X-Api-Version": "1",
    "X-Content-Type-Options": "nosniff",
    Connection: "keep-alive",
  });
}

function sse(reply: FastifyReply, payload: Record<string, unknown>) {
  if (!reply.raw.writableEnded) reply.raw.write(`data: ${JSON.stringify(payload)}\n\n`);
}

function secondsToMidnightUtc(): number {
  const now = new Date();
  const next = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + 1);
  return (next - now.getTime()) / 1000;
}
