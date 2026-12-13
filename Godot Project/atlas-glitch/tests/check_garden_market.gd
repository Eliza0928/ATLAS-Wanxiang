extends SceneTree
var game
var market
var capture := false
var folder := ""
var failed := false

func _initialize():
	run.call_deferred()

func frames(count: int):
	for i in count: await process_frame

func check(ok: bool, description: String):
	if not ok:
		failed = true
		push_error(description)

func click(caption: String):
	for b in market.backdrop.find_children("*","Button",true,false):
		if b.text == caption and not b.disabled:
			if DisplayServer.get_name() == "headless":
				b.pressed.emit()
				return
			await frames(2)
			if market.scroll.is_ancestor_of(b):
				market.scroll.ensure_control_visible(b)
				await frames(2)
			var point: Vector2 = b.get_global_rect().get_center()
			var motion := InputEventMouseMotion.new()
			motion.position = point
			root.push_input(motion,true)
			for pressed in [true,false]:
				var event := InputEventMouseButton.new()
				event.button_index = MOUSE_BUTTON_LEFT
				event.position = point
				event.pressed = pressed
				root.push_input(event,true)
			return
	check(false,"缺少按钮 "+caption)

func shot(name_: String):
	await frames(4)
	if capture:
		check(root.get_texture().get_image().save_png(folder+"/"+name_+".png")==OK,"截图写入")
		await frames(12)

func run():
	var run_dir := OS.get_temp_dir()+"/garden-market-"+str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(run_dir)
	var args := OS.get_cmdline_user_args()
	if args.size():
		folder = args[0]
		capture = true
	game = load("res://scenes/habitats.tscn").instantiate()
	game.market_save_path = run_dir+"/market.cfg"
	game.abyss_save_path = run_dir+"/abyss.json"
	game.orbit_save_path = run_dir+"/orbit.json"
	game.wrist_save_path = run_dir+"/wrist.cfg"
	root.add_child(game)
	game.switch_to(2)
	market = game.garden_market
	check(market.meshes.size()==3,"房间模型")
	await shot("room")
	var previous := Input.mouse_mode
	var e := InputEventKey.new()
	e.keycode = KEY_B
	e.pressed = true
	root.push_input(e,true)
	check(paused and market.backdrop.visible,"打开")
	await shot("market")
	await click("查看物品")
	await shot("detail")
	await click("模拟购买")
	await shot("receipt")
	market.buy("lamp")
	check(market.data.coins==220 and market.data.bought==["lamp"],"购买只扣一次")
	await click("我的收藏")
	await shot("collection")
	await click("查看物品")
	await click("摆放到书桌")
	check(not paused and Input.mouse_mode==previous and is_instance_valid(market.placed),"摆放和恢复输入")
	if capture:
		game.third = false
		game.player.position = Vector3(2.37,0.93,-0.34)
		game.yaw = 0
		game.pitch = -0.64
	await shot("placed")
	if capture:
		root.size = Vector2i(800,500)
		await frames(4)
	market.open()
	await click("我的上架")
	await click("预览上架")
	await click("确认上架")
	check(market.data.status=="上架中","上架")
	await click("集市")
	check(str(market.body.find_children("*","Button",true,false).size())=="3","上架可见")
	market.buy("cup")
	check(market.data.coins==220,"不可自购")
	await click("我的上架")
	await click("下架")
	await click("集市")
	check(market.body.find_children("*","Button",true,false).size()==2,"下架隐藏")
	await click("我的上架")
	await click("预览上架")
	await click("确认上架")
	await click("模拟他人购买")
	market.change_listing(true)
	check(market.data.coins==280 and market.data.status=="已售出","售出只到账一次")
	market.close()
	game.free()
	game = load("res://scenes/habitats.tscn").instantiate()
	game.market_save_path = run_dir+"/market.cfg"
	game.abyss_save_path = run_dir+"/abyss.json"
	game.orbit_save_path = run_dir+"/orbit.json"
	game.wrist_save_path = run_dir+"/wrist.cfg"
	root.add_child(game)
	game.switch_to(2)
	market = game.garden_market
	check(is_instance_valid(market.placed),"重开房间恢复摆放")
	check(market.data.coins==280 and market.data.placed=="lamp" and market.data.bought==["lamp"] and market.data.status=="已售出","读档")
	market.data.coins=79
	market.buy("orb")
	check(market.data.coins==79 and "orb" not in market.data.bought,"余额不足")
	market.place("cup")
	check(market.data.placed=="cup","替换摆放")
	var f := FileAccess.open(game.market_save_path,FileAccess.WRITE)
	f.store_string("broken")
	f.close()
	market.data = market.INITIAL.duplicate(true)
	market.restore()
	check(market.data.coins==300 and market.notice.text.contains("损坏"),"损坏提示")
	if not failed: print("PASS garden market purchase, listing, settlement, collection, placement, persistence and recovery")
	quit(1 if failed else 0)
