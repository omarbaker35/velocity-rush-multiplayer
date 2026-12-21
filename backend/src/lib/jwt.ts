import { createHmac, timingSafeEqual } from "node:crypto";

/** Minimal HS256 JWT for short-lived access tokens (algorithm pinned; "none"/RS confusion impossible). */
export interface AccessClaims {
  sub: string;
  name: string;
  guest: boolean;
  iat: number;
  exp: number;
  typ: "access";
}

const b64url = (b: Buffer | string) => Buffer.from(b).toString("base64url");
const HEADER = b64url(JSON.stringify({ alg: "HS256", typ: "JWT" }));

export function signAccess(claims: Omit<AccessClaims, "iat" | "exp" | "typ">, secret: string, ttlSec: number, now = Date.now()): string {
  const iat = Math.floor(now / 1000);
  const payload = b64url(JSON.stringify({ ...claims, typ: "access", iat, exp: iat + ttlSec }));
  const sig = createHmac("sha256", secret).update(`${HEADER}.${payload}`).digest("base64url");
  return `${HEADER}.${payload}.${sig}`;
}

export function verifyAccess(token: string, secret: string, now = Date.now()): AccessClaims | null {
  if (token.length > 4096) return null;
  const parts = token.split(".");
  if (parts.length !== 3 || parts[0] !== HEADER) return null;
  const expected = createHmac("sha256", secret).update(`${parts[0]}.${parts[1]}`).digest();
  const given = Buffer.from(parts[2], "base64url");
  if (given.length !== expected.length || !timingSafeEqual(given, expected)) return null;
  try {
    const c = JSON.parse(Buffer.from(parts[1], "base64url").toString("utf8")) as AccessClaims;
    if (c.typ !== "access" || typeof c.sub !== "string" || typeof c.exp !== "number") return null;
    if (c.exp <= Math.floor(now / 1000)) return null;
    return c;
  } catch {
    return null;
  }
}
