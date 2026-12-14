extends Control
## A room visit borrows the resident overlay, the original camera and its save identity.
## The walking body stays at a safe return point during seated and reclining views.
const UI = preload("res://scripts/atlas_ui.gd")
const Notes = preload("res://scripts/atlas_field_notes.gd")
const ROOM_NAMES := ["深海共生舱","轨道观星站","云端花园"]
const SPOTS := [
	{
		"tank":["桌上鱼缸","贴近玻璃，认出三条小鱼", Vector3(3.285,1.114,-1.89),Vector3(3.90,1.046,-1.952),39.],
		"desk":["研究桌","坐在工作椅上，读回游手记", Vector3(2.99,1.30,-.89),Vector3(3.67,.87,-.21),57.],
		"seat":["吊椅","坐下看鲸鱼经过",Vector3(3.33,1.51,1.46),Vector3(.0,1.65,-3.70),63.],
		"bed":["贝壳床","靠在枕边，听一会儿潮声",Vector3(-3.53,1.36,-.45),Vector3(0,1.7,-2.7),66.]
	},
	{
		"desk":["舷窗茶几","坐进蛋椅，读轨道值班簿",Vector3(3.69,1.43,1.28),Vector3(2.35,1.14,.2),64.],
		"seat":["磁悬浮椅","从窗边欣赏星空",Vector3(3.54,1.29,-.49),Vector3(1.8,1.65,-4.3),63.]
	},
	{
		"desk":["花园书桌","坐到书桌前，翻开树下日记",Vector3(2.55,1.36,-.55),Vector3(2.70,.88,-1.55),57.],
		"seat":["窗边沙发","捧一本书，看云海",Vector3(.62,1.29,-3.16),Vector3(-1.42,1.42,-4.2),68.],
		"bed":["花瓣床","躺下来，在花影里歇一会儿",Vector3(-1.994,.95,.42),Vector3(.69,1.56,-2.05),68.]
	},
]
# Each is a direct walking-view target. Aiming at an instrument takes priority
# over the surface it stands on. The pod keeps its native hatch and rest controls.
const ANCHORS := [
	[
		["fish_tank","桌上鱼缸","近看小鱼","tank",Vector3(3.78,1.052,-1.952),.48],
		["sea_desk","研究桌","坐下","desk",Vector3(3.47,.79,-1.535),.34],
		["sea_chair","工作椅","坐下","desk",Vector3(2.84,.82,-1.),.44],
		["sea_diary","回游手记","坐下读书","book",Vector3(3.67,.86,-.211),.285],
		["swing_seat","吊椅","坐下观海","seat",Vector3(3.47,1.02,1.475),.65],
		["shell_bed","贝壳床","躺下","bed",Vector3(-2.08,.924,-.21),.91],
		["shell_pillow","贝壳床","靠一会儿","bed",Vector3(-3.09,1.028,.41),.85]
	],
	[
		["orbit_table","舷窗茶几","坐下","desk",Vector3(2.56,.612,.76),.53],
		["orbit_armchair","高背蛋椅","坐下","desk",Vector3(3.83,.91,1.23),.67],
		["orbit_lounge","磁悬浮椅","坐下观星","seat",Vector3(3.61,.833,-.46),.64]
	],
	[
		["garden_desk","花园书桌","坐下","desk",Vector3(2.828,.774,-1.217),.33],
		["garden_chair","书桌椅","坐下","desk",Vector3(2.55,.775,-.30),.54],
		["garden_sofa","窗边沙发","坐下看云","seat",Vector3(.64,.783,-3.095),.83],
		["sofa_book","沙发上的日记","坐下读书","sofa_book",Vector3(.05,.566,-3.13),.36],
		["flower_bed","花瓣床","躺下","bed",Vector3(-2.05,.44,.89),.89],
		["flower_pillow","花瓣床","靠一会儿","bed",Vector3(-2.085,.64,.025),.75]
	],
]

