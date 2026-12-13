extends RefCounted
## The original skylight, roof strips and cabin light remain intact behind the new fitting.
const MODEL := "res://models/abyss_starlight_v010.glb"
const FINISH := preload("res://shaders/abyss_starlight_v010.gdshader")
const COATS := ["Nacre010", "Champagne010", "Lagoon010", "Aquamarine010",
	"Tourmaline010", "Pearl010", "Moonstone010"]
const ANCHOR := Vector3(0., 5.624, .16)
var root: Node3D
var bounce: OmniLight3D
var _glass: Array[ShaderMaterial] = []
var _elapsed := 0.


func setup(room: Node3D, parent: Node3D) -> bool:
	if is_instance_valid(root) or not is_instance_valid(room) or not is_instance_valid(parent):
		return false
	if not ResourceLoader.exists(MODEL, "PackedScene"):
		return false
	var scene := load(MODEL) as PackedScene
	if not scene:
		return false
	var lamp := scene.instantiate() as Node3D
	if not lamp:
		return false
	for i in COATS.size():
		var item := lamp.find_child(COATS[i], true, false) as MeshInstance3D
		if not item or not item.mesh:
			lamp.free()
			_glass.clear()
			return false
		var coat := ShaderMaterial.new()
		coat.shader = FINISH
		coat.set_shader_parameter("finish", i)
		item.material_override = coat
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i >= 3:
			_glass.append(coat)
	root = lamp
	root.name = "Starlight010"
	root.position = ANCHOR
	parent.add_child(root)
	bounce = OmniLight3D.new()
	bounce.name = "StarlightBounce010"
	bounce.position = Vector3(0., -.70, 0.)
	bounce.light_color = Color("#ffd3a3")
	bounce.omni_range = 2.65
	bounce.omni_attenuation = .92
	bounce.light_specular = .18
	bounce.light_volumetric_fog_energy = .02
	root.add_child(bounce)
	advance(0.)
	return true


func set_enabled(enabled: bool) -> void:
	if is_instance_valid(root):
		root.visible = enabled


func advance(delta: float) -> void:
	if not is_instance_valid(root) or not root.visible:
		return
	_elapsed = fposmod(_elapsed + delta, 8.)
	var pulse := 1. + .052 * sin(_elapsed * TAU / 8.)
	bounce.light_energy = .24 * pulse
	for coating in _glass:
		coating.set_shader_parameter("breath", pulse)
