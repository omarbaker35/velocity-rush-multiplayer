"""Route table. Controllers own the responses."""

from backend.controllers.resources import build_routes
from backend.middleware.auth import authorize
from backend.middleware.errors import AppError
from shared.contracts.errors import error_body


def build_handler(catalog, agent_post, auth_required: bool = False):
    exact, by_id = build_routes(catalog, agent_post)

    def handle(method: str, path: str, body, headers) -> tuple[int, dict]:
        if len(path) > 1 and path.endswith("/"):
            path = path[:-1]
        try:
            authorize(catalog, method, path, headers, auth_required)
        except AppError as exc:
            return exc.status, error_body(exc.code, exc.message)
        if (method, path) in exact:
            return exact[(method, path)](body, headers)
        parts = path.strip("/").split("/")
        if method == "GET" and len(parts) == 3 and parts[0] == "api" and parts[1] in by_id:
            return by_id[parts[1]](parts[2], body, headers)
        return 404, error_body("not_found", f"No route for {method} {path}")

    return handle
