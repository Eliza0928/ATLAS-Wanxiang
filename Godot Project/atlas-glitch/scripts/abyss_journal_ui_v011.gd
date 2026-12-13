extends Control
## The field notes and the research desk share the same local journal state.
signal exchange_requested(i: int)
signal visit_requested
signal dismissed

const PAGE_SIZE := Vector2(926, 502)
const NAMES := ["鹦嘴鱼", "黄吊鱼", "狮子鱼"]
const NOTES := [
	"靠近玻璃时，它偏了偏头。上下两排牙齿紧密排列，弯出一道像鸟喙的轮廓。",
	"它侧身转向，背鳍和臀鳍同时展开。明黄色的轮廓在蓝色水层里一闪，又薄了下去。",
	"它停在水流里，条纹胸鳍徐徐张开，像两把打开的扇子。隔着玻璃也看得清鳍条。",
]
const SOURCES := ["左侧珊瑚", "水母灯", "右侧投喂器"]
const ITEMS := ["贝壳夜灯", "水母标本瓶"]
const PAPER := Color("#f4edda")
const INK := Color("#203c40")
const SUB := Color("#48625d")
const EDGE := Color("#beaf89")
const TEAL := Color("#18645e")
const GOLD := Color("#f5cb82")
const PAPER_LINE := Color("#cbbd9e")
const WATER := Color("#0b292fef")
const LIGHT := Color("#e2f5ef")

var _font := SystemFont.new()
var _heading := SystemFont.new()
var _veil: ColorRect
var _desk: Panel
var _tabs: Array[Button] = []
var _exchange: Array[Button] = []
var _plate: Control
var _species_name: Label
var _date: Label
var _notes: Label
var _folio: Label
var _balance: Label
var _visit: Button
var _progress_label: Label
var _field: Panel
signal field_feedback(value: String)
var shared_hud := false
var _hint: Label
var _toast: Panel
var _toast_label: Label
var _toast_tween: Tween
var _page := 0
var _record_mask := 0
var _dates: Array = []
var _aim := -1.0
var _unit := 1.0


