extends "res://scripts/abyss_decor_v007.gd"
## Reversible v008 pass over the v007 room. Keep the three v007 keepsakes in both views.
const Furnish008 = preload("res://models/abyss_furnish_v008.glb")
const Rug008 = preload("res://shaders/abyss_rug_v008.gdshader")
const Finish008 = preload("res://shaders/abyss_studio_v008.gdshader")
const ReefSlots = preload("res://scripts/abyss_reef_slots_v008.gd")
const KELP := "res://models/abyss_kelp_v001.glb"
const SPECIMEN := "res://models/abyss_specimen_v001.glb"
const SPONGE := "res://models/abyss_sponge_v001.glb"
const PIECES := {"AbyssGallery":"Gallery008", "AbyssDesk":"Desk008", "AbyssTea":"Tea008"}
const BANDS := [2,3,4]
var studio := Node3D.new()
var studio_enabled := false
var old_furniture: Array[MeshInstance3D] = []
var deck_mesh: MeshInstance3D
var inlay: Array[Material] = []
var rug := ShaderMaterial.new()
var reef_pairs: Array[Dictionary] = []
# Shared imported meshes may outlive their first instance during scene teardown.
var studio_materials: Array[Material] = []


func _ready() -> void:
	if save_path == "user://abyss_growth_v005.json":
		save_path = "user://abyss_studio_v008.json"
	super._ready()
	studio.name = "OceanStudio"
	add_child(studio)
	studio.hide()
	var pieces := Furnish008.instantiate() as Node3D
	studio.add_child(pieces)
	for label in PIECES:
		var previous := $Layout.find_child(label,true,false) as MeshInstance3D
		var detail := pieces.find_child(PIECES[label],true,false) as MeshInstance3D
		if not previous or not detail or not upgraded:
			push_warning("Incomplete furniture. Leaving the original room visible.")
			return
		old_furniture.append(previous)
		_tint_furniture(detail)
	deck_mesh = $Layout.find_child("AbyssDeck",true,false) as MeshInstance3D
	if not deck_mesh or deck_mesh.mesh.get_surface_count()!=7:
		push_warning("The original deck was changed. Skipping the studio pass.")
		return
	rug.shader = Rug008
	for i in BANDS:
		inlay.append(deck_mesh.get_surface_override_material(i))
	var plant := pieces.find_child("PlantFallback008",true,false) as MeshInstance3D
	var jar := pieces.find_child("JarFallback008",true,false) as MeshInstance3D
	_tint_furniture(plant)
	var kelp := _load_asset(KELP)
	var specimen := _load_asset(SPECIMEN)
	var sponge := _load_asset(SPONGE)
	if kelp:
		plant.visible = not _add_piece(studio,kelp,"Kelp008",0,Vector3(-3.939,.002,-3.445),Vector3(.79,1.48,.76),48.)
	if specimen:
		jar.visible = not _add_piece(studio,specimen,"Specimen008",1,Vector3(3.956,.826,.094),Vector3(.193,.342,.19),-71.)
	if sponge:
		_add_reef(sponge)
	set_studio(true)


func _load_asset(path: String) -> PackedScene:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as PackedScene


func _tint_furniture(piece: MeshInstance3D) -> void:
	for i in piece.mesh.get_surface_count():
		var source := piece.get_active_material(i) as BaseMaterial3D
		if not source: continue
		var mat := source.duplicate() as BaseMaterial3D
		if mat.emission_enabled:
			mat.emission_energy_multiplier *= .64
		var label := source.resource_name
		if label.begins_with("JoineryV003_") or label.begins_with("AbyssBotanyV003_") or label.begins_with("Breakfast_"):
			mat.emission_enabled = true
			mat.emission = mat.albedo_color
			mat.emission_energy_multiplier = .158
		piece.set_surface_override_material(i,mat)
		studio_materials.append(mat)


func _add_reef(model: PackedScene) -> void:
	var pairs := ReefSlots.prepare($Layout)
	if pairs.size()!=2: return
	var patch := Node3D.new()
	patch.name = "SpongeReef"
	studio.add_child(patch)
	# Seat each colony just inside the measured rock surface. Leave the fish lane open.
	var left := _add_piece(patch,model,"ReefLeft008",2,Vector3(-1.67,-.028,-5.90),Vector3(1.08,.91,.85),18.)
	var right := _add_piece(patch,model,"ReefRight008",2,Vector3(1.57,.077,-5.80),Vector3(.94,.77,.79),136.,Vector3(.67,.97,1.31))
	var edge := _add_piece(patch,model,"ReefEdge008",2,Vector3(3.43,.052,-5.85),Vector3(.88,1.04,.85),-62.,Vector3(1.12,.86,.72))
	if left and right and edge:
		reef_pairs = pairs
		_blend_footing(patch)
	else:
		patch.free()


