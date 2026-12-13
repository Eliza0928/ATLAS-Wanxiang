extends RefCounted
## Five instances of a single V2Fun model. These visitors have no entries in
## the resident school, the discovery catalogue or the player's save.
const MODEL := "res://models/abyss_reef_angel_v001.glb"
const Scales := preload("res://shaders/abyss_fish_v009.gdshader")
const NOSE := Vector3.LEFT
# Colour variation, length, stagger, depth and height in the group.
const SCHOOL := [
	[.00, .51, .27, .035, -.095],
	[.94, .58, -.045, -.21, .305],
	[.18, .42, -.32, .12, -.315],
	[.05, .46, -.73, -.085, .185],
	[.78, .49, -1.18, .045, -.135],
]

var root := Node3D.new()
var bodies: Array[Node3D] = []
var phases: Array[float] = []
var materials: Array[ShaderMaterial] = []
var enabled := true
var _time := 0.0
var _book: Control
var _neighbors: Array = []
var _targets: Array[Vector3] = []
var _drift: Array[Vector3] = []


func setup(room: Node3D) -> void:
	if root.get_parent(): return
	root.name = "TropicalShoal009"
	room.add_child(root)
	root.visible = enabled
	_book = room.get("rewards").book
	_neighbors = room.get("reef").slots
	var scene := load(MODEL) as PackedScene if ResourceLoader.exists(MODEL) else null
	if not scene:
		push_warning("Reef angel model unavailable. Preserving the original ocean.")
		return
	var source := scene.instantiate()
	var part := source as MeshInstance3D
	if not part:
		var meshes := source.find_children("*", "MeshInstance3D", true, false)
		if meshes.size() == 1: part = meshes[0] as MeshInstance3D
	var mesh: Mesh = part.mesh if part else null
	var base: BaseMaterial3D
	if mesh and mesh.get_surface_count() == 1:
		base = part.get_active_material(0) as BaseMaterial3D
	source.free()
	if not base or not base.albedo_texture or not base.roughness_texture or not mesh.get_aabb().has_volume():
		push_warning("Reef angel mesh or PBR textures not found. Preserving the original ocean.")
		return
	# The path's local +Z is always forward. Apply the correction to the mesh
	# only, so bank, avoidance and world-space positions use the original path.
	var align := Basis.looking_at(NOSE, Vector3.UP, true).transposed()
	var box := Transform3D(align, Vector3.ZERO) * mesh.get_aabb()
	for i in SCHOOL.size():
		var body := Node3D.new()
		body.name = "Visitor%02d" % (i + 1)
		root.add_child(body)
		var piece := MeshInstance3D.new()
		piece.name = "ReefAngel"
		piece.mesh = mesh
		piece.layers = 1 << 14
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var scale_factor := float(SCHOOL[i][1]) / box.size.z
		piece.transform = Transform3D(align.scaled(Vector3.ONE * scale_factor), -box.get_center() * scale_factor)
		piece.extra_cull_margin = box.size.z * .18
		var mat := ShaderMaterial.new()
		mat.shader = Scales
		mat.set_shader_parameter("scales", base.albedo_texture)
		mat.set_shader_parameter("orm", base.roughness_texture)
		mat.set_shader_parameter("variant", SCHOOL[i][0])
		mat.set_shader_parameter("nose", NOSE)
		mat.set_shader_parameter("centre", mesh.get_aabb().get_center())
		mat.set_shader_parameter("span", box.size.z)
		piece.material_override = mat
		body.add_child(piece)
		bodies.append(body)
		materials.append(mat)
		phases.append(fposmod(.155 + i * .382, 1.) * TAU)
		_targets.append(Vector3.ZERO)
		_drift.append(Vector3.ZERO)
	_swim(0.)


func set_enabled(value: bool) -> void:
	enabled = value
	root.visible = value


func _path(i: int, t: float) -> Vector3:
	# The far side of the shoal rises above the reef while the near side
	# passes below the whale. The lead fish turns before its neighbours.
	var row: Array = SCHOOL[i]
	var phase := t * .357 + float(row[2]) + .064 * sin(t * .67 + i * 1.76)
	var x := 2.37 - (1.38 + .14 * cos(i * 2.36)) * sin(phase)
	var z := -5.96 + (.65 + float(row[3])) * cos(phase) + .047 * sin(t * .94 + i)
	var y := 1.84 + float(row[4]) + .15 * (1. - cos(phase)) + .20 * smoothstep(2.55, 3.65, x)
	y += .055 * sin(t * 1.02 + i * 2.28) + .035 * sin(t * .48 - i * 1.08)
	return Vector3(x, y, z)


func _swim(delta: float) -> void:
	# Let each visitor recover its lane gradually after passing another fish.
	for i in bodies.size():
		_targets[i] = _path(i, _time) + _drift[i] * exp(-delta * 2.2)
	for pass_id in 3:
		for i in bodies.size():
			for j in i:
				var gap := _targets[i] - _targets[j]
				# Leave room for the tall fins when the school banks at either end.
				var spacing := Vector3(gap.x, gap.y * 1.19, gap.z * .69).length()
				if spacing > .001 and spacing < .54:
					var offset := gap * (.5 * (.54 / spacing - 1.))
					_targets[i] += offset
					_targets[j] -= offset
			# Feeding or recalled residents always have right of way.
			for other in _neighbors:
				var gap: Vector3 = _targets[i] - other.body.position
				if gap.length_squared() < .54 * .54:
					var escape := gap.normalized() if not gap.is_zero_approx() else Vector3.UP
					_targets[i] += escape * (.54 - gap.length())
			_targets[i].z = minf(-4.98, _targets[i].z)
	for i in bodies.size():
		_move(i, delta)


func _move(i: int, delta: float) -> void:
	var body := bodies[i]
	var pos := _targets[i]
	_drift[i] = pos - _path(i, _time)
	var flow := (_path(i, _time + .045) - _path(i, _time - .045)) / .09
	var forward := flow.normalized()
	var bank := -.13 * sin(_time * .357 + float(SCHOOL[i][2])) + .036 * sin(_time * 2.6 + i)
	var orientation := Basis.looking_at(forward, Vector3.UP, true).rotated(forward, bank)
	body.transform = Transform3D(orientation, pos)
	var rate := .69 + flow.length() * 1.04 + .055 * float(i % 3) + .07 * sin(_time * 1.34 + i)
	phases[i] = fposmod(phases[i] + TAU * rate * delta, TAU)
	materials[i].set_shader_parameter("phase", phases[i])
	materials[i].set_shader_parameter("stroke", clampf(.53 + .86 * flow.length(), .60, 1.16))


func advance(delta: float) -> void:
	if not enabled or not is_instance_valid(root) or (is_instance_valid(_book) and _book.visible): return
	_time += delta
	_swim(delta)
