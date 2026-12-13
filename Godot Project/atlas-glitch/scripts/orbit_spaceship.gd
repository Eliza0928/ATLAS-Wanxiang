extends Node3D
var clock := 0.0
const PERIOD := 96.0
var flight_rig := Node3D.new()
var earth_center := Vector3(5.8,2.9,-24)
var near_center := Vector3.ZERO
var moon_center := Vector3(-3.3,7.1,-29)
var axis := Vector3.ZERO
var cross_axis := Vector3.ZERO
var earth_radius := 7.35
var moon_radius := 0.0
var plasma_materials: Array[ShaderMaterial] = []
func _ready():
	name = "WindowSpaceship"
	position = Vector3(-2.0,2.7,-8.7)
	var pivot := Node3D.new()
	add_child(flight_rig)
	flight_rig.add_child(pivot)
	var model = preload("res://models/spaceship_colaid1_source.glb").instantiate()
	pivot.add_child(model)
	var bounds := AABB()
	var first := true
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		var box: AABB = global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
		mesh.layers = 2
		# Keep source geometry; softer coating avoids amplifying low-poly seams.
		for surface in mesh.mesh.get_surface_count():
			var original = mesh.get_active_material(surface)
			if original is StandardMaterial3D:
				var material = original.duplicate()
				material.normal_scale = .35
				material.roughness_texture = null
				material.roughness = .68
				material.metallic_texture = null
				material.metallic = .20
				material.albedo_color = Color(.78,.82,.86)
				mesh.set_surface_override_material(surface,material)
	var factor := 3.6 / maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))
	model.position -= bounds.get_center()
	pivot.scale = Vector3.ONE * factor
	pivot.rotation_degrees = Vector3.ZERO
	_setup_exhaust()
	var light := DirectionalLight3D.new()
	light.light_cull_mask = 2
	light.light_color = Color(.78,.85,1.0)
	light.light_energy = .65
	light.rotation_degrees = Vector3(-35,-30,0)
	add_child(light)
	configure_route.call_deferred()

func _setup_exhaust() -> void:
	var exhaust := Node3D.new()
	exhaust.name = "PlasmaExhaust"
	flight_rig.add_child(exhaust)
	# Centers measured in the normalized model's rear view; forward is +Z.
	var nozzles := [Vector3(.64,-.03,-1.37), Vector3(.46,-.025,-1.60), Vector3(.05,.075,-1.54), Vector3(-.075,.07,-1.54), Vector3(-.48,-.075,-1.60), Vector3(-.65,-.095,-1.37)]
	for i in nozzles.size():
		var length := 1.15 if i == 1 or i == 4 else .82
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/orbit_plasma_v001.gdshader")
		material.set_shader_parameter("plume_length", length)
		material.set_shader_parameter("phase", i * 1.7)
		plasma_materials.append(material)
		var plane := PlaneMesh.new()
		plane.size = Vector2(.26, length)
		var plume := MeshInstance3D.new()
		plume.name = "Plume%02d" % i
		plume.mesh = plane
		plume.material_override = material
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		plume.custom_aabb = AABB(Vector3(-.2,-.2,-length*.5),Vector3(.4,.4,length))
		exhaust.add_child(plume)
		plume.position = nozzles[i] + Vector3(0,0,-length*.5)
		var core := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = .035
		sphere.height = .07
		var core_material := StandardMaterial3D.new()
		core_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core_material.albedo_color = Color(.38,.65,1.0)
		core_material.emission_enabled = true
		core_material.emission = Color(.24,.4,1.0)
		core_material.emission_energy_multiplier = 1.2
		core.mesh = sphere
		core.material_override = core_material
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		exhaust.add_child(core)
		core.position = nozzles[i] + Vector3(0,0,.025)
func configure_route():
	var vista := get_parent().get_node("OrbitWindowVista")
	earth_center = vista.get_node("Earth").position
	moon_center = vista.get_node("Moon").position
	# The panoramic Earth now has a 108 m radius. Place the near loop above
	# its visible limb, with the far loop tangent to it around the Moon.
	var surface_radius: float = 100. * vista.get_node("Earth").scale.x
	near_center = earth_center + Vector3(-13.,surface_radius+2.,28.)
	axis = (near_center-moon_center).normalized()
	moon_radius = near_center.distance_to(moon_center)-earth_radius
	var tilt := Vector3(-1,.27,1)
	cross_axis = (tilt-axis*tilt.dot(axis)).normalized()
	clock = PERIOD*.346
	_update_flight(0.0)

# Two opposite loops share one tangent at the Earth–Moon transfer point.
# Radius-weighted timing maintains the same speed through that crossing.
func sample_path(seconds: float) -> Vector3:
	var distance := fposmod(seconds,PERIOD)/PERIOD * TAU*(earth_radius+moon_radius)
	if distance < TAU*earth_radius:
		var angle := PI+distance/earth_radius
		return near_center + earth_radius*(axis*cos(angle)+cross_axis*sin(angle))
	var angle := (distance-TAU*earth_radius)/moon_radius
	return moon_center + moon_radius*(axis*cos(angle)-cross_axis*sin(angle))

func _update_flight(delta: float):
	position = sample_path(clock)
	var tangent := (sample_path(clock+.025)-sample_path(clock-.025)).normalized()
	var ahead := (sample_path(clock+.45)-position).normalized()
	var bend := tangent.cross(ahead).dot(Vector3.UP)
	var bank := clampf(-bend*3.0,-.23,.23)
	var heading := Basis.looking_at(tangent,Vector3.UP,true)
	heading = heading * Basis(Vector3.BACK,bank)
	flight_rig.quaternion = Quaternion(heading) if delta==0.0 else flight_rig.quaternion.slerp(Quaternion(heading),1.0-exp(-3.5*delta))

func _process(delta):
	if not is_visible_in_tree() or axis == Vector3.ZERO: return
	clock += delta
	for material in plasma_materials:
		material.set_shader_parameter("exhaust_time", clock)
	_update_flight(delta)
