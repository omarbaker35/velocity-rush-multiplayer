## SceneTransition - fade-to-black transition between scenes.
## Usage:  SceneTransition.change_scene("res://scenes/ui/Lobby.tscn")
##
## It creates itself the first time it is used and lives under the root
## window, so it does NOT need an Autoload entry in project.godot.
## (If the team prefers an Autoload, see docs/PROJECT_SETTINGS_PROPOSAL.md.)
class_name SceneTransition
extends CanvasLayer

const FADE_COLOR := Color("0B1030")

static var _instance: SceneTransition

var _rect: ColorRect
var _busy: bool = false


## Fade out, change scene, fade in.
static func change_scene(scene_path: String, duration: float = 0.3) -> void:
	_get_instance().fade_to_scene(scene_path, duration)


## Only fade (for example to hide a loading step). Returns when fully black.
static func is_busy() -> bool:
	return is_instance_valid(_instance) and _instance._busy


static func _get_instance() -> SceneTransition:
	if not is_instance_valid(_instance):
		_instance = SceneTransition.new()
		_instance.name = "SceneTransition"
		var tree := Engine.get_main_loop() as SceneTree
		tree.root.add_child.call_deferred(_instance)
	return _instance


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = FADE_COLOR
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.modulate.a = 0.0
	add_child(_rect)


func fade_to_scene(scene_path: String, duration: float) -> void:
	if _busy:
		return
	if not ResourceLoader.exists(scene_path):
		push_error("SceneTransition: scene not found: " + scene_path)
		return
	_busy = true
	if not is_inside_tree():
		await ready
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP  # block clicks during the fade
	UIAudio.play_sfx("whoosh")
	var tween := create_tween()
	tween.tween_property(_rect, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_QUAD)
	await tween.finished

	# A single-player pause may have paused the tree - always unpause when leaving.
	get_tree().paused = false
	var error := get_tree().change_scene_to_file(scene_path)
	if error != OK:
		push_error("SceneTransition: could not change scene (error %d)" % error)
	await get_tree().process_frame
	await get_tree().process_frame

	tween = create_tween()
	tween.tween_property(_rect, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_QUAD)
	await tween.finished
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
