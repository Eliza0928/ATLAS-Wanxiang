extends SceneTree

var failed := false
func _initialize(): run.call_deferred()

func verify(condition: bool, message: String):
	if condition: print("PASS ",message)
	else:
		push_error(message)
		failed = true

func tap(code: Key):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event)

func run():
	var game = load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var menu = game.pause_menu
	tap(KEY_ESCAPE)
	verify(paused and menu.visible and not game.hud.is_visible_in_tree(), "Esc pauses and clears the HUD")
	var before: float = game.clock
	tap(KEY_T)
	tap(KEY_TAB)
	await process_frame
	await process_frame
	verify(game.clock == before and game.world == 1 and not game.wrist_terminal.active, "Pause freezes the simulation and blocks room controls")
	menu.leave_button.pressed.emit()
	verify(paused and menu.pending == "quit", "Exit needs a second action")
	tap(KEY_ESCAPE)
	verify(not paused and not menu.visible and game.hud.is_visible_in_tree(), "Escape cancels safely")
	tap(KEY_R)
	verify(paused and menu.pending == "reset", "R asks before resetting")
	menu.resume_button.pressed.emit()
	verify(not paused and not menu.visible,"Resume after R")
	tap(KEY_T)
	tap(KEY_ESCAPE)
	verify(not paused and not menu.visible, "Wrist handles Escape first")
	game.switch_to(2)
	tap(KEY_B)
	tap(KEY_ESCAPE)
	verify(not paused and not menu.visible, "Market handles Escape first")
	game.queue_free()
	await process_frame
	quit(int(failed))
