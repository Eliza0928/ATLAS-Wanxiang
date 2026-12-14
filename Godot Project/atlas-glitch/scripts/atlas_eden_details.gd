extends Node3D
## The original Eden tea pedestal is 0.45 m high, centred on (0.10, -1.25).
## The cup is fixed and the original teapot returns here after pouring.
const SPRING := Vector3(-0.113, 0.450, -1.211)
const BLOOM := Vector3(0.235, 0.450, -1.402)
const CUP := Vector3(0.300, 0.480, -1.150)
const LEAF_TIP := Vector3(-0.104, 0.579, -1.189)
const SPRING_MODEL := "res://models/eden_rain_spring_v001.glb"
const SPRING_YAW := 0.0
# Normalized to the fitted model, measured from the centre of the base.
const OUTLET := Vector3(.0637, .4523, .2303)
const POOL_HEIGHT := .19
const TEA := CUP + Vector3(0, 0.029, 0)
const HEART := BLOOM + Vector3(0.006, 0.134, 0.013)
const JADE := Color("347c69")
const LEAF := Color("a0cc60")
const PETAL := Color("f87784")
const ROSE := Color("bc3e63")
const PEARL := Color("fff0c1")
const GOLD := Color("edac48")
const DEW := Color("6fe4dc")

var anchors: Array[Dictionary] = []
var eye := Vector3(0.116, 0.786, -0.858)
var aim := Vector3(0.099, 0.554, -1.252)
var _brush: SurfaceTool
var _drops: Array[Node3D] = []
var _rings: Array[Node3D] = []
var _outlet := LEAF_TIP
var _pool := LEAF_TIP + Vector3(.005, -.097, .004)
var _corolla: Array[Node3D] = []
var _steam: Array[Node3D] = []
var _petals: Array[Node3D] = []
var _clock := 0.0
var _rain := 12.0
var _flower := 12.0
var _tea := 12.0
var _brew: MeshInstance3D


func setup() -> void:
	if not anchors.is_empty():
		return
	anchors = [
		{"id":"rain_spring", "title":"接雨叶泉", "verb":"引一阵雨", "kind":6,
			"point": SPRING + Vector3(0, 0.111, 0), "span":0.19},
		{"id":"rain_bloom", "title":"朝露莲", "verb":"唤醒花苞", "kind":3,
			"point": HEART, "span":0.15},
		{"id":"tea_cup", "title":"树下茶杯", "verb":"沏花茶", "kind":4,
			"point": CUP, "span":0.12},
	]
	_begin()
	_spring()
	_bud()
	_tea_mat()
	_seedlings()
	_finish("TeaGarden")
	_moving_parts()
	_process(0.0)


func touch(id: String) -> String:
	match id:
		"rain_spring":
			_rain = 0.0
			return "露水顺着叶尖落进了小池。"
		"rain_bloom":
			_flower = 0.0
			return "花瓣一层一层地展开了。"
		"tea_cup":
			_tea = 0.0
			return "茶香里多了一点花香。"
	return ""


