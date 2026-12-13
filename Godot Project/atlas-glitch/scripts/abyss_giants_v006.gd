extends RefCounted
## The layout owns both paths. Only the two mesh instances at their centres change.
const WHALE := preload("res://models/ocean_whale_v001.glb")
const MANTA := preload("res://models/ocean_manta_ray_v001.glb")
const PELAGIC_LAYER := 1 << 15

var players: Array[AnimationPlayer] = []

func setup(room: Node) -> void:
	_mount(room.whale, WHALE, 0.82, 0.04)
	_mount(room.manta, MANTA, 0.78, 0.31)
	# The old vertex-deformation materials have no remaining surfaces to animate.
	room.swimmers.clear()
	# Keep the cool key on the two distant swimmers, clear of the window and the shoal.
	var key := DirectionalLight3D.new()
	key.name = "PelagicKey"
	key.light_cull_mask = PELAGIC_LAYER
	key.light_color = Color("#8de2ff")
	key.light_energy = 1.8
	key.light_specular = 0.33
	key.light_volumetric_fog_energy = 0.0
	key.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	key.basis = Basis.looking_at(Vector3(0.41, -0.76, -0.53))
	room.add_child(key)

func _mount(anchor: MeshInstance3D, source: PackedScene, pace: float, phase: float) -> void:
	var model := source.instantiate() as Node3D
	var original := anchor.get_aabb()
	anchor.add_child(model)
	var bounds := AABB()
	var paints := {}
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.name == &"Spout":
			part.hide()
			continue
		var local := model.global_transform.affine_inverse() * part.global_transform
		var box := local * part.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
		part.layers = PELAGIC_LAYER
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in part.mesh.get_surface_count():
			var base := part.mesh.surface_get_material(surface) as BaseMaterial3D
			if not base or not base.albedo_texture:
				continue
			if not paints.has(base):
				var paint := base.duplicate() as BaseMaterial3D
				# Multiply by the sampled albedo to keep dark skin, belly and markings distinct.
				paint.emission_enabled = true
				paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				if base.resource_name == "Whale_Light":
					paint.albedo_color = Color("#6684a6")
				paint.emission_texture = base.albedo_texture
				paint.emission = Color("#93deff") * paint.albedo_color
				paint.emission_energy_multiplier = 0.16
				paint.rim_enabled = true
				paint.rim = 0.19
				paint.rim_tint = 0.53
				paints[base] = paint
			part.set_surface_override_material(surface, paints[base])
	# The old meshes point down -X. Both new rigs face +Z, with origins under the belly.
	var scale_factor := original.size.x / bounds.size.z
	model.basis = Basis(Vector3.UP, -PI * 0.5).scaled(Vector3.ONE * scale_factor)
	model.position = original.get_center() - model.basis * bounds.get_center()
	anchor.mesh = null

	var player := model.get_node("AnimationPlayer") as AnimationPlayer
	var clip := player.get_animation("Swim").duplicate() as Animation
	clip.loop_mode = Animation.LOOP_LINEAR
	var library := AnimationLibrary.new()
	library.add_animation(&"Swim", clip)
	player.add_animation_library(&"Pelagic", library)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.speed_scale = pace
	player.play(&"Pelagic/Swim")
	player.seek(phase * clip.length, true)
	players.append(player)

func advance(delta: float) -> void:
	for player in players:
		player.advance(delta)

