extends SceneTree
var game
var failed := false
var capture := false
func _initialize(): run.call_deferred()
func frames(n):
	for i in n: await physics_frame
func wait_for_lid():
	# Hinge playback advances on rendered frames and can lag physics during captures.
	for i in 360:
		await process_frame
		if not game.sleep_animation.is_playing():
			await frames(2)
			return
	check(false, "canopy animation completed before timeout")
func check(ok, label):
	if ok: print("PASS ",label)
	else:
		failed=true
		push_error(label)
func key(code):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	game._unhandled_input(e)
func aim():
	game.player.position=game.sleep_pod.to_global(Vector3(0,.89,-2.16))
	game.third=false
	var dir:Vector3=(game.sleep_pod.to_global(Vector3(0,.88,-.78))-(game.player.position+Vector3.UP*.76)).normalized()
	game.yaw=atan2(-dir.x,-dir.z)
	game.pitch=asin(dir.y)
	await frames(5)
func shot(n,inside=false):
	if not capture:return
	game.set_physics_process(false)
	game.hud.get_parent().hide()
	if not inside:
		game.camera.position=game.sleep_pod.to_global(Vector3(-1.95,1.55,-2.64))
		game.camera.look_at(game.sleep_pod.to_global(Vector3(0,.98,-.03)))
		game.camera.fov=54
		if n=="base":
			game.camera.position=game.sleep_pod.to_global(Vector3(-1.27,.36,-2.09))
			game.camera.look_at(game.sleep_pod.to_global(Vector3(0,.19,-.23)))
			game.camera.fov=36
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var p=ProjectSettings.globalize_path("res://../../Project Assets/07-Presentation/OrbitSleepPod/orbit_sleep_pod_godot_"+n+"_v006.png")
	check(root.get_texture().get_image().save_png(p)==OK,"save "+n)
	game.hud.get_parent().show()
	game.camera.fov=62
	game.set_physics_process(true)
func run():
	game=load("res://scenes/habitats.tscn").instantiate()
	root.add_child(game)
	await frames(4)
	capture="--capture" in OS.get_cmdline_user_args()
	var h=game.sleep_pod.find_child("SleepCanopyHinge",true,false)
	check(game.sleep_animation.has_animation("SleepCanopyOpen"),"Blender hinge animation imported")
	await aim()
	check(game.focus=="OrbitBed","actual ray targets foot-end entrance")
	await shot("closed")
	await shot("base")
	key(KEY_F)
	key(KEY_F)
	check(not game.resting,"boarding waits for lid travel")
	await wait_for_lid()
	check(game.sleep_lid_open and absf(h.rotation.x)>deg_to_rad(60),"64 degree opening")
	await shot("open")
	await aim()
	key(KEY_F)
	await frames(4)
	check(game.resting and game.eye.distance_to(game.sleep_pod.to_global(Vector3(0,1,.49)))<.03,"player rests inside new berth")
	await shot("inside",true)
	key(KEY_X)
	await wait_for_lid()
	check(game.resting and not game.sleep_lid_open and absf(h.rotation.x)<.02,"can close from inside")
	key(KEY_F)
	await wait_for_lid()
	key(KEY_F)
	await frames(6)
	check(not game.resting and game.player.collision_mask==1 and game.player.is_on_floor(),"exit on clear floor")
	await aim()
	key(KEY_F)
	await frames(3)
	check(game.resting,"can enter again")
	key(KEY_TAB)
	var release_tab=InputEventKey.new()
	release_tab.keycode=KEY_TAB
	release_tab.pressed=false
	game._unhandled_input(release_tab)
	await frames(4)
	check(not game.resting and game.world==2 and game.player.collision_layer==4,"room switch restores player")
	quit(1 if failed else 0)
