import json

from shared.constants.events import ALL_EVENTS, CLIENT_EVENTS


def encode(event: str, payload: dict) -> bytes:
    return json.dumps({"event": event, "payload": payload}, separators=(",", ":")).encode("utf-8") + b"\n"


def decode(line: bytes) -> tuple[str, dict]:
    data = json.loads(line.decode("utf-8"))
    if not isinstance(data, dict):
        raise ValueError("event must be an object")
    event = data.get("event")
    payload = data.get("payload", {})
    if event not in ALL_EVENTS and event != "error":
        raise ValueError("unknown event")
    if event not in CLIENT_EVENTS and event != "error":
        raise ValueError("clients cannot send that event")
    if not isinstance(payload, dict):
        raise ValueError("payload must be an object")
    return event, payload
