extends RefCounted
## Small local-metre keepsakes for the tide cabinet. Each root sits on its ground plane.

static func make_item(i: int) -> Node3D:
	var root := Node3D.new()
	match i:
		0:
			root.name = "TideGlass"
			var glass := _finish(Color.WHITE, 0.24, 0.14)
			glass.vertex_color_use_as_albedo = true
			glass.clearcoat_enabled = true
			glass.clearcoat = 0.75
			glass.emission_enabled = true
			glass.emission = Color("#439e8d")
			glass.emission_energy_multiplier = 0.09
			_add_mesh(root, "TumbledGlass", _surface(64, 32, _glass_point, _glass_color, true), glass)
			var etching := _finish(Color("#a9e2cf"), 0.35, 0.25)
			for wave in 3:
				var points := PackedVector3Array()
				for step in 25:
					var t := step / 24.0
					var u := lerpf(0.07, 0.43, t)
					var v := 0.53 + 0.105 * wave + 0.042 * sin(t * TAU - 0.6)
					points.append(_glass_point(u, v))
				_add_mesh(root, "Wave%d" % wave, _tube(points, 0.0015), etching)
		1:
			root.name = "PearlScallop"
			var nacre := _finish(Color.WHITE, 0.35, 0.22)
			nacre.vertex_color_use_as_albedo = true
			nacre.clearcoat_enabled = true
			nacre.clearcoat = 0.65
			_add_mesh(root, "FlutedValve", _surface(128, 30, _shell_point.bind(true), _shell_color, false), nacre)
			_add_mesh(root, "LowerValve", _surface(128, 30, _shell_point.bind(false), _shell_color, true), nacre)
			# Shell ears straddle the narrow hinge at the back of a scallop.
			for side in [-1, 1]:
				var ear := SphereMesh.new()
				ear.radius = 0.017
				ear.height = 0.012
				var hinge := _add_mesh(root, "HingeEar%d" % side, ear, _finish(Color("#dfa999"), 0.46, 0.14))
				hinge.position = Vector3(side * 0.012, 0.01064, 0.049)
	return root


static func make_tray() -> Node3D:
	var root := Node3D.new()
	root.name = "TideCabinetTray"
	var ivory := _finish(Color("#cbdcdb"), 0.35, 0.19)
	var gold := _finish(Color("#d2ad77"), 0.30, 0.60)
	var lining := _finish(Color("#254754"), 0.86, 0.04)
	_add_mesh(root, "PorcelainFoot", _plaque(0.65, 0.32, 0.050, 0.0, 0.024), ivory)
	_add_mesh(root, "GildedLip", _plaque(0.645, 0.315, 0.049, 0.023, 0.030), gold)
	_add_mesh(root, "PorcelainRim", _plaque(0.638, 0.308, 0.047, 0.0295, 0.034), ivory)
	for side in [-1, 1]:
		var well := _add_mesh(root, "VelvetPad%d" % side, _plaque(0.295, 0.272, 0.034, 0.033, 0.035), lining)
		well.position.x = 0.156 * side
	return root


