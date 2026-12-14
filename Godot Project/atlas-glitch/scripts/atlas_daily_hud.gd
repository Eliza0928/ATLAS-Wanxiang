extends Control
## Screen-space overlay. Drawing never consumes mouse or keyboard input.
const Art = preload("res://scripts/atlas_art.gd")
const INK := Color("081c2deb")
const MINT := Color("83f1d6")
const SUN := Color("ffd591")
const WHITE := Color("f5f9fc")
const FAINT := Color("b0cbd8")
const RULE := Color("305061")
var face: Font
var phase := 0.0
var elapsed := 0
var remaining := 900
var capped := false
var coins := 0
var counts := [0,0]
var rewards := [12,18]
var guide := 0
var pins: Array[Dictionary] = []
var action := ""
var report := ""
var report_time := 0.0
var report_gold := false
var hold := 0.0
var arrow := Vector2.ZERO
var direction_text := ""
var balance_flash := 0.0
var closeup := false
var area := ""
var minimal := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

func say(words: String, earned := false) -> void:
	report = words
	report_time = 2.45
	report_gold = earned
	if earned: balance_flash = 1.6

func advance(delta: float) -> void:
	report_time = maxf(0.0, report_time - delta)
	balance_flash = maxf(0.0, balance_flash - delta)
	phase = fmod(phase + delta, TAU * 20.0)
	queue_redraw()

func _time(seconds: int) -> String:
	var h := floori(seconds / 3600.0)
	var m := floori(seconds / 60.0) % 60
	return ("%d:" % h if h > 0 else "") + "%02d:%02d" % [m, seconds % 60]

