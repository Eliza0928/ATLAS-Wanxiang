extends "res://scripts/atlas_ui.gd"
## The room stays visible through this instrument. Only the host grants rewards.

signal completed
signal cancelled

const TITLES := ["窗前观测", "清理陨石", "收集晨露"]
const HINTS := ["点击游过的鱼，记下它们的花纹", "每颗点两次，沿着裂纹清理碎片", "点击下落的露珠，错过的会再次落下"]
const ACCENTS := [MINT, GOLD, Color("baf1d0")]
const GOALS := [5, 3, 6]
const REACH := 48.0
const OUTSIDE := Vector2(-1000, -1000)
const FISH_COLORS := [Color("f5b96d"), Color("7be6db"), Color("f09694"), Color("b3c6fe"), Color("ffe7a4")]
const ORBITS := [Vector2(264, 273), Vector2(531, 374), Vector2(805, 270)]

var count := 0
var goal := 0
var _who := 0
var _time := 0.0
var _done := false
var _hits: Array[int] = []
var _rings: Array[Dictionary] = []
var _readout: Label
var _hint: Label
var _close: Button
var _accent: Color
var _track_style: StyleBoxFlat


func setup(who: int) -> void:
	_who = who
	goal = GOALS[who]
	_accent = ACCENTS[who]
	_track_style = box(Color(INK, 0.85), 13)
	_hits.resize(goal)
	_hits.fill(0)
	size = Vector2(1080, 600)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bar := pane(self, 243, 20, 594, 80, Color(INK, 0.94), 18, Color(_accent, 0.35))
	label(bar, TITLES[who], 24, 10, 300, 31, 21, TEXT, true)
	_hint = label(bar, HINTS[who], 24, 42, 346, 25, 15, Color("c3dade"))
	_readout = label(bar, "", 360, 14, 97, 52, 24, _accent, true, HORIZONTAL_ALIGNMENT_CENTER)
	_close = button(bar, "退出", 481, 19, 91, 42, _cancel)
	_update_progress()


func _cancel() -> void:
	if _done:
		return
	_done = true
	cancelled.emit()


func _update_progress() -> void:
	_readout.text = "%d / %d" % [count, goal]
	if count == goal:
		_done = true
		_close.disabled = true
		_hint.text = "已完成"
		_hint.add_theme_color_override("font_color", _accent)
		completed.emit()


func _process(delta: float) -> void:
	if _done or goal == 0:
		return
	_time += delta
	while not _rings.is_empty() and _time - _rings[0].when > 0.55:
		_rings.pop_front()
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if _at(get_local_mouse_position()) >= 0 else CURSOR_CROSS
	queue_redraw()


func _age(i: int) -> float:
	# Spread arrivals out over four seconds. Every missed target returns.
	return _time - 4.0 * i / float(goal - 1)


func target_position(i: int) -> Vector2:
	if _done or i < 0 or i >= goal or _hits[i] >= (2 if _who == 1 else 1):
		return OUTSIDE
	var age := _age(i)
	if age < 0:
		return OUTSIDE
	if _who == 0:
		var phase := age * 0.43 + 0.7 + float(i) * 1.78
		# Nearby fish follow the same small current, so their hit areas stay apart.
		var swell := 5.0 * sin(_time * 2.0 + sin(phase))
		return Vector2(540 + 376 * sin(phase), 320 + (i - 2) * 85 + swell)
	if _who == 1:
		var phase := age * 0.81 + i * 2.1
		return ORBITS[i] + Vector2(81 * cos(phase), 51 * sin(phase))
	var drop := fposmod(age * 78.0 + i * 137.0, 340.0)
	return Vector2(150 + 154 * i + 17 * sin(age * 1.8 + i), 162 + drop)


func _at(point: Vector2) -> int:
	var closest := -1
	var distance := REACH
	for i in goal:
		var centre := target_position(i)
		if centre.x < 0:
			continue
		var separation := centre.distance_to(point)
		if separation <= distance:
			distance = separation
			closest = i
	return closest


func _gui_input(event: InputEvent) -> void:
	if _done or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	accept_event()
	var i := _at(event.position)
	if i < 0:
		return
	_rings.append({"centre": target_position(i), "when": _time})
	_hits[i] += 1
	if _who == 1 and _hits[i] == 1:
		_hint.text = "裂纹出现了，再点一下这颗陨石"
		return
	count += 1
	_hint.text = HINTS[_who]
	_update_progress()


