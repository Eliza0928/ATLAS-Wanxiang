extends "res://scripts/abyss_lumen_v010.gd"
## Daily records are tied to this room's own save. The guided tour always starts blank.
const JournalState := preload("res://scripts/abyss_journal_state_v011.gd")
const FOCUS_TIME := 2.0
var journal := JournalState.new()
var journal_ui := preload("res://scripts/abyss_journal_ui_v011.gd").new()
var journal_world := preload("res://scripts/abyss_journal_world_v011.gd").new()
var daily_book := JournalState.new()
var subject := -1
var tracking := false
var pending_visit := false
var focus_time := 0.0
var _active := false
var _reading_disk := false
var _during_step := false
var _mouse_before_desk := Input.MOUSE_MODE_CAPTURED
var _desk_was_hidden := false
var _desk_hud: Dictionary = {}
var _next_hint := 0.0

func _ready() -> void:
	if save_path == "user://abyss_growth_v005.json":
		save_path = "user://abyss_journal_v011.json"
	super._ready()
	$HUD.add_child(journal_ui)
	journal_ui.setup()
	_active = journal_world.setup(self)
	if not _active:
		push_error("The journal could not attach to the research desk.")
		return
	journal_ui.exchange_requested.connect(_exchange)
	journal_ui.visit_requested.connect(_invite)
	journal_ui.dismissed.connect(_leave_desk)
	fish_called.connect(_new_subject)
	$HUD/Controls.text = "WASD 游动   空格 / Ctrl 升降   G 发现与召回   B 鱼类图鉴   V 取景 / 翻手记   F 投喂   E 拾取   M 切换模式   H 隐藏"
	if not FileAccess.file_exists(mode_path):
		_enter_daily()
	else:
		_switch_book()
	if not demo:
		readout.toast("窗前观察手记   ·   先到左侧珊瑚旁按 F，再到窗前按 F",5.)

