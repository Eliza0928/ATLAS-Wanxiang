extends Node3D
## These instruments sit on the narrow porcelain lip of Desk010. Camera, input,
## journal and currency belong to the room controller.
const COPPER := "d69453"
const GOLD := "ffe2a0"
const NAVY := "103849"
const AQUA := "51fff1"
const PINK := "ff9385"
const MILK := "ffeaca"
const FRONT := Basis(Vector3.RIGHT, PI * .5)
const BENCH := Vector3(3.557, .826, -1.0)
const VALVE_MODEL := "res://models/abyss_nacre_valve_v001.glb"
const VALVE_HINGE_AT_TOP := true
const VALVE_SIZE := Vector3(.156, .142, .020)
var anchors: Array[Dictionary] = []
var eye := Vector3(3.06, 1.215, -1.00)
var aim := Vector3(3.56, .937, -1.00)
var _jelly := Node3D.new()
var _clam := Node3D.new()
var _pearl := Node3D.new()
var _rotor := Node3D.new()
var _shoal := Node3D.new()
var _halo := Node3D.new()
var _pulse := [0.0, 0.0, 0.0]
var _clock := 0.0
var _alloys := {}
var _parts := {}
var _shapes := {}


func setup() -> void:
	if not anchors.is_empty(): return
	var bench := Node3D.new()
	add_child(bench)
	bench.position = BENCH
	bench.rotation.y = -PI/2
	_init_shapes()
	var bottle := _stand(bench, -.314, "abyss_jelly", "浮游灯瓶", "轻敲", .143, .209, 5)
	var oyster := _stand(bench, .0, "abyss_pearl", "珠母贝", "唤醒", .083, .182, 1)
	var turbine := _stand(bench, .311, "abyss_rotor", "造流仪", "转动", .139, .212, 6)
	_lab_bottle(bottle)
	_oyster(oyster)
	_turbine(turbine)
	_nursery()
	_bake()
	_process(0.0)


func _stand(parent: Node3D, x: float, id: String, title: String, verb: String,
		height: float, span: float, kind: int) -> Node3D:
	var base := Node3D.new()
	parent.add_child(base)
	base.name = id
	base.position.x = x
	anchors.append({"id":id, "title":title, "verb":verb, "point":base.to_global(Vector3.UP*height),
		"kind":kind, "span":span})
	# Short rubber feet sit clear of the raised edge of the instrument pad.
	_disc(base, NAVY, Vector3(0,.007,.016), .036, .014)
	_disc(base, COPPER, Vector3.UP*.017,.059,.008)
	_disc(base, NAVY, Vector3.UP*.026,.058,.012)
	_disc(base, GOLD, Vector3.UP*.033,.055,.003)
	for i in 12:
		var a := TAU*i/12.0
		_dot(base, GOLD, Vector3(sin(a)*.058,.026,cos(a)*.058),Vector3.ONE*.0019)
	return base


func _lab_bottle(base: Node3D) -> void:
	# Pyrex bell, cap, hinged carrying loop and a graduated copper strip.
	_disc(base, "glass", Vector3.UP*.123,.052,.177)
	for h in [.039, .049, .20, .21]:
		_ring(base, COPPER, Vector3.UP*h, .053)
	_disc(base, NAVY,Vector3.UP*.215,.054,.009)
	_disc(base, COPPER,Vector3.UP*.221,.046,.004)
	_disc(base, GOLD,Vector3.UP*.226,.019,.007)
	_ring(base,GOLD,Vector3.UP*.244,.016,FRONT)
	for side in [-1.,1.]:
		_disc(base,COPPER,Vector3(side*.052,.125,0),.003,.174)
	for i in 13:
		var a := .67
		var width := .018 if i%3==0 else .008
		_part(base,"box",GOLD, Vector3(.054*sin(a),.060+i*.011,.054*cos(a)),
			Vector3(width,.0014,.0018),Basis(Vector3.UP,a))
	base.add_child(_jelly)
	_dot(_jelly, "pink_light", Vector3.ZERO,Vector3(.031,.018,.031))
	_ring(_jelly, MILK,Vector3.DOWN*.009,.027)
	for i in 8:
		var a := TAU*i/8.0
		var ray := Vector3(sin(a),0,cos(a))
		var root := ray*.018 + Vector3.DOWN*.008
		var elbow := ray*.012 + Vector3.DOWN*.031
		var tail := ray*.021 + Vector3.DOWN*(.048 + .009*sin(3.*a))
		_rod(_jelly, MILK,root,elbow,.0014)
		_rod(_jelly, PINK,elbow,tail,.0012)
		_dot(_jelly,"glow",tail,Vector3.ONE*.0023)
		_dot(_jelly,MILK,ray*.022 + Vector3.UP*.012,Vector3.ONE*.0036)
	for i in 19:
		var a := float(i)*2.39
		_dot(base,"glow",Vector3(.041*sin(a),.052+i*.0076,.041*cos(a)),Vector3.ONE*(.0012+i%3*.0007))


