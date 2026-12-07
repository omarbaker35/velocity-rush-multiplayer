from backend.middleware.errors import AppError
from backend.services.catalog import Catalog

OPEN_PATHS = {"/health", "/", "/api", "/api/players"}


def authorize(catalog: Catalog, method: str, path: str, headers: dict, required: bool) -> None:
    if not required or method == "GET" or method == "OPTIONS":
        return
    if path in OPEN_PATHS:
        return
    token = headers.get("x-player-token", "")
    if not token or catalog.player_for_token(token) is None:
        raise AppError("unauthorized", "A valid X-Player-Token header is required", 401)
