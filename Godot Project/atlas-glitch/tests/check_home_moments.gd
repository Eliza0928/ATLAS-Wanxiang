extends SceneTree
## Verify the actual room, key bindings, clickable UI and diary with a fresh profile.
var game
var play
var live
var errors := PackedStringArray()
var checks := 0
var token := "moments_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]

func _initialize() -> void: run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		errors.append(label)
		push_error(label)

func frames(count: int) -> void:
	for i in count: await process_frame

func key(code: Key) -> void:
	for down in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=code
		ev.pressed=down
		root.push_input(ev,true)

func click(pos: Vector2) -> void:
	var motion:=InputEventMouseMotion.new()
	motion.position=pos
	motion.global_position=pos
	root.push_input(motion,true)
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=down
		ev.position=pos
		ev.global_position=pos
		root.push_input(ev,true)

func aim(id: String, start: Vector3) -> bool:
	var candidates:Array=play.targets.filter(func(t): return t.id==id)
	check(candidates.size()==1,"one target "+id)
	if candidates.size()!=1: return false
	game.residents.residence._look_from(start,candidates[0].point)
	await frames(4)
	play._cooldown=0.
	play._pick()
	var ok:bool=play.focus.get("id","")==id
	check(ok,"aim "+id+" got "+str(play.focus.get("id",""))+" / "+str(game.focus))
	if not ok: return false
	click(root.get_visible_rect().size*.5)
	await frames(2)
	check(live.visible and paused and not play.hud.visible,"locked "+id)
	return live.visible

func back_to_room() -> void:
	for step in 3:
		if not live.visible: break
		key(KEY_ESCAPE)
	check(not live.visible and not paused and not game.residents._locked,"back to room")
	await frames(3)

func test_tank() -> void:
	if not await aim("fish_tank",Vector3(1.90,1.63,-1.96)): return
	check(live.mode=="tank" and live.school.count()==3,"three fish")
	var start:Vector3=game.player.position
	var near:float=live.return_near
	var pose:Transform3D=live.return_pose
	var fov:float=live.return_fov
	var school=live.school
	var eye:Vector2=game.camera.unproject_position(school.fish_position(0))
	click(eye)
	await frames(2)
	check(school.selected==0,"pick moving fish at "+str(eye))
	var tank_fov:float=game.camera.fov
	for i in 3:
		key(KEY_1+i)
		await frames(53)
		check(school.selected==i and game.camera.fov<tank_fov*.65 and (live.flags & (1<<i))!=0,"remember fish "+str(i))
		var before:Vector3=school.fish_position(i)
		await frames(8)
		check(not school.fish_position(i).is_equal_approx(before),"fish stays animated while paused")
	var notes:=ConfigFile.new()
	check(notes.load(live.progress_path)==OK and notes.get_value("observed","resident_0",0)==7,"persistent observation log")
	var portrait_fov:float=game.camera.fov
	key(KEY_EQUAL)
	await frames(39)
	check(live.lens==1 and game.camera.fov<portrait_fov*.94,"zoom in")
	key(KEY_ESCAPE)
	await frames(38)
	check(school.selected==-1 and live.visible,"fish to tank")
	key(KEY_SPACE)
	await frames(20)
	check(live.crumbs.visible and live.fed>0.,"feed")
	key(KEY_ESCAPE)
	check(not paused and not school.observing and not live.crumbs.visible and game.player.position.is_equal_approx(start),"restore standing position")
	check(game.camera.global_transform.is_equal_approx(pose) and is_equal_approx(game.camera.fov,fov) and is_equal_approx(game.camera.near,near),"restore camera")
	await frames(3)


func room_test(index:int, spots:Array) -> void:
	game.switch_to(index)
	await frames(6)
	key(KEY_U)
	await frames(3)
	check(live.mode=="menu" and paused,"shortcut opens room "+str(index))
	if not live.visible: return
	var row:=1 if index==0 else 0
	var p:Vector2=live.frame.get_global_transform()*Vector2(199,198+row*84)
	click(p)
	await frames(4)
	check(live.mode=="desk","button opens desk "+str(index)+" current="+live.mode)
	if live.mode=="desk":
		if index==1:
			key(KEY_ENTER)
		else:
			var book_pos:Vector3=Vector3(3.67,.86,-.211) if index==0 else Vector3(2.7,.84,-1.55)
			click(game.camera.unproject_position(book_pos))
		await frames(23)
		check(live.mode=="book" and live.book.room==index,"open diary from desk")
		if live.mode=="book":
			for page in [1,2,2,1,0]:
				key(KEY_RIGHT if page>=live.book.spread else KEY_LEFT)
				await frames(27)
				check(live.book.spread==page and live.book.turn==1.,"diary page "+str(page))
			key(KEY_ESCAPE)
			check(live.mode=="desk" and paused,"close to chair")
	await back_to_room()
	for s in spots:
		if await aim(s[0],s[1]):
			check(live.mode==s[2],"opened "+s[0]+" as "+live.mode)
			if live.mode=="bed":
				live._rest()
				await frames(12)
				check(live.resting and live.rest_time>0.,"breathing")
				live._process(18.)
				check(not live.resting,"rest finishes")
		await back_to_room()

func run() -> void:
	game=load("res://scenes/habitats.tscn").instantiate()
	var base:="user://"+token
	game.resident_save_path=base+".json"
	game.wrist_save_path=base+".wrist"
	game.market_save_path=base+".market"
	game.orbit_save_path=base+".orbit"
	game.abyss_save_path=base+".sea"
	root.add_child(game)
	await frames(8)
	if game.pause_menu.visible: key(KEY_ESCAPE)
	await frames(3)
	play=game.residents.play
	live=play.moments
	game.switch_to(0)
	await frames(6)
	await test_tank()
	await room_test(0,[["sea_desk",Vector3(1.9,1.63,-1.58),"desk"],["sea_chair",Vector3(1.85,1.63,-1.),"desk"],["sea_diary",Vector3(1.91,1.63,-.21),"book"],["shell_bed",Vector3(-1.,1.63,-.50),"bed"],["swing_seat",Vector3(2.,1.63,1.5),"seat"]])
	await room_test(2,[["garden_chair",Vector3(2.52,1.63,.5),"desk"],["garden_desk",Vector3(3.19,1.63,-.07),"desk"],["desk_book",Vector3(1.74,1.63,-.42),"book"],["garden_sofa",Vector3(.5,1.63,-2.23),"seat"],["sofa_book",Vector3(.5,1.63,-2.23),"book"],["flower_bed",Vector3(-2.,1.63,2.28),"bed"]])
	await room_test(1,[["orbit_table",Vector3(2.09,1.63,1.9),"desk"],["orbit_armchair",Vector3(3.25,1.63,2.25),"desk"],["orbit_lounge",Vector3(2.5,1.63,-1.25),"seat"]])
	live.open("book")
	game.switch_to(0)
	check(not paused and not live.visible and game.world==0,"room switch unwinds visit")
	await frames(3)
	key(KEY_Y)
	check(play.hud.closeup and not live.visible,"Y still opens original instruments")
	key(KEY_ESCAPE)
	game.free()
	await frames(5)
	var dir:=DirAccess.open("user://")
	for path in dir.get_files():
		if path.begins_with(token+"."): dir.remove(path)
	print("AGENT_RESULT ",JSON.stringify({"success":errors.is_empty(),"checks":checks,"failed":errors}))
	quit(0 if errors.is_empty() else 1)
