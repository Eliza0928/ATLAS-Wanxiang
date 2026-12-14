extends Node3D
## Room-space picking, timed chores and the free-cursor inspection of existing furnishings.
const Bank = preload("res://scripts/atlas_ledger.gd")
const HUD = preload("res://scripts/atlas_daily_hud.gd")
const DETAILS := [
	preload("res://scripts/atlas_abyss_details.gd"),
	preload("res://scripts/atlas_orbit_details.gd"),
	preload("res://scripts/atlas_eden_details.gd")
]
const AREAS := ["深海研究台","唱机柜与星盘","树下茶席"]
const Locations = preload("res://scripts/atlas_landmarks.gd")
const Effects = preload("res://scripts/atlas_touch_fx.gd")
const VERBS := ["点亮","轻触灯罩","翻转","浇水","端起杯子","轻敲瓶身"]
const NOTES := ["灯芯亮起来了。","珍珠透出柔和的光。","细沙又开始流动了。","一片新叶探出头来。","闻到咖啡香了吗？","水母又游了一圈。"]
const WIPE_TIME := 1.0
var hud := HUD.new()
var moments = preload("res://scripts/atlas_home_moments.gd").new()
var detail
var fx := Effects.new()
var owner_hub
var game
var ledger: Bank
var room := -1
var _visitor := -1
var targets: Array[Dictionary] = []
var focus: Dictionary = {}
var _seen: Array
var _done: Array
var _dirty := {}
var _day := ""
var _check_time := 0.0
var _placement := ""
var _held_target := -1
var _cooldown := 0.0
var _saved_view: Transform3D
var _saved_fov := 62.0
var _cursor := Vector2.ZERO
var _guide_id := ""
var _record: Node3D
var _spin_left := 0.0
var _hand: Node3D
var _hand_home: Transform3D
var _rotate_time := 0.0
var _pot: Node3D
var _pot_home: Transform3D
var _pour := 0.0
var _stream: MeshInstance3D

func attach(hub) -> void:
	owner_hub = hub
	game = hub.game
	ledger = hub.ledger
	hud.face = hub.overlay.regular
	hub.overlay.add_child(hud)
	hub.overlay.move_child(hud,0)
	hud.rewards = [Bank.DISCOVERY_REWARD,Bank.CLEAN_REWARD]
	add_child(fx)
	hub.overlay.add_child(moments)
	moments.setup(self)

func reset_animation() -> void:
	fx.reset()
	_cancel_sweep()

func refresh() -> void:
	if not game: return
	var switched: bool = room != game.world or _visitor != ledger.active
	if switched:
		if room != game.world:
			_restore_motion()
			if is_instance_valid(detail): detail.free()
			room = game.world
			detail = DETAILS[room].new()
			add_child(detail)
			detail.process_mode = PROCESS_MODE_PAUSABLE
			detail.setup()
			_find_originals()
			for anchor in detail.anchors: anchor.special = true
			hud.area = AREAS[room]
		_visitor = ledger.active
		hud.guide = 0
		hud.report_time = 0
		hud.balance_flash = 0
		_guide_id = ""
		focus = {}
		_progress()
	_targets()

func _progress() -> void:
	_day = Time.get_date_string_from_system()
	_seen = ledger.discoveries(room)
	_done = ledger.cleaned(room)
	hud.counts = [_seen.size(),_done.size()]
	if hud.guide > 0 and hud.counts[hud.guide-1] >= Bank.ROOM_GOAL: hud.guide = 0
	for mark in _dirty.values(): mark.free()
	_dirty.clear()
	for i in Locations.DUST[room].size():
		if i not in _done: _dirty[i] = _dust(Locations.DUST[room][i].point,i)

