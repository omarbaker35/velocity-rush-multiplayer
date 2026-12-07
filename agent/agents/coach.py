"""Central coach interface. Other modules talk to this object, not to a model vendor."""

import logging

from agent.memory.session_memory import SessionMemory
from agent.services.coach_service import decide_mock, load_prompt, safe_openai
from shared.contracts.errors import ContractError
from shared.types.models import AgentRequest, AgentResponse

log = logging.getLogger("agent")


class CoachAgent:
    def __init__(self, provider: str = "mock", api_key: str = "", model: str = "gpt-4o-mini", transport=None) -> None:
        self.provider = provider or "mock"
        self.api_key = api_key
        self.model = model or "gpt-4o-mini"
        self.transport = transport
        self.ready = False
        self.last_error: str | None = None
        self.memory = SessionMemory()
        self.prompt = ""

    def initialize(self) -> None:
        self.prompt = load_prompt()
        self.ready = True
        self.last_error = None
        log.info("coach initialized with provider=%s", self.provider)

    def reset(self) -> None:
        self.memory.clear()
        self.last_error = None
        log.info("coach memory reset")

    def get_state(self) -> dict:
        return {
            "ready": self.ready,
            "provider": self.provider,
            "history_length": len(self.memory.turns),
            "last_error": self.last_error,
            "prompt_loaded": bool(self.prompt),
        }

    def process(self, incoming: object) -> dict:
        try:
            request = AgentRequest.from_dict(incoming)
        except ContractError as exc:
            log.info("rejected agent input: %s", exc)
            return AgentResponse("invalid", "", self.provider, "", {"code": exc.code, "message": str(exc)}).to_dict()
        if not self.ready:
            return AgentResponse(
                request.request_id,
                "The coach is not initialized.",
                self.provider,
                "",
                {"code": "agent_not_initialized", "message": "Call initialize() first."},
            ).to_dict()
        tool, text, failure = self._decide(request.message)
        if failure:
            self.last_error = failure
        self.memory.add(request.message, text)
        log.info("processed request %s with %s", request.request_id, tool)
        return AgentResponse(request.request_id, text, self.provider if not failure else "mock", tool, None).to_dict()

    def _decide(self, message: str) -> tuple[str, str, str | None]:
        if self.provider == "openai":
            if not self.api_key and self.transport is None:
                tool, text = decide_mock(message)
                return tool, text, "OPENAI_API_KEY is not set"
            tool, text, failure = safe_openai(message, self.api_key, self.model, self.transport)
            return tool, text, failure
        tool, text = decide_mock(message)
        return tool, text, None
