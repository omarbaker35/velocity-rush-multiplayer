## UIRouter - central list of UI scene paths + the current "session" info.
## Role 1 (UI/UX) helper. It has NO game or network logic.
##
## Role 2 (GDScript / integration) can change `gameplay_scene` to the real
## level scene, or set `auto_navigate = false` on the screens and handle
## navigation in GameState instead.
class_name UIRouter
extends RefCounted

enum Mode { SINGLE_PLAYER, MULTIPLAYER }

const MAIN_MENU := "res://scenes/ui/MainMenu.tscn"
const LOBBY := "res://scenes/ui/Lobby.tscn"
const SETTINGS := "res://scenes/ui/Settings.tscn"
const GAME_OVER := "res://scenes/ui/GameOver.tscn"
const UI_PREVIEW := "res://scenes/ui/UIPreview.tscn"

## Scene that is loaded when a race starts. The default is the UI preview race
## (demo level + HUD with MOCK data). Role 2 should point this to the real game scene.
static var gameplay_scene: String = "res://scenes/ui/RacePreview.tscn"

## Shared, simple data passed between screens.
## "mode": UIRouter.Mode, "players": Array of player Dictionaries (see docs/INTEGRATION.md),
## "results": results Dictionary / Array for the Game Over screen.
static var session: Dictionary = {
	"mode": Mode.SINGLE_PLAYER,
	"players": [],
	"results": null,
	"max_players": 2,
}


static func go_to(scene_path: String) -> void:
	SceneTransition.change_scene(scene_path)


static func go_to_main_menu() -> void:
	go_to(MAIN_MENU)


static func start_single_player() -> void:
	session["mode"] = Mode.SINGLE_PLAYER
	session["players"] = []
	go_to(gameplay_scene)


static func open_lobby() -> void:
	session["mode"] = Mode.MULTIPLAYER
	go_to(LOBBY)


static func start_multiplayer_race(players: Array) -> void:
	session["mode"] = Mode.MULTIPLAYER
	session["players"] = players.slice(0, 2).duplicate(true)
	go_to(gameplay_scene)


static func show_results(results: Variant) -> void:
	session["results"] = results
	go_to(GAME_OVER)


static func is_multiplayer() -> bool:
	return session.get("mode", Mode.SINGLE_PLAYER) == Mode.MULTIPLAYER
