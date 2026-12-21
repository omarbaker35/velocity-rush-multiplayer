class_name OffscreenCull
## Pauses a canvas item's _process (its per-frame animation + redraw) while it is off screen.
## Purely visual: simulation state advances through Level.step()/update_world(), never _process.
## On a headless server nothing is ever "on screen", so decorative animation costs nothing there.

static func attach(item: CanvasItem, rect: Rect2) -> void:
	var n := VisibleOnScreenNotifier2D.new()
	n.rect = rect
	item.set_process(false)
	n.screen_entered.connect(item.set_process.bind(true))
	n.screen_exited.connect(item.set_process.bind(false))
	item.add_child(n, false, Node.INTERNAL_MODE_BACK)
