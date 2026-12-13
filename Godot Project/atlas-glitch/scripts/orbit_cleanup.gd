extends Node3D
var game: Node3D
var display: Node2D
var viewport: SubViewport
var screen: MeshInstance3D
var active := false
var finished := false
var total := 0
const COINS_PER_TARGET := 5
const PRICES := [0,30,60]
const WEAPONS := ["脉冲","双环离子","日冕"]
const PULSE_RADIUS := [5.,16.,32.]
var coins := 0
const SPLASH_RADIUS := 165.0
var equipped := 0
var tier := 0
var cleared := 0
const ROUND_SECONDS := 30.0
const RETRY_RECT := Rect2(274,389,224,54)
const LEAVE_RECT := Rect2(526,389,224,54)
var remaining := ROUND_SECONDS
var elapsed := 0.0
var heat := 0.0
var cooldown := 0.0
var flash := 0.0
var status := "瞄准陨石，左键清理"
var aim := Vector2(512,320)
var targets: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var save_path := "user://orbit_cleanup_v001.json"
var rng := RandomNumberGenerator.new()
func level() -> int:
	var result:=1
	for threshold in [10,25,50,90]:
		if total>=threshold: result+=1
	return result
func _ready():
	game=get_parent()
	name="OrbitCleanup"
	save_path=game.orbit_save_path
	rng.randomize()
	_load_progress()
	viewport=SubViewport.new()
	viewport.size=Vector2i(1024,640)
	viewport.disable_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(viewport)
	display=load("res://scripts/orbit_cleanup_screen.gd").new()
	display.controller=self
	viewport.add_child(display)
	screen=MeshInstance3D.new()
	screen.name="CanopyMissionScreen"
	game.cockpit.add_child(screen)
	# A gently curved panel on the inside of the closed front cover.
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in 32:
		var left:=float(segment)/32
		var right:=float(segment+1)/32
		for uv in [Vector2(left,0),Vector2(left,1),Vector2(right,1),Vector2(left,0),Vector2(right,1),Vector2(right,0)]:
			var x:float=(uv.x-.5)*1.23
			surface.set_uv(uv)
			surface.add_vertex(Vector3(x,1.46+(.5-uv.y)*.77,-.89-.14*(1-pow(x/.615,2))))
	surface.generate_normals()
	screen.mesh=surface.commit()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture=viewport.get_texture()
	mat.no_depth_test=true
	screen.material_override=mat
	screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.hide()
func can_play() -> bool:
	return game.world==1 and game.seated and not game.canopy_open and not game.canopy_animation.is_playing()
func begin_round():
	finished=false
	cleared=0
	remaining=ROUND_SECONDS
	aim=Vector2(512,320)
	flash=0
	heat=0
	cooldown=0
	targets.clear()
	bursts.clear()
	for i in 12:
		var col:=i%4
		var row:=i/4
		targets.append({"shape":i%3,"hp":2,"home":Vector2(160+col*225,170+row*130),"pos":Vector2(160+col*225,170+row*130),"radius":rng.randf_range(17,24),"spin":rng.randf_range(0,TAU),"phase":rng.randf_range(0,TAU)})
	status="瞄准陨石，左键清理"
