extends Node3D
## Adapted from the Team v001 PocketSatellite for the Residents listening bench.
## Keep the dock clear of the nearby placeable slot and the whole orbit in the Y view.

const SIZE := .73
const PAD := Vector3(4.235, .532, 2.255)
const BERTH := PAD + Vector3(0, .179 * SIZE, 0)
const CENTRE := Vector3(3.915, 1.025, 3.095)
const RADIUS := .236
const START := CENTRE + Vector3.FORWARD * RADIUS
const LIFT := 1.55
const LAP := 4.25
const LAND := 1.60
const HEADING := -1.24
const TAIL := 20
enum Phase { PARKED, LAUNCH, ORBIT, RETURN }

var target := {"id":"pocket_satellite", "title":"口袋卫星", "verb":"发射", "point":BERTH, "span":.22, "kind":8}
var phase := Phase.PARKED
var craft := Node3D.new()
var eyes := Node3D.new()
var wings: Array[Node3D] = []
var exhaust := MultiMeshInstance3D.new()
var spread := 0.0
var _elapsed := 0.0
var _motion := Vector3.ZERO
var _return_from := BERTH
var _return_curve := BERTH
var _return_width := 0.0
var _facing := -PI * .5
var _trail := PackedVector3Array()


func _ready() -> void:
	name = "PocketSatellite"
	var orange := _paint("fa7b29", .32)
	var white := _paint("f2f0df", .20)
	var black := _paint("0b1831", .28)
	var silver := _paint("9caac1", .67)
	var ice := _paint("69ecff", .1, 2.5)
	var gold := _paint("ffae45", .1, 1.8)
	var base := Node3D.new()
	base.name = "ChargingPad"
	add_child(base)
	base.position = PAD
	base.scale = Vector3.ONE * SIZE
	_disc(base, black, Vector3.UP * .017, .156, .034)
	_disc(base, ice, Vector3.UP * .037, .142, .006)
	_disc(base, silver, Vector3.UP * .045, .133, .012)
	_disc(base, black, Vector3.UP * .053, .124, .006)
	for i in 12:
		var bearing := float(i) * TAU / 12.0
		var pos := Vector3(sin(bearing) * .148, .017, cos(bearing) * .148)
		_oval(base, silver if i % 3 else gold, pos, Vector3(.009, .005, .009))
	craft.name = "Satellite"
	add_child(craft)
	_oval(craft, orange, Vector3.ZERO, Vector3(.116, .103, .096))
	_oval(craft, white, Vector3(0, .003, .035), Vector3(.107, .085, .074))
	_oval(craft, silver, Vector3(0, .005, .046), Vector3(.102, .075, .066))
	_oval(craft, black, Vector3(0, .005, .052), Vector3(.098, .069, .065))
	_disc(craft, silver, Vector3(0, -.101, 0), .021, .016)
	_disc(craft, ice, Vector3(0, -.111, 0), .014, .006)
	_disc(craft, black, Vector3(0, .101, -.017), .023, .010)
	_disc(craft, silver, Vector3(0, .109, -.017), .014, .007)
	_disc(craft, silver, Vector3(0, .126, -.017), .006, .064)
	_disc(craft, black, Vector3(0, .148, -.017), .012, .008)
	_oval(craft, gold, Vector3(0, .161, -.017), Vector3.ONE * .016)
	craft.add_child(eyes)
	eyes.position = Vector3(0, .011, .112)
	var panel := ShaderMaterial.new()
	panel.shader = preload("res://shaders/atlas_orbit_cells.gdshader")
	for side: float in [-1.0, 1.0]:
		_oval(eyes, ice, Vector3(side * .035, 0, 0), Vector3(.010, .020, .009))
		_oval(craft, gold, Vector3(side * .056, -.017, .104), Vector3(.008, .003, .003))
		_oval(craft, white, Vector3(side * .109, 0, 0), Vector3.ONE * .029)
		_disc(craft, silver, Vector3(side * .052, -.075, 0), .034, .014)
		_disc(craft, black, Vector3(side * .052, -.083, 0), .028, .035)
		_disc(craft, ice, Vector3(side * .052, -.103, 0), .019, .007)
		var hinge := Node3D.new()
		hinge.name = "Port" if side < 0.0 else "Starboard"
		craft.add_child(hinge)
		hinge.position = Vector3(side * .126, 0, .061)
		wings.append(hinge)
		_box(hinge, silver, Vector3(side * .098, 0, 0), Vector3(.196, .133, .012))
		_box(hinge, panel, Vector3(side * .098, 0, 0), Vector3(.183, .119, .014))
		_box(hinge, orange, Vector3(side * .192, 0, 0), Vector3(.011, .137, .016))
	exhaust.name = "IonTrail"
	exhaust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dots := MultiMesh.new()
	dots.transform_format = MultiMesh.TRANSFORM_3D
	var bead := SphereMesh.new()
	bead.radial_segments = 8
	bead.rings = 4
	bead.material = ice
	dots.mesh = bead
	dots.instance_count = TAIL
	exhaust.multimesh = dots
	add_child(exhaust)
	_trail.resize(TAIL)
	park()