func _oyster(base: Node3D) -> void:
	# Keep both pivots and the pearl independent of the decorative geometry.
	_disc(base,"teal",Vector3.UP*.037,.052,.009)
	var bed := Node3D.new()
	base.add_child(bed)
	base.add_child(_clam)
	bed.position = Vector3(0,.055,-.072)
	_clam.position = bed.position
	if _fit_valves(bed):
		# Support the underside of the curved shell above the original teal disc.
		_disc(base,NAVY,Vector3.UP*.050,.032,.019)
		_disc(base,GOLD,Vector3.UP*.060,.034,.004)
	else:
		_folded_fans(bed)
	_rod(base,COPPER,Vector3(-.036,.052,-.071),Vector3(.036,.052,-.071),.006)
	base.add_child(_pearl)
	_dot(_pearl,"pearl",Vector3.ZERO,Vector3.ONE*.025)
	_dot(_pearl,"glow",Vector3(-.008,.017,.015),Vector3.ONE*.004)
	base.add_child(_halo)
	for i in 12:
		var a := TAU*i/12.0
		_dot(_halo,"glow",Vector3(sin(a)*.052,.012*sin(3*a),cos(a)*.052),Vector3.ONE*.0025)


func _fit_valves(bed: Node3D) -> bool:
	if not ResourceLoader.exists(VALVE_MODEL): return false
	var scene := load(VALVE_MODEL) as PackedScene
	if not scene or not scene.can_instantiate(): return false
	var source := scene.instantiate()
	var upper := source as Node3D
	if not upper:
		if source: source.free()
		return false
	_clam.add_child(upper)
	var box := AABB()
	var local := _clam.global_transform.affine_inverse()
	var parts := upper.find_children("*","MeshInstance3D",true,false)
	if upper is MeshInstance3D: parts.append(upper)
	for part: MeshInstance3D in parts:
		if not part.mesh: continue
		var bounds := local * part.global_transform * part.get_aabb()
		box = box.merge(bounds) if box.has_surface() else bounds
	if not box.is_finite() or not box.has_volume():
		upper.free()
		return false
	# The original V2Fun file lies flat with the narrow hinge at -Z.
	# An upright export has the narrow end at the top of the reference image.
	var flat := box.size.y < box.size.z
	var upright := FRONT.transposed() if flat else Basis.IDENTITY
	box = Transform3D(upright, Vector3.ZERO) * box
	if box.size.z > minf(box.size.x, box.size.y) * .7:
		upper.free()
		return false
	var lower := scene.instantiate() as Node3D
	bed.add_child(lower)
	upper.name = "UpperValve"
	lower.name = "LowerValve"
	for leaf:Node3D in [upper, lower]:
		for piece:MeshInstance3D in leaf.find_children("*","MeshInstance3D",true,false):
			var base:=piece.get_active_material(0) as BaseMaterial3D
			if base:
				var pearl:=base.duplicate() as BaseMaterial3D
				pearl.metallic*=.22
				pearl.albedo_color=Color(.96,.91,1.0)
				pearl.emission_enabled=true
				pearl.emission=Color(.055,.11,.16)
				pearl.emission_texture=base.albedo_texture
				pearl.emission_energy_multiplier=.52
				pearl.rim_enabled=true
				pearl.rim=.27
				piece.set_surface_override_material(0,pearl)
	# Fold the upright shell onto the tray. Keep the nacre facing inward on
	# both halves, using a rotation instead of mirroring the normal map.
	var hinge := box.get_center()
	var top := not flat and VALVE_HINGE_AT_TOP
	hinge.y = box.end.y if top else box.position.y
	if flat: hinge.z = box.position.z + box.size.z * .47
	var fit := VALVE_SIZE / box.size
	fit.z = minf(fit.z, minf(fit.x, fit.y))
	var align := Basis(Vector3.BACK, PI if top else 0.0) * Basis.from_scale(fit)
	var mount := Transform3D(align * upright, -(align * hinge))
	upper.transform = Transform3D(FRONT, Vector3.ZERO) * mount * upper.transform
	lower.transform = Transform3D(FRONT * Basis(Vector3.UP, PI), Vector3.ZERO) * mount * lower.transform
	return true


