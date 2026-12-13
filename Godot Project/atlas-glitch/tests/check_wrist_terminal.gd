extends SceneTree

var game
var terminal
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, description: String):
	if not ok:
		failures += 1
		push_error(description)

func press(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func run():
	game = load("res://scenes/habitats.tscn").instantiate()
	var path := OS.get_temp_dir()+"/atlas-wrist-%d.cfg" % OS.get_process_id()
	game.market_save_path = path+".market"
	game.wrist_save_path = path
	game.orbit_save_path = path+".json"
	root.add_child(game)
	terminal = game.wrist_terminal
	await process_frame
	press(KEY_T)
	check(terminal.active and paused,"T opens and freezes gameplay")
	var magnet: bool = game.magnet
	press(KEY_CAPSLOCK)
	press(KEY_TAB)
	check(game.world==1 and game.magnet==magnet,"modal isolates room controls")
	var dim: bool = game.dim
	terminal.secondary.pressed.emit()
	check(game.dim!=dim,"Orbit lighting responds")
	check(terminal.primary.disabled and terminal.balance.text=="金币  0","empty wallet")
	terminal.weapon_buttons[2].pressed.emit()
	check(terminal.title.text=="日冕" and terminal.primary.disabled,"locked preview")
	terminal.weapon_buttons[1].pressed.emit()
	game.orbit_cleanup.coins = 35
	terminal._refresh()
	terminal.primary.pressed.emit()
	check(game.orbit_cleanup.tier==1 and terminal.balance.text=="金币  5","purchase and balance")
	check(terminal.primary.disabled and not game.orbit_cleanup.purchase_upgrade(),"no duplicate purchase")
	terminal.weapon_buttons[0].pressed.emit()
	terminal.primary.pressed.emit()
	check(game.orbit_cleanup.equipped==0 and game.orbit_cleanup.tier==1,"equip previous tier")
	press(KEY_ESCAPE)
	check(not terminal.active and not paused,"Escape resumes gameplay")
	game.switch_to(0)
	press(KEY_T)
	terminal.primary.pressed.emit()
	check(terminal.guiding and not paused,"feed guidance returns to world")
	game.abyss_update.feeder_used.emit()
	check(terminal.records==1 and not terminal.guiding,"feeding yields observation")
	game.switch_to(2)
	press(KEY_T)
	for tab in terminal.tabs:
		tab.pressed.emit()
		check(terminal.secondary.visible and terminal.secondary.text=="空间交易站","Garden market entry visible")
		terminal.secondary.pressed.emit()
		check(game.garden_market.backdrop.visible and paused and not terminal.active,"Wrist opens garden market")
		press(KEY_ESCAPE)
		check(not paused and not game.garden_market.backdrop.visible,"Market returns to room")
		press(KEY_T)
	terminal.garden_buttons["lamp"].pressed.emit()
	terminal.primary.pressed.emit()
	check(game.garden_market.data.coins==220 and terminal.balance.text=="220 模拟金币","Garden purchase")
	terminal.primary.pressed.emit()
	check(game.garden_market.data.placed=="lamp" and terminal.primary.disabled and paused,"Garden display")
	var weather: int = game.eden_update.weather.mode
	terminal.garden_weather.pressed.emit()
	check(game.eden_update.weather.mode!=weather,"Eden weather responds")
	terminal.tabs[1].pressed.emit()
	for room in 3:
		terminal.globe.sites[room].pressed.emit()
		check(terminal.title.text == terminal.ROOMS[room] and terminal.detail.text.contains(terminal.ROOM_INTROS[room]),"Community room selection")
		check(game.world == 2 and not terminal.confirming,"Preview leaves game room and inventory untouched")

	terminal.primary.pressed.emit()
	check(terminal.confirming and terminal.records==1,"review holds inventory")
	terminal.secondary.pressed.emit()
	check(not terminal.confirming and not terminal.star_chart,"cancel preserves inventory")
	terminal.primary.pressed.emit()
	terminal.primary.pressed.emit()
	check(terminal.records==0 and terminal.star_chart,"confirm settles once")
	var saved := ConfigFile.new()
	check(saved.load(path)==OK and saved.get_value("resident","star_chart",false),"settlement persisted")
	press(KEY_T)
	check(not paused,"T closes")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path+".json")
	DirAccess.remove_absolute(path+".market")
	print("Wrist terminal failures: ",failures)
	quit(1 if failures else 0)