func _draw() -> void:
	if goal == 0:
		return
	var pointer := _at(get_local_mouse_position())
	for i in goal:
		var centre := target_position(i)
		if centre.x < 0:
			continue
		_draw_marker(centre, pointer == i, _age(i))
		if _who == 0:
			_draw_fish(i, centre)
		elif _who == 1:
			_draw_rock(i, centre)
		else:
			_draw_drop(centre)
		draw_set_transform(Vector2.ZERO)
	for ring in _rings:
		var f: float = (_time - ring.when) / 0.55
		draw_arc(ring.centre, 23 + 35 * f, 0, TAU, 48, Color(_accent, 1.0 - f), 2, true)
		for n in 8:
			var direction := Vector2.from_angle(n * TAU / 8.0 + f * 0.42)
			draw_circle(ring.centre + direction * (24 + 48 * f), 3.4 * (1.0 - f), GOLD, true, -1, true)
	var width := 34.0 * goal + 16.0
	var origin := Vector2((1080 - width) * 0.5, 552)
	draw_style_box(_track_style, Rect2(origin, Vector2(width, 26)))
	for i in goal:
		var start := origin + Vector2(13 + i * 34, 13)
		draw_line(start, start + Vector2(24, 0), _accent if i < count else SOFT, 5, true)


func _draw_marker(centre: Vector2, hover: bool, age: float) -> void:
	var radius := 42.0 + 2.5 * sin(age * 3.8)
	draw_circle(centre, radius - 1, Color(INK, 0.73), true, -1, true)
	draw_arc(centre, radius, 0, TAU, 64, Color(_accent, 0.42), 1.2, true)
	for n in 4:
		var start := n * PI / 2 + 0.18 + age * 0.22
		draw_arc(centre, radius, start, start + 0.57, 14, GOLD if hover else _accent, 3.5 if hover else 2.0, true)


func _draw_fish(i: int, centre: Vector2) -> void:
	var phase := _age(i) * 0.43 + 0.7 + float(i) * 1.78
	var facing := 1 if cos(phase) >= 0 else -1
	draw_set_transform(centre, 0.12 * sin(_time * 3.0 + i), Vector2(facing, 1))
	var body: Color = FISH_COLORS[i]
	var tail := -31.0 + 3.0 * sin(_time * 8.0 + i)
	draw_colored_polygon(PackedVector2Array([Vector2(-14, 0), Vector2(tail, -13),
		Vector2(tail + 3, 0), Vector2(tail, 13)]), body.darkened(0.16))
	draw_colored_polygon(PackedVector2Array([Vector2(-11, -6), Vector2(-4, -20),
		Vector2(12, -9)]), body.lightened(0.14))
	var outline := PackedVector2Array()
	for n in 36:
		var v := Vector2.from_angle(n * TAU / 36)
		outline.append(Vector2(5 + 23 * v.x, v.y * (13 + 3.8 * v.x)))
	draw_colored_polygon(outline, body)
	for band in 2:
		var x := -9.0 + band * 9.0
		draw_polyline(PackedVector2Array([Vector2(x, -8), Vector2(x + 3, 0), Vector2(x, 8)]), Color(INK, 0.45), 3.3, true)
	draw_circle(Vector2(16, -3), 4.8, TEXT, true, -1, true)
	draw_circle(Vector2(17, -3), 3.1, INK, true, -1, true)
	draw_circle(Vector2(18, -4), 1.2, TEXT)
	draw_arc(Vector2(-1, -1), 17, 0.67, 1.46, 14, Color(TEXT, 0.9), 1.5, true)


func _draw_rock(i: int, centre: Vector2) -> void:
	draw_set_transform(centre, _time * 0.33 + i * 1.8)
	var points := PackedVector2Array()
	for side in 11:
		var r := 28.0 + 3.8 * cos(side * 4.1 + i)
		points.append(Vector2.from_angle(side * TAU / 11.0) * r)
	draw_colored_polygon(points, Color("a27155"))
	for side in 11:
		var tone := Color("d39763") if side >= 5 else Color("714846")
		draw_colored_polygon(PackedVector2Array([points[side], points[(side + 1) % 11],
			Vector2(6, -3)]), tone.lightened(0.14 * (side % 3)))
	for pit in [Vector2(-12, 1), Vector2(4, -14), Vector2(10, 10)]:
		draw_circle(pit, 4.5, Color(INK, 0.4), true, -1, true)
		draw_arc(pit, 4.6, 0.1, 2.6, 10, GOLD, 1.2, true)
	if _hits[i] == 1:
		var crack := PackedVector2Array([Vector2(-6, -26), Vector2(3, -7), Vector2(-6, 0),
			Vector2(7, 6), Vector2(0, 25)])
		draw_polyline(crack, Color("ed6238"), 6.0, true)
		draw_polyline(crack, Color("fff8be"), 2.0, true)


func _draw_drop(centre: Vector2) -> void:
	draw_set_transform(centre, 0.06 * sin(_time * 2.1 + centre.x))
	var shape := PackedVector2Array()
	for n in 40:
		var angle := TAU * n / 40.0
		shape.append(Vector2(20 * sin(angle) * (1.0 - 0.55 * cos(angle)), -27 * cos(angle)))
	draw_colored_polygon(shape, Color("70dcd7"))
	draw_arc(Vector2(0, 6), 16, 0.25, 2.88, 22, Color("baf7ee"), 5, true)
	draw_arc(Vector2(0, 7), 13, 3.0, 4.08, 12, TEXT, 3, true)
	draw_circle(Vector2(5, -4), 3.5, TEXT, true, -1, true)