func _folded_fans(bed: Node3D) -> void:
	for leaf: Node3D in [bed,_clam]:
		for i in range(-6,7):
			var a := i*.16
			var width := .018 if leaf == bed else .0165
			var r := .071 - .013 * pow(absf(i/6.0),2.)
			var along := Vector3(sin(a),0,cos(a))
			var pos := along * r + Vector3.UP*(.006*a*a if leaf==bed else -.004*a*a)
			var enamel := MILK if leaf == bed else ("ee817c" if i%2==0 else "ffb289")
			_dot(leaf,enamel,pos,Vector3(width,.010,r),Basis(Vector3.UP,a))
			_dot(leaf,GOLD,pos + along*(r-.002),Vector3.ONE*.0031)


func _turbine(base: Node3D) -> void:
	var hub := Vector3.UP*.142
	_disc(base,COPPER,Vector3.UP*.054,.014,.04)
	_disc(base,NAVY,Vector3.UP*.062,.023,.013)
	for radius in [.094,.085]:
		_ring(base,COPPER,hub,radius,FRONT)
	_ring(base,"glow",hub,.079,FRONT)
	for i in 24:
		var a := TAU*i/24.
		var edge := Vector3(sin(a),cos(a),0)
		_rod(base,GOLD,hub+edge*.085,hub+edge*.094,.0025 if i%6==0 else .0011)
	base.add_child(_rotor)
	_rotor.position = hub
	for i in 6:
		var a := TAU*i/6.
		var axes := Basis(Vector3.BACK,a)
		_dot(_rotor,"teal",axes*Vector3(.011,.042,0),
			Vector3(.017,.033,.005),axes*Basis(Vector3.BACK,-.54)*Basis(Vector3.UP,.39))
		_dot(_rotor,"glow",axes*Vector3(.026,.063,.002),Vector3.ONE*.0035)
	_disc(_rotor,COPPER,Vector3.ZERO,.018,.035,FRONT)
	_dot(_rotor,AQUA,Vector3.BACK*.019,Vector3.ONE*.009)


func _nursery() -> void:
	# Drifting bioluminescent copepods over the existing coral nursery.
	add_child(_shoal)
	_shoal.position = Vector3(-2.65,1.29,-3.35)
	for i in 24:
		var angle := i*2.399
		var p := Vector3(cos(angle)*.39,.07+.12*sin(3.7*angle),sin(angle)*.37)
		var size := .006 + .003*float(i%4)
		_dot(_shoal,"glow" if i%4 else "pink_light",p,Vector3(size,size*.64,size))
		if i%3==0:
			for j in 3:
				_dot(_shoal,"glow",p+Vector3(.003*j,-.016-.009*j,0),Vector3.ONE*(.004-.001*j))


func touch(id: String) -> String:
	match id:
		"abyss_jelly":
			_pulse[0] = 1.0
			return "小水母舒展开伞，游向了瓶口。"
		"abyss_pearl":
			_pulse[1] = 1.0
			return "贝壳打开了，珍珠正在发光。"
		"abyss_rotor":
			_pulse[2] = 1.0
			return "水流加快，珊瑚上方的浮游生物也跟着打转。"
	return ""


