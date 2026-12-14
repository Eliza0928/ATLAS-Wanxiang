extends Node3D
## Science instruments on the native listening bench and adjacent hull panels.
## World X is the right wall. In instrument space +Z faces back into the cabin.
const FACE := Basis(Vector3.UP, -PI * 0.5)
const FRONT := Basis(Vector3.RIGHT, PI * 0.5)
const GOLD := "copper"
const INK := "graphite"
const WHITE := "shell"
const STEEL := "alloy"
const SAT := Vector3(4.469, 1.123, 2.423)
const SUN := Vector3(4.183, 0.431, 3.110)
const RADIO := Vector3(4.469, 1.115, 3.782)

var anchors: Array[Dictionary] = [
	{"id":"solar_probe", "title":"晨光探测器", "verb":"拨动太阳翼", "point":Vector3(4.314,1.119,2.423), "span":0.33, "kind":0},
	{"id":"mini_orrery", "title":"微型行星仪", "verb":"转动星轨", "point":Vector3(4.183,0.630,3.110), "span":0.22, "kind":8},
	{"id":"echo_radio", "title":"星际接收机", "verb":"调谐", "point":Vector3(4.351,1.107,3.782), "span":0.31, "kind":7},
]
var eye := Vector3(3.08, 1.08, 3.04)
var aim := Vector3(4.30, 0.915, 3.04)
var _paints := {}
var _batches := {}
var _rounds := {}
var _wings: Array[Node3D] = []
var _orbits: Array[Node3D] = []
var _bars: Array[Node3D] = []
var _satellite := preload("res://scripts/atlas_orbit_sync.gd").new()
var _dish: Node3D
var _dial: Node3D
var _needle: Node3D
var _phase := 0.0
var _solar := 0.0
var _solar_goal := 0.0
var _spin := 0.0
var _signal := 0.0
var _station := 0
var _frequency := 0.0
var _fill: SpotLight3D
var _ceiling: SpotLight3D


func setup() -> void:
	if _dial: return
	_paint(INK, "142234", 0.38, 0.38)
	_paint(STEEL, "a7bed0", 0.64, 0.25)
	_paint(WHITE, "e3e6db", 0.17, 0.28)
	_paint(GOLD, "eeb565", 0.66, 0.24)
	_paint("solar", "254c8d", 0.21, 0.2)
	_paint("orange", "f26c36", 0.23, 0.25)
	_paint("glass", "092638", 0.29, 0.1)
	_light_paint("ice", "66e5ff", 1.22)
	_light_paint("amber", "ffb74e", 1.65)
	_light_paint("planet", "4589cf", 0.39)
	_light_paint("coral", "ff705a", 0.43)
	_light_paint("ivory", "ffe5ac", 0.85)
	_dial_surround()
	_probe()
	_dock()
	_orrery()
	_receiver()
	_galley()
	_bake()
	_process(0)


func _light_paint(id: String, tint: String, power: float) -> void:
	var m := _paint(id, tint, 0.10, 0.28)
	m.emission_enabled = true
	m.emission = Color(tint)
	m.emission_energy_multiplier = power


func _joint(parent: Node3D, title: String, pos: Vector3, axes := Basis.IDENTITY) -> Node3D:
	var n := _group(parent, title, pos, axes)
	n.set_meta("joint", true)
	return n


