extends Node2D
var controller: Node
var font = ThemeDB.fallback_font
const CYAN := Color("#83e7f1")
const AMBER := Color("#ffd18a")
const INK := Color("#23323d")
const SKY := preload("res://ui/low_orbit_earth_v001.png")
const ROCKS := [
	[preload("res://ui/asteroid_v001.png"), preload("res://ui/asteroid_cracked_v001.png")],
	[preload("res://ui/asteroid_round_v001.png"), preload("res://ui/asteroid_round_cracked_v001.png")],
	[preload("res://ui/asteroid_bilobe_v001.png"), preload("res://ui/asteroid_bilobe_cracked_v001.png")],
]
const WEAPON_ART := [preload("res://ui/orbit_pulse_v001.png"), preload("res://ui/orbit_ion_v001.png"), preload("res://ui/orbit_corona_v001.png")]
var silver := StyleBoxFlat.new()
var graphite := StyleBoxFlat.new()

var result_base := result_surface("#ccd4dc",24,9)
var result_tile := result_surface("#edf1f4",15,3)
var result_action := result_surface("#283440",15,3)
var result_hover := result_surface("#476379",15,4)

func result_surface(tint: String, radius: int, depth: int) -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(tint)
	plate.set_corner_radius_all(radius)
	plate.set_border_width_all(1)
	plate.border_color = plate.bg_color.lightened(.25)
	plate.shadow_size = depth
	plate.shadow_offset = Vector2(0,depth*.65)
	plate.shadow_color = Color(.04,.07,.11,.23)
	return plate

func _ready():
	silver.bg_color = Color("#c2cdd6")
	graphite.bg_color = Color("#192733ed")
	for plate in [silver,graphite]:
		plate.set_corner_radius_all(11)
		plate.set_border_width_all(1)
		plate.border_color = Color("#748996")

func text_at(at:Vector2, words:String, size:int=22, color:Color=CYAN):
	draw_string(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
func _draw():
	if controller==null:return
	var c=controller
	draw_rect(Rect2(0,0,1024,640),Color.BLACK)
	draw_texture_rect(SKY,Rect2(0,40,1024,600),false,Color(.75,.81,.89))
	if c.finished:
		draw_result(c)
		return
	for rock in c.targets:
		var cracked: bool = rock.hp == 1
		var diameter: float = rock.radius*2.5
		draw_set_transform(rock.pos,rock.spin+c.elapsed*.15,Vector2.ONE)
		draw_texture_rect(ROCKS[rock.shape][int(cracked)],Rect2(-Vector2.ONE*diameter*.5,Vector2.ONE*diameter),false)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		if cracked and c.aim.distance_to(rock.pos) <= rock.radius+32:
			text_at(rock.pos+Vector2(rock.radius+12,-10),"已击裂",16,AMBER)
	for blast in c.bursts:
		if blast.blast:
			draw_arc(blast.pos,maxf(2.,(1-blast.life)*c.SPLASH_RADIUS),0,TAU,72,Color(1,.76,.32,blast.life),4,true)
		draw_arc(blast.pos,12+(1-blast.life)*65,0,TAU,28,Color(.4,1,.8,blast.life),2,true)
	if c.flash>0:
		var energy: Color = [Color("#72efe8"),Color("#ac90ff"),Color("#ffce67")][c.equipped]
		energy.a = clampf(c.flash/.14,0,1)
		draw_line(Vector2(512,565),c.aim,energy,2+c.equipped*3,true)
		draw_circle(c.aim,c.PULSE_RADIUS[c.equipped],Color(energy,energy.a*.48))

	var col=AMBER if c.heat>.85 else CYAN
	draw_arc(c.aim,15,0,TAU,32,col,1.5,true)
	for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]: draw_line(c.aim+v*20,c.aim+v*27,col,2,true)
	draw_style_box(silver,Rect2(16,15,992,63))
	text_at(Vector2(36,54),"ATLAS  /  陨石清理",23,INK)
	text_at(Vector2(310,54),"本轮  %02d / 12" % c.cleared,20,INK)
	for i in 12:
		draw_circle(Vector2(464+i*13,47),4,INK if i<c.cleared else Color("#8d9ca8"))
	var seconds := ceili(c.remaining)
	text_at(Vector2(673,57),"%02d:%02d" % [seconds/60,seconds%60],33,INK)
	text_at(Vector2(838,54),"金币  %d" % c.coins,21,INK)
	draw_style_box(graphite,Rect2(16,545,992,78))
	draw_texture_rect(WEAPON_ART[c.equipped],Rect2(30,559,105,36),false)
	text_at(Vector2(146,573),c.WEAPONS[c.equipped],20,Color.WHITE)
	text_at(Vector2(146,603),"热量",15,Color("#a3b7c6"))
	for i in 10:
		draw_rect(Rect2(185+i*9,594,7,8),col if i<ceili(c.heat*10) else Color("#46535f"))
	text_at(Vector2(306,574),c.status,18,AMBER)
	text_at(Vector2(306,604),"鼠标瞄准    左键射击    F 开舱    Tab 切房",16,Color("#a3b7c6"))
	text_at(Vector2(820,573),"维护  Lv.%d" % c.level(),18,Color.WHITE)
	text_at(Vector2(820,603),"累计回收  %d" % c.total,17,Color("#a3b7c6"))

func draw_result(c):
	draw_style_box(result_base,Rect2(238,124,548,350))
	text_at(Vector2(274,168),"ATLAS",23,INK)
	text_at(Vector2(358,167),"ORBIT  /  轨道观星站",16,Color("#465968"))
	draw_line(Vector2(274,184),Vector2(750,184),Color("#a5b1be"),1)
	text_at(Vector2(274,236),"区域清理完成" if c.cleared==12 else "时间到 · 本轮结束",31,INK)
	draw_texture_rect(WEAPON_ART[c.equipped],Rect2(605,194,140,46),false)
	for i in 2:
		var x := 274 + i*252
		draw_style_box(result_tile,Rect2(x,258,224,75))
		text_at(Vector2(x+16,284),["已清理陨石","本轮金币"][i],16,Color("#526574"))
		text_at(Vector2(x+16,318),["%d / 12" % c.cleared,"+%d" % (c.cleared*c.COINS_PER_TARGET)][i],28,INK)
	text_at(Vector2(274,365),c.status if not c.status.is_empty() else "用时 %d 秒    ·    维护 Lv.%d" % [ceili(c.ROUND_SECONDS-c.remaining),c.level()],17,INK)
	for i in 2:
		var rect: Rect2 = [c.RETRY_RECT,c.LEAVE_RECT][i]
		var hovered := rect.has_point(c.aim)
		var style := result_action if i==0 else result_tile
		draw_style_box(result_hover if hovered else style,rect)
		draw_string(font,rect.position+Vector2(0,35),["再来一次","离开驾驶舱"][i],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,22,Color.WHITE if hovered or i==0 else INK)
	var tip: Vector2 = c.aim
	var pointer := PackedVector2Array([tip,tip+Vector2(3,20),tip+Vector2(8,13),tip+Vector2(16,12)])
	draw_colored_polygon(pointer,INK)
	pointer.append(tip)
	draw_polyline(pointer,Color.WHITE,1.5,true)