func _text(pos: Vector2, words: String, px: int, color: Color, width := -1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(face, pos, words, align, width, px, color)

func _coin(p: Vector2) -> void:
	draw_circle(p, 10, Color("af6828"), true, -1, true)
	draw_circle(p + Vector2(0,-1), 9.4, SUN, true, -1, true)
	draw_circle(p + Vector2(0,-1), 6.6, Color("e79735"), true, -1, true)
	Art.star(self, p + Vector2(0,-1), 5.5, Color("fff4be"))

func _clock(p: Vector2) -> void:
	draw_arc(p, 9, 0, TAU, 40, MINT, 1.6, true)
	draw_line(p,p+Vector2.from_angle(elapsed*TAU/60.0-PI/2)*6.3,MINT,1.4,true)
	draw_line(p,p+Vector2.from_angle(elapsed*TAU/3600.0-PI/2)*4.5,MINT,2.1,true)
	draw_circle(p,1.5,WHITE)

func _panel() -> void:
	var scale_factor := clampf((size.y-215.0)/207.0, .72, 1.0)
	var top := Vector2(size.x - 24.0 - 238 * scale_factor, 116)
	draw_set_transform(top, 0, Vector2.ONE * scale_factor)
	Art.box(self,Rect2(0,0,238,201),INK,10,SUN if balance_flash > 0 else Color("395665ba"))
	_coin(Vector2(22,24))
	_text(Vector2(40,30),str(coins) + " 金币",16,SUN,97)
	_clock(Vector2(149,24))
	_text(Vector2(164,30),_time(elapsed),14,WHITE,70)
	var caption := "今日居住奖励已领完" if capped else _time(remaining) + " 后获得 10 金币"
	_text(Vector2(14,54),caption,13,FAINT)
	_text(Vector2(150,54),"本次时长",12,FAINT,74,HORIZONTAL_ALIGNMENT_RIGHT)
	Art.box(self,Rect2(14,63,210,4),RULE,2)
	Art.box(self,Rect2(14,63,210 if capped else maxf(3,210.0*(1.0-remaining/900.0)),4),MINT,2)
	for i in 2:
		var y := 94 + i*29
		var complete: bool = counts[i] >= 3
		var ink := MINT if complete or guide == i+1 else WHITE
		_text(Vector2(15,y),["探索摆件","打扫房间"][i],14,ink)
		for n in 3:
			var p := Vector2(94+n*14,y-5)
			if n < counts[i]: Art.star(self,p,6.3,SUN if i else MINT)
			else: draw_arc(p,3.8,0,TAU,20,FAINT,1.2,true)
		_text(Vector2(140,y),"%d/3" % counts[i],14,ink)
		_text(Vector2(171,y),"已领" if complete else "+%d" % rewards[i],14,MINT if complete else SUN,52,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(14,135),Vector2(224,135),RULE,1.0)
	var note := ["I  寻找目标", "I  找灰尘", "I  收起指引"][guide] as String
	if counts == [3,3]: note = "明日再来"
	_text(Vector2(14,160),note,13,FAINT)
	_text(Vector2(121,160),"Y  " + area,13,MINT,103,HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Vector2(14,184),"O  造物",13,FAINT)
	_text(Vector2(77,184),"U  房间互动",13,MINT)
	_text(Vector2(153,184),"F2  精简",13,FAINT,71,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_set_transform(Vector2.ZERO)

func _bubble(at: Vector2, words: String, ink: Color, px := 15) -> void:
	var w := minf(size.x-24.0,face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+32)
	var x := clampf(at.x-w*.5,12,size.x-w-12)
	var y := clampf(at.y-17,7,size.y-41)
	Art.box(self,Rect2(x,y,w,34),INK,17,Color(ink,.53))
	_text(Vector2(x+10,y+22),words,px,ink,int(w-20),HORIZONTAL_ALIGNMENT_CENTER)

func _closeup_header() -> void:
	Art.box(self,Rect2(16,16,194,39),INK,11)
	_coin(Vector2(36,36))
	_text(Vector2(53,41),str(coins),16,SUN,61)
	_text(Vector2(101,41),"探索  %d / 3" % counts[0],15,WHITE)
	Art.box(self,Rect2(size.x-166,16,150,39),INK,11)
	_text(Vector2(size.x-151,41),"Esc   返回房间",15,WHITE)
	if report_time > 0.0 and (report_gold or action.is_empty() or report_time > 1.35):
		_bubble(Vector2(size.x*.5,41),report,SUN if report_gold else MINT,15)
	elif not action.is_empty():
		_bubble(Vector2(size.x*.5,41),action,WHITE,15)

func _draw() -> void:
	if not face or size.x < 100: return
	if closeup:
		_closeup_header()
		return
	var mid := size*.5
	for pin in pins:
		var p: Vector2 = pin.pos
		var ink := SUN if pin.dust else MINT
		if pin.done: ink = FAINT
		var wave := .5+.5*sin(phase*3.7)
		var rad := (10.0 if pin.focus else 7.0) + wave*1.7
		draw_circle(p,rad,Color("081d2fc9"),true,-1,true)
		draw_arc(p,rad,0,TAU,30,Color(ink,.82),1.45,true)
		Art.star(self,p,rad*.72,ink)
		if pin.focus:
			draw_arc(p,rad+3.5+wave*3,0,TAU,40,Color(ink,.6-wave*.48),1.6,true)
		elif not pin.caption.is_empty() and p.y > 146 and p.x < size.x - 240:
			_bubble(p+Vector2(0,-31),pin.caption,ink,13)
	if arrow != Vector2.ZERO:
		var a := mid + arrow * minf(size.y*.23,size.x*.18)
		draw_circle(a,17,INK,true,-1,true)
		var tint := SUN if guide == 2 else MINT
		draw_colored_polygon(PackedVector2Array([a+arrow*11,a-arrow.rotated(.72)*10,a-arrow*3,a-arrow.rotated(-.72)*10]),tint)
		_bubble(a+Vector2(0,-36),direction_text,tint,13)
	if not minimal: _panel()
	if hold > 0:
		draw_arc(mid,27,0,TAU,64,INK,6,true)
		draw_arc(mid,27,-PI*.5,-PI*.5+hold*TAU,64,SUN,4,true)
	var below := minf(mid.y+62,size.y-153)
	if report_time > 0.0:
		_bubble(Vector2(mid.x,below-8*minf(1,(2.45-report_time)*4)),report,SUN if report_gold else MINT,16)
	elif not action.is_empty():
		_bubble(Vector2(mid.x,below),action,SUN if hold > 0 else WHITE)
