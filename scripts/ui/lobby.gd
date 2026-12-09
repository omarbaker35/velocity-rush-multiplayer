## Multiplayer Lobby UI (2 players, dynamic player cards).
## Role 1 (UI) - this script contains NO networking. It only:
##   * emits signals when the player clicks something (host, join, ready, start...)
##   * offers public methods so the Multiplayer Engineer (Role 3) can update the UI.
## See docs/INTEGRATION.md for the full API and an example NetworkManager connection.
##
## For standalone testing, the MockBackend child node (mock_lobby_backend.gd)
## pretends to be the network. Delete it / set use_mock_backend = false when
## the real NetworkManager is connected.
class_name LobbyScreen
extends UIScreen

# ------------------------------------------------------------------ signals
## The local player wants to create a room.
signal host_requested(player_name: String, port: int, max_players: int)
## The local player wants to join a room.
signal join_requested(player_name: String, address: String, port: int)
## The local player toggled the Ready button.
signal ready_changed(is_ready: bool)
## Host pressed Start Race (only enabled when everyone is ready).
signal start_race_requested
## Host changed the max players option (2) while in the room.
signal max_players_changed(max_players: int)
## Player pressed Disconnect / Leave room.
signal disconnect_requested
## Player pressed Back to Main Menu.
signal back_to_menu_requested

enum ConnectionStatus { OFFLINE, CONNECTING, CONNECTED, HOSTING, FAILED, DISCONNECTED }
enum View { CHOOSE, CONNECTING, ROOM }

const DEFAULT_PORT := 7000
const MIN_PLAYERS_TO_START := 2
const PLAYER_CARD_SCENE := preload("res://scenes/ui/components/PlayerCard.tscn")
const ICON_WIFI := preload("res://assets/art/icons/icon_wifi.png")

@export var use_mock_backend: bool = true

# ------------------------------------------------------------------ nodes
@onready var _status_badge: PanelContainer = %StatusBadge
@onready var _status_dot: ColorRect = %StatusDot
@onready var _status_label: Label = %StatusLabel
@onready var _back_button: Button = %BackButton

@onready var _connect_panel: PanelContainer = %ConnectPanel
@onready var _name_edit: LineEdit = %NameEdit
@onready var _max_players_option: OptionButton = %MaxPlayersOption
@onready var _host_port_edit: LineEdit = %HostPortEdit
@onready var _host_button: Button = %HostButton
@onready var _ip_edit: LineEdit = %IpEdit
@onready var _join_port_edit: LineEdit = %JoinPortEdit
@onready var _join_button: Button = %JoinButton
@onready var _connect_error: Label = %ConnectError

@onready var _connecting_panel: PanelContainer = %ConnectingPanel
@onready var _connecting_label: Label = %ConnectingLabel
@onready var _cancel_connect_button: Button = %CancelConnectButton

@onready var _room_panel: PanelContainer = %RoomPanel
@onready var _room_title: Label = %RoomTitle
@onready var _player_count_label: Label = %PlayerCountLabel
@onready var _address_label: Label = %AddressLabel
@onready var _room_max_option: OptionButton = %RoomMaxPlayersOption
@onready var _room_max_row: Control = %RoomMaxRow
@onready var _card_container: HFlowContainer = %PlayerCards
@onready var _waiting_label: Label = %WaitingLabel
@onready var _disconnect_button: Button = %DisconnectButton
@onready var _ready_button: Button = %ReadyButton
@onready var _start_button: Button = %StartRaceButton

@onready var _toast: PanelContainer = %Toast
@onready var _toast_label: Label = %ToastLabel

# ------------------------------------------------------------------ state
var _players: Array[Dictionary] = []
var _cards: Array[PlayerCard] = []
var _max_players: int = 2
var _is_host: bool = false
var _local_id: int = 1
var _view: int = View.CHOOSE
var _waiting_tween: Tween
var _toast_tween: Tween


