extends SceneTree
## End-to-end checks on the actual three-room build and its active Residents controller.
# Desktop packs register the artistic dependencies from the autoload at boot.
var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func frames(n: int) -> void:
	for i in n: await process_frame


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func press_key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func inspect(game, layer) -> void:
	check(load("res://scripts/atlas_abyss_sync.gd").install(game) == layer, "idempotent installation")
	for label in ["Canopy011", "WindowTrim011", "GillCovers011", "FishPress", "FeederDial", "Eelgrass", "ReturnBeacon"]:
		var spot := layer.get_node_or_null(label) as Node3D
		check(spot and spot.is_visible_in_tree(), label + " on display")
		if not spot: continue
		var meshes := spot.find_children("*", "MeshInstance3D", true, false)
		check(not meshes.is_empty() and meshes[0].mesh and meshes[0].get_active_material(0), label + " has material")
	check(layer.get_node("WindowTrim011").get_child_count() == 2, "left and right window trim")
	check(layer.get_node("GillCovers011").get_child_count() == 4, "four vents")
	check(layer.furnishings.pulls.size() == 2, "pair of shell pulls")
	var body := layer.press.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var press_zone := body.global_transform * body.get_aabb()
	check(press_zone.position.z > -1.852 and press_zone.end.z < -1.598 and press_zone.end.x < 3.712,
		"press clears player art, timer and aquarium")
	check(absf(press_zone.position.y - .826) < .001, "printing tray sits on desk")
	check(layer.furnishings.cup and layer.furnishings.cup.get_meta("liquid_radii", []).size() == 144,
		"coffee fitted to scalloped rim")
	check(layer.beacon.lens.get_shader_parameter("glaze") != null and layer.beacon.spill.light_energy > 0., "working beacon")
	check(layer.grass_meshes.size() > 0 and layer.grass_meshes[0].get_blend_shape_value(0) > 0., "swaying blades")
	var pivot: Node3D = game.hourglasses[0].pivot
	check(pivot.get_child_count() == 2 and not pivot.get_child(0).visible and pivot.get_child(1).is_visible_in_tree(),
		"only the new hourglass on the original interactive pivot")
	check(layer.chronometer.elapsed > 0., "sand animation")
	var play = game.residents.play
	var found: Array = play.targets.filter(func(a): return a.id == "fish_press")
	check(found.size() == 1, "exactly one printing target")
	if found.size() != 1: return
	game.residents.residence._look_from(Vector3(1.96, 1.62, -1.73), found[0].point)
	await frames(4)
	play._cooldown = 0.
	play._pick()
	check(play.focus.get("id", "") == "fish_press", "press reachable at standing height")
	if play.focus.get("id", "") != "fish_press": return
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = root.get_visible_rect().size * .5
		e.global_position = e.position
		root.push_input(e, true)
	await frames(26)
	check(layer.press.card.visible and layer.press.printed == game.abyss_update.get_node("MarineSwimmer").active_key,
		"prints the current visitor")
	check(layer.press.glow.light_energy > 0., "roller lights up")
	layer.press.advance(6.6, game.camera)
	check(layer.press.card.visible and layer.press.card.position.is_equal_approx(layer.press.TRAY), "resting postcard")
	game.switch_to(1)
	await frames(5)
	check(not layer.is_visible_in_tree() and not pivot.is_visible_in_tree(), "isolated from Orbit")
	game.switch_to(0)
	await frames(5)
	check(layer.is_visible_in_tree() and pivot.is_visible_in_tree(), "visible again after return")


func run() -> void:
	var token := "sync_abyss_%d_%d." % [OS.get_process_id(), Time.get_ticks_usec()]
	var base := "user://" + token
	var game = load("res://scenes/habitats.tscn").instantiate()
	game.resident_save_path = base + "resident"
	game.abyss_save_path = base + "abyss"
	game.orbit_save_path = base + "orbit"
	game.market_save_path = base + "market"
	game.wrist_save_path = base + "wrist"
	root.add_child(game)
	await frames(8)
	if game.pause_menu.visible: press_key(KEY_ESCAPE)
	await frames(3)
	game.switch_to(0)
	await frames(6)
	var layer = game.abyss_update.get_node_or_null("AbyssSync")
	check(layer != null, "installed by the game")
	if layer: await inspect(game, layer)
	game.free()
	await frames(5)
	var tmp := DirAccess.open("user://")
	for path in tmp.get_files():
		if path.begins_with(token): tmp.remove(path)
	print("AGENT_RESULT ", JSON.stringify({"checks": checks, "failed": errors, "success": errors.is_empty()}))
	quit(0 if errors.is_empty() else 1)