func touch(id: String) -> String:
	match id:
		"pocket_satellite":
			return _satellite.toggle()
		"solar_probe":
			_solar_goal = 1.0 - _solar_goal
			return "两翼展开，正在收集晨光。" if _solar_goal > 0.0 else "太阳翼折回，探测器进入待机。"
		"mini_orrery":
			_spin = 4.25
			return "拨快了星轨，看小行星追向晨星。"
		"echo_radio":
			_station = (_station + 1) % 3
			_signal = 4.0
			return ["调回了观星站的呼叫频段。", "捕捉到一段有节奏的脉冲。", "收到云端花园的气象信号。"][_station]
	return ""


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _dial: return
	if is_instance_valid(_ceiling):
		var energy := 1.82 if _ceiling.visible else 0.18
		_fill.light_energy = move_toward(_fill.light_energy, energy, 4.0 * delta)
	_phase = fposmod(_phase + delta, TAU * 100.0)
	var camera := get_viewport().get_camera_3d()
	if camera: _satellite.advance(delta,camera.global_position,_phase)
	_solar = move_toward(_solar, _solar_goal, delta * 0.96)
	var opening := smoothstep(0.0, 1.0, _solar)
	for i in 2:
		_wings[i].rotation.y = (1.0 if i == 0 else -1.0) * (1.05 - opening * 1.02)
	_dish.rotation.y = opening * (0.48 + 0.32 * sin(_phase * 2.6)) - 0.23
	_spin = maxf(0.0, _spin - delta)
	for i in _orbits.size():
		var speed := 0.25 + 3.0 * smoothstep(0.0, 1.1, _spin)
		_orbits[i].rotate_y(delta * speed * (1.0 if i == 0 else 0.60))
	_signal = maxf(0.0, _signal - delta)
	_frequency = move_toward(_frequency, float(_station), delta * 2.8)
	_dial.rotation.z = 1.35 - _frequency * 1.48
	_needle.rotation.z = 0.77 - _frequency * 0.77 + 0.07 * sin(_phase * 17.0) * _signal
	for i in _bars.size():
		var amplitude := (0.22 + 0.74 * smoothstep(0.0, 0.85, _signal))
		_bars[i].scale.y = 0.06 + amplitude * (0.54 + 0.24 * cos(8.0 * _phase + i * 2.5) + 0.22 * sin(_phase * 14.0 + i * 0.58))


func _dock() -> void:
	# Wall bracket just left of the bench. Keep the display slot on the bench available.
	var bracket := _group(self, "DockMount", _satellite.PAD, FACE)
	_box(bracket, WHITE, Vector3(0,-.056,-.22), Vector3(.213,.164,.038), .012)
	_box(bracket, INK, Vector3(0,-.048,-.199), Vector3(.156,.118,.018), .006)
	_box(bracket, STEEL, Vector3(0,-.018,-.10), Vector3(.148,.039,.222), .008)
	_disc(bracket, STEEL, Vector3(0,-.012,0), .117,.028)
	_disc(bracket, GOLD, Vector3(0,-.024,0), .118,.005)
	for side in [-1.,1.]:
		_disc(bracket, STEEL, Vector3(side * .09,-.116,-.199), .006,.005, FRONT, 8)
		_box(bracket, GOLD, Vector3(side * .047,-.062,-.117), Vector3(.012,.02,.177),
				.003, Basis(Vector3.RIGHT,-.49))
	add_child(_satellite)
	anchors.append(_satellite.target)


