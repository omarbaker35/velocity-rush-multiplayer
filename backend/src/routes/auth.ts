import type { FastifyInstance } from "fastify";
import { createHash, randomBytes, randomUUID } from "node:crypto";
import { z } from "zod";
import type { Queryable } from "../db.ts";
import { tx } from "../db.ts";
import { ipKey } from "../app.ts";
import { conflict, unauthorized, forbidden } from "../lib/errors.ts";
import { dummyHash, hashPassword, verifyPassword } from "../lib/passwords.ts";
import { signAccess } from "../lib/jwt.ts";
import { rateLimit } from "../lib/ratelimit.ts";

export const Username = z.string().regex(/^[A-Za-z0-9_]{3,20}$/, "3-20 letters, numbers or _");
export const Password = z.string().min(8, "at least 8 characters").max(128);
const Email = z.email().max(254).optional();
const Credentials = z.object({ username: Username, password: Password });
const Register = Credentials.extend({ email: Email });
const RefreshBody = z.object({ refreshToken: z.string().min(20).max(200) });

interface UserRow { id: string; display_name: string; is_guest: boolean; banned: boolean; password_hash: string | null }

const hashToken = (t: string) => createHash("sha256").update(t).digest("base64url");

/** Issues an access token plus a new refresh token (in `familyId`, or a new family). */
export async function issueSession(app: FastifyInstance, db: Queryable, user: Pick<UserRow, "id" | "display_name" | "is_guest">, familyId: string = randomUUID()) {
  const cfg = app.deps.config;
  const refreshToken = randomBytes(32).toString("base64url");
  const { rows } = await db.query<{ id: string }>(
    `INSERT INTO refresh_tokens (user_id, family_id, token_hash, expires_at)
     VALUES ($1, $2, $3, now() + make_interval(days => $4)) RETURNING id`,
    [user.id, familyId, hashToken(refreshToken), cfg.REFRESH_TOKEN_TTL_DAYS]);
  const accessToken = signAccess({ sub: user.id, name: user.display_name, guest: user.is_guest }, cfg.JWT_SECRET, cfg.ACCESS_TOKEN_TTL_SEC);
  return {
    tokenId: rows[0].id,
    body: {
      accessToken, refreshToken, expiresIn: cfg.ACCESS_TOKEN_TTL_SEC,
      user: { id: user.id, displayName: user.display_name, isGuest: user.is_guest },
    },
  };
}

export default async function authRoutes(app: FastifyInstance) {
  const db = app.deps.db;

  app.post("/register", async (req, reply) => {
    await rateLimit(db, `register:${ipKey(req)}`, 10, 3600, "Too many accounts created from this network. Try again later.");
    const body = Register.parse(req.body);
    const hash = await hashPassword(body.password);
    const session = await tx(db, async (c) => {
      const ins = await c.query<UserRow>(
        `INSERT INTO users (username, email, password_hash, display_name) VALUES ($1, $2, $3, $1)
         ON CONFLICT DO NOTHING RETURNING id, display_name, is_guest, banned, password_hash`,
        [body.username, body.email ?? null, hash]);
      if (!ins.rows.length) throw conflict("That username is taken.", "username_taken");
      await c.query("INSERT INTO player_stats (user_id) VALUES ($1)", [ins.rows[0].id]);
      return issueSession(app, c, ins.rows[0]);
    });
    req.log.info({ userId: session.body.user.id }, "user registered");
    return reply.status(201).send(session.body);
  });

  app.post("/login", async (req) => {
    const body = Credentials.parse(req.body);
    await rateLimit(db, `login-ip:${ipKey(req)}`, 30, 900, "Too many sign-in attempts. Try again in a few minutes.");
    await rateLimit(db, `login-user:${body.username.toLowerCase()}`, 10, 900, "Too many sign-in attempts for this account. Try again in a few minutes.");
    const { rows } = await db.query<UserRow>(
      "SELECT id, display_name, is_guest, banned, password_hash FROM users WHERE username_key = lower($1)", [body.username]);
    const user = rows[0];
    // Always run one scrypt verification so response time doesn't reveal whether the user exists.
    const ok = await verifyPassword(body.password, user?.password_hash ?? (await dummyHash()));
    if (!user || !ok) throw unauthorized("Invalid username or password.");
    if (user.banned) throw forbidden("This account has been suspended.");
    await db.query("UPDATE users SET last_login_at = now() WHERE id = $1", [user.id]);
    return (await issueSession(app, db, user)).body;
  });

  app.post("/guest", async (req, reply) => {
    await rateLimit(db, `guest:${ipKey(req)}`, 10, 3600, "Too many guest accounts from this network. Try again later.");
    const name = `Guest-${randomBytes(3).toString("hex").toUpperCase()}`;
    const session = await tx(db, async (c) => {
      const { rows } = await c.query<UserRow>(
        "INSERT INTO users (display_name, is_guest) VALUES ($1, true) RETURNING id, display_name, is_guest, banned, password_hash", [name]);
      await c.query("INSERT INTO player_stats (user_id) VALUES ($1)", [rows[0].id]);
      return issueSession(app, c, rows[0]);
    });
    return reply.status(201).send(session.body);
  });

  app.post("/refresh", async (req) => {
    await rateLimit(db, `refresh:${ipKey(req)}`, 60, 60);
    const { refreshToken } = RefreshBody.parse(req.body);
    const outcome = await tx(db, async (c) => {
      const { rows } = await c.query<{ id: string; user_id: string; family_id: string; revoked_at: Date | null; expired: boolean }>(
        `SELECT id, user_id, family_id, revoked_at, expires_at < now() AS expired
         FROM refresh_tokens WHERE token_hash = $1 FOR UPDATE`, [hashToken(refreshToken)]);
      const tok = rows[0];
      if (!tok) throw unauthorized("Session not recognised. Please sign in again.");
      if (tok.revoked_at) {
        // A rotated token was replayed: assume theft and kill every session of this login. Committed
        // (not thrown) so the revocation survives; the caller is rejected below.
        await c.query("UPDATE refresh_tokens SET revoked_at = now() WHERE family_id = $1 AND revoked_at IS NULL", [tok.family_id]);
        return { reused: tok.user_id } as const;
      }
      if (tok.expired) throw unauthorized("Session expired. Please sign in again.");
      const u = await c.query<UserRow>("SELECT id, display_name, is_guest, banned, password_hash FROM users WHERE id = $1", [tok.user_id]);
      if (!u.rows[0] || u.rows[0].banned) throw forbidden("This account is not available.");
      const next = await issueSession(app, c, u.rows[0], tok.family_id);
      await c.query("UPDATE refresh_tokens SET revoked_at = now(), replaced_by = $2 WHERE id = $1", [tok.id, next.tokenId]);
      return { session: next.body } as const;
    });
    if ("reused" in outcome) {
      req.log.warn({ userId: outcome.reused }, "refresh token reuse detected; family revoked");
      throw unauthorized("Session expired. Please sign in again.");
    }
    return outcome.session;
  });

  app.post("/logout", async (req) => {
    const parsed = RefreshBody.safeParse(req.body);
    if (parsed.success) {
      await db.query(
        `UPDATE refresh_tokens SET revoked_at = now() WHERE revoked_at IS NULL AND family_id =
           (SELECT family_id FROM refresh_tokens WHERE token_hash = $1)`, [hashToken(parsed.data.refreshToken)]);
    }
    return { ok: true };
  });
}
