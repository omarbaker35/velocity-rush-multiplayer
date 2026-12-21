extends Node
## Records a hands-free ORBIT demo: opens the assistant, asks real questions, waits for answers.
##   godot --path game -- --ai-demo

const QUESTIONS := [
	"How do I pull off a Charge Roll?",
	"Bolt or Umbra — who suits my style?",
	"Where are the secrets in Solar Shores?",
	"كيف أحسب نقاط السباق؟",
]

func _ready() -> void:
	await get_tree().create_timer(0.6, true, false, true).timeout
	await Router.goto(&"main_menu", {}, false)
	await get_tree().create_timer(2.0, true, false, true).timeout
	await Router.goto(&"ai_chat", {}, false)
	await get_tree().create_timer(1.4, true, false, true).timeout
	var screen := Router.current
	if screen == null or not screen.has_method("_submit"):
		push_error("ai demo: chat screen missing")
		get_tree().quit(1)
		return
	if screen.has_method("_clear_history"):
		screen._clear_history()
		await get_tree().create_timer(1.0, true, false, true).timeout
	for q in QUESTIONS:
		await screen._submit(q)
		await get_tree().create_timer(2.8, true, false, true).timeout
	await get_tree().create_timer(1.6, true, false, true).timeout
	get_tree().quit()