var play
var hub
var game
var ui
var school
var room := 0
var mode := ""
var origin := ""
var return_pose: Transform3D
var return_fov := 60.
var return_near := .05
var return_avatar := false
var frame := Control.new()
var curtain := ColorRect.new()
var book
var view_title: Label
var note: Label
var book_tag: Button
var rest_button: Button
var read_next: Button
var read_prev: Button
var resting := false
var view_out := false
var rest_time := 0.
var fed := 0.
var slide: Tween
var fade: Tween
var start_pos := Vector3.ZERO
var start_aim := Vector3.ZERO
var lens := 0
var selected_time := 0.
var progress := ConfigFile.new()
var flags := 0
var progress_path := ""
var memory_key := ""
var hint: Label
var fish_dots: Array[Button] = []
var record_ok := true
var crumbs: MultiMeshInstance3D


func setup(host) -> void:
	play=host
	hub=play.owner_hub
	game=hub.game
	ui=hub.overlay
	school=game.abyss_update.lumen.get_node_or_null("AquariumFish")
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	ui.put(self,frame,0,0,1080,600)
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	curtain.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.color=Color("051722")
	curtain.modulate.a=0.
	resized.connect(_fit)
	_fit()
	progress_path=game.resident_save_path+".aquarium.cfg"
	if FileAccess.file_exists(progress_path):
		record_ok=progress.load(progress_path)==OK
	_make_food()
	hide()


func _fit() -> void:
	var s := minf(size.x/1100.,size.y/620.)
	frame.scale=Vector2.ONE*s
	frame.position=(size-frame.size*s)*.5
	if visible and mode=="tank": _tank_camera(false)


func add_targets(list: Array[Dictionary], index: int) -> void:
	for item in ANCHORS[index]:
		if item[3]=="tank" and not is_instance_valid(school): continue
		list.append({"id":item[0],"title":item[1],"verb":item[2],"visit":item[3],"point":item[4],"span":item[5],"kind":0})
	for i in list.size():
		if list[i].id=="desk_book" or list[i].id=="sea_atlas":
			list[i]=list[i].duplicate()
			list[i].verb="坐下读书"
			list[i].visit="book"


func _fit_spread() -> void:
	if not is_instance_valid(book): return
	read_prev.disabled=book.spread==0 or book.turn<.9
	read_next.disabled=book.spread==2 or book.turn<.9
	note.text="%02d    /    03" % (book.spread+1)


