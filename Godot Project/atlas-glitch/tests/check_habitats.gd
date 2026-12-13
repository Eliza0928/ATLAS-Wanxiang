extends SceneTree

var game
var failed := false

func _initialize():
	run.call_deferred()

func verify(condition, description):
	if not condition:
		failed = true
		push_error(description)
	else:
		print("PASS ",description)

func key(code):
	var event := InputEventKey.new()
	event.keycode=code
	event.pressed=true
	game._unhandled_input(event)
	event.pressed = false
	game._unhandled_input(event)

func frames(n):
	for i in n: await physics_frame

func run():
	game = load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	await frames(2)
	verify(game.world == 1 and game.rooms[1].is_visible_in_tree() and not game.rooms[0].is_visible_in_tree(), "F5 starts in playable Orbit")
	var preview = load("res://scenes/orbit_preview.tscn").instantiate()
	verify(preview.get_node("Shell").scene_file_path == game.get_node("Orbit/OrbitShell").scene_file_path, "preview shares playable door and window geometry")
	preview.free()
	verify(not game.third and not game.avatar.visible and game.camera.position.is_equal_approx(game.eye), "first-person camera by default")
	verify(absf(game.eye.y - 1.63) < .02 and absf(game.view.z.y) < .001 and is_equal_approx(game.camera.fov,62.0), "standing eye height, level gaze and vertical field of view")
	key(KEY_V)
	await frames(2)
	verify(game.avatar.visible and game.avatar.skeleton.find_bone("RightUpLeg") >= 0,"articulated third person")
	key(KEY_V)
	key(KEY_TAB)
	key(KEY_TAB)
	game.player.position = Vector3(0,.90,1.22)
	await frames(3)
	var aim: Vector3 = game.eye.direction_to(game.items.Beacon.position)
	game.yaw = atan2(-aim.x,-aim.z)
	game.pitch = asin(aim.y)
	await frames(2)
	verify(game.focus=="Beacon","first-person reticle on jellyfish")
	key(KEY_F)
	await frames(2)
	verify(game.held=="Beacon" and game.items.Beacon.freeze,"pickup")
	var before = game.player.position
	key(KEY_TAB)
	verify(game.world==1 and game.player.position==before and game.held=="Beacon" and game.pieces[1].Beacon.is_visible_in_tree() and not game.pieces[0].Beacon.is_visible_in_tree(),"in-place mapping")
	var furniture = game.get_node("Orbit/OrbitFurnishings")
	verify(furniture.is_visible_in_tree() and furniture.get_child_count() == 10 and not furniture.has_node("Pendant"), "Orbit furniture, listening corner and galley, pendant removed")
	for old_mesh in game.REPLACED_ORBIT_PROPS:
		verify(not game.pieces[1].has(old_mesh), "removed Orbit " + old_mesh)
	var probe := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.74
	capsule.radius = 0.31
	probe.shape = capsule
	probe.collision_mask = 1
	# Check built-in obstructions independently of the roaming robot.
	probe.exclude = [game.robot_companion.get_rid()]
	await frames(2)
	for destination in [Vector3(2.25,.89,3.65), Vector3(-2.85,.89,3.05), Vector3(-.2,.89,3.05)]:
		var clear := true
		for step in 41:
			var point := Vector3(0,.89,1.22).lerp(destination, step / 40.0)
			probe.transform = Transform3D(Basis.IDENTITY, point)
			if not game.get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty():
				clear = false
				break
		verify(clear, "walkable route to " + str(destination))
	var shell = game.get_node("Orbit/OrbitShell")
	var shell_face := func(part, axis: int, side: float):
		return part.position[axis] + side * part.mesh.size[axis] * .5
	verify(is_equal_approx(shell_face.call(shell.get_node("East"),0,-1) - shell_face.call(shell.get_node("West"),0,1), 9.0)
		and is_equal_approx(shell_face.call(shell.get_node("EntryWest"),2,-1) - shell_face.call(shell.get_node("Sill"),2,1), 9.0)
		and is_equal_approx(shell_face.call(shell.get_node("Ceiling"),1,-1) - shell_face.call(shell.get_node("Floor"),1,1), 6.0), "OpeningStudy interior 9 x 9 x 6")
	verify(is_equal_approx(shell_face.call(shell.get_node("Sill"),1,1),0.0) and is_equal_approx(shell_face.call(shell.get_node("Lintel"),1,-1),5.6)
		and is_equal_approx(shell_face.call(shell.get_node("LeftPier"),0,1),-4.2) and is_equal_approx(shell_face.call(shell.get_node("RightPier"),0,-1),4.2), "panorama opening")
	verify(is_equal_approx(shell_face.call(shell.get_node("EntryWest"),0,1),1.5) and is_equal_approx(shell_face.call(shell.get_node("EntryEast"),0,-1),3.0)
		and is_equal_approx(shell_face.call(shell.get_node("EntryHeader"),1,-1),2.5), "offset entry opening")
	var clearance := BoxShape3D.new()
	clearance.size = Vector3(2.398,2.498,1.998)
	probe.shape = clearance
	probe.transform = Transform3D(Basis.IDENTITY,Vector3(2.25,1.25,3.5))
	verify(game.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty(), "entire 2.4 x 2 entry approach clear")
	var door_hit = game.ray(Vector3(2.25,1.3,3.6),Vector3(2.25,1.3,6.0))
	verify(not door_hit.is_empty() and door_hit.collider.get_meta("id") == "Hatch", "new airlock interaction reachable")
	await frames(2)
	verify(not game.avatar.visible,"first person")
	game.release(true)
	await frames(4)
	verify(game.items.Beacon.linear_velocity.z < -3,"throw")
	await frames(65)
	verify(abs(game.player.position.y-.87)<.05 and game.items.Beacon.gravity_scale == 1,"station floor")
	key(KEY_G)
	await frames(100)
	verify(game.player.up_direction==Vector3.DOWN and game.player.position.y>5.0 and game.player.is_on_floor(),"hourglass ceiling gravity")
	key(KEY_TAB)
	key(KEY_TAB)
	await frames(10)
	verify(not game.magnet and game.sparks.visible and game.env.fog_enabled and game.items.Beacon.gravity_scale == 0,"restore water")
	key(KEY_L)
	await frames(2)
	verify(not game.lamps[0].visible,"night mode")
	quit(1 if failed else 0)