func _process(delta: float) -> void:
	if _drops.is_empty():
		return
	_clock += delta
	_rain += delta
	_flower += delta
	_tea += delta
	var fullness := smoothstep(0,.6,_tea)
	_brew.position.y = TEA.y - .017 + .010 * fullness
	_brew.scale = Vector3.ONE * (.83+.17*fullness)
	_brew.rotation.y = fullness*1.65 + .04*sin(_clock*1.2)
	# A slow drip is always visible. Touching the basin adds a short shower.
	for i in _drops.size():
		var t := fposmod(_clock, 2.15) if i == 0 else _rain - (i - 1) * 0.19
		var fall := clampf((t - 0.12) / 0.31, 0.0, 1.0)
		var drop := _drops[i]
		drop.visible = t >= 0.0 and t < 0.43
		if drop.visible:
			drop.position = _outlet + (_pool - _outlet) * Vector3(fall, fall * fall, fall)
			var growth := 0.18 + 0.82 * smoothstep(0.0, 0.13, t)
			drop.scale = Vector3(1, 1.25 + fall, 1) * growth
		var ripple := _rings[i]
		var u := (t - 0.43) / 0.53
		ripple.visible = u >= 0 and u < 1
		if ripple.visible:
			var reach := 0.08 + 0.92 * u
			ripple.scale = Vector3(reach, 1.0 - u, reach)
			ripple.position.y = _pool.y + .001 - .0021 * u
	for i in _corolla.size():
		var t := _flower - i * 0.12
		var opening := smoothstep(0, 0.76, t) * (1.0 - smoothstep(4.3, 5.7, t))
		var amount := 0.58 + 0.42 * opening
		_corolla[i].scale = Vector3(amount, 1.08 - opening * 0.75, amount)
		_corolla[i].rotation.y = opening * (0.14 if i == 0 else -0.17)
	for i in _steam.size():
		var t := _tea - i * 0.34
		var swirl := _steam[i]
		swirl.visible = t >= 0.0 and t < 2.8
		if swirl.visible:
			var amount := maxf(0.01, sin(PI * t / 2.8))
			swirl.position.y = TEA.y + t * 0.037
			swirl.rotation.y = i * 2.1 + t * 1.9
			swirl.scale = Vector3(amount, amount, amount)
	for i in _petals.size():
		var t := (_tea - i * 0.11) / 2.1
		var petal := _petals[i]
		petal.visible = t >= 0 and t < 1
		if petal.visible:
			var angle := 2.4 * i + t * 6.8
			var r := 0.014 + 0.034 * sin(PI * t)
			petal.position = TEA + Vector3(r * cos(angle), 0.119 * sin(PI * t), r * sin(angle))
			petal.rotation = Vector3(0.6 * sin(angle), -angle, 0.45 * cos(angle * 1.5))
			petal.scale = Vector3.ONE * maxf(0.02, sin(PI * t))


func _fit_spring() -> bool:
	if not ResourceLoader.exists(SPRING_MODEL): return false
	var scene := load(SPRING_MODEL) as PackedScene
	if not scene or not scene.can_instantiate(): return false
	var source := scene.instantiate()
	var fountain := source as Node3D
	if not fountain:
		if source: source.free()
		return false
	add_child(fountain)
	var box := AABB()
	var local := global_transform.affine_inverse()
	var parts := fountain.find_children("*","MeshInstance3D",true,false)
	if fountain is MeshInstance3D: parts.append(fountain)
	for part: MeshInstance3D in parts:
		if not part.mesh: continue
		var bounds := local * part.global_transform * part.get_aabb()
		box = box.merge(bounds) if box.has_surface() else bounds
	if not box.is_finite() or not box.has_volume():
		fountain.free()
		return false
	# Keep the bowl circular and within the tea pedestal's footprint.
	var factor := minf(.154 / maxf(box.size.x,box.size.z), .187 / box.size.y)
	var size := box.size * factor
	if minf(size.x, size.z) < .10 or size.y < .085:
		fountain.free()
		return false
	var yaw := Basis(Vector3.UP, SPRING_YAW)
	var align := yaw * Basis.from_scale(Vector3.ONE * factor)
	var foot := box.get_center()
	foot.y = box.position.y
	fountain.name = "RainSpring"
	fountain.transform = Transform3D(align, SPRING - align * foot) * fountain.transform
	_outlet = SPRING + yaw * (size * OUTLET)
	_pool = SPRING + yaw * (size * Vector3(OUTLET.x, POOL_HEIGHT, OUTLET.z))
	# The imported bowl is hollow. Fit the water just inside its measured rim,
	# leaving the animated ripples slightly above the surface.
	var centre := SPRING + yaw * (size * Vector3(.006,POOL_HEIGHT,0))
	_vessel(centre, [Vector2(0,-.002), Vector2(.469,-.002), Vector2(.472,-.0012),
		Vector2(0,-.0012)], Color("348d95"), Color("67cfc5"), 64, Vector3(size.x,1,size.z))
	return true