func _paint(hex: String, metal: float, glow := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.metallic = metal
	mat.roughness = .31
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = glow
	return mat


func _part(host: Node3D, mat: Material, at: Vector3, shape: PrimitiveMesh) -> void:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = mat
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(part)


func _box(host: Node3D, mat: Material, at: Vector3, size: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = size
	_part(host, mat, at, box)


func _disc(host: Node3D, mat: Material, at: Vector3, radius: float, height: float) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = height
	disc.radial_segments = 40
	_part(host, mat, at, disc)


func _oval(host: Node3D, mat: Material, at: Vector3, radii: Vector3) -> void:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 64 if radii.x > .09 else 24
	sphere.rings = sphere.radial_segments / 2
	_part(host, mat, at, sphere)
	host.get_child(-1).scale = radii * 2.0


func park() -> void:
	phase = Phase.PARKED
	_elapsed = 0.0
	_motion = Vector3.ZERO
	craft.position = BERTH
	_facing = HEADING
	craft.basis = Basis(Vector3.UP,HEADING).scaled(Vector3.ONE * SIZE)
	target.point = BERTH
	target.verb = "发射"
	_wing_angle(0.0)
	_trail.fill(BERTH)
	exhaust.hide()


func toggle() -> String:
	if phase == Phase.PARKED:
		phase = Phase.LAUNCH
		_elapsed = 0.0
		exhaust.show()
		target.verb = "召回"
		return "太阳翼展开了，它要绕着星盘飞一圈。"
	if phase != Phase.RETURN:
		_return()
	return "小卫星正在飞回充电座。"


func _return() -> void:
	phase = Phase.RETURN
	target.verb = "查看返航"
	_elapsed = 0.0
	_return_from = craft.position
	_return_curve = _return_from + _motion.limit_length(2.6) * .25
	_return_width = spread


func _wing_angle(openness: float) -> void:
	spread = openness
	wings[0].rotation.y = -PI * .5 * (1.0 - openness)
	wings[1].rotation.y = -wings[0].rotation.y


func advance(dt: float, eye: Vector3, clock: float) -> void:
	eyes.scale.y = .12 + .88 * smoothstep(0.0, .082, abs(fposmod(clock, 3.75) - 2.07))
	if phase == Phase.PARKED or dt <= 0.0:
		return
	_elapsed += dt
	var prior := craft.position
	match phase:
		Phase.LAUNCH:
			var t := minf(1.0, _elapsed / LIFT)
			craft.position = BERTH.bezier_interpolate(BERTH + Vector3(-.19, .04, .19),
					START + Vector3(0, -.20, -.12), START, smoothstep(0.,1.,t))
			_wing_angle(smoothstep(.50, .86, t))
			if t >= 1.0:
				phase = Phase.ORBIT
				_elapsed = 0.0
		Phase.ORBIT:
			# A small ellipse, directly in front of the clock rather than the player.
			var angle := TAU * smoothstep(0., 1., _elapsed / LAP)
			craft.position = CENTRE + Vector3(-.056 * sin(angle),
					.14 * sin(angle), -RADIUS * cos(angle))
			if _elapsed >= LAP:
				_return()
		Phase.RETURN:
			var t := minf(1.0, _elapsed / LAND)
			craft.position = _return_from.bezier_interpolate(_return_curve,
					BERTH + Vector3(-.18, .04, .19), BERTH, smoothstep(0.0, 1.0, t))
			_wing_angle(_return_width * (1.0 - smoothstep(.14, .50, t)))
			if t >= 1.0:
				park()
				return
	_motion = (craft.position - prior) / dt
	target.point = craft.position
	var tilt := Basis(Vector3.RIGHT, clampf(_motion.z, -.3, .3) * -.42 * spread)
	var to_eye := tilt.inverse() * (eye - craft.position)
	_facing = lerp_angle(_facing, atan2(to_eye.x, to_eye.z), 1.0 - exp(-5.0 * dt))
	craft.basis = (tilt * Basis(Vector3.UP, lerp_angle(HEADING, _facing, spread))).scaled(Vector3.ONE * SIZE)
	craft.rotate_object_local(Vector3.RIGHT, -clampf(atan2(to_eye.y, Vector2(to_eye.x, to_eye.z).length()), -.45, .45) * spread)
	var tail := craft.position - craft.basis.y * .112
	for i in TAIL:
		_trail[i] = _trail[i].lerp(tail, 1.0 - exp(-31.0 * dt))
		tail = _trail[i]
		var scale_factor := SIZE * .023 * (1.0 - float(i) / TAIL) * (.22 + .78 * spread)
		var stream := tail - craft.basis.y * (.012 * (i + 1) * spread)
		exhaust.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale_factor), stream))
