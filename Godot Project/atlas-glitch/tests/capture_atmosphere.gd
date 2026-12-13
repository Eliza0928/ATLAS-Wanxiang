extends SceneTree
## Fixed-tick shots in a disposable profile. First argument is the output folder.
var game
var output: String
var prefix: String
var args := OS.get_cmdline_user_args()

func _initialize():
	run.call_deferred()

func shot(label: String, warmup := 6):
	for tick in warmup: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var status := image.save_png(output.path_join(label+".png"))
	print(label, " ", error_string(status)," ",game.camera.global_transform.origin," yaw ",game.yaw, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func clean():
	for layer in game.find_children("*","CanvasLayer",true,false): layer.hide()
	game.marker.hide()

func run():
	root.mode = Window.MODE_WINDOWED
	root.position = Vector2i(4000,150)
	root.unfocusable = true
	root.size = Vector2i(1440,810)
	output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	game = load("res://scenes/habitats.tscn").instantiate()
	prefix = OS.get_temp_dir().path_join("atlas-light-%d" % OS.get_process_id())
	game.market_save_path = prefix+".market"
	game.wrist_save_path = prefix+".wrist"
	game.orbit_save_path = prefix+".orbit"
	game.abyss_save_path = prefix+".sea"
	root.add_child(game)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await shot("entrance",41)
	clean()
	game.yaw = .222
	game.pitch = 0.
	await shot("orbit",12)
	if args.has("detail"):
		game.dim = true
		game.sync_lighting()
		await shot("night")
		game.dim = false
		game.sync_lighting()
		game.player.position = Vector3(1.35,.9,-2.93)
		game.yaw = .32
		game.pitch = .105
		await shot("window")
		game.player.position = Vector3(2.25,.9,3.75)
		game.yaw = .222
		game.pitch = 0.
		await process_frame
		game.use_hourglass()
		await shot("gravity",96)
		game.reset_gravity()
		await shot("landing",95)
	if not args.has("orbit-only"):
		game.switch_to(0)
		clean()
		game.player.position = Vector3(2.25,.91,3.65)
		game.player.velocity = Vector3.ZERO
		game.yaw = .55
		game.pitch = -.06
		await shot("abyss",12)
		game.yaw = 0
		await shot("desk")
		game.use_hourglass()
		await shot("dry",10)
		game.switch_to(2)
		clean()
		await shot("garden",12)
		for climate in ["cloudy","rain","sun"]:
			game.eden_update.weather.cycle()
			game.eden_update.weather._process(1.6)
			await shot(climate,8)
	game.queue_free()
	for i in 3: await process_frame
	for suffix in [".market",".wrist",".orbit",".sea",".sea.mode",".sea.bak",".sea.journal",".sea.journal.bak"]:
		if FileAccess.file_exists(prefix+suffix): DirAccess.remove_absolute(prefix+suffix)
	quit()