func _spring() -> void:
	if _fit_spring(): return
	# A glazed, footed bowl with a gold lip and a pool set just inside it.
	_vessel(SPRING, [Vector2(.032, 0), Vector2(.034,.005), Vector2(.031,.008),
		Vector2(.058,.016), Vector2(.070,.030), Vector2(.072,.037), Vector2(.069,.037),
		Vector2(.066,.032)], Color("2e6467"), Color("9edfc9"))
	_ring(SPRING + Vector3.UP * .037, .070, .0016, GOLD)
	_ring(SPRING + Vector3.UP * .005, .034, .001, GOLD)
	_oval(SPRING + Vector3.UP * .030, Vector3(.0665, .0019, .0665), Color("3aadb0"))
	# Leaves grow out of the left bank and arch inward above the pool.
	for i in 7:
		var a := 1.91 + i * .39
		var p := SPRING + Vector3(.051 * cos(a), .033, .051 * sin(a))
		_oval(p, Vector3(.016, .009 + .004 * cos(i * 1.8), .012), JADE.lerp(LEAF, .4 + .25 * cos(i)))
		if i % 2 == 0:
			_blade(p, Vector3(.034 * cos(a), .041, .026 * sin(a)), .013, .021, JADE, LEAF)
			_dew(p + Vector3(0,.011,0), .004)
	var base := SPRING + Vector3(-.046,.026,-.017)
	var bent := SPRING + Vector3(-.041,.137,-.022)
	_twig(base, SPRING + Vector3(-.081,.125,-.036), bent, .0041, JADE)
	_blade(bent, LEAF_TIP - bent, .030, .016, JADE, LEAF)
	_blade(bent, Vector3(-.039,.044,-.016), .018, .012, JADE, LEAF)
	_blade(bent, Vector3(.025,.052,-.038), .024, .017, JADE, LEAF)
	_dew(bent + Vector3(-.020,.041,-.008), .005)
	_dew(bent + Vector3(.016,.019,.013), .0045)
	_dew(LEAF_TIP, .004)
	for i in 5:
		var a := TAU * i / 5.0
		_blade(SPRING + Vector3(-.046,.049,.017), Vector3(.018 * cos(a), .008, .018 * sin(a)),
			.006, -.002, GOLD, PEARL)
	_oval(SPRING + Vector3(-.046,.052,.017), Vector3.ONE * .005, GOLD)


func _bud() -> void:
	_vessel(BLOOM, [Vector2(.033,0), Vector2(.045,.005), Vector2(.048,.020),
		Vector2(.037,.043), Vector2(.029,.049), Vector2(.031,.054), Vector2(.025,.054),
		Vector2(.023,.041), Vector2(0,.041)], Color("914c47"), Color("f6c485"))
	for h in [.010,.013,.052]:
		_ring(BLOOM + Vector3.UP * h, .046 if h < .02 else .030, .0013, GOLD)
	var root := BLOOM + Vector3.UP * .048
	_twig(root, BLOOM + Vector3(-.021,.114,.014), HEART, .0038, JADE)
	for i in 7:
		var a := i * TAU / 7.0
		var length := .060 + .012 * sin(2.8 * i)
		_blade(root, Vector3(cos(a) * length, .029 + .021 * cos(i * 3.7), sin(a) * length),
			.019, .025, JADE, LEAF)
	_oval(HEART + Vector3.UP * .009, Vector3(.015,.014,.015), GOLD)
	for i in 11:
		var stem := HEART + Vector3(.013 * cos(2.4 * i),.028 + sin(i) * .005,.013 * sin(2.4 * i))
		_twig(HEART, stem, stem, .00075, GOLD)
		_oval(stem, Vector3.ONE * .0024, PEARL)


func _tea_mat() -> void:
	var foot := Vector3(CUP.x, .451, CUP.z)
	# Fine concentric rushes sit under the original cup. Leave its handle free.
	for i in 4:
		_ring(foot, .047 + .0032 * i, .0013, GOLD if i == 2 else Color("c0834c"))
	for i in 3:
		var p := Vector3(.16 + i * .026, .451, -1.072 + .012 * sin(i * 4.2))
		_blade(p, Vector3(.013 * cos(i), .002,.018 * sin(i + .4)), .005, .001, PETAL, PEARL)
		_dew(p + Vector3(.008,.003,.004), .0027)


