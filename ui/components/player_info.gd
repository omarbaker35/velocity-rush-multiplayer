extends HBoxContainer
## Compact player row used by the menu roster and the live lobby.


func set_player(player: Dictionary) -> void:
	$NameLabel.text = str(player.get("name", "Player"))
	$RoleLabel.text = "host" if bool(player.get("host", false)) else "player"
	$ReadyLabel.text = "ready" if bool(player.get("ready", false)) else "not ready"
