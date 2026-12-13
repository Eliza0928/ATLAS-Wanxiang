extends Control
## The growth controller owns progress, mouse capture and the summoned 3D fish.
signal summon(site: int)
signal dismissed

const SPECIES := ["鹦嘴鱼", "黄吊鱼", "狮子鱼"]
const SITES := ["鹿角珊瑚", "水母灯", "投喂器"]
const LANDMARKS := ["左侧的鹿角珊瑚", "中央的水母灯", "右侧的投喂器"]
const AQUA := Color("#84f1df")
const GOLD := Color("#ffda94")
const PEARL := Color("#f2fbff")
const MIST := Color("#a9c9da")
const INK := Color("#06192ef2")
const BOOK_SIZE := Vector2(492, 598)
const CARD_SIZE := Vector2(386, 146)

var book: Panel
var rows: Array[Button] = []
var _icons: Array[Control] = []
var _actions: Array[Label] = []
var _hints: Array[Label] = []
var _names: Array[Label] = []
var _counter: Label
var _caption: Label
var _card: Panel
var _portrait: Control
var _source: Label
var _species: Label
var _bonus: Label
var _steps: Array[Panel] = []
var _count: Label
var _face := SystemFont.new()
var _bold := SystemFont.new()
var _mask := 0
var _demo := false
var _site := -1
var _age := 0.0
var _duration := 0.0
var _fresh := false
var _ring := Vector2.ZERO
var _ring_visible := false
var _card_side := 0.0
var _unit := 1.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_face.font_names = PackedStringArray(["Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC"])
	_bold.font_names = _face.font_names
	_bold.font_weight = 650
	_build_card()
	_build_book()
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	# canvas_items / expand normally gives us at least 1920 x 1080 logical pixels.
	_unit = minf(1.0, minf(size.x / 900.0, size.y / 900.0))
	book.scale = Vector2.ONE * _unit
	book.position = Vector2(size.x - (BOOK_SIZE.x + 40) * _unit, (size.y - BOOK_SIZE.y * _unit) * .5).round()