func _switch_book() -> void:
	_stop_focus()
	subject = -1
	pending_visit = false
	journal_world.cancel_visit()
	if demo:
		journal = JournalState.new()
	else:
		if not _reading_disk:
			var path := save_path + ".journal"
			if not daily_book.read_file(path) and (FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak")):
				journal_ui.feedback("手记存档暂时无法读取")
			_reading_disk = true
		journal = daily_book
	_refresh_exhibit()
	journal_ui.set_field("")
	_next_hint = 0.

func _refresh_exhibit() -> void:
	journal_world.set_exhibit(journal.placed if lumen_enabled else -1)
	var shelf = get_node_or_null("Beachcombing")
	if shelf: shelf.sync_view()

func set_lumen(enabled: bool) -> void:
	super.set_lumen(enabled)
	if _active:
		_refresh_exhibit()
		_next_hint = 0.

func _begin_tour() -> void:
	super._begin_tour()
	if _active: _switch_book()

func _enter_daily() -> void:
	super._enter_daily()
	if _active: _switch_book()

func _persist() -> void:
	if not demo and not journal.write_file(save_path + ".journal"):
		journal_ui.feedback("这次进度只在内存中，手记未能写入磁盘")

func _new_subject(i: int) -> void:
	_stop_focus()
	subject = i
	_next_hint = 0.

func _stop_focus() -> void:
	tracking = false
	focus_time = 0.

func _at_window() -> bool:
	var eye := camera.global_position
	return eye.z < -2.15 and absf(eye.x) < 3.8 and eye.y < 4.45

func _at_desk() -> bool:
	if not lumen_enabled: return false
	var offset := journal_world.desk_point() - camera.global_position
	return offset.length() <= 2.35 and (-camera.global_basis.z).dot(offset.normalized()) > .80

func _slot():
	if subject < 0 or subject > 2: return null
	return reef.slots[Shoal.GUEST[subject]]

func _in_frame() -> bool:
	if not _at_window() or subject < 0: return false
	var fish = _slot()
	if fish == null or fish.species != subject+2 or fish.waiting >= 0 or fish.visit < .80 or fish.visit > 7.8:
		return false
	var eye := camera.global_position
	var aim: Vector3 = fish.body.global_position - eye
	if aim.z > -.02 or aim.length() > 5.2: return false
	var crossing := eye + aim * ((-4.5 - eye.z) / aim.z)
	if absf(crossing.x) > 3.5 or crossing.y < .6 or crossing.y > 4.: return false
	var local := camera.global_basis.inverse() * aim.normalized()
	# Angular bounds also work in headless tests and on ultrawide screens.
	return -local.z > 0. and absf(local.x) < -local.z * .22 and absf(local.y) < -local.z * .18

func _start_focus() -> void:
	if subject < 0 or (caught() & (1 << subject)) == 0:
		journal_ui.feedback("先到珊瑚、水母灯或投喂器按 F 结识一条鱼")
		return
	if (journal.records & (1 << subject)) != 0:
		journal_ui.feedback(CATCHES[subject] + "已有手记，可在研究桌翻阅")
		return
	var fish = _slot()
	if fish.waiting < 0 and (fish.visit < 0. or fish.visit > 3.8):
		reef.call_fish(subject)
	rewards._clear_card()
	tracking = true
	focus_time = 0.

func _advance_focus(delta: float) -> void:
	if not tracking: return
	if not _at_window():
		_stop_focus()
		return
	var fish = _slot()
	if fish.visit < 0. and fish.waiting < 0:
		_stop_focus()
		journal_ui.feedback("它游远了，在窗前按 F 可以再试")
		return
	var centered := _in_frame()
	focus_time = minf(FOCUS_TIME,focus_time+delta) if centered else maxf(0.,focus_time-delta*1.4)
	journal_ui.set_field(("跟住" if centered else "将准星对准") + CATCHES[subject], focus_time / FOCUS_TIME)
	if focus_time < FOCUS_TIME-.0001: return
	if journal.record_species(subject,"演示航次" if demo else Time.get_date_string_from_system()):
		journal_ui.feedback(CATCHES[subject] + "  ·  新手记     +3 金币")
		_persist()
	_stop_focus()
	journal_ui.set_field("")

func _enter_desk() -> void:
	_stop_focus()
	touring = false
	velocity = Vector3.ZERO
	_mouse_before_desk = Input.mouse_mode
	_desk_was_hidden = not $HUD.visible
	$HUD.show()
	_desk_hud.clear()
	for hud_item in $HUD.get_children():
		if hud_item != journal_ui and hud_item is CanvasItem:
			_desk_hud[hud_item] = hud_item.visible
			hud_item.hide()
	journal_ui.show_desk(journal)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if demo: journal_ui.feedback("演示手记   ·   兑换不会影响日常存档")

func _leave_desk() -> void:
	if not journal_ui.is_desk_open(): return
	journal_ui.hide_desk()
	for item in _desk_hud:
		if is_instance_valid(item): item.visible = _desk_hud[item]
	_desk_hud.clear()
	$HUD.visible = not _desk_was_hidden
	Input.mouse_mode = _mouse_before_desk
	_next_hint = 0.

func _exchange(i: int) -> void:
	if not journal_ui.is_desk_open(): return
	if not journal.exchange(i):
		journal_ui.feedback("每件藏品需要 3 枚金币，先去记录一种鱼")
		return
	_refresh_exhibit()
	journal_ui.show_desk(journal)
	journal_ui.feedback(("贝壳夜灯" if i == 0 else "水母标本瓶") + "已摆在图谱旁，合上手记看看")
	_persist()

func _invite() -> void:
	if not journal_ui.is_desk_open() or not journal.can_visit(): return
	_leave_desk()
	pending_visit = true
	journal_ui.feedback("窗外传来水流声   ·   走到窗前，面向海水按 F")

func _start_visit() -> void:
	if journal.can_visit() and journal_world.begin_visit():
		pending_visit = false
		_stop_focus()
		journal_ui.feedback("特别来访    ·    蝠鲼")

func _unhandled_input(event: InputEvent) -> void:
	if _active and journal_ui.is_desk_open(): return
	var press: bool = event is InputEventKey and event.pressed and not event.echo
	if _active and not rewards.book.visible and press:
		match event.keycode:
			KEY_V:
				touring = false
				if journal_world.visiting: pass
				elif _at_desk(): _enter_desk()
				elif _at_window() and pending_visit and -camera.global_basis.z.z < -.35: _start_visit()
				elif _at_window() and tracking: _stop_focus()
				elif _at_window(): _start_focus()
				else: journal_ui.feedback("窗前按 F 观察，右侧研究桌前按 F 翻开手记")
				get_viewport().set_input_as_handled()
				return
			KEY_R:
				_stop_focus()
				journal_world.cancel_visit()
				subject = -1
			KEY_B:
				_stop_focus()
				journal_ui.set_field("")
				touring = false
			KEY_G:
				touring = false
	super._unhandled_input(event)

func _discover_in_tour(site: int) -> void:
	if _active and _during_step and not touring: return
	super._discover_in_tour(site)

func _guided(prior: float) -> void:
	# These shots use the same fish, field of view and dwell check as manual play.
	for i in 3:
		var cue: float = [10.9,22.7,32.6][i]
		if seconds >= cue+.05 and seconds < cue+6.65 and subject == i:
			var fish = _slot()
			var weight := smoothstep(cue+.05,cue+1.15,seconds)*(1.-smoothstep(cue+5.7,cue+6.65,seconds))
			var start := camera.global_position
			var facing := -camera.global_basis.z
			var end := Vector3([-1.35,.18,1.55][i],1.87,-2.95)
			camera.global_position = start.lerp(end,weight)
			var target:Vector3 = fish.body.global_position if fish.species==i+2 and fish.waiting<0 else Vector3(end.x,2.,-5.4)
			camera.look_at(camera.global_position + facing.slerp((target-camera.global_position).normalized(),weight))
			if prior < cue+1.34 and seconds >= cue+1.34: _start_focus()
	if seconds >= 40. and seconds < 47.:
		var mix := smoothstep(40.,41.5,seconds)*(1.-smoothstep(45.5,47.,seconds))
		var fwd := -camera.global_basis.z
		var spot := journal_world.desk_point()
		camera.global_position = camera.global_position.lerp(spot+Vector3(-1.1,.68,.83),mix)
		camera.look_at(camera.global_position+fwd.slerp((spot-camera.global_position).normalized(),mix))
		if prior < 42. and seconds >= 42. and journal.exchange(0):
			_refresh_exhibit()
			journal_ui.feedback("研究桌   ·   3 枚金币换得贝壳夜灯")
	if seconds >= 47. and seconds < 60.:
		var mix := smoothstep(47.,48.,seconds)*(1.-smoothstep(58.,60.,seconds))
		var fwd := -camera.global_basis.z
		camera.global_position = camera.global_position.lerp(Vector3(.05,2.02,-2.45),mix)
		var target := Vector3(.1,3.1,-7.2)
		camera.look_at(camera.global_position+fwd.slerp((target-camera.global_position).normalized(),mix))
		if prior < 48. and seconds >= 48.: _start_visit()

func _field_hint() -> String:
	if journal_world.visiting: return ""
	var shelf = get_node_or_null("Beachcombing")
	if shelf:
		var nearby: String = shelf.prompt()
		if not nearby.is_empty(): return nearby
	if not lumen_enabled and (journal.can_visit() or (journal.placed < 0 and journal.coins >= 3)):
		return "P   回到星海卧舱，可在右侧研究桌翻阅手记"
	if _at_desk(): return "F   翻开研究手记   ·   藏品陈列"
	if pending_visit: return "面向景观窗按 F，等候蝠鲼来访"
	if _at_window() and subject >= 0 and (journal.records & (1<<subject)) == 0:
		return "F   开始观察" + CATCHES[subject]
	if journal.can_visit(): return "三页齐了   ·   去右侧研究桌查看来访消息"
	if journal.placed < 0 and journal.coins >= 3: return "已有 3 枚金币   ·   去右侧研究桌兑换藏品"
	if subject >= 0 and (journal.records & (1<<subject)) == 0:
		return "走到景观窗前，按 F 给" + CATCHES[subject] + "写一页手记"
	if not demo and lumen_enabled and journal.curios_on_tray != 3: return "J   潮汐拾遗线索"
	return ""

func _physics_process(delta: float) -> void:
	if not _active:
		super._physics_process(delta)
		return
	if journal_ui.is_desk_open():
		if not demo: progress.sync(Time.get_unix_time_from_system())
		return
	var prior := seconds
	_during_step = true
	super._physics_process(delta)
	_during_step = false
	if rewards.book.visible:
		journal_ui.set_field("")
		return
	if demo and touring: _guided(prior)
	_advance_focus(delta)
	if journal_world.advance_visit(delta) and journal.finish_visit():
		journal_ui.feedback("蝠鲼来访   ·   已记入手记")
		_persist()
	if demo and touring and journal_world.visiting and seconds >= 48. and seconds < 59.:
		var weight := smoothstep(48.,50.5,seconds)*(1.-smoothstep(56.8,59.,seconds))
		var aim := (manta.global_position-camera.global_position).normalized()
		camera.look_at(camera.global_position+(-camera.global_basis.z).slerp(aim,weight))
	if not tracking:
		_next_hint -= delta
		if _next_hint <= 0.:
			journal_ui.set_field("" if (demo and touring) else _field_hint())
			_next_hint = .16
