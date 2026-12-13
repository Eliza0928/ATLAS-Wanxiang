extends Node3D

var elapsed := 0.0
var origins: Array[Vector3] = []
var atmospheres: Array[ShaderMaterial] = []
const ASTEROID_SPEED := 3.0

func _ready() -> void:
	# Preserve the imported planet material and UV layout on the near-orbit silhouette.
	var surface: MeshInstance3D = $Earth.find_children("*","MeshInstance3D",true,false)[0]
	var paint := surface.get_active_material(0)
	surface.mesh = preload("res://models/orbit_earth_surface_v001.res")
	surface.set_surface_override_material(0,paint)
	# Fixed seed keeps the reviewed composition stable between launches.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7321
	for i in 13:
		var rock = load("res://models/orbit_asteroid_%02d_v001.glb" % (i % 10 + 1)).instantiate()
		rock.name = "Drifter%02d" % (i + 1)
		$Asteroids.add_child(rock)
		rock.position = Vector3(-6.5 + float(i % 5) * 2.8 + rng.randf_range(-0.5, 0.5), rng.randf_range(0.0, 6.2), rng.randf_range(-16.0, -11.5))
		rock.scale = Vector3.ONE * rng.randf_range(0.021, 0.046)
	for rock in $Asteroids.get_children():
		origins.append(rock.position)
	_add_atmosphere($Earth, 100.0 * $Earth.scale.x, Color(0.28, 0.55, 1.0), 0.0055, 0.52)
	_add_atmosphere($Mars, 0.65625, Color(0.85, 0.58, 0.38), 0.008, 0.55)

func _add_atmosphere(planet: Node3D, radius: float, tint: Color, height: float, strength: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/orbit_atmosphere_v001.gdshader")
	material.set_shader_parameter("planet_radius", radius)
	material.set_shader_parameter("atmosphere_color", tint)
	material.set_shader_parameter("scale_height", height)
	material.set_shader_parameter("intensity", strength)
	material.set_shader_parameter("light_position", $ExteriorLight.global_position)
	var sphere := SphereMesh.new()
	sphere.radius = radius * 1.05
	sphere.height = sphere.radius * 2.0
	sphere.radial_segments = 128
	sphere.rings = 64
	var shell := MeshInstance3D.new()
	shell.name = str(planet.name) + "Atmosphere"
	shell.mesh = sphere
	shell.material_override = material
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# Sibling placement avoids inheriting imported model scale or axial spin.
	add_child(shell)
	shell.position = planet.position
	atmospheres.append(material)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	elapsed += delta
	for material in atmospheres:
		material.set_shader_parameter("light_position", $ExteriorLight.global_position)
	$Earth.rotation.y = elapsed * 0.0025
	$Moon.rotation.y = elapsed * 0.011
	$Mars.rotation.y = elapsed * 0.023
	for i in origins.size():
		var rock: Node3D = $Asteroids.get_child(i)
		var phase := i * 1.71
		var t := elapsed * ASTEROID_SPEED * (0.075 + (i % 7) * 0.011)
		rock.position = origins[i] + Vector3(0.55 * (sin(t+phase)-sin(phase)), 0.19 * (cos(t+phase)-cos(phase)), 0.12 * sin(t))
		rock.rotation = Vector3(0.47 + i * 0.37, 0.59, 0.54) + elapsed * 2.5 * Vector3(0.017 + (i%7)*0.002, -0.025 if i%2 else 0.028, 0.013)