func _ready() -> void:
	UIAudio.play_music("menu")
	setup_button_feedback()
	_back_button.set_meta("sfx", "back")
	_disconnect_button.set_meta("sfx", "back")
	_ready_button.set_meta("sfx", "")  # ready plays its own sound
	_start_button.set_meta("sfx", "confirm")

	for option in [_max_players_option, _room_max_option]:
		option.clear()
		for count in [2]:
			option.add_item("%d PLAYERS" % count, count)
		option.select(0)  # fixed two players
		option.disabled = true
	_name_edit.text = str(UISettings.get_value("player_name"))
	_host_port_edit.text = str(DEFAULT_PORT)
	_join_port_edit.text = str(DEFAULT_PORT)
	_ip_edit.text = "127.0.0.1"

	_back_button.pressed.connect(_on_back_pressed)
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_ip_edit.text_submitted.connect(func(_t: String): _on_join_pressed())
	_cancel_connect_button.pressed.connect(_on_disconnect_pressed)
	_disconnect_button.pressed.connect(_on_disconnect_pressed)
	_ready_button.toggled.connect(_on_ready_toggled)
	_start_button.pressed.connect(_on_start_pressed)
	_room_max_option.item_selected.connect(_on_room_max_selected)

	var mock := get_node_or_null("MockBackend")
	if mock:
		mock.set_process(use_mock_backend)
		if use_mock_backend:
			mock.call("attach", self)
		else:
			mock.queue_free()

	_toast.hide()
	reset_to_choose()
	if play_entrance_animation:
		UIAnimator.slide_in(_connect_panel, Vector2(0, 60), 0.5, 0.1)


# ================================================================== PUBLIC API
# Call these from the Multiplayer Engineer's NetworkManager.

## Go back to the Host/Join screen (e.g. after disconnect).
func reset_to_choose() -> void:
	_players.clear()
	_is_host = false
	_ready_button.set_pressed_no_signal(false)
	_refresh_ready_button()
	_show_view(View.CHOOSE)
	set_connection_status(ConnectionStatus.OFFLINE)
	_connect_error.text = ""
	_set_connect_buttons_enabled(true)


## Show the "connecting..." state.
func show_connecting(message: String = "Connecting...") -> void:
	_connecting_label.text = message
	_show_view(View.CONNECTING)
	set_connection_status(ConnectionStatus.CONNECTING)


## Enter the room view. Call after hosting succeeded or after joining succeeded.
func show_room(is_host: bool, max_players: int = 2, local_player_id: int = 1, address_hint: String = "") -> void:
	_is_host = is_host
	_local_id = local_player_id
	set_max_players(max_players)
	_room_max_row.visible = is_host
	_start_button.visible = is_host
	_room_title.text = "YOUR ROOM" if is_host else "RACE ROOM"
	_address_label.text = address_hint
	_address_label.visible = address_hint != ""
	_show_view(View.ROOM)
	set_connection_status(ConnectionStatus.HOSTING if is_host else ConnectionStatus.CONNECTED)
	_rebuild_cards()
	UIAudio.play_sfx("confirm")


## Replace the whole player list. Each item is a player Dictionary (see PlayerCard).
func set_players(players: Array) -> void:
	_players.clear()
	for player in players.slice(0, 2):
		_players.append(_normalize(player))
	_rebuild_cards()


## Add a new player or update an existing one (matched by "id").
func upsert_player(player: Dictionary) -> void:
	var data := _normalize(player)
	for i in _players.size():
		if _players[i]["id"] == data["id"]:
			var was_ready: bool = _players[i]["is_ready"]
			_players[i] = data
			if data["is_ready"] and not was_ready:
				UIAudio.play_sfx("ready")
			_rebuild_cards()
			return
	if _players.size() >= 2:
		return
	_players.append(data)
	UIAudio.play_sfx("player_join")
	_rebuild_cards()


## Remove a player (left or disconnected). Shows a short message.
func remove_player(player_id: int, reason: String = "left the room") -> void:
	for i in _players.size():
		if _players[i]["id"] == player_id:
			show_toast("%s %s" % [_players[i]["name"], reason], false)
			_players.remove_at(i)
			_rebuild_cards()
			return


## Mark a player as ready / not ready.
func set_player_ready(player_id: int, is_ready: bool) -> void:
	for player in _players:
		if player["id"] == player_id:
			var updated: Dictionary = player.duplicate()
			updated["is_ready"] = is_ready
			upsert_player(updated)
			return


