extends Node3D
## Single-process, three-resident edition. Player identity and the home being
## visited are deliberately independent: the visitor pays with their own wallet.
const Ledger = preload("res://scripts/atlas_ledger.gd")
const Objects = preload("res://scripts/atlas_objects.gd")
const Residence = preload("res://scripts/atlas_residence.gd")
const Terminal = preload("res://scripts/atlas_terminal.gd")
const Activity = preload("res://scripts/atlas_activity.gd")
const Overlay = preload("res://scripts/atlas_ui.gd")
const PEOPLE := Ledger.PEOPLE

var play
var _elapsed := [0.0,0.0,0.0]
var ledger := Ledger.new()
var factory := Objects.new()
var residence := Residence.new()
var terminal := Terminal.new()
var overlay := Overlay.new()
var activity: Control
@onready var game = get_parent()
var _hidden: Array[CanvasLayer] = []
var _locked := false
var _layer := CanvasLayer.new()
var _previous_mouse: Input.MouseMode
var _history: Array = []
var _error := ""
var _frame := Control.new()
var _hud: Panel
var _hint: Label
var _toast: Label
var _toast_panel: Panel
var _toast_timer := 0.0
var _seconds := [0.0, 0.0, 0.0]
var _draft := {}
var _adjust: Panel
var _position_text: Label


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_error = ledger.open(game.resident_save_path)
	_layer.layer = 65
	add_child(_layer)
	_layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(terminal)
	terminal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	terminal.hide()
	overlay.put(overlay, _frame, 0, 0, 1080, 600)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.resized.connect(_fit)
	_fit()
	_build_hud()
	add_child(residence)
	residence.attach(game, factory)
	if not _error.is_empty():
		_notice(_error)
		return
	play = preload("res://scripts/atlas_room_play.gd").new()
	add_child(play)
	play.attach(self)
	terminal.setup(ledger, factory, residence)
	terminal.dismissed.connect(_explore)
	terminal.travel.connect(_travel)
	terminal.locate.connect(residence.focus_at)
	terminal.start_task.connect(_begin_task)
	terminal.arrange_item.connect(_arrange)
	terminal.furniture_changed.connect(_refresh)
	terminal.notice.connect(_notice)
	terminal.view_room.connect(_view_room)
	_history = _room_progress()
	_refresh()

func _room_progress() -> Array:
	var wrist = game.wrist_terminal
	return [wrist.records + int(wrist.star_chart), game.orbit_cleanup.total, game.garden_market.data.placed]

func room_changed() -> void:
	if not _error.is_empty(): return
	_refresh()
	_history = _room_progress()

func _native_rewards() -> void:
	# Prior progress and budget spending stay in the release saves. Only new
	# activities can award resident credits, using the same limits as a quick task.
	var now := _room_progress()
	var who: int = game.world
	var gained: bool = now[who] != _history[who] and (now[who] != "" if who == 2 else now[who] > _history[who])
	_history = now
	if gained and ledger.task_wait() == 0:
		_reward(who)

func _view_room() -> void:
	_travel(ledger.active)
	for piece in ledger.items:
		if piece.owner == ledger.active and piece.spot >= 0:
			residence.focus_at(piece.spot)
			return
	_notice("从「我的收藏」选择一件作品，摆进房间")

func _fit() -> void:
	var scale_factor := minf(overlay.size.x / 1100.0, overlay.size.y / 620.0)
	_frame.scale = Vector2.ONE * scale_factor
	_frame.position = (overlay.size - _frame.size * scale_factor) / 2.0

