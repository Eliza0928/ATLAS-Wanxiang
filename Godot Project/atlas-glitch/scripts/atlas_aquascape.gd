extends Node3D
## Install only when the three swimming fish are ready. The original desk
## resource remains untouched and can be restored in one operation.
const SURFACE := preload("res://shaders/atlas_aquascape.gdshader")
const WATER := preload("res://shaders/atlas_aquascape_water.gdshader")
const CENTER := Vector3(3.90045, .9506, -1.952)
const VOLUME := AABB(Vector3(3.772, .946, -2.224), Vector3(.257, .199, .544))
# Half-open triangle ranges measured in the original Residents observatory.
# The ink surface contains all three eyes followed by unrelated desk details.
const FISH := {
	"AbyssLab_Coral": Vector2i(616, 772),
	"AbyssLab_Coral_tips": Vector2i(424, 580),
	"AbyssLab_Amber_glow": Vector2i(272, 428),
	"AbyssLab_Ink": Vector2i(0, 324),
}
var desk: MeshInstance3D
var original: ArrayMesh
var revised: ArrayMesh
var overrides: Array[Material] = []
var removed_triangles := 0
var _random := RandomNumberGenerator.new()


static func install(room: Node3D) -> Node3D:
	if not room or not room.get("lumen_enabled"):
		return null
	var parent := room.get("lumen") as Node3D
	var existing = parent.get_node_or_null("Aquascape")
	var school = parent.get_node_or_null("AquariumFish")
	if not school or school.count() != 3:
		if existing:
			existing.set_enabled(false)
		return null
	if existing:
		existing.set_enabled(true)
		return existing
	var host := parent.find_child("Desk010", true, false) as MeshInstance3D
	if not host or not host.mesh is ArrayMesh:
		return null
	var layer := new()
	layer.name = "Aquascape"
	if not layer._prepare(host, parent):
		layer.free()
		return null
	parent.add_child(layer)
	layer.position = CENTER
	layer._decorate()
	layer.set_enabled(true)
	return layer


func _paint(part: int, clear := false) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = WATER if clear else SURFACE
	paint.set_shader_parameter("part", part)
	if clear:
		paint.render_priority = 1 if part == 2 else 2
	return paint


func _prepare(host: MeshInstance3D, parent: Node3D) -> bool:
	desk = host
	original = desk.mesh
	revised = original.duplicate() as ArrayMesh
	revised.shadow_mesh = null
	var to_room := parent.global_transform.affine_inverse() * desk.global_transform
	var passes := {"sand": _paint(0), "green": _paint(1), "brown": _paint(7), "AbyssLab_Tank_glazing": _paint(0, true),
			"AbyssLab_Tank_water": _paint(1, true)}
	for i in original.get_surface_count():
		overrides.append(desk.get_surface_override_material(i))
		var source := original.surface_get_material(i)
		if not source:
			continue
		var id := source.resource_name
		revised.surface_set_material(i, passes.get(id, desk.get_active_material(i)))
	# Remove only the verified tail, body and eye faces. Do not clip other
	# coral-coloured features, the desk instruments or any of the tank glass.
	for i in range(original.get_surface_count() - 1, -1, -1):
		var mat := original.surface_get_material(i)
		if mat and mat.resource_name == "AbyssLab_Ocean_glow":
			_tune_beads(i, to_room)
			continue
		if not mat or not FISH.has(mat.resource_name):
			continue
		var cut: Vector2i = FISH[mat.resource_name] * 3
		var arrays := original.surface_get_arrays(i)
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if ids.size() < cut.y:
			return false
		for j in range(cut.x, cut.y):
			if not VOLUME.has_point(to_room * pts[ids[j]]):
				return false
		arrays[Mesh.ARRAY_INDEX] = ids.slice(0, cut.x) + ids.slice(cut.y)
		removed_triangles += (cut.y - cut.x) / 3
		revised.surface_remove(i)
		revised.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		revised.surface_set_material(revised.get_surface_count()-1, desk.get_active_material(i))
	return removed_triangles == 792


