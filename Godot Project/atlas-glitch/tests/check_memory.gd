extends SceneTree

var failed := false
var game

func _initialize():
	run.call_deferred()

func verify(ok, description):
	if not ok:
		failed = true
		push_error(description)
	else:
		print("PASS ", description)

func frames(count):
	for i in count:
		await physics_frame

func key(code: Key, pressed: bool):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	root.push_input(event)

func tap(code: Key):
	key(code, true)
	key(code, false)

func run():
	game=load("res://scenes/habitats.tscn").instantiate()
	var save_path := OS.get_temp_dir().path_join("atlas-memory-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()])
	game.abyss_save_path = save_path
	root.add_child(game)
	await frames(3)
	verify(game.objective.text.contains("G"), "first suggestion names the gravity key")
	tap(KEY_G)
	await frames(2)
	tap(KEY_G)
	await frames(2)
	verify(not game.magnet and game.objective.text.contains("长按 Tab") and game.objective.text.contains("1"), "next suggestion survives gravity reset")
	game.switch_to(0)
	game.player.position = Vector3(0,.90,1.22)
	await frames(6)
	var aim: Vector3 = game.eye.direction_to(game.items.Beacon.position)
	game.yaw = atan2(-aim.x, -aim.z)
	game.pitch = asin(aim.y)
	await frames(2)
	tap(KEY_F)
	tap(KEY_TAB)
	game.player.position=Vector3(-2.85,.88,2.1)
	game.yaw=PI
	game.pitch=0.0
	game.third=false
	await frames(5)
	verify(game.at_terminal() and game.held=="Beacon","carry lamp to terminal")
	tap(KEY_F)
	await frames(3)
	verify(game.held=="" and game.projection.is_visible_in_tree() and game.items.Beacon.freeze,"dock and project")
	verify(game.prompt.text.contains("长按 Tab") and game.prompt.text.contains("1"), "terminal gives the direct Abyss shortcut")
	key(KEY_TAB, true)
	await frames(35)
	tap(KEY_1)
	key(KEY_TAB, false)
	verify(game.world == 0, "following the shortcut reaches Abyss")
	game.player.position=Vector3(-.8,.88,1.1)
	game.yaw=PI
	# The low half of the photo overlaps the jellyfish observation cone.
	game.pitch=-.15
	await frames(3)
	verify(game.photo.is_visible_in_tree() and not game.projection.is_visible_in_tree(),"recover photo")
	var original: Transform3D = game.photo.transform
	var direction: Vector3 = game.photo.global_position.direction_to(game.camera.global_position)
	var note := game.photo.find_children("*", "Label3D", true, false)[0] as Label3D
	verify(original.origin.is_equal_approx(Vector3(-.8,1.5,3.55)) and original.basis.z.dot(direction) > .95, "photo faces the room from the rear console")
	verify(game.items.Beacon.position.distance_to(original.origin) < 1.1 and game.items.Beacon.position.y < original.origin.y - .64, "docked jellyfish stays below the photo")
	verify(game.abyss_update._target_site() == 1 and game.prompt.text.contains("翻看合照"), "photo prompt takes priority over observation")
	tap(KEY_F)
	await frames(30)
	verify(game.turning and game.photo.position.z < original.origin.z and game.photo.position.z > game.camera.position.z, "turn stays on the player's side of the console")
	tap(KEY_F)
	await frames(55)
	verify(game.story==game.Story.READ and game.flipped,"reveal inscription")
	verify(game.photo.position.is_equal_approx(original.origin) and note.global_basis.z.dot(direction) > .95 and game.at_terminal(), "handwriting faces the player and remains in reach")
	game.switch_to(1)
	game.switch_to(0)
	verify(game.flipped and game.story==game.Story.READ,"retain progress")
	await frames(3)
	tap(KEY_F)
	await frames(85)
	verify(not game.flipped and game.photo.transform.is_equal_approx(original), "second turn restores the original picture, scale and position")
	var whale = game.pieces[0].Whale
	var satellite = game.get_node("Orbit/WindowSpaceship")
	verify(whale.position.x>4.5 and satellite.position.z< -4.5,"exterior geometry")
	var old_z = whale.position.z
	await frames(10)
	verify(whale.position.z!=old_z,"moving whale")
	game.queue_free()
	await frames(2)
	for suffix in ["", ".bak", ".mode", ".journal", ".journal.bak"]:
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(save_path + suffix)
	quit(1 if failed else 0)
