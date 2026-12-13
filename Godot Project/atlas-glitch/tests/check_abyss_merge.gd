extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var game=load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	game.switch_to(0)
	var sea=game.abyss_update
	var start=sea.t
	sea.food_until=sea.clock+9
	for i in 90: await physics_frame
	assert(sea.t>start and sea.response>0)
	assert(game.main_environment.environment==sea.get_node("WorldEnvironment").get_meta("sea_environment"))
	var event=InputEventKey.new()
	event.pressed=true
	event.keycode=KEY_CAPSLOCK
	game._unhandled_input(event)
	assert(not sea.volume.visible)
	event.keycode=KEY_1
	game._unhandled_input(event)
	assert(sea.mood==0)
	game.switch_to(1)
	assert(game.main_environment.environment==game.env and not sea.is_visible_in_tree())
	assert(game.main_environment.environment != sea.get_node("WorldEnvironment").get_meta("sea_environment"))
	game.switch_to(0)
	assert(game.camera.current and sea.camera == game.camera and not sea.get_node("Camera3D").current)
	print("PASS animated caustics, feeding, presets, toggle, environment isolation and shared camera")
	quit()
