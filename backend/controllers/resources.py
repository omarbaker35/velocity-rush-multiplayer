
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
            return exc.status, error_body(
                exc.code,
                exc.message,
                exc.details or None
            )

        except ContractError as exc:
            return 400, error_body(exc.code, str(exc))

    return wrapped


def build_routes(catalog: Catalog, agent_post):

    @_guard
    def health(_body, _headers):
        return _ok({
            "status": "ok",
            "service": "backend"
        })

    @_guard
    def root(_body, _headers):
        return _ok({
            "service": "velocity-rush-backend",
            "health": "/health",
            "docs": "/api"
        })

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
                    "POST /api/race-results",
                    "GET /api/race-results/{player_id}",
                    "GET /api/best-time/{player_id}",
                ],
            }
        )

    # ==========================================
    # Players
    # ==========================================

    @_guard
    def list_players(_body, _headers):
        return _ok({
            "players": catalog.list_players()
        })

    @_guard
    def create_player(body, _headers):
        return _ok({
            "player": catalog.create_player(body)
        }, 201)

    # ==========================================
    # Games
    # ==========================================

    @_guard
    def list_games(_body, _headers):
        return _ok({
            "games": catalog.list_games()
        })

    @_guard
    def create_game(body, _headers):
        return _ok({
            "game": catalog.create_game(body)
        }, 201)

    # ==========================================
    # Rooms
    # ==========================================

    @_guard
    def list_rooms(_body, _headers):
        return _ok({
            "rooms": catalog.list_rooms()
        })

    @_guard
    def create_room(body, _headers):
        return _ok({
            "room": catalog.create_room(body)
        }, 201)

    # ==========================================
    # Sessions
    # ==========================================

    @_guard
    def list_sessions(_body, _headers):
        return _ok({
            "sessions": catalog.list_sessions()
        })

    @_guard
    def create_session(body, _headers):
        return _ok({
            "session": catalog.create_session(body)
        }, 201)

    # ==========================================
    # AI Coach
    # ==========================================

    @_guard
    def coach(body, _headers):
        log.info("forwarding coach request")
        return _ok(ask_coach(agent_post, body))

    # ==========================================
    # Role 2: Authentication and Ownership
    # ==========================================

    def require_player(headers):
        token = headers.get("x-player-token", "")

        player = (
            catalog.player_for_token(token)
            if token else None
        )

        if player is None:
            raise AppError(
                "unauthorized",
                "A valid player token is required",
                401
            )

        return player

    # ==========================================
    # Role 2: Race Results Endpoints
    # ==========================================

    @_guard
    def create_race_result(body, _headers):

        # Validate request body
        if not isinstance(body, dict):
            raise AppError(
                "invalid_request",
                "Request body must be an object",
                400
            )

        # Authenticate player
        player = require_player(_headers)

        # Verify race result ownership
        if body.get("player_id") != player["id"]:
            raise AppError(
                "forbidden",
                "You can only save your own race results",
                403
            )

        # Save race result
        result = catalog.create_race_result(body)

        log.info(
            "Race result saved for player %s",
            result["player_id"]
        )

        return _ok({
            "result": result
        }, 201)

    # ==========================================
    # Load Race Results
    # ==========================================

    @_guard
    def get_race_results(player_id, _body, _headers):
        return _ok({
            "results": catalog.list_race_results(player_id)
        })

    # ==========================================
    # Load Best Time
    # ==========================================

    @_guard
    def get_best_time(player_id, _body, _headers):
        return _ok({
            "player_id": player_id,
            "level": "Level1",
            "best_time": catalog.get_best_time(
                player_id,
                "Level1"
            )
        })

    # ==========================================
    # Exact API Routes
    # ==========================================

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

        ("POST", "/api/race-results"): create_race_result,
    }

    # ==========================================
    # Get Resources by ID
    # ==========================================

    def get_player(player_id, _body, _headers):
        return _guard(
            lambda body, headers: _ok({
                "player": catalog.get_player(player_id)
            })
        )(_body, _headers)

    def get_game(game_id, _body, _headers):
        return _guard(
            lambda body, headers: _ok({
                "game": catalog.get_game(game_id)
            })
        )(_body, _headers)

    def get_room(room_id, _body, _headers):
        return _guard(
            lambda body, headers: _ok({
                "room": catalog.get_room(room_id)
            })
        )(_body, _headers)

    return exact, {
        "players": get_player,
        "games": get_game,
        "rooms": get_room,
        "race-results": get_race_results,
        "best-time": get_best_time,
    }