func _style(fill: Color, line: Color, radius: int, shadow := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.set_border_width_all(1 if line.a > 0 else 0)
	box.set_corner_radius_all(radius)
	if shadow > 0:
		box.shadow_size = shadow
		box.shadow_color = Color("#00102765")
		box.shadow_offset = Vector2(0, 7)
	return box


func _place(parent: Control, node: Control, rect: Rect2) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = MOUSE_FILTER_IGNORE


func _panel(parent: Control, rect: Rect2, style: StyleBoxFlat) -> Panel:
	var node := Panel.new()
	_place(parent, node, rect)
	node.add_theme_stylebox_override("panel", style)
	return node


func _label(parent: Control, rect: Rect2, value: String, pts: int, tint: Color, strong := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var node := Label.new()
	_place(parent, node, rect)
	node.add_theme_font_override("font", _bold if strong else _face)
	node.add_theme_font_size_override("font_size", pts)
	node.add_theme_color_override("font_color", tint)
	node.horizontal_alignment = align
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.text = value
	return node


func _button(parent: Control, rect: Rect2, radius: int) -> Button:
	var node := Button.new()
	_place(parent, node, rect)
	node.focus_mode = FOCUS_NONE
	node.mouse_filter = MOUSE_FILTER_STOP
	node.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	node.add_theme_stylebox_override("normal", _style(Color("#123649ec"), Color("#509397ac"), radius))
	node.add_theme_stylebox_override("hover", _style(Color("#194d5d"), AQUA, radius))
	node.add_theme_stylebox_override("pressed", _style(Color("#226272"), PEARL, radius))
	node.add_theme_stylebox_override("disabled", _style(Color("#10263bd9"), Color("#305069a0"), radius))
	return node


func _badge(parent: Control, rect: Rect2, index: int) -> Control:
	var node := Control.new()
	_place(parent, node, rect)
	node.draw.connect(_draw_badge.bind(node, index))
	return node


func _build_card() -> void:
	_card = _panel(self, Rect2(Vector2.ZERO, CARD_SIZE), _style(INK, Color("#8fe8dcac"), 23, 16))
	_card.name = "Discovery"
	_portrait = _badge(_card, Rect2(12, 9, 104, 104), -1)
	_source = _label(_card, Rect2(126, 14, 248, 27), "", 16, AQUA)
	_species = _label(_card, Rect2(125, 44, 116, 45), "", 31, PEARL, true)
	_bonus = _label(_card, Rect2(230, 51, 133, 36), "", 19, GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 3:
		_steps.append(_panel(_card, Rect2(24 + 36 * i, 117, 30, 6), _style(AQUA, Color.TRANSPARENT, 3)))
	_count = _label(_card, Rect2(135, 105, 116, 29), "", 16, MIST)
	_label(_card, Rect2(259, 105, 104, 29), "B   查看图鉴", 16, MIST, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_card.hide()


func _build_book() -> void:
	book = _panel(self, Rect2(Vector2.ZERO, BOOK_SIZE), _style(INK, Color("#82cfda8a"), 25, 20))
	book.name = "FishBook"
	book.mouse_filter = MOUSE_FILTER_STOP
	_label(book, Rect2(31, 21, 350, 30), "ATLAS     /     深海花园", 16, AQUA, true)
	var cancel := _button(book, Rect2(422, 22, 42, 42), 21)
	_label(cancel, Rect2(0, -2, 42, 42), "×", 27, PEARL, false, HORIZONTAL_ALIGNMENT_CENTER)
	cancel.pressed.connect(func(): dismissed.emit())
	_label(book, Rect2(29, 56, 232, 50), "鱼类图鉴", 34, PEARL, true)
	_counter = _label(book, Rect2(237, 65, 225, 37), "", 19, GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_caption = _label(book, Rect2(31, 111, 435, 32), "", 17, MIST)
	for i in 3:
		var row := _button(book, Rect2(24, 161 + 117 * i, 444, 106), 16)
		row.name = "Species%d" % (i + 1)
		row.pressed.connect(_request.bind(i))
		rows.append(row)
		_icons.append(_badge(row, Rect2(7, 4, 98, 98), i))
		_names.append(_label(row, Rect2(119, 16, 185, 39), SPECIES[i], 25, PEARL, true))
		_hints.append(_label(row, Rect2(120, 57, 201, 32), "", 16, MIST))
		_actions.append(_label(row, Rect2(307, 31, 114, 43), "", 18, AQUA, true, HORIZONTAL_ALIGNMENT_RIGHT))
	_panel(book, Rect2(30, 526, 432, 1), _style(Color("#46708680"), Color.TRANSPARENT, 0))
	_label(book, Rect2(30, 542, 308, 32), "鱼类模型  vinish.dev   ·   CC BY 4.0", 15, MIST)
	_label(book, Rect2(336, 542, 126, 32), "B / Esc  关闭", 15, MIST, false, HORIZONTAL_ALIGNMENT_RIGHT)
	book.hide()


func _found(mask: int) -> int:
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1)


func open_book(mask: int, demo: bool) -> void:
	_clear_card()
	_mask = mask
	_demo = demo
	_counter.text = "演示预览" if demo else "已收录    %d / 3" % _found(mask)
	_caption.text = "选择任意一种鱼预览，日常收藏保持不变。" if demo else (
		"点击鱼名或按数字键，召唤它游到窗前。" if mask == 7 else "靠近下方地点，按 F 观察。首次可加速 5 分钟。")
	for i in 3:
		var owned := (mask & (1 << i)) != 0
		var allowed := owned or demo
		rows[i].disabled = not allowed
		rows[i].mouse_default_cursor_shape = CURSOR_POINTING_HAND if allowed else CURSOR_ARROW
		_icons[i].modulate = Color.WHITE if allowed else Color("#aac0cf8a")
		_names[i].add_theme_color_override("font_color", PEARL if allowed else MIST)
		_hints[i].text = LANDMARKS[i] if allowed else "观察" + LANDMARKS[i]
		_actions[i].text = ("%d   %s" % [i + 1, "预览" if demo else "召唤"]) if allowed else "待发现"
		_actions[i].add_theme_color_override("font_color", AQUA if allowed else MIST)
	book.show()


func close_book() -> void:
	book.hide()


func _request(index: int) -> void:
	if book.visible and (_demo or (_mask & (1 << index)) != 0):
		summon.emit(index)


func _unhandled_input(event: InputEvent) -> void:
	if not book.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_B, KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			dismissed.emit()
		KEY_1, KEY_2, KEY_3:
			get_viewport().set_input_as_handled()
			_request(event.keycode - KEY_1)


func show_catch(site: int, fresh: bool, seconds_added: int, mask: int) -> void:
	if site < 0 or site >= SPECIES.size():
		return
	_site = site
	_age = 0.0
	_card_side = 0.0
	_ring_visible = false
	_duration = 3.65 if fresh else 2.45
	_fresh = fresh
	_portrait.queue_redraw()
	_species.text = SPECIES[site]
	_source.text = ("新收录" if fresh else ("演示预览" if _demo else "再次相遇")) + "    /    " + SITES[site]
	_bonus.text = "游向窗前"
	if fresh and not _demo:
		if seconds_added >= 60:
			var remainder := seconds_added % 60
			_bonus.text = "+%d 分钟" % floori(seconds_added / 60.0) if remainder == 0 else "+%d 分 %d 秒" % [floori(seconds_added / 60.0), remainder]
		elif seconds_added > 0:
			_bonus.text = "+%d 秒" % seconds_added
		else:
			_bonus.text = "已满级"
	_count.text = "图鉴  %02d / 03" % (site + 1) if _demo else "已收录  %d / 3" % _found(mask)
	for i in 3:
		var lit := i == site if _demo else (mask & (1 << i)) != 0
		var tint := AQUA if lit else Color("#345063")
		if fresh and i == site:
			tint = GOLD
		_steps[i].add_theme_stylebox_override("panel", _style(tint, Color.TRANSPARENT, 3))
	_card.modulate.a = 0.0
	_card.show()


func _clear_card() -> void:
	_site = -1
	_ring_visible = false
	_card.hide()
	queue_redraw()


func advance(delta: float, camera: Camera3D, points: Array, mask: int, demo: bool) -> void:
	if book.visible and (_mask != mask or _demo != demo):
		open_book(mask, demo)
	elif _site >= 0 and _demo != demo:
		_clear_card()
	_mask = mask
	_demo = demo
	if _site < 0:
		return
	_age += delta
	if _age >= _duration or book.visible:
		_clear_card()
		return
	_ring_visible = false
	if is_instance_valid(camera) and _site < points.size():
		var point: Vector3 = points[_site]
		if not camera.is_position_behind(point):
			_ring = camera.unproject_position(point)
			_ring_visible = Rect2(Vector2.ZERO, size).has_point(_ring)
	var arrive := 1.0 - pow(1.0 - clampf(_age / .36, 0., 1.), 3.)
	var unit := _unit * lerpf(.94, 1., arrive)
	var extent := CARD_SIZE * unit
	var center := Vector2(size.x * .5, size.y - 200 * _unit - extent.y * .5)
	if _ring_visible:
		# Keep the same side while aiming across the reticle, until space runs out.
		var margin := minf((CARD_SIZE.x + 128.) * _unit, size.x * .46)
		if _card_side == 0.0:
			_card_side = -1.0 if _ring.x < size.x * .5 else 1.0
		if _ring.x < margin:
			_card_side = 1.0
		elif _ring.x > size.x - margin:
			_card_side = -1.0
		center = _ring + Vector2(_card_side * (extent.x * .5 + 100 * _unit), -78 * _unit)
		center.y = clampf(center.y, 208 * _unit + extent.y * .5, size.y - 182 * _unit - extent.y * .5)
		center.x = clampf(center.x, 32 * _unit + extent.x * .5, size.x - 32 * _unit - extent.x * .5)
	_card.scale = Vector2.ONE * unit
	_card.position = (center - extent * .5 + Vector2.DOWN * (1. - arrive) * 25. * _unit).round()
	_card.modulate.a = smoothstep(0., .19, _age) * smoothstep(0., .42, _duration - _age)
	queue_redraw()


func _draw() -> void:
	if not _ring_visible or _site < 0:
		return
	var alpha := _card.modulate.a
	var bloom := smoothstep(0., .64, _age)
	var r := (34. + 20. * bloom + 3. * sin(_age * 4.)) * _unit
	var color := GOLD if _fresh else AQUA
	# Concentric alpha falls off toward both sides of the bright rim.
	for j in 4:
		draw_arc(_ring, r, 0., TAU, 96, Color(AQUA, .046 * alpha), (23. - j * 5.) * _unit, true)
	draw_arc(_ring, r, 0., TAU, 96, Color(AQUA, .78 * alpha), 1.55 * _unit, true)
	var ripple := fmod(_age, 1.45) / 1.45
	draw_arc(_ring, r + ripple * 36. * _unit, 0., TAU, 96, Color(AQUA, .52 * alpha * (1. - ripple)), 1.25 * _unit, true)
	for j in 3:
		var angle := _age * .85 + j * TAU / 3.
		draw_arc(_ring, r + 5. * _unit, angle, angle + .49, 18, Color(color, .96 * alpha), 2.3 * _unit, true)
		draw_circle(_ring + Vector2.from_angle(angle + .49) * (r + 5. * _unit), 2.8 * _unit, Color(PEARL, alpha), true, -1., true)
	for j in 11:
		var t := fmod(_age * .51 + j * .158, 1.)
		var pos := _ring + Vector2.from_angle(j * 2.4) * (r + 20. * t * _unit) + Vector2.UP * (32. * t * _unit)
		draw_circle(pos, (1.2 + j % 3 * .55) * _unit, Color(color, sin(t * PI) * alpha), true, -1., true)


# Original miniature illustrations, drawn in a 100 × 100 design space.
func _shape(c: Control, hex: String, coordinates: Array) -> void:
	var points := PackedVector2Array()
	for k in range(0, coordinates.size(), 2):
		points.append(Vector2(coordinates[k], coordinates[k + 1]))
	c.draw_colored_polygon(points, Color(hex))
	points.append(points[0])
	c.draw_polyline(points, Color(hex), .8, true)


func _draw_badge(c: Control, index: int) -> void:
	var i := _site if index < 0 else index
	if i < 0:
		return
	c.draw_set_transform(Vector2.ZERO, 0., c.size / 100.)
	var center := Vector2(50, 50)
	c.draw_circle(center, 41., Color("#071f34"), true, -1., true)
	c.draw_arc(center, 41., -.93, 3.89, 68, Color("#61a4ad80"), 1.1, true)
	c.draw_arc(center, 37., 3.9, 5.1, 22, Color("#65c6bf70"), 1., true)
	c.draw_circle(Vector2(77, 20), 3.1, Color("#7acecda8"), false, 1., true)
	c.draw_circle(Vector2(83, 13), 1.6, Color("#94f3df"), true, -1., true)
	var eye := Vector2(27, 46)
	match i:
		0:
			_shape(c, "f89499", [68,48, 92,33, 88,45, 88,56, 93,67, 68,56])
			_shape(c, "37b9bd", [67,48, 88,38, 84,48, 86,61, 66,55])
			_shape(c, "fc899b", [25,39, 40,28, 56,30, 69,38, 72,45])
			_shape(c, "50cabc", [12,52, 16,43, 27,36, 42,33, 58,36, 75,47, 77,54, 58,63, 38,68, 21,63, 16,58])
			_shape(c, "3384a6", [18,56, 35,59, 60,54, 75,50, 76,55, 55,65, 37,67, 23,63])
			_shape(c, "afefd3", [16,44, 30,35, 45,34, 57,37, 37,39, 24,44])
			_shape(c, "fc928d", [38,49, 47,50, 57,56, 41,55])
			_shape(c, "f7efde", [12,50, 17,52, 16,57, 11,55])
			c.draw_arc(Vector2(24, 48), 11., -.68, .95, 16, Color("#207d89"), 1.4, true)
		1:
			eye = Vector2(28, 43)
			_shape(c, "f3bd27", [66,48, 90,34, 87,49, 91,65, 67,55])
			_shape(c, "e5a322", [21,43, 32,25, 48,17, 63,18, 58,27, 70,40, 72,55, 62,72, 49,80, 45,72, 30,65])
			_shape(c, "ffdc42", [11,54, 19,47, 27,35, 40,29, 55,29, 70,42, 78,48, 77,55, 67,59, 52,71, 39,71, 26,63, 21,58, 11,58])
			_shape(c, "fff29b", [20,47, 28,34, 41,28, 55,29, 63,36, 49,33, 34,37])
			_shape(c, "eb9f1f", [36,48, 54,49, 45,54, 38,54])
			_shape(c, "fffbd4", [61,51, 72,49, 68,52, 61,53])
			c.draw_arc(Vector2(23, 48), 11., -.44, 1., 15, Color("#d09720"), 1.3, true)
		2:
			eye = Vector2(25, 45)
			for k in 7:
				var base := Vector2(26 + k * 6, 41)
				var tip := Vector2(23 + k * 9, 17 + absf(k - 2.) * 3.)
				c.draw_line(base, tip, Color("#ffdbbc"), 2., true)
				c.draw_line(base, base.lerp(tip, .72), Color("#ef724e"), 3., true)
			_shape(c, "dc795a", [60,45, 86,34, 92,42, 93,55, 87,66, 64,56])
			_shape(c, "ffdfc4", [11,52, 19,41, 31,34, 50,35, 67,43, 77,53, 61,61, 39,64, 21,59])
			_shape(c, "aa4538", [12,52, 19,41, 24,38, 20,49, 30,61, 21,59])
			_shape(c, "c05438", [26,37, 32,34, 40,34, 34,46, 36,61, 28,52])
			_shape(c, "b34a35", [45,35, 50,36, 45,48, 51,62, 43,63, 39,50])
			_shape(c, "d36841", [56,37, 64,42, 58,51, 63,60, 56,61, 51,49])
			_shape(c, "bc4c38", [67,44, 77,53, 69,57, 64,51])
			_shape(c, "dc7858", [32,51, 48,54, 67,73, 53,78, 41,76, 34,66])
			for k in 4:
				c.draw_line(Vector2(35, 53), Vector2(39 + k * 9, 72 + (k % 2) * 4), Color("#ffddbc"), 1.6, true)
				c.draw_circle(Vector2(82 + k % 2 * 5, 43 + k * 5), 1.7, Color("#7a382e"), true, -1., true)
	c.draw_circle(eye, 4.4, Color("#ffe4a5"), true, -1., true)
	c.draw_circle(eye, 3.2, Color("#0c1a26"), true, -1., true)
	c.draw_circle(eye + Vector2(-.7, -1.), 1.1, Color.WHITE, true, -1., true)
