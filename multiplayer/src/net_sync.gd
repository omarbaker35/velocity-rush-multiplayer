extends Node
## Network sync for one host-simulated player. Add it as a child of the player
## and replicate `NetSync:net_state` (not `position`) in the player's
## MultiplayerSynchronizer.
##
## - Host: simulates each player from its owner's real inputs, in order, via
##   NetworkManager.take_inputs(), then records
##   [position, host_time, state, acknowledged input seq].
## - Owning client: predicts. Its input moves its own square at once. When the
##   host's state arrives, it rewinds to that state and replays the inputs the
##   host has not used yet, so a disagreement is corrected without lag.
## - Other clients: draw the square `delay` seconds in the past through a
##   SnapshotBuffer (interpolation).
##
## The parent player must provide:
##   peer_id: int                                    the peer that controls it
##   read_input() -> Array                           [direction: float, jump: bool]
##   step(direction: float, jump: bool, delta: float)   one tick of movement
##   capture_state() -> Array                        everything step() reads
##   restore_state(state: Array)
## step() must depend only on the state and the input, so a replay ends where
## the host ended.

const SnapshotBuffer := preload("res://multiplayer/src/snapshot_buffer.gd")
## Unacknowledged inputs kept for replay: two seconds at 60 ticks.
const HISTORY_MAX := 120
## A correction under this many pixels is rounding, not a disagreement.
const CORRECTION_EPSILON := 0.5

## Seconds other players are drawn behind the host. Keep it above the sync
## interval (Sync.replication_interval) so there are two snapshots to blend.
@export var delay := 0.05

## [position: Vector2, host_time: float, state: Array, acked_seq: int].
## Written by the host every physics tick, replicated to every peer.
var net_state: Array = []:
	set = _set_net_state

## Owner side, for debugging and tests: how often and how far the host's
## state disagreed with the prediction.
var corrections := 0
var largest_correction := 0.0

var _buffer := SnapshotBuffer.new()
## Set in _ready. The spawn state can arrive before that, which only happens
## on clients, so the defaults are right for it.
var _is_host := false
var _is_owner := false
var _seq := 0
## Owner: inputs sent but not yet acknowledged, as [seq, direction, jump].
var _history: Array = []
## Owner: the newest host state not yet applied, as [state, acked_seq].
var _pending: Array = []
var _acked_seq := 0
## Host: the last input seq simulated for this player.
var _host_acked_seq := 0
@onready var _target: Node2D = get_parent()


func _ready() -> void:
	_buffer.delay = delay
	_is_host = multiplayer.is_server()
	_is_owner = _target.peer_id == multiplayer.get_unique_id()


func _physics_process(delta: float) -> void:
	if _is_host:
		if _is_owner:
			_seq += 1
			var own: Array = _target.read_input()
			NetworkManager.send_input(_seq, own[0], own[1])
		for input: Dictionary in NetworkManager.take_inputs(_target.peer_id):
			_target.step(input.direction, input.jump, delta)
			_host_acked_seq = input.seq
		net_state = [_target.position, _now(), _target.capture_state(), _host_acked_seq]
	elif _is_owner:
		_reconcile(delta)
		_seq += 1
		var input: Array = _target.read_input()
		NetworkManager.send_input(_seq, input[0], input[1])
		_history.append([_seq, input[0], input[1]])
		if _history.size() > HISTORY_MAX:
			_history.pop_front()
		_target.step(input[0], input[1], delta)


func _process(_delta: float) -> void:
	if not _is_host and not _is_owner and not _buffer.is_empty():
		_target.position = _buffer.sample(_now())


## Rewind to the host's state, then replay what the host has not seen yet.
func _reconcile(delta: float) -> void:
	if _pending.is_empty():
		return
	var predicted := _target.position
	_target.restore_state(_pending[0])
	var acked: int = _pending[1]
	_pending = []
	while not _history.is_empty() and _history[0][0] <= acked:
		_history.pop_front()
	for entry: Array in _history:
		_target.step(entry[1], entry[2], delta)
	var error := predicted.distance_to(_target.position)
	if error > CORRECTION_EPSILON:
		corrections += 1
		largest_correction = maxf(largest_correction, error)


func _set_net_state(value: Array) -> void:
	net_state = value
	if _is_host or value.size() != 4:
		return
	if not (value[0] is Vector2) or not (value[1] is float) \
			or not (value[2] is Array) or not (value[3] is int):
		return
	if _is_owner:
		# The host only moves this player on our inputs (or by its own events,
		# which reach us with the next acknowledgement), so only a newer
		# acknowledgement is worth a rewind.
		if value[3] > _acked_seq:
			_acked_seq = value[3]
			_pending = [value[2], value[3]]
	else:
		_buffer.push(value[1], value[0], _now())


static func _now() -> float:
	return Time.get_ticks_usec() / 1_000_000.0
