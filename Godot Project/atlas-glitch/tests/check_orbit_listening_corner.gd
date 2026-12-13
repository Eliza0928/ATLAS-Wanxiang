extends SceneTree

var failed := false

func verify(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		push_error(message)
		failed = true

func world_bounds(prop: Node3D) -> AABB:
	var result := AABB()
	for part: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = part.global_transform * part.get_aabb()
		result = result.merge(b) if result.has_volume() else b
	return result

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	for i in 5: await physics_frame
	var props: Node3D = game.get_node("Orbit/OrbitFurnishings")
	var bench := world_bounds(props.get_node("ListeningBench"))
	var deck := world_bounds(props.get_node("Turntable"))
	var board := world_bounds(props.get_node("AstrolabeBoard"))
	print("Geometry ", bench, " / ", deck, " / ", board)
	verify(absf(bench.position.y) < .002, "bench rests on floor")
	verify(absf(deck.position.y - .45) < .002 and absf(props.get_node("ListeningBench").to_local(props.get_node("Turntable").global_position).x - .379) < .001 and absf(props.get_node("ListeningBench").to_local(props.get_node("Turntable").global_position).z) < .001, "record player sits on the approved bentwood tray position")
	verify(board.position.y > deck.end.y + .10 and absf(board.end.x - 4.508) < .013, "chart back sits at right wall panel, clear of the player lid")
	verify(not bench.intersects(world_bounds(props.get_node("EggChair"))), "bench clears high-back chair")
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var clearance := BoxShape3D.new()
	clearance.size = Vector3(2.398, 2.498, 1.998)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = clearance
	query.transform = Transform3D(Basis.IDENTITY, Vector3(2.25,1.25,3.5))
	query.collision_mask = 1
	verify(space.intersect_shape(query, 1).is_empty(), "2.4 by 2 metre door approach clear")
	var bodies: Array = []
	for box: AABB in [bench, deck, board]:
		var centre := box.get_center()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(3.55,centre.y,centre.z), centre, 1))
		verify(not hit.is_empty() and absf(hit.position.x - box.position.x) < .015 and hit.collider in game.furnishing_bodies[1], "individual furniture collision matches visible bounds")
		if hit.has("collider"): bodies.append(hit.collider)
	if "--capture" in OS.get_cmdline_user_args():
		game.set_physics_process(false)
		game.hud.get_parent().hide()
		game.avatar.hide()
		game.get_node("OrbitFX").hint.get_parent().hide()
		for shot in ["room","detail"]:
			var wide: bool = shot == "room"
			game.camera.global_position = Vector3(.90,1.60,3.96) if wide else Vector3(2.12,1.30,2.59)
			game.camera.look_at(Vector3(3.99,.92,2.17) if wide else Vector3(4.24,.695,3.04))
			game.camera.fov = 66 if wide else 46
			for i in 12: await process_frame
			await RenderingServer.frame_post_draw
			var file := ProjectSettings.globalize_path("res://../../Project Assets/07-Presentation/OrbitListeningCorner/orbit_listening_godot_"+shot+"_v001.png")
			verify(root.get_texture().get_image().save_png(file) == OK, "saved live "+shot+" screenshot")
	for room_id in [0,1]:
		game.switch_to(room_id)
		for i in 3: await physics_frame
		for prop_name in ["ListeningBench","Turntable","AstrolabeBoard"]:
			verify(props.get_node(prop_name).is_visible_in_tree() == (room_id == 1), prop_name+" room visibility")
		for body in bodies:
			verify(body.collision_layer == (1 if room_id == 1 else 0), "collision toggles with room")
	quit(1 if failed else 0)