# The old six bubble beads share a material with the instruments. Retain
# each closed sphere, scaling only those six islands into tiny cyan pearls.
func _tune_beads(slot: int, to_room: Transform3D) -> void:
	var arrays := original.surface_get_arrays(slot)
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if ids.size() != 1698*3:
		return
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in 6:
		var first := i * 94 * 3
		var group := {}
		var bounds := AABB(points[ids[first]], Vector3.ZERO)
		for j in range(first, first + 94 * 3):
			var index := ids[j]
			if not VOLUME.has_point(to_room * points[index]):
				return
			group[index] = true
			bounds = bounds.expand(points[index])
		var center := bounds.get_center()
		for index: int in group:
			points[index] = center + (points[index]-center) * .27
	arrays[Mesh.ARRAY_VERTEX] = points
	revised.surface_remove(slot)
	revised.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	revised.surface_set_material(revised.get_surface_count()-1, desk.get_active_material(slot))


func set_enabled(enabled: bool) -> void:
	desk.mesh = revised if enabled else original
	for i in overrides.size():
		desk.set_surface_override_material(i, null if enabled else overrides[i])
	visible = enabled


func _exit_tree() -> void:
	if is_instance_valid(desk) and desk.mesh == revised:
		set_enabled(false)


func _draw_mesh(title: String, mesh: Mesh, paint: Material) -> MeshInstance3D:
	var body := MeshInstance3D.new()
	body.name = title
	body.mesh = mesh
	body.material_override = paint
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.extra_cull_margin = .01
	add_child(body)
	return body


func _batch(title: String, mesh: Mesh, count: int, paint: Material, bubbles := false) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = not bubbles
	batch.use_custom_data = bubbles
	batch.mesh = mesh
	batch.instance_count = count
	var body := MultiMeshInstance3D.new()
	body.name = title
	body.multimesh = batch
	body.material_override = paint
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.custom_aabb = AABB(Vector3(-.131,-.035,-.273),Vector3(.262,.24,.546))
	add_child(body)
	return batch


func _decorate() -> void:
	_random.seed = 601414
	var backing := QuadMesh.new()
	backing.size = Vector2(.537, .196)
	var rear := _draw_mesh("Lagoon", backing, _paint(4))
	rear.position = Vector3(.126, .095, 0.)
	rear.rotation.y = -PI/2
	for side in [-1., 1.]:
		var surround := QuadMesh.new()
		surround.size = Vector2(.253, .196)
		var wall := _draw_mesh("ReturnA" if side < 0. else "ReturnB", surround, rear.material_override)
		wall.position = Vector3(0., .095, side*.268)
		wall.rotation.y = 0. if side < 0. else PI
	_outcrops()
	_plants()
	_bubbles()
	# Keep the open centre and all three fish's swimming lanes clear.
	_specimen(preload("res://models/reef_five_arm_starfish_7028_v001.glb"),
			"Starfish",Vector2(-.074,-.104),.057,.25)
	_specimen(preload("res://models/reef_giant_clam_7022_v001.glb"),
			"Clam",Vector2(-.067,.145),.049,-1.38)
	_specimen(preload("res://models/reef_tall_tube_sponge_cluster_7017_v001.glb"),
			"Sponges",Vector2(.012,-.195),.043,.3)