func _dial_surround() -> void:
	# The 0.90 m source board includes the two clips on its left. The actual
	# 0.65 m dial is offset 125 mm towards +Z. Leave the entire moving face free.
	var rim := _group(self, "MeridianHousing", Vector3(4.471, 1.135, 3.230), FACE)
	_turn(rim, INK, [0.328,-0.005, 0.354,-0.005, 0.358,0.001, 0.358,0.018,
		0.354,0.023, 0.329,0.023, 0.328,0.021, 0.328,-0.005], Vector3.ZERO, FRONT, 120)
	_turn(rim, GOLD, [0.33,0.022, 0.336,0.022, 0.336,0.025, 0.333,0.026, 0.33,0.024],
		Vector3.ZERO, FRONT, 120)
	for i in 72:
		var b := Basis(Vector3.BACK, i * TAU / 72.0)
		var major := i % 6 == 0
		var tint := "amber" if i % 18 == 0 else (WHITE if major else STEEL)
		_box(rim, tint, b.y * 0.347 + Vector3.BACK * 0.024,
			Vector3(0.005 if major else 0.002, 0.016 if major else 0.007, 0.002), 0.0006, b)
	# Twin tubular tracks end in insulated copper feedthroughs on the lower rail.
	for side in [-1,1]:
		for row in 2:
			var path := PackedVector3Array()
			var radius := 0.373 + 0.013 * row
			for i in 33:
				var theta := lerpf(0.42, 2.04 if side < 0 else 1.02, i / 32.0)
				path.append(Vector3(side * radius * sin(theta), -radius * cos(theta), 0.016))
			_tube(rim, GOLD if row == 0 else STEEL, path, 0.004)
			_ball(rim, STEEL, path[-1], Vector3.ONE * 0.018)
			var foot := path[0]
			_box(rim, GOLD if row == 0 else STEEL, Vector3(foot.x, (foot.y - 0.407)*0.5, foot.z),
				Vector3(0.008, foot.y + 0.412, 0.008))
		_box(rim, INK, Vector3(side*0.155, -0.395, 0.017), Vector3(0.053,0.027,0.032), 0.005)
		_box(rim, "amber", Vector3(side*0.155,-0.396,0.034), Vector3(0.031,0.005,0.003))
	# Back the two existing brass clips with one narrow phase indicator. All
	# additions sit behind the native clips and do not cover their grip faces.
	var rail := _group(self, "LunarSequence", Vector3(4.473,1.202,2.696), FACE)
	_box(rail, STEEL, Vector3(0,0,0.005), Vector3(0.111,0.424,0.015), 0.007)
	_box(rail, INK, Vector3(0,0,0.013), Vector3(0.099,0.410,0.007), 0.003)
	for i in 5:
		var p := Vector3(0,0.103-0.047*i,0.018)
		_disc(rail, GOLD, p, 0.017, 0.003, FRONT, 24)
		_disc(rail, "ivory", p + Vector3.BACK*0.002, 0.015, 0.002, FRONT, 24)
		if i != 2:
			var offset := -0.005 if i == 0 else (-0.016 if i == 1 else (0.016 if i == 3 else 0.005))
			_disc(rail, INK, p + Vector3(offset,0,0.004), 0.015, 0.002, FRONT, 24)
		for side in [-1,1]:
			_box(rail, STEEL, p + Vector3(0.039*side,0,0), Vector3(0.009,0.002,0.002))
	var telemetry := _group(self, "OrbitTelemetry", Vector3(4.469,0.700,3.135), FACE)
	_box(telemetry, INK, Vector3(0,0,0.014), Vector3(1.176,0.074,0.035), 0.016)
	_box(telemetry, STEEL, Vector3(0,0,0.030), Vector3(1.153,0.057,0.008), 0.004)
	_box(telemetry, "glass", Vector3(0,0,0.035), Vector3(1.115,0.043,0.005), 0.002)
	for side in [-1,1]:
		for i in 4:
			_disc(telemetry, "amber" if i == 0 else "ice", Vector3(side*(0.520-0.034*i),0,0.038), 0.007, 0.004, FRONT, 12)
		for i in 16:
			_box(telemetry, WHITE if i % 5 == 0 else STEEL, Vector3(side*(0.366-i*0.017),0,0.039),
				Vector3(0.004,0.023 if i % 5 == 0 else 0.010,0.002))
	_box(telemetry, "amber", Vector3(0,0,0.039), Vector3(0.105,0.006,0.003))
	_fill = SpotLight3D.new()
	_fill.name = "ChartWash"
	add_child(_fill)
	_fill.position = Vector3(3.488, 1.472, 3.004)
	_fill.basis = Basis.looking_at(Vector3(4.42, 0.951, 3.145) - _fill.position, Vector3.UP)
	_fill.light_color = Color("ffe0bc")
	_fill.light_specular = 0.24
	_fill.light_energy = 1.82
	_fill.spot_range = 1.95
	_fill.spot_angle = 57
	_fill.spot_angle_attenuation = 0.70
	_fill.shadow_enabled = false
	var habitat := find_parent("Habitats")
	if habitat:
		_ceiling = habitat.get_node_or_null("Orbit/CeilingStripLight0") as SpotLight3D