func _process(delta: float) -> void:
	if anchors.is_empty(): return
	_clock += delta
	for i in 3:
		_pulse[i] = maxf(0.0, _pulse[i] - delta / 3.4)
	var surge := sin(PI * _pulse[0])
	var beat := sin(_clock * 4. + surge * 8.)
	_jelly.position.y = .118 + .04*surge + .006*beat
	_jelly.rotation.y += delta*(.5+surge*3.0)
	_jelly.scale = Vector3(1.-.14*beat, 1.+.14*beat, 1.-.14*beat)
	var lift := smoothstep(0.,.26,_pulse[1]) * (1.-smoothstep(.78,1.,_pulse[1]))
	_clam.rotation.x = -.86 - .69*lift
	_pearl.position = Vector3(0,.089+.064*lift,.011+.029*lift)
	_halo.position = _pearl.position
	_halo.rotation.y += 2.5*delta
	_halo.visible = lift > .02
	_halo.scale = Vector3.ONE * maxf(.01, lift)
	var flow := sin(PI*_pulse[2])
	_rotor.rotation.z -= delta*(.38 + 11.*flow)
	_shoal.rotation.y += delta*(.15 + 1.85*flow)
	_shoal.position.y = 1.33 + .042*sin(_clock*1.5) + .11*flow


func _init_shapes() -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.
	ball.height = 2.
	ball.radial_segments = 20
	ball.rings = 10
	var cylinder := CylinderMesh.new()
	cylinder.height = 1.
	cylinder.top_radius = 1.
	cylinder.bottom_radius = 1.
	cylinder.radial_segments = 32
	cylinder.rings = 0
	var hoop := TorusMesh.new()
	hoop.inner_radius = .967
	hoop.outer_radius = 1.033
	hoop.rings = 48
	hoop.ring_segments = 8
	var block := BoxMesh.new()
	block.size = Vector3.ONE
	_shapes = {"ball":ball, "cyl":cylinder, "hoop":hoop, "box":block}


func _material(tint: String) -> StandardMaterial3D:
	if _alloys.has(tint): return _alloys[tint]
	var mat := StandardMaterial3D.new()
	var pigments := {"teal":"26bdb3","glow":AQUA,"pink_light":"ff719e","pearl":"a2deed","glass":"80e9ff"}
	mat.albedo_color = Color(pigments.get(tint,tint))
	mat.roughness = .24
	mat.metallic = .6 if tint in [COPPER,GOLD] else .11
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = .18
	if tint in ["glow","pink_light","pearl"]:
		mat.emission_energy_multiplier = 1.7 if tint == "glow" else .74
	if tint == "glass":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = .16
		mat.emission_energy_multiplier = .05
		mat.roughness = .1
	if tint == "pearl":
		mat.emission_energy_multiplier = .32
		mat.rim_enabled = true
		mat.rim_tint = .4
		mat.rim = .75
	_alloys[tint] = mat
	return mat


func _dot(root: Node3D, paint: String, pos: Vector3, size: Vector3, axes := Basis.IDENTITY) -> void:
	_part(root,"ball",paint,pos,size,axes)


func _disc(root: Node3D, paint: String, pos: Vector3, radius: float, height: float, axes := Basis.IDENTITY) -> void:
	_part(root,"cyl",paint,pos,Vector3(radius,height,radius),axes)


func _ring(root: Node3D, paint: String, pos: Vector3, radius: float, axes := Basis.IDENTITY) -> void:
	_part(root,"hoop",paint,pos,Vector3.ONE*radius,axes)


func _rod(root: Node3D, paint: String, p: Vector3, q: Vector3, radius: float) -> void:
	_disc(root,paint,(p+q)*.5,radius,p.distance_to(q),Basis(Quaternion(Vector3.UP,p.direction_to(q))))


func _part(root: Node3D, shape: String, paint: String, pos: Vector3, size: Vector3, axes: Basis) -> void:
	if not _parts.has(root): _parts[root] = {}
	var key := shape + ":" + paint
	if not _parts[root].has(key): _parts[root][key] = []
	_parts[root][key].append(Transform3D(axes.scaled_local(size),pos))


func _bake() -> void:
	# One draw for all the rivets, plankton or other repeated geometry on a pivot.
	for root: Node3D in _parts:
		for key: String in _parts[root]:
			var spec := key.split(":")
			var frames: Array = _parts[root][key]
			var copies := MultiMesh.new()
			copies.transform_format = MultiMesh.TRANSFORM_3D
			copies.mesh = _shapes[spec[0]]
			copies.instance_count = frames.size()
			for i in frames.size():
				copies.set_instance_transform(i,frames[i])
			var batch := MultiMeshInstance3D.new()
			batch.multimesh = copies
			batch.material_override = _material(spec[1])
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(batch)
	_parts.clear()
	_shapes.clear()
	_alloys.clear()
