from dataclasses import asdict, dataclass, field

from shared.contracts.errors import ContractError
from shared.contracts.validation import clean_display_name, optional_dict, require_object
from shared.constants.events import ALL_EVENTS


def _text(data: dict, key: str) -> str:
    value = data.get(key, "")
    if not isinstance(value, str) or not value.strip():
        raise ContractError(f"{key} is required")
    return value.strip()


@dataclass
class Player:
    id: str
    name: str
    ready: bool = False
    host: bool = False
    token: str = ""
    created_at: str = ""

    def to_dict(self) -> dict:
        return asdict(self)

    @classmethod
    def from_dict(cls, data: object) -> "Player":
        raw = require_object(data, "Player")
        return cls(
            id=_text(raw, "id"),
            name=clean_display_name(raw.get("name", ""), "name"),
            ready=bool(raw.get("ready", False)),
            host=bool(raw.get("host", False)),
            token=str(raw.get("token", "")),
            created_at=str(raw.get("created_at", "")),
        )


@dataclass
class Game:
    id: str
    name: str
    status: str = "created"
    created_at: str = ""

    def to_dict(self) -> dict:
        return asdict(self)


@dataclass
class Room:
    id: str
    name: str
    host_player_id: str
    status: str = "open"
    max_players: int = 4
    created_at: str = ""

    def to_dict(self) -> dict:
        return asdict(self)


@dataclass
class GameSession:
    id: str
    game_id: str
    room_id: str
    status: str = "pending"
    created_at: str = ""

    def to_dict(self) -> dict:
        return asdict(self)


@dataclass
class GameState:
    room_id: str
    phase: str
    players: list = field(default_factory=list)
    seed: int | None = None
    last_action: dict | None = None

    def to_dict(self) -> dict:
        return asdict(self)


@dataclass
class GameEvent:
    event: str
    payload: dict = field(default_factory=dict)

    def to_dict(self) -> dict:
        return {"event": self.event, "payload": self.payload}

    @classmethod
    def from_dict(cls, data: object) -> "GameEvent":
        raw = require_object(data, "GameEvent")
        event = raw.get("event")
        if event not in ALL_EVENTS:
            raise ContractError("unknown event", code="unknown_event")
        payload = raw.get("payload", {})
        if not isinstance(payload, dict):
            raise ContractError("payload must be an object")
        return cls(event=event, payload=payload)


@dataclass
class AgentRequest:
    request_id: str
    player_id: str
    message: str
    context: dict = field(default_factory=dict)

    def to_dict(self) -> dict:
        return asdict(self)

    @classmethod
    def from_dict(cls, data: object) -> "AgentRequest":
        raw = require_object(data, "AgentRequest")
        message = raw.get("message", "")
        if not isinstance(message, str) or not message.strip():
            raise ContractError("message is required")
        return cls(
            request_id=str(raw.get("request_id") or "local"),
            player_id=str(raw.get("player_id") or "player"),
            message=message.strip(),
            context=optional_dict(raw.get("context"), "context"),
        )


@dataclass
class AgentResponse:
    request_id: str
    message: str
    provider: str
    tool_used: str = ""
    error: dict | None = None

    def to_dict(self) -> dict:
        body = {
            "request_id": self.request_id,
            "message": self.message,
            "provider": self.provider,
            "tool_used": self.tool_used,
            "error": self.error,
        }
        return body