func _tube(p: Node3D, id: String, line: PackedVector3Array, radius: float, sides := 8) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var x := Vector3.RIGHT
	if absf(line[0].direction_to(line[1]).x) > 0.92: x = Vector3.BACK
	for i in line.size():
		var y := line[maxi(0, i - 1)].direction_to(line[mini(i + 1, line.size() - 1)])
		var z := x.cross(y).normalized()
		x = y.cross(z).normalized()
		for j in sides:
			var a := TAU * j / sides
			var normal := x * cos(a) + z * sin(a)
			v.append(line[i] + normal * radius)
			n.append(normal)
	_add(p, id, _geometry(v, n, _indices(line.size(), sides)), Vector3.ZERO)


func _backplate(p: Node3D, w: float, h: float) -> void:
	_box(p, INK, Vector3(0,0,0.018), Vector3(w,h,0.050), 0.020)
	_box(p, WHITE, Vector3(0,0,0.042), Vector3(w-0.009,h-0.009,0.044), 0.018)
	_box(p, INK, Vector3(0,0,0.065), Vector3(w-0.054,h-0.069,0.012), 0.006)
	for x in [-1,1]:
		for y in [-1,1]:
			var point := Vector3(x * (w * 0.5 - 0.024), y * (h * 0.5 - 0.023), 0.064)
			_disc(p, STEEL, point, 0.007, 0.004, FRONT, 8)
			_box(p, INK, point + Vector3.BACK * 0.002, Vector3(0.008,0.0015,0.001), 0.0003, Basis(Vector3.BACK, 0.61))
	for i in 4:
		_box(p, "orange", Vector3(-0.025 + i * 0.016, -h*0.5+0.019, 0.064), Vector3(0.008,0.014,0.002), 0.0005, Basis(Vector3.BACK,-0.47))


func _probe() -> void:
	var bay := _group(self, "ProbeCradle", SAT, FACE)
	_backplate(bay, 0.381, 0.444)
	_disc(bay, STEEL, Vector3(0,0,0.090), 0.098, 0.04, FRONT)
	_disc(bay, "ice", Vector3(0,0,0.111), 0.089, 0.005, FRONT)
	_disc(bay, INK, Vector3(0,0,0.118), 0.084, 0.011, FRONT)
	_box(bay, GOLD, Vector3(0,0,0.15), Vector3(0.094,0.131,0.085), 0.014)
	_box(bay, WHITE, Vector3(0,0,0.184), Vector3(0.090,0.111,0.035), 0.007)
	_disc(bay, INK, Vector3(0,0,0.204), 0.036, 0.016, FRONT)
	_disc(bay, STEEL, Vector3(0,0,0.216), 0.029, 0.012, FRONT)
	_disc(bay, "glass", Vector3(0,0,0.224), 0.025, 0.009, FRONT)
	_ball(bay, "ice", Vector3(-0.008,0.01,0.229), Vector3(0.011,0.006,0.002))
	_disc(bay, GOLD, Vector3(0,0.082,0.146), 0.009, 0.046)
	_dish = _joint(bay, "Antenna", Vector3(0,0.105,0.146))
	var dish := _group(_dish, "Reflector", Vector3.ZERO, Basis(Vector3.RIGHT,0.83))
	_turn(dish, WHITE, [0,0, 0.028,0.005, 0.051,0.015, 0.067,0.031, 0.064,0.033, 0.051,0.021, 0.027,0.009, 0,0.005])
	_disc(dish, STEEL, Vector3.UP * 0.025, 0.002, 0.051)
	_ball(dish, "amber", Vector3.UP * 0.054, Vector3.ONE * 0.015)
	for side in [-1.0,1.0]:
		var wing := _joint(bay, "Array", Vector3(0.052 * side,0,0.163))
		_wings.append(wing)
		_disc(wing, GOLD, Vector3.ZERO, 0.009, 0.113)
		_box(wing, STEEL, Vector3(0.064 * side,0,0), Vector3(0.125,0.168,0.008), 0.003)
		for i in 3:
			for j in 5:
				var cell := Vector3((0.026+i*0.038) * side, (j-2) * 0.032, 0.005)
				_box(wing, "solar", cell, Vector3(0.035,0.029,0.003))
				_box(wing, "planet", cell + Vector3.BACK * 0.002, Vector3(0.002,0.026,0.001))
		_box(wing, "ice", Vector3(side * 0.126,0,0.004), Vector3(0.003,0.157,0.005))
	for i in 6:
		_box(bay, "amber" if i < 4 else STEEL, Vector3(-0.044+i*0.018,-0.138,0.073), Vector3(0.013,0.010,0.004))


