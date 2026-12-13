extends CanvasLayer

const Art := preload("res://scripts/atlas_art.gd")
const Journey := preload("res://scripts/home_journey.gd")
const FRAME := Vector2(520,480)
var backdrop := Control.new()
var panel := Control.new()
var resume_button: Button
var mode_button: Button
var leave_button: Button
var pending := ""
var previous_mouse: Input.MouseMode
var hidden_layers: Array[CanvasLayer] = []

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	hide()
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.draw.connect(Art.sky.bind(backdrop,true))
	backdrop.add_child(panel)
	panel.size = FRAME
	panel.draw.connect(_draw_menu)
	backdrop.resized.connect(_fit)
	_fit()
	resume_button = _button(204,resume_game)
	mode_button = _button(269,_toggle_mode)
	leave_button = _button(334,_leave)

func _fit():
	var scale_by := minf(1.,minf(backdrop.size.x/FRAME.x,backdrop.size.y/FRAME.y))
	panel.scale = Vector2.ONE * scale_by
	panel.position = (backdrop.size-FRAME*scale_by)*.5
	backdrop.queue_redraw()

func _draw_menu():
	Art.box(panel,Rect2(Vector2.ZERO, FRAME), Color("102235"),22,Color("385469"))
	Art.write(panel,Vector2(46,56),"A T L A S    /    万象居所",16,Art.MUTED)
	Art.seal(panel,Vector2(435,80),38.,get_parent().journey_stamps)
	var title := "暂停探索"
	if pending != "": title = "重新出发？" if pending == "reset" else "退出游戏？"
	Art.write(panel,Vector2(44,115),title,35,Art.PAPER)
	var hint := Journey.hint(get_parent()) if pending.is_empty() else "房间进度会保留，随身物件和合照将复位。"
	Art.write(panel,Vector2(46,165),hint,17,Art.GOLD)
	Art.write(panel,Vector2(0,437),"Esc   返回居所",15,Art.MUTED,520,HORIZONTAL_ALIGNMENT_CENTER)

func _button(y: int, action: Callable) -> Button:
	var button := Button.new()
	panel.add_child(button)
	button.size = Vector2(428,52)
	button.position = Vector2(46,y)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size",19)
	for state in ["normal","hover","pressed","focus"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(10)
		box.bg_color = Color("203a50") if state == "normal" else Color("335673")
		if state == "focus":
			box.draw_center = false
			box.border_color = Art.ACCENTS[0]
			box.set_border_width_all(2)
		button.add_theme_stylebox_override(state,box)
	button.pressed.connect(action)
	return button

func open(action := ""):
	if visible or get_tree().paused: return
	get_parent().room_selector.down = false
	previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for child in get_parent().find_children("*","CanvasLayer",true,false):
		if child != self and child.visible:
			hidden_layers.append(child)
			child.hide()
	pending = action
	get_tree().paused = true
	show()
	_refresh()

func _refresh():
	resume_button.text = "继续探索" if pending.is_empty() else "取消，继续探索"
	mode_button.visible = pending.is_empty()
	mode_button.text = "切换到全屏" if get_window().mode == Window.MODE_WINDOWED else "切换到窗口"
	leave_button.text = {"":"退出游戏", "reset":"确认复位", "quit":"确认退出"}[pending]
	leave_button.position.y = 334 if pending.is_empty() else 269
	resume_button.grab_focus()
	panel.queue_redraw()

func resume_game():
	if not visible: return
	hide()
	for child in hidden_layers:
		if is_instance_valid(child): child.show()
	hidden_layers.clear()
	Input.mouse_mode = previous_mouse
	get_tree().paused = false

func _toggle_mode():
	var window := get_window()
	if window.mode == Window.MODE_WINDOWED:
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		window.size = Vector2i(1280,720).min(DisplayServer.screen_get_usable_rect(window.current_screen).size)
		window.move_to_center()
	_refresh()

func _leave():
	if pending.is_empty():
		pending = "quit"
		_refresh()
	else:
		resume_game()
		if pending == "reset": get_tree().reload_current_scene()
		else: get_tree().quit()

func _input(event):
	if visible and event is InputEventKey and event.keycode == KEY_ESCAPE:
		if event.pressed and not event.echo: resume_game()
		get_viewport().set_input_as_handled()

func _exit_tree():
	if visible: resume_game()