func _clear() -> void:
	if slide: slide.kill()
	ui.clear_children(frame)
	fish_dots.clear()
	hint=null
	note=null
	book_tag=null
	rest_button=null
	book=null
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _shade(value: float) -> void:
	if fade: fade.kill()
	curtain.modulate.a=value
	fade=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(curtain,"modulate:a",0.,.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func open(which: String="menu") -> void:
	if not visible:
		if not hub._can_open() or (game.world!=2 and game.held!=""): return
		room=game.world
		return_pose=game.camera.global_transform
		return_fov=game.camera.fov
		return_near=game.camera.near
		return_avatar=game.avatar.visible
		memory_key="resident_%d" % hub.ledger.active
		flags=int(progress.get_value("observed",memory_key,0))&7
		hub._lock()
		hub._toast_panel.hide()
		game.avatar.hide()
		game.camera.near=.008
		show()
		_fit()
	if mode=="tank" and which!="tank":
		school.restore()
		fed=0.
		crumbs.hide()
	_clear()
	view_out=false
	resting=false
	rest_time=0.
	mode=which
	if which=="menu":
		game.camera.global_transform=return_pose
		game.camera.fov=return_fov
		game.avatar.visible=return_avatar
		_menu()
	elif which=="tank" and is_instance_valid(school):
		game.avatar.hide()
		school.observe()
		lens=0
		_tank_camera(false)
		_tank_ui()
		_shade(.8)
	elif which in ["book","sofa_book"]:
		origin="seat" if which=="sofa_book" else "desk"
		game.avatar.hide()
		_pose(origin)
		_read()
	elif SPOTS[room].has(which):
		game.avatar.hide()
		origin=which
		_pose(which)
		_seat()
		_shade(.83)
	else:
		mode="menu"
		_menu()
	queue_redraw()


func close() -> void:
	if not visible: return
	if mode=="tank":
		school.restore()
		crumbs.hide()
		fed=0.
	if fade: fade.kill()
	curtain.modulate.a=0.
	_clear()
	game.camera.global_transform=return_pose
	game.camera.fov=return_fov
	game.camera.near=return_near
	game.avatar.visible=return_avatar
	mode=""
	hide()
	hub._explore()


func _menu() -> void:
	var panel: Panel=ui.pane(frame,45,63,424,478,Color("081e2cf7"),20,Color("44606a"))
	ui.label(panel,"A T L A S     /     %02d" % (room+1),28,15,210,30,13,UI.GOLD,true)
	ui.label(panel,ROOM_NAMES[room],28,47,305,40,27,UI.TEXT,true)
	ui.button(panel,"返回",328,29,68,36,close)
	var y:=103
	for key in SPOTS[room]:
		if key=="tank" and not is_instance_valid(school): continue
		var item:Array=SPOTS[room][key]
		var b:Button=ui.button(panel,"",23,y,378,76,open.bind(key))
		ui.label(b,item[0],17,8,302,27,18,UI.MINT,true)
		ui.label(b,item[1],17,36,322,26,14,UI.TEXT)
		ui.label(b,"›",338,11,33,48,28,UI.GOLD,true)
		y+=84
	if room==1:
		ui.label(panel,"休眠舱保留原操作。走到舱侧，按 F 打开\n舱盖，再按 F 躺下。",28,y+12,376,70,16,UI.TEXT)
	ui.label(panel,"可直接点击上面的选项，也可以走近家具点左键。",24,437,386,27,14,UI.MUTED)


func _header(title: String) -> void:
	var panel: Panel=ui.pane(frame,14,11,301,39,Color("071f2eea"),12)
	ui.label(panel,ROOM_NAMES[room]+"   /   "+title,14,0,278,39,16,UI.TEXT,true)
	ui.button(frame,"U   换位置",816,11,110,39,open.bind("menu"))
	ui.button(frame,"Esc   起身" if mode in ["desk","seat","bed"] else "Esc   返回",937,11,126,39,_back)


func _pose(key: String) -> void:
	var data:Array=SPOTS[room][key]
	start_pos=data[2]
	start_aim=data[3]
	game.camera.global_position=start_pos
	game.camera.look_at(start_aim)
	game.camera.fov=float(data[4])


func _seat() -> void:
	_header(SPOTS[room][mode][0])
	var bar: Panel=ui.pane(frame,214,504,652,78,Color("071e2df5"),16,Color("486570"))
	var title:String={"desk":"坐在桌前","seat":"靠窗坐下","bed":"躺在床上"}[mode]
	ui.label(bar,title,21,9,202,29,18,UI.TEXT,true)
	note=ui.label(bar,["水光在天花板上游动。","下一次日出快到了。","风铃轻轻响了一声。"][room],21,37,252,26,14,UI.MUTED)
	ui.button(bar,"翻开日记",288,16,110,45,_read,true)
	if mode=="desk" and room==0:
		ui.button(bar,"去看鱼",410,16,104,45,open.bind("tank"))
	else:
		rest_button=ui.button(bar,"静坐片刻" if mode!="bed" else "闭目小憩",410,16,104,45,_rest)
	ui.button(bar,"换个视角",526,16,111,45,_turn_head)
	if mode=="desk" and room!=1 or mode=="seat" and room==2:
		book_tag=ui.button(frame,"✧   翻开这本书",0,0,143,35,_read)
		book_tag.add_theme_stylebox_override("normal",ui.box(Color("061e2bce"),17,Color("c5edd7ae")))
		_position_book()


func _position_book() -> void:
	var point:=Vector3(3.67,.86,-.211) if room==0 else (Vector3(2.70,.84,-1.55) if mode=="desk" else Vector3(.05,.566,-3.13))
	book_tag.visible=game.camera.is_position_in_frustum(point) and not resting
	if book_tag.visible:
		var at:Vector2=frame.get_global_transform().affine_inverse()*game.camera.unproject_position(point)
		book_tag.position=Vector2(clampf(at.x-71.,18.,919.),clampf(at.y-95.,59.,453.))


func _turn_head() -> void:
	if slide: slide.kill()
	view_out=not view_out
	var view: Vector3=[Vector3(.1,1.82,-4.22),Vector3(-.34,1.63,-4.25),Vector3(.14,1.84,-4.3)][room]
	if mode=="seat":
		view=[Vector3(-2.4,1.54,-1.0),Vector3(2.56,.78,.76),Vector3(.05,.566,-3.13)][room]
	if mode=="bed" and room==2: view=Vector3(-.9,2.54,-2.45)
	var dest: Transform3D=game.camera.global_transform.looking_at(view if view_out else start_aim,Vector3.UP)
	slide=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	slide.tween_property(game.camera,"global_transform",dest,.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _rest() -> void:
	rest_time=0.
	resting=not resting
	if rest_button:
		rest_button.text="睁开眼睛" if resting else ("静坐片刻" if mode!="bed" else "闭目小憩")
	if is_instance_valid(note):
		note.text="跟着呼吸，慢慢放松。" if resting else "回到窗边了。"
	queue_redraw()


func _read() -> void:
	if mode in ["seat","desk","bed"]: origin=mode
	resting=false
	_clear()
	mode="book"
	_header(Notes.BOOKS[room])
	book=Notes.new()
	ui.put(frame,book,86,61,908,470)
	book.open(room,_seen(),ui.regular,ui.bold)
	var bar:Panel=ui.pane(frame,282,543,516,51,Color("061d2ff7"),13)
	read_prev=ui.button(bar,"‹  上一页",7,6,113,39,book.flip.bind(-1))
	note=ui.label(bar,"",122,0,116,51,16,UI.GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
	read_next=ui.button(bar,"下一页  ›",241,6,116,39,book.flip.bind(1))
	ui.button(bar,"合上日记",368,6,141,39,_back,true)
	_fit_spread()
	queue_redraw()


func _back() -> void:
	if mode=="book": open(origin)
	elif mode=="tank" and school.selected>=0: _choose(-1)
	else: close()


func _tank_camera(ease: bool) -> void:
	if not school: return
	var near_fish: bool=school.selected>=0
	var eye:Vector3=Vector3(3.585,1.062,-1.946) if near_fish else SPOTS[0].tank[2]
	var aim:Vector3=school.focus_point()-Vector3.UP*.0045 if near_fish else SPOTS[0].tank[3]
	var fov:=float([23.,19.,16.5][lens+1]) if near_fish else 39.
	var ratio:=maxf(.5,size.aspect())
	fov=rad_to_deg(2.*atan(tan(deg_to_rad(.5*fov))*maxf(1.,1.72/ratio)))
	var pose:=Transform3D(Basis.IDENTITY,eye).looking_at(aim,Vector3.UP)
	if slide: slide.kill()
	if not ease:
		game.camera.global_transform=pose
		game.camera.fov=fov
		return
	slide=create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	slide.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	slide.tween_property(game.camera,"global_transform",pose,.57)
	slide.tween_property(game.camera,"fov",fov,.57)


func _seen() -> int:
	return (flags&1)+((flags>>1)&1)+((flags>>2)&1)


func _tank_ui() -> void:
	_header("桌上鱼缸")
	hint=ui.label(frame,"",320,10,460,40,15,UI.TEXT,true,HORIZONTAL_ALIGNMENT_CENTER)
	var dock:Panel=ui.pane(frame,89,473,902,112,Color("061c2df5"),16,Color("39717b"))
	view_title=ui.label(dock,"",23,8,236,31,18,UI.GOLD,true)
	note=ui.label(dock,"",226,8,653,31,15,UI.TEXT)
	fish_dots.clear()
	for i in 4:
		var b:Button=ui.button(dock,"",19+i*151,51,142,43,_choose.bind(i-1))
		fish_dots.append(b)
	ui.button(dock,"−",630,51,55,43,_zoom.bind(-1))
	ui.button(dock,"＋",692,51,55,43,_zoom.bind(1))
	ui.button(dock,"投喂",757,51,126,43,_feed,true)
	_update_fish()


func _update_fish() -> void:
	var idx:int=school.selected
	view_title.text="观察记录    %d / 3"%_seen() if idx<0 else "%02d    %s"%[idx+1,school.fish_name(idx)]
	note.text="点选游动的小鱼，或用下方按钮靠近观察。滚轮可以缩放。" if idx<0 else school.field_mark(idx)
	for j in 4:
		var b:=fish_dots[j]
		b.text="看全缸" if j==0 else (("✓  " if (flags & (1<<(j-1))) else "")+school.fish_name(j-1))
		b.add_theme_stylebox_override("normal",ui.box(Color("22645e") if idx==j-1 else UI.SOFT,9,UI.MINT if idx==j-1 else Color.TRANSPARENT))
	hint.text="" if idx<0 else "观察记录   %d / 3    ·    ←  切换  →"%_seen()
	if not record_ok: hint.text="记录仅在本次停留期间保留"


func _choose(i: int) -> void:
	school.select_fish(i)
	selected_time=0.
	lens=0
	_tank_camera(true)
	_update_fish()


func _zoom(step: int) -> void:
	if school.selected<0:
		if step>0: _choose(0)
		return
	if step<0 and lens==-1:
		_choose(-1)
		return
	lens=clampi(lens+step,-1,1)
	_tank_camera(true)


func _make_food() -> void:
	if not school: return
	crumbs=MultiMeshInstance3D.new()
	crumbs.name="Feeding"
	var multi:=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	var bead:=SphereMesh.new()
	bead.radius=.0017
	bead.height=.0034
	bead.radial_segments=8
	bead.rings=4
	var tint:=StandardMaterial3D.new()
	tint.albedo_color=Color("ffb741")
	tint.emission_enabled=true
	tint.emission=Color("ffaf28")
	tint.emission_energy_multiplier=.74
	bead.material=tint
	multi.mesh=bead
	multi.instance_count=17
	crumbs.multimesh=multi
	school.add_child(crumbs)
	crumbs.hide()


func _feed() -> void:
	if fed>0.: return
	if school.selected>=0: _choose(-1)
	school.feed()
	fed=3.75
	crumbs.show()
	hint.text="它们游过来了！"


func _advance_tank(dt: float) -> void:
	var idx:int=school.selected
	selected_time+=dt
	if idx>=0 and selected_time>.78 and (flags & (1<<idx))==0:
		flags|=1<<idx
		progress.set_value("observed",memory_key,flags)
		if record_ok: record_ok=progress.save(progress_path)==OK
		_update_fish()
	if fed<=0.: return
	fed=maxf(0.,fed-dt)
	for i in 17:
		var t:=clampf((3.75-fed-.049*i)/2.8,0.,1.)
		var p:=Vector3(3.835+.027*sin(i*8.43+t*4.),1.136-.071*t,-1.954+.118*sin(i*2.4+.32*t))
		var r:=maxf(.001,smoothstep(0.,.13,t)*(1.-smoothstep(.65,1.,t)))
		crumbs.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r),p))
	if fed<=0.:
		crumbs.hide()
		_update_fish()


