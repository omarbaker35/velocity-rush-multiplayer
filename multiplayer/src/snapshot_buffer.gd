extends RefCounted
## Snapshot interpolation for one replicated position.
##
## The host stamps each position with its own clock. A client stores the
## snapshots and draws the object `delay` seconds in the past, blending between
## the two snapshots around that moment. Late or lost packets fall inside the
## buffer instead of showing up as stutter.
##
## Pure logic: times are passed in, so tests can feed jitter and packet loss.

## How far behind the newest snapshot the client draws, in seconds.
## Larger hides more jitter and loss; smaller feels more responsive.
var delay := 0.05
## A jump longer than this between two snapshots is a teleport: snap, don't slide.
var teleport_distance := 200.0
## How fast the clock offset follows a lasting rise in latency (per snapshot).
var offset_drift := 0.01

const CAPACITY := 32

var _times := PackedFloat64Array()
var _values: Array[Vector2] = []
## local clock minus host clock, from the least delayed snapshots seen.
var _offset := 0.0


func is_empty() -> bool:
	return _times.is_empty()


func push(host_time: float, value: Vector2, local_time: float) -> void:
	if not _times.is_empty() and host_time <= _times[-1]:
		return  # duplicate or out of order
	var offset := local_time - host_time
	if _times.is_empty() or offset < _offset:
		# A faster packet: this is closer to the true clock offset.
		_offset = offset
	else:
		# Packets keep arriving later: latency went up, follow it slowly.
		_offset += (offset - _offset) * offset_drift
	_times.append(host_time)
	_values.append(value)
	if _times.size() > CAPACITY:
		_times.remove_at(0)
		_values.remove_at(0)


## The position to draw at `local_time`.
func sample(local_time: float) -> Vector2:
	if _times.is_empty():
		return Vector2.ZERO
	var render_time := local_time - _offset - delay
	if render_time <= _times[0]:
		return _values[0]
	var last := _times.size() - 1
	if render_time >= _times[last]:
		return _values[last]  # no newer data yet: hold, never guess past a wall
	var i := _times.bsearch(render_time, false) - 1
	var from := _values[i]
	var to := _values[i + 1]
	if from.distance_to(to) > teleport_distance:
		return to
	var weight := (render_time - _times[i]) / (_times[i + 1] - _times[i])
	return from.lerp(to, weight)