func _orrery() -> void:
	# Slot ends at z=2.994 including maximum offset. The deck starts at 3.238.
	# Keep all moving parts within 110 mm either side of 3.110.
	var base := _group(self, "Planetarium", SUN, FACE)
	_turn(base, INK, [0,0, 0.089,0, 0.098,0.005, 0.098,0.025, 0.093,0.034, 0.066,0.051, 0,0.051])
	_disc(base, GOLD, Vector3.UP * 0.024, 0.099, 0.004)
	_disc(base, "ice", Vector3.UP * 0.031, 0.096, 0.002)
	_disc(base, STEEL, Vector3.UP * 0.053, 0.067, 0.005)
	_disc(base, GOLD, Vector3.UP * 0.098, 0.012, 0.090)
	_disc(base, INK, Vector3.UP * 0.139, 0.022, 0.014)
	for i in 24:
		var a := TAU * i / 24.0
		var span := 0.013 if i % 3 == 0 else 0.007
		_box(base, WHITE, Vector3(sin(a) * 0.081,0.044,cos(a) * 0.081), Vector3(0.003,0.002,span), 0.0005, Basis(Vector3.UP,a) * Basis(Vector3.RIGHT,0.54))
	var center := Vector3(0,0.194,0)
	_ball(base, "amber", center, Vector3.ONE * 0.081)
	for i in 2:
		var r := 0.065 + i * 0.031
		var tilt := _group(base, "OrbitFrame", center, Basis(Vector3.BACK, 0.38 - i * 0.95) * Basis(Vector3.RIGHT,0.42))
		_turn(tilt, GOLD if i else STEEL, [r-0.001,-0.002, r+0.001,-0.002, r+0.001,0.002, r-0.001,0.002, r-0.001,-0.002], Vector3.ZERO, Basis.IDENTITY, 64)
		var orbit := _joint(tilt, "Planet", Vector3.ZERO, Basis(Vector3.UP, i * 2.95))
		_orbits.append(orbit)
		var center_planet := Vector3(r,0,0)
		_ball(orbit, "planet" if i else "coral", center_planet, Vector3.ONE * (0.028 if i else 0.022))
		_ball(orbit, "ice", Vector3(-r,0,0), Vector3.ONE * 0.011)
		if i == 1:
			_disc(orbit, WHITE, center_planet, 0.019, 0.0018, Basis(Vector3.RIGHT,0.57))
	_turn(base, GOLD, [0.105,-0.003, 0.109,-0.003, 0.109,0.003, 0.105,0.003, 0.105,-0.003], center, FRONT, 64)


