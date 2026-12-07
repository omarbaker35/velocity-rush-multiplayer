import logging
import os

from agent.agents.coach import CoachAgent
from agent.src.server import build_handler
from shared.env import load_env_file
from shared.json_server import serve


def main() -> None:
    load_env_file()
    logging.basicConfig(
        level=getattr(logging, os.environ.get("LOG_LEVEL", "INFO").upper(), logging.INFO),
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )
    agent = CoachAgent(
        provider=os.environ.get("AGENT_PROVIDER", "mock"),
        api_key=os.environ.get("OPENAI_API_KEY", ""),
        model=os.environ.get("OPENAI_MODEL", "gpt-4o-mini"),
    )
    agent.initialize()
    host = os.environ.get("AGENT_HOST", "127.0.0.1")
    port = int(os.environ.get("AGENT_PORT", "8001"))
    serve(build_handler(agent), host, port, logging.getLogger("agent"))


if __name__ == "__main__":
    main()
