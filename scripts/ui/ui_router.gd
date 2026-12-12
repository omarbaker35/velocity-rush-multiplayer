
## UIRouter - central list of UI scene paths.
## Role 2 - Real gameplay and GameState integration.

class_name UIRouter
extends RefCounted

enum Mode { SINGLE_PLAYER, MULTIPLAYER }

const MAIN_MENU := "res://scenes/ui/MainMenu.tscn"
const LOBBY := "res://scenes/ui/Lobby.tscn"
const SETTINGS := "res://scenes/ui/Settings.tscn"
const GAME_OVER := "res://scenes/ui/GameOver.tscn"
const UI_PREVIEW := "res://scenes/ui/UIPreview.tscn"

const SINGLE_PLAYER_SCENE := "res://scenes/levels/Level1.tscn"

# Keep multiplayer route until integration
static var gameplay_scene: String = "res://scenes/ui/RacePreview.tscn"

static var session: Dictionary = {
	"mode": Mode.SINGLE_PLAYER,
	"players": [],
	"results": null,
	"max_players": 2,
}


static func go_to(scene_path: String) -> void:
	match scene_path:
		MAIN_MENU:
			GameState.open_menu()

		LOBBY:
			GameState.open_lobby()

		SETTINGS:
			GameState.set_phase(GameState.Phase.SETTINGS)

		SINGLE_PLAYER_SCENE:
			GameState.load_game()

	SceneTransition.change_scene(scene_path)


static func go_to_main_menu() -> void:
	go_to(MAIN_MENU)


static func start_single_player() -> void:
	session["mode"] = Mode.SINGLE_PLAYER
	session["players"] = []
	session["results"] = null

	go_to(SINGLE_PLAYER_SCENE)


static func open_lobby() -> void:
	session["mode"] = Mode.MULTIPLAYER
	go_to(LOBBY)


static func start_multiplayer_race(players: Array) -> void:
	session["mode"] = Mode.MULTIPLAYER
	session["players"] = players.slice(0, 2).duplicate(true)
	session["results"] = null

	GameState.load_game()

	go_to(gameplay_scene)


static func show_results(results: Variant) -> void:
	session["results"] = results

	if results is Dictionary:
		if bool(results.get("completed", false)):
			GameState.finish_game()
		else:
			GameState.game_over()

	elif results is Array:
		GameState.finish_game()

	go_to(GAME_OVER)


static func is_multiplayer() -> bool:
	return session.get("mode", Mode.SINGLE_PLAYER) == Mode.MULTIPLAYER
