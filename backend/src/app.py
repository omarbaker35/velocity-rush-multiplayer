import logging

from backend.database.connection import Database
from backend.routes.api import build_handler
from backend.services.catalog import Catalog
from backend.services.coach_client import post_json
from backend.src.config import Config


def create_app(db: Database, config: Config | None = None, agent_post=None, auth_required: bool | None = None):
    catalog = Catalog(db)
    if config is None and agent_post is None:
        agent_post = lambda path, payload: post_json("http://127.0.0.1:8001" + path, payload)
    elif agent_post is None:
        agent_post = lambda path, payload, url=config.agent_url: post_json(url + path, payload)
    required = config.auth_required if auth_required is None and config else bool(auth_required)
    return build_handler(catalog, agent_post, required)


def configure_logging(level: str) -> None:
    logging.basicConfig(
        level=getattr(logging, level.upper(), logging.INFO),
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )
