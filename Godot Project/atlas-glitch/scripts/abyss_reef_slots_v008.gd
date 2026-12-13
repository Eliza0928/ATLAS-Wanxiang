extends RefCounted
## Run after the v006 reef pruning and lighting pass. Only the exterior layout
## meshes are swapped. The indoor coral and all animated fish keep their nodes.
const Swap := preload("res://scripts/abyss_decor_base_v007.gd")


static func prepare(layout: Node3D) -> Array[Dictionary]:
	var pairs: Array[Dictionary] = []
	if not is_instance_valid(layout):
		return pairs
	var reef := layout.find_child("AbyssReef", true, false) as MeshInstance3D
	var tide := layout.find_child("AbyssTideGarden", true, false) as MeshInstance3D
	if not reef or not tide or not reef.mesh is ArrayMesh or not tide.mesh is ArrayMesh:
		return pairs
	if reef.mesh.get_surface_count() != 4 or tide.mesh.get_surface_count() != 6:
		return pairs
	var kelp := reef.mesh.surface_get_material(2)
	var sponge := tide.mesh.surface_get_material(3)
	if not kelp or kelp.resource_name != "Ocean | kelp" or not sponge or sponge.resource_name != "Abyss | violet fringe":
		return pairs

	# The right-hand sponge owns a full surface. Check its bounds before removing it.
	var tubes := tide.mesh.surface_get_arrays(3)
	var tube_points: PackedVector3Array = tubes[Mesh.ARRAY_VERTEX]
	if tube_points.size() != 6720 or tubes[Mesh.ARRAY_INDEX].size() != 6720:
		return pairs
	var box := AABB(tube_points[0], Vector3.ZERO)
	for p in tube_points:
		box = box.expand(p)
	if box.position.distance_to(Vector3(3.173, .360, -5.541)) > .004 or box.end.distance_to(Vector3(3.672, 1.250, -4.978)) > .004:
		return pairs

	# The two lettuce clusters share a surface with six kelp stands. In mesh space
	# the last leaf ends at |x|=2.151 and the nearest retained kelp starts at 2.392.
	var leaves := reef.mesh.surface_get_arrays(2)
	var vertices: PackedVector3Array = leaves[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = leaves[Mesh.ARRAY_INDEX]
	if indices.size() != 199080 or vertices.size() != 199080:
		return pairs
	var keep := PackedInt32Array()
	var removed := Vector2i.ZERO
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		if minf(absf(a.x), minf(absf(b.x), absf(c.x))) > 2.25:
			keep.append(indices[i])
			keep.append(indices[i + 1])
			keep.append(indices[i + 2])
			continue
		var side := int(a.x > 0.)
		for p: Vector3 in [a, b, c]:
			if int(p.x > 0.) != side or absf(p.x) < 1.24 or absf(p.x) > 2.16 or p.y < .15 or p.y > .80 or p.z < -5.63 or p.z > -4.85:
				return pairs
		removed[side] += 1
	if removed != Vector2i(960, 960):
		return pairs
	leaves[Mesh.ARRAY_INDEX] = keep
	pairs.append(_pair(reef, 2, leaves))
	pairs.append(_pair(tide, 3, []))
	return pairs


static func _pair(node: MeshInstance3D, slot: int, replacement: Array) -> Dictionary:
	var original := node.mesh as ArrayMesh
	var detail := original.duplicate() as ArrayMesh
	detail.shadow_mesh = null
	var overrides: Array[Material] = []
	for i in original.get_surface_count():
		var mat := node.get_surface_override_material(i)
		overrides.append(mat)
		if mat:
			detail.surface_set_material(i, mat)
	detail.surface_remove(slot)
	if not replacement.is_empty():
		detail.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, replacement)
		detail.surface_set_material(detail.get_surface_count() - 1, node.get_active_material(slot))
	return {"node": node, "original": original, "detail": detail, "overrides": overrides}


static func apply(pairs: Array[Dictionary], enabled: bool) -> void:
	Swap.apply(pairs, enabled)
