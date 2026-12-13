extends "res://scripts/abyss_light_v004.gd"
## Only this scene owns the tour, aquarium catalogue and daily growth state.
const Progress := preload("res://scripts/abyss_progress_v005.gd")
const Collection := preload("res://scripts/abyss_school_v005.gd")
const Display := preload("res://scripts/abyss_hud_v005.gd")
const TIPS := preload("res://shaders/abyss_rose_coral_v005.gdshader")
const LAMP := preload("res://shaders/abyss_medusa_v005.gdshader")
const SITES := ["鹿角珊瑚", "水母灯", "窗边投喂器"]
const TOUR := preload("res://scripts/abyss_tour_v005.gd")
const DEMO_LENGTH := 60.0
const DAY_LENGTH := 3600.0
var progress := Progress.new()
var collection := Collection.new()
var readout := Display.new()
var demo := true
var seconds := 0.0
var touring := true
var save_path := "user://abyss_growth_v005.json"
var daily_loaded := false
var manual_school := false
var save_in := 20.0
var entrance_fov := 62.0
var last_mouse := Input.MOUSE_MODE_CAPTURED
var was_hidden := false
var level_shown := 1
var mode_path: String:
	get: return save_path + ".mode"

func _ready() -> void:
	super._ready()
	entrance_fov = camera.fov
	collection.setup(self)
	sheen.shader = TIPS
	for mat in membranes:
		var layer: int = mat.get_shader_parameter("layer_id")
		mat.shader = LAMP
		mat.set_shader_parameter("layer_id",layer)
		mat.set_shader_parameter("violet",float(mood))
	$HUD.add_child(readout)
	readout.requested.connect(_choose)
	readout.dismissed.connect(_close_catalog)
	if FileAccess.file_exists(mode_path) and FileAccess.get_file_as_string(mode_path) == "daily":
		_enter_daily()
	else:
		_begin_tour()
	_refresh(0.)

func level() -> int:
	return mini(5, 1 + floori(4.0 * fraction() + .000001))

func fraction() -> float:
	return clampf(seconds / (DEMO_LENGTH if demo else DAY_LENGTH), 0., 1.)

func _remember_mode() -> void:
	var file := FileAccess.open(mode_path,FileAccess.WRITE)
	if file:
		file.store_string("demo" if demo else "daily")
		file.close()
	else:
		readout.toast("暂时无法保存模式选择")

func _enter_daily() -> void:
	demo = false
	touring = false
	reset_preview()
	camera.fov = entrance_fov
	var now := Time.get_unix_time_from_system()
	if not daily_loaded:
		progress.open(save_path,now)
		daily_loaded = true
	else:
		progress.sync(now)
	seconds = progress.elapsed
	collection.choose(progress.selection)
	level_shown = level()
	readout.toast(progress.warning if progress.warning != "" else "日常养成    ·    靠近珊瑚、水母灯或投喂器，按 G 观察",4.0)
	_refresh(0.)

func _save_daily() -> void:
	if daily_loaded and not demo:
		progress.sync(Time.get_unix_time_from_system())
		if not progress.save():
			readout.toast(progress.warning if progress.warning != "" else "进度暂时无法写入磁盘")
		save_in = 20.

func _begin_tour() -> void:
	_save_daily()
	demo = true
	seconds = 0.
	manual_school = false
	touring = true
	reset_preview()
	collection.choose(0)
	level_shown = 1
	TOUR.pose(camera,0.)
	readout.toast("移动或转动视角即可自由探索",3.3)
	_refresh(0.)

func _show_catalog() -> void:
	last_mouse = Input.mouse_mode
	was_hidden = not $HUD.visible
	$HUD.show()
	readout.catalog(demo,progress.unlocked,collection.selection)
	readout.panel.show()
	readout.ribbon.hide()
	prompt.text = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	velocity = Vector3.ZERO

func _close_catalog() -> void:
	readout.panel.hide()
	Input.mouse_mode = last_mouse
	$HUD.visible = not was_hidden

func _choose(index: int) -> void:
	if index < 0 or index > 2:
		return
	if demo:
		manual_school = true
	else:
		if index > 0 and not progress.unlocked:
			progress.unlock()
		if not progress.select(index):
			return
	collection.choose(index)
	_close_catalog()
	readout.toast(("演示预览    ·    " if demo else "已选用    ·    ") + Display.NAMES[index])
	if not demo:
		_save_daily()

func _target_site() -> int:
	var points := [coral.global_position + Vector3.UP * (.36 * coral.scale.y), jelly.global_position, feeder.global_position]
	var chosen := -1
	var best := .916
	for i in 3:
		if i == 1 and carrying:
			continue
		var offset: Vector3 = points[i] - camera.global_position
		var aim := offset.normalized().dot(-camera.global_basis.z)
		if offset.length() <= 2.65 and aim > best:
			best = aim
			chosen = i
	return chosen

