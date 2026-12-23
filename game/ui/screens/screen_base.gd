class_name ScreenBase
extends Control
## Common menu screen: animated background, safe-area margin container, back handling (Esc / B).

var content: MarginContainer
var background: MenuBackground

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## Scene-backed screens already contain "Background" and "Content" (see ui/scenes/*.tscn); screens
## created straight from their script get them built here.
func _enter_tree() -> void:
	background = get_node_or_null("Background") as MenuBackground
	content = get_node_or_null("Content") as MarginContainer
	if background == null:
		background = MenuBackground.new()
		background.name = "Background"
		add_child(background)
		move_child(background, 0)
	if content == null:
		content = MarginContainer.new()
		content.name = "Content"
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for side in ["left", "right"]:
			content.add_theme_constant_override("margin_" + side, 64)
		content.add_theme_constant_override("margin_top", 40)
		content.add_theme_constant_override("margin_bottom", 36)
		add_child(content)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		on_back()

## Override for custom back behaviour.
func on_back() -> void:
	Audio.sfx(&"ui_back")
	Router.back()

## Scene-backed screens: hook up the BACK button that lives in the scene.
func wire_back(b: Button) -> void:
	UiKit.hook_small_button(b)
	b.pressed.connect(on_back)

func back_button() -> Button:
	var b := UiKit.small_button("‹  BACK")
	b.pressed.connect(on_back)
	return b

## Focus the first focusable control so keyboard/gamepad navigation works immediately.
func focus_first(node: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(node) and node.is_visible_in_tree():
		node.grab_focus()
