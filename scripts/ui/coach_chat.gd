## AI Coach chat window (visual interface only).
## Role 1 (UI). The AI Integration Engineer (Role 4) connects the real LLM:
##
##   coach_chat.message_submitted.connect(func(text):
##       coach_chat.set_loading(true)
##       AIService.ask(text)             # NobodyWho / HTTPRequest - Role 4's code
##   )
##   AIService.reply_received.connect(func(reply):
##       coach_chat.set_loading(false)
##       coach_chat.add_coach_message(reply)
##   )
##   AIService.request_failed.connect(func(err): coach_chat.show_error(err))
##
## The MockCoach child node gives fake replies for standalone testing.
class_name CoachChat
extends UIScreen

## Player pressed Send (text is already trimmed and not empty).
signal message_submitted(text: String)
## Player pressed Retry on the error banner. Contains the last message.
signal retry_requested(last_message: String)
signal opened
signal closed

const BUBBLE_SCENE := preload("res://scenes/ui/components/ChatBubble.tscn")
const MAX_MESSAGE_LENGTH := 200
const MAX_HISTORY := 60

## Tips used when the AI is offline (fallback - no network needed).
const OFFLINE_TIPS := [
	"Hold your speed on the downhill slopes - they give you free momentum!",
	"Blue boost pads with arrows push you forward. Line them up!",
	"Spikes and lava are hazards. Jump early, not late.",
	"Collect rings: they protect you when you get hit.",
	"Wooden platforms are one-way - you can jump up through them.",
	"In multiplayer, the pause menu does not stop the race. Keep moving!",
]

@export var use_mock_responder: bool = true
@export var start_open: bool = false

@onready var _window: PanelContainer = %ChatWindow
@onready var _status_dot: ColorRect = %StatusDot
@onready var _status_label: Label = %StatusLabel
@onready var _close_button: Button = %CloseButton
@onready var _offline_banner: PanelContainer = %OfflineBanner
@onready var _offline_label: Label = %OfflineLabel
@onready var _error_banner: PanelContainer = %ErrorBanner
@onready var _error_label: Label = %ErrorLabel
@onready var _retry_button: Button = %RetryButton
@onready var _scroll: ScrollContainer = %MessageScroll
@onready var _message_list: VBoxContainer = %MessageList
@onready var _typing_row: Control = %TypingRow
@onready var _typing_label: Label = %TypingLabel
@onready var _suggestions: HFlowContainer = %Suggestions
@onready var _input: LineEdit = %MessageInput
@onready var _send_button: Button = %SendButton
@onready var _char_count: Label = %CharCount

var _is_open: bool = false
var _is_loading: bool = false
var _is_offline: bool = false
var _last_player_message: String = ""
var _history: Array[Dictionary] = []   # { "sender": "player"/"coach"/"system", "text": String }
var _typing_tween: Tween
var _dots: int = 0
var _dot_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	setup_button_feedback()
	_close_button.set_meta("sfx", "back")
	_send_button.set_meta("sfx", "")
	_input.max_length = MAX_MESSAGE_LENGTH
	_close_button.pressed.connect(close)
	_send_button.pressed.connect(_submit)
	_input.text_submitted.connect(func(_t: String): _submit())
	_input.text_changed.connect(_on_text_changed)
	_retry_button.pressed.connect(_on_retry)
	for chip in _suggestions.get_children():
		if chip is Button:
			chip.pressed.connect(_on_suggestion.bind(chip.text))
	var mock := get_node_or_null("MockCoach")
	if mock:
		if use_mock_responder:
			mock.call("attach", self)
		else:
			mock.queue_free()
	_error_banner.hide()
	_offline_banner.hide()
	_typing_row.hide()
	_on_text_changed("")
	_update_status()
	add_coach_message("Hi! I'm Coach Velo. Ask me anything about racing, rings or this level!")
	if start_open:
		open()
	else:
		hide()


func _process(delta: float) -> void:
	if not _is_loading:
		return
	_dot_timer += delta
	if _dot_timer > 0.35:
		_dot_timer = 0.0
		_dots = (_dots + 1) % 4
		_typing_label.text = "Coach Velo is thinking" + ".".repeat(_dots)


# ================================================================== PUBLIC API

