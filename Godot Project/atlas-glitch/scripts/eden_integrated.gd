extends Node3D

const ROOM = preload("res://models/cloud_garden_v021.glb")
const SOUND_SCENE = preload("res://scripts/garden_audio.gd")
const BREEZE = preload("res://scripts/garden_breeze.gd")
const WEATHER = preload("res://scripts/eden_weather.gd")
const WINDCHIME = preload("res://scripts/eden_windchime.gd")
const LIFE = preload("res://scripts/eden_life.gd")

var room: Node3D
var room_environment: Environment
var collision_meshes := 0
var weather
var life
var hourglass
var desk_curios
var windchime
var soundscape
var breeze
var echo := preload("res://scenes/LifeEcho_001.tscn").instantiate()
var hd_quality := true
var original_scale: float
var original_msaa: int
var blossoms: MultiMeshInstance3D

func _ready():
	room = ROOM.instantiate()
	add_child(room)
	add_room_collisions()
	refine_materials()
	lighting()
	desk_curios = preload("res://scripts/atlas_eden_curios.gd").new()
	desk_curios.name = "DeskCurios"
	add_child(desk_curios)
	desk_curios.setup(self)
	life = LIFE.new()
	add_child(life)
	life.setup(room)
	hourglass = load("res://scripts/eden_hourglass.gd").new()
	add_child(hourglass)
	hourglass.setup(life)
	windchime = WINDCHIME.new()
	add_child(windchime)
	windchime.setup(room, get_parent().camera, weather)
	soundscape=SOUND_SCENE.new()
	add_child(soundscape)
	soundscape.setup(weather)
	windchime.sound.bus = soundscape.BUS
	breeze=BREEZE.new()
	add_child(breeze)
	breeze.setup(room)
	blossoms = preload("res://scripts/eden_blossoms.gd").new().plant(room)
	echo.visitor = get_parent().player
	add_child(echo)
	original_scale = get_viewport().scaling_3d_scale
	original_msaa = get_viewport().msaa_3d

func set_active(enabled: bool):
	visible = enabled
	process_mode = PROCESS_MODE_INHERIT if enabled else PROCESS_MODE_DISABLED
	for body: StaticBody3D in find_children("*", "StaticBody3D", true, false):
		if body == windchime.hover_body:
			body.collision_layer = 16 if enabled else 0
		else:
			body.collision_layer = 1 if enabled else 0
			body.collision_mask = 7 if enabled else 0
	echo.collision_mask = 4 if enabled else 0
	soundscape.set_active(enabled)
	if not enabled:
		weather.rain.hide()
		windchime.set_hover(false)
		windchime.sound.stop()
		echo.stop_echo()
		hourglass.reset_effect()
	apply_quality()

func apply_quality():
	var reduced := visible and not hd_quality
	get_viewport().scaling_3d_scale = original_scale * (2.0 / 3.0) if reduced else original_scale
	get_viewport().msaa_3d = Viewport.MSAA_2X if reduced else original_msaa
	room_environment.ssao_enabled = hd_quality
	room_environment.glow_enabled = hd_quality
	weather.pollen.visible = hd_quality
	blossoms.visible = hd_quality

func solid(title: String, pos: Vector3, size: Vector3):
	var body := StaticBody3D.new()
	body.name = title
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 7
	add_child(body)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)

