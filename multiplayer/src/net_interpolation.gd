extends Node
## Smooth position replication for a host-simulated Node2D.
##
## Add as a child of the player and replicate `net_state` (not `position`) in
## the player's MultiplayerSynchronizer. The host records [position, host time]
## every physics tick; clients draw the parent through a SnapshotBuffer.

const SnapshotBuffer := preload("res://multiplayer/src/snapshot_buffer.gd")

## Seconds clients draw behind the host. Keep it above the sync interval
## (Sync.replication_interval) so there are always two snapshots to blend.
@export var delay := 0.05

## [position: Vector2, host_time: float]. Written by the host, replicated.
var net_state: Array = []:
	set = _set_net_state

var _buffer := SnapshotBuffer.new()
## Set in _ready. The spawn state can arrive before that, which only happens
## on clients, so the default (false) is right for it.
var _is_host := false
@onready var _target: Node2D = get_parent()


func _ready() -> void:
	_buffer.delay = delay
	_is_host = multiplayer.is_server()


func _physics_process(_delta: float) -> void:
	# The parent processes first, so this records the position after its move.
	if _is_host:
		net_state = [_target.position, _now()]


func _process(_delta: float) -> void:
	if not _is_host and not _buffer.is_empty():
		_target.position = _buffer.sample(_now())


func _set_net_state(value: Array) -> void:
	net_state = value
	if _is_host or value.size() != 2:
		return
	if not (value[0] is Vector2) or not (value[1] is float):
		return
	_buffer.push(value[1], value[0], _now())


static func _now() -> float:
	return Time.get_ticks_usec() / 1_000_000.0
