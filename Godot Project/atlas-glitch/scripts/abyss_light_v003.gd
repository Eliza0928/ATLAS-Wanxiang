extends "res://scripts/abyss_light_v002.gd"
## Iridescence. Scene-local overrides preserve the old light study and the team lobby.
const Interiors = preload("res://scripts/abyss_furnish_v003.gd")
const Shelf = preload("res://scripts/abyss_reef_v003.gd")
const Medusa = preload("res://shaders/abyss_medusa_v003.gdshader")
const Swell = preload("res://shaders/abyss_swim_v003.gdshader")
var membranes: Array[ShaderMaterial] = []
var swimmers: Array[ShaderMaterial] = []
var origin_aa: Array = []
var cloak := 0.0
var quality := 2
var garden: ShaderMaterial
var shelf_finish: ShaderMaterial

func _ready() -> void:
	super._ready()
	var view := get_viewport()
	origin_aa = [view.msaa_3d, view.screen_space_aa, view.use_debanding]
	view.use_debanding = true
	_set_quality(quality)
	var environment: Environment = $WorldEnvironment.environment
	environment.ssao_enabled = true
	environment.ssao_radius = .39
	environment.ssao_intensity = 1.76
	environment.ssao_power = 1.43
	environment.ssao_detail = .68
	environment.ssao_light_affect = .35
	environment.glow_hdr_threshold = 1.10
	environment.glow_bloom = .046
	environment.glow_strength = 1.08
	environment.glow_intensity = .78
	environment.ambient_light_energy = .28
	$BedLight.light_energy = .85
	$DeskLight.light_energy = .79
	$JellyLight.light_volumetric_fog_energy = .84
	$CabinLight.light_energy = .85
	_add_local_light("PearlNightlight", Vector3(-3.53,1.37,2.28), Color("#ffbd8a"), .135,1.62)
	_add_local_light("AmberReadingLight", Vector3(-3.26,1.91,-1.72), Color("#ffad70"), .17,1.73)
	_add_local_light("PearlReflection", Vector3(-1.72,1.94,.54), Color("#93d9ff"), .26,2.92)
	Interiors.apply($Layout)
	Shelf.apply($Layout)
	shelf_finish = $Layout/AbyssContinentalShelf.material_override
	garden = preload("res://scripts/abyss_garden_v003.gd").apply($Layout)
	_tune_marine_life()
	_apply_medusa(jelly as MeshInstance3D)
	_apply_swimmer(whale as MeshInstance3D, false)
	_apply_swimmer(manta as MeshInstance3D, true)
	set_look(mood)
	update_water(0.)

func _add_local_light(label: String, pos: Vector3, col: Color, energy: float, radius: float) -> void:
	var beam := OmniLight3D.new()
	beam.name = label
	beam.position = pos
	beam.light_color = col
	beam.light_energy = energy
	beam.omni_range = radius
	beam.omni_attenuation = 1.18
	beam.light_size = .16
	beam.light_specular = .18
	beam.light_volumetric_fog_energy = .015
	add_child(beam)

func _apply_medusa(body: MeshInstance3D) -> void:
	lamp_surfaces.clear()
	lamp_strengths.clear()
	body.extra_cull_margin = .12
	# The transparent moonstone membrane should cover its nucleus and filaments.
	var layers := ["moonstone", "lace", "nucleus", "fins", "violet fringe", "pearl"]
	for i in body.mesh.get_surface_count():
		var base := body.mesh.surface_get_material(i)
		var layer := layers.find(base.resource_name.get_slice(" | ",1).strip_edges())
		if layer < 0:
			layer = i
		var mat := ShaderMaterial.new()
		mat.shader = Medusa
		mat.resource_name = base.resource_name + " / Opal"
		mat.set_shader_parameter("layer_id",layer)
		mat.render_priority = 4 if layer == 0 else (1 if layer == 2 else 2)
		body.set_surface_override_material(i,mat)
		membranes.append(mat)

