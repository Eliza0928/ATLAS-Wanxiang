extends RefCounted
## V2Fun shell frame, quilt and two instances of the same cushion.
const FRAME := "res://models/abyss_shell_frame_v001.glb"
const DUVET := "res://models/abyss_duvet_v001.glb"
const PILLOW := "res://models/abyss_pillow_v001.glb"

# Godot metres. Each seat is the centre of the bottom face of its fitted box.
# The headboard is against the left wall, with the foot of the bed facing +X.
const PARTS := [
	[FRAME, "Bed009", Vector3(-2.987, .002, -.025), Vector3(2.645, 2.466, 2.49), Vector3(0, 90, 0), .29],
	[DUVET, "Quilt009", Vector3(-2.646, .639, -.025), Vector3(1.82, .295, 2.13), Vector3(-55.6, 90, 0), .35],
	[PILLOW, "PillowA009", Vector3(-3.795, .703, -.509), Vector3(.536, .578, .935), Vector3(-22, 92, 0), .32],
	[PILLOW, "PillowB009", Vector3(-3.789, .694, .459), Vector3(.535, .577, .935), Vector3(-20, 88, 0), .32],
]

var _finishes: Dictionary = {}


func setup(parent: Node3D) -> bool:
	if not is_instance_valid(parent):
		return false
	var scenes: Dictionary = {}
	for part in PARTS:
		var path: String = part[0]
		if parent.has_node(NodePath(part[1])) or not ResourceLoader.exists(path, "PackedScene"):
			return false
		if not scenes.has(path):
			scenes[path] = load(path) as PackedScene
			if not scenes[path]:
				return false
	# Build off-tree so a missing or malformed mesh never leaves a partial bed.
	var ready: Array[Node3D] = []
	for part in PARTS:
		var holder := _fit(scenes[part[0]], part[1], part[2], part[3], part[4], part[5])
		if not holder:
			for other in ready:
				other.free()
			return false
		ready.append(holder)
	for holder in ready:
		parent.add_child(holder)
	return true


func _fit(scene: PackedScene, label: String, seat: Vector3, size: Vector3,
		angles: Vector3, lift: float) -> Node3D:
	var model := scene.instantiate()
	if not model is Node3D:
		if model:
			model.free()
		return null
	var holder := Node3D.new()
	holder.name = label
	holder.add_child(model)
	var prop := model as Node3D
	prop.transform = Transform3D(Basis.from_euler(angles * (PI / 180.)), Vector3.ZERO) * prop.transform
	var parts: Array[Node] = prop.find_children("*", "MeshInstance3D", true, false)
	if prop is MeshInstance3D:
		parts.append(prop)
	var box := AABB()
	var measured := false
	var mesh_frame := Transform3D.IDENTITY
	for part in parts:
		var inst := part as MeshInstance3D
		if not inst.mesh:
			continue
		var local := inst.transform
		var ancestor := inst.get_parent() as Node3D
		while ancestor and ancestor != holder:
			local = ancestor.transform * local
			ancestor = ancestor.get_parent() as Node3D
		mesh_frame = local
		for surface in inst.mesh.get_surface_count():
			_finish(inst, surface, lift)
			var vertices: PackedVector3Array = inst.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for point in local * vertices:
				box = box.expand(point) if measured else AABB(point, Vector3.ZERO)
				measured = true
	if not box.has_volume() or not box.is_finite():
		holder.free()
		return null
	holder.scale = size / box.size
	var corner := seat - Vector3(size.x, 0., size.z) * .5
	holder.position = corner - box.position * holder.scale
	# The parent is the identity world-space Tides009 group.
	var fitted := AABB(corner, box.size * holder.scale)
	if label == "Quilt009" and parts.size() == 1:
		var cloth := parts[0] as MeshInstance3D
		if cloth.mesh.get_surface_count() == 1 and (cloth.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_NORMAL) != 0:
			fitted = _drape(cloth, holder.transform * mesh_frame)
	holder.set_meta("fitted_bounds", fitted)
	return holder


# The generated quilt is almost planar. Ease each hem over the curved shoulder
# of the mattress, keeping the folded edge higher than the foot of the bed.
func _drape(inst: MeshInstance3D, to_room: Transform3D) -> AABB:
	var arrays := inst.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents := PackedFloat32Array()
	if arrays[Mesh.ARRAY_TANGENT] != null:
		tangents = arrays[Mesh.ARRAY_TANGENT]
	var to_mesh := to_room.affine_inverse()
	var normal_to_room := to_mesh.basis.transposed()
	var normal_to_mesh := to_room.basis.transposed()
	var bounds := AABB()
	for i in points.size():
		var p := to_room * points[i]
		var side := maxf(0., (absf(p.z + .025) - .55) / .515)
		if side > 0.:
			var along := clampf((p.x + 3.72) / 1.92, 0., 1.)
			var height := .151 * (1. - smoothstep(0., 1., along)) + .124 * along * (1. - along)
			p.y -= height * side * side
			points[i] = to_mesh * p
			# Transform the imported shading frame with the derivative of the same bend.
			var slope := .151 * 6. * along * (1. - along) - .124 * (1. - 2. * along)
			var dx := slope * side * side / 1.92 if along < 1. else 0.
			var dz := -2. * height * side * signf(p.z + .025) / .515
			var n := normal_to_room * normals[i]
			n -= Vector3(dx, 0., dz) * n.y
			normals[i] = (normal_to_mesh * n).normalized()
			if not tangents.is_empty():
				var k := i * 4
				var t := to_room.basis * Vector3(tangents[k], tangents[k + 1], tangents[k + 2])
				t.y += dx * t.x + dz * t.z
				t = (to_mesh.basis * t).normalized()
				tangents[k] = t.x
				tangents[k + 1] = t.y
				tangents[k + 2] = t.z
		bounds = bounds.expand(p) if i else AABB(p, Vector3.ZERO)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	if not tangents.is_empty():
		arrays[Mesh.ARRAY_TANGENT] = tangents
	var quilt := ArrayMesh.new()
	quilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	quilt.surface_set_material(0, inst.get_active_material(0))
	inst.mesh = quilt
	return bounds


func _finish(inst: MeshInstance3D, surface: int, lift: float) -> void:
	var source := inst.get_active_material(surface) as BaseMaterial3D
	if not source or not source.albedo_texture or source.emission_enabled:
		return
	if not _finishes.has(source):
		# Retain the imported normal, roughness and metal maps. A little reflected
		# colour keeps cream stitching visible on the shaded side of the room.
		var mat := source.duplicate() as BaseMaterial3D
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission_texture = source.albedo_texture
		mat.emission = source.albedo_color
		mat.emission_energy_multiplier = lift
		_finishes[source] = mat
	inst.set_surface_override_material(surface, _finishes[source])
