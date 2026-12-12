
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

        self.app = create_app(
            self.db,
            agent_post=agent_post,
            auth_required=False
        )

    def tearDown(self):
        self.db.close()

    # ==========================================
    # Existing API Tests
    # ==========================================

    def test_health_and_catalog(self):
        status, body = self.app(
            "GET", "/health", None, {}
        )

        self.assertEqual(status, 200)
        self.assertEqual(body["status"], "ok")

        status, body = self.app(
            "GET", "/api", None, {}
        )

        self.assertIn(
            "GET /api/players",
            body["endpoints"]
        )

    def test_player_game_room_and_session(self):
        status, body = self.app(
            "POST",
            "/api/players",
            {"name": "  Dalia  "},
            {}
        )

        self.assertEqual(status, 201)

        player = body["player"]

        self.assertEqual(player["name"], "Dalia")
        self.assertTrue(player["token"])

        status, listed = self.app(
            "GET", "/api/players", None, {}
        )

        self.assertEqual(
            listed["players"][0]["id"],
            player["id"]
        )

        status, one = self.app(
            "GET",
            f"/api/players/{player['id']}",
            None,
            {}
        )

        self.assertEqual(
            one["player"]["name"],
            "Dalia"
        )

        status, game = self.app(
            "POST",
            "/api/games",
            {"name": "Hill"},
            {}
        )

        self.assertEqual(status, 201)

        status, room = self.app(
            "POST",
            "/api/rooms",
            {
                "name": "Hill lobby",
                "host_player_id": player["id"]
            },
            {}
        )

        self.assertEqual(
            room["room"]["max_players"],
            4
        )

        status, session = self.app(
            "POST",
            "/api/sessions",
            {
                "game_id": game["game"]["id"],
                "room_id": room["room"]["id"]
            },
            {},
        )

        self.assertEqual(status, 201)

        self.assertEqual(
            session["session"]["status"],
            "pending"
        )

        status, sessions = self.app(
            "GET", "/api/sessions", None, {}
        )

        self.assertEqual(
            len(sessions["sessions"]), 1
        )

    def test_room_can_create_its_host(self):
        status, body = self.app(
            "POST",
            "/api/rooms",
            {
                "name": "Open",
                "host_name": "Mumin"
            },
            {}
        )

        self.assertEqual(status, 201)

        self.assertEqual(
            len(
                self.app(
                    "GET",
                    "/api/players",
                    None,
                    {}
                )[1]["players"]
            ),
            1
        )

        self.assertEqual(
            body["room"]["name"],
            "Open"
        )

    def test_validation_and_missing_records(self):
        status, body = self.app(
            "POST",
            "/api/players",
            {"name": "   "},
            {}
        )

        self.assertEqual(status, 400)

        self.assertEqual(
            body["error"]["code"],
            "validation_error"
        )

        status, body = self.app(
            "POST",
            "/api/players",
            {"name": "abcdefghijklmnopQRST"},
            {}
        )

        self.assertEqual(
            body["player"]["name"],
            "abcdefghijklmnop"
        )

        status, body = self.app(
            "GET",
            "/api/players/missing",
            None,
            {}
        )

        self.assertEqual(status, 404)

        status, body = self.app(
            "POST",
            "/api/sessions",
            {
                "game_id": "nope",
                "room_id": "nope"
            },
            {}
        )

        self.assertEqual(status, 404)

    def test_coach_is_forwarded_and_not_answered_locally(self):
        status, body = self.app(
            "POST",
            "/api/coach",
            {
                "request_id": "c1",
                "player_id": "p",
                "message": "How do I jump?"
            },
            {},
        )

        self.assertEqual(status, 200)

        self.assertEqual(
            self.forwarded[0][0],
            "/agent/process"
        )

        self.assertEqual(
            body["message"],
            "Jump with Space."
        )

        status, body = self.app(
            "POST",
            "/api/coach",
            {"message": "  "},
            {}
        )

        self.assertEqual(status, 400)

    def test_auth_can_be_required(self):
        app = create_app(
            self.db,
            agent_post=self.agent_post,
            auth_required=True
        )

        status, created = app(
            "POST",
            "/api/players",
            {"name": "Omar"},
            {}
        )

        self.assertEqual(status, 201)

        status, blocked = app(
            "POST",
            "/api/games",
            {"name": "Race"},
            {}
        )

        self.assertEqual(status, 401)

        status, allowed = app(
            "POST",
            "/api/games",
            {"name": "Race"},
            {
                "x-player-token":
                    created["player"]["token"]
            },
        )

        self.assertEqual(status, 201)

        self.assertEqual(
            allowed["game"]["name"],
            "Race"
        )

    # ==========================================
    # Role 2: Test Helpers
    # ==========================================

    def _create_test_player(self, name):
        status, body = self.app(
            "POST",
            "/api/players",
            {"name": name},
            {}
        )

        self.assertEqual(status, 201)

        return body["player"]

    def _race_payload(
        self,
        player_id,
        time=35.7,
        completed=True
    ):
        return {
            "player_id": player_id,
            "level": "Level1",
            "time": time,
            "rings": 8 if completed else 0,
            "lives": 2 if completed else 0,
            "completed": completed
        }

    # ==========================================
    # Test 7: Save Own Race Result
    # ==========================================

    def test_save_own_race_result(self):
        player = self._create_test_player("Dalia")

        payload = self._race_payload(
            player["id"]
        )

        status, body = self.app(
            "POST",
            "/api/race-results",
            payload,
            {
                "x-player-token": player["token"]
            }
        )

        self.assertEqual(status, 201)

        self.assertEqual(
            body["result"]["player_id"],
            player["id"]
        )

        self.assertAlmostEqual(
            body["result"]["time"],
            35.7
        )

        self.assertTrue(
            body["result"]["completed"]
        )

        status, saved = self.app(
            "GET",
            f"/api/race-results/{player['id']}",
            None,
            {}
        )

        self.assertEqual(status, 200)
        self.assertEqual(len(saved["results"]), 1)

    # ==========================================
    # Test 8: Missing Token
    # ==========================================

    def test_race_result_requires_token(self):
        player = self._create_test_player("Dalia")

        payload = self._race_payload(
            player["id"]
        )

        status, body = self.app(
            "POST",
            "/api/race-results",
            payload,
            {}
        )

        self.assertEqual(status, 401)

        self.assertEqual(
            body["error"]["code"],
            "unauthorized"
        )

        rows = self.db.query(
            "SELECT * FROM race_results"
        )

        self.assertEqual(len(rows), 0)

    # ==========================================
    # Test 9: Invalid Token
    # ==========================================

    def test_race_result_rejects_invalid_token(self):
        player = self._create_test_player("Dalia")

        payload = self._race_payload(
            player["id"]
        )

        status, body = self.app(
            "POST",
            "/api/race-results",
            payload,
            {
                "x-player-token": "invalid-token"
            }
        )

        self.assertEqual(status, 401)

        self.assertEqual(
            body["error"]["code"],
            "unauthorized"
        )

        rows = self.db.query(
            "SELECT * FROM race_results"
        )

        self.assertEqual(len(rows), 0)

    # ==========================================
    # Test 10: Verify Ownership
    # ==========================================

    def test_cannot_save_another_players_result(self):
        player_one = self._create_test_player(
            "TestPlayer1"
        )

        player_two = self._create_test_player(
            "TestPlayer2"
        )

        payload = self._race_payload(
            player_two["id"]
        )

        status, body = self.app(
            "POST",
            "/api/race-results",
            payload,
            {
                "x-player-token":
                    player_one["token"]
            }
        )

        self.assertEqual(status, 403)

        self.assertEqual(
            body["error"]["code"],
            "forbidden"
        )

        rows = self.db.query(
            "SELECT * FROM race_results"
        )

        self.assertEqual(len(rows), 0)

    # ==========================================
    # Test 11: Best Time Calculation
    # ==========================================

    def test_best_time_uses_completed_races(self):
        player = self._create_test_player("Dalia")

        headers = {
            "x-player-token": player["token"]
        }

        races = [
            (45.0, True),
            (30.0, True),
            (50.0, True),
            (10.0, False)
        ]

        for race_time, completed in races:

            payload = self._race_payload(
                player["id"],
                race_time,
                completed
            )

            status, body = self.app(
                "POST",
                "/api/race-results",
                payload,
                headers
            )

            self.assertEqual(status, 201)

        status, body = self.app(
            "GET",
            f"/api/best-time/{player['id']}",
            None,
            headers
        )

        self.assertEqual(status, 200)

        self.assertAlmostEqual(
            body["best_time"],
            30.0
        )


if __name__ == "__main__":
    unittest.main()

