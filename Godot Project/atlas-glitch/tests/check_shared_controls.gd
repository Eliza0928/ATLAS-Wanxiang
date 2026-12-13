extends SceneTree
var game
func _initialize(): run.call_deferred()
func frames(n):
	for i in n: await physics_frame
func tap(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=true
	Input.parse_input_event(e)
	await frames(2)
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await frames(2)
func hold(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=true
	Input.parse_input_event(e)
	await frames(30)
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
func run():
	game=load("res://scenes/habitats.tscn").instantiate()
	game.abyss_save_path="user://test_shared_controls_%d.json" % OS.get_process_id()
	game.wrist_save_path = OS.get_temp_dir()+"/atlas-shared-wrist-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	await frames(4)
	for room in [0,1,2]:
		game.switch_to(room)
		game.player.position=Vector3(2.25,2,3.65) if room==2 else Vector3(0,2,1.2)
		game.player.velocity=Vector3.ZERO
		game.yaw=0
		game.pitch=0
		await frames(3)
		var y=game.player.position.y
		await hold(KEY_Q)
		assert(game.player.position.y>y+.15)
		y=game.player.position.y
		await hold(KEY_E)
		assert(game.player.position.y<y-.15)
		assert(game.held.is_empty())
		var before=game.third
		await tap(KEY_V)
		assert(game.third!=before)
		assert(game.camera.current and game.abyss_update.camera==game.camera)
	print("PASS Q/E elevation and V view in all three rooms; E does not interact")
	game.third=false
	game.switch_to(0)
	var sea=game.abyss_update
	assert(not sea.demo and not sea.touring and sea.reef.slots.size()==9)
	await tap(KEY_CAPSLOCK)
	assert(not game.abyss_flooded and not sea.volume.visible)
	game.switch_to(1)
	game.switch_to(0)
	assert(not game.abyss_flooded and game.main_environment.environment == game.dry_environment)
	game.player.position = Vector3(0,3,1.2)
	game.player.velocity = Vector3.ZERO
	await hold(KEY_Q)
	assert(game.player.position.y < 2.5 and game.items.Beacon.gravity_scale == 1.0)
	await tap(KEY_CAPSLOCK)
	var start_y = game.player.position.y
	await hold(KEY_Q)
	assert(game.player.position.y > start_y + .15 and game.items.Beacon.gravity_scale == 0.0)
	print("PASS dry gravity, disabled ascent, room return and reflooded ascent")
	var target=sea.points()[2]
	game.player.position=target+Vector3(-1.8,-.2,0.0)
	game.player.velocity=Vector3.ZERO
	game.update_camera()
	var aim=game.eye.direction_to(target)
	game.yaw=atan2(-aim.x,-aim.z)
	game.pitch=asin(aim.y)
	await frames(3)
	await tap(KEY_F)
	assert(sea.food_until>sea.clock and (sea.caught()&4)!=0)
	assert(game.wrist_terminal.records == 1)
	DirAccess.remove_absolute(game.wrist_save_path)
	await tap(KEY_B)
	assert(sea.rewards.book.visible)
	await tap(KEY_TAB)
	assert(game.world==1 and not sea.rewards.book.visible and not sea.get_node("HUD").visible)
	print("PASS F feeder/collection; B catalogue; Tab closes modal and changes room")
	game.queue_free()
	await frames(3)
	quit()
