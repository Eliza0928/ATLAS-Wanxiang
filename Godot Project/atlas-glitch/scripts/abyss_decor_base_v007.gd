extends RefCounted
## Only the isolated display objects in AbyssLayout v001. Bounds are in mesh space.
## Each row records the original material, minimum corner and maximum corner.
const LAMP := [
	["Abyss | porcelain", Vector3(4.0165, 2.783, -1.89315), Vector3(4.4375, 3.06139, -1.54685)],
	["Abyss | pearl", Vector3(4.09768, 2.839, -1.81031), Vector3(4.23032, 2.973, -1.67969)],
]
const SHELF_POT := [
	["wood", Vector3(4.07651, 2.783, -0.72120), Vector3(4.32949, 2.978, -0.45080)],
	["plant", Vector3(4.13559, 2.978, -0.65863), Vector3(4.27041, 3.173, -0.51337)],
]
const TEA_POT := [
	["wood", Vector3(-4.18102, 0.645, -2.01739), Vector3(-3.98298, 0.803, -1.79661)],
	["plant", Vector3(-4.14012, 0.803, -1.96322), Vector3(-4.02388, 0.961, -1.85078)],
]


static func prepare(layout: Node, include_lamp: bool, include_planter: bool) -> Array[Dictionary]:
	var pairs: Array[Dictionary] = []
	if not is_instance_valid(layout) or not (include_lamp or include_planter):
		return pairs
	var targets := []
	if include_lamp:
		targets.append_array(LAMP)
	if include_planter:
		targets.append_array(SHELF_POT)
	var gallery := _pair(layout, "AbyssGallery", 22, targets)
	if gallery.is_empty():
		return []
	if include_planter:
		var tea := _pair(layout, "AbyssTea", 12, TEA_POT)
		if tea.is_empty():
			return []
		pairs.append(tea)
	pairs.push_front(gallery)
	return pairs


static func _pair(layout: Node, label: String, count: int, targets: Array) -> Dictionary:
	var node := layout.find_child(label, true, false) as MeshInstance3D
	if not node or not node.mesh is ArrayMesh:
		return {}
	var original := node.mesh as ArrayMesh
	if original.get_surface_count() != count:
		return {}
	var matched := {}
	var overrides: Array[Material] = []
	for i in count:
		overrides.append(node.get_surface_override_material(i))
		var mat := original.surface_get_material(i)
		if not mat:
			continue
		for target in targets:
			if mat.resource_name != target[0]:
				continue
			if matched.has(mat.resource_name):
				return {}
			var points: PackedVector3Array = original.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			if points.is_empty():
				return {}
			var box := AABB(points[0], Vector3.ZERO)
			for point in points:
				box = box.expand(point)
			# Allow for the importer's position quantization, but reject merged surfaces.
			if box.position.distance_to(target[1]) > 0.003 or box.end.distance_to(target[2]) > 0.003:
				return {}
			matched[mat.resource_name] = i
	if matched.size() != targets.size():
		return {}
	var remove := matched.values()
	# Duplicate the imported surfaces to retain their compressed data, LODs and UVs.
	var detail := original.duplicate() as ArrayMesh
	if not detail or detail.get_surface_count() != count:
		return {}
	# An unfiltered shadow mesh would leave the old objects' silhouettes behind.
	detail.shadow_mesh = null
	for i in range(count - 1, -1, -1):
		if i in remove:
			detail.surface_remove(i)
		elif overrides[i]:
			detail.surface_set_material(i, overrides[i])
	if detail.get_surface_count() != count - targets.size():
		return {}
	return {"node": node, "original": original, "detail": detail, "overrides": overrides}


static func apply(pairs: Array[Dictionary], enabled: bool) -> void:
	for pair in pairs:
		if not is_instance_valid(pair.node):
			return
		var item := pair.node as MeshInstance3D
		if not item or (item.mesh != pair.original and item.mesh != pair.detail):
			return
	for pair in pairs:
		var node := pair.node as MeshInstance3D
		var target: Mesh = pair.detail if enabled else pair.original
		if node.mesh == target:
			continue
		# Overrides follow surface indices. Restore them only on the original mesh.
		for i in node.mesh.get_surface_count():
			node.set_surface_override_material(i, null)
		node.mesh = target
		if not enabled:
			for i in pair.overrides.size():
				node.set_surface_override_material(i, pair.overrides[i])