func _process(dt: float) -> void:
	if is_instance_valid(school) and game.world==0 and (mode=="tank" or not get_tree().paused):
		school.advance(dt)
	if not visible: return
	if is_instance_valid(book_tag): _position_book()
	if mode in ["seat","bed","desk"]:
		if room==0:
			var sea=game.abyss_update
			sea.clock+=dt
			sea.swim(dt,smoothstep(0.,1.,sea.response))
			sea.update_water(dt)
		elif room==2:
			game.eden_update.weather._process(dt)
	if mode=="book": _fit_spread()
	if mode=="tank": _advance_tank(dt)
	if resting:
		rest_time+=dt
		var phase:=fmod(rest_time,6.)
		note.text=("吸气    ·    " if phase<2.5 else "呼气    ·    ")+"%d / 3"%(1+int(rest_time/6.))
		if rest_time>=18.:
			resting=false
			if rest_button: rest_button.text="静坐片刻" if mode!="bed" else "闭目小憩"
			note.text="歇好了，慢慢睁开眼睛。"
		queue_redraw()


func _draw() -> void:
	if mode=="book": draw_rect(Rect2(Vector2.ZERO,size),Color(.02,.045,.065,.56))
	if mode=="menu": draw_rect(Rect2(Vector2.ZERO,size),Color(.02,.045,.065,.19))
	if resting:
		var t:=fmod(rest_time,6.)
		var fullness:=smoothstep(0.,2.5,t)*(1.-smoothstep(2.5,6.,t))
		var dim:=smoothstep(0.,.7,rest_time)*(1.-smoothstep(17.,18.,rest_time))
		draw_rect(Rect2(Vector2.ZERO,size),Color(.022,.053,.087,(.69-.20*fullness)*dim))
		var center:=size*.5
		var radius:float=(35.+25.*fullness)*frame.scale.x
		draw_circle(center,radius,Color(.58,1.,.9,.12*dim))
		draw_arc(center,radius,0,TAU,84,Color(UI.MINT,.82*dim),1.8,true)
		draw_arc(center,radius+11,0,TAU*rest_time/18.,144,UI.GOLD,2.,true)