func _targets() -> void:
	targets.clear()
	for anchor in Locations.ROOMS[room]:
		if not detail.anchors.any(func(a): return a.id == anchor.id): targets.append(anchor)
	targets.append_array(detail.anchors)
	moments.add_targets(targets,room)
	if room == 0:
		var shelf = game.abyss_update.lumen.get_node_or_null("AbyssCurios")
		if shelf: shelf.add_targets(targets)
		var sync = game.abyss_update.get_node_or_null("AbyssSync")
		if sync: sync.add_targets(targets)
	elif room == 2:
		var desk = game.eden_update.desk_curios
		if desk.lamp:
			# Duplicate before updating the existing journal entry. Preserve its ID.
			for i in targets.size():
				if targets[i].id == "desk_lamp":
					targets[i] = targets[i].duplicate()
					targets[i].point = desk.BULB
					break
		if desk.globe:
			targets.append({"id":"weather_orb","title":"云光天气球","verb":"换天气",
				"point":desk.ORB_CENTER,"span":.244,"kind":6,"line":"云层动了起来。"})
	_placement = game.garden_market.data.placed
	if room == 2 and not _placement.is_empty() and is_instance_valid(game.garden_market.placed):
		var kind := 4 if _placement == "cup" else (0 if _placement == "lamp" else 1)
		targets.append({"id":"garden_"+_placement,"title":game.garden_market.ITEMS[_placement][0],
			"verb":"泡茶" if kind == 4 else VERBS[kind],"line":"茶香飘到树下。" if kind == 4 else NOTES[kind],
			"point":Vector3(2.40,.883,-1.32),"kind":kind,"span":.22})
	for placed in owner_hub.residence.placed_objects():
		var item := ledger.find_item(placed.item)
		if item.is_empty(): continue
		placed.merge({"title":item.title,"kind":item.kind,"verb":VERBS[item.kind],"line":NOTES[item.kind]})
		targets.append(placed)
	for slot: int in _dirty:
		var data: Dictionary = Locations.DUST[room][slot].duplicate()
		data.merge({"id":"dust_%d"%slot,"dust":slot,"span":.46,"kind":9,"verb":"打扫"})
		targets.append(data)

