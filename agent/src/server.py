import logging

from agent.agents.coach import CoachAgent
from shared.contracts.errors import error_body

log = logging.getLogger("agent.http")


def build_handler(agent: CoachAgent):
    def handle(method: str, path: str, body, _headers) -> tuple[int, dict]:
        if method == "GET" and path == "/health":
            return 200, {"status": "ok", "service": "agent", **agent.get_state()}
        if method == "GET" and path == "/agent/state":
            return 200, agent.get_state()
        if method == "POST" and path == "/agent/initialize":
            agent.initialize()
            return 200, agent.get_state()
        if method == "POST" and path == "/agent/reset":
            agent.reset()
            return 200, agent.get_state()
        if method == "POST" and path == "/agent/process":
            result = agent.process(body or {})
            status = 400 if result.get("error") else 200
            return status, result
        log.info("unknown route %s %s", method, path)
        return 404, error_body("not_found", f"No route for {method} {path}")

    return handle
