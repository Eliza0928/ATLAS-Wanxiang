extends Node3D
## The visitor register is shared by the playable editions of the starboard research desk.
signal visitor_requested(key: String)

const CURIO := "res://assets/marine_visitors/abyss_moon_jelly_curio_v001.glb"
const PORTRAITS := preload("res://assets/marine_visitors/abyss_visitor_portraits_v001.png")
const DESK := Vector3(3.671, 0.865, -0.211)
# The back edge of the worktop is X=4.315. Leave the specimen, sample rack,
# open journal and the exchange plinth at the front free for their existing uses.
const CURIO_FOOT := Vector3(4.157, 0.826, -0.072)
const SPECIES := {
	"lanternfish":"灯笼鱼", "barreleye":"管眼鱼", "coelacanth":"腔棘鱼",
	"longnose_hawkfish":"长吻鹰鱼", "crescent_bigeye":"大眼鲷", "zebra_shark":"豹纹鲨",
	"firefish":"雷达鱼", "clown_triggerfish":"小丑炮弹鱼", "oarfish":"皇带鱼", "reef_manta":"礁蝠鲼",
}
const PAGE_SIZE := Vector2(840, 400)
const INK := Color("#133c44")
const CREAM := Color("#f0eedf")
const LINE := Color("#a8c4bc")

var shared_hud := false
var _room: Node3D
var _camera: Camera3D
var _hud: CanvasLayer
var _journal_ui: Control
var _edition: StringName
var _veil: ColorRect
var _page: Panel
var _hint: Label
var _font := SystemFont.new()
var _previous_mouse := Input.MOUSE_MODE_CAPTURED
var _hud_was_visible := true
var _from_journal := false


func _ready() -> void:
	_room = get_parent() as Node3D
	if _room.is_node_ready(): _setup()
	else: _room.ready.connect(_setup, CONNECT_ONE_SHOT)


func _setup() -> void:
	_camera = _room.get("camera") as Camera3D
	_hud = _room.get_node("HUD") as CanvasLayer
	for flag in [&"details_enabled", &"reverie_enabled", &"lumen_enabled"]:
		if flag in _room:
			_edition = flag
			break
	if not _camera or _edition.is_empty(): return
	_font.font_names = PackedStringArray(["Microsoft YaHei UI","PingFang SC","Noto Sans CJK SC"])
	_mount_curio()
	_build_register()
	if "journal_ui" in _room:
		_journal_ui = _room.get("journal_ui")
		var journal_page := _journal_ui.find_child("Desk",true,false) as Control
		if journal_page:
			var entry := Button.new()
			entry.name = "OpenMarineRegister"
			entry.text = "海洋访客名册"
			_button_finish(entry)
			_place(journal_page, entry, Rect2(598, 394, 290, 44))
			entry.pressed.connect(_open_from_journal)
	_sync()


func _mount_curio() -> void:
	var scene := load(CURIO) as PackedScene
	if not scene: return
	var model := scene.instantiate() as Node3D
	var mount := Node3D.new()
	mount.name = "MoonJellyCurio"
	add_child(mount)
	mount.add_child(model)
	var box := AABB()
	var has_mesh := false
	var parts := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D: parts.append(model)
	for part: MeshInstance3D in parts:
		var bounds := mount.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		box = box.merge(bounds) if has_mesh else bounds
		has_mesh = true
	if not has_mesh or box.size.y <= 0.0:
		mount.free()
		return
	var fit := 0.278 / box.size.y
	var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	model.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * fit), -foot * fit) * model.transform
	mount.position = CURIO_FOOT
	mount.set_meta("fitted_bounds", AABB(CURIO_FOOT + (box.position-foot)*fit, box.size*fit))
	var lamp := OmniLight3D.new()
	mount.add_child(lamp)
	lamp.position = Vector3(-0.19, 0.35, 0.09)
	lamp.light_color = Color("#d6f6ee")
	lamp.light_energy = 0.27
	lamp.light_specular = 0.4
	lamp.omni_range = 0.57
	lamp.light_volumetric_fog_energy = 0.0