func _observe() -> void:
	if demo:
		readout.toast("按 M 进入日常模式，观察可加速成长")
		return
	var site := _target_site()
	if site == -1:
		readout.toast("靠近并对准珊瑚、水母灯或窗边投喂器")
		return
	progress.sync(Time.get_unix_time_from_system())
	if not progress.observe(site):
		readout.toast(SITES[site] + "    ·    已观察过")
		return
	seconds = progress.elapsed
	level_shown = level()
	readout.toast("已观察 " + SITES[site] + ("    ·    已满级" if seconds >= DAY_LENGTH else "    ·    成长 +5 分钟"))
	_save_daily()
	_refresh(0.)

func _unhandled_input(event: InputEvent) -> void:
	var press: bool = event is InputEventKey and event.pressed and not event.echo
	if readout.panel.visible:
		if press:
			match event.keycode:
				KEY_B, KEY_ESCAPE: _close_catalog()
				KEY_1, KEY_2, KEY_3: _choose(event.keycode - KEY_1)
		return
	if press:
		match event.keycode:
			KEY_M:
				if demo: _enter_daily()
				else: _begin_tour()
				_remember_mode()
				return
			KEY_T:
				if demo: _begin_tour()
				else: readout.toast("日常进度已保留，按 M 可看演示")
				return
			KEY_B:
				_show_catalog()
				return
			KEY_G:
				_observe()
				return
			KEY_W, KEY_A, KEY_S, KEY_D, KEY_CTRL, KEY_SPACE, KEY_E, KEY_R:
				touring = false
				if event.keycode == KEY_R: camera.fov = entrance_fov
	if event is InputEventMouseMotion and event.relative.length()>1.5 and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and seconds>.45:
		touring = false
	super._unhandled_input(event)

func _physics_process(delta: float) -> void:
	if demo and readout.panel.visible:
		return
	if demo:
		if seconds < DEMO_LENGTH:
			var previous := seconds
			seconds = minf(DEMO_LENGTH,seconds+delta)
			if seconds > DEMO_LENGTH-.00001: seconds = DEMO_LENGTH
			if not manual_school:
				var pick := 2 if seconds>=42.0 else (1 if seconds>=29.0 else 0)
				var partial := pick == 1 and seconds < 36.0
				if pick != collection.selection or partial != collection.partial:
					collection.choose(pick,partial)
			if previous < 36.0 and seconds >= 36.0:
				food_until = clock + 9.0
	else:
		progress.sync(Time.get_unix_time_from_system())
		seconds = progress.elapsed
		save_in -= delta
		if save_in <= 0.: _save_daily()
	super._physics_process(delta)
	if demo and touring:
		TOUR.pose(camera,seconds)
		if seconds >= DEMO_LENGTH: touring = false
	elif host == null and not readout.panel.visible:
		camera.fov = lerpf(camera.fov,entrance_fov,1.-exp(-delta*3.5))
	collection.advance(delta)
	_refresh(delta)

func _refresh(delta: float) -> void:
	var p := fraction()
	var growth := smoothstep(0.0,1.0,p)
	sheen.set_shader_parameter("maturity",p)
	var width := lerpf(.55,1.0,pow(p,.74))
	coral.scale = Vector3(width,lerpf(.37,1.,pow(p,.78)),width)
	$CoralLight.position = coral.position + Vector3(.15,.58*coral.scale.y,.63)
	$CoralLight.light_energy = (.12+1.35*response)*(.62+.38*p)
	$JellyLight.light_energy = (.14+.11*(.5+.5*sin(t*1.75))+.05*cloak)*(.53+2.1*growth)
	$JellyLight.omni_range = 1.66 + 1.54*growth
	for mat in membranes:
		mat.set_shader_parameter("maturity",p)
	if level_shown != level():
		level_shown = level()
		if not demo: readout.toast("Lv.%d    ·    %s" % [level_shown,Display.STAGES[level_shown-1]])
	var line := ""
	var site := _target_site()
	if readout.panel.visible:
		prompt.text = ""
	elif demo:
		if seconds >= DEMO_LENGTH: line = "花园已盛放    ·    T 重播    /    M 开始日常养成"
		elif manual_school and seconds >= 29.:
			line = Display.NAMES[collection.selection] + "    ·    B 切换鱼群    /    T 恢复导览"
		elif touring:
			if seconds<17.: line = "鹿角珊瑚慢慢舒展，枝尖浮起暖光"
			elif seconds<29.: line = "水母灯的伞缘正在变亮"
			elif seconds<42.: line = "黄吊鱼游入视野    ·    投喂时鱼群会靠近"
			else: line = "四种鱼混游    ·    按 B 切换鱼群"
	elif site>=0:
		line = "G    观察" + SITES[site] + ("    ·    已记录" if (progress.seen & (1<<site)) != 0 else "    ·    首次 +5 分钟")
	elif level() == 5:
		line = "花园已盛放    ·    按 B 查看收藏的鱼群"
	elif progress.seen != 7:
		var missing: Array[String] = []
		for i in 3:
			if (progress.seen & (1<<i)) == 0: missing.append(SITES[i])
		line = "G    靠近观察     " + "  /  ".join(missing)
	var count := (progress.seen & 1) + ((progress.seen>>1)&1) + ((progress.seen>>2)&1)
	readout.refresh(demo,seconds,p,level(),collection.selection,count,line,touring,delta)

func _exit_tree() -> void:
	if is_node_ready() or daily_loaded:
		_save_daily()
	super._exit_tree()
