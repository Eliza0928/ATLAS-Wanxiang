extends SceneTree
## Integrated happy path through the actual controls. Never opens the resident save.
var host
var game
var ui
var failures := 0
var checks := 0
var capture_dir := OS.get_environment("ATLAS_TEST_CAPTURES")
var save_file := "user://atlas_test_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)
	else:
		print("PASS ", what)

func frames(n := 2) -> void:
	for i in n: await process_frame

func capture(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	game._toast_timer = 0.01
	await frames(4)
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	check(shot.save_png(capture_dir.path_join(name + ".png")) == OK, name)

func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)

func click(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = pos
		event.global_position = pos
		root.push_input(event, true)

func press(prefix: String, index := 0) -> void:
	await frames()
	var buttons = ui.board.find_children("*", "Button", true, false)
	for b: Button in buttons:
		if not b.is_visible_in_tree() or not b.text.begins_with(prefix): continue
		if index > 0:
			index -= 1
			continue
		click(b.get_global_rect().get_center())
		await frames()
		return
	check(false, "未找到按钮 " + prefix)

func input(value: String, index := 0) -> void:
	var fields = ui.board.find_children("*", "LineEdit", true, false)
	if index < fields.size():
		fields[index].text = value
		fields[index].text_changed.emit(value)
	else: check(false, "未找到输入框 " + value)

func complete_task(who: int) -> void:
	if not game.activity:
		check(false, "任务入口 " + str(who))
		return
	var panel: Control = game.activity
	panel._process(4.5)
	await capture("activity" + str(who))
	for i in panel.goal:
		for hit in (2 if who == 1 else 1):
			click(panel.get_global_transform() * panel.target_position(i))
	await frames()
	check(not game.activity and game.ledger.profiles[who].tasks == 1, "完成任务 " + str(who))

func run() -> void:
	# Only the scripted viewport inputs should reach an off-screen capture.
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		root.mode = Window.MODE_WINDOWED
		root.position = Vector2i(4000, 200)
	host = load("res://scenes/habitats.tscn").instantiate()
	host.resident_save_path = save_file
	host.wrist_save_path = save_file + ".wrist"
	host.market_save_path = save_file + ".garden"
	host.orbit_save_path = save_file + ".orbit"
	host.abyss_save_path = save_file + ".abyss"
	root.add_child(host)
	await frames(5)
	game = host.residents
	ui = game.terminal
	if host.pause_menu.visible:
		key(KEY_ESCAPE)
		await frames()
	key(KEY_T)
	await frames(32)
	check(host.wrist_terminal.active and paused, "腕端保持可用")
	await capture("wrist")
	click(host.wrist_terminal.projection.find_children("*", "Button", true, false).filter(func(b): return b.text.contains("造物与邻里"))[0].get_global_rect().get_center())
	await frames(2)
	check(paused and not host.wrist_terminal.active, "从腕端进入平台")
	var bank = game.ledger
	check(ui.visible and ui.page == 1 and bank.active == 0, "进入造物工作室")
	await capture("create")
	input("玫瑰色的贝壳夜灯")
	await press("匹配款式")
	check(ui._kind == 1 and ui._tint == 2, "描述匹配模型与釉色")
	input("鲸落", 1)
	await press("制作并收藏")
	check(bank.items.size() == 7 and bank.profiles[0].coins == 90 and ui.page == 2, "扣除造物金币")
	await capture("collection")
	await press("摆进我的房间")
	await press("研究桌")
	key(KEY_E)
	key(KEY_RIGHT)
	await capture("placement")
	key(KEY_ENTER)
	await frames()
	var item: Dictionary = bank.find_item(7)
	check(item.get("spot") == 2 and item.get("angle") == 15 and item.get("dx") == 1, "物件微调和摆放")
	key(KEY_K)
	await frames()
	check(ui.visible and ui.selected == 7, "对准摆件进入详情")
	await press("上架交易所")
	input("42")
	await press("确认上架")
	check(bank.find_item(7).get("price") == 42, "上架作品")
	await press("切换居民")
	await press("Orion")
	check(bank.active == 1 and game.residence.who == 1, "进入轨道居民档案")
	key(KEY_O)
	await press("邻里拜访")
	await frames()
	await capture("neighbors")
	await press("进门拜访")
	await frames()
	check(bank.active == 1 and game.residence.who == 0 and bank.profiles[0].visits == 1, "拜访并保留访客钱包")
	key(KEY_O)
	await press("邻里拜访")
	await press("留下明信片")
	input("窗前的灯真好看")
	await press("寄出明信片")
	check(str(bank.profiles[0].mail).contains("窗前的灯真好看"), "明信片送达")
	await press("万象交易所")
	await capture("market")
	await press("购买")
	await press("支付并收藏")
	check(bank.find_item(7).get("owner") == 1 and bank.profiles[0].coins == 132 and bank.profiles[1].coins == 78, "两个钱包与作品归属一并结算")
	await press("摆进我的房间")
	await press("唱片柜")
	key(KEY_ENTER)
	await frames()
	check(game.residence.who == 1 and bank.find_item(7).get("spot") == 2, "回家完成跨房摆放")
	await capture("orbit")
	key(KEY_O)
	await press("我的居所")
	await press("清理陨石")
	await complete_task(1)
	key(KEY_O)
	await press("钱包与来信")
	await capture("wallet")
	await press("我的收藏")
	await press("送给朋友")
	await press("Miu")
	await press("送出礼物")
	check(bank.find_item(7).get("owner") == 2 and bank.find_item(7).get("author") == 0, "赠送保留创作者")
	await press("切换居民")
	await press("Miu")
	await capture("garden")
	key(KEY_O)
	await press("我的居所")
	await press("收集露水")
	await complete_task(2)
	key(KEY_O)
	await press("切换居民")
	await press("Luna")
	key(KEY_O)
	await press("我的居所")
	await press("追踪鱼群")
	await complete_task(0)
	key(KEY_O)
	await press("我的居所")
	await frames()
	await capture("home")
	await press("查看来信")
	await capture("mail")
	var reloaded = load("res://scripts/atlas_ledger.gd").new()
	check(reloaded.open(save_file) == "" and reloaded.profiles == bank.profiles and reloaded.items == bank.items, "重开完整恢复")
	key(KEY_ESCAPE)
	check(not paused and not ui.visible, "退出恢复游戏")
	host.queue_free()
	await frames(4)
	var user_dir := DirAccess.open("user://")
	for name in user_dir.get_files():
		if name.begins_with(save_file.get_file().get_basename()): user_dir.remove(name)
	print("ATLAS RESIDENTS ", checks, " checks / ", failures, " failures")
	quit(1 if failures else 0)
