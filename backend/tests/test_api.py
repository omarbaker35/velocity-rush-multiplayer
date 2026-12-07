import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from backend.database.connection import Database
from backend.src.app import create_app


class ApiTests(unittest.TestCase):
    def setUp(self):
        self.db = Database(":memory:")
        self.forwarded = []

        def agent_post(path, payload):
            self.forwarded.append((path, payload))
            return {
                "request_id": payload["request_id"],
                "message": "Jump with Space.",
                "provider": "mock",
                "tool_used": "hint:jump",
                "error": None,
            }

        self.agent_post = agent_post
        self.app = create_app(self.db, agent_post=agent_post, auth_required=False)

    def tearDown(self):
        self.db.close()

    def test_health_and_catalog(self):
        status, body = self.app("GET", "/health", None, {})
        self.assertEqual(status, 200)
        self.assertEqual(body["status"], "ok")
        status, body = self.app("GET", "/api", None, {})
        self.assertIn("GET /api/players", body["endpoints"])

    def test_player_game_room_and_session(self):
        status, body = self.app("POST", "/api/players", {"name": "  Dalia  "}, {})
        self.assertEqual(status, 201)
        player = body["player"]
        self.assertEqual(player["name"], "Dalia")
        self.assertTrue(player["token"])

        status, listed = self.app("GET", "/api/players", None, {})
        self.assertEqual(listed["players"][0]["id"], player["id"])
        status, one = self.app("GET", f"/api/players/{player['id']}", None, {})
        self.assertEqual(one["player"]["name"], "Dalia")

        status, game = self.app("POST", "/api/games", {"name": "Hill"}, {})
        self.assertEqual(status, 201)
        status, room = self.app("POST", "/api/rooms", {"name": "Hill lobby", "host_player_id": player["id"]}, {})
        self.assertEqual(room["room"]["max_players"], 4)
        status, session = self.app(
            "POST",
            "/api/sessions",
            {"game_id": game["game"]["id"], "room_id": room["room"]["id"]},
            {},
        )
        self.assertEqual(status, 201)
        self.assertEqual(session["session"]["status"], "pending")
        status, sessions = self.app("GET", "/api/sessions", None, {})
        self.assertEqual(len(sessions["sessions"]), 1)

    def test_room_can_create_its_host(self):
        status, body = self.app("POST", "/api/rooms", {"name": "Open", "host_name": "Mumin"}, {})
        self.assertEqual(status, 201)
        self.assertEqual(len(self.app("GET", "/api/players", None, {})[1]["players"]), 1)
        self.assertEqual(body["room"]["name"], "Open")

    def test_validation_and_missing_records(self):
        status, body = self.app("POST", "/api/players", {"name": "   "}, {})
        self.assertEqual(status, 400)
        self.assertEqual(body["error"]["code"], "validation_error")
        status, body = self.app("POST", "/api/players", {"name": "abcdefghijklmnopQRST"}, {})
        self.assertEqual(body["player"]["name"], "abcdefghijklmnop")
        status, body = self.app("GET", "/api/players/missing", None, {})
        self.assertEqual(status, 404)
        status, body = self.app("POST", "/api/sessions", {"game_id": "nope", "room_id": "nope"}, {})
        self.assertEqual(status, 404)

    def test_coach_is_forwarded_and_not_answered_locally(self):
        status, body = self.app(
            "POST",
            "/api/coach",
            {"request_id": "c1", "player_id": "p", "message": "How do I jump?"},
            {},
        )
        self.assertEqual(status, 200)
        self.assertEqual(self.forwarded[0][0], "/agent/process")
        self.assertEqual(body["message"], "Jump with Space.")
        status, body = self.app("POST", "/api/coach", {"message": "  "}, {})
        self.assertEqual(status, 400)

    def test_auth_can_be_required(self):
        app = create_app(self.db, agent_post=self.agent_post, auth_required=True)
        status, created = app("POST", "/api/players", {"name": "Omar"}, {})
        self.assertEqual(status, 201)
        status, blocked = app("POST", "/api/games", {"name": "Race"}, {})
        self.assertEqual(status, 401)
        status, allowed = app(
            "POST",
            "/api/games",
            {"name": "Race"},
            {"x-player-token": created["player"]["token"]},
        )
        self.assertEqual(status, 201)
        self.assertEqual(allowed["game"]["name"], "Race")


if __name__ == "__main__":
    unittest.main()
