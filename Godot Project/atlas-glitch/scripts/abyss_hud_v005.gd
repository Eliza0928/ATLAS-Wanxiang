extends Control
## A compact in-room display. All purchases here are local simulations.
signal requested(index: int)
signal dismissed
const NAMES := ["原生鱼群", "黄吊鱼群", "珊瑚礁混游"]
const STAGES := ["萌芽", "舒展", "初光", "绽放", "共生"]
const TEAL := Color("#86f5eb")
const PALE := Color("#eafeff")
const MUTED := Color("#acc8df")
const PEACH := Color("#ffceab")
var face := SystemFont.new()
var header: Label
var title: Label
var exposure: Label
var timer: Label
var shelf: Label
var panel: Panel
var caption: Label
var note: Label
var progress: ColorRect
var options: Array[Button] = []
var status := ""
var status_left := 0.0
var ribbon: Label

func _box(tint: Color, stroke: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.border_color = stroke
	style.set_border_width_all(1 if stroke.a>0.0 else 0)
	style.set_corner_radius_all(radius)
	return style

func _place(parent: Node, item: Control, rect: Rect2) -> void:
	parent.add_child(item)
	item.position = rect.position
	item.size = rect.size
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _text(parent: Node, rect: Rect2, value: String, pts: int, tint: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	_place(parent,label,rect)
	label.add_theme_font_override("font",face)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",tint)
	label.text = value
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

func _button(parent: Node, rect: Rect2, text: String) -> Button:
	var button := Button.new()
	_place(parent,button,rect)
	button.text = text
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font",face)
	button.add_theme_font_size_override("font_size",20)
	button.add_theme_color_override("font_color",PALE)
	button.add_theme_color_override("font_hover_color",TEAL)
	button.add_theme_stylebox_override("hover",_box(Color("#20435b"),TEAL,13))
	button.add_theme_stylebox_override("pressed",_box(Color("#205662"),TEAL,13))
	button.add_theme_stylebox_override("normal",_box(Color("#15304c"),Color("#345670"),13))
	return button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.font_names = PackedStringArray(["Microsoft YaHei UI","PingFang SC","Noto Sans CJK SC"])
	var card := Panel.new()
	_place(self,card,Rect2(40,36,382,154))
	card.add_theme_stylebox_override("panel",_box(Color("#06182cdb"),Color("#79dadf52"),22))
	header = _text(card,Rect2(24,12,218,26),"",16,TEAL)
	timer = _text(card,Rect2(225,12,132,26),"",17,PALE,HORIZONTAL_ALIGNMENT_RIGHT)
	title = _text(card,Rect2(23,42,340,40),"",27,PALE)
	var track := ColorRect.new()
	track.color = Color("#32455b")
	_place(card,track,Rect2(24,93,334,6))
	progress = ColorRect.new()
	progress.color = TEAL
	_place(track,progress,Rect2(0,0,0,6))
	for x in [1,2,3]:
		var cut := ColorRect.new()
		cut.color = Color("#071a31")
		_place(card,cut,Rect2(23+x*83.5,93,3,6))
	exposure = _text(card,Rect2(24,111,345,27),"",16,MUTED)
	var right := Panel.new()
	_place(self,right,Rect2(0,38,289,56))
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.position = Vector2(size.x-329,38)
	right.add_theme_stylebox_override("panel",_box(Color("#081931d9"),Color("#79dadf47"),28))
	shelf = _text(right,Rect2(0,0,289,56),"",18,PALE,HORIZONTAL_ALIGNMENT_CENTER)
	ribbon = _text(self,Rect2(0,0,880,42),"",22,PEACH,HORIZONTAL_ALIGNMENT_CENTER)
	ribbon.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ribbon.position = Vector2(size.x*.5-440,size.y-149)
	ribbon.add_theme_color_override("font_outline_color",Color("#031226e8"))
	ribbon.add_theme_constant_override("outline_size",7)
	panel = Panel.new()
	_place(self,panel,Rect2(0,0,450,534))
	panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	panel.position = Vector2(size.x-40-450,size.y*.5-267)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel",_box(Color("#07162bf7"),Color("#78d8dc91"),26))
	_text(panel,Rect2(30,24,300,30),"ATLAS   /   海洋图鉴",16,TEAL)
	_button(panel,Rect2(366,22,57,38),"×").pressed.connect(func(): dismissed.emit())
	_text(panel,Rect2(29,61,364,54),"选择窗外的鱼群",30,PALE)
	caption = _text(panel,Rect2(30,120,394,32),"",17,MUTED)
	for i in 3:
		var b := _button(panel,Rect2(28,174+80*i,394,66),"")
		b.pressed.connect(func(): requested.emit(i))
		options.append(b)
	note = _text(panel,Rect2(30,421,390,56),"",17,PEACH)
	_text(panel,Rect2(30,483,388,30),"本地试玩，不会扣款       B / Esc 关闭",16,MUTED)
	panel.hide()

func toast(message: String, seconds := 3.0) -> void:
	status = message
	status_left = seconds

func refresh(demo: bool, seconds: float, ratio: float, level: int, fish: int, found: int, line: String, guided: bool, delta: float) -> void:
	header.text = "深海花园    /    " + ("演示" if demo else "日常")
	var total := 60 if demo else 3600
	var span := clampi(floori(seconds+.00001),0,total)
	timer.text = "%02d:%02d  /  %s" % [floori(span/60.0),span%60,"01:00" if demo else "60:00"]
	title.text = "Lv.%d    %s" % [level,STAGES[level-1]]
	progress.size.x = roundf(334.0 * ratio)
	exposure.text = ("M  切到日常     T  重播     " + ("自动导览" if guided else "自由探索")) if demo else "已观察 %d / 3     首次 +5 分钟     M  演示" % found
	shelf.text = "B    鱼群图鉴     /     " + NAMES[fish]
	status_left = maxf(0.0,status_left-delta)
	ribbon.text = status if status_left>0.0 else line
	ribbon.visible = not panel.visible

func catalog(demo: bool, unlocked: bool, selected: int) -> void:
	caption.text = "随时换回原生鱼群，窗外始终有 9 条鱼。"
	var access := demo or unlocked
	for i in 3:
		var suffix := "当前" if selected==i else ("切换" if i==0 or access else "模拟解锁")
		options[i].text = "%d    %s      ·      %s" % [i+1,NAMES[i],suffix]
		options[i].add_theme_color_override("font_color",TEAL if selected==i else PALE)
		options[i].add_theme_stylebox_override("normal",_box(Color("#153b50") if selected==i else Color("#122940"),Color("#65d6d6") if selected==i else Color("#345670"),13))
	note.text = "演示可自由预览，日常收藏保持不变。" if demo else ("已解锁黄吊鱼和混游，可随时切换。" if unlocked else "任选一款即可模拟解锁两种鱼群。")
