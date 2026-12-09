## Animated retro background used by menu screens.
## The AnimationPlayer in MenuBackground.tscn scrolls the speed lines.
## This script adds a slow parallax drift to the mountain/hill layers with Tweens.
extends Control

@export var drift_amount: float = 24.0
@export var drift_time: float = 6.0

@onready var _mountains: TextureRect = $Mountains
@onready var _hills: TextureRect = $Hills
@onready var _animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_animation_player.play("speed_lines")
	_start_drift(_mountains, drift_amount * 0.5, drift_time * 1.5)
	_start_drift(_hills, drift_amount, drift_time)


func _start_drift(layer: Control, amount: float, time: float) -> void:
	var start_x := layer.position.x
	var tween := create_tween().set_loops()
	tween.tween_property(layer, "position:x", start_x - amount, time).set_trans(Tween.TRANS_SINE)
	tween.tween_property(layer, "position:x", start_x, time).set_trans(Tween.TRANS_SINE)
