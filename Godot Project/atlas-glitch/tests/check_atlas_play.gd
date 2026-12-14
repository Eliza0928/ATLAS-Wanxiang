extends SceneTree
## Exercise the normal Habitats input dispatch, physical camera and resident save.
var game
var hub
var play
var ledger
var output := OS.get_environment("ATLAS_PLAY_CAPTURES")
var file := "user://room_play_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
var checks := 0
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS ",label)
	else:
		errors += 1
		push_error(label)

func frames(count := 2) -> void:
	for frame in count: await process_frame

func shot(title: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless": return
	await frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	verify(image.save_png(output.path_join(title+".png")) == OK,title)

func key(value: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = value
		event.pressed = pressed
		root.push_input(event,true)

func mouse(down: bool, pos: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = pos
	event.global_position = pos
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)

func point(id: String) -> Vector3:
	for item in play.targets:
		if item.id == id: return item.point
	push_error("Missing "+id)
	return Vector3.ZERO

func tap(id: String) -> void:
	var pos: Vector2 = game.camera.unproject_position(point(id))
	play._cooldown = 0
	play.hud.report = ""
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion,true)
	# A capture resumes after draw. Let one complete process pass handle hover.
	await frames(2)
	verify(play.focus.get("id","") == id,"pointed to "+id)
	mouse(true,pos)
	mouse(false,pos)
	await frames(2)

func run() -> void:
	if not output.is_empty():
		root.mode=Window.MODE_WINDOWED
		root.position=Vector2i(4000,200)
	game = load("res://scenes/habitats.tscn").instantiate()
	game.resident_save_path = file
	game.wrist_save_path = file+".wrist"
	game.market_save_path = file+".garden"
	game.orbit_save_path = file+".orbit"
	game.abyss_save_path = file+".abyss"
	root.add_child(game)
	await frames(8)
	hub=game.residents
	play=hub.play
	ledger=hub.ledger
	if game.pause_menu.visible:
		key(KEY_ESCAPE)
		await frames()
	verify(play.hud.visible and play.hud.coins==120 and play.hud.remaining>895,"clock and wallet")
	await shot("orbit_walk")
	key(KEY_I)
	verify(play.hud.guide==1,"guide exploration")
	key(KEY_I)
	verify(play.hud.guide==2,"guide cleaning")
	key(KEY_I)
	key(KEY_ESCAPE)
	await frames()
	var before: float = hub._elapsed[0]
	await frames(5)
	verify(paused and hub._elapsed[0]==before and not play.hud.visible,"pause stops elapsed time")
	key(KEY_ESCAPE)
	await frames()
	for room in [1,2,0]:
		game.switch_to(room)
		await frames(4)
		var origin: Vector3 = game.player.position
		var bank: int = ledger.profiles[0].coins
		key(KEY_Y)
		await frames(3)
		verify(play.hud.closeup and paused and play.hud.visible,"detail opens %d"%room)
		play.hud.report_time = 0.0
		await shot("detail%d"%room)
		var objects: Array = play.detail.anchors
		if room==1:
			verify(is_instance_valid(play._record) and is_instance_valid(play._hand),"original turntable and dial")
		if room==2: verify(is_instance_valid(play._pot),"original teapot")
		for item in objects:
			var pt: Vector2 = game.camera.unproject_position(item.point)
			verify(root.get_visible_rect().has_point(pt),"in frame "+item.id)
			await tap(item.id)
			if objects.find(item)<3: verify(item.id in ledger.discoveries(room),"activated "+item.id)
			else: verify(not play.hud.report.is_empty(),"original feedback "+item.id)
			if item==objects[0]:
				await tap(item.id)
				verify(ledger.discoveries(room).size()==1,"same item no double count")
		verify(ledger.profiles[0].coins==bank+12,"three discoveries %d"%room)
		if not output.is_empty():
			await frames(70 if room==2 else 28)
			await shot("effect%d"%room)
		key(KEY_ESCAPE)
		verify(not paused and not play.hud.closeup and game.player.position.is_equal_approx(origin),"detail returns to same place")
		await frames()
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		var anchor := ["lagoon_latte","record","teapot"][room] as String
		var vantage: Vector3 = [Vector3(-2.75,1.63,-2.25),Vector3(3.25,1.63,3.25),Vector3(.25,1.63,-.25)][room]
		hub.residence._look_from(vantage,point(anchor))
		await frames(3)
		verify(play.focus.get("id","") == anchor,"aim where original object stands "+anchor)
		play._cooldown=0
		mouse(true,root.size/2)
		mouse(false,root.size/2)
		await frames()
		verify(play._pour>0 if room==2 else play.fx._kind in [4,7],"world interaction "+anchor)
		if room==0: await shot("ocean_cup")
		for i in 3:
			var id := "dust_%s"%i
			var p := point(id)
			var camera := p+Vector3(.05,1.61,1.1 if p.z<2.0 else -1.1)
			if room==0 and i==1: camera=p+Vector3(1,1.61,0)
			hub.residence._look_from(camera,p)
			await frames(2)
			mouse(true,root.size/2)
			verify(play._held_target==i,"start sweeping %d/%d"%[room,i])
			if i==0:
				play.tick(.43,4,4)
				if room==1: await shot("clean")
				mouse(false,root.size/2)
				verify(play.hud.hold==0 and ledger.cleaned(room).is_empty(),"release interrupts")
				mouse(true,root.size/2)
			play.tick(1.05,5,5)
			mouse(false,root.size/2)
			verify(ledger.cleaned(room).size()==i+1 and not play._dirty.has(i),"dust removed")
		verify(ledger.profiles[0].coins==bank+30,"both rewards in visitor wallet")
	hub.residence._look_from(Vector3(-2.75,1.63,-2.25),point("lagoon_latte"))
	await frames(2)
	verify(play.focus.get("id","")=="lagoon_latte","aim before leaving")
	game.switch_to(1)
	game.switch_to(0)
	verify(point("lagoon_latte") != Vector3.ZERO,"landmark preserved across room switch")
	var amount: int = ledger.profiles[0].coins
	for i in 14: ledger.tick_minute()
	hub._seconds[0]=59.98
	await frames(5)
	verify(ledger.profiles[0].coins==amount+10 and play.hud.remaining>895,"15 minute rollover")
	var saved=load("res://scripts/atlas_ledger.gd").new()
	verify(saved.open(file)=="" and saved.profiles==ledger.profiles and saved.cleaned(2).size()==3,"reload same tasks")
	verify(saved.switch_user(1)=="" and saved.discoveries(1).is_empty() and saved.profiles[1].coins==120,"other player starts fresh")
	game.queue_free()
	await frames(4)
	var dir := DirAccess.open("user://")
	for name in dir.get_files():
		if name.begins_with(file.get_file()): dir.remove(name)
	print("AGENT_RESULT ",JSON.stringify({"success":errors==0,"checks":checks,"errors":errors}))
	quit(1 if errors else 0)
