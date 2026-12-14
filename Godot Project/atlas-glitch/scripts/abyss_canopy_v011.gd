extends RefCounted
## Replace the suspended lounge's bell while retaining its working reading light and rigging.
const MODEL := "res://models/abyss_canopy_v001.glb"
const Swap := preload("res://scripts/abyss_decor_base_v007.gd")
const FINISH := preload("res://shaders/abyss_canopy_v011.gdshader")
const SIZE := Vector3(1.61, .69, 1.61)
const CROWN_HEIGHT := 2.927
const YAW := 120.

# Contiguous triangle runs in AbyssLounge, measured by connected components after import.
# Each row identifies the triangle interval [first, end), original index count, and
# local Y bounds of the removed triangles. Seat, eyelets, tendrils and lamp are separate.
const BELL := {
	"AbyssLounge_Champagne": [3008, 4516, 21732, 2.1759, 2.9359], # rim and crown ferrule
	"AbyssLounge_LuminousTeal": [1180, 2332, 19368, 2.2207, 2.3170], # luminous rim
	"AbyssLounge_JellyBell": [0, 1388, 6984, 2.1930, 2.9655], # six gores and crown cap
	"AbyssLounge_GlassMint": [0, 1056, 9600, 2.1930, 2.8624], # six alternating gores
	"AbyssLounge_Porcelain": [0, 2688, 13140, 2.1810, 2.8666], # lining and meridians
	"AbyssLounge_Opaline": [0, 1632, 6180, 2.1360, 2.2060], # twelve fringe pearls
}

var root: Node3D
var _pair: Array[Dictionary] = []


func setup(room: Node3D, parent: Node3D) -> bool:
	if is_instance_valid(root) or not is_instance_valid(room) or not is_instance_valid(parent):
		return false
	if not ResourceLoader.exists(MODEL, "PackedScene"):
		return false
	var chair := room.get_node_or_null("Layout/AbyssLounge") as MeshInstance3D
	if not chair or not chair.mesh is ArrayMesh:
		return false
	var scene := load(MODEL) as PackedScene
	var holder := _fitted(scene) if scene else null
	if not holder:
		return false
	var pair := _prepare(chair)
	if pair.is_empty():
		holder.free()
		return false
	_pair.append(pair)
	root = holder
	root.name = "Canopy011"
	root.hide()
	parent.add_child(root)
	root.global_transform = chair.global_transform * root.transform
	var local_box: AABB = root.get_meta("fitted_bounds")
	root.set_meta("fitted_bounds", room.global_transform.affine_inverse() * chair.global_transform * local_box)
	return true


func set_enabled(enabled: bool) -> void:
	if not is_instance_valid(root):
		return
	Swap.apply(_pair, enabled)
	root.visible = enabled and _pair[0].node.mesh == _pair[0].detail


