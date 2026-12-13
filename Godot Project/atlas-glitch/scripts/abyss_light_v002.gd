extends "res://scripts/abyss_layout_v001.gd"
## Panoramic Abyss with world-space light projection. C toggles only the projected patterns.
const Caustic = preload("res://shaders/abyss_caustics_v002.gdshader")
const Pelagic = preload("res://shaders/abyss_pelagic_v002.gdshader")
var water := ShaderMaterial.new()
var sky := ShaderMaterial.new()
var volume: MeshInstance3D
var sunlight: DirectionalLight3D
var shafts: Array[SpotLight3D] = []
var mood := 0
var t := 0.0
var live := false
var glints:=ShaderMaterial.new()
var lamp_surfaces: Array[BaseMaterial3D] = []
var lamp_strengths: Array[float] = []

func _ready() -> void:
	super._ready()
	var env: Environment = $WorldEnvironment.environment.duplicate()
	$WorldEnvironment.environment=env
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.89
	env.ambient_light_energy=.21
	env.fog_density=.009
	env.fog_light_energy=.4
	env.glow_enabled=true
	env.glow_normalized=true
	env.glow_intensity=.83
	env.glow_strength=1.31
	env.glow_hdr_threshold=.822
	env.glow_hdr_scale=1.4
	env.glow_bloom=.078
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	env.volumetric_fog_enabled=true
	env.volumetric_fog_density=.027
	env.volumetric_fog_length=19.
	env.volumetric_fog_albedo=Color(.48,.75,1)
	env.volumetric_fog_ambient_inject=.08
	env.volumetric_fog_anisotropy=.38
	env.volumetric_fog_temporal_reprojection_enabled=false
	env.volumetric_fog_detail_spread=1.4
	for light in get_children():
		if light is Light3D:
			light.light_volumetric_fog_energy=.12
			light.light_specular=.23
	$CabinLight.light_energy=.78
	$WindowLight.light_energy=1.26
	$ReefLight.light_energy=2.16
	$DeskLight.light_energy=.64
	$BedLight.light_energy=.66
	$BedLight.position=Vector3(-3.66,2.12,-.76)
	$BedLight.omni_range=2.35
	$JellyLight.omni_range=2.65
	$CoralLight.light_volumetric_fog_energy=.52
	$JellyLight.light_volumetric_fog_energy=1.48
	setup_caustics()
	sky.shader=Pelagic
	for item in $Layout.find_children("*","MeshInstance3D",true,false):
		var mesh := item as MeshInstance3D
		var label := String(mesh.name)
		if label=="AbyssOcean":
			mesh.material_override=sky
			continue
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i) as BaseMaterial3D
			if not mat or label=="AbyssCoral":continue
			if mat.emission_enabled or mat.resource_name.contains("satin deck"):
				var local:=mat.duplicate() as BaseMaterial3D
				if mat.resource_name.contains("satin deck"):
					local.albedo_texture=null
					local.albedo_color=Color("#123252")
					local.roughness=.35
				if label=="AbyssJelly":
					lamp_surfaces.append(local)
					lamp_strengths.append(local.emission_energy_multiplier)
				elif label in ["AbyssLining","AbyssRoof","AbyssFrame","AbyssGate","AbyssCurrentRing"]:
					local.emission_energy_multiplier*=.31
				elif label in ["AbyssReef","AbyssTideGarden","AbyssWhale"]:
					local.emission_energy_multiplier*=.58
				elif not label.begins_with("AbyssFish"):
					local.emission_energy_multiplier*=.28 if label=="AbyssPendulum" else .64
				mesh.set_surface_override_material(i,local)
	for i in 3:
		var beam:=SpotLight3D.new()
		beam.name="Shaft%d"%i
		add_child(beam)
		beam.position=[Vector3(-2.46,5.42,-5.03),Vector3(-1.21,5.52,-5.36),Vector3(2.71,5.56,-5.25)][i]
		beam.spot_range=12.6
		beam.spot_angle=[14.,7.8,11.3][i]
		beam.spot_angle_attenuation=.91
		beam.spot_attenuation=.49
		beam.light_specular=.29
		beam.light_volumetric_fog_energy=[3.25,5.7,2.6][i]
		beam.shadow_enabled=true
		beam.shadow_bias=.048
		shafts.append(beam)
	# Sparse marine snow, clustered clear of the centre of the window.
	var seeds:=RandomNumberGenerator.new()
	seeds.seed=14016
	var particles:=MultiMeshInstance3D.new()
	particles.name="Drift"
	add_child(particles)
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	var quad:=QuadMesh.new()
	glints.shader=preload("res://shaders/abyss_glints_v002.gdshader")
	quad.material=glints
	mm.mesh=quad
	mm.instance_count=79
	for i in mm.instance_count:
		var x:=seeds.randf_range(-4.2,4.2)
		var y:=seeds.randf_range(.28,4.58)
		var z:=seeds.randf_range(-6.4,-.6)
		if i<40:
			x=seeds.randf_range(-3.8,-1.38) if i%2==0 else seeds.randf_range(1.4,3.65)
			y=seeds.randf_range(.45,3.3)
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,y,z)))
		mm.set_instance_custom_data(i,Color(seeds.randf(),seeds.randf_range(.056,.174),0.,1.))
	particles.multimesh=mm
	particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_look(1)
	live=true
	update_water(0.)