func _style(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style


func _place(parent: Node, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size


func _label(value: String, points: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",_font)
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",color)
	return label


func _button_finish(button: Button) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font",_font)
	button.add_theme_font_size_override("font_size",17)
	button.add_theme_color_override("font_color",INK)
	button.add_theme_color_override("font_hover_color",INK)
	button.add_theme_color_override("font_pressed_color",INK)
	button.add_theme_color_override("font_focus_color",INK)
	button.add_theme_stylebox_override("normal",_style(CREAM, LINE, 8))
	button.add_theme_stylebox_override("hover",_style(Color("#c7e3db"),Color("#609b92"),8))
	button.add_theme_stylebox_override("pressed",_style(Color("#add6c9"),Color("#407e76"),8))
	var focus := _style(Color.TRANSPARENT, Color("#bd9045"), 8)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus",focus)


func _build_register() -> void:
	var layer := CanvasLayer.new()
	layer.layer = _hud.layer + 2
	add_child(layer)
	_hint = _label("N   翻开海洋访客名册",16,Color("#e6fff5"))
	layer.add_child(_hint)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_stylebox_override("normal",_style(Color("#11343eeb"),Color("#75b3ab"),8))
	_hint.hide()
	_veil = ColorRect.new()
	_veil.color = Color("#041a25bd")
	layer.add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.gui_input.connect(_on_backdrop)
	_page = Panel.new()
	_page.name = "VisitorRoster"
	_page.add_theme_stylebox_override("panel",_style(Color("#123843"),Color("#8cbcaf"),17))
	_place(_veil,_page,Rect2(Vector2.ZERO,PAGE_SIZE))
	_page.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(_page,_label("海洋访客名册",31,Color("#f2f3e7")),Rect2(27,16,380,43))
	_place(_page,_label("选一位访客，等它游到景观窗前。",17,Color("#bad9d3")),Rect2(29,58,600,30))
	var close := Button.new()
	close.name = "CloseVisitorRoster"
	close.text = "关闭"
	_button_finish(close)
	_place(_page, close, Rect2(739,29,73,36))
	close.pressed.connect(_close_register)
	var i := 0
	for key: String in SPECIES:
		var button := Button.new()
		button.name = "Invite_" + key
		button.set_meta("species", key)
		button.tooltip_text = "邀请" + str(SPECIES[key])
		button.accessibility_name = button.tooltip_text
		_button_finish(button)
		_place(_page,button,Rect2(26 + (i % 5) * 160, 100 + floori(i/5.0)*142, 147, 132))
		var portrait := TextureRect.new()
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tile := AtlasTexture.new()
		tile.atlas = PORTRAITS
		tile.region = Rect2((i % 5)*240, floori(i/5.0)*132, 240, 132)
		tile.filter_clip = true
		portrait.texture = tile
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_place(button,portrait,Rect2(5,6,137,84))
		var caption := _label(SPECIES[key],19,INK)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_place(button,caption,Rect2(3,89,141,35))
		button.pressed.connect(_invite.bind(key))
		i += 1
	_veil.resized.connect(_layout)
	_layout()
	_veil.hide()


func _layout() -> void:
	var area := _veil.size
	var fit := minf(1.15, minf(area.x/(PAGE_SIZE.x+24.0),area.y/(PAGE_SIZE.y+24.0)))
	_page.scale = Vector2.ONE * fit
	_page.position = ((area - PAGE_SIZE*fit)*0.5).round()
	_hint.size = Vector2(222,36)
	_hint.position = Vector2((area.x-222)*0.5, area.y*0.54 + 20.0).round()


func at_desk() -> bool:
	if not _camera or _edition.is_empty() or not _room.get(_edition): return false
	var offset := DESK - _camera.global_position
	return offset.length_squared() <= 2.35*2.35 and (-_camera.global_basis.z).dot(offset.normalized()) > 0.80


func is_roster_open() -> bool:
	return is_instance_valid(_veil) and _veil.visible


func _other_menu() -> bool:
	return (_journal_ui and _journal_ui.call("is_desk_open")) or _room.get("rewards").book.visible


func _sync() -> void:
	visible = bool(_room.get(_edition))
	if not visible and is_roster_open(): _close_register()
	_hint.visible = not shared_hud and visible and _hud.visible and not is_roster_open() and not _other_menu() and at_desk() and not _room.get("touring")


func _process(_delta: float) -> void:
	if _veil: _sync()


func _open_from_journal() -> void:
	if not at_desk(): return
	_room.call("_leave_desk")
	_from_journal = true
	_open_register()


func _open_register() -> void:
	_previous_mouse = Input.mouse_mode
	_hud_was_visible = _hud.visible
	_hud.hide()
	_room.set("touring",false)
	_room.set("velocity",Vector3.ZERO)
	_hint.hide()
	_veil.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(_page.get_node("Invite_lanternfish") as Button).grab_focus()


func _close_register(return_to_book := true) -> void:
	if not is_roster_open(): return
	_veil.hide()
	_hud.visible = _hud_was_visible
	Input.mouse_mode = _previous_mouse
	if return_to_book and _from_journal and at_desk(): _room.call("_enter_desk")
	_from_journal = false


func _invite(key: String) -> void:
	if not is_roster_open(): return
	_close_register(false)
	visitor_requested.emit(key)
	_room.get("readout").toast(str(SPECIES[key]) + "已应邀，转向景观窗看它游近",3.8)


func _input(event: InputEvent) -> void:
	if not _veil or not event is InputEventKey: return
	if is_roster_open():
		if event.keycode in [KEY_TAB,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]: return
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo and event.keycode in [KEY_N,KEY_ESCAPE]:
			_close_register()
	elif event.pressed and not event.echo and event.keycode == KEY_N and visible and not _other_menu():
		get_viewport().set_input_as_handled()
		if at_desk(): _open_register()
		else: _room.get("readout").toast("沿右墙走到研究桌，面向桌上的手记再按 N",3.0)


func _on_backdrop(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_veil.accept_event()
		_close_register()
