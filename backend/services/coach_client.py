"""Forwards coach requests to the agent. This module does not decide the reply."""

import json
import logging
import urllib.error
import urllib.request

from backend.middleware.errors import AppError
from shared.contracts.errors import ContractError
from shared.types.models import AgentRequest

log = logging.getLogger("backend.coach")


def post_json(url: str, payload: dict, timeout: float = 3.0) -> dict:
    data = json.dumps(payload).encode("utf-8")
    request = urllib.request.Request(
        url,
        data=data,
        headers={"Content-Type": "application/json", "Accept": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            return json.loads(response.read().decode("utf-8"))
    except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as exc:
        log.warning("agent request failed: %s", exc)
        raise AppError("agent_unavailable", "The coach agent is not reachable", 503) from exc


def ask_coach(agent_post, body: object) -> dict:
    try:
        request = AgentRequest.from_dict(body)
    except ContractError as exc:
        raise AppError(exc.code, str(exc), 400) from exc
    return agent_post("/agent/process", request.to_dict())