func _build_hud() -> void:
	_hud = overlay.pane(_frame, 336, 66, 408, 37, Color("081d2feb"), 17)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint = overlay.label(_hud, "", 9, 0, 390, 37, 15, Overlay.MINT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_hud.hide()
	_toast_panel = overlay.pane(_frame, 154, 6, 772, 39, Overlay.INK, 22, Overlay.MINT)
	_toast_panel.z_index = 9
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast = overlay.label(_toast_panel, "", 13, 1, 746, 36, 16, Overlay.MINT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_toast_panel.hide()

func _notice(text: String) -> void:
	_toast.text = text
	_toast_timer = 3.5
	_toast_panel.show()

func _refresh() -> void:
	if play: play.reset_animation()
	residence.refresh(ledger.items)
	if play: play.refresh()

func _travel(who: int) -> void:
	_explore()
	residence.setup(who, factory)
	_refresh()

func _lock() -> void:
	if _locked: return
	if play:
		play.hide_play()
		play.reset_animation()
	_locked = true
	_previous_mouse = Input.mouse_mode
	game.room_selector.down = false
	game.player.velocity = Vector3.ZERO
	for current: CanvasLayer in game.find_children("*", "CanvasLayer", true, false):
		if current != _layer and current.visible:
			_hidden.append(current)
			current.hide()
	get_tree().paused = true
	_hud.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _explore() -> void:
	terminal.hide()
	if not _locked: return
	for current in _hidden:
		if is_instance_valid(current): current.show()
	_hidden.clear()
	_locked = false
	get_tree().paused = false
	Input.mouse_mode = _previous_mouse

func _exit_tree() -> void:
	if _locked: _explore()

func _can_open() -> bool:
	return not (get_tree().paused or game.room_selector.visible or game.room_selector.down
		or game.replay_view or game.seated or game.resting or game.orbit_cleanup.active
		or (game.world == 0 and game.abyss_update.menu_open()))

func open_studio() -> void:
	if not _error.is_empty():
		_notice(_error)
		return
	if not _can_open():
		game.info("退出当前操作后，按 O 打开造物与邻里")
		return
	_open(Terminal.Page.CREATE)

func _open(page: int, id := -1) -> void:
	_lock()
	if id > 0: terminal.inspect_item(id)
	else: terminal.open(page)

func _update_hud() -> void:
	_hud.hide()
	if not _can_open() or play.hud.minimal: return
	var target := residence.aimed_item()
	if target > 0: return
	elif residence.near_desk(): _hint.text = "O  打开造物工作室与交易所"
	elif residence.near_door(): _hint.text = "K  从这里拜访邻居"
	elif game.expanded_help:
		_hint.text = "左键 触碰    ·    按住清扫    ·    I 寻找目标    ·    Y 近看"
	else: return
	_hud.show()

func _process(delta: float) -> void:
	if _toast_timer > 0:
		_toast_panel.position.y = -_frame.position.y / _frame.scale.y + 2.0 if terminal.visible and _frame.scale.y > 0.0 else 6.0
		_toast_timer -= delta
		if _toast_timer <= 0: _toast_panel.hide()
	if not _error.is_empty(): return
	if get_tree().paused and not _locked:
		play.hide_play()
		_hud.hide()
		return
	if not _locked:
		_native_rewards()
		_update_hud()
	if _locked and not play.hud.closeup and not activity: return
	_elapsed[ledger.active] += delta
	_seconds[ledger.active] += delta
	if _seconds[ledger.active] >= 60.0:
		_seconds[ledger.active] -= 60.0
		var before: int = ledger.profiles[ledger.active].coins
		var error := ledger.tick_minute()
		if not error.is_empty(): _notice(error)
		else:
			terminal.minute_changed()
			if ledger.profiles[ledger.active].coins > before: play.hud.say("居住满 15 分钟   +10 金币   +5 成长",true)
	if not activity: play.tick(delta,_elapsed[ledger.active],_seconds[ledger.active])

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed: return
	var key: Key = event.keycode
	if not _draft.is_empty():
		if not event.echo or key in [KEY_LEFT, KEY_RIGHT, KEY_DOWN, KEY_UP, KEY_Q, KEY_E]:
			_adjust_key(key)
	elif event.echo: return
	elif activity:
		if key == KEY_ESCAPE: _end_task(false)
	elif terminal.visible:
		if key == KEY_ESCAPE:
			terminal.back()
		elif key == KEY_O and not get_viewport().gui_get_focus_owner() is LineEdit:
			terminal.back()
		else: return
	elif not _can_open(): return
	elif key == KEY_O: open_studio()
	elif not _error.is_empty(): return
	elif key == KEY_HOME: _travel(ledger.active)
	elif key == KEY_K:
		var target := residence.aimed_item()
		if target > 0: _open(Terminal.Page.COLLECTION, target)
		elif residence.near_desk(): _open(Terminal.Page.CREATE)
		else: _open(Terminal.Page.NEIGHBORS)
	else: return
	get_viewport().set_input_as_handled()

func _reward(room := -1) -> void:
	var error := ledger.earn(Ledger.TASKS[ledger.active]) if room == -1 else ledger.earn_activity(room)
	_notice("任务完成   +15 金币   +10 成长" if error.is_empty() else error)

func _begin_task() -> void:
	if residence.who != ledger.active: _travel(ledger.active)
	var wait := ledger.task_wait()
	if wait != 0:
		_notice("今天的任务奖励已领完" if wait < 0 else "再过 %d 秒可以继续领取奖励" % wait)
		return
	_lock()
	terminal.hide()
	residence.go_to_task()
	_toast_panel.hide()
	activity = Activity.new()
	overlay.put(_frame, activity, 0, 0, 1080, 600)
	activity.completed.connect(_end_task.bind(true))
	activity.cancelled.connect(_end_task.bind(false))
	activity.setup(ledger.active)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _end_task(success: bool) -> void:
	if not activity: return
	activity.queue_free()
	activity = null
	if success: _reward()
	_explore()

func _arrange(id: int, spot: int) -> void:
	var piece := ledger.find_item(id)
	if piece.is_empty() or piece.owner != ledger.active: return
	if residence.who != ledger.active: _travel(ledger.active)
	_lock()
	_draft = piece.duplicate()
	if _draft.spot != spot:
		_draft.dx = 0
		_draft.dz = 0
	_draft.spot = spot
	terminal.hide()
	_hud.hide()
	_adjust = overlay.pane(_frame, 83, 475, 914, 118, Overlay.INK, 16, Overlay.LINE)
	_position_text = overlay.label(_adjust, "", 22, 8, 865, 39, 16, Overlay.TEXT, true)
	var shortcuts := ["←", "→", "↑", "↓", "Q 左转", "E 右转", "Esc 取消", "确认摆放"]
	var hotkeys := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_Q, KEY_E, KEY_ESCAPE, KEY_ENTER]
	var x := 21
	for i in shortcuts.size():
		var width := [62,62,62,62,105,105,135,188][i] as int
		overlay.button(_adjust, shortcuts[i], x, 56, width, 44, _adjust_key.bind(hotkeys[i]), i == 7)
		x += width + 11
	_preview_arrangement()
	residence.focus_at(spot)

func _preview_arrangement() -> void:
	var scene_items := []
	for piece in ledger.items:
		if piece.id != _draft.id and not (piece.owner == ledger.active and piece.spot == _draft.spot):
			scene_items.append(piece)
	scene_items.append(_draft)
	residence.refresh(scene_items)
	_position_text.text = "%s    /    %s       方位 %d°       X %d cm     Z %d cm" % [
		_draft.title, residence.spot_names()[_draft.spot], _draft.angle, _draft.dx, _draft.dz]

func _adjust_key(key: Key) -> void:
	if _draft.is_empty(): return
	var limit := residence.placement_limits(_draft.spot)
	match key:
		KEY_Q: _draft.angle = posmod(_draft.angle - 15, 360)
		KEY_E: _draft.angle = posmod(_draft.angle + 15, 360)
		KEY_LEFT: _draft.dx = maxi(-limit.x, _draft.dx - 1)
		KEY_RIGHT: _draft.dx = mini(limit.x, _draft.dx + 1)
		KEY_DOWN: _draft.dz = mini(limit.y, _draft.dz + 1)
		KEY_UP: _draft.dz = maxi(-limit.y, _draft.dz - 1)
		KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER:
			var id: int = _draft.id
			if key != KEY_ESCAPE:
				var error := ledger.place(id, _draft.spot, _draft.angle, _draft.dx, _draft.dz)
				if not error.is_empty():
					_notice(error)
					return
			_adjust.queue_free()
			_draft.clear()
			_refresh()
			if key == KEY_ESCAPE: _open(Terminal.Page.COLLECTION, id)
			else:
				_explore()
				_notice("摆放已保存   ·   对准摆件按 K 查看或出售")
			return
		_: return
	_preview_arrangement()
