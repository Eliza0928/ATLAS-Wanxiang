extends Node3D
## Ambient presentation only; no progression, AI behaviour or reward rules.
var clock := 0.0
var companion := Node3D.new()
var core_material := StandardMaterial3D.new()
var pod_materials: Array[StandardMaterial3D] = []
var pod_lights: Array[OmniLight3D] = []
const HOME = Vector3(.55, 1.85, -2.5)

func setup(room: Node3D):
	name = "EdenLife"
	var source: MeshInstance3D
	var pods: Array[MeshInstance3D] = []
	for node in room.find_children("*", "MeshInstance3D", true, false):
		var key := str(node.name).to_lower().replace(" ", "").replace("_", "")
		if key == "edenexteriorcloud0": source = node
		if key.begins_with("edengoldenpod"): pods.append(node)
	assert(source != null, "Existing cloud mesh required")
	companion.name = "CloudCompanion"
	add_child(companion)
	var cloud := MeshInstance3D.new()
	cloud.name = "ReusedCloudMesh"
	cloud.mesh = source.mesh
	var box := cloud.get_aabb()
	var factor := .65 / box.size.x
	cloud.scale = Vector3.ONE * factor
	cloud.position = -box.get_center() * factor
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("fff3dd")
	var cloud_source_material = source.get_active_material(0)
	if cloud_source_material is StandardMaterial3D:
		white.albedo_texture = cloud_source_material.albedo_texture
	white.roughness = 1
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloud.material_override = white
	companion.add_child(cloud)
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = .045
	sphere.height = .09
	sphere.radial_segments = 16
	sphere.rings = 8
	core.mesh = sphere
	core.position = Vector3(0,-.035,.13)
	core_material.albedo_color = Color("ffdca0")
	core_material.emission_enabled = true
	core_material.emission = Color("ffcc75")
	core.material_override = core_material
	companion.add_child(core)
	for pod in pods:
		var material = pod.get_active_material(0)
		if material is StandardMaterial3D:
			var copy: StandardMaterial3D = material.duplicate()
			copy.emission_enabled = true
			copy.emission = Color(.55,.22,.025)
			pod.set_surface_override_material(0,copy)
			pod_materials.append(copy)
		var light := OmniLight3D.new()
		light.name = "FruitBreathLight"
		light.light_color = Color("ffcd82")
		light.omni_range = .65
		light.shadow_enabled = false
		add_child(light)
		light.global_position = pod.to_global(pod.get_aabb().get_center())
		pod_lights.append(light)
	apply_time(0)

func apply_time(seconds: float):
	clock = seconds
	var phase := TAU * seconds / 8.0
	companion.position = HOME + Vector3(.07*sin(phase), .09*sin(phase), .035*(cos(phase)-1))
	companion.rotation = Vector3(0,.10*sin(phase),.035*sin(phase))
	core_material.emission_energy_multiplier = .8 + .25*sin(phase)
	for i in pod_materials.size():
		pod_materials[i].emission_energy_multiplier = .7 + .35*sin(phase+i*.8)
	for i in pod_lights.size():
		pod_lights[i].light_energy = .18 + .08*sin(phase+i*.8)

func _process(dt: float):
	apply_time(clock+dt)
