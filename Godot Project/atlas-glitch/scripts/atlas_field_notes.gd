extends Control
## Each spread belongs to one resident. Left and right pages share an actual
## book gutter, paper stack and turning leaf. Text remains vector type.
const Plates = preload("res://scripts/atlas_journal_plates.gd")
const BOOKS := ["回游手记","轨道值班簿","树下日记"]
const AUTHORS := ["Luna","Orion","Miu"]
const DYES := [Color("196267"),Color("425787"),Color("426c50")]
const DARK := Color("393d36")
const FAINT := Color("87745a")
const ENTRIES := [
	[
		["一盏小灯","潮汐历  04 月 12 日   ·   夜",
		"熄灯前，缸里还剩三点颜色。\n一尾藏在石头旁，一尾悬在半空，\n还有一尾，把鼻尖贴上了玻璃。\n\n我把台灯调暗了一格。原来它们\n也会凑近看我。\n\n今晚，留一盏灯等它们回来。",
		"三位房客","我用颜色记住它们，也用游姿。"],
		["鲸的影子","潮汐历  04 月 17 日   ·   涨潮",
		"一片影子掠过桌上的纸。抬头时，\n窗里只剩下半截尾巴。\n\n我贴着玻璃，悄悄数到四十七。\n那道白色的弧线果然又绕回来了。\n\n下次，得给它多让出一点窗户。",
		"第四十七拍","从床边望过去，正好看得见。"],
		["潮声来信","潮汐历  04 月 21 日   ·   清晨",
		"收音机调到第三个台，沙沙声里\n忽然响起四个音。\n\n我把一枚空贝壳扣在耳朵上，试着\n跟它唱了一遍。小鱼散开，又慢慢\n围到了我这边。\n\n给这首小曲取名叫《到家》。",
		"灯塔岛来电","旋钮转过三次，又是熟悉的旋律。"],
	],
	[
		["日出之前","值班日  031   ·   05:48",
		"我把椅子转向舷窗，等地球边上\n那条蓝线亮起来。\n\n一小片金光先爬上了茶几，接着\n是我的鞋尖。\n\n下一次日出，想请住在海底的\n朋友也坐在这里。",
		"晨昏线","玻璃上有一道被我画歪的轨迹。"],
		["折起的翅膀","值班日  032   ·   09:10",
		"那颗小卫星，平时把翅膀叠得\n整整齐齐。\n\n我伸手一点，它就在唱机旁边\n展开了一小片蓝色。\n\n如果能寄一片阳光下去，海底的\n珊瑚会开花吗？",
		"桌面飞行员","一双太阳翼，和一盏小信号灯。"],
		["一面黑胶","值班日  034   ·   21:07",
		"唱针落下，窗外刚好掠过一缕\n青绿色的光。\n\n这一面唱完，我把最后四个音发给\n灯塔岛。信号向下，穿过云海，\n沉进了蓝色的夜。\n\n不知道谁会先听见。",
		"给灯塔岛","末尾的四个音，留给另一间屋子。"],
	],
	[
		["树的书签","花期  05 月 03 日   ·   晴",
		"今天在旧书里找到一片花瓣。\n它薄得透光，我不敢把它翻过来。\n\n树洞里传来两声轻响。抬头一看，\n风铃在树枝上摇，明明窗还关着。\n\n也许是树在替我翻页。",
		"记忆风铃","最短的那一根，总是最后响。"],
		["多放一只杯子","花期  05 月 06 日   ·   小雨",
		"雨点敲窗的时候，茶壶刚好开了。\n一朵小花沿着壶嘴滑进了杯里。\n\n我在沙发上挪出一个位置，把毯子\n叠好，给客人留了一半。\n\n那杯茶凉了也没关系。再泡一壶，\n就又能闻一次花香。",
		"两人份的午后","把杯口朝着窗，能装下一小片云。"],
		["借来的天气","花期  05 月 09 日   ·   多云",
		"书桌上的蓝色小球，摸起来比\n清晨的玻璃还凉。\n\n我轻轻碰了一下，阳光躲到云后。\n再碰一下，细雨落在了窗上。\n\n第三次，我选了晴天。海底的朋友\n今天要晒她的手记。",
		"三种天空","太阳、云和雨，都藏在一只球里。"],
	],
]

var room := 0
var spread := 0
var seen := 0
var face: Font
var heading: Font
var turn := 1.
var direction := 1
var reveal := 1.
var _next := 0

func open(index: int, stamps: int, regular: Font, bold: Font) -> void:
	room=index
	spread=0
	seen=stamps
	face=regular
	heading=bold
	turn=1.
	reveal=0.
	pivot_offset=size*.5
	mouse_filter=MOUSE_FILTER_IGNORE
	_process(0.)


func flip(step: int) -> void:
	if turn < .92: return
	_next = clampi(spread+step,0,2)
	if _next==spread: return
	direction=signi(step)
	turn=0.
	set_process(true)


