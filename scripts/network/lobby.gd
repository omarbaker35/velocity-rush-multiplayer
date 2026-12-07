extends Control
## Placeholder lobby UI. Role 1 can restyle it; all logic lives in NetworkManager.

const LEVEL := preload("res://scenes/levels/TestLevel.tscn")

var _level: Node

@onready var name_input: LineEdit = %NameInput
@onready var address_input: LineEdit = %AddressInput
@onready var host_button: Button = %HostButton
@onready var join_button: Button = %JoinButton
@onready var player_list: ItemList = %PlayerList
@onready var ready_button: Button = %ReadyButton
@onready var start_button: Button = %StartButton
@onready var leave_button: Button = %LeaveButton
@onready var status_label: Label = %StatusLabel


func _ready() -> void:
	host_button.pressed.connect(_on_host_pressed)
	join_button.pressed.connect(_on_join_pressed)
	ready_button.toggled.connect(NetworkManager.set_ready)
	start_button.pressed.connect(NetworkManager.start_match)
	leave_button.pressed.connect(_on_leave_pressed)

	NetworkManager.players_changed.connect(_refresh)
	NetworkManager.connection_succeeded.connect(_set_status.bind("Connected."))
	NetworkManager.connection_failed.connect(_on_session_ended.bind("Connection failed."))
	NetworkManager.server_closed.connect(_on_session_ended.bind("Host closed the game."))
	NetworkManager.match_started.connect(_on_match_started)
	NetworkManager.match_ended.connect(_on_match_ended)

	_set_connected(false)
	_refresh()


func _on_host_pressed() -> void:
	var error := NetworkManager.host_game(name_input.text)
	if error != OK:
		_set_status("Could not host: %s" % error_string(error))
		return
	_set_connected(true)
	_set_status("Hosting on port %d." % NetworkManager.DEFAULT_PORT)


func _on_join_pressed() -> void:
	var address := address_input.text.strip_edges()
	if address.is_empty():
		address = "127.0.0.1"
	var error := NetworkManager.join_game(name_input.text, address)
	if error != OK:
		_set_status("Could not join: %s" % error_string(error))
		return
	_set_connected(true)
	_set_status("Connecting to %s..." % address)


func _on_leave_pressed() -> void:
	NetworkManager.leave_game()
	_on_session_ended("Left the lobby.")


func _on_session_ended(message: String) -> void:
	_set_connected(false)
	_set_status(message)


func _on_match_started(match_seed: int) -> void:
	ready_button.disabled = true
	start_button.disabled = true
	_set_status("Match started (seed %d)." % match_seed)
	# Added right away, with the same path on every peer, so that the host's
	# spawn messages (which arrive after the start RPC) find the spawner.
	_level = LEVEL.instantiate()
	get_tree().root.add_child(_level)
	hide()


func _on_match_ended() -> void:
	if _level:
		_level.get_parent().remove_child(_level)
		_level.queue_free()
		_level = null
	show()


func _set_connected(connected: bool) -> void:
	host_button.disabled = connected
	join_button.disabled = connected
	name_input.editable = not connected
	address_input.editable = not connected
	ready_button.disabled = true
	ready_button.set_pressed_no_signal(false)
	leave_button.disabled = not connected


func _refresh() -> void:
	player_list.clear()
	for id: int in NetworkManager.players:
		var player: Dictionary = NetworkManager.players[id]
		var tags := " (host)" if id == 1 else ""
		if player.ready:
			tags += " - ready"
		player_list.add_item(player.name + tags)
	ready_button.disabled = NetworkManager.in_match \
			or not NetworkManager.players.has(multiplayer.get_unique_id())
	start_button.disabled = not NetworkManager.can_start()


func _set_status(message: String) -> void:
	status_label.text = message
