extends Node
## Autoload `ServiceBridge`. Connects Rua'a's Role 1 screens (scenes/ui) to the
## team services without editing those screens:
##
##   LobbyScreen  -> NetworkManager (ENet lobby) + ApiClient (backend room record)
##   CoachChat    -> AIService -> backend POST /api/coach -> agent
##   SettingsMenu -> keeps the player name used by the services in step
##
## It watches nodes entering the tree. A Role 1 screen switches off its own
## mock before its _ready runs, then gets a small "link" child that owns the
## signal connections, so they go away when the screen is freed.
##
## Online multiplayer races run in res://ui/integration/online_race.tscn
## (the networked TestLevel plus the Role 1 HUD, Pause and CoachChat).

const SETTINGS := preload("res://ui/services/settings_store.gd")
const LobbyLink := preload("res://ui/integration/lobby_link.gd")
const CoachLink := preload("res://ui/integration/coach_link.gd")

const LINK_NAME := "ServiceLink"
## Role 1 test benches that should keep their mock lobby and mock coach.
const MOCK_SCENES := ["res://scenes/ui/UIPreview.tscn"]


func _ready() -> void:
	sync_player_name()
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if not (node is LobbyScreen or node is CoachChat or node is SettingsMenu):
		return
	if _inside_mock_scene(node):
		return
	if node is LobbyScreen:
		(node as LobbyScreen).use_mock_backend = false
		_attach(node, LobbyLink)
	elif node is CoachChat:
		(node as CoachChat).use_mock_responder = false
		_attach(node, CoachLink)
	elif node is SettingsMenu:
		var menu := node as SettingsMenu
		if not menu.settings_changed.is_connected(_on_settings_changed):
			menu.settings_changed.connect(_on_settings_changed)


func _inside_mock_scene(node: Node) -> bool:
	var current := node.get_parent()
	while current:
		if MOCK_SCENES.has(current.scene_file_path):
			return true
		current = current.get_parent()
	return false


## Adds the link after the screen's own _ready, so its nodes and exports are set up.
func _attach(screen: Node, link_script: Script) -> void:
	if screen.has_node(LINK_NAME):
		return
	var link := Node.new()
	link.name = LINK_NAME
	link.set_script(link_script)
	screen.add_child.call_deferred(link)


func _on_settings_changed(_settings: Dictionary) -> void:
	sync_player_name()


## UISettings (Role 1 Settings screen) owns the name the player types.
## SettingsStore is what ApiClient and AIService read, so copy it across.
static func sync_player_name() -> void:
	var player_name := str(UISettings.get_value("player_name")).strip_edges()
	if player_name.is_empty():
		return
	var stored: Dictionary = SETTINGS.load_settings()
	if str(stored.player_name) != player_name:
		stored.player_name = player_name
		SETTINGS.save_settings(stored)
