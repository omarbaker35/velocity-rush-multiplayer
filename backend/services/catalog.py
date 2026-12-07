from backend.database.connection import Database
from backend.middleware.errors import AppError
from backend.models.records import new_id, now
from shared.contracts.errors import ContractError
from shared.contracts.validation import MAX_PLAYERS, clean_display_name, require_object


class Catalog:
    """Persistent players, games, rooms, and sessions. No sockets live here."""

    def __init__(self, db: Database) -> None:
        self.db = db

    def list_players(self) -> list[dict]:
        rows = self.db.query("SELECT id, name, created_at FROM players ORDER BY created_at")
        return [{**row, "ready": False, "host": False} for row in rows]

    def create_player(self, body: object) -> dict:
        raw = require_object(body)
        name = clean_display_name(raw.get("name", ""))
        player_id = new_id()
        token = new_id()
        created_at = now()
        self.db.execute(
            "INSERT INTO players (id, name, token, created_at) VALUES (?, ?, ?, ?)",
            (player_id, name, token, created_at),
        )
        return {"id": player_id, "name": name, "token": token, "created_at": created_at, "ready": False, "host": False}

    def get_player(self, player_id: str) -> dict:
        rows = self.db.query("SELECT id, name, created_at FROM players WHERE id = ?", (player_id,))
        if not rows:
            raise AppError("not_found", "Player not found", 404)
        return {**rows[0], "ready": False, "host": False}

    def player_for_token(self, token: str) -> dict | None:
        rows = self.db.query("SELECT id, name FROM players WHERE token = ?", (token,))
        return rows[0] if rows else None

    def list_games(self) -> list[dict]:
        return self.db.query("SELECT id, name, status, created_at FROM games ORDER BY created_at")

    def create_game(self, body: object) -> dict:
        raw = require_object(body)
        name = clean_display_name(raw.get("name", ""), "name")
        game = {"id": new_id(), "name": name, "status": "created", "created_at": now()}
        self.db.execute(
            "INSERT INTO games (id, name, status, created_at) VALUES (?, ?, ?, ?)",
            (game["id"], game["name"], game["status"], game["created_at"]),
        )
        return game

    def get_game(self, game_id: str) -> dict:
        rows = self.db.query("SELECT id, name, status, created_at FROM games WHERE id = ?", (game_id,))
        if not rows:
            raise AppError("not_found", "Game not found", 404)
        return rows[0]

    def list_rooms(self) -> list[dict]:
        return self.db.query(
            "SELECT id, name, host_player_id, status, max_players, created_at FROM rooms ORDER BY created_at"
        )

    def create_room(self, body: object) -> dict:
        raw = require_object(body)
        name = clean_display_name(raw.get("name", ""), "name")
        host_id = raw.get("host_player_id")
        if host_id:
            if not isinstance(host_id, str):
                raise ContractError("host_player_id must be a string")
            self.get_player(host_id)
        else:
            host_name = clean_display_name(raw.get("host_name", ""), "host_name")
            host = self.create_player({"name": host_name})
            host_id = host["id"]
        room = {
            "id": new_id(),
            "name": name,
            "host_player_id": host_id,
            "status": "open",
            "max_players": MAX_PLAYERS,
            "created_at": now(),
        }
        self.db.execute(
            "INSERT INTO rooms (id, name, host_player_id, status, max_players, created_at) VALUES (?, ?, ?, ?, ?, ?)",
            (room["id"], room["name"], room["host_player_id"], room["status"], room["max_players"], room["created_at"]),
        )
        return room

    def get_room(self, room_id: str) -> dict:
        rows = self.db.query(
            "SELECT id, name, host_player_id, status, max_players, created_at FROM rooms WHERE id = ?",
            (room_id,),
        )
        if not rows:
            raise AppError("not_found", "Room not found", 404)
        return rows[0]

    def list_sessions(self) -> list[dict]:
        return self.db.query("SELECT id, game_id, room_id, status, created_at FROM game_sessions ORDER BY created_at")

    def create_session(self, body: object) -> dict:
        raw = require_object(body)
        game_id = raw.get("game_id")
        room_id = raw.get("room_id")
        if not isinstance(game_id, str) or not isinstance(room_id, str):
            raise ContractError("game_id and room_id are required")
        self.get_game(game_id)
        self.get_room(room_id)
        session = {
            "id": new_id(),
            "game_id": game_id,
            "room_id": room_id,
            "status": "pending",
            "created_at": now(),
        }
        self.db.execute(
            "INSERT INTO game_sessions (id, game_id, room_id, status, created_at) VALUES (?, ?, ?, ?, ?)",
            (session["id"], session["game_id"], session["room_id"], session["status"], session["created_at"]),
        )
        return session
