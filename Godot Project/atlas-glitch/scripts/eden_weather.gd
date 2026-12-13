extends Node
## Local artistic weather preview. No real-world feed, time cycle or gameplay rules.
const TITLES = ["晴 · 流云暖光", "阴 · 柔光云海", "小雨 · 窗外细雨"]
var mode := 0
var clock := 0.0
var blend := 0.0
var outside: Environment
var sun: DirectionalLight3D
var fill: OmniLight3D
var clouds: Array[Node3D] = []
var origins: Array[Vector3] = []
var cloud_surfaces: Array[StandardMaterial3D] = []
var pollen := MultiMeshInstance3D.new()
var pollen_material := StandardMaterial3D.new()
var pollen_origins: Array[Transform3D] = []
var rain := MultiMeshInstance3D.new()
var drops: Array[Vector3] = []
var speeds: Array[float] = []
var rain_material := StandardMaterial3D.new()

func setup(room: Node3D, environment: Environment, sunlight: DirectionalLight3D, indoor: OmniLight3D):
	outside = environment
	sun = sunlight
	fill = indoor
	var copies := {}
	for node in room.find_children("*", "MeshInstance3D", true, false):
		var key := str(node.name).to_lower().replace(" ", "").replace("_", "")
		if key.begins_with("edenexteriorcloud"):
			clouds.append(node)
			origins.append(node.position)
			var original = node.get_active_material(0)
			if original is StandardMaterial3D:
				if not copies.has(original):
					var mat: StandardMaterial3D = original.duplicate()
					mat.albedo_color = Color("fffdfc")
					mat.emission_enabled = true
					mat.emission = Color("b1d2ff")
					cloud_surfaces.append(mat)
					copies[original] = mat
				node.set_surface_override_material(0, copies[original])
	_setup_pollen(room)
	_apply_light()
	rain.name = "OutdoorRain"
	add_child(rain)
	var mesh := CylinderMesh.new()
	mesh.top_radius = .006
	mesh.bottom_radius = .006
	mesh.height = .18
	mesh.radial_segments = 4
	rain_material.albedo_color = Color(.66,.80,.92,.65)
	rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = rain_material
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = 280
	rain.multimesh = multi
	var random := RandomNumberGenerator.new()
	random.seed = 1104
	for i in multi.instance_count:
		drops.append(Vector3(random.randf_range(-7,7),random.randf_range(-1,8),random.randf_range(-10,-5.1)))
		speeds.append(random.randf_range(3.5,6))
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY,drops[i]))
	rain.visible = false

func _setup_pollen(room: Node3D):
	# One draw batch for the small, slow motes around the branches.
	var mote := SphereMesh.new()
	mote.radius = .007
	mote.height = .014
	mote.radial_segments = 6
	mote.rings = 3
	pollen_material.albedo_color = Color("ffeeb5")
	pollen_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pollen_material.emission_enabled = true
	pollen_material.emission = Color("ffeeb5")
	pollen_material.emission_energy_multiplier = 2.8
	mote.material = pollen_material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mote
	batch.instance_count = 70
	pollen.name = "PollenInSunlight"
	pollen.multimesh = batch
	pollen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(pollen)
	var random := RandomNumberGenerator.new()
	random.seed = 218
	for i in batch.instance_count:
		var a := random.randf_range(0, TAU)
		var t := random.randf()
		var pos := Vector3(-1.39 + cos(a)*random.randf_range(.4,1.65) - t*.75, .57+2.15*t, -.97+sin(a)*1.38)
		var size := random.randf_range(.32, 1.13)
		var rest := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size),pos)
		pollen_origins.append(rest)
		batch.set_instance_transform(i,rest)

func _apply_light():
	var cloudiness := clampf(blend,0,1)
	var wet := clampf(blend-1,0,1)
	var sky := outside.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = Color("266dcc").lerp(Color("899ebf"),cloudiness).lerp(Color("4e658d"),wet)
	sky.sky_horizon_color = Color("fbe2d6").lerp(Color("ded6dd"),cloudiness).lerp(Color("9fb1c8"),wet)
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color("e1c4db").lerp(Color("9a9fbb"),cloudiness).lerp(Color("677094"),wet)
	outside.ambient_light_color = Color("f5efe5").lerp(Color("cad8eb"),cloudiness)
	outside.ambient_light_energy = lerpf(.36,.50,cloudiness) + wet*.08
	outside.fog_light_color = Color("a8ccff").lerp(Color("becade"),cloudiness).lerp(Color("829cc4"),wet)
	sun.light_color = Color("ffda98").lerp(Color("daebff"),cloudiness)
	sun.light_energy = lerpf(2.4,.66,cloudiness) - wet*.36
	fill.light_energy = lerpf(.09,.29,cloudiness) + wet*.07
	for surface in cloud_surfaces:
		surface.emission_energy_multiplier = lerpf(.49,.30,cloudiness) - wet*.15
	pollen_material.albedo_color.a = 1.0 - cloudiness

func cycle(): mode = (mode+1)%TITLES.size()

func _process(dt):
	clock += dt
	if blend != float(mode):
		blend = move_toward(blend,float(mode),dt*.65)
		_apply_light()
	if pollen.visible and blend < 1.0:
		for i in pollen_origins.size():
			var pose := pollen_origins[i]
			var phase := clock*(.32+.05*(i%5))+i*2.4
			pose.origin += Vector3(.16*sin(phase),.12*cos(phase*1.13),.11*sin(phase*.72))
			pollen.multimesh.set_instance_transform(i,pose)
	var wet := clampf(blend-1,0,1)
	for i in clouds.size():
		clouds[i].position = origins[i]+Vector3(sin(clock*.035+i*.7)*.65, sin(clock*.025+i)*.055,0)
	rain.visible = wet>.02
	if rain.visible:
		rain_material.albedo_color.a = .65*wet
		for i in drops.size():
			drops[i].y -= speeds[i]*dt
			if drops[i].y< -1: drops[i].y+=9
			rain.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,drops[i]))