## Two players only. Empty slots are shown for missing players.
func set_max_players(max_players: int) -> void:
	_max_players = 2
	_room_max_option.select(_max_players - 2)
	_rebuild_cards()


## Update the connection badge in the top bar.
func set_connection_status(status: int, message: String = "") -> void:
	var text := ""
	var color := UIPalette.MUTED
	match status:
		ConnectionStatus.OFFLINE:
			text = "OFFLINE"
		ConnectionStatus.CONNECTING:
			text = "CONNECTING..."
			color = UIPalette.GOLD
		ConnectionStatus.CONNECTED:
			text = "CONNECTED"
			color = UIPalette.GREEN
		ConnectionStatus.HOSTING:
			text = "HOSTING"
			color = UIPalette.CYAN
		ConnectionStatus.FAILED:
			text = "CONNECTION FAILED"
			color = UIPalette.RED
		ConnectionStatus.DISCONNECTED:
			text = "DISCONNECTED"
			color = UIPalette.RED
	if message != "":
		text = message.to_upper()
	_status_label.text = text
	_status_label.add_theme_color_override("font_color", color)
	_status_dot.color = color
	UIAnimator.pop(_status_badge, 1.08)


## Show an error on the Host/Join panel (wrong IP, port in use, timeout...).
func show_error(message: String) -> void:
	UIAudio.play_sfx("error")
	if _view == View.ROOM:
		show_toast(message, true)
		return
	_show_view(View.CHOOSE)
	set_connection_status(ConnectionStatus.FAILED)
	_connect_error.text = message
	_set_connect_buttons_enabled(true)
	UIAnimator.shake(_connect_panel)


## Called when the connection to the host was lost, or the host closed the room.
func show_disconnected(reason: String = "Lost connection to the host") -> void:
	reset_to_choose()
	set_connection_status(ConnectionStatus.DISCONNECTED)
	_connect_error.text = reason
	show_toast(reason, true)
	UIAudio.play_sfx("error")


## Small message at the bottom of the screen.
func show_toast(message: String, is_error: bool = false, duration: float = 2.5) -> void:
	_toast_label.text = message
	_toast.theme_type_variation = &"ErrorPanel" if is_error else &"InfoPanel"
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.show()
	_toast.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.2)
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)
	_toast_tween.tween_callback(_toast.hide)


func get_player_name() -> String:
	var clean := _name_edit.text.strip_edges().left(16)
	return clean if clean != "" else "Player"


func get_players() -> Array[Dictionary]:
	return _players.duplicate(true)


func is_local_player_ready() -> bool:
	return _ready_button.button_pressed


# ================================================================== internal
func _normalize(player: Dictionary) -> Dictionary:
	var id := int(player.get("id", 0))
	return {
		"id": id,
		"name": str(player.get("name", "Player %d" % id)),
		"avatar": int(player.get("avatar", 0)),
		"is_host": bool(player.get("is_host", false)),
		"is_ready": bool(player.get("is_ready", false)),
		"is_local": bool(player.get("is_local", id == _local_id)),
		"connection": str(player.get("connection", "connected")),
		"ping_ms": int(player.get("ping_ms", 0)),
	}


func _show_view(view: int) -> void:
	var previous := _view
	_view = view
	_connect_panel.visible = view == View.CHOOSE
	_connecting_panel.visible = view == View.CONNECTING
	_room_panel.visible = view == View.ROOM
	if view != previous:
		match view:
			View.CHOOSE:
				UIAnimator.fade_in(_connect_panel, 0.2)
			View.CONNECTING:
				UIAnimator.fade_in(_connecting_panel, 0.2)
			View.ROOM:
				UIAnimator.slide_in(_room_panel, Vector2(0, 40), 0.4)


## Creates exactly max_players cards: real players first, then "open slot" cards.
func _rebuild_cards() -> void:
	while _cards.size() < _max_players:
		var card: PlayerCard = PLAYER_CARD_SCENE.instantiate()
		_card_container.add_child(card)
		_cards.append(card)
	while _cards.size() > _max_players:
		var card: PlayerCard = _cards.pop_back()
		card.queue_free()
	for i in _cards.size():
		if i < _players.size():
			_cards[i].set_player(_players[i])
		else:
			_cards[i].set_empty(i)
	_update_room_status()


