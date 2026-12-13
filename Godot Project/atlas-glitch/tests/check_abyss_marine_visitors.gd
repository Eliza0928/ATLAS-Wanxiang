extends SceneTree
## Run with --fixed-fps 60 --script res://tests/check_abyss_marine_visitors.gd -- <scene basename>.
const SPECIES := ["lanternfish", "barreleye", "coelacanth", "longnose_hawkfish", "crescent_bigeye",
		"zebra_shark", "firefish", "clown_triggerfish", "oarfish", "reef_manta"]
const ASSETS := "res://assets/marine_visitors/"
const DESK_BOOK := Vector3(3.671, 0.865, -0.211)
var room
var directory := "user://test_marine_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var failed: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(result: bool, label: String) -> bool:
	checks += 1
	if not result:
		failed.append(label)
		print("FAIL ", label)
	return result


func tap(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event, true)


func click(button: Button) -> void:
	var centre := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.position = centre
		event.global_position = centre
		root.push_input(event, true)


func finish() -> void:
	if is_instance_valid(current_scene): current_scene.free()
	if DirAccess.dir_exists_absolute(directory):
		for file in DirAccess.get_files_at(directory):
			DirAccess.remove_absolute(directory.path_join(file))
		DirAccess.remove_absolute(directory)
	print("AGENT_RESULT ", JSON.stringify({"checks": checks, "failed": failed, "success": failed.is_empty()}))
	quit(0 if failed.is_empty() else 1)


func _run() -> void:
	var game = load("res://scenes/habitats.tscn").instantiate()
	directory = OS.get_temp_dir().path_join("atlas-marine-%d" % OS.get_process_id())
	if not check(DirAccess.make_dir_absolute(directory) == OK, "create test directory"):
		finish()
		return
	game.abyss_save_path = directory.path_join("daily.json")
	game.wrist_save_path = directory.path_join("wrist.cfg")
	game.market_save_path = directory.path_join("market.cfg")
	game.orbit_save_path = directory.path_join("orbit.json")
	root.add_child(game)
	current_scene = game
	game.switch_to(0)
	room = game.abyss_update
	for i in 3: await process_frame
	game.set_physics_process(false)
	var desk = room.get_node_or_null("MarineDesk")
	var swimmer = room.get_node_or_null("MarineSwimmer")
	if not check(desk != null and swimmer != null, "room includes desk and visitor"):
		finish()
		return
	if not check(desk.visitor_requested.is_connected(swimmer.invite), "desk invitations reach the visitor"):
		finish()
		return
	room.camera.global_position = DESK_BOOK + Vector3(-1.1, 0.55, 0.62)
	room.camera.look_at(DESK_BOOK)
	await _exercise(desk, swimmer)
	finish()


func _exercise(desk, swimmer) -> void:
	swimmer.set_process(false)
	var curio := room.find_child("MoonJellyCurio", true, false) as Node3D
	if not check(curio != null and curio.is_visible_in_tree(), "physical moon jelly on desk"): return
	var actual_curio := false
	var objects: Array[Node] = [curio]
	objects.append_array(curio.find_children("*", "Node3D", true, false))
	for item in objects:
		if item.scene_file_path == ASSETS + "abyss_moon_jelly_curio_v001.glb": actual_curio = true
	check(actual_curio, "decoration uses delivered GLB")
	check(desk.at_desk(), "book within reach and in view")
	check(swimmer.active_key == "clown_triggerfish", "opening visitor")
	check(room.reef.slots.size() == 9 and not room.reef.slots.back().body.visible, "visitor takes one school place")
	for key in SPECIES:
		tap(KEY_N)
		await process_frame
		if not check(desk.is_roster_open(), "N opens roster for " + key): return
		var button := room.find_child("Invite_" + key, true, false) as Button
		if not check(button != null and button.is_visible_in_tree() and not button.disabled, "select " + key): return
		click(button)
		await process_frame
		if not check(not desk.is_roster_open(), "mouse selection closes roster for " + key): return
		for frame in 420: swimmer._process(1.0 / 60.0)
		if not check(swimmer.active_key == key and is_instance_valid(swimmer.active_model), "active " + key): return
		check(swimmer.active_model.scene_file_path == ASSETS + "abyss_" + key + "_v001.glb", "actual model for " + key)
		var p: Vector3 = swimmer.carrier.global_position
		check(p.z < -4.5 and absf(p.x) < 3.5 and p.y > 0.6 and p.y < 4.0, "outside glass in view: " + key)
		for frame in 24: swimmer._process(1.0 / 60.0)
		check(swimmer.carrier.global_position.distance_to(p) > 0.002, "visitor travels: " + key)
	tap(KEY_N)
	tap(KEY_ESCAPE)
	check(not desk.is_roster_open(), "escape returns to the room")
	room.camera.global_position = Vector3(0, 1.75, 3.5)
	room.camera.look_at(Vector3(0, 2.0, -4.5))
	tap(KEY_N)
	check(not desk.is_roster_open(), "distant desk is out of reach")
	current_scene.switch_to(1)
	tap(KEY_N)
	check(not desk.is_roster_open(), "away from Abyss")
	current_scene.switch_to(0)
	check(curio.is_visible_in_tree() and swimmer.is_visible_in_tree(), "return to Abyss")
