extends RefCounted
## The layout owns both paths. Only the two mesh instances at their centres change.
const WHALE := preload("res://models/abyss_humpback_v001.glb")
var whale_skin: ShaderMaterial
const MANTA := preload("res://models/ocean_manta_ray_v001.glb")
const PELAGIC_LAYER := 1 << 15

var players: Array[AnimationPlayer] = []

func setup(room: Node) -> void:
	_mount_humpback(room)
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

func _mount_humpback(room) -> void:
	# The fitted v014 mesh faces -X and already uses the patrol's metre scale.
	# Keep the existing node and transform so camera and movement stay in sync.
	var anchor := room.whale as MeshInstance3D
	var model := WHALE.instantiate() as Node3D
	model.name = "Humpback014"
	anchor.add_child(model)
	var body := model.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var surface := body.get_active_material(0) as BaseMaterial3D
	whale_skin = ShaderMaterial.new()
	whale_skin.shader = preload("res://shaders/abyss_humpback_v014.gdshader")
	whale_skin.set_shader_parameter("skin",surface.albedo_texture)
	whale_skin.set_shader_parameter("finish",surface.roughness_texture)
	whale_skin.set_shader_parameter("swell",preload("res://shaders/ocean_swell_v001.png"))
	body.material_override = whale_skin
	body.layers = PELAGIC_LAYER
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.extra_cull_margin = 1.1
	anchor.mesh = null
	# The wider fins need the v014 gap between the two distant ridges.
	var ridge := room.get_node("Layout/AbyssReef") as Node3D
	ridge.scale = Vector3(1.20,1.,.65)
	ridge.position = Vector3(0.,-.20,-1.935)


func light_surface(room) -> void:
	if not whale_skin: return
	whale_skin.set_shader_parameter("seconds",room.t)
	whale_skin.set_shader_parameter("violet",float(room.mood))
	var toward_glass: float = room.whale.global_basis.x.z
	whale_skin.set_shader_parameter("curvature",.016+.148*toward_glass*toward_glass)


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
				paint.emission_texture = base.albedo_texture
				paint.emission = Color("#93deff") * paint.albedo_color
				paint.emission_energy_multiplier = 0.16
				paint.rim_enabled = true
				paint.rim = 0.19
				paint.rim_tint = 0.53
				paints[base] = paint
			part.set_surface_override_material(surface, paints[base])
	# Reorient only the ray. Its rig faces +Z with the origin below its belly.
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

