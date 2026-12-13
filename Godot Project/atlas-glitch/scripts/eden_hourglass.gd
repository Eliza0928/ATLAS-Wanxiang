extends Node3D
## Shared room prop. Only the garden has a desk and a companion.
const DESK_MODEL = preload("res://models/eden_hourglass_v001.glb")
const FIELD_MODEL = preload("res://models/orbit_magnetic_hourglass_v001.glb")
const DISPLAY_HEIGHT = .42
const DESK_POSITION = Vector3(3.04, 1.014, -1.67)
var pivot := Node3D.new()
var motes: Array[MeshInstance3D] = []
var life: Node3D
var elapsed := 0.0
var active := false
var clock := 0.0
var glow := OmniLight3D.new()
var enamel_fx: ShaderMaterial
const AURORA := Color("72ebe8")

var flip: Tween
var inverted := false

func setup(ambient: Node3D, location := DESK_POSITION):
	life = ambient
	name = "WishHourglass"
	process_priority = 10
	position = location
	add_child(pivot)
	var packed := DESK_MODEL if life else FIELD_MODEL
	if packed == null:
		push_error("V2FUN hourglass model missing")
		return
	var model := packed.instantiate() as Node3D
	pivot.add_child(model)
	var bounds := AABB()
	var first := true
	for node in model.find_children("*", "MeshInstance3D", true, false):
		if life:
			var surface := node.get_active_material(0) as StandardMaterial3D
			if surface:
				var enamel := surface.duplicate() as StandardMaterial3D
				enamel.emission_enabled = true
				enamel.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				enamel.emission_texture = surface.albedo_texture
				enamel.emission = Color("ffe1a2")
				enamel.emission_energy_multiplier = 1.65
				node.set_surface_override_material(0, enamel)
		elif node.name == &"MagneticHourglass":
			var source := node.get_active_material(0) as StandardMaterial3D
			if source and source.albedo_texture:
				enamel_fx = ShaderMaterial.new()
				enamel_fx.shader = preload("res://shaders/hourglass_enamel.gdshader")
				enamel_fx.set_shader_parameter("base", source.albedo_texture)
				enamel_fx.set_shader_parameter("accent", AURORA)
				node.material_override = enamel_fx
		var box: AABB = (model.global_transform.affine_inverse() * node.global_transform) * node.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	var factor := DISPLAY_HEIGHT / maxf(bounds.size.y, .001)
	model.scale = Vector3.ONE * factor
	model.position = -bounds.get_center() * factor
	glow.light_color = Color("ffe19e") if life else AURORA
	glow.omni_range = 1.2
	glow.light_energy = .18
	add_child(glow)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = AURORA
	mat.emission_enabled = true
	mat.emission = AURORA
	mat.emission_energy_multiplier = .69
	# The same luminous outline marks all three interactive objects.
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = .14
	ring.outer_radius = .147
	ring.rings = 48
	ring.ring_segments = 8
	rim.mesh = ring
	rim.material_override = mat
	rim.position.y = -.204
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rim)
	var mesh := SphereMesh.new()
	mesh.radius = .018
	mesh.height = .036
	mesh.radial_segments = 8
	mesh.rings = 4
	for i in 20:
		var mote := MeshInstance3D.new()
		mote.mesh = mesh
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mote.hide()
		mote.material_override = mat
		add_child(mote)
		motes.append(mote)

func reset_effect():
	if flip: flip.kill()
	active = false
	elapsed = 0
	inverted = false
	pivot.transform = Transform3D.IDENTITY
	if enamel_fx: enamel_fx.set_shader_parameter("pulse", 0.0)
	glow.light_energy = .18
	for mote in motes: mote.hide()

func activate():
	if flip: flip.kill()
	active = true
	elapsed = 0
	inverted = not inverted
	flip = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	flip.tween_property(pivot, "position:y", .10, .18)
	flip.tween_property(pivot, "rotation:z", PI if inverted else 0.0, .76)
	flip.tween_property(pivot, "position:y", 0.0, .24)

func _process(dt: float):
	if not is_visible_in_tree(): return
	clock += dt
	if active: elapsed += dt
	var duration := 8.0 if life else 1.8
	var strength := sin(PI * clampf(elapsed / duration, 0, 1)) if active else 0.0
	for i in motes.size():
		motes[i].visible = active or i < 5
		var phase := clock * .16 + elapsed * .36 + float(i) / motes.size()
		var angle := float(i) * 2.4 + clock * .3
		var radius := .14 + strength * .15
		motes[i].scale = Vector3.ONE * (.22 + .4 * strength)
		motes[i].position = Vector3(cos(angle) * radius, fposmod(phase, 1.0) * (.5 + strength) - .18, sin(angle) * radius)
	glow.light_energy = .18 + strength * .4
	if active and enamel_fx: enamel_fx.set_shader_parameter("pulse", strength)
	if active and life:
		if not life.pod_materials.is_empty():
			life.pod_materials[0].emission_energy_multiplier += strength * 3.0
		if not life.pod_lights.is_empty(): life.pod_lights[0].light_energy += strength
		life.companion.position += Vector3(.4, .12, .5) * strength
	if active and elapsed >= duration:
		active = false
