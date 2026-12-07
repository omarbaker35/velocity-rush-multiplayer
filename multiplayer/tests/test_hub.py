import asyncio
import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from multiplayer.networking.server import serve_client
from multiplayer.state.hub import Hub
from shared.constants import events


def event(messages, name):
    found = [item for item in messages if item["event"] == name]
    if not found:
        raise AssertionError(messages)
    return found[-1]


def connect(hub, player_id, name):
    messages = hub.connect(player_id, name)
    return messages[0]["payload"]["token"]


def ready(hub, player_id):
    return hub.handle(player_id, events.GAME_ACTION, {"action": "ready", "data": {"ready": True}})


class HubTests(unittest.TestCase):
    def test_room_flow_presence_and_start_rules(self):
        hub = Hub()
        token_a = connect(hub, "p1", " Ruaa ")
        self.assertTrue(token_a)
        created = hub.handle("p1", events.ROOM_CREATE, {"room_name": "Hill"})
        room_id = event(created, events.ROOM_CREATE)["payload"]["room_id"]
        state = event(created, events.GAME_STATE)["payload"]
        self.assertEqual(state["phase"], "lobby")
        self.assertEqual(state["players"][0]["name"], "Ruaa")

        connect(hub, "p2", "Dalia")
        joined = hub.handle("p2", events.ROOM_JOIN, {"room_id": room_id})
        self.assertEqual(len(event(joined, events.GAME_STATE)["payload"]["players"]), 2)

        blocked = hub.handle("p1", events.GAME_START, {})
        self.assertEqual(event(blocked, "error")["payload"]["code"], "not_ready")
        ready(hub, "p1")
        ready(hub, "p2")
        started = hub.handle("p1", events.GAME_START, {})
        self.assertEqual(event(started, events.GAME_START)["payload"]["room_id"], room_id)
        self.assertEqual(event(started, events.GAME_STATE)["payload"]["phase"], "playing")

        acted = hub.handle("p2", events.GAME_ACTION, {"action": "input", "data": {"direction": 1, "jump": False}})
        self.assertEqual(event(acted, events.GAME_ACTION)["payload"]["player_id"], "p2")
        self.assertIn("p1", event(acted, events.GAME_STATE)["recipients"])

    def test_matchmaking_leave_disconnect_and_reconnect(self):
        hub = Hub()
        connect(hub, "p1", "Host")
        hub.handle("p1", events.ROOM_CREATE, {"room_name": "Open"})
        connect(hub, "p2", "Joiner")
        matched = hub.handle("p2", events.ROOM_JOIN, {})
        self.assertEqual(event(matched, events.ROOM_JOIN)["payload"]["player_id"], "p2")

        token = hub.players["p2"]["token"]
        left_socket = hub.disconnect("p2")
        self.assertEqual(event(left_socket, events.PLAYER_DISCONNECT)["payload"]["player_id"], "p2")
        self.assertEqual(hub.players["p2"]["room_id"], hub.rooms[hub.players["p1"]["room_id"]].room_id)

        bad = hub.connect("p2", "Joiner", token="nope")
        self.assertEqual(event(bad, "error")["payload"]["code"], "auth_failed")
        restored = hub.connect("p2", "Joiner", token=token)
        self.assertTrue(event(restored, events.PLAYER_CONNECT)["payload"]["reconnected"])
        self.assertEqual(event(restored, events.GAME_STATE)["payload"]["players"][1]["connected"], True)

        hub.handle("p2", events.ROOM_LEAVE, {})
        self.assertIsNone(hub.players["p2"]["room_id"])
        ended = hub.disconnect("p1")
        self.assertEqual(event(ended, events.GAME_END)["payload"]["reason"], "host_disconnected")

    def test_room_capacity_and_connection_errors(self):
        hub = Hub()
        host = "p0"
        connect(hub, host, "Host")
        created = hub.handle(host, events.ROOM_CREATE, {"room_name": "Full"})
        room_id = event(created, events.ROOM_CREATE)["payload"]["room_id"]
        for index in range(1, 4):
            connect(hub, f"p{index}", f"P{index}")
            hub.handle(f"p{index}", events.ROOM_JOIN, {"room_id": room_id})
        connect(hub, "p4", "Extra")
        refused = hub.handle("p4", events.ROOM_JOIN, {"room_id": room_id})
        self.assertEqual(event(refused, "error")["payload"]["code"], "room_full")
        missing = hub.handle("p4", events.GAME_ACTION, {"action": "input", "data": {}})
        self.assertEqual(event(missing, "error")["payload"]["code"], "not_in_room")


class SocketTests(unittest.IsolatedAsyncioTestCase):
    async def test_tcp_connect_and_create(self):
        hub = Hub()
        writers = {}
        server = await asyncio.start_server(lambda reader, writer: serve_client(hub, reader, writer, writers), "127.0.0.1", 0)
        port = server.sockets[0].getsockname()[1]
        reader, writer = await asyncio.open_connection("127.0.0.1", port)
        writer.write(json.dumps({"event": "player:connect", "payload": {"player_id": "sock", "name": "Mumin"}}).encode() + b"\n")
        await writer.drain()
        first = json.loads(await reader.readline())
        self.assertEqual(first["event"], "player:connect")
        writer.write(json.dumps({"event": "room:create", "payload": {"room_name": "Net"}}).encode() + b"\n")
        await writer.drain()
        created = json.loads(await reader.readline())
        state = json.loads(await reader.readline())
        self.assertEqual(created["event"], "room:create")
        self.assertEqual(state["payload"]["phase"], "lobby")
        writer.close()
        await writer.wait_closed()
        server.close()
        await server.wait_closed()


if __name__ == "__main__":
    unittest.main()
