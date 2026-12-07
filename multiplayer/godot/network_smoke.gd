extends Node


func _ready() -> void:
	var net: Node = get_node("/root/NetworkManager")
	var error = net.host_game("Host")
	if error != OK:
		push_error(str(error))
		get_tree().quit(1)
		return
	if not net.players.has(1):
		push_error("host was not registered")
		get_tree().quit(1)
		return
	net.set_ready(true)
	if net.can_start():
		push_error("a solo lobby must not be startable")
		get_tree().quit(1)
		return
	net.leave_game()
	if not net.players.is_empty():
		push_error("leave did not clear the lobby")
		print("NET_FAIL")
		get_tree().quit(1)
		return
	print("NET_OK")
	get_tree().quit(0)
