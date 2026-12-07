def message(recipients: list[str], event: str, payload: dict) -> dict:
    return {"recipients": list(recipients), "event": event, "payload": payload}


def error_message(player_id: str, code: str, text: str) -> dict:
    return message([player_id], "error", {"code": code, "message": text})