func _blend_footing(patch: Node3D) -> void:
	# A short outcrop follows the sloping seabed under the exposed front lips.
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://shaders/abyss_basalt_v006.gdshader")
	stone.set_shader_parameter("mineral",preload("res://scripts/abyss_optics_v006.gd").CORAL)
	var pebble := SphereMesh.new()
	pebble.radial_segments = 14
	pebble.rings = 7
	pebble.material = stone
	for row in [
		[Vector3(-1.69,-.133,-5.855),Vector3(1.18,.47,.84),-.07],
		[Vector3(-1.96,-.066,-5.546),Vector3(.48,.34,.39),.24],
		[Vector3(-1.42,-.077,-5.526),Vector3(.64,.32,.39),-.28],
		[Vector3(1.57,-.035,-5.78),Vector3(.89,.50,.87),.22],
		[Vector3(1.39,.024,-5.545),Vector3(.51,.30,.46),-.26],
		[Vector3(3.43,-.062,-5.84),Vector3(.98,.53,.93),.36]
	]:
		var rock := MeshInstance3D.new()
		rock.mesh = pebble
		rock.position = row[0]
		rock.rotation = Vector3(.06,row[2],row[2]*.42)
		rock.scale = row[1]
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.add_child(rock)


func _add_piece(parent: Node3D, template: PackedScene, label: String, kind: int, seat: Vector3,
		limits: Vector3, yaw: float, tint := Vector3.ONE) -> bool:
	var holder := Node3D.new()
	holder.name = label
	parent.add_child(holder)
	var item := template.instantiate() as Node3D
	holder.add_child(item)
	item.rotate_y(deg_to_rad(yaw))
	var points := PackedVector3Array()
	for child in item.find_children("*","MeshInstance3D",true,false):
		var part := child as MeshInstance3D
		var to_holder := holder.global_transform.affine_inverse() * part.global_transform
		for i in part.mesh.get_surface_count():
			var src := part.get_active_material(i) as BaseMaterial3D
			if not src or not src.albedo_texture or not src.roughness_texture:
				holder.free()
				return false
			var finish := ShaderMaterial.new()
			finish.shader = Finish008
			finish.set_shader_parameter("kind",kind)
			finish.set_shader_parameter("glaze",src.albedo_texture)
			finish.set_shader_parameter("orm",src.roughness_texture)
			finish.set_shader_parameter("low_y",part.mesh.get_aabb().position.y)
			finish.set_shader_parameter("height",part.mesh.get_aabb().size.y)
			finish.set_shader_parameter("variation",tint)
			part.set_surface_override_material(i,finish)
			studio_materials.append(finish)
			var vertices: PackedVector3Array = part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			points.append_array(to_holder * vertices)
	if points.is_empty():
		holder.free()
		return false
	var bounds := AABB(points[0],Vector3.ZERO)
	for point in points: bounds = bounds.expand(point)
	if not bounds.has_volume():
		holder.free()
		return false
	var factor := limits / bounds.size
	holder.scale = Vector3.ONE * minf(factor.x, minf(factor.y,factor.z))
	# An asymmetrical frond may overhang the rim. Centre the actual foot, not the crown.
	var bottom := bounds.get_center()
	if kind != 2:
		var first := true
		var foot := AABB()
		for point in points:
			if point.y > bounds.position.y + bounds.size.y*.049: continue
			foot = AABB(point,Vector3.ZERO) if first else foot.expand(point)
			first = false
		bottom = foot.get_center()
		bottom.y = bounds.position.y
		_add_contact(holder,bottom,maxf(foot.size.x,foot.size.z)*.72)
	bottom.y = bounds.position.y
	holder.position = seat - bottom * holder.scale
	holder.set_meta("fitted_bounds",AABB(holder.position+bounds.position*holder.scale,bounds.size*holder.scale))
	return true


func set_studio(enabled: bool) -> void:
	if inlay.size()!=BANDS.size(): return
	for node in old_furniture: node.visible = not enabled
	for i in BANDS.size():
		deck_mesh.set_surface_override_material(BANDS[i],rug if enabled else inlay[i])
	ReefSlots.apply(reef_pairs,enabled)
	studio.visible = enabled
	studio_enabled = enabled


func _unhandled_input(event: InputEvent) -> void:
	if initialized and rewards.book.visible: return
	if event is InputEventKey and event.pressed and event.keycode==KEY_P:
		if not event.echo:
			set_studio(not studio_enabled)
			readout.toast("深海研究室 · v008" if studio_enabled else "原版陈设 · v007",1.6)
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)
