extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var game = load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	for j in 8: await physics_frame
	var fx = game.get_node("OrbitFX")
	assert(fx.chart.get_node("FlightModel").get_child_count() > 0)
	assert(fx.find_children("*","FogVolume",true,false).is_empty())
	assert(not fx.has_node("RightWallSurvey"))
	assert(fx.chart.position.y > .65 and fx.chart.position.y < 1.3)
	var event := InputEventKey.new()
	event.keycode = KEY_J
	event.pressed = true
	fx._unhandled_key_input(event)
	assert(fx.enabled)
	game.switch_to(0)
	for j in 2: await process_frame
	assert(not fx.visible)
	assert(game.main_environment.environment != game.env)
	game.switch_to(1)
	event.keycode = KEY_H
	fx._unhandled_key_input(event)
	for j in 2: await process_frame
	assert(not fx.enabled and not game.env.volumetric_fog_enabled)
	fx._unhandled_key_input(event)
	for j in 2: await process_frame
	assert(fx.visible and not game.env.volumetric_fog_enabled)
	print("PASS Orbit FX: flight hologram, removed fog/scan, H toggle, Abyss isolation and re-enable")
	quit()