func _update_room_status() -> void:
	var count := _players.size()
	var ready_count := 0
	for player in _players:
		if player["is_ready"]:
			ready_count += 1
	_player_count_label.text = "%d / %d PLAYERS" % [count, _max_players]
	var everyone_ready := count >= MIN_PLAYERS_TO_START and ready_count == count
	_start_button.disabled = not (_is_host and everyone_ready)
	var waiting_text := ""
	if count < MIN_PLAYERS_TO_START:
		waiting_text = "WAITING FOR PLAYERS TO JOIN..."
	elif not everyone_ready:
		waiting_text = "WAITING FOR READY  (%d/%d)" % [ready_count, count]
	elif _is_host:
		waiting_text = "EVERYONE IS READY - START THE RACE!"
	else:
		waiting_text = "WAITING FOR THE HOST TO START..."
	_waiting_label.text = waiting_text
	if _waiting_tween == null or not _waiting_tween.is_valid():
		_waiting_tween = UIAnimator.pulse_loop(_waiting_label, 0.45, 1.4)
	if everyone_ready and _is_host:
		UIAnimator.pop(_start_button, 1.1)


func _refresh_ready_button() -> void:
	_ready_button.text = "READY!" if _ready_button.button_pressed else "NOT READY"
	_ready_button.icon = UIPalette.ICON_READY if _ready_button.button_pressed else UIPalette.ICON_NOT_READY


func _set_connect_buttons_enabled(enabled: bool) -> void:
	_host_button.disabled = not enabled
	_join_button.disabled = not enabled


func _read_port(edit: LineEdit) -> int:
	var text := edit.text.strip_edges()
	if not text.is_valid_int():
		return -1
	var port := text.to_int()
	return port if port > 0 and port < 65536 else -1


func _is_valid_address(address: String) -> bool:
	if address == "localhost":
		return true
	if address.is_valid_ip_address():
		return true
	# simple host name check (letters, numbers, dots, dashes)
	var regex := RegEx.new()
	regex.compile("^[A-Za-z0-9.-]+$")
	return address.length() > 0 and regex.search(address) != null and address.contains(".")


func _on_host_pressed() -> void:
	var port := _read_port(_host_port_edit)
	if port == -1:
		show_error("Port must be a number between 1 and 65535")
		return
	_connect_error.text = ""
	_set_connect_buttons_enabled(false)
	var max_players: int = _max_players_option.get_selected_id()
	_max_players = max_players
	UISettings.set_value("player_name", get_player_name())
	show_connecting("Creating room on port %d..." % port)
	host_requested.emit(get_player_name(), port, max_players)


func _on_join_pressed() -> void:
	var address := _ip_edit.text.strip_edges()
	var port := _read_port(_join_port_edit)
	if not _is_valid_address(address):
		show_error("Please enter a valid IP address (example: 192.168.1.20)")
		return
	if port == -1:
		show_error("Port must be a number between 1 and 65535")
		return
	_connect_error.text = ""
	_set_connect_buttons_enabled(false)
	UISettings.set_value("player_name", get_player_name())
	show_connecting("Joining %s:%d..." % [address, port])
	join_requested.emit(get_player_name(), address, port)


func _on_ready_toggled(pressed: bool) -> void:
	_refresh_ready_button()
	UIAudio.play_sfx("ready" if pressed else "back")
	UIAnimator.pop(_ready_button, 1.12)
	ready_changed.emit(pressed)


func _on_start_pressed() -> void:
	if _start_button.disabled:
		return
	start_race_requested.emit()


func _on_room_max_selected(index: int) -> void:
	var value := _room_max_option.get_item_id(index)
	if value < _players.size():
		show_toast("There are already %d players in the room" % _players.size(), true)
		_room_max_option.select(_max_players - 2)
		return
	set_max_players(value)
	max_players_changed.emit(value)


func _on_disconnect_pressed() -> void:
	disconnect_requested.emit()
	reset_to_choose()


func _on_back_pressed() -> void:
	if _view != View.CHOOSE:
		disconnect_requested.emit()
	back_to_menu_requested.emit()
	if auto_navigate:
		UIRouter.go_to_main_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		UIAudio.play_sfx("back")
		_on_back_pressed()
