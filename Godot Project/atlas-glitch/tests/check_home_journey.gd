extends SceneTree

const Journey := preload("res://scripts/home_journey.gd")
const ROOMS := ["深海共生舱", "轨道观星站", "云端花园"]
const ACTIONS := ["投喂", "陨石", "茶杯"]
var game
var folder: String
var failures := 0


func _initialize():
	run.call_deferred()


func check(ok: bool, description: String):
	if not ok:
		failures += 1
		push_error(description)


func start_game():
	game = load("res://scenes/habitats.tscn").instantiate()
	game.abyss_save_path = folder.path_join("abyss.json")
	game.orbit_save_path = folder.path_join("orbit.json")
	game.market_save_path = folder.path_join("market.cfg")
	game.wrist_save_path = folder.path_join("wrist.cfg")
	root.add_child(game)


func check_orders():
	# Vary the in-memory states without writing a fixture for each permutation.
	for order in [[0,1,2], [0,2,1], [1,0,2], [1,2,0], [2,0,1], [2,1,0]]:
		game.wrist_terminal.records = 0
		game.orbit_cleanup.total = 0
		game.garden_market.data.placed = ""
		check(Journey.count(game) == 0, "Each order starts empty")
		for step in order.size():
			var room: int = order[step]
			game.switch_to(room)
			check(Journey.hint(game).contains(ACTIONS[room]), "Current room action " + str(room))
			match room:
				0: game.wrist_terminal.records = 4
				1: game.orbit_cleanup.total = 9
				2: game.garden_market.data.placed = "cup"
			check(Journey.completed(game, room), "Room completed " + str(room))
			check(Journey.count(game) == step + 1, "One stamp per room " + str(order))
			var tip := Journey.hint(game)
			if step == 2:
				check(tip == "长按 Tab 查看三境纪念章", "Final badge " + str(order))
			else:
				var next := (room + 1) % 3
				if Journey.completed(game, next):
					next = (next + 1) % 3
				check(tip.contains(ROOMS[next]), "Route skips completed rooms " + str(order))
	game.wrist_terminal.records = 0
	game.orbit_cleanup.total = 0
	game.garden_market.data.placed = ""


func run():
	folder = OS.get_temp_dir().path_join("atlas-journey-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_absolute(folder) != OK:
		push_error("Cannot isolate journey saves")
		quit(1)
		return
	start_game()
	await process_frame
	check(Journey.count(game) == 0, "Fresh resident")
	for glass in game.hourglasses:
		check(not glass.has_node("JourneySeal"), "No souvenir before all three rooms")
	for room in 3:
		var detail := Journey.detail(game, room)
		check(detail.contains(ACTIONS[room]) and not detail.contains("\n"), "Single-line action " + str(room))
	check_orders()

	# Exercise the original v1.0.0 save writers and reload the actual scene.
	game.switch_to(2)
	game.garden_market.place("cup")
	check(Journey.count(game) == 1 and game.garden_market.data.coins == 300, "Free cup earns the garden stamp")
	game.switch_to(0)
	game.abyss_update.feeder_used.emit()
	check(Journey.count(game) == 2 and Journey.detail(game, 0).contains("1 份"), "Feeder earns one record")
	check(game.wrist_terminal._save(0, true), "Trade the last record for a chart")
	game.free()
	start_game()
	check(Journey.count(game) == 2 and not Journey.completed(game, 1), "Restore partial progress")
	check(Journey.detail(game, 0).contains("星图"), "Trading does not revoke the abyss stamp")
	check(Journey.detail(game, 2).contains("枝间茶杯"), "Restore the placed item")

	# Older daily catalogues may be the only evidence left of a feeding.
	check(game.wrist_terminal._save(0, false), "Empty wrist fixture")
	game.abyss_update.progress.observe(0)
	check(not Journey.completed(game, 0), "Coral discovery alone is not feeding")
	game.abyss_update.progress.observe(2)
	game.abyss_update._save_daily()
	game.orbit_cleanup.total = 12
	game.orbit_cleanup._save_progress()
	game.free()
	start_game()
	check(Journey.count(game) == 3, "Restore 3/3 from room saves alone")
	game.display_seal()
	for glass in game.hourglasses:
		check(glass.find_children("JourneySeal*", "Node3D", false, false).size() == 1, "One souvenir per hourglass")
		check(glass.get_node("JourneySeal").jewels.size() == 3, "Three orbiting jewels")
	game.room_selector.open()
	check(game.room_selector.stamps == [true,true,true], "Switching UI restores all three stamp colors")
	game.room_selector.close()
	check(Journey.detail(game, 0).contains("狮子鱼"), "Daily catalogue fallback")
	check(Journey.detail(game, 1).contains("12 颗"), "Use lifetime cleanup count")
	for room in 3:
		game.switch_to(room)
		check(Journey.hint(game) == "长按 Tab 查看三境纪念章", "Badge available from every room")
	game.free()
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Home journey failures: ", failures)
	quit(1 if failures else 0)
