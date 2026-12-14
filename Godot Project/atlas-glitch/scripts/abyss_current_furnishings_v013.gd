extends Node3D
## Mount the delivered fittings on the existing drawers and tea service.
const Swap := preload("res://scripts/abyss_decor_base_v007.gd")
const PULL_MODEL := "res://models/abyss_shell_pull_v001.glb"
const CUP_MODEL := "res://models/abyss_scallop_cup_v001.glb"
const CUP_FOOT := Vector3(0.125, 0.651, 0.105)
const FILL_HEIGHT := 0.092
# Imported material, total triangle count and [first, end) of the authored fitting.
# The two saucers, spoon, coffee and foam have independent triangle intervals.
const PULL_CUT := {"JoineryV003_ChampagneMetal": Vector3i(4252, 3448, 3632)}
const CUP_CUT := {
	"Tea10_Porcelain": Vector3i(5916, 3160, 5916),
	"Tea10_Gold": Vector3i(7344, 4288, 6992),
	"Tea10_Ultramarine": Vector3i(5024, 1728, 5024),
	"Tea10_Jade": Vector3i(2160, 1216, 2080),
}
var pulls: Array[Node3D] = []
var cup: Node3D
var replacements: Array[Dictionary] = []


func setup(room: Node3D) -> int:
	if not replacements.is_empty(): return replacements.size()
	if ResourceLoader.exists(PULL_MODEL, "PackedScene"):
		var desk := room.find_child("Desk010", true, false) as MeshInstance3D
		var packed := load(PULL_MODEL) as PackedScene
		var pair := _prepare_host(desk, PULL_CUT)
		if packed and not pair.is_empty():
			for z: float in [-0.43, 0.43]:
				var pull := packed.instantiate() as Node3D
				add_child(pull)
				pull.global_transform = desk.global_transform * Transform3D(
					Basis(Vector3.UP, -PI / 2), Vector3(-0.4101, 0.677, z))
				_bounce_under_lip(pull)
				pulls.append(pull)
			replacements.append(pair)
		else:
			push_warning("The v013 pulls could not be fitted to the original drawers.")
	if ResourceLoader.exists(CUP_MODEL, "PackedScene"):
		var service := room.find_child("TidalPorcelain010", true, false) as MeshInstance3D
		var packed := load(CUP_MODEL) as PackedScene
		var pair := _prepare_host(service, CUP_CUT)
		if packed and not pair.is_empty():
			cup = packed.instantiate() as Node3D
			add_child(cup)
			cup.global_transform = service.global_transform * Transform3D(Basis.IDENTITY, CUP_FOOT)
			_glaze_cup(cup)
			_fit_liquid(pair.detail, cup)
			replacements.append(pair)
		else:
			push_warning("The v013 cup could not be fitted to the original saucer.")
	set_enabled(true)
	return replacements.size()


func set_enabled(enabled: bool) -> void:
	Swap.apply(replacements, enabled)
	visible = enabled


func _glaze_cup(vessel: Node3D) -> void:
	# The generated metallic map also paints the porcelain walls. Reduce its
	# contribution for a glazed ceramic response while retaining the source maps.
	for part: MeshInstance3D in vessel.find_children("*", "MeshInstance3D", true, false):
		part.set_layer_mask_value(18, true)
		for i in part.mesh.get_surface_count():
			var original := part.get_active_material(i) as BaseMaterial3D
			if not original: continue
			var glaze := original.duplicate() as BaseMaterial3D
			glaze.metallic *= 0.12
			glaze.roughness *= 0.72
			glaze.clearcoat_enabled = true
			glaze.clearcoat = 0.33
			glaze.clearcoat_roughness = 0.22
			part.set_surface_override_material(i, glaze)
	_add_bounce(vessel, Vector3(0.17, 0.20, 0.08), Color("#fff1d4"), 0.13, 0.31)


func _bounce_under_lip(pull: Node3D) -> void:
	# The drawer is in deep shade below the counter. Limit its warm reflected light
	# to the brass itself so the drawer paint, books and aquarium keep their illumination.
	for part: MeshInstance3D in pull.find_children("*", "MeshInstance3D", true, false):
		part.set_layer_mask_value(18, true)
	_add_bounce(pull, Vector3(-0.055, 0.075, 0.15), Color("#ffe8bc"), 0.083, 0.31)


func _add_bounce(item: Node3D, at: Vector3, tint: Color, strength: float, reach: float) -> void:
	var bounce := OmniLight3D.new()
	item.add_child(bounce)
	bounce.light_cull_mask = 1 << 17
	bounce.position = at
	bounce.light_color = tint
	bounce.light_energy = strength
	bounce.light_specular = 0.68
	bounce.omni_range = reach
	bounce.light_volumetric_fog_energy = 0.0