func _dust(point: Vector3, index: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.position = point
	var fleck := SphereMesh.new()
	fleck.radius = 1
	fleck.height = 2
	fleck.radial_segments = 8
	fleck.rings = 4
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1
	fleck.material = mat
	var patch := MultiMesh.new()
	patch.transform_format = MultiMesh.TRANSFORM_3D
	patch.use_colors = true
	patch.mesh = fleck
	patch.instance_count = 28
	var rng := RandomNumberGenerator.new()
	rng.seed = 422 + index
	var shades := [Color("a68865"),Color("704f35"),Color("b4946a"),Color("e0b56a")]
	for i in patch.instance_count:
		var at := Vector3(rng.randfn(0,.08),0,rng.randfn(0,.058))
		var r := rng.randf_range(.006,.032)
		var basis := Basis(Vector3.UP,rng.randf()*PI).scaled_local(Vector3(r*1.4,r*.45,r))
		patch.set_instance_transform(i,Transform3D(basis,at))
		patch.set_instance_color(i,shades[i%4])
	var particles := MultiMeshInstance3D.new()
	particles.multimesh = patch
	root.add_child(particles)
	return root

func _find_originals() -> void:
	if room == 2:
		_pot = game.get_node_or_null("Eden/cloud_garden_v021/Eden teapot")
		if _pot:
			_pot_home = _pot.global_transform
			_stream = MeshInstance3D.new()
			var flow := CylinderMesh.new()
			flow.top_radius = .003
			flow.bottom_radius = .0021
			flow.height = 1.0
			flow.radial_segments = 9
			var tea := StandardMaterial3D.new()
			tea.albedo_color = Color("e59e47")
			tea.roughness = .1
			tea.emission_enabled = true
			tea.emission = Color("88480b")
			flow.material = tea
			_stream.mesh = flow
			detail.add_child(_stream)
			_stream.hide()
	elif room == 1:
		_record = game.get_node_or_null("Orbit/OrbitFurnishings/Turntable/RetroTurntable/RecordSpin")
		_hand = game.get_node_or_null("Orbit/OrbitFurnishings/AstrolabeBoard/OrbitAstrolabeBoard/LongPointer")
		if _hand: _hand_home = _hand.global_transform
	for anchor in Locations.ROOMS[room]:
		if anchor.id in ["teapot","record","astrolabe"]:
			var prop: Dictionary = anchor.duplicate()
			if prop.id == "astrolabe": prop.point.z = 3.216
			if prop.id == "teapot": prop.verb = "倒茶"
			detail.anchors.append(prop)

func _restore_motion() -> void:
	if is_instance_valid(_pot) and _pour > 0: _pot.global_transform = _pot_home
	if is_instance_valid(_hand) and _rotate_time > 0: _hand.global_transform = _hand_home
	_pot = null
	_record = null
	_hand = null
	_rotate_time = 0
	_pour = 0
	_spin_left = 0

func _motion(delta: float) -> void:
	if _record and _spin_left > 0:
		_spin_left = maxf(0,_spin_left-delta)
		_record.rotate_y(-3.49*delta*smoothstep(0,.85,_spin_left))
	if _hand and _rotate_time > 0:
		_rotate_time = maxf(0,_rotate_time-delta)
		var pivot := _hand_home.origin
		var turn := Basis(Vector3.LEFT,TAU*smoothstep(0.0,3.2,_rotate_time))
		_hand.global_transform = Transform3D(turn,pivot-turn*pivot)*_hand_home
	if not _pot or _pour <= 0.0: return
	var start := 2.7-_pour
	_pour = maxf(0.0,_pour-delta)
	var t := 2.7-_pour
	var lift := smoothstep(0.0,.72,t)*(1-smoothstep(1.94,2.7,t))
	var tilt := smoothstep(.46,.98,t)*(1-smoothstep(1.70,2.25,t))
	var pivot := Vector3(.07,.5316,-1.25)
	var pos := pivot.lerp(Vector3(.168,.668,-1.15),lift)
	pos.y += .06*sin(lift*PI)
	var turn := Basis(Vector3.FORWARD,.72*tilt)*Basis(Vector3.UP,PI*lift)
	_pot.global_transform = Transform3D(turn,pos-turn*pivot)*_pot_home
	var tip := pos + turn*Vector3(-.119,.048,0)
	var bottom := Vector3(.30,.503,-1.15)
	_stream.visible = t >= .88 and t < 1.83
	if _stream.visible:
		var end := tip.lerp(bottom,smoothstep(.88,1.05,t))
		var down := end-tip
		if down.length() > .0001:
			_stream.global_transform = Transform3D(Basis(Quaternion(Vector3.DOWN,down.normalized())).scaled_local(Vector3(1,down.length(),1)),(tip+end)*.5)
		else: _stream.hide()
	if start < 1.15 and t >= 1.15: detail.touch("tea_cup")
	if _pour == 0.0: _pot.global_transform = _pot_home

func _cancel_sweep() -> void:
	if _dirty.has(_held_target):
		var mark: Node3D = _dirty[_held_target]
		mark.scale = Vector3.ONE
		mark.rotation.y = 0
	_held_target = -1
	hud.hold = 0

func hide_play() -> void:
	hud.hide()
	focus = {}
	_cancel_sweep()

func enter_closeup() -> void:
	if hud.closeup: return
	reset_animation()
	owner_hub._lock()
	hud.closeup = true
	hud.guide = 0
	_saved_view = game.camera.global_transform
	_saved_fov = game.camera.fov
	detail.process_mode = PROCESS_MODE_ALWAYS
	fx.process_mode = PROCESS_MODE_ALWAYS
	game.camera.global_position = detail.eye
	game.camera.look_at(detail.aim,Vector3.UP)
	_fit_closeup()
	_cursor = get_viewport().get_mouse_position()
	hud.say("点击物件，看看会发生什么。")
	hud.show()

func _fit_closeup() -> void:
	var ratio := get_viewport().get_visible_rect().size.aspect()
	game.camera.fov = rad_to_deg(2*atan(tan(deg_to_rad(29.0))*maxf(1.0,1.59/maxf(.5,ratio))))

func leave_closeup() -> void:
	if not hud.closeup: return
	hud.closeup = false
	hud.report_time = 0
	game.camera.global_transform = _saved_view
	game.camera.fov = _saved_fov
	detail.process_mode = PROCESS_MODE_PAUSABLE
	fx.process_mode = PROCESS_MODE_PAUSABLE
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	owner_hub._explore()

func _world_clear(point: Vector3, margin: float, id: String, furniture: bool) -> bool:
	var origin: Vector3 = game.camera.global_position
	var hit: Dictionary = game.ray(origin,point)
	if hit.is_empty() or hit.position.distance_to(point) <= margin:
		return true
	# The desk and seats are inside clearance boxes. A seat can be targeted
	# through its own volume, but not through intervening furniture.
	var rack := id in ["sea_samples","fish_press","lambis_shell"] and room==0 and origin.y>.826
	if (rack or furniture) and hit.collider is StaticBody3D and hit.collider.get_child_count():
		var shape := hit.collider.get_child(0) as CollisionShape3D
		if shape and shape.shape is BoxShape3D:
			var extent: Vector3 = shape.shape.size
			return AABB(-extent*.5,extent).grow(.05).has_point(shape.to_local(point))
	return false

func _pick() -> void:
	var cam: Camera3D = game.camera
	var eye: Vector3 = game.eye
	var origin := cam.global_position
	var forward := cam.project_ray_normal(_cursor) if hud.closeup else -cam.global_basis.z
	var rank := INF
	focus = {}
	hud.pins.clear()
	hud.action = ""
	hud.arrow = Vector2.ZERO
	var can_touch: bool = hud.closeup or ((game.held == "" or room == 2) and game.focus != "Hourglass" and (game.world != 0 or not game.abyss_update.tracking))
	if not can_touch: return
	var nearby: Dictionary = {}
	var next_id := ""
	var next_cost := INF
	var guide_point := Vector3.ZERO
	var guidance := ""
	var on_screen := false
	for item in targets:
		if hud.closeup and not item.has("special"): continue
		var point: Vector3 = item.point
		var is_dust := item.has("dust")
		var offset := point-origin
		var depth := forward.dot(offset)
		var dist: float = eye.distance_to(point)
		var missed := (offset - forward*depth).length()
		var r := clampf(float(item.span)*.54,.116,.32)
		if hud.closeup: r = clampf(float(item.span)*.54,.075,.30)
		var near: bool = hud.closeup or dist <= (2.87 if is_dust else 2.8)
		var eligible: bool = (hud.guide == 2 and is_dust) or (hud.guide == 1 and not is_dust and item.id not in _seen)
		var in_view := depth > .09 and cam.is_position_in_frustum(point)
		var visible_point := in_view and (hud.closeup or ((near or eligible) and _world_clear(point,maxf(.13,r),item.id,item.has("visit"))))
		if eligible:
			var cost: float = dist + (0 if visible_point else 2.0)
			if _guide_id == item.id: cost -= 20
			if cost < next_cost:
				next_cost = cost
				next_id = item.id
				guide_point = point
				guidance = item.title + "  ·  %.1f m" % dist
				on_screen = visible_point
		if not visible_point: continue
		if near and missed <= r:
			var score := missed/r + depth*.016
			if item.get("visit","") in ["desk","seat","bed"]: score+=.14
			if score < rank:
				rank = score
				focus = item
		if hud.closeup: continue
		if not near and not eligible: continue
		var screen_pos := cam.unproject_position(point)
		var delta := screen_pos.distance_to(hud.size*.5)
		if near and delta < 145 and (nearby.is_empty() or delta < nearby.dist):
			nearby = {"id":item.id,"title":item.title,"dist":delta}
		hud.pins.append({"pos":screen_pos,"id":item.id,"focus":false,"done":item.id in _seen,"dust":is_dust,"caption":"","eligible":eligible})
	_guide_id = next_id
	if hud.closeup:
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if not focus.is_empty() else Input.CURSOR_ARROW)
	if not next_id.is_empty() and not on_screen:
		var rel := cam.to_local(guide_point)
		var vec := Vector2(rel.x,-rel.y)
		if rel.z > 0: vec = Vector2(-1 if rel.x < 0 else 1,0)
		hud.arrow = vec.normalized()
		hud.direction_text = guidance
	for i in range(hud.pins.size()-1,-1,-1):
		var pin: Dictionary = hud.pins[i]
		var tracked: bool = pin.id == next_id
		pin.focus = focus.get("id","") == pin.id
		var close: bool = pin.id == nearby.get("id","")
		if not pin.focus and not tracked and not close and (not pin.dust or hud.minimal):
			hud.pins.remove_at(i)
			continue
		if not pin.focus:
			if tracked: pin.caption = guidance
			elif close and focus.is_empty() and hud.guide == 0: pin.caption = nearby.title
		else:
			pin.pos.y -= 32
	if not focus.is_empty():
		var button := "点击" if hud.closeup else "左键"
		if focus.has("dust"): button = "按住左键"
		hud.action = "%s   ·   %s %s" % [focus.title,button,focus.verb]
		if focus.has("item"): hud.action += "    K 详情"
		elif focus.has("special") and not hud.closeup: hud.action += "    Y 近看"

