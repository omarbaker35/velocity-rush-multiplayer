class_name SecretZone
extends Entity
## Hidden-wall region. Looks solid; fades out when the local player steps inside.

var size := Vector2(32, 32)

func _ready() -> void:
	add_rect(size, size / 2.0)

func touch(player: Player, first: bool) -> void:
	if first and player.is_local and not player.replaying and level:
		level.reveal_secret(self)
