extends SceneTree
## Run via Tools/Utilities/check_release.py in a disposable save directory.
func _initialize():
	run.call_deferred()

func run():
	var game = load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	for i in 10: await physics_frame
	var station = game.rooms[1]
	var sky = station.get_node("Aurora")
	var clock = game.window_accents.get_node("OrbitDial")
	assert(sky.is_visible_in_tree() and clock.is_visible_in_tree() and station.has_node("AftMark"))
	assert(game.eden_update.blossoms.multimesh.instance_count > 90)
	var lamp: Vector2 = game.camera.unproject_position(game.items.Beacon.global_position)
	var chair: Vector2 = game.camera.unproject_position(game.cockpit.global_position + Vector3.UP)
	assert(absf(lamp.x - chair.x) > root.size.x*.13)
	game.clock += 9.1
	game.update_room_help()
	assert(game.room_help.modulate.a < .01)
	game.expanded_help = true
	game.update_room_help()
	assert(game.room_help.modulate.a == 1.)
	game.expanded_help = false
	game.dim = true
	game.sync_lighting()
	assert(not clock.is_visible_in_tree() and sky.is_visible_in_tree())
	game.dim = false
	game.switch_to(0)
	assert(not sky.is_visible_in_tree())
	var wet = game.main_environment.environment
	game.abyss_update.set_look(0)
	game.abyss_update.set_look(1)
	assert(game.abyss_update.get_node("BedLight").light_color.r > .9)
	game.use_hourglass()
	assert(not game.dry_environment.volumetric_fog_enabled and not game.abyss_update.volume.visible)
	game.use_hourglass()
	assert(game.main_environment.environment == wet)
	game.switch_to(2)
	var weather = game.eden_update.weather
	var start = weather.sun.light_energy
	for i in 2:
		weather.cycle()
		weather._process(1.6)
	assert(weather.rain.visible and weather.sun.light_energy < start and weather.pollen_material.albedo_color.a < .01)
	weather.cycle()
	weather._process(3.2)
	assert(not weather.rain.visible and is_equal_approx(start,weather.sun.light_energy))
	game.eden_update.hd_quality = false
	game.eden_update.apply_quality()
	assert(not game.eden_update.blossoms.visible and not weather.pollen.visible)
	game.switch_to(1)
	assert(clock.is_visible_in_tree() and game.main_environment.environment == game.env)
	game.queue_free()
	for i in 2: await process_frame
	print("PASS entry framing, chart, HUD, damp/dry light, three weather states and reduced graphics")
	quit()
