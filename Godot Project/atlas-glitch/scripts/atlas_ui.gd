extends Control
## Shared visual language for the resident terminal and the in-room overlay.
const INK := Color("071c29")
const SHEET := Color("0c2432")
const CARD := Color("123444")
const LINE := Color("285060")
const TEXT := Color("edf7f4")
const MUTED := Color("9cbcc5")
const MINT := Color("87ead3")
const GOLD := Color("f8d395")
const SOFT := Color("1b4652")
const DANGER := Color("ffb29e")
var regular := SystemFont.new()
var bold := SystemFont.new()

func _init() -> void:
	for face in [regular, bold]:
		face.font_names = PackedStringArray(["Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC"])
	bold.font_weight = 700

func box(fill: Color, radius := 12, line := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	if line.a > 0:
		style.border_color = line
		style.set_border_width_all(1)
	return style

func put(parent: Node, control: Control, x: float, y: float, w: float, h: float) -> void:
	parent.add_child(control)
	control.position = Vector2(x, y)
	control.size = Vector2(w, h)

func pane(parent: Node, x: float, y: float, w: float, h: float, fill := CARD, radius := 12, edge := Color.TRANSPARENT) -> Panel:
	var part := Panel.new()
	part.add_theme_stylebox_override("panel", box(fill, radius, edge))
	put(parent, part, x, y, w, h)
	return part

func label(parent: Node, value: String, x: float, y: float, w: float, h: float, font_size := 16, ink := TEXT, strong := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", bold if strong else regular)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", ink)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.text = value
	put(parent, l, x, y, w, h)
	return l

func button(parent: Node, title: String, x: float, y: float, w: float, h: float, action: Callable, primary := false, font_size := 15) -> Button:
	var control := Button.new()
	control.text = title
	control.clip_text = true
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.add_theme_font_override("font", bold if primary else regular)
	control.add_theme_font_size_override("font_size", font_size)
	control.add_theme_stylebox_override("normal", box(MINT if primary else SOFT, 9))
	control.add_theme_stylebox_override("hover", box(Color("b0f9e5") if primary else Color("285e69"), 9))
	control.add_theme_stylebox_override("pressed", box(Color("53b9a8") if primary else LINE, 9))
	control.add_theme_stylebox_override("disabled", box(CARD, 9))
	control.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 9, GOLD))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		control.add_theme_color_override(state, INK if primary else TEXT)
	control.add_theme_color_override("font_disabled_color", MUTED.darkened(.25))
	control.pressed.connect(action)
	put(parent, control, x, y, w, h)
	return control

func entry(parent: Node, hint: String, value: String, x: float, y: float, w: float, limit: int) -> LineEdit:
	var field := LineEdit.new()
	field.add_theme_font_override("font", regular)
	field.add_theme_font_size_override("font_size", 15)
	field.add_theme_color_override("font_color", TEXT)
	field.add_theme_color_override("font_placeholder_color", MUTED)
	field.add_theme_color_override("caret_color", MINT)
	for key in ["normal","focus"]:
		var frame := box(INK, 9, MINT if key == "focus" else LINE)
		frame.set_content_margin_all(10)
		field.add_theme_stylebox_override(key, frame)
	field.placeholder_text = hint
	field.max_length = limit
	field.text = value
	put(parent, field, x, y, w, 44)
	return field

func clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func scroll_list(parent: Node, x: float, y: float, w: float, h: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	put(parent, scroll, x, y, w, h)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 7)
	scroll.add_child(column)
	return column