func _specimen(asset: PackedScene, label: String, spot: Vector2, length: float, yaw: float) -> void:
	# The downloaded pack uses different pivots per species. Fit the actual
	# transformed bounds, including child transforms, to the sand surface.
	var mount := Node3D.new()
	mount.name = label
	add_child(mount)
	var model := asset.instantiate() as Node3D
	mount.add_child(model)
	var bounds := AABB()
	var palette := {"pink":"ee714d","soft":"548fba","bone":"eedbc5","rock":"536868","sponge":"e3a655"}
	var paints := {}
	for part: MeshInstance3D in mount.find_children("*","MeshInstance3D",true,false):
		var local := mount.global_transform.affine_inverse() * part.global_transform
		var box := local * part.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for slot in part.mesh.get_surface_count():
			var src := part.get_active_material(slot) as BaseMaterial3D
			if not src: continue
			if not paints.has(src):
				var tint := src.duplicate() as BaseMaterial3D
				if palette.has(src.resource_name): tint.albedo_color=Color(palette[src.resource_name])
				tint.roughness=.73
				tint.emission_enabled=true
				tint.emission=tint.albedo_color
				tint.emission_energy_multiplier=.23
				paints[src]=tint
			part.set_surface_override_material(slot,paints[src])
	mount.rotation.y=yaw
	mount.scale=Vector3.ONE*(length/bounds.size[bounds.size.max_axis_index()])
	var foot := Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	mount.position=Vector3(spot.x,-.0005,spot.y)-mount.basis*foot


func _outcrops() -> void:
	# The foreground is kept below the swimming lane. The tallest basalt
	# and sponges are behind the original plants, along the back pane.
	var rock := SphereMesh.new()
	rock.radius = 1.
	rock.height = 2.
	rock.radial_segments = 17
	rock.rings = 10
	var stones := _batch("Reef", rock, 32, _paint(2))
	var colors := ["365466", "587577", "7f8d83", "5e666b", "607c88"]
	for i in stones.instance_count:
		var side := -1. if i < 18 else 1.
		var k := i if i < 18 else i-18
		var scale_x := _random.randf_range(.009, .026)
		var r := Vector3(scale_x, scale_x*_random.randf_range(.66,1.37), scale_x*1.14)
		var p := Vector3(_random.randf_range(.044,.093), .001, side*_random.randf_range(.139,.232))
		if k == 0:
			p = Vector3(.083,.013,side*.210)
			r = Vector3(.030,.056 if side < 0. else .038,.043)
		elif k == 1:
			p = Vector3(.073,.006,side*.159)
			r = Vector3(.027,.028,.036)
		elif k < 7:
			p.x -= .066
			r.y = minf(.014,r.y)
		var shape := Basis(Vector3.UP,_random.randf_range(-.3,.3)).scaled_local(r)
		stones.set_instance_transform(i, Transform3D(shape,p))
		stones.set_instance_color(i, Color(colors[_random.randi_range(0,4)]).srgb_to_linear())
	var pebble := SphereMesh.new()
	pebble.radius = 1.
	pebble.height = 2.
	pebble.radial_segments = 7
	pebble.rings = 3
	var grit := _batch("ShellFragments", pebble, 315, _paint(6))
	var sand := ["a39078","f8e6bd","98a594","c7926c","829396","e2d8c3"]
	for i in grit.instance_count:
		var x := _random.randf_range(-.113,.111)
		var z := _random.randf_range(-.255,.255)
		var r := _random.randf_range(.0008,.0037)
		if i % 8 == 0:
			r *= 2.
			z = signf(z) * _random.randf_range(.145,.248)
		var shape := Basis(Vector3.UP,_random.randf()*TAU).scaled_local(Vector3(r*1.18,r*.56,r*.72))
		grit.set_instance_transform(i,Transform3D(shape,Vector3(x,.00015,z)))
		grit.set_instance_color(i,Color(sand[_random.randi_range(0,5)]).srgb_to_linear())


