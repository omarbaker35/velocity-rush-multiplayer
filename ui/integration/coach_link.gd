extends Node
## Child of the Role 1 CoachChat. Sends player questions through AIService
## (backend POST /api/coach -> agent) and shows the answer. Added by ServiceBridge.

## Recent chat lines sent to the agent as context.
const HISTORY_LINES := 6

var _chat: CoachChat
var _pending := false
var _last_failure := ""


func _ready() -> void:
	_chat = get_parent() as CoachChat
	_chat.message_submitted.connect(_ask)
	_chat.retry_requested.connect(_ask)
	AIService.reply_received.connect(_on_reply)
	AIService.request_failed.connect(_on_failed)


func _ask(text: String) -> void:
	_pending = true
	_last_failure = ""
	_chat.set_loading(true)
	AIService.ask(text, _context())


func _on_reply(text: String, provider: String) -> void:
	if not _pending:
		return  # Another chat asked.
	_pending = false
	_chat.set_loading(false)
	_chat.add_coach_message(text)
	if provider == "offline-fallback":
		_chat.show_error("Coach service unreachable (%s). That was an offline tip." % _last_failure)


func _on_failed(message: String) -> void:
	if not _pending:
		return
	_last_failure = message
	# AIService normally follows a failure with a fallback reply in the same
	# frame. If none came (for example "still answering"), unblock the chat.
	_check_stalled.call_deferred(message)


func _check_stalled(message: String) -> void:
	if _pending:
		_pending = false
		_chat.show_error(message)


func _context() -> Dictionary:
	var history := _chat.get_history()
	return {
		"phase": str(GameState.Phase.keys()[GameState.phase]).to_lower(),
		"mode": "multiplayer" if UIRouter.is_multiplayer() else "single_player",
		"history": history.slice(maxi(history.size() - HISTORY_LINES, 0)),
	}
