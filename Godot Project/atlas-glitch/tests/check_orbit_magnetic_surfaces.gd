extends SceneTree

var game
var failures := 0

func _initialize(): run.call_deferred()

func frames(count: int):
	for i in count: await physics_frame

func verify(ok: bool, label: String):
	if ok: print("PASS ",label)
	else:
		failures += 1
		push_error(label)

func caps():
	var event := InputEventKey.new()
	event.keycode = KEY_CAPSLOCK
	event.pressed = true
	game._unhandled_input(event)

func run():
	game = load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	await frames(5)
	for up in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD,Vector3.DOWN]:
		game.reset_gravity()
		game.player.position = Vector3(0,4.2,0)
		game.player.velocity = Vector3.ZERO
		var toward: Vector3 = -up
		game.yaw = atan2(-toward.x,-toward.z)
		game.pitch = clampf(asin(toward.y),-1.38,1.38)
		game.update_camera()
		caps()
		await frames(130)
		verify(game.magnetic_hourglass.is_visible_in_tree(), "hourglass active on shell")
		verify(game.magnet and game.player.is_on_floor() and game.player.get_floor_normal().dot(up)>.99 and game.avatar.global_basis.y.dot(up)>.99,"feet against shell "+str(up))
		if up==Vector3.LEFT:
			game.yaw=0
			var walk := InputEventKey.new()
			walk.keycode=KEY_D
			walk.pressed=true
			Input.parse_input_event(walk)
			await frames(48)
			walk.pressed=false
			Input.parse_input_event(walk)
			await frames(12)
			verify(game.magnet and game.player.up_direction==Vector3.DOWN and game.player.is_on_floor(),"walk from right wall onto ceiling")
		if up==Vector3.DOWN:
			var start: Vector3 = game.player.position
			var key := InputEventKey.new()
			key.keycode=KEY_D
			key.pressed=true
			Input.parse_input_event(key)
			await frames(12)
			key.pressed=false
			Input.parse_input_event(key)
			verify(start.distance_to(game.player.position)>.2 and absf(start.y-game.player.position.y)<.02,"ceiling travel")
		caps()
		verify(not game.magnetic_hourglass.visible, "hourglass stowed")
		verify(not game.magnet and game.player.up_direction==Vector3.UP,"restore vertical gravity")
	quit(1 if failures else 0)
