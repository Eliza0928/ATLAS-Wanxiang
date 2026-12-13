extends RefCounted
## Light transmitted through the existing V2Fun bell falls onto the porcelain below.
const MODEL := "res://models/abyss_tea_v010.glb"
const GLASS := preload("res://shaders/abyss_bell_v010.gdshader")
const CHINA := preload("res://shaders/abyss_tea_v010.gdshader")
const CENTER := Vector3(-3.88,0.,-1.895)
var root: Node3D
var pool: SpotLight3D
var bounce: OmniLight3D
var _time := 0.
var _bell: MeshInstance3D
var _prior: ShaderMaterial
var _old_light: OmniLight3D
var _finish := ShaderMaterial.new()
var _table: Dictionary = {}


func setup(room: Node3D, parent: Node3D) -> bool:
	var holder := room.find_child("MedusaLantern009", true, false)
	_old_light = room.find_child("PearlGlow009", true, false) as OmniLight3D
	if not holder or not _old_light or not ResourceLoader.exists(MODEL): return false
	var meshes := holder.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() != 1: return false
	_bell = meshes[0] as MeshInstance3D
	_prior = _bell.get_surface_override_material(0) as ShaderMaterial
	if not _prior or not _prior.get_shader_parameter("glaze"): return false
	_finish.shader = GLASS
	for key in ["glaze","orm"]:
		_finish.set_shader_parameter(key,_prior.get_shader_parameter(key))
	_finish.set_shader_parameter("hook",holder.global_position)
	var scene := load(MODEL) as PackedScene
	if not scene: return false
	root = scene.instantiate() as Node3D
	if not root: return false
	root.name = "Teahouse010"
	parent.add_child(root)
	root.position = CENTER
	for label in ["FlutedPedestal010","LagoonTop010","TidalPorcelain010","ButterFold010"]:
		var part := root.find_child(label,true,false) as MeshInstance3D
		if not part or not part.mesh: return false
		for s in part.mesh.get_surface_count():
			var src := part.get_active_material(s) as BaseMaterial3D
			if not src: return false
			var name := src.resource_name.trim_prefix("Tea10_")
			if not _table.has(name):
				var mat := ShaderMaterial.new()
				mat.shader = CHINA
				mat.resource_name = name
				mat.set_shader_parameter("pigment",src.albedo_color)
				mat.set_shader_parameter("metal",src.metallic)
				mat.set_shader_parameter("rough",src.roughness)
				mat.set_shader_parameter("center", CENTER)
				var kind := 0
				if name == "Lagoon": kind = 1
				elif name in ["Crumb","Brioche","Toast"]: kind = 2
				elif name in ["Nacre","Porcelain"]: kind = 3
				elif name == "Gold": kind = 4
				elif name == "Aqua": kind = 5
				mat.set_shader_parameter("kind",kind)
				_table[name] = mat
			part.set_surface_override_material(s,_table[name])
	pool = SpotLight3D.new()
	pool.name = "LanternPool010"
	parent.add_child(pool)
	pool.position = holder.global_position + Vector3(0.,-.737,0.)
	pool.look_at(CENTER + Vector3.UP*.64)
	pool.light_color = Color("#ffcb92")
	pool.spot_angle = 25.7
	pool.spot_angle_attenuation = .82
	pool.spot_range = 2.94
	pool.spot_attenuation = .78
	pool.light_specular = .24
	pool.light_volumetric_fog_energy = 1.28
	pool.shadow_enabled = true
	pool.shadow_bias = .033
	pool.shadow_normal_bias = .39
	pool.shadow_blur = 2.35
	pool.light_size = .118
	pool.shadow_opacity = .63
	# The glass casts colour into the wall recess independently of the warm reading pool.
	bounce = OmniLight3D.new()
	bounce.name = "GlassBounce010"
	parent.add_child(bounce)
	bounce.position = holder.global_position+Vector3(-.15,-.428,.012)
	bounce.light_color = Color("#6be3f6")
	bounce.omni_range = 1.62
	bounce.omni_attenuation = .81
	bounce.light_specular = .082
	bounce.light_volumetric_fog_energy = .16
	advance(0.)
	return true


func set_enabled(enabled: bool) -> void:
	_bell.set_surface_override_material(0,_finish if enabled else _prior)
	_old_light.visible = not enabled


func advance(delta: float) -> void:
	_time = fposmod(_time+delta,TAU*20.)
	var pulse := sin(_time*1.05)
	pool.light_energy = 1.16+.114*pulse
	bounce.light_energy = .56+.083*sin(_time*1.05-.63)
	_finish.set_shader_parameter("age",_time)
	if _table.has("Lagoon"):
		_table.Lagoon.set_shader_parameter("age",_time)
