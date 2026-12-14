extends Node3D
## Keep the two named desk meshes in place so that the market, saved items and
## the original tree, tea service and replay hourglass retain their own nodes.
const PAINT := preload("res://shaders/eden_curios.gdshader")
const FLOWER := "res://models/eden_firefly_bloom_v001.glb"
const ORB := "res://models/eden_weather_orb_v001.glb"
const LAMP_FOOT := Vector3(2.,.8001,-1.55)
const ORB_FOOT := Vector3(3.235,.8001,-1.354)
const ORB_CENTER := ORB_FOOT + Vector3(0,.178,0)
const BULB := LAMP_FOOT + Vector3(-.007,.39056,-.001)
var lamp: ShaderMaterial
var globe: ShaderMaterial
var pollen := OmniLight3D.new()
var weather
var pulse := 0.
var seconds := 0.


func setup(eden: Node3D) -> void:
	weather = eden.weather
	lamp = _fit(eden.room,"Eden flower desk lamp",FLOWER,LAMP_FOOT,.50,7.)
	# Move the orb out of the old hourglass footprint and turn it toward the chair.
	globe = _fit(eden.room,"Eden light orb",ORB,ORB_FOOT,.391,-19.)
	if lamp:
		pollen.name = "BloomLight"
		pollen.position = BULB + Vector3(0,.03,.02)
		pollen.light_color = Color("ffb663")
		pollen.omni_range = .83
		pollen.light_specular = .14
		pollen.light_volumetric_fog_energy = .05
		add_child(pollen)
	else:
		pollen.free()
	_process(0.)


func _fit(room: Node3D, label: String, path: String, base: Vector3, size: float, yaw: float) -> ShaderMaterial:
	var target := room.find_child(label,true,false) as MeshInstance3D
	if not target or not ResourceLoader.exists(path,"PackedScene"):
		return null
	var packed := load(path) as PackedScene
	if not packed: return null
	var model := packed.instantiate() as Node3D
	var parts := model.find_children("*","MeshInstance3D",true,false)
	if parts.size() != 1:
		model.free()
		return null
	var part := parts[0] as MeshInstance3D
	var mesh := part.mesh
	var paint := part.get_active_material(0) as BaseMaterial3D
	model.free()
	if not mesh or not paint or not paint.albedo_texture or not paint.roughness_texture:
		return null
	var finish := ShaderMaterial.new()
	finish.shader = PAINT
	finish.set_shader_parameter("color_map",paint.albedo_texture)
	finish.set_shader_parameter("surface_map",paint.roughness_texture)
	finish.set_shader_parameter("flower",path == FLOWER)
	target.mesh = mesh
	target.global_transform = Transform3D(Basis(Vector3.UP,deg_to_rad(yaw)).scaled(Vector3.ONE * size),base)
	target.material_override = finish
	return finish


func _process(delta: float) -> void:
	seconds += delta
	pulse = maxf(0.,pulse-delta)
	if lamp:
		var warmth := .48+.13*sin(seconds*1.44)+.36*smoothstep(0.,1.8,pulse)
		lamp.set_shader_parameter("light_level",warmth)
		pollen.light_energy = .12+.28*warmth
	if globe:
		globe.set_shader_parameter("weather",weather.blend)


func aimed_at_orb(eye: Vector3, forward: Vector3) -> bool:
	# A direct click on the globe takes precedence over the hourglass's larger halo.
	var offset := ORB_CENTER-eye
	return globe != null and offset.dot(forward)>0. and offset.length()<2.8 and offset.cross(forward).length()<.108