func set_look(mode:int) -> void:
	mood=mode
	var purple:=mood==1
	var env:Environment=$WorldEnvironment.get_meta("sea_environment") if $WorldEnvironment.has_meta("sea_environment") else $WorldEnvironment.environment
	env.ambient_light_color=Color("#6760c2") if purple else Color("#498fca")
	env.fog_light_color=Color("#36247d") if purple else Color("#063b61")
	env.volumetric_fog_density=.023 if purple else .020
	$WindowLight.light_color=Color("#5956f5") if purple else Color("#1795ff")
	$ReefLight.light_color=Color("#5a96ff") if purple else Color("#63eeff")
	$CabinLight.light_color=Color("#765cd7") if purple else Color("#3d92fc")
	$DeskLight.light_color=Color("#cca3ff") if purple else Color("#9584ff")
	$BedLight.light_color=Color("#ff90a4") if purple else Color("#ffa776")
	$JellyLight.light_color=Color("#45fcff") if purple else Color("#ba8aff")
	for i in shafts.size():
		shafts[i].light_color=([Color("#5096ff"),Color("#8993ff"),Color("#ad6dff")] if purple else
			[Color("#55f9ff"),Color("#88e8ff"),Color("#5292ff")])[i]
	glints.set_shader_parameter("tint",Vector3(.35,.84,1.) if purple else Vector3(.34,.96,.89))
	sky.set_shader_parameter("violet",float(mode))
	water.set_shader_parameter("key_color",Vector3(.18,.62,1.0) if purple else Vector3(.09,.87,1.))
	water.set_shader_parameter("caustics_strength",.82 if purple else .92)

func _unhandled_input(event:InputEvent) -> void:
	if host != null and host.world != 0: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_C:
			volume.visible = not volume.visible
			return
		if event.keycode==KEY_1 or event.keycode==KEY_2:
			set_look(0 if event.keycode==KEY_1 else 1)
			return
	super._unhandled_input(event)

func _physics_process(delta:float) -> void:
	super._physics_process(delta)
	if live and (host == null or host.world == 0):update_water(delta)

func update_water(delta:float) -> void:
	t+=delta
	water.set_shader_parameter("seconds",t)
	sky.set_shader_parameter("seconds",t)
	glints.set_shader_parameter("seconds",t)
	var breathe:=.5+.5*sin(t*1.18)
	$JellyLight.light_energy=.27+.19*breathe
	for i in lamp_surfaces.size():
		lamp_surfaces[i].emission_energy_multiplier=lamp_strengths[i]*(.38+.15*breathe)
	for i in shafts.size():
		var target:Vector3=[Vector3(-.09,.0,1.77),Vector3(1.17,.0,1.34),Vector3(3.66,.0,.16)][i]
		target.x+=.35*sin(t*.28+i)
		target.z+=.2*cos(t*.26+i)
		shafts[i].look_at(target,Vector3.UP)
		shafts[i].light_energy=[3.7,3.1,2.4][i]*(.89+.11*cos(.6*t+2.*i))


func setup_caustics() -> void:
	# Isolate the projector on layer 18 so it cannot wash out the room or its sky.
	volume = MeshInstance3D.new()
	sunlight = DirectionalLight3D.new()
	var region := BoxMesh.new()
	region.size = Vector3(9.36, 6.48, 9.28)
	water.shader = Caustic
	water.render_priority = -10
	water.set_shader_parameter("caustics_noise", preload("res://shaders/abyss_caustics_noise_v001.png"))
	water.set_shader_parameter("luma_gradient", preload("res://shaders/abyss_luminance_v001.tres"))
	water.set_shader_parameter("box_size", region.size)
	water.set_shader_parameter("caustics_scale", 6.7)
	water.set_shader_parameter("caustics_speed", .024)
	water.set_shader_parameter("caustics_power", 1.65)
	water.set_shader_parameter("caustics_fade_radius", 6.95)
	water.set_shader_parameter("caustics_luminance_mask_strength", .38)
	water.set_shader_parameter("chroma_split", .0008)
	volume.name = "AbyssCausticVolume"
	volume.mesh = region
	volume.position = Vector3(0, 3, 0)
	volume.material_override = water
	volume.layers = 1 << 17
	volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(volume)
	sunlight.name = "CausticProjector"
	sunlight.light_cull_mask = volume.layers
	sunlight.light_volumetric_fog_energy = 0.0
	sunlight.shadow_enabled = false
	sunlight.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sunlight)
	sunlight.look_at(Vector3(.35, -.88, .62), Vector3.UP)
