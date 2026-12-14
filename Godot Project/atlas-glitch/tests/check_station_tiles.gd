extends SceneTree
var out:=OS.get_environment("ROOT_SHOTS")
var tmp:=OS.get_environment("ROOT_TMP")
func _initialize() -> void:
	run.call_deferred()
func frames(count:=5) -> void:
	for n in count: await process_frame

var total:=0
var failures:Array[String]=[]
func verify(ok:bool,label:String):
	total+=1
	if not ok:
		failures.append(label)
		push_error(label)
func run() -> void:
	var game=load("res://scenes/habitats.tscn").instantiate()
	var stamp := "user://photobooth_%d_" % Time.get_ticks_usec()
	for key in ["resident","abyss","orbit","market","wrist"]:
		game.set(key+"_save_path",stamp+key)
	if DisplayServer.get_name()!="headless":
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1056,800)
		root.position=Vector2i(4000,150)
	root.add_child(game)
	await frames(9)
	if game.pause_menu.visible:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.pressed = true
		root.push_input(key,true)
		await frames()
	await study(game)
	game.free()
	await frames(3)
	print("AGENT_RESULT ",JSON.stringify({"success":failures.is_empty(),"count":total,"errors":failures}))
	quit(0 if failures.is_empty() else 1)

func study(game):
	game.switch_to(1)
	await frames()
	var shell:Node3D=game.rooms[1].get_node("OrbitShell/Visuals")
	var layer:=shell.get_node_or_null("StationFinish") as Node3D
	verify(layer!=null,"Cabin loaded")
	if not layer:return
	verify(load("res://scripts/station_tiles.gd").install(game)==layer,"Stable on repeated setup")
	verify(layer.find_children("*","CollisionObject3D",true,false).is_empty(),"No new collision bodies")
	var visible_sources:=0
	for part in shell.find_children("AR_OrbitInterior_*","MeshInstance3D",true,false):
		var tag:=String(part.name).trim_prefix("AR_OrbitInterior_")
		if tag.begins_with("RightPanel") or tag.begins_with("LeftLower") or tag=="FloorDeck":
			verify(not part.visible,"Original hidden "+tag)
			visible_sources+=1
	verify(visible_sources==11,"Targeted only 11 surfaces")
	verify(shell.find_child("AR_OrbitInterior_SpiralMetalInlay",true,false).is_visible_in_tree(),"Inlay visible")
	for side in ["Deck","Starboard","Port"]:
		var panels:=layer.get_node(side) as MultiMeshInstance3D
		var mm:=panels.multimesh
		var paint:=panels.material_override as ShaderMaterial
		verify(mm.instance_count==(64 if side=="Deck" else 5),side+" count")
		var pigment:=paint.get_shader_parameter("pigment") as Texture2D
		var textures:=paint.get_shader_parameter("finish_map") as Texture2D
		verify(pigment!=null and textures!=null and pigment!=textures,side+" PBR textures")
		var points:={}
		for j in mm.instance_count:
			var pose:Transform3D=mm.get_meta("mounts")[j] if DisplayServer.get_name()=="headless" else mm.get_instance_transform(j)
			var b:=pose*mm.mesh.get_aabb()
			verify(b.has_volume() and b.is_finite() and not points.has(b.get_center()),side+" placement "+str(j))
			points[b.get_center()]=true
			if side=="Deck":
				verify(b.end.y<0.0 and b.end.y>-.03 and b.size.x<=1.1251 and b.size.x>1.12,"Tile plane "+str(j))
			else:
				verify(absf(absf(b.get_center().x)-4.54)<.06 and b.size.x<.067,side+" wall alignment")
				verify(pose.basis.z.normalized().dot(Vector3.LEFT if side=="Starboard" else Vector3.RIGHT)>.999,"Normal "+side)
	game.switch_to(0)
	await frames()
	verify(not layer.is_visible_in_tree(),"No leak to sea")
	var play=game.residents.play
	play.refresh()
	var sea=play.detail
	var top:Node3D=sea.find_child("UpperValve",true,false)
	var bottom:Node3D=sea.find_child("LowerValve",true,false)
	verify(top!=null and bottom!=null,"Shell installed")
	if top and bottom:
		var leaf_a:=top.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var leaf_b:=bottom.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		verify(leaf_a.mesh==leaf_b.mesh,"One mesh for two halves")
		var start:=top.global_transform
		var old:=bottom.global_transform
		sea.touch("abyss_pearl")
		sea._process(1.19)
		verify(not top.global_transform.is_equal_approx(start) and bottom.global_transform.is_equal_approx(old),"Hinge and base")
		verify(sea._halo.visible and sea._pearl.position.y>.14,"Pearl rises")
	game.switch_to(2)
	await frames()
	play.refresh()
	var eden=play.detail
	verify(eden.find_child("RainSpring",true,false)!=null,"New basin")
	eden.touch("rain_spring")
	eden._process(.33)
	verify(eden._drops[1].visible and eden._outlet.y>eden._pool.y,"Drops falling")
	eden._process(.25)
	verify(eden._rings[1].visible,"Ripple on pool")
	game.switch_to(1)
	await frames()
	verify(layer.is_visible_in_tree() and layer.get_child_count()==3,"Station retained on return")
