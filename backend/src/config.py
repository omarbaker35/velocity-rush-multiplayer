import os
from dataclasses import dataclass


def _flag(name: str, default: bool = False) -> bool:
    raw = os.environ.get(name)
    if raw is None:
        return default
    return raw.strip().lower() in {"1", "true", "yes", "on"}


@dataclass
class Config:
    host: str
    port: int
    database_path: str
    agent_url: str
    auth_required: bool
    log_level: str


def load_config() -> Config:
    return Config(
        host=os.environ.get("BACKEND_HOST", "127.0.0.1"),
        port=int(os.environ.get("BACKEND_PORT", "8000")),
        database_path=os.environ.get("BACKEND_DB", "backend/data/velocity.db"),
        agent_url=os.environ.get("AGENT_URL", "http://127.0.0.1:8001").rstrip("/"),
        auth_required=_flag("AUTH_REQUIRED", False),
        log_level=os.environ.get("LOG_LEVEL", "INFO"),
    )