func _seedlings() -> void:
	# Moss and young fronds hug the existing seed dish on the far west side.
	var dish := Vector3(-3.30,.012,.80)
	for i in 9:
		var a := -1.35 + .42 * i
		var p := dish + Vector3(.248 * cos(a),0,.248 * sin(a))
		_oval(p, Vector3(.081,.040 + .014 * cos(i),.060), JADE.lerp(LEAF,.51 + .22 * sin(i)))
		if i % 2 == 0:
			var origin := p + Vector3.UP * .035
			for j in 5:
				var dir := j * 2.4 + i
				var v := Vector3(.086 * cos(dir), .080 + .045 * sin(j * 2.1), .086 * sin(dir))
				_blade(origin, v, .019, .033, JADE, LEAF)
				if j == 1:
					_dew(origin + v * .55 + Vector3.UP * .043, .009)
		elif i % 3 == 0:
			for j in 3:
				var foot := p + Vector3(.04 * cos(j * 2.1),0,.04 * sin(j * 2.1))
				var top := foot + Vector3(.008,.082 + j * .021,0)
				_twig(foot, foot + Vector3(0,.05,.008), top, .007, PEARL)
				_oval(top, Vector3(.026,.017,.026), PETAL)
				_dew(top + Vector3(0,.014,0),.004)


func _moving_parts() -> void:
	_begin()
	_oval(Vector3.ZERO,Vector3(.033,.001,.033),Color("9d4e18"))
	_ring(Vector3.ZERO,.032,.0008,Color("e8a846"))
	_blade(Vector3(.004,.001,.01),Vector3(.015,0,-.012),.004,.002,PEARL,PETAL)
	_brew = _finish("PetalTea",.08)
	_brew.position = TEA - Vector3.UP*.011
	for layer in 3:
		_begin()
		var n := 10 - layer * 2
		for i in n:
			var a := i * TAU / n + layer * .62
			var r := .074 - layer * .014
			_blade(Vector3.ZERO, Vector3(r * cos(a),.042 + layer * .011, r * sin(a)), .022 - layer * .002,
				-.014, ROSE.lerp(PETAL, layer * .4), PETAL.lerp(PEARL, .45 + layer * .21), true)
		var circle := _finish("Corolla")
		circle.position = HEART
		_corolla.append(circle)
	_begin()
	_dew(Vector3.ZERO,.0058)
	_drops.append(_finish("Rain", .48))
	_begin()
	_ring(Vector3.ZERO, .028, .0011, Color("b7ffef"))
	_rings.append(_finish("Ripples", .43))
	_begin()
	for i in 13:
		var a := i * .53
		var p := Vector3(.012 * cos(a),.006 * i,.012 * sin(a))
		var q := Vector3(.012 * cos(a + .53),.006 * (i + 1),.012 * sin(a + .53))
		_twig(p, p.lerp(q,.5), q, .0023 - i * .000105, PEARL)
	var mist := _finish("TeaMist", .26, .46)
	mist.position = TEA
	_steam.append(mist)
	_begin()
	_blade(Vector3.ZERO, Vector3(.018,.004,.003), .006, -.003, PETAL, PEARL, true)
	_petals.append(_finish("TeaPetal", .22))
	for i in 6:
		_drops.append(_copy(_drops[0]))
		_rings.append(_copy(_rings[0]))
		if i < 2:
			_steam.append(_copy(_steam[0]))
		if i < 4:
			_petals.append(_copy(_petals[0]))
	for ring in _rings:
		ring.position = _pool


func _copy(source: Node3D) -> Node3D:
	var copy := source.duplicate() as Node3D
	add_child(copy)
	return copy


