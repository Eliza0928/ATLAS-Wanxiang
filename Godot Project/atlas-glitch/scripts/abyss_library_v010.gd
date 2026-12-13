extends RefCounted
## The v010 room switches both halves of Gallery008 together. This helper only
## owns the original cabinet and the complete replacement for the left bay.
const MODEL := "res://models/abyss_library_v010.glb"
const FINISH := preload("res://shaders/abyss_library_v010.gdshader")
const PARTS := ["LibraryCase010", "LibraryShelf010", "ReadingPearl010", "SeaAtlases010"]
var _cabinet: MeshInstance3D
var _was_visible := true
var _materials: Dictionary = {}


func setup(room: Node3D, parent: Node3D) -> bool:
	if not room or not parent or parent.has_node("Library010") or not ResourceLoader.exists(MODEL):
		return false
	var original := room.get_node_or_null("Layout/AbyssPearlCabinet") as MeshInstance3D
	var asset := load(MODEL) as PackedScene
	if not original or not original.mesh or not asset:
		return false
	var library := asset.instantiate() as Node3D
	if not library:
		return false
	for label in PARTS:
		var item := library.find_child(label, true, false) as MeshInstance3D
		if not item or not item.mesh or not item.mesh.get_surface_count():
			library.free()
			return false
		for idx in item.mesh.get_surface_count():
			var source := item.get_active_material(idx) as BaseMaterial3D
			if source and source.resource_name.begins_with("L10_"):
				item.set_surface_override_material(idx, _finish(source))
	library.name = "Library010"
	parent.add_child(library)
	_cabinet = original
	_was_visible = original.visible
	var pearl := OmniLight3D.new()
	pearl.name = "PearlLight010"
	pearl.position = Vector3(-3.92, 1.245, 2.171)
	pearl.light_color = Color("#ffba82")
	pearl.light_energy = .102
	pearl.omni_range = 1.16
	pearl.omni_attenuation = .85
	pearl.light_specular = .18
	pearl.light_volumetric_fog_energy = 0.
	library.add_child(pearl)
	var wash := SpotLight3D.new()
	wash.name = "ShelfWash010"
	wash.position = Vector3(-4.028, 1.991, 2.81)
	wash.rotation_degrees = Vector3(-90., 0., 0.)
	wash.light_color = Color("#ffdfac")
	wash.light_energy = .36
	wash.light_specular = .16
	wash.light_volumetric_fog_energy = 0.
	wash.spot_range = 1.47
	wash.spot_angle = 43.
	wash.spot_attenuation = .72
	library.add_child(wash)
	return true


func set_enabled(value: bool) -> void:
	if is_instance_valid(_cabinet):
		_cabinet.visible = _was_visible and not value


func _finish(src: BaseMaterial3D) -> ShaderMaterial:
	if not _materials.has(src):
		var mat := ShaderMaterial.new()
		mat.shader = FINISH
		mat.resource_name = src.resource_name
		mat.set_shader_parameter("tint", src.albedo_color)
		mat.set_shader_parameter("rough", src.roughness)
		mat.set_shader_parameter("metal", src.metallic)
		var label := src.resource_name.trim_prefix("L10_")
		var kind := 0
		if label in ["Opal", "Seafoam", "Rose", "Lagoon", "Glaze"]:
			kind = 1
		elif label in ["Brass", "Bronze", "Foil"]:
			kind = 2
		elif label.begins_with("Cloth") or label == "Ribbon":
			kind = 3
		elif label == "Moon":
			kind = 4
		elif label in ["Tide", "Recess"]:
			kind = 5
		mat.set_shader_parameter("finish", kind)
		_materials[src] = mat
	return _materials[src]
