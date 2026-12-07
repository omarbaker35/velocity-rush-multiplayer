PLAYER_CONNECT = "player:connect"
PLAYER_DISCONNECT = "player:disconnect"
ROOM_CREATE = "room:create"
ROOM_JOIN = "room:join"
ROOM_LEAVE = "room:leave"
GAME_START = "game:start"
GAME_STATE = "game:state"
GAME_ACTION = "game:action"
GAME_END = "game:end"

ALL_EVENTS = (
    PLAYER_CONNECT,
    PLAYER_DISCONNECT,
    ROOM_CREATE,
    ROOM_JOIN,
    ROOM_LEAVE,
    GAME_START,
    GAME_STATE,
    GAME_ACTION,
    GAME_END,
)

CLIENT_EVENTS = (
    PLAYER_CONNECT,
    ROOM_CREATE,
    ROOM_JOIN,
    ROOM_LEAVE,
    GAME_START,
    GAME_ACTION,
    GAME_END,
)