func open() -> void:
	if _is_open:
		return
	_is_open = true
	show()
	var target_x := _window.position.x
	_window.position.x = target_x + 420.0
	var tween := create_tween()
	tween.tween_property(_window, "position:x", target_x, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_input.grab_focus()
	_scroll_to_bottom()
	opened.emit()


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	_input.release_focus()
	var start_x := _window.position.x
	var tween := create_tween()
	tween.tween_property(_window, "position:x", start_x + 420.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(hide)
	tween.tween_callback(func(): _window.position.x = start_x)
	closed.emit()


func toggle() -> void:
	if _is_open:
		close()
	else:
		open()


func is_open() -> bool:
	return _is_open


func add_player_message(text: String) -> void:
	_add_bubble(ChatBubble.Sender.PLAYER, text, "player")


func add_coach_message(text: String) -> void:
	_add_bubble(ChatBubble.Sender.COACH, text, "coach")
	if _is_open and is_inside_tree() and _history.size() > 1:
		UIAudio.play_sfx("chat_receive")


func add_system_message(text: String) -> void:
	_add_bubble(ChatBubble.Sender.SYSTEM, text, "system")


## Show the "thinking..." indicator and block sending while waiting.
func set_loading(loading: bool) -> void:
	_is_loading = loading
	_typing_row.visible = loading
	_dots = 0
	_typing_label.text = "Coach Velo is thinking"
	if loading:
		clear_error()
		_scroll_to_bottom()
	_on_text_changed(_input.text)
	_update_status()


## Show an error banner (e.g. timeout). can_retry shows the Retry button.
func show_error(message: String, can_retry: bool = true) -> void:
	set_loading(false)
	_error_label.text = message
	_retry_button.visible = can_retry and _last_player_message != ""
	_error_banner.show()
	UIAnimator.shake(_window, 6.0)
	UIAudio.play_sfx("error")
	_update_status()


func clear_error() -> void:
	_error_banner.hide()


## Offline fallback: the chat still answers with local tips.
func set_offline(offline: bool, reason: String = "AI coach is offline. Showing quick tips instead.") -> void:
	_is_offline = offline
	_offline_banner.visible = offline
	_offline_label.text = reason
	if offline:
		set_loading(false)
		clear_error()
	_update_status()


func is_offline() -> bool:
	return _is_offline


func clear_history() -> void:
	_history.clear()
	for child in _message_list.get_children():
		child.queue_free()


## Returns a copy of the conversation (useful for Role 4 to send context to the LLM).
func get_history() -> Array[Dictionary]:
	return _history.duplicate(true)


# ================================================================== internal
func _submit() -> void:
	var text := _input.text.strip_edges()
	if text == "" or _is_loading:
		return
	_input.clear()
	_on_text_changed("")
	_last_player_message = text
	add_player_message(text)
	UIAudio.play_sfx("chat_send")
	if _is_offline:
		# Fallback answer without any AI call.
		add_coach_message("(offline tip) " + OFFLINE_TIPS[randi() % OFFLINE_TIPS.size()])
		return
	message_submitted.emit(text)


func _on_retry() -> void:
	clear_error()
	if _last_player_message != "":
		retry_requested.emit(_last_player_message)


func _on_suggestion(text: String) -> void:
	_input.text = text
	_submit()


func _on_text_changed(text: String) -> void:
	_char_count.text = "%d/%d" % [text.length(), MAX_MESSAGE_LENGTH]
	_send_button.disabled = text.strip_edges() == "" or _is_loading


func _add_bubble(sender: int, text: String, sender_name: String) -> void:
	_history.append({"sender": sender_name, "text": text})
	if _history.size() > MAX_HISTORY:
		_history.pop_front()
		var oldest := _message_list.get_child(0)
		if oldest:
			oldest.queue_free()
	var bubble: ChatBubble = BUBBLE_SCENE.instantiate()
	bubble.setup(sender, text)
	_message_list.add_child(bubble)
	_scroll_to_bottom()


func _scroll_to_bottom() -> void:
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func _update_status() -> void:
	var text := "ONLINE"
	var color := UIPalette.GREEN
	if _is_offline:
		text = "OFFLINE"
		color = UIPalette.MUTED
	elif _is_loading:
		text = "THINKING..."
		color = UIPalette.GOLD
	elif _error_banner.visible:
		text = "ERROR"
		color = UIPalette.RED
	_status_label.text = text
	_status_label.add_theme_color_override("font_color", color)
	_status_dot.color = color


func _unhandled_input(event: InputEvent) -> void:
	if _is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
