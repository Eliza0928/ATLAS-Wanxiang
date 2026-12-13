extends SceneTree
var game
var path="user://test_cleanup_%d.json" % OS.get_process_id()
func _initialize():run.call_deferred()
func frames(n):
	for i in n:await physics_frame
func run():
	if DisplayServer.get_name()=="headless":
		push_error("Run check_orbit_cleanup with a graphical display: mouse capture is required")
		quit(2)
		return
	if "--small-window" in OS.get_cmdline_user_args():
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(640,360)
		root.position = Vector2i(4000,200)
	game=load("res://scenes/habitats.tscn").instantiate()
	game.orbit_save_path=path
	root.add_child(game)
	await frames(4)
	var task=game.orbit_cleanup
	assert(not task.active and not task.screen.visible)
	game.focus="Cockpit"
	game.interact()
	await frames(90)
	game.focus="Cockpit"
	game.interact()
	assert(game.seated)
	game.toggle_canopy()
	await frames(90)
	assert(task.active and task.screen.visible and task.targets.size()==12)
	var yaw=game.yaw
	var motion=InputEventMouseMotion.new()
	motion.relative=Vector2(15,0)
	var old_aim=task.aim
	game._unhandled_input(motion)
	assert(task.aim.x>old_aim.x and game.yaw==yaw)
	task.aim=Vector2(40,120)
	task.fire()
	assert(task.total==0)
	task.cooldown=0
	task.heat=0
	task.aim=task.targets[0].pos
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	game._unhandled_input(click)
	assert(task.targets[0].hp==1 and task.total==0 and task.coins==0)
	task.cooldown=0
	game._unhandled_input(click)
	assert(task.total==1 and task.targets.size()==11 and game.seated)
	task.fire()
	assert(task.total==1)
	task.cooldown=0
	task.heat=.99
	task.aim=task.targets[0].pos
	task.fire()
	assert(task.total==1)
	for i in 22:
		task.cooldown=0
		task.heat=0
		task.aim=task.targets[0].pos
		task.fire()
	assert(task.finished and task.total==12 and task.level()==2)
	task.fire()
	assert(task.finished)
	task.aim=task.RETRY_RECT.get_center()
	task.fire()
	assert(not task.finished and task.remaining==30 and task.cleared==0 and task.coins==60)
	print("PASS seat/cover gating, aim routing, hits, misses, cooldown, overheat, round completion and upgrade")
	var data=JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(data.recovered==12 and data.coins==60)
	var base_interval = task.shot_interval()
	assert(task.purchase_upgrade() and task.coins==30 and task.shot_interval()<base_interval)
	task.tier=0
	task.coins=0
	task.total=0
	task._load_progress()
	assert(task.total==12 and task.level()==2 and task.tier==1 and task.coins==30)
	task.begin_round()
	task.aim=task.targets[0].pos
	task.fire()
	assert(task.cleared==1)
	task.coins=60
	assert(task.purchase_upgrade() and task.tier==2 and not task.purchase_upgrade())
	task.begin_round()
	task.targets[1].pos=task.targets[0].pos+Vector2(90,0)
	task.targets[1].hp=1
	task.aim=task.targets[0].pos+Vector2(task.targets[0].radius+28,0)
	task.fire()
	assert(task.total==15 and task.coins==10 and task.targets[2].hp==1)
	game.interact()
	await frames(4)
	assert(not task.active and not task.screen.visible and game.hud.get_parent().visible)
	await frames(90)
	game.toggle_canopy()
	await frames(90)
	assert(task.active and task.total==15 and task.cleared==0)
	task.remaining=0.01
	await frames(3)
	assert(task.finished and task.cleared==0)
	task.aim=task.LEAVE_RECT.get_center()
	task.fire()
	await frames(4)
	assert(not game.seated and not task.active and game.world==1 and game.canopy_open)
	game.switch_to(0)
	await frames(4)
	assert(not task.active and not task.screen.visible and task.total==15)
	print("PASS saved progression, F opening, resume without duplicate rewards, room isolation")
	game.queue_free()
	await frames(3)
	for suffix in ["",".tmp"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	quit()
