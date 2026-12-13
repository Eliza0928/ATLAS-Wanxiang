extends CanvasLayer

const Art := preload("res://scripts/atlas_art.gd")
const Journey := preload("res://scripts/home_journey.gd")
const HOLD_SECONDS := .45
const FRAME := Vector2(1280,720)
const CARD := Vector2(350,350)
const TITLES := ["深海共生舱", "轨道观星站", "云端花园"]
const NAMES := ["ABYSS", "ORBIT", "EDEN"]
const DETAILS := ["潮汐沙漏   /   注水与排水", "重力沙漏   /   翻转重力", "时光沙漏   /   时光回放"]
const VIEWS := [
	preload("res://ui/journey_abyss_v002.png"),
	preload("res://ui/journey_orbit_v002.png"),
	preload("res://ui/journey_eden_v002.png")
]
var game: Node3D
var down := false
var elapsed := 0.0
var selected := 0
var previous_mouse := Input.MOUSE_MODE_CAPTURED
var buttons: Array[Button] = []
var sky := Control.new()
var sheet := Control.new()
var stamps := [false,false,false]
var opening: Tween

func _ready():
	layer = 40
	hide()
	add_child(sky)
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.draw.connect(Art.sky.bind(sky,true))
	sky.add_child(sheet)
	sheet.size = FRAME
	sheet.draw.connect(_header)
	sky.resized.connect(_resize)
	_resize()
	for i in 3:
		var button := Button.new()
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.size = CARD
		button.accessibility_name = TITLES[i]
		for state in ["normal","pressed","hover"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		button.draw.connect(_draw_card.bind(button,i))
		button.gui_input.connect(_hover.bind(i))
		button.pressed.connect(confirm.bind(i))
		sheet.add_child(button)
		buttons.append(button)

func _resize():
	var factor := minf(sky.size.x/FRAME.x,sky.size.y/FRAME.y)
	sheet.scale = Vector2.ONE * factor
	sheet.position = (sky.size-FRAME*factor)*.5
	sky.queue_redraw()

func _header():
	var n := stamps.count(true)
	Art.write(sheet,Vector2(90,90),"A T L A S    /    万象居所",16,Art.MUTED)
	Art.write(sheet,Vector2(88,150),"选择目的地",40,Art.PAPER)
	Art.seal(sheet,Vector2(1146,115),43.,stamps)
	var summary := "三境纪念章    %d / 3" % n if n < 3 else "三境纪念章   ·   已点亮"
	Art.write(sheet,Vector2(670,110),summary,22,Art.GOLD,410,HORIZONTAL_ALIGNMENT_RIGHT)
	var caption := "在每间居所完成一次探索" if n < 3 else "三间居所的沙漏上方都升起了星环"
	Art.write(sheet,Vector2(640,142),caption,16,Art.MUTED,440,HORIZONTAL_ALIGNMENT_RIGHT)
	sheet.draw_line(Vector2(90,594),Vector2(1190,594),Color("344859"))
	Art.write(sheet,Vector2(90,637),"1 – 3   或   ←  →    选择目的地",18,Art.PAPER)
	Art.write(sheet,Vector2(90,637),"松开 Tab 或单击进入       /       Esc 取消",18,Art.MUTED,1100,HORIZONTAL_ALIGNMENT_RIGHT)

func _draw_card(c: Button, i: int):
	var hot := selected == i
	var ink: Color = Art.ACCENTS[i]
	var edge := ink if hot else Color("364958")
	Art.box(c,Rect2(Vector2.ZERO,CARD),Color("172d3f") if hot else Color("0e2030"),17,edge, 2 if hot else 1)
	var region := Rect2(Vector2(11,11),Vector2(328,184))
	var texture: Texture2D = VIEWS[i]
	var original := texture.get_size()
	var height := original.x * region.size.y / region.size.x
	c.draw_texture_rect_region(texture,region,Rect2(0,(original.y-height)*.4,original.x,height), Color.WHITE if hot else Color("c8d6e2"))
	Art.box(c,Rect2(23,23,38,32),Color("06121eea"),7)
	Art.write(c,Vector2(23,45),"0%d" % (i+1),16,ink,38,HORIZONTAL_ALIGNMENT_CENTER)
	if i == game.world:
		Art.box(c,Rect2(234,23,93,32),Color("06121eea"),7)
		Art.write(c,Vector2(234,45),"当前房间",15,Art.PAPER,93,HORIZONTAL_ALIGNMENT_CENTER)
	Art.write(c,Vector2(23,238),TITLES[i],26,Art.PAPER)
	Art.write(c,Vector2(212,236),NAMES[i],16,ink,114,HORIZONTAL_ALIGNMENT_RIGHT)
	Art.write(c,Vector2(24,269),DETAILS[i],16,Art.MUTED)
	c.draw_line(Vector2(24,287),Vector2(326,287),Color("375064"))
	if stamps[i]:
		Art.star(c,Vector2(33,315),10.,Art.GOLD)
	else:
		c.draw_arc(Vector2(33,315),6.,0,TAU,24,ink,1.5,true)
	Art.write(c,Vector2(53,321),Journey.detail(game,i),16,Art.GOLD if stamps[i] else ink,274)

func _hover(event: InputEvent, i: int):
	if event is InputEventMouseMotion and event.relative.length_squared() > 0: select(i)

func select(index:int):
	selected=posmod(index,3)
	for i in 3:
		buttons[i].position = Vector2(90 + 375*i, 198 if selected == i else 210)
		buttons[i].queue_redraw()

func open():
	if visible: return
	if game.world==0: game.abyss_update.close_book_for_room()
	previous_mouse=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	for i in 3: stamps[i] = Journey.completed(game,i)
	select(game.world)
	sheet.queue_redraw()
	show()
	if opening: opening.kill()
	sheet.modulate.a = .55
	opening = create_tween()
	opening.tween_property(sheet, "modulate:a", 1., .13)

func close():
	hide()
	down=false
	Input.mouse_mode=previous_mouse
func confirm(index:int):
	close()
	if index!=game.world: game.switch_to(index)
func handle_input(event:InputEvent) -> bool:
	if event is InputEventKey and event.keycode==KEY_TAB:
		if event.echo: return true
		if event.pressed:
			if not down:
				down=true
				elapsed=0
		elif down:
			if visible: confirm(selected)
			else:
				down=false
				game.switch_to((game.world+1)%game.rooms.size())
		return true
	if not visible: return false
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: close()
			KEY_LEFT,KEY_A: select(selected-1)
			KEY_RIGHT,KEY_D: select(selected+1)
			KEY_1,KEY_2,KEY_3: select(event.keycode-KEY_1)
			KEY_ENTER: confirm(selected)
	return true
func _process(delta):
	if down and not visible:
		elapsed+=delta
		if elapsed>=HOLD_SECONDS: open()
func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if visible: close()
		down=false
