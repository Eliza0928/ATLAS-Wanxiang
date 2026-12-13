extends SceneTree

# Run with --windowed --resolution 1280x720 --fixed-fps 60 --audio-driver Dummy
# --script res://tests/capture_journey.gd -- <destination> [art]
var game
var dest: String

func _initialize():
	run.call_deferred()

func capture(name: String, frames := 5) -> void:
	for i in frames: await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var err := frame.save_png(dest.path_join(name + ".png"))
	print(name, " ", frame.get_size(), " ", error_string(err))

func run():
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	root.position = Vector2i(4000,200)
	root.unfocusable = true
	var args := OS.get_cmdline_user_args()
	dest = args[0]
	DirAccess.make_dir_recursive_absolute(dest)
	game = load("res://scenes/habitats.tscn").instantiate()
	var save := OS.get_temp_dir().path_join("atlas-preview-%d" % OS.get_process_id())
	game.market_save_path = save + ".market"
	game.wrist_save_path = save + ".cfg"
	game.orbit_save_path = save + ".orbit"
	game.abyss_save_path = save + ".abyss"
	root.add_child(game)
	await capture("arrival", 12)
	if args.has("art"):
		for layer in game.find_children("*","CanvasLayer",true,false): layer.hide()
		for room in [1,0,2]:
			game.switch_to(room)
			for layer in game.find_children("*","CanvasLayer",true,false): layer.hide()
			game.player.position = [Vector3(1.8,1.35,3.24),Vector3(2.08,.9,3.60),Vector3(2.25,.93,3.65)][room]
			game.yaw = [.44,.43,.45][room]
			game.pitch = [-.11,-.04,.01][room]
			for i in 9:
				await physics_frame
				game.marker.hide()
			game.set_physics_process(false)
			await capture(["abyss","orbit","eden"][room], 8)
			game.set_physics_process(true)
	else:
		game.room_selector.open()
		await capture("journey", 34)
		game.room_selector.close()
		game.pause_menu.open()
		await capture("pause", 3)
		game.pause_menu.resume_game()
		game.switch_to(0)
		await capture("sea", 10)
		game.wrist_terminal.open()
		await capture("wrist", 36)
		game.wrist_terminal.close()
		game.switch_to(2)
		await capture("garden", 10)
		# Only the temporary in-memory state is used to preview the last stamp.
		game.wrist_terminal.records = 1
		game.orbit_cleanup.total = 6
		game.garden_market.data.placed = "cup"
		await capture("reward", 45)
		game.room_selector.open()
		await capture("complete", 36)
		game.room_selector.close()
		game.switch_to(0)
		game.player.position = Vector3(1.03,1.05,2.80)
		game.player.velocity = Vector3.ZERO
		game.yaw = 0.
		game.pitch = -.205
		await capture("keepsake",18)
		root.size = Vector2i(960,640)
		game.room_selector.open()
		await capture("compact",20)
	game.queue_free()
	await process_frame
	await process_frame
	for suffix in [".abyss", ".abyss.bak", ".abyss.mode", ".abyss.journal", ".abyss.journal.bak", ".orbit", ".market", ".cfg"]:
		DirAccess.remove_absolute(save + suffix)
	quit()