func _apply_swimmer(body: MeshInstance3D, ray: bool) -> void:
	body.extra_cull_margin = .42
	for i in body.mesh.get_surface_count():
		var base := body.mesh.surface_get_material(i) as BaseMaterial3D
		if not base:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = Swell
		mat.set_shader_parameter("paint", Vector3(base.albedo_color.r,base.albedo_color.g,base.albedo_color.b))
		mat.set_shader_parameter("ray",ray)
		mat.set_shader_parameter("part",i)
		body.set_surface_override_material(i,mat)
		swimmers.append(mat)

func set_look(mode: int) -> void:
	super.set_look(mode)
	water.set_shader_parameter("caustics_strength",.68 if mode == 1 else .76)
	for mat in membranes:
		mat.set_shader_parameter("violet", float(mode))

func update_water(delta: float) -> void:
	super.update_water(delta)
	cloak = move_toward(cloak, 1.0 if carrying else 0.0, delta * 2.6)
	$JellyLight.light_energy = .21 + .13*(.5+.5*sin(t*1.75)) + .05*cloak
	for mat in membranes:
		mat.set_shader_parameter("seconds",t)
		mat.set_shader_parameter("carried",cloak)
	if shelf_finish:
		shelf_finish.set_shader_parameter("seconds",t)
	if garden:
		garden.set_shader_parameter("seconds",t)
	for mat in swimmers:
		mat.set_shader_parameter("seconds",t)

func _set_quality(index: int) -> void:
	quality = index
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][index]
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Q:
		_set_quality((quality+1)%3)
		$HUD/Controls.text = $HUD/Controls.text.get_slice("    ·    ",0) + "    ·    " + ["AA 关","2×","4×"][quality]
		return
	super._unhandled_input(event)

func _exit_tree() -> void:
	if origin_aa.size() == 3:
		var view := get_viewport()
		view.msaa_3d = origin_aa[0]
		view.screen_space_aa = origin_aa[1]
		view.use_debanding = origin_aa[2]

func _tune_marine_life() -> void:
	# Give the shoals some reflected colour in blue water. Keep the existing counts and paths.
	for swimmer in school:
		var fish := swimmer.body as MeshInstance3D
		for slot in fish.mesh.get_surface_count():
			var base := fish.get_active_material(slot) as BaseMaterial3D
			var label := fish.mesh.surface_get_material(slot).resource_name
			if not base or not base.emission_enabled or label.begins_with("Eyes"):
				continue
			var mat := base.duplicate() as BaseMaterial3D
			mat.emission_energy_multiplier *= 1.8 if label.begins_with("Clownfish") else 2.38
			if label == "BlueTang_Main":
				mat.emission = Color("#4388ca")
				mat.emission_energy_multiplier = .67
			if label == "BlueTang_Fins":
				mat.emission = Color("#fac067")
				mat.emission_energy_multiplier = .46
			fish.set_surface_override_material(slot,mat)
	for label in ["AbyssReef","AbyssTideGarden"]:
		var habitat := $Layout.find_child(label,true,false) as MeshInstance3D
		for slot in habitat.mesh.get_surface_count():
			var base := habitat.get_active_material(slot) as BaseMaterial3D
			var tag := habitat.mesh.surface_get_material(slot).resource_name
			if not base or not base.emission_enabled:
				continue
			var mat := base.duplicate() as BaseMaterial3D
			if tag == "Abyss | violet fringe":
				mat.emission_energy_multiplier = .19
				mat.emission = Color("#935ac7")
				mat.albedo_color = Color("#8d5ecb")
			elif tag in ["Ocean | kelp","Ocean | sea fan"]:
				mat.emission_energy_multiplier *= 1.32
			elif tag.begins_with("Reef"):
				mat.emission_energy_multiplier *= .74
			habitat.set_surface_override_material(slot,mat)

