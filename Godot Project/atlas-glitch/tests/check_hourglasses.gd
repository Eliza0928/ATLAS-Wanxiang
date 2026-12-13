extends SceneTree

var game
var failures := 0

func _initialize():
	run.call_deferred()

func frames(count: int):
	for i in count: await physics_frame

func check(ok: bool, description: String):
	if ok:
		print("PASS ", description)
	else:
		failures += 1
		push_error(description)

func tap(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func aim_at_glass():
	game.update_camera()
	var toward: Vector3 = game.eye.direction_to(game.hourglasses[game.world].global_position)
	game.yaw = atan2(-toward.x,-toward.z)
	game.pitch = asin(toward.y)
	await frames(3)
	check(game.focus == "Hourglass" and game.prompt.text.contains("触碰"), "reticle and hint in room %d" % game.world)

func use_wrist():
	tap(KEY_T)
	var button: Button = game.wrist_terminal.hourglass
	check(paused and button.is_visible_in_tree() and button.text.contains(game.glass_action()), "wrist matches room action")
	button.pressed.emit()
	check(not paused, "wrist returns to play")

func run():
	game = load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	await frames(8)
	check(not game.items.has("Weight") and game.find_children("Weight*", "", true, false).is_empty(), "no weight mesh or pickup in either room")
	for lamp in game.lamps.slice(0,3):
		check(lamp.is_visible_in_tree(), "station fill active")
	check(game.lamps[0].shadow_enabled and game.env.ssao_enabled, "key shadow and contact shading")
	tap(KEY_L)
	await frames(2)
	check(not game.lamps[0].visible and not game.window_accents.visible, "night mode")
	tap(KEY_L)
	await aim_at_glass()
	var forward: Vector3 = -game.view.z
	tap(KEY_F)
	check(game.reversed_gravity and game.items.Beacon.gravity_scale < 0, "F reverses loose objects and player")
	await frames(115)
	check(game.player.is_on_floor() and game.player.position.y > 5 and game.items.Beacon.position.y > 5, "ceiling landing")
	check(-game.view.z.dot(forward) > .90, "roll keeps heading")
	use_wrist()
	await frames(95)
	check(not game.magnet and game.items.Beacon.gravity_scale == 1 and game.player.position.y < 1, "gravity restored")
	tap(KEY_G)
	game.switch_to(0)
	await frames(3)
	check(not game.magnet and not game.lamps[0].visible and game.items.Beacon.gravity_scale == 0, "room swap clears inversion and station light")
	await aim_at_glass()
	tap(KEY_F)
	check(not game.abyss_flooded and not game.sparks.visible and not game.abyss_update.volume.visible and game.main_environment.environment == game.dry_environment, "instant drain")
	use_wrist()
	check(game.abyss_flooded and game.sparks.visible and game.abyss_update.volume.visible and game.items.Beacon.gravity_scale == 0, "instant refill")
	game.switch_to(2)
	game.player.position = Vector3(1.7,.94,-.7)
	await frames(10)
	await aim_at_glass()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	if DisplayServer.get_name() == "headless": tap(KEY_F)
	else: game._unhandled_input(click)
	var echo = game.eden_update.echo
	await frames(120)
	check(echo.playing and echo.animator.is_playing() and echo.animator.current_animation_position > .2 and game.replay_view, "desk interaction runs original tree animation")
	tap(KEY_ESCAPE)
	await frames(2)
	check(not game.replay_view and game.camera.position.is_equal_approx(game.eye), "return to player camera")
	use_wrist()
	check(echo.animator.current_animation_position < .1, "rewind to beginning")
	await frames(810)
	var left: Vector3 = echo.rig.to_global(echo.rig.get_bone_global_pose(echo.feet[0]).origin)
	var right: Vector3 = echo.rig.to_global(echo.rig.get_bone_global_pose(echo.feet[1]).origin)
	check(absf(minf(left.y, right.y) - .045) < .01, "planted foot on moss during low pose")
	check(Vector2(left.x,left.z).length() < 1.1 and Vector2(right.x,right.z).length() < 1.1, "echo on central lawn")
	await frames(1120)
	check(not echo.playing and not game.replay_view and not echo.anchor.visible, "complete playback and fade")
	tap(KEY_G)
	game.switch_to(1)
	await frames(3)
	check(not echo.playing and not game.replay_view and not game.eden_update.hourglass.active and game.lamps[0].visible, "switch cancels playback and restores lights")
	game.queue_free()
	await frames(2)
	quit(1 if failures else 0)
