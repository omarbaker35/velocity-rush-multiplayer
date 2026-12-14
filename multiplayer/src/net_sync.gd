
extends Node
## Host-authoritative movement and gameplay synchronization.

const SnapshotBuffer := preload("res://multiplayer/src/snapshot_buffer.gd")

const HISTORY_MAX := 120
const CORRECTION_EPSILON := 0.5

@export var delay := 0.05

var net_state: Array = []:
	set = _set_net_state

var corrections := 0
var largest_correction := 0.0

var _buffer := SnapshotBuffer.new()

var _is_host := false
var _is_owner := false

var _seq := 0
var _history: Array = []
var _pending: Array = []

var _acked_seq := 0
var _host_acked_seq := 0

var _last_revision := -1

@onready var _target: Node2D = get_parent()


func _ready() -> void:

	_buffer.delay = delay

	_is_host = multiplayer.is_server()

	_is_owner = (
		_target.peer_id == multiplayer.get_unique_id()
	)


# ==========================================
# Movement synchronization
# ==========================================

func _physics_process(delta: float) -> void:

	if _is_host:

		if _is_owner:

			_seq += 1

			var own: Array = _target.read_input()

			NetworkManager.send_input(
				_seq,
				own[0],
				own[1]
			)

		for input: Dictionary in NetworkManager.take_inputs(_target.peer_id):

			_target.step(
				input.direction,
				input.jump,
				delta
			)

			_host_acked_seq = input.seq

		net_state = [
			_target.position,
			_now(),
			_target.capture_state(),
			_host_acked_seq
		]

	elif _is_owner:

		_reconcile(delta)

		_seq += 1

		var input: Array = _target.read_input()

		NetworkManager.send_input(
			_seq,
			input[0],
			input[1]
		)

		_history.append([
			_seq,
			input[0],
			input[1]
		])

		if _history.size() > HISTORY_MAX:

			_history.pop_front()

		_target.step(
			input[0],
			input[1],
			delta
		)


# ==========================================
# Remote player interpolation
# ==========================================

func _process(_delta: float) -> void:

	if not _is_host and not _is_owner:

		if not _buffer.is_empty():

			_target.position = _buffer.sample(
				_now()
			)


# ==========================================
# Client prediction and reconciliation
# ==========================================

func _reconcile(delta: float) -> void:

	if _pending.is_empty():
		return

	var predicted := _target.position

	var state: Array = _pending[0]
	var acked: int = _pending[1]

	_pending = []

	_target.restore_state(state)

	while not _history.is_empty() and _history[0][0] <= acked:

		_history.pop_front()

	for entry: Array in _history:

		_target.step(
			entry[1],
			entry[2],
			delta
		)

	var error := predicted.distance_to(
		_target.position
	)

	if error > CORRECTION_EPSILON:

		corrections += 1

		largest_correction = maxf(
			largest_correction,
			error
		)


# ==========================================
# Receive authoritative network state
# ==========================================

func _set_net_state(value: Array) -> void:

	net_state = value

	if _is_host or value.size() != 4:
		return

	if not (value[0] is Vector2):
		return

	if not (value[1] is float):
		return

	if not (value[2] is Array):
		return

	if not (value[3] is int):
		return

	var state: Array = value[2]

	if state.is_empty():
		return

	if not is_instance_valid(_target):
		return

	var changed_revision := false

	# Synchronize gameplay data only when
	# the player provides the full gameplay state.
	if state.size() == 11:

		var revision := int(state[10])

		_target.lives = int(state[5])
		_target.rings = int(state[6])
		_target.checkpoint_index = int(state[7])

		_target.race_finished = bool(state[8])
		_target.eliminated = bool(state[9])

		if _last_revision == -1:

			_last_revision = revision

		elif revision != _last_revision:

			changed_revision = true

			_last_revision = revision

			_target.restore_state(state)

			# Reset interpolation after respawn.
			_buffer = SnapshotBuffer.new()
			_buffer.delay = delay

	# Prediction also supports the simplified
	# player state used by automated tests.
	if _is_owner:

		if value[3] > _acked_seq or changed_revision:

			_acked_seq = maxi(
				_acked_seq,
				int(value[3])
			)

			_pending = [
				state,
				value[3]
			]

	else:

		_buffer.push(
			value[1],
			value[0],
			_now()
		)


static func _now() -> float:

	return Time.get_ticks_usec() / 1_000_000.0
