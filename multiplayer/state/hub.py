"""In-memory room session. The Godot host remains the physics authority."""

import random
import secrets

from multiplayer.events.messages import error_message, message
from multiplayer.matchmaking.matcher import find_open_room
from multiplayer.rooms.room import Room
from shared.constants import events
from shared.contracts.errors import ContractError
from shared.contracts.validation import clean_display_name


class Hub:
    def __init__(self) -> None:
        self.players: dict[str, dict] = {}
        self.rooms: dict[str, Room] = {}

    def connect(self, player_id: str | None, name: object, token: str | None = None) -> list[dict]:
        display = _display_name(name)
        existing = self.players.get(player_id or "")
        if existing:
            if token != existing["token"]:
                return [error_message(player_id or "unknown", "auth_failed", "Reconnect token does not match.")]
            existing["connected"] = True
            existing["name"] = display
            room = self.rooms.get(existing["room_id"] or "")
            if room and room.phase != "ended" and player_id in room.members:
                room.members[player_id]["connected"] = True
                room.members[player_id]["name"] = display
            else:
                existing["room_id"] = None
                room = None
            outbound = [
                message(
                    [player_id],
                    events.PLAYER_CONNECT,
                    {
                        "player_id": player_id,
                        "name": display,
                        "token": existing["token"],
                        "reconnected": True,
                        "room_id": existing["room_id"],
                    },
                )
            ]
            if room and existing["room_id"]:
                others = [pid for pid in _connected_ids(room, self.players) if pid != player_id]
                if others:
                    outbound.append(
                        message(
                            others,
                            events.PLAYER_CONNECT,
                            {"player_id": player_id, "name": display, "reconnected": True, "room_id": room.room_id},
                        )
                    )
                outbound.append(message(_connected_ids(room, self.players), events.GAME_STATE, room.snapshot()))
            return outbound

        player_id = player_id or secrets.token_hex(6)
        issued = secrets.token_hex(8)
        self.players[player_id] = {"name": display, "token": issued, "room_id": None, "connected": True}
        return [
            message(
                [player_id],
                events.PLAYER_CONNECT,
                {"player_id": player_id, "name": display, "token": issued, "reconnected": False, "room_id": None},
            )
        ]

    def disconnect(self, player_id: str) -> list[dict]:
        player = self.players.get(player_id)
        if not player or not player["connected"]:
            return []
        player["connected"] = False
        room = self.rooms.get(player["room_id"] or "")
        if room is None or player_id not in room.members:
            return [message([player_id], events.PLAYER_DISCONNECT, {"player_id": player_id})]
        room.members[player_id]["connected"] = False
        recipients = _connected_ids(room, self.players)
        if player_id not in recipients:
            recipients.append(player_id)
        outbound = [message(recipients, events.PLAYER_DISCONNECT, {"player_id": player_id, "room_id": room.room_id})]
        if player_id == room.host_id and room.phase != "ended":
            outbound.extend(self._end_room(room, "host_disconnected"))
        else:
            outbound.append(message(_connected_ids(room, self.players), events.GAME_STATE, room.snapshot()))
        return outbound

    def handle(self, player_id: str, event: str, payload: object) -> list[dict]:
        player = self.players.get(player_id)
        if not player or not player["connected"]:
            return [error_message(player_id, "not_connected", "Connect before sending events.")]
        if payload is None:
            payload = {}
        if not isinstance(payload, dict):
            return [error_message(player_id, "validation_error", "payload must be an object")]
        if event == events.ROOM_CREATE:
            return self._create(player_id, payload)
        if event == events.ROOM_JOIN:
            return self._join(player_id, payload)
        if event == events.ROOM_LEAVE:
            return self._leave(player_id)
        if event == events.GAME_START:
            return self._start(player_id)
        if event == events.GAME_ACTION:
            return self._action(player_id, payload)
        if event == events.GAME_END:
            return self._host_end(player_id)
        return [error_message(player_id, "unknown_event", "Unsupported event.")]

    def _create(self, player_id: str, payload: dict) -> list[dict]:
        player = self.players[player_id]
        if player["room_id"]:
            return [error_message(player_id, "already_in_room", "Leave the current room first.")]
        try:
            name = clean_display_name(payload.get("room_name") or f"{player['name']} lobby", "room_name")
        except ContractError as exc:
            return [error_message(player_id, exc.code, str(exc))]
        room = Room(secrets.token_hex(4), name, player_id)
        room.members[player_id] = {"name": player["name"], "ready": False, "connected": True}
        self.rooms[room.room_id] = room
        player["room_id"] = room.room_id
        return [
            message([player_id], events.ROOM_CREATE, {"room_id": room.room_id, "name": name, "host_id": player_id}),
            message([player_id], events.GAME_STATE, room.snapshot()),
        ]

    def _join(self, player_id: str, payload: dict) -> list[dict]:
        player = self.players[player_id]
        if player["room_id"]:
            return [error_message(player_id, "already_in_room", "Leave the current room first.")]
        room_id = payload.get("room_id") or ""
        if not room_id:
            room = find_open_room(list(self.rooms.values()))
            if room is None:
                return self._create(player_id, {"room_name": "Open lobby"})
        else:
            room = self.rooms.get(str(room_id))
            if room is None:
                return [error_message(player_id, "not_found", "Room not found.")]
        if room.phase != "lobby":
            return [error_message(player_id, "room_closed", "That room is not accepting players.")]
        if len(room.members) >= room.max_players:
            return [error_message(player_id, "room_full", "That room is full.")]
        room.members[player_id] = {"name": player["name"], "ready": False, "connected": True}
        player["room_id"] = room.room_id
        recipients = _connected_ids(room, self.players)
        return [
            message(
                recipients,
                events.ROOM_JOIN,
                {"room_id": room.room_id, "player_id": player_id, "name": player["name"]},
            ),
            message(recipients, events.GAME_STATE, room.snapshot()),
        ]

    def _leave(self, player_id: str) -> list[dict]:
        room = self._room_for(player_id)
        if isinstance(room, list):
            return room
        return self._remove(player_id, room, "left")

    def _remove(self, player_id: str, room: Room, reason: str) -> list[dict]:
        room.members.pop(player_id, None)
        self.players[player_id]["room_id"] = None
        if player_id == room.host_id and room.phase != "ended":
            return self._end_room(room, reason)
        recipients = _connected_ids(room, self.players) + [player_id]
        return [
            message(recipients, events.ROOM_LEAVE, {"room_id": room.room_id, "player_id": player_id, "reason": reason}),
            message(_connected_ids(room, self.players), events.GAME_STATE, room.snapshot()),
        ]

    def _start(self, player_id: str) -> list[dict]:
        room = self._room_for(player_id)
        if isinstance(room, list):
            return room
        if player_id != room.host_id:
            return [error_message(player_id, "not_host", "Only the host can start the match.")]
        if room.phase != "lobby":
            return [error_message(player_id, "bad_phase", "The match has already started.")]
        connected = [pid for pid, member in room.members.items() if member["connected"]]
        if len(connected) < 2:
            return [error_message(player_id, "not_enough_players", "At least two connected players are required.")]
        if not all(room.members[pid]["ready"] for pid in connected):
            return [error_message(player_id, "not_ready", "Every connected player must be ready.")]
        room.phase = "playing"
        room.seed = random.randrange(1, 2**31)
        recipients = _connected_ids(room, self.players)
        return [
            message(recipients, events.GAME_START, {"room_id": room.room_id, "seed": room.seed}),
            message(recipients, events.GAME_STATE, room.snapshot()),
        ]

    def _action(self, player_id: str, payload: dict) -> list[dict]:
        room = self._room_for(player_id)
        if isinstance(room, list):
            return room
        action = payload.get("action")
        if not isinstance(action, str) or not action.strip():
            return [error_message(player_id, "validation_error", "action is required")]
        data = payload.get("data") or {}
        if not isinstance(data, dict):
            return [error_message(player_id, "validation_error", "data must be an object")]
        if action == "ready":
            if room.phase != "lobby":
                return [error_message(player_id, "bad_phase", "Ready is only available in the lobby.")]
            room.members[player_id]["ready"] = bool(data.get("ready", True))
            return [message(_connected_ids(room, self.players), events.GAME_STATE, room.snapshot())]
        if room.phase != "playing":
            return [error_message(player_id, "bad_phase", "Match actions require a started game.")]
        room.last_action = {"player_id": player_id, "action": action, "data": data}
        recipients = _connected_ids(room, self.players)
        return [
            message(recipients, events.GAME_ACTION, room.last_action),
            message(recipients, events.GAME_STATE, room.snapshot()),
        ]

    def _host_end(self, player_id: str) -> list[dict]:
        room = self._room_for(player_id)
        if isinstance(room, list):
            return room
        if player_id != room.host_id:
            return [error_message(player_id, "not_host", "Only the host can end the match.")]
        return self._end_room(room, "host_ended")

    def _end_room(self, room: Room, reason: str) -> list[dict]:
        room.phase = "ended"
        snapshot = room.snapshot()
        member_ids = list(room.members)
        for player_id in member_ids:
            if player_id in self.players:
                self.players[player_id]["room_id"] = None
        room.members.clear()
        connected = [player_id for player_id in member_ids if self.players.get(player_id, {}).get("connected")]
        return [
            message(connected, events.GAME_END, {"room_id": room.room_id, "reason": reason}),
            message(connected, events.GAME_STATE, snapshot),
        ]

    def _room_for(self, player_id: str) -> Room | list:
        room_id = self.players[player_id]["room_id"]
        room = self.rooms.get(room_id) if room_id else None
        if room is None or player_id not in room.members:
            return [error_message(player_id, "not_in_room", "You are not in a room.")]
        return room


def _display_name(name: object) -> str:
    if not isinstance(name, str) or not name.strip():
        name = "Player"
    return clean_display_name(name)


def _connected_ids(room: Room, players: dict) -> list[str]:
    return [
        player_id
        for player_id, member in room.members.items()
        if member["connected"] and players.get(player_id, {}).get("connected")
    ]