func _prepare_host(host: MeshInstance3D, cuts: Dictionary) -> Dictionary:
	if not host or not host.mesh is ArrayMesh: return {}
	var source := host.mesh as ArrayMesh
	var is_pull := cuts == PULL_CUT
	var edited := source.duplicate() as ArrayMesh
	edited.shadow_mesh = null
	var overrides: Array[Material] = []
	for i in source.get_surface_count():
		var override := host.get_surface_override_material(i)
		overrides.append(override)
		if override: edited.surface_set_material(i, override)
	var matched := 0
	for i in range(source.get_surface_count() - 1, -1, -1):
		var mat := source.surface_get_material(i)
		if not mat or not cuts.has(mat.resource_name): continue
		var run: Vector3i = cuts[mat.resource_name]
		var arrays := source.surface_get_arrays(i)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if indices.size() != run.x * 3: return {}
		var first := run.y * 3
		var end := run.z * 3
		for j in range(first, end):
			if not _on_fitting(vertices[indices[j]], is_pull): return {}
		var kept := indices.slice(0, first)
		kept.append_array(indices.slice(end))
		arrays[Mesh.ARRAY_INDEX] = kept
		edited.surface_remove(i)
		edited.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		edited.surface_set_material(edited.get_surface_count() - 1, overrides[i] if overrides[i] else mat)
		matched += 1
	if matched != cuts.size(): return {}
	return {"node": host, "original": source, "detail": edited, "overrides": overrides}


func _on_fitting(point: Vector3, is_pull: bool) -> bool:
	if is_pull:
		return AABB(Vector3(-0.446, 0.66, 0.328), Vector3(0.035, 0.027, 0.204)).has_point(
			Vector3(point.x, point.y, absf(point.z)))
	return AABB(Vector3(0.049, 0.648, 0.029), Vector3(0.153, 0.116, 0.191)).has_point(point)


func _fit_liquid(mesh: ArrayMesh, vessel: Node3D) -> void:
	# The imported rim is fluted. Follow the cavity at the old coffee's height,
	# leaving the centre of the foam leaf and its original pigment untouched.
	var section: Array[PackedVector2Array] = []
	for part: MeshInstance3D in vessel.find_children("*", "MeshInstance3D", true, false):
		var to_cup := vessel.global_transform.affine_inverse() * part.global_transform
		for surface in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in range(0, ids.size(), 3):
				var tri := PackedVector3Array([to_cup * verts[ids[i]], to_cup * verts[ids[i+1]], to_cup * verts[ids[i+2]]])
				if minf(tri[0].y, minf(tri[1].y, tri[2].y)) > FILL_HEIGHT or maxf(tri[0].y, maxf(tri[1].y, tri[2].y)) <= FILL_HEIGHT: continue
				var line := PackedVector2Array()
				for j in 3:
					var a := tri[j]
					var b := tri[(j+1) % 3]
					if (a.y > FILL_HEIGHT) == (b.y > FILL_HEIGHT): continue
					var p := a.lerp(b, (FILL_HEIGHT-a.y)/(b.y-a.y))
					line.append(Vector2(p.x, p.z))
				if line.size() == 2: section.append(line)
	var radii := PackedFloat32Array()
	for i in 144:
		var ray := Vector2.from_angle(TAU * i / 144.0) * 0.10
		var radius := INF
		for line in section:
			var hit = Geometry2D.segment_intersects_segment(Vector2.ZERO, ray, line[0], line[1])
			if hit != null: radius = minf(radius, hit.length())
		if radius < 0.055 or radius > 0.075:
			push_warning("V013 cup section is outside the measured tea service.")
			return
		radii.append(radius)
	cup.set_meta("liquid_radii", radii)
	for i in range(mesh.get_surface_count()-1, -1, -1):
		var mat := mesh.surface_get_material(i)
		if not mat or mat.resource_name not in ["Foam", "Latte"]: continue
		var arrays := mesh.surface_get_arrays(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for j in verts.size():
			var radial := Vector2(verts[j].x - CUP_FOOT.x, verts[j].z - CUP_FOOT.z)
			var angle := fposmod(radial.angle(), TAU) * radii.size() / TAU
			var low := floori(angle) % radii.size()
			var inside := lerpf(radii[low], radii[(low+1) % radii.size()], angle - floorf(angle))
			# Overlap the inner wall by 0.25 mm to close the liquid-wall seam.
			radial *= lerpf(1.0, (inside + 0.00025) / 0.066, smoothstep(0.032, 0.061, radial.length()))
			verts[j] = Vector3(CUP_FOOT.x + radial.x, verts[j].y, CUP_FOOT.z + radial.y)
		arrays[Mesh.ARRAY_VERTEX] = verts
		mesh.surface_remove(i)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count()-1, mat)
