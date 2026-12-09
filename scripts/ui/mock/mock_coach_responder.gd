## *** MOCK AI - NOT THE REAL LLM ***
## Gives canned answers so the Coach Chat UI can be tested alone.
## Role 4 replaces this with the NobodyWho / HTTPRequest implementation.
##
## Test tricks (type these in the chat):
##   "error"   -> shows the error state with Retry
##   "offline" -> switches to offline fallback mode
##   "online"  -> back online
extends Node

const REPLIES := [
	"Keep your momentum through the slopes - don't brake at the bottom!",
	"Try jumping just before the spikes. Early jumps are safer at high speed.",
	"The boost pads give a big speed bonus. Hit them in a straight line.",
	"If you're behind in multiplayer, look for the high platforms - they are shortcuts.",
	"Rings protect you. If you have zero rings, play it safe for a while.",
]

@export var reply_delay: float = 1.2

var _chat: CoachChat
var _reply_index: int = 0


func attach(chat: CoachChat) -> void:
	_chat = chat
	_chat.message_submitted.connect(_on_message)
	_chat.retry_requested.connect(_on_message)
	print("[MockCoach] MOCK AI replies active - for UI testing only.")


func _on_message(text: String) -> void:
	var lower := text.to_lower()
	if lower == "offline":
		_chat.set_offline(true)
		_chat.add_system_message("Mock: switched to offline mode")
		return
	if lower == "online":
		_chat.set_offline(false)
		_chat.add_system_message("Mock: back online")
		return
	_chat.set_loading(true)
	await get_tree().create_timer(reply_delay).timeout
	if lower == "error":
		_chat.show_error("The coach took too long to answer (mock timeout).")
		return
	_chat.set_loading(false)
	_chat.add_coach_message(REPLIES[_reply_index % REPLIES.size()])
	_reply_index += 1
