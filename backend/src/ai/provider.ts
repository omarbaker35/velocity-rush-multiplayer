import Anthropic from "@anthropic-ai/sdk";
import type { Config } from "../config.ts";

export interface ChatTurn { role: "user" | "assistant"; content: string }

export interface AiRequest {
  system: string;
  messages: ChatTurn[];
  context: string;
  signal?: AbortSignal;
}

export interface AiResult {
  text: string;
  stopReason: string | null;
  model: string;
  usage: { inputTokens: number; outputTokens: number; cacheReadTokens: number };
}

/** Errors the route maps to friendly client messages. */
export class AiError extends Error {
  kind: "refused" | "unavailable" | "busy" | "timeout" | "failed";
  constructor(kind: AiError["kind"], message: string) {
    super(message);
    this.kind = kind;
  }
}

export interface AiProvider {
  /** Streams text deltas through `onText`; resolves with the final result. */
  stream(req: AiRequest, onText: (text: string) => void): Promise<AiResult>;
}

/**
 * Claude via the official Anthropic SDK. Credentials come from the environment (ANTHROPIC_API_KEY
 * on servers); nothing secret ever reaches the game client.
 */
export class ClaudeProvider implements AiProvider {
  private client: Anthropic;
  private cfg: Config;

  constructor(cfg: Config) {
    this.cfg = cfg;
    this.client = new Anthropic({ timeout: cfg.AI_TIMEOUT_MS, maxRetries: 2 });
  }

  async stream(req: AiRequest, onText: (text: string) => void): Promise<AiResult> {
    try {
      const stream = this.client.beta.messages.stream({
        model: this.cfg.AI_MODEL,
        max_tokens: this.cfg.AI_MAX_OUTPUT_TOKENS,
        // Server-side fallback: if a safety classifier declines, the API retries on a fallback model.
        betas: ["server-side-fallback-2026-07-01"],
        fallbacks: "default",
        thinking: { type: "adaptive" },
        output_config: { effort: this.cfg.AI_EFFORT },
        system: [{ type: "text", text: req.system, cache_control: { type: "ephemeral" } }],
        messages: [
          ...req.messages.map((m) => ({ role: m.role, content: m.content })),
          // Operator-channel context after the latest user turn: keeps the cached prefix intact.
          { role: "system" as const, content: req.context },
        ],
      }, { signal: req.signal });
      stream.on("text", (delta) => onText(delta));
      const msg = await stream.finalMessage();
      if (msg.stop_reason === "refusal") {
        throw new AiError("refused", "ORBIT can't help with that one. Try asking about the game!");
      }
      const text = msg.content.filter((b) => b.type === "text").map((b) => (b as { text: string }).text).join("");
      return {
        text,
        stopReason: msg.stop_reason,
        model: msg.model,
        usage: {
          inputTokens: (msg.usage.input_tokens ?? 0) + (msg.usage.cache_creation_input_tokens ?? 0) + (msg.usage.cache_read_input_tokens ?? 0),
          outputTokens: msg.usage.output_tokens ?? 0,
          cacheReadTokens: msg.usage.cache_read_input_tokens ?? 0,
        },
      };
    } catch (err) {
      if (err instanceof AiError) throw err;
      if (err instanceof Anthropic.AuthenticationError || err instanceof Anthropic.PermissionDeniedError) {
        throw new AiError("unavailable", "ORBIT is offline right now (AI service not configured).");
      }
      if (err instanceof Anthropic.RateLimitError || err instanceof Anthropic.InternalServerError) {
        throw new AiError("busy", "ORBIT is very busy right now. Try again in a minute.");
      }
      if (err instanceof Anthropic.APIConnectionTimeoutError) {
        throw new AiError("timeout", "ORBIT took too long to answer. Try again.");
      }
      if (err instanceof Anthropic.APIUserAbortError) {
        throw new AiError("failed", "Request cancelled.");
      }
      if (err instanceof Anthropic.APIError) {
        throw new AiError("failed", "ORBIT hit a problem answering that. Try again.");
      }
      if (err instanceof Error && /credential|api key|apiKey|authentication/i.test(err.message)) {
        throw new AiError("unavailable", "ORBIT is offline right now (AI service not configured).");
      }
      throw err;
    }
  }
}
