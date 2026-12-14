extends SceneTree
## Use the original Residents room and its mounted release pack.
const Fish := preload("res://scripts/atlas_aquarium_fish.gd")
const WATER := AABB(Vector3(3.7726,.9466,-2.2226), Vector3(.2557,.1972,.5413))
const NAMES := ["小丑炮弹鱼", "雷达鱼", "长吻鹰鱼"]
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(15.).timeout.connect(func():
		print("FAIL aquarium test timed out")
		quit(1))
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok and not failures.has(label):
		failures.append(label)
		print("FAIL ",label)


func sample(school, camera: Camera3D, frames: int) -> void:
	for frame in frames:
		school.advance(1./30.)
		for i in school.count():
			var part: MeshInstance3D = school.bodies[i].get_child(0)
			check(WATER.encloses(part.global_transform * part.get_aabb()), "fish inside water")
			for j in i:
				var distance: float = school.fish_position(i).distance_to(school.fish_position(j))
				check(distance > .034, "swimmers keep their distance")
			if frame % 6 == 0:
				var pixel := camera.unproject_position(school.fish_position(i))
				check(school.pick(camera,pixel) == i, "click swimmer " + NAMES[i])


func inspect(school, camera: Camera3D) -> bool:
	camera.global_position = Vector3(3.285,1.114,-1.890)
	camera.look_at(Vector3(3.900,1.046,-1.952))
	camera.near = .008
	camera.fov = 36.
	school.observe()
	for i in school.count():
		var part: MeshInstance3D = school.bodies[i].get_child(0)
		var skin := part.material_override as ShaderMaterial
		check(part.mesh.surface_get_array_index_len(0) >= 30000*3, "high detail " + NAMES[i])
		check(skin and skin.get_shader_parameter("scales") is Texture2D
				and skin.get_shader_parameter("finish_map") is Texture2D, "PBR maps " + NAMES[i])
		check(school.fish_name(i) == NAMES[i] and not school.field_mark(i).is_empty(), "species " + NAMES[i])
	var start: Vector3 = school.fish_position(0)
	sample(school,camera,90)
	check(start.distance_to(school.fish_position(0)) > .025, "cruising")
	sample(school,camera,270)
	paused = true
	school.feed()
	sample(school,camera,60)
	for i in school.count():
		check(school.fish_position(i).y > 1.075, "feed rises " + NAMES[i])
	sample(school,camera,180)
	check(school.fish_position(2).y < 1.02, "return to lower lane after feeding")
	camera.global_position = Vector3(3.585,1.062,-1.946)
	camera.look_at(school.focus_point())
	camera.fov = 19.
	for i in school.count():
		school.select_fish(i)
		var part: MeshInstance3D = school.bodies[i].get_child(0)
		var material := part.material_override as ShaderMaterial
		var beat: float = material.get_shader_parameter("beat")
		for frame in 54:
			school.advance(1./30.)
			if frame >= 30:
				var p: Vector3 = school.fish_position(i)
				check(p.distance_to(school.focus_point()) < .005, "stable portrait " + NAMES[i])
				check(absf(school.bodies[i].global_basis.z.z) > .97, "profile " + NAMES[i])
				check(school.pick(camera,camera.unproject_position(p)) == i, "portrait click " + NAMES[i])
		check(not is_equal_approx(beat,material.get_shader_parameter("beat")), "tail beats while paused")
	school.restore()
	check(school.selected == -1 and not school.observing, "leave portrait")
	return true


func run() -> void:
	var token := "user://aquarium_%d_%d." % [OS.get_process_id(),Time.get_ticks_usec()]
	var game = load("res://scenes/habitats.tscn").instantiate()
	game.resident_save_path = token + "resident"
	game.abyss_save_path = token + "abyss"
	game.orbit_save_path = token + "orbit"
	game.market_save_path = token + "market"
	game.wrist_save_path = token + "wrist"
	root.add_child(game)
	await process_frame
	if paused:
		game.pause_menu.hide()
		paused = false
	game.switch_to(0)
	await process_frame
	var room = game.abyss_update
	var school = room.lumen.get_node_or_null("AquariumFish")
	check(school and school.count() == 3 and school.is_visible_in_tree(), "three aquarium residents")
	if failures.is_empty():
		check(Fish.install(room) == school, "single installation")
		var camera := Camera3D.new()
		game.add_child(camera)
		camera.current = true
		check(inspect(school,camera), "completed aquarium checks")
	game.free()
	paused = false
	await process_frame
	var saves := DirAccess.open("user://")
	for file in saves.get_files():
		if file.begins_with(token.get_file()):
			saves.remove(file)
	if failures.is_empty():
		print("PASS aquarium fish: 3 textured meshes, swimming, picking, feeding and paused portraits")
	quit(0 if failures.is_empty() else 1)
