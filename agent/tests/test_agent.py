import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from agent.agents.coach import CoachAgent
from agent.src.server import build_handler


class AgentTests(unittest.TestCase):
    def test_lifecycle_and_mock_hint(self):
        agent = CoachAgent()
        early = agent.process({"request_id": "a", "player_id": "p", "message": "jump"})
        self.assertEqual(early["error"]["code"], "agent_not_initialized")
        agent.initialize()
        reply = agent.process({"request_id": "b", "player_id": "p", "message": "How do I jump?"})
        self.assertIsNone(reply["error"])
        self.assertIn("Space", reply["message"])
        self.assertEqual(reply["provider"], "mock")
        self.assertEqual(agent.get_state()["history_length"], 1)
        agent.reset()
        self.assertEqual(agent.get_state()["history_length"], 0)

    def test_rejects_empty_input(self):
        agent = CoachAgent()
        agent.initialize()
        reply = agent.process({"message": "   "})
        self.assertEqual(reply["error"]["code"], "validation_error")

    def test_openai_without_a_key_falls_back(self):
        agent = CoachAgent(provider="openai", api_key="")
        agent.initialize()
        reply = agent.process({"request_id": "c", "player_id": "p", "message": "ready?"})
        self.assertIn("Ready", reply["message"])
        self.assertIn("OPENAI_API_KEY", agent.get_state()["last_error"])

    def test_openai_transport_failure_falls_back(self):
        def explode(_prompt, _message):
            raise TimeoutError("vendor down")

        agent = CoachAgent(provider="openai", api_key="test", transport=explode)
        agent.initialize()
        reply = agent.process({"request_id": "d", "player_id": "p", "message": "host"})
        self.assertIn("7777", reply["message"])
        self.assertIsNone(reply["error"])

    def test_http_surface(self):
        agent = CoachAgent()
        handler = build_handler(agent)
        status, body = handler("GET", "/health", None, {})
        self.assertEqual(status, 200)
        self.assertFalse(body["ready"])
        status, body = handler("POST", "/agent/initialize", {}, {})
        self.assertTrue(body["ready"])
        status, body = handler("POST", "/agent/process", {"message": "leave"}, {})
        self.assertEqual(status, 200)
        self.assertIn("host", body["message"])
        handler("POST", "/agent/reset", {}, {})
        self.assertEqual(handler("GET", "/agent/state", None, {})[1]["history_length"], 0)


if __name__ == "__main__":
    unittest.main()