func add_room_collisions():
	solid("FloorBoundary", Vector3(0,-.1,0), Vector3(9,.2,9))
	solid("CeilingBoundary", Vector3(0,6.1,0), Vector3(9,.2,9))
	solid("LeftBoundary", Vector3(-4.6,3,0), Vector3(.2,6,9.4))
	solid("RightBoundary", Vector3(4.6,3,0), Vector3(.2,6,9.4))
	solid("EntryBoundary", Vector3(0,3,4.6), Vector3(9.4,6,.2))
	solid("GlassBoundary", Vector3(0,3,-4.5), Vector3(9,6,.10))
	var furniture = ["edencloudnest", "edenv2funpetalbed", "edentreelibrary", "edenwindowsofa", "edenteapedestal", "edenteacushion", "edendeskchair", "edenwritingdesk", "edenwallpetal", "edenforegroundpetal", "edenrearframingpetal"]
	var has_ceiling := false
	for child in room.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child
		var key := str(mesh.name).to_lower().replace(" ","").replace("_","")
		# Reframe the desk before generating its neighbouring petal's collision.
		if key.begins_with("edenforegroundpetalright"):
			mesh.global_position.x += 1.01
		elif key == "edenwindowdew":
			mesh.global_position += Vector3(-.25,.31,0)
			var drop := plain_material(Color("b0e5ef"))
			drop.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			drop.albedo_color.a = .69
			drop.roughness = .16
			drop.metallic = .12
			drop.rim_enabled = true
			drop.rim = .86
			drop.emission_enabled = true
			drop.emission = Color("b0e5ef")
			drop.emission_energy_multiplier = .19
			mesh.material_override = drop
		if key.begins_with("ceiling"): has_ceiling = true
		# Blender procedural shaders do not export as glTF textures.
		var surface_material = mesh.get_active_material(0)
		var has_albedo_texture: bool = surface_material is StandardMaterial3D and surface_material.albedo_texture != null
		if key == "edenmossfloorinset" and not has_albedo_texture: mesh.material_override = plain_material(Color("657a2f"))
		elif key == "floor" and not has_albedo_texture: mesh.material_override = plain_material(Color("936331"))
		elif key.begins_with("edenwritingdesk") and not has_albedo_texture: mesh.material_override = plain_material(Color("8d6135"))
		else:
			for i in mesh.mesh.get_surface_count():
				var material = mesh.get_active_material(i)
				if material is StandardMaterial3D and material.resource_name == "EDEN thin matte ovate leaf": material.vertex_color_use_as_albedo = true
				# Preserve authored surface maps; targeted adjustments follow below.
		for token in furniture:
			if key.begins_with(token):
				mesh.create_trimesh_collision()
				collision_meshes += 1
				break
		# Preserve clear glass in the real-time renderer.
		if key.contains("floortoceilingfrontglass"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(.74,.88,1,.045)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.roughness = .15
			glass.cull_mode = BaseMaterial3D.CULL_DISABLED
			glass.no_depth_test = false
			mesh.material_override = glass
	if not has_ceiling:
		var ceiling := MeshInstance3D.new()
		ceiling.name = "RuntimeCeiling"
		var box := BoxMesh.new()
		box.size = Vector3(9,.2,9)
		ceiling.mesh = box
		ceiling.position = Vector3(0,6.1,0)
		ceiling.material_override = plain_material(Color("e3d4b5"))
		add_child(ceiling)

func plain_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .9
	return material

func refine_materials():
	var moss_noise := FastNoiseLite.new()
	moss_noise.seed = 421
	moss_noise.frequency = .018
	moss_noise.fractal_octaves = 5
	var moss_texture := NoiseTexture2D.new()
	moss_texture.width = 1024
	moss_texture.height = 1024
	moss_texture.seamless = true
	moss_texture.noise = moss_noise
	var moss_colors := Gradient.new()
	moss_colors.set_color(0, Color("526341"))
	moss_colors.set_color(1, Color("9ba879"))
	moss_texture.color_ramp = moss_colors
	for mesh in room.find_children("*", "MeshInstance3D", true, false):
		var key := str(mesh.name).to_lower().replace(" ", "").replace("_", "")
		# Butterflies replace their materials with animated shaders during setup.
		if key.begins_with("edenbutterfly") or key.begins_with("edengoldenpod") or key == "edenmemorychime": continue
		for surface in mesh.mesh.get_surface_count():
			var source = mesh.get_active_material(surface)
			if not source is StandardMaterial3D: continue
			var mat: StandardMaterial3D = source
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if key == "edenmossfloorinset":
				mat.albedo_texture = moss_texture
				mat.albedo_color = Color("bac7a5")
				mat.metallic = 0
				mat.roughness = .95
			elif key.contains("brass") or key.contains("handle"):
				mat.metallic = .65
				mat.roughness = .42
			elif key.contains("writingdesk") or key.contains("timber"):
				mat.metallic = 0
				mat.roughness = .55
			elif key.contains("tree") and not mat.resource_name.contains("Leaves") and not mat.resource_name.contains("leaf"):
				mat.metallic = 0
				mat.roughness = .85
			elif key.contains("petal") and not key.contains("bed"):
				mat.metallic = 0
				mat.roughness = .8
			elif key.contains("cloud"):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mat.metallic = 0
				mat.roughness = 1
			elif key != "edenwindowdew" and not key.contains("glass") and not mat.resource_name.begins_with("EDEN Refined"):
				# Some generated organic assets incorrectly carry full metal factors.
				mat.metallic = 0
			if mat.normal_texture != null:
				mat.normal_enabled = true

func warm_light(at: Vector3, tint: Color, energy: float, radius: float):
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = radius
	light.omni_attenuation = .88
	light.light_specular = .048
	light.light_size = .28
	add_child(light)

func lighting():
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_curve = .28
	sky_material.ground_curve = .66
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = .82
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.14
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.095
	environment.adjustment_saturation = 1.21
	environment.ssao_enabled = true
	environment.ssao_radius = .52
	environment.ssao_intensity = 2.15
	environment.ssao_power = 1.5
	environment.ssao_light_affect = .45
	# Depth haze separates the cloud bank from the sofa at the window.
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin = 8.5
	environment.fog_depth_end = 26.0
	environment.fog_density = .73
	environment.fog_sky_affect = 0.0
	environment.glow_enabled = true
	environment.glow_intensity = .27
	room_environment = environment
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-27,155,0)
	sun.shadow_enabled = true
	sun.light_angular_distance = 1.1
	sun.directional_shadow_max_distance = 24
	sun.shadow_bias = .022
	add_child(sun)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0,4,0)
	fill.light_color = Color("fff0d6")
	fill.omni_range = 10
	add_child(fill)
	warm_light(Vector3(-1.69,2.3,-1.36), Color("ffb561"), .48, 2.24)
	warm_light(Vector3(2.06,1.28,-1.36), Color("ffb85b"), .46, 1.81)
	warm_light(Vector3(-2.16,1.15,1.66), Color("ffbe8f"), .27, 2.4)
	weather = WEATHER.new()
	add_child(weather)
	weather.setup(room, environment, sun, fill)