func setup() -> void:
	if is_instance_valid(_desk): return
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_font.font_names = PackedStringArray(["Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC"])
	_heading.font_names = PackedStringArray(["SimSun", "Songti SC", "Noto Serif CJK SC", "Microsoft YaHei UI"])
	_heading.font_weight = 650
	_field = _panel(self, Rect2(0, 0, 490, 42), WATER, Color("#7ab7a9ba"), 12)
	_hint = _label(_field, Rect2(12, 2, 466, 37), "", 16, LIGHT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field.hide()
	_veil = ColorRect.new()
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_veil.color = Color("#081b23b8")
	_veil.mouse_filter = MOUSE_FILTER_STOP
	_veil.gui_input.connect(_on_backdrop)
	_desk = _panel(_veil, Rect2(Vector2.ZERO, PAGE_SIZE), PAPER, Color("#a18c69"), 12)
	_desk.mouse_filter = MOUSE_FILTER_STOP
	_desk.name = "Desk"
	_panel(_desk, Rect2(12, 12, PAGE_SIZE.x - 24, PAGE_SIZE.y - 24), Color.TRANSPARENT, PAPER_LINE, 7)
	_panel(_desk, Rect2(568, 25, 1, 451), EDGE, Color.TRANSPARENT, 0)
	_label(_desk, Rect2(35, 27, 370, 34), "深海观察手记", 32, INK, true)
	_folio = _label(_desk, Rect2(384, 32, 150, 28), "", 16, SUB)
	_folio.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in NAMES.size():
		var tab := _button(_desk, Rect2(36 + i * 168, 84, 158, 36), NAMES[i])
		tab.name = "Page%d" % (i + 1)
		tab.pressed.connect(_select_page.bind(i))
		_tabs.append(tab)
	_plate = Control.new()
	_put(_desk, _plate, Rect2(40, 141, 202, 165))
	_plate.draw.connect(_draw_plate)
	_species_name = _label(_desk, Rect2(254, 170, 278, 50), "", 36, INK, true)
	_date = _label(_desk, Rect2(256, 229, 280, 46), "", 16, SUB)
	_panel(_desk, Rect2(36, 325, 500, 1), PAPER_LINE, Color.TRANSPARENT, 0)
	_notes = _label(_desk, Rect2(37, 344, 500, 96), "", 20, INK)
	_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notes.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_progress_label = _label(_desk, Rect2(37, 448, 492, 26), "", 15, SUB)
	_label(_desk, Rect2(596, 29, 230, 36), "研究桌", 27, INK, true)
	var close_button := _button(_desk, Rect2(839, 30, 54, 33), "关闭")
	close_button.name = "Close"
	close_button.pressed.connect(func(): dismissed.emit())
	_balance = _label(_desk, Rect2(598, 84, 286, 35), "", 23, TEAL, true)
	_panel(_desk, Rect2(598, 133, 290, 1), PAPER_LINE, Color.TRANSPARENT, 0)
	for i in ITEMS.size():
		_label(_desk, Rect2(598, 154 + 71 * i, 140, 44), ITEMS[i], 19, INK)
		var button := _button(_desk, Rect2(739, 155 + 71 * i, 149, 42), "")
		button.name = "Exchange%d" % i
		button.pressed.connect(func(): exchange_requested.emit(i))
		_exchange.append(button)
	_panel(_desk, Rect2(598, 305, 290, 1), PAPER_LINE, Color.TRANSPARENT, 0)
	_visit = _button(_desk, Rect2(598, 332, 290, 46), "")
	_visit.name = "Visit"
	_visit.pressed.connect(func(): visit_requested.emit())
	_veil.hide()
	_toast = _panel(self, Rect2(0, 0, 514, 51), WATER, GOLD, 14)
	_toast_label = _label(_toast, Rect2(8, 2, 498, 47), "", 19, GOLD, true)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.hide()
	resized.connect(_layout)
	_layout()


func _put(parent: Control, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size
	child.mouse_filter = MOUSE_FILTER_IGNORE


func _style(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1 if edge.a > 0.0 else 0)
	style.set_corner_radius_all(radius)
	return style


func _panel(parent: Control, rect: Rect2, color: Color, edge: Color, radius: int) -> Panel:
	var panel := Panel.new()
	_put(parent, panel, rect)
	panel.add_theme_stylebox_override("panel", _style(color, edge, radius))
	return panel


func _label(parent: Control, rect: Rect2, value: String, points: int, color: Color, heading := false) -> Label:
	var label := Label.new()
	_put(parent, label, rect)
	label.add_theme_font_override("font", _heading if heading else _font)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = value
	return label


func _button(parent: Control, rect: Rect2, title: String) -> Button:
	var button := Button.new()
	_put(parent, button, rect)
	button.text = title
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_stylebox_override("normal", _style(Color("#e9e4d2"), EDGE, 6))
	button.add_theme_stylebox_override("hover", _style(Color("#d1e6d8"), TEAL, 6))
	button.add_theme_stylebox_override("pressed", _style(Color("#c6ddcf"), TEAL, 6))
	button.add_theme_stylebox_override("disabled", _style(Color("#e8e3d3"), PAPER_LINE, 6))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, INK)
	button.add_theme_color_override("font_disabled_color", Color("#67726a"))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.mouse_filter = MOUSE_FILTER_STOP
	return button


func _layout() -> void:
	if not is_instance_valid(_toast): return
	_unit = minf(1.22, minf(size.x / (PAGE_SIZE.x + 54.0), size.y / (PAGE_SIZE.y + 80.0)))
	_desk.scale = Vector2.ONE * _unit
	_desk.position = ((size - PAGE_SIZE * _unit) * 0.5).round()
	_field.scale = Vector2.ONE * _unit
	_field.position = Vector2((size.x - _field.size.x * _unit) * 0.5, size.y * 0.64).round()
	_toast.scale = Vector2.ONE * _unit
	var toast_y := maxf(2.0, _desk.position.y - _toast.size.y * _unit - 5.0) if is_desk_open() else size.y * 0.16
	_toast.position = Vector2((size.x - _toast.size.x * _unit) * 0.5, toast_y).round()
	queue_redraw()


func show_desk(state) -> void:
	setup()
	_record_mask = int(state.records)
	_dates = Array(state.dates).duplicate()
	_folio.text = "已记录  %d / 3" % int((_record_mask & 1) + ((_record_mask >> 1) & 1) + ((_record_mask >> 2) & 1))
	_balance.text = "金币   %d" % int(state.coins)
	for i in ITEMS.size():
		var owned: bool = (int(state.owned) & (1 << i)) != 0
		var placed: bool = int(state.placed) == i
		_exchange[i].text = ("已摆在桌上" if placed else "摆上研究桌") if owned else "兑换 · 3 金币"
		_exchange[i].disabled = placed or (not owned and int(state.coins) < 3)
	_visit.disabled = bool(state.visit_seen) or not bool(state.can_visit())
	_visit.text = "已记下这次来访" if state.visit_seen else ("去窗边看稀客" if state.can_visit() else "记满三页后，去窗边看稀客")
	_select_page(_page)
	_veil.show()
	_field.hide()
	_layout()


func _select_page(index: int) -> void:
	_page = clampi(index, 0, 2)
	var recorded := (_record_mask & (1 << _page)) != 0
	for i in _tabs.size():
		var selected := _page == i
		_tabs[i].add_theme_stylebox_override("normal", _style(Color("#c6ded1") if selected else Color("#eee8d8"), TEAL if selected else EDGE, 6))
	_species_name.text = NAMES[_page]
	var date_text := str(_dates[_page]) if _page < _dates.size() else ""
	_date.text = ("记录于  " + date_text) if recorded else "等待窗前观察"
	_notes.text = NOTES[_page] if recorded else ("先到%s旁按 F 召回%s，再到景观窗前按 F，观察它游近时的样子。" % [SOURCES[_page], NAMES[_page]])
	_progress_label.text = "首次记录可领取金币"
	if recorded: _progress_label.text = "已存入手记"
	_plate.queue_redraw()


func hide_desk() -> void:
	if not is_instance_valid(_veil): return
	_veil.hide()
	_layout()


func is_desk_open() -> bool:
	return is_instance_valid(_veil) and _veil.visible


func set_field(value: String, progress: float = -1.0) -> void:
	if not is_instance_valid(_field): return
	var next_aim := clampf(progress, 0.0, 1.0) if progress >= 0.0 and not value.is_empty() else -1.0
	if _aim != next_aim:
		_aim = next_aim
		queue_redraw()
	if _hint.text != value: _hint.text = value
	_field.visible = not shared_hud and not value.is_empty() and not is_desk_open()


func feedback(value: String) -> void:
	if shared_hud and not is_desk_open():
		if not value.is_empty(): field_feedback.emit(value)
		return
	if not is_instance_valid(_toast): return
	if is_instance_valid(_toast_tween): _toast_tween.kill()
	if value.is_empty():
		_toast.hide()
		return
	_toast_label.text = value
	_toast.show()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.3)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(_toast.hide)