func _gui_input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouseButton or not event.pressed: return
	if event.button_index==MOUSE_BUTTON_RIGHT: _back()
	elif mode=="tank":
		if event.button_index==MOUSE_BUTTON_LEFT:
			var i:int=school.pick(game.camera,event.global_position)
			if i>=0: _choose(i)
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
	elif is_instance_valid(book_tag) and book_tag.visible and event.button_index==MOUSE_BUTTON_LEFT:
		var point:=Vector3(3.67,.86,-.211) if room==0 else (Vector3(2.70,.84,-1.55) if mode=="desk" else Vector3(.05,.566,-3.13))
		var screen:Vector2=game.camera.unproject_position(point)
		if event.position.distance_to(screen)<size.y*.164: _read()
	elif mode=="book" and event.button_index==MOUSE_BUTTON_LEFT:
		if book.get_global_rect().has_point(get_global_mouse_position()):
			book.flip(1 if event.position.x>size.x*.5 else -1)
	accept_event()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey: return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo: return
	match event.keycode:
		KEY_ESCAPE: _back()
		KEY_U:
			if mode=="menu": close()
			else: open("menu")
		KEY_LEFT,KEY_RIGHT:
			var step:=1 if event.keycode==KEY_RIGHT else -1
			if mode=="book": book.flip(step)
			elif mode=="tank": _choose(wrapi(school.selected+step if school.selected>=0 else (0 if step>0 else 2),0,3))
		KEY_ENTER,KEY_SPACE:
			if mode=="tank": _feed()
			elif mode in ["desk","seat","bed"]: _read()
			elif mode=="book": book.flip(1)
		KEY_1,KEY_2,KEY_3:
			if mode=="tank": _choose(event.keycode-KEY_1)
		KEY_EQUAL,KEY_KP_ADD,KEY_MINUS,KEY_KP_SUBTRACT:
			if mode=="tank": _zoom(-1 if event.keycode in [KEY_MINUS,KEY_KP_SUBTRACT] else 1)
