extends RefCounted
## Mirrors shared/constants/events.py. Change both in the same pull request.

const CONTRACT_VERSION := "1.0.0"
const PLAYER_CONNECT := "player:connect"
const PLAYER_DISCONNECT := "player:disconnect"
const ROOM_CREATE := "room:create"
const ROOM_JOIN := "room:join"
const ROOM_LEAVE := "room:leave"
const GAME_START := "game:start"
const GAME_STATE := "game:state"
const GAME_ACTION := "game:action"
const GAME_END := "game:end"

const ALL_EVENTS: Array[String] = [
	PLAYER_CONNECT,
	PLAYER_DISCONNECT,
	ROOM_CREATE,
	ROOM_JOIN,
	ROOM_LEAVE,
	GAME_START,
	GAME_STATE,
	GAME_ACTION,
	GAME_END,
]
