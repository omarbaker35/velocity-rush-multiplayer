import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { ipKey, requireUser } from "../app.ts";
import { rateLimit } from "../lib/ratelimit.ts";
import { tx } from "../db.ts";
import { badRequest, conflict, notFound } from "../lib/errors.ts";
import { hashPassword } from "../lib/passwords.ts";
import { levelForXp } from "../domain/scoring.ts";
import { Password, Username } from "./auth.ts";

const DisplayName = z.string().trim().regex(/^[A-Za-z0-9_ \-]{3,24}$/, "3-24 letters, numbers, spaces, _ or -");

export default async function profileRoutes(app: FastifyInstance) {
  const db = app.deps.db;

  async function profile(userId: string) {
    const { rows } = await db.query(
      `SELECT u.id, u.display_name, u.is_guest, u.username, u.created_at,
              s.xp, s.rating, s.races, s.wins, s.solo_runs, s.total_rings, s.best_score
       FROM users u JOIN player_stats s ON s.user_id = u.id WHERE u.id = $1`, [userId]);
    const r = rows[0];
    if (!r) throw notFound("Profile not found.");
    return {
      id: r.id, displayName: r.display_name, isGuest: r.is_guest, username: r.username, createdAt: r.created_at,
      stats: { level: levelForXp(r.xp), xp: r.xp, rating: r.rating, races: r.races, wins: r.wins,
        soloRuns: r.solo_runs, totalRings: r.total_rings, bestScore: r.best_score },
    };
  }

  app.get("/profile/me", async (req) => profile(requireUser(app, req).sub));

  app.patch("/profile/me", async (req) => {
    const me = requireUser(app, req);
    await rateLimit(db, `rename:${me.sub}`, 10, 3600, "Too many name changes. Try again later.");
    const body = z.object({ displayName: DisplayName }).parse(req.body);
    await db.query("UPDATE users SET display_name = $2 WHERE id = $1", [me.sub, body.displayName]);
    return profile(me.sub);
  });

  /** Turns a guest into a full account, keeping all progress. */
  app.post("/profile/upgrade", async (req) => {
    const me = requireUser(app, req);
    // scrypt hashing is deliberately expensive: throttle per account and per network.
    await rateLimit(db, `upgrade-ip:${ipKey(req)}`, 10, 3600, "Too many attempts from this network. Try again later.");
    await rateLimit(db, `upgrade:${me.sub}`, 5, 3600, "Too many attempts. Try again later.");
    const body = z.object({ username: Username, password: Password, email: z.email().max(254).optional() }).parse(req.body);
    if (!me.guest) throw badRequest("This account already has a username.");
    const hash = await hashPassword(body.password);
    await tx(db, async (c) => {
      const r = await c.query(
        `UPDATE users SET username = $2, email = $3, password_hash = $4, is_guest = false, display_name = $2
         WHERE id = $1 AND is_guest AND NOT EXISTS (SELECT 1 FROM users WHERE username_key = lower($2))`,
        [me.sub, body.username, body.email ?? null, hash]);
      if (r.rowCount === 0) throw conflict("That username is taken.", "username_taken");
    });
    return profile(me.sub);
  });

  app.get("/achievements", async (req) => {
    const me = requireUser(app, req);
    const { rows } = await db.query(
      `SELECT a.id, a.name, a.description, ua.unlocked_at
       FROM achievements a LEFT JOIN user_achievements ua ON ua.achievement_id = a.id AND ua.user_id = $1
       ORDER BY a.sort_order`, [me.sub]);
    return { achievements: rows.map((r) => ({ id: r.id, name: r.name, description: r.description, unlockedAt: r.unlocked_at })) };
  });
}
