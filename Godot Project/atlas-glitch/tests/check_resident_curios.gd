extends SceneTree
## Exercise the live aim, click and diary path. Never reuse the player's saves.
var game
var play
var errors := PackedStringArray()
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)

func frames(n: int) -> void:
	for i in n: await process_frame

func touch(id: String, eye: Vector3) -> void:
	var matched: Array = play.targets.filter(func(t): return t.id == id)
	check(matched.size()==1, "one target "+id)
	if matched.size()!=1: return
	game.residents.residence._look_from(eye,matched[0].point)
	await frames(4)
	play._cooldown = 0.
	play._pick()
	check(play.focus.get("id","") == id,"aim "+id+" got "+str(play.focus.get("id",""))+" / "+game.focus)
	if play.focus.get("id","") != id: return
	for down in [true,false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.position=Vector2(root.size)*.5
		mouse.pressed=down
		root.push_input(mouse,true)
	await frames(2)
	check(play._cooldown>0.,"click "+id)


func run() -> void:
	var file := "user://curios_check_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	game=load("res://scenes/habitats.tscn").instantiate()
	game.resident_save_path=file+".json"
	game.market_save_path=file+".market"
	game.wrist_save_path=file+".wrist"
	game.abyss_save_path=file+".sea"
	game.orbit_save_path=file+".orbit"
	root.add_child(game)
	await frames(8)
	play=game.residents.play
	if game.pause_menu.visible:
		var e:=InputEventKey.new()
		e.pressed=true
		e.keycode=KEY_ESCAPE
		root.push_input(e,true)
		await frames(3)
	game.switch_to(2)
	await frames(6)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var eden=game.eden_update
	var desk=eden.desk_curios
	var base: Node3D = eden.room
	var table: MeshInstance3D=base.get_node("Eden writing desk v021")
	var bounds := table.global_transform * table.get_aabb()
	var glass: Vector3=eden.hourglass.global_position
	check(base.name=="cloud_garden_v021" and base.has_node("Eden tree library") and base.has_node("Eden teapot"),"original garden, library and tea service")
	for label in ["lamp","orb"]:
		var model: MeshInstance3D=base.get_node(game.garden_market.ITEMS[label][1])
		var box := model.global_transform * model.get_aabb()
		var finish := model.material_override as ShaderMaterial
		check(finish!=null and finish.get_shader_parameter("color_map")!=null and finish.get_shader_parameter("surface_map")!=null,label+" PBR")
		check(model.mesh==game.garden_market.meshes[label],label+" market source")
		check(absf(box.position.y-bounds.end.y)<.001 and box.position.x>=bounds.position.x and box.end.x<=bounds.end.x and box.position.z>=bounds.position.z and box.end.z<=bounds.end.z,label+" supported by original desk")
		check(not box.intersects(AABB(glass-Vector3(.114,.22,.114),Vector3(.228,.44,.228))), label+" clear of hourglass")
		var offer: MeshInstance3D=game.garden_market.model(label,.22)
		check(offer.mesh==model.mesh and is_equal_approx((offer.transform*offer.get_aabb()).size.y,.22),label+" market size")
		offer.free()
	var view:=Vector3(1.73,1.64,-.43)
	await touch("desk_lamp",view)
	check(desk.pulse>0. and "desk_lamp" in play.ledger.discoveries(2),"lamp uses existing journal ID")
	for i in 3:
		await touch("weather_orb",Vector3(3.16,1.64,-.32))
		check(eden.weather.mode==(i+1)%3,"weather step %d"%i)
	check(play.ledger.discoveries(2).size()==2,"weather repeats count once")
	game.residents.residence._look_from(view,glass)
	await frames(3)
	check(game.focus=="Hourglass","hourglass still reachable")
	game.switch_to(0)
	await frames(5)
	var shelf=game.abyss_update.lumen.get_node("AbyssCurios")
	var balance: int=play.ledger.profiles[0].coins
	for i in 4:
		await touch("tide_radio",Vector3(1.90,1.63,-1.18))
		check(shelf.station==i%3,"tune "+str(i))
	check(play.ledger.discoveries(0).size()==1,"radio counted once")
	await touch("sea_samples",Vector3(1.92,1.63,-.50))
	await touch("window_fan",Vector3(1.91,1.63,-1.36))
	await touch("door_fan",Vector3(1.92,1.63,-.26))
	check(play.ledger.profiles[0].coins==balance+12 and play.ledger.discoveries(0).size()==3,"daily discovery cap")
	game.switch_to(1)
	await frames(4)
	check(not shelf.is_visible_in_tree() and not desk.is_visible_in_tree(),"hidden in orbit")
	game.switch_to(2)
	await frames(4)
	check(eden.room==base and game.garden_market.meshes.size()==3,"revisit keeps garden and three market slots")
	game.free()
	await frames(5)
	print("AGENT_RESULT ",JSON.stringify({"success":errors.is_empty(),"checks":checks,"failed":errors}))
	quit(0 if errors.is_empty() else 1)
