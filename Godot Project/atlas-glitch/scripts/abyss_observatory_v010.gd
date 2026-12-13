extends RefCounted
## Starboard only. The room controller owns the original Gallery008 and Desk008 toggle.
const MODEL := "res://models/abyss_observatory_v010.glb"
const FINISH := preload("res://shaders/abyss_observatory_v010.gdshader")
const PARTS := ["Desk010", "GalleryRight010", "Casework010", "Bindings010",
	"Folios010", "Journal010", "JournalBinding010"]
var root: Node3D


func setup(room: Node3D, parent: Node3D) -> bool:
	if is_instance_valid(root) or not is_instance_valid(parent) or not is_instance_valid(room):
		return false
	if not ResourceLoader.exists(MODEL, "PackedScene"):
		return false
	var packed := load(MODEL) as PackedScene
	if not packed:
		return false
	var assembly := packed.instantiate() as Node3D
	if not assembly:
		return false
	var printed := 0
	for label in PARTS:
		var piece := assembly.find_child(label, true, false) as MeshInstance3D
		if not piece or not piece.mesh:
			assembly.free()
			return false
		if label in ["Desk010", "GalleryRight010"]:
			room.call("_tint_furniture", piece)
		for i in piece.mesh.get_surface_count():
			var source := piece.get_active_material(i) as BaseMaterial3D
			if not source: continue
			var is_print: bool = label in ["Folios010", "Journal010"]
			if not is_print and source.resource_name != "AbyssLab_Porcelain": continue
			var mat := ShaderMaterial.new()
			mat.shader = FINISH
			if is_print:
				if not source.albedo_texture:
					assembly.free()
					return false
				mat.set_shader_parameter("atlas", source.albedo_texture)
				mat.set_shader_parameter("kind", 1 if label == "Journal010" else 2)
				printed += 1
			piece.set_surface_override_material(i, mat)
	if printed != 2:
		assembly.free()
		return false
	root = assembly
	root.name = "Observatory010"
	parent.add_child(root)
	return true


func set_enabled(enabled: bool) -> void:
	if is_instance_valid(root):
		root.visible = enabled
