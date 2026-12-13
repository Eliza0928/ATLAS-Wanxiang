extends RefCounted
## Anchor each hanging GLB at the centre of its own upper ring, preserving its silhouette.
const GLASS := preload("res://shaders/abyss_mariner_v009.gdshader")
const MODELS := [
	"res://models/abyss_medusa_lamp_v001.glb",
	"res://models/abyss_windrose_v001.glb",
	"res://models/abyss_sea_charm_v001.glb",
]
const LAMP_HOOK := Vector3(-3.54,3.23,-2.045)
const DIAL_HOOK := Vector3(-4.267,3.766,-.025)
var _parts: Array[PackedScene] = []
var _finishes: Array[ShaderMaterial] = []
var _drops: Array[Node3D] = []
var _glow: OmniLight3D
var _cord := CylinderMesh.new()
var _stud := SphereMesh.new()
var _time := 0.


func setup(parent: Node3D) -> bool:
	for path in MODELS:
		if not ResourceLoader.exists(path,"PackedScene"): return false
		_parts.append(load(path) as PackedScene)
		if not _parts.back(): return false
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("#db9150")
	brass.roughness = .3
	brass.metallic = .58
	brass.emission_enabled = true
	brass.emission = Color("#ffbb72")
	brass.emission_energy_multiplier = .26
	_cord.material = brass
	_cord.top_radius = 1.
	_cord.bottom_radius = 1.
	_cord.height = 1.
	_cord.radial_segments = 10
	_stud.material = brass
	_stud.radial_segments = 16
	_stud.rings = 8
	if not _hang(parent,"MedusaLantern009",0,LAMP_HOOK,1.29,48.): return false
	if not _hang(parent,"Windrose009",1,DIAL_HOOK,1.163,90.): return false
	var trim := Node3D.new()
	trim.name = "Swag009"
	parent.add_child(trim)
	var rose := Vector3(LAMP_HOOK.x,5.96,LAMP_HOOK.z)
	_link(trim,LAMP_HOOK,rose,.009)
	_bead(trim,rose,Vector3(.23,.135,.23))
	_bead(trim,LAMP_HOOK+Vector3.UP*.044,Vector3(.049,.092,.049))
	_bead(trim,DIAL_HOOK-Vector3.UP*.048,Vector3(.064,.064,.064))
	_link(trim,DIAL_HOOK-Vector3.UP*.048,DIAL_HOOK+Vector3(-.21,-.048,0),.012)
	for side in [-1.,1.]:
		var prior := _drape(side,0.)
		for j in range(1,21):
			var point := _drape(side,float(j)/20.)
			_link(trim,prior,point,.006)
			prior = point
		_link(trim,prior,prior + Vector3.LEFT*.23,.014)
		_bead(trim,prior,Vector3.ONE*.069)
		for j in 3:
			var at := _drape(side,[.18,.52,.90][j])
			var title := "Charm%s%d" % ["L" if side<0. else "R",j]
			var length: float = [.314,.432,.353][j]
			if not _hang(trim,title,2,at+Vector3.UP*.012,length,89.+side*(j-1)*9.): return false
			_bead(trim,at,Vector3.ONE*.023)
	_glow = OmniLight3D.new()
	_glow.name = "PearlGlow009"
	_glow.position = LAMP_HOOK - Vector3.UP*.70
	_glow.light_color = Color("#ffbf89")
	_glow.omni_range = 1.75
	_glow.light_specular = .13
	_glow.omni_attenuation = .78
	_glow.light_volumetric_fog_energy = 0.
	parent.add_child(_glow)
	advance(0.)
	return true


func _drape(side: float, t: float) -> Vector3:
	return Vector3(-4.238,3.354+.126*t-.245*sin(t*PI),-.025-side*(.382+1.17*t))


func _link(parent: Node3D, a: Vector3, b: Vector3, radius: float) -> void:
	var rod := MeshInstance3D.new()
	rod.mesh = _cord
	rod.position = (a+b)*.5
	rod.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	rod.scale = Vector3(radius,a.distance_to(b)+.002,radius)
	rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rod)


func _bead(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var cap := MeshInstance3D.new()
	cap.mesh = _stud
	cap.position = at
	cap.scale = size
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cap)


func _hang(parent: Node3D, label: String, kind: int, hook: Vector3, height: float, yaw: float) -> bool:
	var holder := Node3D.new()
	holder.name = label
	parent.add_child(holder)
	var prop := _parts[kind].instantiate() as Node3D
	holder.add_child(prop)
	# V2Fun reconstructed the lamp and pendant at the tilt of the reference camera.
	prop.rotate_x(deg_to_rad([44.,0.,29.][kind]))
	prop.rotate_y(deg_to_rad(yaw))
	var points := PackedVector3Array()
	for child in prop.find_children("*","MeshInstance3D",true,false):
		var mesh := child as MeshInstance3D
		var local := holder.global_transform.affine_inverse() * mesh.global_transform
		for i in mesh.mesh.get_surface_count():
			var src := mesh.get_active_material(i) as BaseMaterial3D
			if not src or not src.albedo_texture or not src.roughness_texture: return false
			if _finishes.size() <= kind:
				var finish := ShaderMaterial.new()
				finish.shader = GLASS
				finish.set_shader_parameter("kind",kind)
				finish.set_shader_parameter("glaze",src.albedo_texture)
				finish.set_shader_parameter("orm",src.roughness_texture)
				_finishes.append(finish)
			mesh.set_surface_override_material(i,_finishes[kind])
			var verts: PackedVector3Array = mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			points.append_array(local*verts)
	if points.is_empty(): return false
	var box := AABB(points[0],Vector3.ZERO)
	for point in points: box = box.expand(point)
	if not box.has_volume(): return false
	var crown := AABB()
	var measured := false
	for point in points:
		if point.y < box.end.y - box.size.y*.034: continue
		crown = crown.expand(point) if measured else AABB(point,Vector3.ZERO)
		measured = true
	var pivot := crown.get_center()
	pivot.y = box.end.y
	holder.position = hook
	holder.scale = Vector3.ONE * (height/box.size.y)
	prop.position -= pivot
	holder.set_meta("fitted_bounds",AABB(hook+(box.position-pivot)*holder.scale,box.size*holder.scale))
	if kind == 2: _drops.append(holder)
	return true


func advance(delta: float) -> void:
	_time += delta
	var pulse := sin(_time*1.31)
	_glow.light_energy = .143+.016*pulse
	_finishes[0].set_shader_parameter("pulse",pulse)
	for j in _drops.size():
		_drops[j].rotation.x = .041*sin(_time*(1.26+.065*j)+j*1.47)
