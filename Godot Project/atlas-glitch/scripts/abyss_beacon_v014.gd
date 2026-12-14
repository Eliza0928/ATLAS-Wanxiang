extends Node3D
## A sea-glass marker at the foot of the panorama, resting on the satin deck.
const LAMP := preload("res://models/abyss_return_lamp_v001.glb")
const GLASS := preload("res://shaders/abyss_beacon_v014.gdshader")

var lens := ShaderMaterial.new()
var spill := OmniLight3D.new()
var pool := StandardMaterial3D.new()


func _ready() -> void:
	position = Vector3(2.25, 0.0, -4.04)
	rotation.y = deg_to_rad(-26.0)
	var model := LAMP.instantiate() as Node3D
	add_child(model)
	model.scale = Vector3.ONE * (0.30 / 0.18)
	var shell := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var source := shell.get_active_material(0) as BaseMaterial3D
	lens.shader = GLASS
	lens.set_shader_parameter("glaze", source.albedo_texture)
	lens.set_shader_parameter("orm", source.roughness_texture)
	shell.set_surface_override_material(0, lens)
	spill.name = "SeaGlassSpill"
	add_child(spill)
	spill.position = Vector3(0.0, 0.195, 0.015)
	spill.omni_range = 0.57
	spill.omni_attenuation = 0.74
	spill.light_specular = 0.0
	spill.light_volumetric_fog_energy = 0.14
	_add_reflection()
	advance(0.0, 0)


func _add_reflection() -> void:
	# The recessed foot blocks the centre of the light pool on the polished deck.
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, 0.21, 0.29, 0.40, 0.65, 1.0])
	falloff.colors = PackedColorArray([
		Color.BLACK, Color.BLACK, Color(0.3, 0.77, 0.95, 0.21),
		Color(0.3, 0.90, 1.0, 0.17), Color(0.24, 0.80, 1.0, 0.045), Color(0.24, 0.80, 1.0, 0.0)
	])
	var gradient := GradientTexture2D.new()
	gradient.gradient = falloff
	gradient.fill = GradientTexture2D.FILL_RADIAL
	gradient.fill_from = Vector2(0.5, 0.5)
	gradient.fill_to = Vector2(1.0, 0.5)
	pool.albedo_texture = gradient
	pool.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pool.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var patch := PlaneMesh.new()
	patch.size = Vector2(0.76, 0.76)
	patch.material = pool
	var reflection := MeshInstance3D.new()
	reflection.name = "DeckReflection"
	reflection.mesh = patch
	reflection.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reflection.position.y = 0.001
	add_child(reflection)


func advance(seconds: float, mood: int) -> void:
	var breath := 0.5 + 0.5 * sin(seconds * 1.12)
	var tint := Color("#69ffcf") if mood == 0 else Color("#74fbea")
	spill.light_color = tint
	spill.light_energy = 0.085 + 0.042 * breath
	pool.albedo_color = Color(tint, 0.48 + 0.24 * breath)
	lens.set_shader_parameter("tide", breath)
	lens.set_shader_parameter("tint", tint)