func _award(target: Dictionary) -> void:
	var dust := target.has("dust")
	var previous: int = ledger.profiles[ledger.active].coins
	var msg := ""
	var error := ""
	if dust:
		error = ledger.record_clean(room,target.dust)
		msg = target.title + "打扫好了"
	else:
		if target.has("special"):
			match target.id:
				"teapot":
					_pour = 2.7
					msg = "给自己续一杯花茶。"
					fx.chime(4,target.point)
				"astrolabe":
					_rotate_time = 3.2
					msg = "让指针绕地球走一圈。"
					fx.play(8,target.point,.29)
				"record":
					_spin_left = 6.5
					msg = "唱针落下了。"
					fx.play(7,target.point,.32)
				_:
					msg = detail.touch(target.id)
					fx.chime(target.kind,target.point)
		else:
			fx.play(target.kind,target.point,target.span,target.get("prop"))
			msg = target.line
			match target.id:
				"lambis_shell":
					msg = game.abyss_update.get_node("AbyssSync").listen()
				"fish_press":
					msg = game.abyss_update.get_node("AbyssSync").print_visitor()
				"tide_radio":
					msg = game.abyss_update.lumen.get_node("AbyssCurios").tune(fx,target.point)
				"desk_lamp":
					game.eden_update.desk_curios.pulse = 3.8
				"weather_orb":
					var weather = game.eden_update.weather
					weather.cycle()
					msg = "窗外   ·   " + weather.TITLES[weather.mode]
		error = ledger.record_discovery(room,target.id)
	if not error.is_empty():
		hud.say(error)
		return
	var already: bool = target.id in _seen
	_progress()
	_targets()
	var earned: int = ledger.profiles[ledger.active].coins - previous
	if dust: fx.play(9,target.point+Vector3.UP*.05,.52)
	if earned > 0:
		msg = ("房间焕然一新" if dust else "探索完成") + "   +%d 金币   +10 成长" % earned
	elif dust: msg += "   %d/3" % _done.size()
	elif not already and _seen.size()<3: msg += "   探索 %d/3"%_seen.size()
	hud.say(msg,earned>0)
	_guide_id = ""
	_cooldown = .28
	focus = {}

