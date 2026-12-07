import logging
import os

from multiplayer.networking.server import run
from shared.env import load_env_file


def main() -> None:
    load_env_file()
    logging.basicConfig(
        level=getattr(logging, os.environ.get("LOG_LEVEL", "INFO").upper(), logging.INFO),
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )
    host = os.environ.get("MULTIPLAYER_HOST", "127.0.0.1")
    port = int(os.environ.get("MULTIPLAYER_PORT", "7778"))
    run(host, port)


if __name__ == "__main__":
    main()
