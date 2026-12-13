extends SceneTree

var failed := false

func check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		push_error(message)
		failed = true

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene = load("res://scenes/habitats.tscn").instantiate()
	root.add_child(scene)
	for i in 5: await physics_frame
	var furnishings: Node3D = scene.rooms[1].get_node("OrbitFurnishings")
	var preview = load("res://scenes/orbit_preview.tscn").instantiate()
	for item in [["EggChair","OrbitHighBackEggChair","orbit_high_back_egg_chair","Seat"],["LoungeChair","OrbitMaglevLoungeChair","orbit_maglev_lounge_chair","Lounge"]]:
		var chair: Node3D = furnishings.get_node(item[0])
		var path := "res://models/%s_v003.glb" % item[2]
		check(chair.scene_file_path == path and preview.get_node("Furniture/"+item[1]).scene_file_path == path, item[0]+" live and preview use v003")
		check(chair.get_meta("action") == item[3],item[0]+" action preserved")
		var found := false
		for body: StaticBody3D in scene.furnishing_bodies[1]:
			if body.get_meta("id","") != item[3]: continue
			var hit = scene.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(body.position+Vector3.UP*2.5,body.position,1))
			found = body.collision_layer == 1 and hit.get("collider") == body
		check(found,item[0]+" physics ray hits active chair body")
	check(not furnishings.has_node("Pendant") and furnishings.get_child_count()==10,"release seating layout keeps the pendant removed")
	preview.free()
	if "--capture" in OS.get_cmdline_user_args():
		scene.set_physics_process(false)
		scene.hud.get_parent().hide()
		scene.camera.global_position = Vector3(1.05,1.54,-.38)
		scene.camera.look_at(Vector3(3.42,.66,-.33))
		scene.camera.fov = 52
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw
		var path := ProjectSettings.globalize_path("res://../../Project Assets/07-Presentation/OrbitRoom/orbit_chairs_godot_v003.png")
		check(root.get_texture().get_image().save_png(path)==OK,"saved live Orbit seating area")
		# Temporary inspection light for the material comparison only.
		var key := OmniLight3D.new()
		scene.add_child(key)
		key.position = Vector3(1.9,2.45,-.3)
		key.omni_range = 6
		key.omni_attenuation = .65
		key.light_energy = 1.65
		scene.env.ambient_light_energy = .36
		scene.env.tonemap_exposure = .98
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(path.replace("godot_v003", "inspection_v003")) == OK, "saved neutral-light material check")
	quit(1 if failed else 0)
