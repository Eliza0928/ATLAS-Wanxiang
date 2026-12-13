extends SceneTree

var failed := false
func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)
	else:
		print("PASS ", message)

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	for i in 4: await physics_frame
	var robot = game.get_node("Orbit/OrbitFurnishings/Robot")
	var bot_bounds := AABB()
	for part: MeshInstance3D in robot.find_children("*","MeshInstance3D",true,false):
		var local: Transform3D = robot.global_transform.affine_inverse() * part.global_transform
		var part_bounds: AABB = local * part.get_aabb()
		bot_bounds = bot_bounds.merge(part_bounds) if bot_bounds.has_volume() else part_bounds
	check(absf(bot_bounds.size.y-1.4)<.001 and absf(bot_bounds.position.y)<.001, "1.400 m including antenna, boots on floor")
	var face = robot.find_child("FaceDisplay", true, false)
	check(face != null, "face mesh in playable Orbit")
	if not face: quit(1); return
	var base_slot := -1
	var status_slot := -1
	for i in face.mesh.get_surface_count():
		var mat: StandardMaterial3D = face.get_active_material(i)
		print("Screen surface ",i," ",mat.resource_name)
		if "smile" in mat.resource_name.to_lower(): base_slot = i
		if "status" in mat.resource_name.to_lower(): status_slot = i
	check(base_slot >= 0 and status_slot >= 0, "two independently addressed screen materials")
	if base_slot < 0 or status_slot < 0: quit(1); return
	var system_mat: StandardMaterial3D = face.get_active_material(status_slot)
	check(system_mat.albedo_texture != null and system_mat.emission_enabled, "system status texture and emission")
	for state in ["calm","surprised","focused","sleep","off","smile"]:
		check(robot.set_expression(state), "apply "+state)
		var expression: StandardMaterial3D = face.get_active_material(base_slot)
		if state == "off": check(expression.albedo_texture == null and not expression.emission_enabled, "expression goes dark")
		else: check(expression.albedo_texture != null and expression.emission_texture != null, "expression texture and emission present")
		check(system_mat == face.get_active_material(status_slot), "status strip unchanged")
	check(not robot.set_expression("unknown"), "invalid expression ignored")
	var forward: Vector3 = -robot.global_basis.z.normalized()
	var chest: Vector3 = robot.global_position + Vector3.UP*.78
	var ray := PhysicsRayQueryParameters3D.create(chest+forward*.8,chest,1)
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and hit.collider == game.robot_companion and hit.position.distance_to(chest)<.60, "robot collision responds at chest height")
	if not hit.is_empty():
		var enclosure := BoxShape3D.new()
		enclosure.size = bot_bounds.size - Vector3.ONE*.01
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = enclosure
		q.transform = Transform3D(robot.global_basis, robot.to_global(bot_bounds.get_center()))
		q.exclude = [hit.collider.get_rid()]
		q.collision_mask = 1
		check(game.get_world_3d().direct_space_state.intersect_shape(q).is_empty(), "enclosure clears neighboring furniture")
	if "--capture" in OS.get_cmdline_user_args():
		game.set_physics_process(false)
		game.hud.get_parent().hide()
		game.avatar.hide()
		var png_dir := ProjectSettings.globalize_path("res://../../Project Assets/07-Presentation/OrbitDIYRobot/")
		for shot in ["room","screen","off"]:
			check(robot.set_expression("off" if shot=="off" else "smile"),"set capture expression")
			var wide := str(shot)=="room"
			game.camera.global_position = robot.global_position+forward*(2.35 if wide else 1.28)+robot.global_basis.x*(.35 if wide else .06)+Vector3.UP*(1.63 if wide else 1.34)
			game.camera.look_at(robot.global_position+Vector3.UP*(.78 if wide else .88))
			game.camera.fov=62 if wide else 40
			for frame in 4: await process_frame
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(png_dir+"orbit_diy_robot_godot_"+shot+"_v006.png")==OK, "save "+shot)
	quit(1 if failed else 0)
