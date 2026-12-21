import type { FastifyInstance } from "fastify";
import { randomInt } from "node:crypto";
import { z } from "zod";
import type { PoolClient } from "pg";
import { requireUser } from "../app.ts";
import { tx } from "../db.ts";
import { conflict, notFound, unavailable } from "../lib/errors.ts";
import { rateLimit } from "../lib/ratelimit.ts";
import { signTicket } from "../lib/tickets.ts";
import type { AccessClaims } from "../lib/jwt.ts";

const CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; // no 0/O/1/I
const randomCode = () => Array.from({ length: 5 }, () => CODE_ALPHABET[randomInt(CODE_ALPHABET.length)]).join("");

const CreateBody = z.object({
  levelId: z.string().max(40),
  maxPlayers: z.number().int().min(2).max(6).default(4),
  isPrivate: z.boolean().default(false),
});
const JoinBody = z.object({ code: z.string().trim().toUpperCase().regex(/^[A-Z0-9]{4,6}$/, "4-6 letters or digits") });
const QuickBody = z.object({ levelId: z.string().max(40).optional() });

interface RoomRow {
  id: string; code: string; level_id: string; max_players: number; is_private: boolean;
  status: string; player_count: number; server_id: string | null; host: string; port: number;
}

export default async function matchmakingRoutes(app: FastifyInstance) {
  const { db, config, levels } = app.deps;
  const stale = config.GAME_SERVER_STALE_SEC;

  /** Signs a join ticket for `room` and records the user as a member (results may only credit members). */
  async function admit(c: PoolClient, me: AccessClaims, room: RoomRow) {
    await c.query("INSERT INTO room_members (room_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING", [room.id, me.sub]);
    const ticket = signTicket({
      room: room.id, user: me.sub, name: me.name, level: room.level_id, max: room.max_players,
      code: room.code, private: room.is_private, exp: Math.floor(Date.now() / 1000) + config.TICKET_TTL_SEC,
    }, config.MATCH_TICKET_SECRET);
    return { roomId: room.id, code: room.code, levelId: room.level_id, maxPlayers: room.max_players, isPrivate: room.is_private,
      serverId: room.server_id, host: room.host, port: room.port, ticket, expiresIn: config.TICKET_TTL_SEC };
  }

  /** Reserves an idle, live game server and creates a room on it. */
  async function createRoom(c: PoolClient, me: AccessClaims, levelId: string, maxPlayers: number, isPrivate: boolean): Promise<RoomRow> {
    const srv = await c.query<{ id: string; host: string; port: number }>(
      `SELECT gs.id, gs.host, gs.port FROM game_servers gs
       WHERE gs.state = 'idle' AND gs.room_id IS NULL AND gs.last_seen > now() - make_interval(secs => $1)
         AND NOT EXISTS (SELECT 1 FROM rooms r WHERE r.server_id = gs.id AND r.status <> 'closed')
       ORDER BY gs.last_seen DESC LIMIT 1 FOR UPDATE OF gs SKIP LOCKED`, [stale]);
    const server = srv.rows[0];
    if (!server) throw unavailable("All race servers are busy right now. Please try again in a moment.", "no_servers");
    for (let attempt = 0; attempt < 5; attempt++) {
      await c.query("SAVEPOINT code_try");
      try {
        const { rows } = await c.query<RoomRow>(
          `INSERT INTO rooms (code, level_id, max_players, is_private, host_user, server_id)
           VALUES ($1, $2, $3, $4, $5, $6)
           RETURNING id, code, level_id, max_players, is_private, status, player_count, server_id`,
          [randomCode(), levelId, maxPlayers, isPrivate, me.sub, server.id]);
        await c.query("RELEASE SAVEPOINT code_try");
        return { ...rows[0], host: server.host, port: server.port };
      } catch (err) {
        await c.query("ROLLBACK TO SAVEPOINT code_try");
        if ((err as { code?: string }).code !== "23505") throw err; // retry only on code collision
      }
    }
    throw unavailable("Couldn't allocate a room code. Please try again.");
  }

  const ROOM_SELECT = `SELECT r.id, r.code, r.level_id, r.max_players, r.is_private, r.status, r.player_count, r.server_id,
                              gs.host, gs.port
                       FROM rooms r JOIN game_servers gs ON gs.id = r.server_id`;

  app.post("/rooms", async (req, reply) => {
    const me = requireUser(app, req);
    await rateLimit(db, `mm:${me.sub}`, 12, 60, "Slow down — too many matchmaking requests.");
    const body = CreateBody.parse(req.body);
    if (!levels.has(body.levelId)) throw notFound("Unknown level.");
    const out = await tx(db, async (c) => admit(c, me, await createRoom(c, me, body.levelId, body.maxPlayers, body.isPrivate)));
    req.log.info({ roomId: out.roomId, serverId: out.serverId }, "room created");
    return reply.status(201).send(out);
  });

  app.get("/rooms", async (req) => {
    const me = requireUser(app, req);
    await rateLimit(db, `rooms-list:${me.sub}`, 60, 60, "Slow down — refreshing too fast.");
    const { rows } = await db.query(
      `SELECT r.code, r.level_id, r.max_players, r.player_count, u.display_name AS host_name
       FROM rooms r JOIN game_servers gs ON gs.id = r.server_id LEFT JOIN users u ON u.id = r.host_user
       WHERE r.status = 'open' AND NOT r.is_private AND r.player_count < r.max_players
         AND gs.last_seen > now() - make_interval(secs => $1)
       ORDER BY r.player_count DESC, r.created_at LIMIT 50`, [stale]);
    return { rooms: rows.map((r) => ({ code: r.code, levelId: r.level_id, maxPlayers: r.max_players,
      players: r.player_count, hostName: r.host_name ?? "Room" })) };
  });

  app.post("/join", async (req) => {
    const me = requireUser(app, req);
    await rateLimit(db, `mm:${me.sub}`, 12, 60, "Slow down — too many matchmaking requests.");
    const { code } = JoinBody.parse(req.body);
    return tx(db, async (c) => {
      const { rows } = await c.query<RoomRow & { member: boolean }>(
        `${ROOM_SELECT.replace("SELECT", "SELECT EXISTS (SELECT 1 FROM room_members m WHERE m.room_id = r.id AND m.user_id = $3) AS member,")}
         WHERE r.code = $1 AND r.status <> 'closed' AND gs.last_seen > now() - make_interval(secs => $2)
         FOR UPDATE OF r`, [code, stale, me.sub]);
      const room = rows[0];
      if (!room) throw notFound("No open room with that code.");
      // Members may always rejoin (reconnects); newcomers only while the room is open and not full.
      if (!room.member) {
        if (room.status !== "open") throw conflict("That race has already started.", "race_in_progress");
        if (room.player_count >= room.max_players) throw conflict("That room is full.", "room_full");
      }
      return admit(c, me, room);
    });
  });

  app.post("/quick", async (req) => {
    const me = requireUser(app, req);
    await rateLimit(db, `mm:${me.sub}`, 12, 60, "Slow down — too many matchmaking requests.");
    const body = QuickBody.parse(req.body ?? {});
    const levelId = body.levelId && levels.has(body.levelId) ? body.levelId : "shores_1";
    return tx(db, async (c) => {
      const { rows } = await c.query<RoomRow>(
        `${ROOM_SELECT}
         WHERE r.status = 'open' AND NOT r.is_private AND r.player_count < r.max_players
           AND gs.last_seen > now() - make_interval(secs => $1)
         ORDER BY (r.level_id = $2) DESC, r.player_count DESC, r.created_at
         LIMIT 1 FOR UPDATE OF r SKIP LOCKED`, [stale, levelId]);
      const room = rows[0] ?? (await createRoom(c, me, levelId, 4, false));
      return admit(c, me, room);
    });
  });
}
