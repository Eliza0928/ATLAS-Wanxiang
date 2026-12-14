extends RefCounted
## The paired amber frame and transparent vessel come from the finished portable GLB.
const CLOCK := "res://models/abyss_hourglass_v001.glb"
const FINISH := preload("res://shaders/abyss_hourglass_v011.gdshader")
const GLASS := preload("res://shaders/abyss_glass_v011.gdshader")
const MODEL_SCALE := .2472
var root := Node3D.new()
var stream := ShaderMaterial.new()
var elapsed := 0.


func setup(_room: Node3D, parent: Node3D) -> bool:
	if not ResourceLoader.exists(CLOCK): return false
	var packed := load(CLOCK) as PackedScene
	if packed == null: return false
	var model := packed.instantiate() as Node3D
	if model == null: return false
	root.name = "Hourglass011"
	parent.add_child(root)
	root.position = Vector3(-3.864,1.1152,3.391)
	root.add_child(model)
	model.scale = Vector3.ONE * MODEL_SCALE
	model.rotation.y = deg_to_rad(76.)
	model.position.y = .89991 * MODEL_SCALE
	var materials := {}
	for piece: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for surface in piece.mesh.get_surface_count():
			var old := piece.mesh.surface_get_material(surface) as BaseMaterial3D
			if old == null: return false
			var coating := old.resource_name
			var finish := ShaderMaterial.new()
			if coating.begins_with("BlownGlass011"):
				finish.shader = GLASS
			elif coating.begins_with("WisteriaBrass011"):
				finish.shader = FINISH
				finish.set_shader_parameter("glaze",old.albedo_texture)
				finish.set_shader_parameter("orm",old.roughness_texture)
			elif coating.begins_with("ChrysoliteSand011") or coating.begins_with("FallingSand011"):
				if coating.begins_with("FallingSand011"): finish = stream
				finish.shader = FINISH
				finish.set_shader_parameter("kind",2 if finish == stream else 1)
			else:
				push_warning("Unknown hourglass finish %s" % coating)
				return false
			piece.set_surface_override_material(surface,finish)
			materials[coating] = true
	return materials.size() == 4


func advance(delta: float) -> void:
	elapsed = fmod(elapsed + delta, 1800.)
	stream.set_shader_parameter("time_s",elapsed)
