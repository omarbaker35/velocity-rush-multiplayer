import logging

from backend.database.connection import Database
from backend.src.app import configure_logging, create_app
from backend.src.config import load_config
from shared.env import load_env_file
from shared.json_server import serve


def main() -> None:
    load_env_file()
    config = load_config()
    configure_logging(config.log_level)
    db = Database(config.database_path)
    handler = create_app(db, config)
    logging.getLogger("backend").info("persistent data is ready at %s", config.database_path)
    serve(handler, config.host, config.port, logging.getLogger("backend"))


if __name__ == "__main__":
    main()
