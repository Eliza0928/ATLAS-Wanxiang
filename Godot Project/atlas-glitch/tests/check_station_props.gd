extends SceneTree
## Use an isolated profile with the actual packaged assets. A missing optional
## model must leave its original visible, without disabling the other three.
const Props := preload("res://scripts/station_props.gd")
var game
var failures: Array[String] = []
var checks := 0
var installed := 0


func _initialize() -> void:
	run.call_deferred()


func frames(n := 4) -> void:
	for i in n:
		await process_frame


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func inspect(anchor: MeshInstance3D, path: String) -> Node3D:
	check(anchor != null and anchor.mesh != null, path+" original anchor")
	if not anchor or not anchor.mesh:
		return null
	var holder := anchor.get_node_or_null(Props.HOLDER) as Node3D
	if not ResourceLoader.exists(path, "PackedScene"):
		check(holder == null and anchor.layers != 0, path+" original fallback")
		return null
	check(holder != null and anchor.transparency == 1.0, path+" replacement only")
	if not holder:
		return null
	installed += 1
	check(holder.get_child_count() == 1 and holder.get_child(0).scene_file_path == path, path+" correct model")
	check(holder.is_visible_in_tree(), path+" room visibility")
	var meshes := holder.find_children("*", "MeshInstance3D", true, false)
	check(not meshes.is_empty(), path+" has geometry")
	var bounds := AABB()
	var first := true
	var has_pbr := false
	var has_glow := false
	for mesh: MeshInstance3D in meshes:
		if not mesh.mesh:
			continue
		var part := mesh.global_transform * mesh.get_aabb()
		bounds = part if first else bounds.merge(part)
		first = false
		for slot in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(slot) as BaseMaterial3D
			if mat and mat.albedo_texture and mat.roughness_texture:
				has_pbr = true
			if mat and mat.next_pass is ShaderMaterial:
				has_glow = true
	var old := anchor.global_transform * anchor.get_aabb()
	check(has_pbr, path+" PBR textures")
	check(bounds.has_volume() and bounds.size.distance_to(old.size) < .035, path+" keeps original scale")
	check(bounds.get_center().distance_to(old.get_center()) < .022, path+" stays on original mount")
	if path == Props.BEACON:
		check(has_glow, "emissive glass pass")
	else:
		check(absf(bounds.position.y-old.position.y) < .004, path+" base contact")
	return holder


func run() -> void:
	game = load("res://scenes/habitats.tscn").instantiate()
	var stamp := "user://props_%d_%d_" % [OS.get_process_id(),Time.get_ticks_usec()]
	for key in ["resident","abyss","orbit","market","wrist"]:
		game.set(key+"_save_path",stamp+key)
	root.add_child(game)
	await frames(9)
	if game.pause_menu.visible:
		for down in [true,false]:
			var key := InputEventKey.new()
			key.keycode = KEY_ESCAPE
			key.pressed = down
			root.push_input(key,true)
		await frames()
	game.switch_to(1)
	await frames()
	var beacon := game.pieces[1].Beacon as MeshInstance3D
	var light := inspect(beacon,Props.BEACON)
	check(beacon.get_parent() == game.items.Beacon and game.items.Beacon is RigidBody3D, "original pickup body")
	check(game.lamps[3].get_parent() == game.items.Beacon and game.lamps[3].visible, "carried light")
	game.switch_to(0)
	await frames()
	if light:
		check(not light.is_visible_in_tree(),"station model hidden underwater")
	var pastry := game.abyss_update.find_child("ButterFold010",true,false) as MeshInstance3D
	inspect(pastry,Props.PASTRY)
	var porcelain := game.abyss_update.find_child("TidalPorcelain010",true,false) as MeshInstance3D
	check(porcelain != null and porcelain.is_visible_in_tree() and porcelain.layers != 0, "porcelain untouched")
	game.switch_to(2)
	await frames()
	var play = game.residents.play
	play.refresh()
	var pot := game.get_node("Eden/cloud_garden_v021/Eden teapot") as MeshInstance3D
	var cup := game.get_node("Eden/cloud_garden_v021/Eden cup") as MeshInstance3D
	var fitted := inspect(pot,Props.POT)
	inspect(cup,Props.CUP)
	var home := pot.global_transform
	var cup_home := cup.global_transform
	var fitted_home := fitted.global_transform if fitted else Transform3D.IDENTITY
	check(play._pot == pot, "original pouring pivot")
	play._pour = 2.7
	play._motion(1.25)
	check(play._stream.is_visible_in_tree() and not pot.global_transform.is_equal_approx(home), "pour stream and tilt")
	if fitted:
		check(not fitted.global_transform.is_equal_approx(fitted_home), "ceramic shell follows the pour")
	check(cup.global_transform.is_equal_approx(cup_home), "fixed cup")
	check(is_instance_valid(play.detail._brew) and play.detail._tea < .01, "tea surface refills")
	play._motion(1.7)
	check(pot.global_transform.is_equal_approx(home) and not play._stream.visible, "pot returns to stand")
	if fitted:
		check(fitted.global_transform.is_equal_approx(fitted_home), "restored ceramic shell")
	check(Props.install(game) == installed, "idempotent installation")
	game.switch_to(1)
	await frames()
	if light:
		check(light.is_visible_in_tree() and light.get_child_count() == 1, "one beacon on return")
	game.free()
	await frames()
	print("AGENT_RESULT ",JSON.stringify({"success":failures.is_empty(),"count":checks,"installed":installed,"errors":failures}))
	quit(0 if failures.is_empty() else 1)
