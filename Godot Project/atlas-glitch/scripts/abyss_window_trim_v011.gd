extends RefCounted
## The two guards sit inside the original lit gasket of the panoramic window.
const MODEL := "res://models/abyss_window_trim_v001.glb"
const FINISH := preload("res://shaders/abyss_window_trim_v011.gdshader")
const ARM_LENGTH := .330
const THICKNESS := .055
# Frame-local metres. The gasket centre lines are at X = 4.365 and Y = .135,
# with an 18 mm radius. The front of the old champagne lip is at Z = -4.291.
const OUTER_X := 4.338
const LOWER_Y := .162
const BACK_Z := -4.306
const MIRROR_X := Basis(Vector3.LEFT, Vector3.UP, Vector3.BACK)

var root: Node3D


func setup(room: Node3D, parent: Node3D) -> bool:
	if is_instance_valid(root) or not is_instance_valid(room) or not is_instance_valid(parent):
		return false
	var frame := room.get_node_or_null("Layout/AbyssFrame") as MeshInstance3D
	if not frame or not frame.mesh or not ResourceLoader.exists(MODEL, "PackedScene"):
		return false
	var scene := load(MODEL) as PackedScene
	if not scene:
		return false
	var asset := scene.instantiate() as Node3D
	if not asset:
		return false

	var assembly := Node3D.new()
	assembly.name = "WindowTrim011"
	assembly.hide()
	parent.add_child(assembly)
	assembly.global_transform = frame.global_transform
	var right := Node3D.new()
	right.name = "StarboardWindowTrim011"
	assembly.add_child(right)
	right.add_child(asset)
	var box := _geometry_bounds(right)
	if not box.is_finite() or not box.has_volume():
		assembly.free()
		return false
	for node in right.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for surface in part.mesh.get_surface_count():
			var source := part.get_active_material(surface) as BaseMaterial3D
			if not source or not source.albedo_texture or not source.roughness_texture:
				assembly.free()
				return false
			var material := ShaderMaterial.new()
			material.shader = FINISH
			material.set_shader_parameter("titanium", source.albedo_texture)
			material.set_shader_parameter("orm", source.roughness_texture)
			part.set_surface_override_material(surface, material)

	# Use one scale in the face plane so the cast arms retain their width and
	# their bend remains circular. Thickness follows the mounting allowance.
	var scale_xy := ARM_LENGTH / maxf(box.size.x, box.size.y)
	var scale_z := THICKNESS / box.size.z
	var basis := Basis.from_scale(Vector3(scale_xy, scale_xy, scale_z))
	var offset := Vector3(OUTER_X - scale_xy * box.end.x,
			LOWER_Y - scale_xy * box.position.y, BACK_Z - scale_z * box.position.z)
	right.transform = Transform3D(basis, offset)
	var left := right.duplicate() as Node3D
	left.name = "PortWindowTrim011"
	left.transform = Transform3D(MIRROR_X, Vector3.ZERO) * right.transform
	assembly.add_child(left)
	root = assembly
	return true


func _geometry_bounds(holder: Node3D) -> AABB:
	var vertices := PackedVector3Array()
	var to_face := holder.global_transform.affine_inverse()
	for node in holder.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if not part.mesh:
			continue
		var placement := to_face * part.global_transform
		for surface in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(surface)
			var local: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			vertices.append_array(placement * local)
	if vertices.is_empty():
		return AABB()
	var box := AABB(vertices[0], Vector3.ZERO)
	for point in vertices:
		box = box.expand(point)
	return box


func set_enabled(enabled: bool) -> void:
	if is_instance_valid(root):
		root.visible = enabled