func _process(dt: float) -> void:
	if not face: return
	reveal=minf(1.,reveal+dt*2.9)
	var open_at:=smoothstep(0.,1.,reveal)
	scale=Vector2(.43+.57*open_at,.67+.33*open_at)
	modulate.a=smoothstep(0.,.45,reveal)
	if turn<1.:
		turn=minf(1.,turn+dt*2.6)
		if turn>=.5: spread=_next
	queue_redraw()
	if turn>=1. and reveal>=1.: set_process(false)


func _text(p: Vector2, words: String, px: int, dye: Color, heavy:=false, width:=370., align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(heading if heavy else face,p,words,align,width,px,dye)


func _paper(rect: Rect2, tint: Color, corner: int) -> void:
	var edge:=StyleBoxFlat.new()
	edge.bg_color=tint
	edge.set_corner_radius_all(corner)
	draw_style_box(edge,rect)


func _draw() -> void:
	if not face: return
	var ink: Color = DYES[room]
	var words: Array = ENTRIES[room][spread]
	for i in range(7,0,-1):
		_paper(Rect2(-i*.95,6+i*.88,908+i*1.9,464+i*.96),Color(0,0,0,.075),15)
	_paper(Rect2(0,0,908,470),ink.darkened(.34),12)
	_paper(Rect2(6,5,896,460),ink,9)
	for i in 4:
		_paper(Rect2(12+i*1.7,15-i,884-i*3.4,442-i*.8),Color("b49d79").lerp(Color("f6dfb8"),i*.26),6)
	_paper(Rect2(18,10,436,442),Color("faf2da"),5)
	_paper(Rect2(454,10,436,442),Color("fff6df"),5)
	var randos:=RandomNumberGenerator.new()
	randos.seed=2305
	for i in 1300:
		draw_circle(Vector2(randos.randf_range(20,888),randos.randf_range(13,449)),randos.randf_range(.15,.82),Color(.36,.18,.04,.05))
	for j in 46:
		var a:float=.21*exp(-j*.091)
		for side in [-1,1]:
			draw_line(Vector2(454+j*side,12),Vector2(454+j*side,451),Color(.26,.13,.04,a),1.)
	for i in 13:
		var y:=48+i*31.
		draw_line(Vector2(450,y),Vector2(458,y+1.6),Color("af8964"),1.35,true)
	for k in 2:
		draw_line(Vector2(54+438*k,66),Vector2(412+438*k,66),Color(ink,.34),1.2)
		draw_line(Vector2(54+438*k,403),Vector2(412+438*k,403),Color(ink,.23),1.)
	_text(Vector2(54,50),BOOKS[room]+"     /     "+AUTHORS[room],15,ink,true)
	_text(Vector2(54,50),"%02d  /  03" % (spread+1),14,FAINT,false,358,HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Vector2(54,110),words[0],27,DARK,true)
	_text(Vector2(55,138),words[1],14,FAINT)
	for i in 8:
		draw_line(Vector2(54,184+29*i),Vector2(412,184+29*i),Color(ink,.11),1.)
	var n:=0
	for s in words[2].split("\n"):
		_text(Vector2(55,178+n*29),s,18,DARK)
		n+=1
	_text(Vector2(54,431),"%02d"% (spread*2+1),15,FAINT)
	_text(Vector2(493,50),"随手画下的风景",15,ink,true)
	draw_colored_polygon(PackedVector2Array([Vector2(805,5),Vector2(836,5),Vector2(836,75),Vector2(820,63),Vector2(805,75)]),Color("b65a47"))
	draw_line(Vector2(810,9),Vector2(810,64),Color("f6bd90"),1.)
	draw_set_transform(Vector2(497,77))
	Plates.draw_plate(self,room,spread)
	draw_set_transform(Vector2.ZERO)
	_text(Vector2(493,312),words[3],21,ink,true,355,HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(493,344),words[4],16,DARK,false,355,HORIZONTAL_ALIGNMENT_CENTER)
	if room==0 and spread==0:
		_text(Vector2(494,383),"鱼缸观察    %d  /  3"%seen,15,ink,true,355,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_text(Vector2(493,382),"·     A T L A S     ·",13,FAINT,false,355,HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(492,431),"%02d"% (spread*2+2),15,FAINT,false,358,HORIZONTAL_ALIGNMENT_RIGHT)
	if turn<1.:
		var t:=smoothstep(0.,1.,turn)
		var edge:=cos(t*PI)*direction
		var extent:=430.*edge
		var arch:=26.*sin(PI*t)
		var from:=Vector2(454,11)
		var to:=Vector2(454+extent,11-arch)
		var foot:=Vector2(454+extent,451-arch*.24)
		if absf(extent)>1.:
			draw_colored_polygon(PackedVector2Array([from,to,foot,Vector2(454,451)]),Color("fff5d9").darkened(.14*absf(sin(t*PI))))
			for j in 9:
				var y:=.24+j*.078
				draw_line(from.lerp(Vector2(454,451),y)+Vector2(.08*extent,0),to.lerp(foot,y)-Vector2(.08*extent,0),Color(ink,.12),1.)
			draw_line(to,foot,Color("c7a374"),1.2,true)
