import logging

from backend.middleware.errors import AppError
from backend.services.catalog import Catalog
from backend.services.coach_client import ask_coach
from shared.contracts.errors import ContractError, error_body

log = logging.getLogger("backend")


def _ok(payload: dict, status: int = 200) -> tuple[int, dict]:
    return status, payload


def _guard(func):
    def wrapped(*args, **kwargs):
        try:
            return func(*args, **kwargs)
        except AppError as exc:
            return exc.status, error_body(exc.code, exc.message, exc.details or None)
        except ContractError as exc:
            return 400, error_body(exc.code, str(exc))

    return wrapped


def build_routes(catalog: Catalog, agent_post):
    @_guard
    def health(_body, _headers):
        return _ok({"status": "ok", "service": "backend"})

    @_guard
    def root(_body, _headers):
        return _ok({"service": "velocity-rush-backend", "health": "/health", "docs": "/api"})

    @_guard
    def docs(_body, _headers):
        return _ok(
            {
                "service": "backend",
                "owner": "Dalia Moqadi",
                "endpoints": [
                    "GET /health",
                    "GET /api/players",
                    "POST /api/players",
                    "GET /api/players/{id}",
                    "GET /api/games",
                    "POST /api/games",
                    "GET /api/games/{id}",
                    "GET /api/rooms",
                    "POST /api/rooms",
                    "GET /api/rooms/{id}",
                    "GET /api/sessions",
                    "POST /api/sessions",
                    "POST /api/coach",
                ],
            }
        )

    @_guard
    def list_players(_body, _headers):
        return _ok({"players": catalog.list_players()})

    @_guard
    def create_player(body, _headers):
        return _ok({"player": catalog.create_player(body)}, 201)

    @_guard
    def list_games(_body, _headers):
        return _ok({"games": catalog.list_games()})

    @_guard
    def create_game(body, _headers):
        return _ok({"game": catalog.create_game(body)}, 201)

    @_guard
    def list_rooms(_body, _headers):
        return _ok({"rooms": catalog.list_rooms()})

    @_guard
    def create_room(body, _headers):
        return _ok({"room": catalog.create_room(body)}, 201)

    @_guard
    def list_sessions(_body, _headers):
        return _ok({"sessions": catalog.list_sessions()})

    @_guard
    def create_session(body, _headers):
        return _ok({"session": catalog.create_session(body)}, 201)

    @_guard
    def coach(body, _headers):
        log.info("forwarding coach request")
        return _ok(ask_coach(agent_post, body))

    exact = {
        ("GET", "/health"): health,
        ("GET", "/"): root,
        ("GET", "/api"): docs,
        ("GET", "/api/players"): list_players,
        ("POST", "/api/players"): create_player,
        ("GET", "/api/games"): list_games,
        ("POST", "/api/games"): create_game,
        ("GET", "/api/rooms"): list_rooms,
        ("POST", "/api/rooms"): create_room,
        ("GET", "/api/sessions"): list_sessions,
        ("POST", "/api/sessions"): create_session,
        ("POST", "/api/coach"): coach,
    }

    def get_player(player_id, _body, _headers):
        return _guard(lambda body, headers: _ok({"player": catalog.get_player(player_id)}))(_body, _headers)

    def get_game(game_id, _body, _headers):
        return _guard(lambda body, headers: _ok({"game": catalog.get_game(game_id)}))(_body, _headers)

    def get_room(room_id, _body, _headers):
        return _guard(lambda body, headers: _ok({"room": catalog.get_room(room_id)}))(_body, _headers)

    return exact, {"players": get_player, "games": get_game, "rooms": get_room}