func _receiver() -> void:
	var panel := _group(self, "FrequencyReceiver", RADIO, FACE)
	_backplate(panel, 0.382, 0.458)
	_box(panel, "glass", Vector3(0,0.074,0.075), Vector3(0.286,0.165,0.015), 0.006)
	for i in 25:
		var a := -0.89 + 1.78 * i / 24.0
		var b := Basis(Vector3.BACK,a)
		_box(panel, "amber" if i % 4 == 0 else WHITE, Vector3(0,-0.005,0.084) + b.y * 0.145, Vector3(0.003, 0.017 if i % 4 == 0 else 0.009, 0.002), 0.0006, b)
	_needle = _joint(panel, "Needle", Vector3(0,0.001,0.088))
	_box(_needle, "coral", Vector3.UP * 0.072, Vector3(0.004,0.142,0.004))
	for i in 13:
		var bar := _joint(panel, "Pulse", Vector3((i-6)*0.019,0.014,0.085))
		_box(bar, "amber" if i in [0,1,11,12] else "ice", Vector3.UP*0.031, Vector3(0.012,0.062,0.002))
		_bars.append(bar)
	_disc(panel, GOLD, Vector3(-0.064,-0.09,0.086), 0.068, 0.024, FRONT)
	_dial = _joint(panel, "Tuner", Vector3(-0.064,-0.09,0.105))
	_disc(_dial, STEEL, Vector3.ZERO, 0.062, 0.034, FRONT)
	_disc(_dial, INK, Vector3.BACK * 0.017, 0.049, 0.004, FRONT)
	_box(_dial, "ice", Vector3(0,0.035,0.020), Vector3(0.006,0.024,0.003))
	for i in 24:
		var b := Basis(Vector3.BACK, i * TAU / 24.0)
		_box(_dial, INK, b.y * 0.062, Vector3(0.004,0.003,0.028), 0.001, b)
	for i in 7:
		_box(panel, STEEL, Vector3(0.080,-0.044-i*0.015,0.074), Vector3(0.100,0.005,0.008), 0.002)
	_disc(panel, "amber", Vector3(0.115,-0.16,0.076), 0.008, 0.008, FRONT)


func _galley() -> void:
	# Clip a pressure monitor onto the cabinet front below the appliances.
	var strip := _group(self, "GalleyGauge", Vector3(-0.43, 0.796, 3.681), Basis(Vector3.UP,PI))
	_box(strip, INK, Vector3.ZERO, Vector3(0.383,0.072,0.051), 0.019)
	_box(strip, STEEL, Vector3.BACK*0.026, Vector3(0.369,0.062,0.012), 0.006)
	_box(strip, "glass", Vector3.BACK*0.034, Vector3(0.342,0.047,0.006), 0.003)
	for i in 11:
		_box(strip, "ice" if i < 7 else STEEL, Vector3(-0.147+i*0.019,0,0.039), Vector3(0.013,0.025,0.004))
	for i in 3:
		_disc(strip, INK, Vector3(0.082+0.033*i,0,0.039), 0.014, 0.007, FRONT)
		_disc(strip, "amber" if i == 0 else GOLD, Vector3(0.082+0.033*i,0,0.044), 0.009, 0.006, FRONT)


func _paint(id: String, tint: String, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint)
	m.metallic = metal
	m.roughness = rough
	if rough <= 0.30:
		m.clearcoat_enabled = true
		m.clearcoat = 0.42
		m.clearcoat_roughness = 0.20
	_paints[id] = m
	return m


func _group(parent: Node3D, title: String, point: Vector3, axes := Basis.IDENTITY) -> Node3D:
	var part := Node3D.new()
	part.name = title
	part.transform = Transform3D(axes, point)
	parent.add_child(part)
	return part


func _add(parent: Node3D, id: String, mesh: Array, pos: Vector3, axes := Basis.IDENTITY) -> void:
	# Assemble CPU-side. Reading back every temporary surface would stall the GPU.
	var target := parent
	var local := Transform3D(axes, pos)
	while target != self and not target.has_meta("joint"):
		local = target.transform * local
		target = target.get_parent() as Node3D
	if not _batches.has(target): _batches[target] = {}
	var batches: Dictionary = _batches[target]
	if not batches.has(id):
		batches[id] = _geometry(PackedVector3Array(), PackedVector3Array(), PackedInt32Array())
	var batch: Array = batches[id]
	var start: int = batch[Mesh.ARRAY_VERTEX].size()
	batch[Mesh.ARRAY_VERTEX].append_array(local * mesh[Mesh.ARRAY_VERTEX])
	batch[Mesh.ARRAY_NORMAL].append_array(Transform3D(local.basis.inverse().transposed(), Vector3.ZERO) * mesh[Mesh.ARRAY_NORMAL])
	var indices: PackedInt32Array = mesh[Mesh.ARRAY_INDEX].duplicate()
	for i in indices.size():
		indices[i] += start
	batch[Mesh.ARRAY_INDEX].append_array(indices)