func _prepare(chair: MeshInstance3D) -> Dictionary:
	var original := chair.mesh as ArrayMesh
	if not original or original.get_surface_count() != 11:
		return {}
	var slots: Dictionary = {}
	var lamp_bezel: Array = []
	var overrides: Array[Material] = []
	for i in original.get_surface_count():
		overrides.append(chair.get_surface_override_material(i))
		var material := original.surface_get_material(i)
		if not material or not BELL.has(material.resource_name):
			continue
		var run: Array = BELL[material.resource_name]
		var arrays := original.surface_get_arrays(i)
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if index.size() != run[2]:
			return {}
		var first := int(run[0]) * 3
		var end := int(run[1]) * 3
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var low := INF
		var high := -INF
		for j in range(first, end):
			var height := vertices[index[j]].y
			low = minf(low, height)
			high = maxf(high, height)
		if absf(low - float(run[3])) > .001 or absf(high - float(run[4])) > .001:
			return {}
		var kept := index.slice(0, first)
		kept.append_array(index.slice(end))
		arrays[Mesh.ARRAY_INDEX] = kept
		# Seat stays still. The three upper bridle tips meet the new shoulder,
		# and the nine tendrils meet its inner lip at their existing headings.
		if material.resource_name == "AbyssLounge_Champagne":
			for j in vertices.size():
				var p := vertices[j]
				if p.y > 2.75 and p.y < 2.79 and Vector2(p.x, p.z).length() > .30:
					vertices[j].y -= .037
		elif material.resource_name in ["AbyssLounge_JellyBell", "AbyssLounge_GlassMint"]:
			for j in vertices.size():
				var p := vertices[j]
				var weight := smoothstep(2.22, 2.29, p.y)
				if weight > 0. and p.y < 2.31:
					vertices[j] += .018 * weight * Vector3(p.x, 0., p.z).normalized()
		elif material.resource_name in ["AbyssLounge_Porcelain", "AbyssLounge_Opaline"]:
			# Each reading-lamp part is 428 triangles, first among the retained
			# porcelain / opaline indices. Lower both into the new crown recess.
			var lamp_indices := kept.slice(0, 428 * 3)
			for vertex in lamp_indices:
				if vertices[vertex].y < 2.69 or vertices[vertex].y > 2.79:
					return {}
			for j in vertices.size():
				if vertices[j].y > 2.69:
					vertices[j].y -= .021
			if material.resource_name == "AbyssLounge_Porcelain":
				lamp_bezel = arrays.duplicate()
				lamp_bezel[Mesh.ARRAY_VERTEX] = vertices
				lamp_bezel[Mesh.ARRAY_INDEX] = lamp_indices
				arrays[Mesh.ARRAY_INDEX] = kept.slice(428 * 3)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		slots[i] = arrays
	if slots.size() != BELL.size():
		return {}
	var detail := original.duplicate() as ArrayMesh
	detail.shadow_mesh = null
	for i in original.get_surface_count():
		if overrides[i]:
			detail.surface_set_material(i, overrides[i])
	for i in range(original.get_surface_count() - 1, -1, -1):
		if slots.has(i):
			detail.surface_remove(i)
	for i: int in slots:
		detail.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, slots[i])
		var finish := overrides[i] if overrides[i] else original.surface_get_material(i)
		var label := original.surface_get_material(i).resource_name
		if label == "AbyssLounge_Opaline":
			finish = _lamp_finish(2)
		elif label == "AbyssLounge_Champagne" and finish is BaseMaterial3D:
			var brass := finish.duplicate() as BaseMaterial3D
			brass.emission_enabled = true
			brass.emission = Color(.87, .64, .39)
			brass.emission_energy_multiplier = .16
			finish = brass
		detail.surface_set_material(detail.get_surface_count() - 1, finish)
	detail.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lamp_bezel)
	detail.surface_set_material(detail.get_surface_count() - 1, _lamp_finish(1))
	return {"node": chair, "original": original, "detail": detail, "overrides": overrides}


func _lamp_finish(kind: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	mat.set_shader_parameter("fitting", kind)
	return mat


func _fitted(scene: PackedScene) -> Node3D:
	var model := scene.instantiate() as Node3D
	if not model:
		return null
	var holder := Node3D.new()
	holder.add_child(model)
	model.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(YAW)), Vector3.ZERO) * model.transform
	var parts := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		parts.append(model)
	var bounds := AABB()
	var measured := false
	for part in parts:
		var item := part as MeshInstance3D
		if not item.mesh:
			continue
		var local := item.transform
		var ancestor := item.get_parent() as Node3D
		while ancestor and ancestor != holder:
			local = ancestor.transform * local
			ancestor = ancestor.get_parent() as Node3D
		for i in item.mesh.get_surface_count():
			var source := item.get_active_material(i) as BaseMaterial3D
			if not source or not source.albedo_texture or not source.roughness_texture:
				holder.free()
				return null
			var glaze := ShaderMaterial.new()
			glaze.shader = FINISH
			glaze.set_shader_parameter("nacre", source.albedo_texture)
			glaze.set_shader_parameter("metal_rough", source.roughness_texture)
			item.set_surface_override_material(i, glaze)
			var points: PackedVector3Array = item.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for p in local * points:
				bounds = bounds.expand(p) if measured else AABB(p, Vector3.ZERO)
				measured = true
	if not measured or not bounds.has_volume():
		holder.free()
		return null
	holder.scale = SIZE / bounds.size
	var apex := bounds.get_center()
	apex.y = bounds.end.y
	holder.position = Vector3.UP * CROWN_HEIGHT - apex * holder.scale
	holder.set_meta("fitted_bounds", AABB(holder.position + bounds.position * holder.scale, SIZE))
	return holder