# Merge the garden into one static mesh and share meshes for all moving beads.
func _begin() -> void:
	_brush = SurfaceTool.new()
	_brush.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish(label: String, glow := .065, opacity := 1.0) -> MeshInstance3D:
	_brush.index()
	_brush.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .38
	mat.emission_enabled = true
	mat.emission = Color.WHITE
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_energy_multiplier = glow
	if opacity < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = opacity
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.mesh = _brush.commit()
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brush = null
	add_child(mesh)
	return mesh


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, end: Color) -> void:
	_brush.set_color(color.srgb_to_linear())
	_brush.add_vertex(a)
	_brush.add_vertex(b)
	_brush.set_color(end.srgb_to_linear())
	_brush.add_vertex(c)
	_brush.add_vertex(c)
	_brush.add_vertex(d)
	_brush.set_color(color.srgb_to_linear())
	_brush.add_vertex(a)


func _rim(radius: float, angle: float, height: float) -> Vector3:
	return Vector3(radius * cos(angle), height, radius * sin(angle))


func _vessel(origin: Vector3, profile: Array, low: Color, high: Color, steps := 36, stretch := Vector3.ONE) -> void:
	for i in profile.size() - 1:
		var v: Vector2 = profile[i]
		var w: Vector2 = profile[i+1]
		var c1 := low.lerp(high, float(i) / (profile.size() - 1))
		var c2 := low.lerp(high, float(i + 1) / (profile.size() - 1))
		for j in steps:
			var a := TAU * j / steps
			var b := TAU * (j + 1) / steps
			_quad(origin + _rim(v.x,a,v.y) * stretch, origin + _rim(v.x,b,v.y) * stretch,
				origin + _rim(w.x,b,w.y) * stretch, origin + _rim(w.x,a,w.y) * stretch, c1,c2)


func _ring(p: Vector3, r: float, width: float, color: Color) -> void:
	var profile := []
	for i in 7:
		profile.append(Vector2(r,0) + Vector2.from_angle(TAU * i / 6.0) * width)
	_vessel(p, profile, color, color)


func _oval(p: Vector3, radii: Vector3, color: Color) -> void:
	var profile := []
	for i in 7:
		profile.append(Vector2.from_angle(PI * i / 6.0 - PI * .5))
	_vessel(p, profile, color.darkened(.31), color, 11, radii)


func _dew(p: Vector3, r: float) -> void:
	_oval(p, Vector3.ONE * r, DEW)
	_oval(p + Vector3(-.32,.69,.51) * r, Vector3.ONE * .27 * r, Color.WHITE)


func _twig(p: Vector3, control: Vector3, q: Vector3, radius: float, color: Color) -> void:
	var prev := p
	for i in range(1, 7):
		var t := i / 6.0
		var next := p.lerp(control,t).lerp(control.lerp(q,t),t)
		var along := prev.direction_to(next)
		var right := along.cross(Vector3.FORWARD).normalized() * radius
		var across := along.cross(right)
		for j in 6:
			var a := TAU * j / 6.0
			var b := TAU * (j+1) / 6.0
			var s := right * cos(a) + across * sin(a)
			var v := right * cos(b) + across * sin(b)
			_quad(prev + v, prev + s, next + s, next + v, color, color)
		prev = next


func _blade(p: Vector3, dir: Vector3, width: float, bow: float,
		base: Color, top: Color, petal := false) -> void:
	var across := Vector3.UP.cross(dir).normalized()
	var prev := p
	var prev_half := Vector3.ZERO
	var prev_vein := p
	for i in range(1,10):
		var t := i / 9.0
		var curve := sin(PI * t)
		var tip := p + dir * t + Vector3.UP * bow * curve
		var half_width := across * width * pow(maxf(0,curve), .65) * (t + .4 if petal else 1.0)
		var vein := tip + Vector3.UP * width * curve * (-.27 if petal else .16)
		var c1 := base.lerp(top,t - 1.0/9)
		var c2 := base.lerp(top,t)
		_quad(prev - prev_half, prev_vein, vein, tip - half_width,c1,c2)
		_quad(prev_vein,prev + prev_half,tip + half_width,vein,c1.lightened(.075),c2.lightened(.075))
		prev = tip
		prev_vein = vein
		prev_half = half_width
