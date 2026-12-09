## ChatBubble - one message in the AI Coach chat.
class_name ChatBubble
extends HBoxContainer

enum Sender { PLAYER, COACH, SYSTEM }

@onready var _left_spacer: Control = $LeftSpacer
@onready var _right_spacer: Control = $RightSpacer
@onready var _bubble: PanelContainer = $Bubble
@onready var _sender_label: Label = %SenderLabel
@onready var _text_label: Label = %TextLabel

var _sender: int = Sender.PLAYER
var _text: String = ""


func setup(sender: int, text: String) -> void:
	_sender = sender
	_text = text
	if is_node_ready():
		_apply()


func _ready() -> void:
	_apply()
	UIAnimator.fade_in(self, 0.2)


func _apply() -> void:
	_text_label.text = _text
	match _sender:
		Sender.PLAYER:
			_bubble.theme_type_variation = &"BubblePlayer"
			_sender_label.text = "YOU"
			_left_spacer.visible = true
			_right_spacer.visible = false
			_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		Sender.COACH:
			_bubble.theme_type_variation = &"BubbleCoach"
			_sender_label.text = "COACH VELO"
			_left_spacer.visible = false
			_right_spacer.visible = true
		Sender.SYSTEM:
			_bubble.theme_type_variation = &"BubbleSystem"
			_sender_label.visible = false
			_left_spacer.visible = true
			_right_spacer.visible = true
			_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_text_label.add_theme_color_override("font_color", UIPalette.MUTED)
			_text_label.add_theme_font_size_override("font_size", 13)
