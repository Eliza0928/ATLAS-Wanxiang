extends SceneTree

var failed := false

func verify(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		failed = true
		push_error(message)

func bounds_in(node: Node3D, frame: Node3D) -> AABB:
	var result := AABB()
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var transform: Transform3D = frame.global_transform.affine_inverse() * part.global_transform
		var box: AABB = transform * part.get_aabb()
		result = result.merge(box) if result.has_volume() else box
	return result

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	for i in 5: await physics_frame
	var galley: Node3D = game.get_node("Orbit/OrbitFurnishings/Galley")
	var counter: Node3D = galley.get_node("KitchenCounter")
	verify(counter.scene_file_path == "res://models/orbit_kitchen_counter_v003.glb", "live kitchen uses the approved v003 asset")
	verify(not galley.has_node("Cabinet") and not galley.has_node("Backsplash"), "old primitive cabinet removed")
	verify(galley.find_children("*", "Light3D", true, false).is_empty(), "kitchen has no local point-light hotspot")
	for lamp in game.orbit_ceiling_lamps:
		verify(lamp.global_position.y > 5.8 and (-lamp.global_basis.z).dot(Vector3.DOWN) > .99, "main illumination follows ceiling strips downward")
	var box := bounds_in(counter, galley)
	verify(absf(box.size.x - 2.2) < .003 and absf(box.size.y - 2.2) < .003 and box.size.z < .66, "2.20 metre kitchen at full scale")
	verify(absf(box.position.y) < .001, "cabinet rests on floor")
	var appliance_boxes: Array[AABB] = []
	for appliance_name in ["coffee_machine", "kettle", "toaster"]:
		var appliance: Node3D = galley.get_node(appliance_name)
		var appliance_box := bounds_in(appliance, galley)
		verify(appliance.scene_file_path == "res://models/"+appliance_name+"_v001.glb", appliance_name+" original model preserved")
		verify(absf(appliance_box.position.y - .902) < .003, appliance_name+" seated on worktop")
		verify(appliance_box.end.x < .45 and appliance_box.position.x > -1.0, appliance_name+" clears sink")
		verify(appliance_box.position.z > -.31 and appliance_box.end.z < .20, appliance_name+" fits worktop depth")
		for other in appliance_boxes:
			verify(not appliance_box.intersects(other), appliance_name+" clears neighboring appliances")
		appliance_boxes.append(appliance_box)
	var total_triangles := 0
	for part: MeshInstance3D in counter.find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			total_triangles += part.mesh.surface_get_array_index_len(surface) / 3
			var mat: StandardMaterial3D = part.get_active_material(surface)
			verify(mat != null, "runtime material imported")
			for channel in [BaseMaterial3D.TEXTURE_ALBEDO, BaseMaterial3D.TEXTURE_NORMAL, BaseMaterial3D.TEXTURE_EMISSION, BaseMaterial3D.TEXTURE_ROUGHNESS, BaseMaterial3D.TEXTURE_METALLIC]:
				var texture: Texture2D = mat.get_texture(channel)
				verify(texture == null or max(texture.get_width(), texture.get_height()) <= 2048, "runtime texture within 2K")
	verify(total_triangles <= 20000, "runtime geometry below 20k triangles")
	var target := galley.to_global(Vector3(0, .55, 0))
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(target + Vector3(0,0,-1.0), target, 1))
	verify(not hit.is_empty() and hit.position.z > 3.6 and hit.position.z < 3.8, "front collision blocks walking through cabinet")
	var body = hit.get("collider")
	var query := PhysicsShapeQueryParameters3D.new()
	var clearance := BoxShape3D.new()
	clearance.size = Vector3(2.398, 2.498, 1.998)
	query.shape = clearance
	query.transform = Transform3D(Basis.IDENTITY, Vector3(2.25,1.25,3.5))
	query.collision_mask = 1
	verify(game.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(), "entry approach remains clear")
	if "--capture" in OS.get_cmdline_user_args():
		game.set_physics_process(false)
		game.hud.get_parent().hide()
		game.avatar.hide()
		for shot in (["room","close","ceiling"] if "--light-review" in OS.get_cmdline_user_args() else ["room","close"]):
			var wide: bool = shot == "room"
			game.camera.global_position = Vector3(.70,1.66,1.62) if wide else Vector3(.70,1.40,2.66)
			game.camera.look_at(galley.to_global(Vector3(0,1.1,0)) if wide else galley.to_global(Vector3(.25,1.08,0)))
			game.camera.fov = 62 if wide else 54
			if shot == "ceiling":
				game.camera.global_position = Vector3(1.2,1.7,1.0)
				game.camera.look_at(Vector3(0,4.0,0))
				game.camera.fov = 95
			for i in 8: await process_frame
			await RenderingServer.frame_post_draw
			var suffix := "_softlight_v004.png" if "--light-review" in OS.get_cmdline_user_args() else "_v003.png"
			var path := ProjectSettings.globalize_path("res://../../Project Assets/07-Presentation/OrbitKitchenCounter/orbit_kitchen_counter_godot_"+shot+suffix)
			verify(root.get_texture().get_image().save_png(path) == OK, "saved "+shot+" live screenshot")
	game.switch_to(0)
	for i in 3: await physics_frame
	verify(game.world == 0 and not galley.is_visible_in_tree(), "kitchen hidden in Abyss")
	verify(body != null and body.collision_layer == 0, "kitchen collision disabled in Abyss")
	for lamp in game.orbit_ceiling_lamps:
		verify(not lamp.is_visible_in_tree(), "Orbit ceiling lights do not leak into Abyss")
	game.switch_to(1)
	for i in 3: await physics_frame
	verify(game.world == 1 and galley.is_visible_in_tree() and body.collision_layer == 1, "kitchen restores on return")
	game.dim = true
	game.set_physics_process(true)
	for i in 3: await physics_frame
	for lamp in game.orbit_ceiling_lamps:
		verify(not lamp.visible, "ceiling lighting respects dim mode")
	game.dim = false
	for i in 3: await physics_frame
	for lamp in game.orbit_ceiling_lamps:
		verify(lamp.is_visible_in_tree(), "ceiling lights restore with room lighting")
	quit(1 if failed else 0)
