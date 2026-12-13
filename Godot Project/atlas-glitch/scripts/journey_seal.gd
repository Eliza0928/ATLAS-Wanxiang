extends Node3D

## The same three orbits as the navigation stamp, suspended above the hourglass.
const Art = preload("res://scripts/atlas_art.gd")
const RADIUS := .126
var jewels: Array[MeshInstance3D] = []
var phase := 0.0
var rise := 0.0

func _ready():
	name = "JourneySeal"
	position.y = .415
	var ring := TorusMesh.new()
	ring.rings = 64
	ring.ring_segments = 6
	ring.inner_radius = RADIUS - .0021
	ring.outer_radius = RADIUS + .0021
	var stone := SphereMesh.new()
	stone.radius = .012
	stone.height = .024
	stone.radial_segments = 14
	stone.rings = 7
	for i in 3:
		var plane := _part(self, ring, Art.ACCENTS[i], .62)
		plane.basis = Basis(Vector3.BACK,i*PI/3.) * Basis(Vector3.RIGHT,.44)
		jewels.append(_part(plane,stone,Art.ACCENTS[i],1.45))
	var gem := SurfaceTool.new()
	gem.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		for i in 4:
			var start := Vector3.RIGHT.rotated(Vector3.UP, i*PI*.5)
			var end := start.rotated(Vector3.UP,side*PI*.5)
			gem.add_vertex(start*.035)
			gem.add_vertex(Vector3.UP*.065*side)
			gem.add_vertex(end*.035)
	gem.generate_normals()
	_part(self, gem.commit(), Art.GOLD, .92)
	_process(0.)

func _part(parent: Node3D, shape: Mesh, color: Color, brightness: float) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var metal := StandardMaterial3D.new()
	metal.albedo_color = color
	metal.metallic = .62
	metal.roughness = .23
	metal.emission_enabled = true
	metal.emission = color
	metal.emission_energy_multiplier = brightness
	item.mesh = shape
	item.material_override = metal
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func _process(dt: float):
	if not is_visible_in_tree(): return
	rise = move_toward(rise, 1. if get_parent().active else 0., dt * 3.)
	phase = fmod(phase + dt*(.65 + rise*1.1),TAU*6.)
	rotation.y = phase/3.
	position.y = .415 + .11*rise + .012*sin(phase*2.)
	for i in 3:
		jewels[i].position = Vector3.RIGHT.rotated(Vector3.UP,phase + i*TAU/3.)*RADIUS