func fire():
	if not active or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:return
	if finished:
		if RETRY_RECT.has_point(aim):
			begin_round()
		elif LEAVE_RECT.has_point(aim):
			if game.leave_cockpit():
				game.toggle_canopy()
			else:
				status = "舱口被挡住，请腾出通道后再试"
		return
	if cooldown>0:return
	if heat>.86:
		status="武器散热中，请稍候"
		return
	cooldown=shot_interval()
	heat=minf(1,heat+.18)
	flash=.14
	var hit:=-1
	for i in targets.size():
		if aim.distance_to(targets[i].pos)<=targets[i].radius+PULSE_RADIUS[equipped]:
			hit=i
			break
	if hit<0:
		status="未命中 · 调整瞄准后再射击"
		return
	var previous:=level()
	var impact: Vector2 = targets[hit].pos
	var destroyed := 0
	var blast := equipped == 2
	for i in range(targets.size()-1,-1,-1):
		var damage := 0
		if i == hit: damage = 1 if equipped == 0 else 2
		elif blast and impact.distance_to(targets[i].pos) <= SPLASH_RADIUS: damage = 1
		if damage == 0: continue
		targets[i].hp -= damage
		if targets[i].hp <= 0:
			targets.remove_at(i)
			destroyed += 1
	bursts.append({"pos":impact,"life":1.0,"blast":blast})
	if destroyed == 0:
		status = "陨石已击裂 · 再次命中即可击碎"
		return
	cleared += destroyed
	total += destroyed
	coins += destroyed*COINS_PER_TARGET
	status = "清理 ×%d · 金币 +%d" % [destroyed,destroyed*COINS_PER_TARGET]
	if level()>previous: status += " · 维护等级提升"
	_save_progress()
	if targets.is_empty(): finish_round()
func finish_round():
	finished = true
	aim = Vector2(512,356)
	status = ""
	display.queue_redraw()

func aim_relative(relative: Vector2):
	aim=(aim+relative*1.25).clamp(Vector2(36,110),Vector2(988,535))
func _process(delta):
	var next:=can_play()
	if next!=active:
		active=next
		screen.visible=active
		viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
		game.hud.get_parent().visible=not active
		if active:
			game.yaw=game.cockpit.rotation.y
			game.pitch=0
			begin_round()
		else:_save_progress()
	if not active:return
	if finished:
		display.queue_redraw()
		return
	elapsed+=delta
	cooldown=maxf(0,cooldown-delta)
	heat=maxf(0,heat-delta*(.22+.04*(level()-1)))
	flash=maxf(0,flash-delta)
	if not finished:
		remaining=maxf(0,remaining-delta)
		if remaining==0:
			finish_round()
			_save_progress()
	for d in targets:d.pos=d.home+Vector2(sin(elapsed*.5+d.phase)*28,cos(elapsed*.37+d.phase)*13)
	for b in bursts:b.life-=delta*1.8
	bursts=bursts.filter(func(b):return b.life>0)
	display.queue_redraw()
func shot_interval() -> float:
	var interval := maxf(.12,.27-(level()-1)*.025)
	return interval * [1.,.75,.6][equipped]

func purchase_upgrade() -> bool:
	if tier >= WEAPONS.size()-1: return false
	var price: int = PRICES[tier+1]
	if coins < price: return false
	if not _write_progress(coins-price,tier+1,tier+1): return false
	coins -= price
	tier += 1
	equipped = tier
	return true

func equip(index: int) -> bool:
	if index < 0 or index > tier: return false
	if not _write_progress(coins,tier,index): return false
	equipped = index
	return true

func _load_progress():
	if not FileAccess.file_exists(save_path):return
	var data=JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if data is Dictionary and data.get("version",0)==1:
		total=clampi(int(data.get("recovered",0)),0,1000000)
		coins=maxi(0,int(data.get("coins",total*COINS_PER_TARGET)))
		tier=clampi(int(data.get("tier",int(bool(data.get("upgraded",false))))),0,2)

		equipped=clampi(int(data.get("equipped",tier)),0,tier)

func _save_progress():
	_write_progress(coins,tier,equipped)

func _write_progress(balance: int, equipment_tier: int, active_tier: int) -> bool:
	var file=FileAccess.open(save_path+".tmp",FileAccess.WRITE)
	if file==null:
		status="存档写入失败，本次进度暂留内存"
		return false
	file.store_string(JSON.stringify({"version":1,"recovered":total,"coins":balance,"tier":equipment_tier,"equipped":active_tier}))
	file.close()
	var error=DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path+".tmp"),ProjectSettings.globalize_path(save_path))
	if error!=OK:status="存档替换失败，本次进度暂留内存"
	return error==OK
