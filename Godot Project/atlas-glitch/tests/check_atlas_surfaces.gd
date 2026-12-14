extends SceneTree
var game
var play
var live
var errors:Array[String]=[]
var checks:=0
func check(ok:bool, label:String):
	checks+=1
	if not ok:
		push_error(label)
		errors.append(label)
func _initialize(): run.call_deferred()
func frames(n:int):
	for i in n: await process_frame
func key(k:Key):
	for d in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k
		e.pressed=d
		root.push_input(e,true)
func run():
	if DisplayServer.get_name()!="headless":
		root.mode=Window.MODE_WINDOWED
		root.position=Vector2i(4000,120)
		root.unfocusable=true
		root.size=Vector2i(1440,810)
	game=load("res://scenes/habitats.tscn").instantiate()
	var p:="user://sync_"+str(OS.get_process_id())
	game.resident_save_path=p+".json"
	game.market_save_path=p+".market"
	game.abyss_save_path=p+".sea"
	game.orbit_save_path=p+".orbit"
	game.wrist_save_path=p+".wrist"
	root.add_child(game)
	await frames(9)
	if game.pause_menu.visible:
		key(KEY_ESCAPE)
		await frames(4)
	play=game.residents.play
	live=play.moments
	game.switch_to(0)
	await frames(7)
	var sea=game.abyss_update
	var whale:MeshInstance3D=sea.whale
	check(whale.mesh==null and whale.get_child_count()==1,"a single whale replaces the placeholder")
	check(whale.get_child(0).scene_file_path=="res://models/abyss_humpback_v001.glb","active high-detail visitor")
	var body:=whale.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	check(body.is_visible_in_tree() and body.mesh.get_faces().size()==66000*3,"visible 66k mesh")
	var skin=body.material_override
	for key in ["skin","finish","swell"]:
		var texture=skin.get_shader_parameter(key)
		check(texture!=null and (key=="swell" or texture.get_width()==2048),"PBR input "+key)
	check(sea.get_node("WindowRays").is_visible_in_tree(),"sun shafts in the integrated gallery")
	check(sea.membranes.size()==6 and sea.membranes[0].shader.resource_path.ends_with("medusa_v014.gdshader"),"opal companion")
	for mood in [0,1,0]:
		sea.set_look(mood)
		sea.update_water(0.)
		check(skin.get_shader_parameter("violet")==float(mood) and sea.window_rays.get_shader_parameter("violet")==float(mood),"shared palette")
	var phase=sea.clock
	var max_z=-999.
	var top_turn=0.
	for i in 361:
		sea.clock=TAU*i/360./.074
		sea.swim(0.,0.)
		sea.update_water(0.)
		max_z=maxf(max_z,(body.global_transform*body.get_aabb()).end.z)
		top_turn=maxf(top_turn,skin.get_shader_parameter("curvature"))
	sea.clock=phase
	print("PATH conservative rest bounds ",max_z," turn ",top_turn)
	check(max_z< -4.44 and top_turn>.16,"patrol clears glass and bends on turns")
	live.open("seat")
	var seconds=skin.get_shader_parameter("seconds")
	var pose=body.global_transform
	await frames(8)
	check(skin.get_shader_parameter("seconds")>seconds and not pose.is_equal_approx(body.global_transform),"motion in seated view")
	live.close()
	var rack=sea.get_node("AbyssSync")
	var specimen = rack.get_node("LambisShell")
	var shell = specimen if specimen is MeshInstance3D else specimen.find_children("*","MeshInstance3D",true,false)[0]
	var nacre=shell.get_active_material(0)
	for layer in ["pattern_map","relief_map","surface_map"]:
		check(nacre.get_shader_parameter(layer)!=null,"active shell "+layer)
	var anchor=rack.SHELL_POINT
	game.residents.residence._look_from(Vector3(-2.89,1.66,2.48),anchor)
	await frames(4)
	play._cooldown=0.
	play._pick()
	check(play.focus.get("id","")=="lambis_shell","reading cabinet shell reachable")
	if play.focus.get("id","")=="lambis_shell":
		play._press()
		check(rack.shell_voice.stream is AudioStreamWAV and rack.shell_voice.playing,"shell emits surf")
	for label in ["Starfish","Clam","Sponges"]:
		var item=sea.lumen.get_node("Aquascape/"+label)
		check(item.is_visible_in_tree() and item.get_child_count()==1,"sand detail "+label)
	for i in 3:
		game.switch_to(i)
		await frames(3)
		check(body.is_visible_in_tree()==(i==0),"room visibility")
		print("FINISH ",i, " ",game.rooms[i].get_meta("surfaces_refined",0))
		check(game.rooms[i].get_meta("surfaces_refined",0)>0,"textile detail "+str(i))
	var desk=game.eden_update.room.find_child("Eden writing desk v021",true,false)
	var oak=desk.get_active_material(0)
	check(oak is ShaderMaterial and oak.get_shader_parameter("wood")!=null,"oak inlay")
	game.free()
	await frames(4)
	print("AGENT_RESULT ",JSON.stringify({"checks":checks,"success":errors.is_empty(),"failures":errors}))
	quit(0 if errors.is_empty() else 1)