static func _finish(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


static func _add_mesh(root: Node3D, mesh_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = mesh_name
	part.mesh = mesh
	part.material_override = material
	root.add_child(part)
	return part


static func _glass_point(u: float, v: float) -> Vector3:
	var angle := TAU * u
	var latitude := (v - 0.5) * PI
	var belt := cos(latitude)
	var radius := belt * (1.0 + (0.12 * sin(3.0 * angle + 0.7) + 0.07 * cos(2.0 * angle)) * belt)
	return Vector3(0.075 * radius * cos(angle) + 0.005 * sin(latitude),
			0.036 * (1.0 + sin(latitude)), 0.055 * radius * sin(angle))


static func _glass_color(u: float, v: float) -> Color:
	var depth := 0.5 + 0.5 * cos(u * TAU + v * PI)
	return Color("#277d78").lerp(Color("#86cfc1"), 0.55 * v + 0.45 * depth).srgb_to_linear()


static func _shell_point(u: float, v: float, upper: bool) -> Vector3:
	var theta := lerpf(-1.17, 1.17, u)
	var rib := 0.5 + 0.5 * cos((u - 0.5) * 12.0 * TAU)
	var radius := 0.104 * v * (1.0 + 0.034 * rib * v * v)
	var arch := sin(v * PI) * pow(maxf(0.0, sin(u * PI)), 0.7)
	var lift := ((0.040 + 0.015 * rib) if upper else (-0.014 - 0.003 * rib)) * arch
	return Vector3(radius * sin(theta), 0.01364 + 0.007 * v + lift, 0.048 - radius * cos(theta))


static func _shell_color(u: float, v: float) -> Color:
	var rib := 0.5 + 0.5 * cos((u - 0.5) * 12.0 * TAU)
	var nacre := Color("#eac1ae").lerp(Color("#fcf2d9"), 0.72 * rib + 0.25 * v)
	var band := smoothstep(0.75, 1.0, v) * (0.5 + 0.5 * cos(v * 110.0 + rib))
	return nacre.lerp(Color("#b8949f"), 0.34 * band).srgb_to_linear()


## Clockwise winding as viewed from the exterior. The glass seam wraps at u=1.
static func _surface(columns: int, rows: int, point: Callable, tint: Callable, invert: bool) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for row in rows + 1:
		var v := float(row) / rows
		for col in columns + 1:
			var u := float(col) / columns
			vertices.append(point.call(u, v))
			var normal_v := clampf(v, 0.0001, 0.9999)
			var du: Vector3 = point.call(minf(u + 0.0001, 1.0), normal_v) - point.call(maxf(u - 0.0001, 0.0), normal_v)
			var dv: Vector3 = point.call(u, minf(v + 0.0001, 1.0)) - point.call(u, maxf(v - 0.0001, 0.0))
			var normal := du.cross(dv).normalized()
			normals.append(-normal if invert else normal)
			colors.append(tint.call(u, v))
			if row < rows and col < columns:
				var a := row * (columns + 1) + col
				var b := a + columns + 1
				if invert:
					indices.append_array([a, a + 1, b, a + 1, b + 1, b])
				else:
					indices.append_array([a, b, a + 1, a + 1, b, b + 1])
	return _mesh(vertices, normals, indices, colors)


## Tapering beaded line follows the curve of each wave on the polished glass.
static func _tube(points: PackedVector3Array, radius: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	const SIDES := 8
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(0, i - 1)]).normalized()
		var lateral := tangent.cross(Vector3.UP).normalized()
		var up := lateral.cross(tangent)
		var taper := minf(1.0, 0.12 + 0.45 * mini(i, points.size() - 1 - i))
		for s in SIDES:
			var angle := TAU * s / SIDES
			var normal := cos(angle) * lateral + sin(angle) * up
			vertices.append(points[i] + normal * radius * taper)
			normals.append(normal)
			if i < points.size() - 1:
				var a := i * SIDES + s
				var b := i * SIDES + (s + 1) % SIDES
				indices.append_array([a, b, a + SIDES, b, b + SIDES, a + SIDES])
	return _mesh(vertices, normals, indices)


## Rounded rectangular profile with bevel normals, a flat underside and a flat top.
static func _plaque(width: float, depth: float, radius: float, bottom: float, top: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var bevel := minf((top - bottom) * 0.3, 0.003)
	const CORNER := 8
	const COUNT := 4 * (CORNER + 1)
	var heights := [bottom, bottom, bottom + bevel, top - bevel, top, top]
	var radii := [radius - bevel, radius - bevel, radius, radius, radius - bevel, radius - bevel]
	for ring in heights.size():
		for corner in 4:
			var center := Vector3((width * 0.5 - radius) * [1, -1, -1, 1][corner],
					heights[ring], (depth * 0.5 - radius) * [1, 1, -1, -1][corner])
			for sub in CORNER + 1:
				var angle := (corner + float(sub) / CORNER) * PI * 0.5
				var lateral := Vector3(cos(angle), 0.0, sin(angle))
				vertices.append(center + lateral * float(radii[ring]))
				var normal: Vector3 = [Vector3.DOWN, lateral + Vector3.DOWN, lateral, lateral,
						lateral + Vector3.UP, Vector3.UP][ring]
				normals.append(normal.normalized())
				if ring < heights.size() - 1:
					var k := corner * (CORNER + 1) + sub
					var a := ring * COUNT + k
					var b := ring * COUNT + (k + 1) % COUNT
					indices.append_array([a, b, a + COUNT, b, b + COUNT, a + COUNT])
	for j in range(1, COUNT - 1):
		indices.append_array([0, j + 1, j, 5 * COUNT, 5 * COUNT + j, 5 * COUNT + j + 1])
	return _mesh(vertices, normals, indices)


static func _mesh(vertices: PackedVector3Array, normals: PackedVector3Array,
		indices: PackedInt32Array, colors := PackedColorArray()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