func _plants() -> void:
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var palette := ["23a585","4ba778","26988f","70bc73","24ada0","95be64"]
	# x, z, height, number of blades. Side groups frame the open central lane.
	var vertex := 0
	for clump: Vector4 in [
		Vector4(.089,-.216,.172,18), Vector4(.101,-.159,.118,15),
		Vector4(.095,-.108,.081,13), Vector4(.105,.026,.091,10),
		Vector4(.090,.132,.122,15), Vector4(.085,.218,.155,18),
		Vector4(.093,.176,.081,11), Vector4(.012,-.231,.056,13),
		Vector4(.024,-.143,.049,11), Vector4(.085,.071,.065,9),
		Vector4(.060,-.180,.095,9), Vector4(.060,.208,.077,12),
		Vector4(.089,-.055,.067,7), Vector4(-.023,.226,.039,7),
		Vector4(-.045,.236,.043,10), Vector4(.057,-.020,.038,8),
		Vector4(-.034,-.118,.023,8), Vector4(-.063,.159,.029,7),
	]:
		for i in int(clump.w):
			var height := clump.z * _random.randf_range(.45,1.)
			var base := Vector3(clump.x,-.004,clump.y + _random.randf_range(-.017,.017))
			var lean := Vector3(_random.randf_range(-.016,.012),0.,_random.randf_range(-.026,.026))
			var color := Color(palette[_random.randi_range(0,5)]).srgb_to_linear()
			var width := _random.randf_range(.003,.008)
			var phase := _random.randf()*TAU
			for j in 11:
				var t := j/10.
				var bend := lean*t + Vector3.UP*height*t
				bend.z += height*.072*t*sin(t*6.7+phase)
				var w := width*(.08+.92*pow(sin(PI*(.18+t*.82)),.59))
				var side := Vector3.BACK.rotated(Vector3.UP, phase*.48 + 1.2*t)
				for k in 3:
					var v := side*(k-1)*w
					if k==1: v.x -= w*.35
					leaves.set_color(color)
					leaves.set_uv(Vector2(k*.5,t))
					leaves.add_vertex(base+bend+v)
			vertex = _stitch(leaves, vertex, 10, 2)
	leaves.generate_normals()
	_draw_mesh("RibbonGrass", leaves.commit(), _paint(3))
	var coral := SurfaceTool.new()
	coral.begin(Mesh.PRIMITIVE_TRIANGLES)
	vertex = 0
	for clump: Vector3 in [Vector3(.072,.052,-.225),Vector3(.063,.043,-.163),
			Vector3(.091,.048,.176),Vector3(.050,.022,.226)]:
		for i in 7:
			var angle := TAU*i/7.
			var axis := Vector3(sin(angle),0.,cos(angle))
			var base := clump + axis*.011 - Vector3.UP*.034
			var shade := Color("ed7753") if clump.z < 0. else Color("eea255")
			var length := _random.randf_range(.047,.065)
			var radius := _random.randf_range(.004,.007)
			for row: Vector3 in [Vector3(0,.68,.0), Vector3(.65,.84,.58),Vector3(.97,1.,.75),
					Vector3(1.,.91,.81),Vector3(.97,.63,.87),Vector3(.62,.41,1.)]:
				var mid := base + (Vector3.UP*length+axis*.008)*row.x
				for j in 13:
					var a := TAU*j/12.
					var rim := Vector3(sin(a),0.,cos(a))*radius*row.y
					coral.set_color(shade.srgb_to_linear())
					coral.set_uv(Vector2(j/12.,row.z))
					coral.add_vertex(mid+rim)
			vertex = _stitch(coral,vertex,5,12)
	coral.generate_normals()
	_draw_mesh("TubeSponges",coral.commit(),_paint(5))


func _stitch(tool: SurfaceTool, first: int, rows: int, sides: int) -> int:
	var stride := sides+1
	for y in rows:
		for x in sides:
			var k := first + y*stride + x
			for id in [k,k+1,k+stride,k+1,k+stride+1,k+stride]:
				tool.add_index(id)
	return first + stride*(rows+1)


func _bubbles() -> void:
	var disk := QuadMesh.new()
	disk.size = Vector2(2.,2.)
	var streams := _batch("PearlBubbles",disk,52,_paint(2,true),true)
	for i in streams.instance_count:
		var left := i < 33
		var p := Vector3(.035,.012,-.192) if left else Vector3(-.019,.012,.184)
		p.z += _random.randf_range(-.011,.011)
		p.x += _random.randf_range(-.008,.008)
		streams.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
		streams.set_instance_custom_data(i,Color(_random.randf(),_random.randf_range(.12,.25),
				_random.randf_range(.0007,.0025),.179))
