extends "res://scripts/abyss_growth_v005.gd"
## Keep the v005 real-time clock. Its three discovery bits also identify the species.
signal fish_called(site: int)
const Shoal := preload("res://scripts/abyss_school_v006.gd")
var reef := Shoal.new()
var optics := preload("res://scripts/abyss_optics_v006.gd").new()
var giants := preload("res://scripts/abyss_giants_v006.gd").new()
const Reward := preload("res://scripts/abyss_reward_v006.gd")
const CATCHES := ["鹦嘴鱼","黄吊鱼","狮子鱼"]
var rewards := Reward.new()
var preview_bits := 0
var reward_left := 0.0
var active_site := -1
var initialized := false

func _ready() -> void:
	if save_path == "user://abyss_growth_v005.json":
		save_path = "user://abyss_ocean_v006.json"
	super._ready()
	$HUD.add_child(rewards)
	rewards.summon.connect(_summon_from_book)
	rewards.dismissed.connect(_close_catalog)
	reef.setup(self,caught())
	giants.setup(self)
	preload("res://scripts/abyss_reefscape_v006.gd").new().setup(self)
	optics.setup(self)
	fish_called.connect(reef.call_fish)
	initialized = true
	_restart_fish()
	_update_labels(0.)

func _restart_fish() -> void:
	manual_school = true
	active_site = -1
	reward_left = 0.
	if initialized:
		reef.reset(caught())
		rewards.close_book()
		rewards._clear_card()

func _begin_tour() -> void:
	preview_bits = 0
	super._begin_tour()
	_restart_fish()

func _enter_daily() -> void:
	super._enter_daily()
	# A legacy v005 preference must never pull the placeholder meshes back in.
	if progress.selection != 0:
		progress.select(0)
		collection.choose(0)
	_restart_fish()
	if progress.warning.is_empty():
		readout.toast("靠近珊瑚、水母灯或投喂器，按 G 结识新鱼",3.)

func caught() -> int:
	return preview_bits if demo else progress.seen

func points() -> Array:
	return [coral.global_position+Vector3.UP*(.40*coral.scale.y),jelly.global_position,feeder.global_position]

func _show_catalog() -> void:
	last_mouse = Input.mouse_mode
	was_hidden = not $HUD.visible
	$HUD.show()
	readout.ribbon.hide()
	prompt.text = ""
	velocity = Vector3.ZERO
	rewards.open_book(caught(),demo)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_catalog() -> void:
	rewards.close_book()
	Input.mouse_mode = last_mouse
	$HUD.visible = not was_hidden

func _summon_from_book(i: int) -> void:
	if i < 0 or i > 2 or (not demo and (caught() & (1<<i))==0): return
	_close_catalog()
	if demo: preview_bits |= 1<<i
	_award(i,false,0)

func _observe() -> void:
	var site := _target_site()
	if site<0:
		readout.toast("靠近并对准左侧珊瑚、水母灯或右侧投喂器")
		return
	if demo:
		_discover_in_tour(site)
		return
	progress.sync(Time.get_unix_time_from_system())
	var prior := progress.elapsed
	var first := progress.observe(site)
	seconds = progress.elapsed
	level_shown = level()
	_award(site,first,roundi(seconds-prior))
	if first: _save_daily()
	_refresh(0.)

func _discover_in_tour(site: int) -> void:
	var first := (preview_bits & (1<<site))==0
	preview_bits |= 1<<site
	_award(site,first,0)

func _award(site: int, first: bool, bonus: int) -> void:
	active_site = site
	reward_left = 3.67 if first else 2.48
	readout.status_left = 0.
	readout.ribbon.hide()
	rewards.advance(0.,camera,points(),caught(),demo)
	rewards.show_catch(site,first,bonus,caught())
	fish_called.emit(site)

func _unhandled_input(event: InputEvent) -> void:
	if initialized and rewards.book.visible: return
	super._unhandled_input(event)
	if event is InputEventKey and event.pressed and event.keycode==KEY_R:
		_restart_fish()

func _physics_process(delta: float) -> void:
	if not initialized: return
	if rewards.book.visible:
		if not demo:
			progress.sync(Time.get_unix_time_from_system())
			seconds = progress.elapsed
		return
	var prior := seconds
	super._physics_process(delta)
	if demo:
		for i in 3:
			var cue: float = [10.9,22.7,32.6][i]
			if prior < cue and seconds >= cue and (preview_bits & (1<<i))==0:
				_discover_in_tour(i)
		if touring and seconds>27. and seconds<41.:
			_focus_feeder()
	reward_left = maxf(0.,reward_left-delta)
	_update_labels(delta)
	rewards.advance(delta,camera,points(),caught(),demo)
	reef.advance(delta)
	giants.advance(delta)
	optics.advance(t)

func _focus_feeder() -> void:
	# Ease into an eye-level view of the feeder before its fish approaches the glass.
	var weight := smoothstep(27.,32.,seconds)*(1.-smoothstep(35.,41.,seconds))
	var pos := camera.position.lerp(Vector3(1.55,1.71,-1.89),weight)
	var normal := (-camera.global_basis.z).slerp((feeder.global_position+Vector3.UP*.17-pos).normalized(),weight)
	camera.position=pos
	camera.look_at(pos+normal)
	camera.fov=lerpf(camera.fov,51.,weight)

func _update_labels(_delta: float) -> void:
	var mask := caught()
	var n := (mask&1)+((mask>>1)&1)+((mask>>2)&1)
	readout.shelf.text = "B    海洋图鉴      /      %d  /  3" % n
	if not demo: readout.exposure.text = "已收集 %d / 3      首遇 +5 分钟     M  演示" % n
	if reward_left > 0. or rewards.book.visible:
		readout.ribbon.hide()
		prompt.text = ""
		return
	readout.ribbon.show()
	if readout.status_left>0.: return
	var site := _target_site()
	var line := ""
	if demo and touring:
		if seconds<10.9: line = "左侧的珊瑚里，藏着第一条鱼的线索"
		elif seconds<20.: line = "鹦嘴鱼喜欢珊瑚礁    ·    B 查看图鉴"
		elif seconds<29.: line = "观察水母灯，寻找明黄色的身影"
		elif seconds<36.: line = "最后一处线索在窗边的投喂器"
		else: line = "三位新伙伴已到齐    ·    B 打开图鉴召回"
	elif site>=0:
		line = ("G    召回"+CATCHES[site]) if (mask & (1<<site)) else ("G    观察"+SITES[site]+"    ·    发现新鱼")
	elif demo and seconds>=60.: line = "T  重新导览      M  开始日常收集      B  召回鱼群"
	elif mask==7: line = "三种鱼已集齐    ·    B 选择一条游到窗前"
	else:
		var missing: Array[String]=[]
		for i in 3:
			if (mask & (1<<i))==0: missing.append(SITES[i])
		line = "G    靠近观察     " + "  /  ".join(missing)
	readout.ribbon.text = line
