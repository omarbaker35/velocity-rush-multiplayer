## RaceProgressBar - a horizontal track that shows every racer's progress.
## Works for 1 to 4 (or more) players. Drawn with _draw(), no textures needed.
class_name RaceProgressBar
extends Control

const TRACK_HEIGHT := 6.0
const MARKER_RADIUS := 9.0

## id -> { "progress": float, "avatar": int, "is_local": bool }
var _racers: Dictionary = {}


func _ready() -> void:
	custom_minimum_size.y = 34
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_racer(id: int, progress: float, avatar_index: int, is_local: bool = false) -> void:
	_racers[id] = {"progress": clampf(progress, 0.0, 1.0), "avatar": avatar_index, "is_local": is_local}
	queue_redraw()


func remove_racer(id: int) -> void:
	_racers.erase(id)
	queue_redraw()


func clear() -> void:
	_racers.clear()
	queue_redraw()


func _draw() -> void:
	var y := size.y / 2.0
	var left := MARKER_RADIUS
	var right := size.x - MARKER_RADIUS
	draw_rect(Rect2(left, y - TRACK_HEIGHT / 2.0, right - left, TRACK_HEIGHT), Color(UIPalette.NAVY, 0.8))
	draw_rect(Rect2(left, y - TRACK_HEIGHT / 2.0, right - left, TRACK_HEIGHT), Color(UIPalette.WHITE, 0.25), false, 2.0)
	# finish flag (checker)
	for i in 4:
		var c := UIPalette.WHITE if i % 2 == 0 else UIPalette.NAVY
		draw_rect(Rect2(right - 2, y - 12 + i * 6, 6, 6), c)
	# draw remote racers first, local player last (on top)
	var ids := _racers.keys()
	ids.sort_custom(func(a, b): return not _racers[a]["is_local"] and _racers[b]["is_local"])
	for id in ids:
		var racer: Dictionary = _racers[id]
		var x := lerpf(left, right, racer["progress"])
		var color := UIPalette.player_color(racer["avatar"])
		var radius := MARKER_RADIUS + (2.0 if racer["is_local"] else 0.0)
		draw_circle(Vector2(x, y), radius + 2.0, UIPalette.NAVY)
		draw_circle(Vector2(x, y), radius, color)
		if racer["is_local"]:
			draw_circle(Vector2(x, y), radius * 0.4, UIPalette.WHITE)