func _on_backdrop(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_veil.accept_event()
		dismissed.emit()


func _input(event: InputEvent) -> void:
	if not is_desk_open() or not event is InputEventKey: return
	if event.keycode in [KEY_TAB, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]: return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo: return
	match event.keycode:
		KEY_ESCAPE, KEY_V: dismissed.emit()
		KEY_LEFT: _select_page((_page + 2) % 3)
		KEY_RIGHT: _select_page((_page + 1) % 3)


func _draw() -> void:
	if _aim < 0.0 or is_desk_open(): return
	var mid := size * 0.5
	var half := Vector2(116, 65) * _unit
	var line := Color("#b7f1d9e8")
	for corner_x in [-1, 1]:
		for corner_y in [-1, 1]:
			var corner := mid + Vector2(corner_x * half.x, corner_y * half.y)
			draw_polyline(PackedVector2Array([corner + Vector2(-corner_x * 18.0 * _unit, 0), corner,
					corner + Vector2(0, -corner_y * 15.0 * _unit)]), line, 2.0 * _unit, true)
	var start := mid + Vector2(-half.x, half.y + 9.0 * _unit)
	draw_line(start, start + Vector2(half.x * 2.0, 0), Color("#253c40de"), 3.0 * _unit, true)
	if _aim > 0.0:
		draw_line(start, start + Vector2(half.x * 2.0 * _aim, 0), GOLD, 3.0 * _unit, true)


func _draw_plate() -> void:
	var recorded := (_record_mask & (1 << _page)) != 0
	var pigments: Array[Color] = [Color("#429080"), Color("#af8739"), Color("#935c46")]
	var papers: Array[Color] = [Color("#b8d5bd"), Color("#edd082"), Color("#eac8a2")]
	var ink := pigments[_page] if recorded else Color("#85958d")
	var wash := papers[_page] if recorded else Color("#d9d9c9")
	var origin := Vector2(95, 83)
	_plate.draw_circle(origin, 72.0, Color("#e8e5d0"), true, -1, true)
	_plate.draw_arc(origin, 71.0, -2.33, 2.52, 96, PAPER_LINE, 1.0, true)
	_plate.draw_arc(origin, 62.0, 1.98, 4.02, 60, Color("#c8cbb5"), 1.0, true)
	var body: PackedVector2Array
	match _page:
		0: body = PackedVector2Array([Vector2(32,84),Vector2(39,71),Vector2(63,58),Vector2(98,54),Vector2(125,65),Vector2(139,79),Vector2(140,90),Vector2(115,106),Vector2(79,113),Vector2(53,105),Vector2(38,95),Vector2(32,96)])
		1: body = PackedVector2Array([Vector2(31,87),Vector2(46,76),Vector2(55,53),Vector2(81,34),Vector2(111,35),Vector2(110,44),Vector2(128,61),Vector2(139,87),Vector2(126,100),Vector2(106,131),Vector2(96,125),Vector2(69,116),Vector2(48,98),Vector2(31,92)])
		_: body = PackedVector2Array([Vector2(32,85),Vector2(54,63),Vector2(82,55),Vector2(114,65),Vector2(138,83),Vector2(128,98),Vector2(94,103),Vector2(63,100),Vector2(42,93)])
	if _page == 2:
		_ink_shape(PackedVector2Array([Vector2(53,66),Vector2(56,32),Vector2(64,51),Vector2(73,26),Vector2(78,48),Vector2(90,29),Vector2(94,49),Vector2(108,35),Vector2(111,55),Vector2(124,48),Vector2(120,73)]), wash.lightened(.12), ink)
	elif _page == 0:
		_ink_shape(PackedVector2Array([Vector2(63,59),Vector2(79,47),Vector2(105,46),Vector2(126,59),Vector2(132,70)]), wash.darkened(.10), ink)
	var tail := PackedVector2Array([Vector2(130,81), Vector2(165,61), Vector2(161,82),Vector2(166,104), Vector2(132,91)])
	_ink_shape(tail, wash.lightened(.07), ink)
	_ink_shape(body, wash, ink)
	for i in 5:
		var tip := Vector2(159.0 + absf(i - 2.0), 69.0 + i * 7)
		_plate.draw_line(Vector2(139,85),tip,Color(ink,.68),.85,true)
	if _page == 2:
		for i in 5:
			var slope := float(i)
			var x := 53.0 + i * 14.0
			var top := 66.0 - sin(slope * .7) * 7.0
			var end_y := 96.0 + sin(slope * .7) * 3.0
			_ink_shape(PackedVector2Array([Vector2(x,top),Vector2(x+5,top-2),Vector2(x+1,80),Vector2(x+8,end_y),Vector2(x+4,end_y-1),Vector2(x-4,81)]),ink.lightened(.25),ink)
		var fan := PackedVector2Array([Vector2(68,83),Vector2(82,90),Vector2(115,98),Vector2(119,108),Vector2(115,116),Vector2(108,122),Vector2(98,126),Vector2(89,124),Vector2(82,120)])
		_ink_shape(fan, wash.lightened(.22), ink)
		for i in range(3,8):
			_plate.draw_line(Vector2(70,85), fan[i], ink, 1.45, true)
			_plate.draw_circle(fan[i].lerp(Vector2(70,85),.13), 1.75, ink, true, -1, true)
	_plate.draw_arc(Vector2(47,77), 17.0, -.75, 1.22, 21, ink, 1.4, true)
	_plate.draw_circle(Vector2(48,77), 3.1, ink, true, -1, true)
	_plate.draw_circle(Vector2(47.3,76.2), 1.0, PAPER, true, -1, true)
	if _page != 2:
		var fin := PackedVector2Array([Vector2(68,85), Vector2(97,83), Vector2(80,96), Vector2(68,85)])
		_plate.draw_polyline(fin, ink, 1.4, true)
		for i in 5:
			_plate.draw_arc(Vector2(79 + i * 8,73 + i % 2 * 2), 4.3, -.45, 1.25, 11, ink, 1.0, true)


func _ink_shape(points: PackedVector2Array, wash: Color, stroke: Color) -> void:
	_plate.draw_colored_polygon(points, wash)
	var outline := points.duplicate()
	outline.append(points[0])
	_plate.draw_polyline(outline, stroke, 1.4, true)
