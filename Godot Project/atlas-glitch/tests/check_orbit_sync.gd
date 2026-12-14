extends SceneTree
## Exercise the same Y close-up and daily discovery path as the other instruments.
var errors: Array[String] = []
var game
var play
var token := "satellite_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]


func _initialize() -> void:
	run.call_deferred()


func verify(ok: bool, what: String) -> void:
	if not ok:
		errors.append(what)
		push_error(what)


func frames(n: int) -> void:
	for i in n: await process_frame


func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)


func tap() -> void:
	var at: Vector2 = game.camera.unproject_position(play.detail._satellite.craft.global_position)
	var hover := InputEventMouseMotion.new()
	hover.position = at
	hover.global_position = at
	root.push_input(hover,true)
	await frames(2)
	verify(play.focus.get("id","")=="pocket_satellite", "pick the satellite")
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = at
		click.global_position = at
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click,true)
	await frames(2)


func run() -> void:
	game = load("res://scenes/habitats.tscn").instantiate()
	var path := "user://"+token
	game.resident_save_path = path+".json"
	game.abyss_save_path = path+".abyss"
	game.orbit_save_path = path+".orbit"
	game.market_save_path = path+".market"
	game.wrist_save_path = path+".wrist"
	root.add_child(game)
	await frames(8)
	if game.pause_menu.visible: key(KEY_ESCAPE)
	await frames(3)
	game.switch_to(1)
	await frames(3)
	play = game.residents.play
	key(KEY_Y)
	await frames(4)
	var scout = play.detail._satellite
	verify(scout.is_inside_tree() and scout.wings.size()==2, "satellite installed")
	verify(root.get_visible_rect().has_point(game.camera.unproject_position(scout.BERTH)), "dock visible")
	verify(scout.phase==scout.Phase.PARKED and not scout.exhaust.visible,"docked")
	await tap()
	verify(scout.phase==scout.Phase.LAUNCH and scout.exhaust.visible, "launch from bench")
	await frames(106)
	verify(scout.phase==scout.Phase.ORBIT and scout.spread>.99, "panels open")
	verify(scout.target.point.is_equal_approx(scout.craft.global_position), "tracking target")
	await tap()
	verify(scout.phase==scout.Phase.RETURN, "recall")
	await frames(104)
	verify(scout.phase==scout.Phase.PARKED and scout.craft.position==scout.BERTH and not scout.exhaust.visible,"fold on return")
	verify(game.residents.ledger.discoveries(1).count("pocket_satellite")==1,"discovery once")
	await tap()
	for i in 470:
		scout.advance(1./60.,game.camera.global_position,i/60.)
		if not root.get_visible_rect().has_point(game.camera.unproject_position(scout.craft.global_position)):
			verify(false,"outside view on frame %d" % i)
			break
	verify(scout.phase==scout.Phase.PARKED and scout.spread==0., "automatic return")
	key(KEY_ESCAPE)
	game.switch_to(0)
	await frames(4)
	verify(not is_instance_valid(scout),"leaving room retires satellite")
	game.free()
	await frames(5)
	var dir:=DirAccess.open("user://")
	for file in dir.get_files():
		if file.begins_with(token+"."): dir.remove(file)
	if errors.is_empty():
		print("PASS pocket satellite launch, tracking, recall, automatic return, room isolation")
	quit(0 if errors.is_empty() else 1)
