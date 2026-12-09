## UIScreen - base class for every Velocity Rush screen and overlay.
## Gives all buttons the same hover/press feedback + sounds, and stores the
## `auto_navigate` switch used for standalone testing.
##
## auto_navigate = true  -> the screen changes scenes by itself (standalone test / demo).
## auto_navigate = false -> the screen ONLY emits signals; Role 2 decides what happens.
class_name UIScreen
extends Control

@export var auto_navigate: bool = true
@export var play_entrance_animation: bool = true

const HOVER_SCALE := Vector2(1.05, 1.05)
const PRESS_SCALE := Vector2(0.94, 0.94)


## Call this from _ready() of the child screen.
func setup_button_feedback(root: Node = self) -> void:
	for button in find_buttons(root):
		add_button_feedback(button)


func add_button_feedback(button: BaseButton) -> void:
	if button.has_meta("vr_feedback"):
		return
	button.set_meta("vr_feedback", true)
	button.mouse_entered.connect(_on_button_hover.bind(button, true))
	button.mouse_exited.connect(_on_button_hover.bind(button, false))
	button.focus_entered.connect(_on_button_focus.bind(button, true))
	button.focus_exited.connect(_on_button_focus.bind(button, false))
	button.button_down.connect(_on_button_down.bind(button))
	button.button_up.connect(_on_button_up.bind(button))
	button.pressed.connect(_on_button_pressed_sound.bind(button))


func find_buttons(root: Node) -> Array[BaseButton]:
	var result: Array[BaseButton] = []
	for child in root.get_children():
		if child is BaseButton:
			result.append(child)
		result.append_array(find_buttons(child))
	return result


func _scale_button(button: BaseButton, target: Vector2, duration: float) -> void:
	if button.has_meta("vr_tween"):
		var old: Tween = button.get_meta("vr_tween")
		if old and old.is_valid():
			old.kill()
	button.pivot_offset = button.size / 2.0
	var tween := button.create_tween()
	tween.tween_property(button, "scale", target, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	button.set_meta("vr_tween", tween)


func _on_button_hover(button: BaseButton, hovered: bool) -> void:
	if button.disabled:
		return
	_scale_button(button, HOVER_SCALE if hovered else Vector2.ONE, 0.15)
	if hovered:
		UIAudio.play_sfx("hover", 0.05)


func _on_button_focus(button: BaseButton, focused: bool) -> void:
	if button.disabled or button.is_hovered():
		return
	_scale_button(button, HOVER_SCALE if focused else Vector2.ONE, 0.15)


func _on_button_down(button: BaseButton) -> void:
	if not button.disabled:
		_scale_button(button, PRESS_SCALE, 0.06)


func _on_button_up(button: BaseButton) -> void:
	_scale_button(button, HOVER_SCALE if button.is_hovered() else Vector2.ONE, 0.12)


## Buttons can choose their sound with metadata "sfx" (e.g. "back", "confirm").
func _on_button_pressed_sound(button: BaseButton) -> void:
	var sound: String = button.get_meta("sfx", "click")
	if sound != "":
		UIAudio.play_sfx(sound)