func toggle_guide() -> void:
	hud.minimal = false
	hud.guide = (hud.guide+1)%3
	while hud.guide != 0 and hud.counts[hud.guide-1] >= 3:
		hud.guide = (hud.guide+1)%3
	_guide_id = ""
	hud.say(["这间房的任务已完成" if hud.counts == [3,3] else "已收起指引","跟着绿星走，对准不同摆件点左键","找到金色灰尘，对准后按住左键"][hud.guide])

func tick(delta: float, elapsed: float, fraction: float) -> void:
	_motion(delta)
	if not hud.closeup and (not owner_hub._can_open() or room != game.world):
		hide_play()
		return
	hud.show()
	if hud.closeup: _fit_closeup()
	_cooldown = maxf(0,_cooldown-delta)
	_check_time -= delta
	if _check_time <= 0:
		_check_time = 1.0
		if _day != Time.get_date_string_from_system():
			_cancel_sweep()
			_progress()
			_targets()
	if room == 2 and _placement != game.garden_market.data.placed: _targets()
	var p: Dictionary = ledger.profiles[ledger.active]
	hud.elapsed = int(elapsed)
	hud.coins = p.coins
	hud.remaining = 900-(int(p.minutes)%15)*60-int(fraction)
	hud.capped = p.stays_today >= Bank.STAY_LIMIT and p.day >= _day
	_pick()
	if _held_target >= 0:
		if focus.get("dust",-1) != _held_target:
			_cancel_sweep()
		else:
			hud.hold = minf(1,hud.hold+delta/WIPE_TIME)
			var spot: Node3D = _dirty[_held_target]
			spot.scale = Vector3.ONE*(1-.91*hud.hold)
			spot.rotation.y = sin(hud.hold*TAU*2)*.36
			hud.action = "清扫中   %d%%" % roundi(100*hud.hold)
			if hud.hold >= 1:
				_cancel_sweep()
				_award(focus)
	hud.advance(delta)

func _press() -> bool:
	_pick()
	if focus.is_empty(): return false
	if focus.has("dust"):
		_held_target = focus.dust
		hud.report_time = 0.0
	elif _cooldown <= 0.0:
		var target:=focus
		if target.has("visit"):
			if not game.held.is_empty() and room!=2: return false
			var status: String=ledger.record_discovery(room,target.id)
			if status.is_empty():
				_progress()
				_targets()
			else:
				hud.say(status)
			moments.open(target.visit)
		else: _award(target)
	return true

func _input(event: InputEvent) -> void:
	if not game: return
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT: _cancel_sweep()
	if not hud.closeup: return
	if event is InputEventMouseMotion: _cursor = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_cursor = event.position
		_press()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_Y]:
		leave_closeup()
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not game or hud.closeup or not owner_hub._can_open(): return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_U: moments.open()
			KEY_I: toggle_guide()
			KEY_F2: hud.minimal = not hud.minimal
			KEY_Y: enter_closeup()
			_: return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			_cancel_sweep()
		elif _press():
			if not moments.visible and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
