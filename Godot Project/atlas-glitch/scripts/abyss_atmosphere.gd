extends RefCounted
## Art direction for the integrated room. Both environments belong to Abyss.

static func setup(game) -> void:
	var sea = game.abyss_update
	var water_env: Environment = sea.get_node("WorldEnvironment").get_meta("sea_environment")
	_grade(water_env, .90, .20)
	_grade(game.dry_environment, .95, .23)
	sea.get_node("CabinLight").light_energy = .63
	sea.get_node("BedLight").light_energy = 1.12
	sea.get_node("DeskLight").light_energy = .69
	sea.get_node("DeskLight").light_specular = .18
	# The existing animated shafts lose some of their glow in the thinner fog.
	for shaft in sea.shafts:
		shaft.light_volumetric_fog_energy *= 1.12
	# Reuse the bedside lamp and add a soft bounce below the research desk.
	var reading := sea.get_node("AmberReadingLight") as OmniLight3D
	reading.position = Vector3(-2.64, 1.30, -1.58)
	_soft_fill(reading, Color("ffab6c"), .54)
	var bounce := OmniLight3D.new()
	bounce.name = "DeskBounce"
	bounce.position = Vector3(3.53, 1.34, .11)
	_soft_fill(bounce, Color("ffbf97"), .24)
	sea.add_child(bounce)
	_dim_canopy(sea.get_node("Layout").find_child("AbyssLounge", true, false))
	apply_palette(game)


static func apply_palette(game) -> void:
	var sea = game.abyss_update
	var water_env: Environment = sea.get_node("WorldEnvironment").get_meta("sea_environment")
	var violet: bool = sea.mood == 1
	water_env.ambient_light_color = Color("448daf") if violet else Color("39a9bb")
	water_env.volumetric_fog_density = .017 if violet else .014
	game.dry_environment.ambient_light_color = Color("839cca") if violet else Color("68b3c4")
	sea.get_node("WindowLight").light_color = Color("4984ee") if violet else Color("1795ff")
	sea.get_node("BedLight").light_color = Color("ffad7a") if violet else Color("ffbf89")
	sea.get_node("DeskLight").light_color = Color("fcad77") if violet else Color("ffca9a")
	sea.water.set_shader_parameter("caustics_strength", .35 if violet else .42)
	sea.glints.set_shader_parameter("tint", Vector3(.47, .88, 1.) if violet else Vector3(.42, .95, .88))


static func _grade(env: Environment, exposure: float, ambient: float) -> void:
	env.ambient_light_energy = ambient
	env.glow_intensity = .52
	env.tonemap_exposure = exposure
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.03
	env.adjustment_saturation = .94
	env.ssao_radius = .52
	env.ssao_intensity = 1.6
	env.ssao_power = 1.5
	env.ssao_light_affect = .45


static func _soft_fill(light: OmniLight3D, tint: Color, energy: float) -> void:
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = 2.
	light.omni_attenuation = .88
	light.light_specular = .048
	light.light_volumetric_fog_energy = .025
	light.light_size = .28


static func _dim_canopy(lounge: MeshInstance3D) -> void:
	if not lounge or not lounge.mesh:
		return
	for slot in lounge.mesh.get_surface_count():
		var original := lounge.get_active_material(slot) as BaseMaterial3D
		if not original or not original.emission_enabled:
			continue
		var local := original.duplicate() as BaseMaterial3D
		local.emission_energy_multiplier *= .25
		lounge.set_surface_override_material(slot, local)
