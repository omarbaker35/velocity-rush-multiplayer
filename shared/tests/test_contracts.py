import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from shared.constants.events import ALL_EVENTS
from shared.contracts.errors import ContractError
from shared.contracts.ownership import OWNERSHIP
from shared.types.models import AgentRequest, GameEvent, Player


class ContractTests(unittest.TestCase):
    def test_player_round_trip(self):
        player = Player.from_dict({"id": "p1", "name": " Ruaa ", "ready": True})
        self.assertEqual(player.name, "Ruaa")
        self.assertTrue(player.to_dict()["ready"])

    def test_player_rejects_empty_name(self):
        with self.assertRaises(ContractError):
            Player.from_dict({"id": "p1", "name": "   "})

    def test_agent_request_requires_message(self):
        with self.assertRaises(ContractError):
            AgentRequest.from_dict({"message": "  "})

    def test_event_names_are_closed(self):
        event = GameEvent.from_dict({"event": "room:join", "payload": {"room_id": "a"}})
        self.assertEqual(event.event, "room:join")
        with self.assertRaises(ContractError):
            GameEvent.from_dict({"event": "room:explode", "payload": {}})

    def test_gdscript_constants_match(self):
        text = (ROOT / "shared" / "constants" / "events.gd").read_text(encoding="utf-8")
        self.assertIn('CONTRACT_VERSION := "1.0.0"', text)
        for event in ALL_EVENTS:
            self.assertIn(event, text)

    def test_schemas_cover_the_shared_types(self):
        folder = ROOT / "shared" / "schemas"
        titles = set()
        for path in folder.glob("*.json"):
            document = json.loads(path.read_text(encoding="utf-8"))
            titles.add(document["title"])
            self.assertIn("properties", document)
        self.assertTrue({"Player", "Game", "GameSession", "Room", "GameState", "GameEvent", "AgentRequest", "AgentResponse", "Error"} <= titles)

    def test_ownership_lists_every_module(self):
        owners = set(OWNERSHIP.values())
        for module in ("backend", "multiplayer", "agent", "ui"):
            self.assertTrue(any(module in owner for owner in owners))


if __name__ == "__main__":
    unittest.main()