func _bake() -> void:
	for parent: Node3D in _batches:
		var mesh := ArrayMesh.new()
		for id: String in _batches[parent]:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _batches[parent][id])
			mesh.surface_set_material(mesh.get_surface_count()-1, _paints[id])
		var body := MeshInstance3D.new()
		body.mesh = mesh
		parent.add_child(body)
	_batches.clear()
	_rounds.clear()
	_paints.clear()


func _geometry(verts: PackedVector3Array, normals: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_INDEX] = idx
	return data


# Project a subdivided cube onto a box with a true radius at every edge.
func _box(p: Node3D, id: String, pos: Vector3, size: Vector3, radius := 0.001, axes := Basis.IDENTITY) -> void:
	var key := Vector4(size.x, size.y, size.z, radius)
	if not _rounds.has(key):
		var raw := BoxMesh.new()
		raw.size = Vector3.ONE * 2.0
		var div := 6 if radius >= 0.004 else 2
		raw.subdivide_width = div
		raw.subdivide_height = div
		raw.subdivide_depth = div
		var data := raw.get_mesh_arrays()
		var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var r := minf(radius, 0.495 * minf(size.x, minf(size.y, size.z)))
		for i in v.size():
			var sign3 := v[i].sign()
			var edge := (v[i].abs() - Vector3.ONE / (div + 1.0)).max(Vector3.ZERO)
			n[i] = (sign3 * edge).normalized()
			v[i] = sign3 * (size * 0.5 - Vector3.ONE * r) + n[i] * r
		_rounds[key] = _geometry(v, n, data[Mesh.ARRAY_INDEX])
	_add(p, id, _rounds[key], pos, axes)


func _ball(p: Node3D, id: String, pos: Vector3, size: Vector3, axes := Basis.IDENTITY) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 20
	ball.rings = 10
	var data := ball.get_mesh_arrays()
	var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	for i in v.size():
		v[i] *= size
		n[i] = (n[i] / size).normalized()
	_add(p, id, _geometry(v, n, data[Mesh.ARRAY_INDEX]), pos, axes)


func _indices(rows: int, sides: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for row in rows - 1:
		for i in sides:
			var a := sides * row + i
			var b := sides * row + (i + 1) % sides
			out.append_array([a, b, a + sides, b, b + sides, a + sides])
	return out


# Sweep a radius/height profile around Y. Reverse the profile for an inner wall.
func _turn(p: Node3D, id: String, profile: Array, pos := Vector3.ZERO, axes := Basis.IDENTITY, sides := 40) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var rows := profile.size() >> 1
	for i in rows:
		var lo := maxi(0, i - 1) * 2
		var hi := mini(rows - 1, i + 1) * 2
		var normal := Vector2(profile[hi + 1] - profile[lo + 1], profile[lo] - profile[hi]).normalized()
		for j in sides:
			var a := TAU * j / sides
			var radial := Vector3(cos(a), 0, sin(a))
			v.append(radial * profile[2 * i] + Vector3.UP * profile[2 * i + 1])
			n.append(radial * normal.x + Vector3.UP * normal.y)
	_add(p, id, _geometry(v, n, _indices(rows, sides)), pos, axes)


func _disc(p: Node3D, id: String, pos: Vector3, r: float, height: float, axes := Basis.IDENTITY, sides := 32) -> void:
	var h := height * 0.5
	var b := minf(h * 0.4, r * 0.12)
	_turn(p, id, [0,-h, r-b,-h, r,-h+b, r,h-b, r-b,h, 0,h], pos, axes, sides)
