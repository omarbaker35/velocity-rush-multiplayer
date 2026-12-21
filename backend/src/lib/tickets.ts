import { createHmac, timingSafeEqual } from "node:crypto";

/**
 * Match join tickets, verified by the Godot game server (game/net/protocol.gd):
 *   base64url(JSON claims) + "." + base64url(HMAC-SHA256(secret, base64url(JSON claims)))
 * Claims: room, user, name, level, max, code, private, exp (unix seconds).
 */
export interface TicketClaims {
  room: string;
  user: string;
  name: string;
  level: string;
  max: number;
  code: string;
  private: boolean;
  exp: number;
}

export function signTicket(claims: TicketClaims, secret: string): string {
  // Fixed key order keeps tickets deterministic (and matches the known-answer test vector).
  const ordered = { room: claims.room, user: claims.user, name: claims.name, level: claims.level,
    max: claims.max, code: claims.code, private: claims.private, exp: claims.exp };
  const body = Buffer.from(JSON.stringify(ordered), "utf8").toString("base64url");
  return `${body}.${createHmac("sha256", secret).update(body).digest("base64url")}`;
}

export function verifyTicket(ticket: string, secret: string, nowSec = Math.floor(Date.now() / 1000)): TicketClaims | null {
  const [body, sig, ...rest] = ticket.split(".");
  if (!body || !sig || rest.length) return null;
  const expected = createHmac("sha256", secret).update(body).digest();
  const given = Buffer.from(sig, "base64url");
  if (given.length !== expected.length || !timingSafeEqual(given, expected)) return null;
  const c = JSON.parse(Buffer.from(body, "base64url").toString("utf8")) as TicketClaims;
  return c.exp >= nowSec ? c : null;
}
