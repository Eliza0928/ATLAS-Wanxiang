extends RefCounted
## Replace the two nine-louver vents on each side wall of the v010 liner.
const FINISH := preload("res://shaders/abyss_gill_v011.gdshader")
const MODEL := "res://models/abyss_gill_cover_v001.glb"
# Centres and dimensions are in the side-wall mesh's local axes.
const PORT := Vector2(-1.2045, 1.2045)
const STARBOARD := Vector2(-1.9715, .0415)
const HEIGHT := 4.714
const SEAT := .0785
const SIZE := Vector3(.575, .200, .043)
const TRIANGLES_PER_VENT := 272
var root: Node3D
var _walls: Array[Dictionary] = []


func setup(room: Node3D, parent: Node3D) -> bool:
	if is_instance_valid(root) or not is_instance_valid(room) or not is_instance_valid(parent):
		return false
	if not ResourceLoader.exists(MODEL, "PackedScene"):
		return false
	var liner := room.find_child("PressureLiner010", true, false)
	if not liner:
		return false
	var port := liner.get_node_or_null("Port010") as MeshInstance3D
	var starboard := liner.get_node_or_null("Starboard010") as MeshInstance3D
	var pairs: Array[Dictionary] = [_filtered_wall(port, PORT), _filtered_wall(starboard, STARBOARD)]
	if pairs[0].is_empty() or pairs[1].is_empty():
		return false
	var scene := load(MODEL) as PackedScene
	if not scene:
		return false
	var template := scene.instantiate() as Node3D
	if not template:
		return false
	var bounds := _prepare_cover(template)
	if not bounds.has_volume() or not bounds.is_finite():
		template.free()
		return false
	var fitting := Node3D.new()
	fitting.name = "GillCovers011"
	fitting.hide()
	var target_parent := parent.global_transform.affine_inverse()
	for i in 2:
		var wall: MeshInstance3D = pairs[i].node
		var centres := PORT if i == 0 else STARBOARD
		for j in 2:
			var holder := Node3D.new()
			holder.name = "Gill%s%s011" % ["Port" if i == 0 else "Starboard", "A" if j == 0 else "B"]
			fitting.add_child(holder)
			var anchor := Vector3(centres[j], HEIGHT, SEAT)
			var target := Transform3D(wall.global_basis, wall.to_global(anchor))
			holder.transform = target_parent * target
			var item := template.duplicate(0) as Node3D
			holder.add_child(item)
			var scale_mesh := SIZE / bounds.size
			var bottom := bounds.get_center()
			bottom.z = bounds.position.z
			var fit := Transform3D(Basis.from_scale(scale_mesh), -bottom * scale_mesh)
			item.transform = fit * template.transform
			holder.set_meta("fitted_bounds", target * AABB(Vector3(-SIZE.x * .5, -SIZE.y * .5, 0.), SIZE))
	template.free()
	_walls = pairs
	root = fitting
	parent.add_child(root)
	return true


func set_enabled(enabled: bool) -> void:
	if not is_instance_valid(root):
		return
	for pair in _walls:
		var wall := pair.node as MeshInstance3D
		if not is_instance_valid(wall) or (wall.mesh != pair.original and wall.mesh != pair.filtered):
			return
	for pair in _walls:
		pair.node.mesh = pair.filtered if enabled else pair.original
	root.visible = enabled


func _prepare_cover(item: Node3D) -> AABB:
	var instances := item.find_children("*", "MeshInstance3D", true, false)
	if item is MeshInstance3D:
		instances.append(item)
	var bounds := AABB()
	var measured := false
	var finishes := {}
	for node in instances:
		var instance := node as MeshInstance3D
		if not instance.mesh:
			continue
		var local := instance.transform
		var ancestor := instance.get_parent() as Node3D
		while ancestor:
			local = ancestor.transform * local
			ancestor = ancestor.get_parent() as Node3D
		for i in instance.mesh.get_surface_count():
			var source := instance.get_active_material(i) as BaseMaterial3D
			if source and source.albedo_texture and source.roughness_texture:
				if not finishes.has(source):
					var finish := ShaderMaterial.new()
					finish.shader = FINISH
					finish.set_shader_parameter("enamel", source.albedo_texture)
					finish.set_shader_parameter("orm", source.roughness_texture)
					finishes[source] = finish
				instance.set_surface_override_material(i, finishes[source])
			var vertices: PackedVector3Array = instance.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for p in local * vertices:
				bounds = bounds.expand(p) if measured else AABB(p, Vector3.ZERO)
				measured = true
	return bounds


func _filtered_wall(wall: MeshInstance3D, centres: Vector2) -> Dictionary:
	if not is_instance_valid(wall) or not wall.mesh is ArrayMesh or wall.mesh.get_surface_count() != 1:
		return {}
	var mesh := wall.mesh as ArrayMesh
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	var counts := Vector2i.ZERO
	# Each position box includes the frame, blades and lower indicator, with
	# room for the shallow bevel. The large wall panel behind it sits at .079.
	var regions: Array[AABB] = []
	for centre in [centres.x, centres.y]:
		regions.append(AABB(Vector3(centre - .288, HEIGHT - .110, .084),
				Vector3(.576, .216, .017)))
	for k in range(0, indices.size(), 3):
		var a := indices[k]
		var b := indices[k + 1]
		var c := indices[k + 2]
		var matched := false
		for j in 2:
			if regions[j].has_point(vertices[a]) and regions[j].has_point(vertices[b]) and regions[j].has_point(vertices[c]):
				counts[j] += 1
				matched = true
				break
		if not matched:
			kept.append(a)
			kept.append(b)
			kept.append(c)
	if counts != Vector2i(TRIANGLES_PER_VENT, TRIANGLES_PER_VENT):
		return {}
	arrays[Mesh.ARRAY_INDEX] = kept
	var filtered := ArrayMesh.new()
	filtered.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	filtered.surface_set_material(0, mesh.surface_get_material(0))
	return {"node": wall, "original": mesh, "filtered": filtered}
