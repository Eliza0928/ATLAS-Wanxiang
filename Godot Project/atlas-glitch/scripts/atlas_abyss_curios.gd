extends Node3D
## Optional furnishings for the original Residents lab. Touch feedback goes
## through the same discovery ledger as the original instruments.

const RADIO := "res://models/abyss_tide_radio_v001.glb"
const SAMPLES := "res://models/abyss_water_samples_v001.glb"
const FAN := "res://models/abyss_sea_fan_v001.glb"
const LIQUID := preload("res://shaders/abyss_samples_v015.gdshader")
# The rack is the last group of triangles in six surfaces in the shipped
# Observatory010. Pairs are (original triangle count, count to retain).
const RACK := {
	"AbyssLab_Blue_enamel": Vector2i(2116, 1928),
	"AbyssLab_Brushed_brass": Vector2i(1874, 1670),
	"AbyssLab_Amber_glow": Vector2i(890, 846),
	"AbyssLab_Phosphor": Vector2i(1288, 1244),
	"AbyssLab_Rose_glow": Vector2i(152, 108),
	"AbyssLab_Clear_shell": Vector2i(132, 0),
}
const RACK_AREA := AABB(Vector3(3.910, .825, -.387), Vector3(.120, .244, .254))

var liquid: ShaderMaterial
var _room: Node3D
var station := -1
var _phrase: Tween
const CALLS := [
	[5,1,4,0],
	[0,3,6,1],
	[4,7,1,3],
]
const STATIONS := ["鲸歌湾","珊瑚港","灯塔岛"]


static func install(room: Node3D) -> Node3D:
	if not room or not room.get("lumen_enabled"):
		return null
	var parent := room.get("lumen") as Node3D
	var existing := parent.get_node_or_null("AbyssCurios") as Node3D
	if existing:
		return existing
	var layer := new()
	layer.name = "AbyssCurios"
	layer._room = room
	parent.add_child(layer)
	var gallery := parent.find_child("GalleryRight010", true, false) as MeshInstance3D
	var desk := parent.find_child("Desk010", true, false) as MeshInstance3D
	layer._shelf(gallery, _scene(RADIO), _scene(FAN))
	layer._desk(desk, _scene(SAMPLES))
	layer.set_process(layer.liquid != null)
	return layer


static func _scene(path: String) -> PackedScene:
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	return load(path) as PackedScene


func _place(scene: PackedScene, title: String, foot: Vector3, yaw := -90., factor := 1.) -> Node3D:
	var model := scene.instantiate() as Node3D
	model.name = title
	model.position = foot
	model.rotation_degrees.y = yaw
	model.scale = Vector3.ONE * factor
	add_child(model)
	return model


# Keep the room's active materials, including its porcelain shader. The shared
# packed mesh is never edited, and the desk collision does not depend on it.
func _copy_with_materials(part: MeshInstance3D) -> ArrayMesh:
	var copy := part.mesh.duplicate() as ArrayMesh
	copy.shadow_mesh = null
	for i in copy.get_surface_count():
		copy.surface_set_material(i, part.get_active_material(i))
	return copy


func _replace(part: MeshInstance3D, edited: ArrayMesh) -> void:
	for i in part.get_surface_override_material_count():
		part.set_surface_override_material(i, null)
	part.mesh = edited


func _shelf(gallery: MeshInstance3D, radio: PackedScene, fan: PackedScene) -> void:
	if not gallery or not gallery.mesh is ArrayMesh or (not radio and not fan):
		return
	# Only the two old pots and the radio belong to this mesh. The books,
	# shelf, glowing shells and room interaction anchors are separate.
	var source := gallery.mesh
	if source.get_surface_count() != 14:
		return
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i)
		var family := "AbyssBotanyV003_" if i < 8 else "JoineryV003_"
		if not mat or not mat.resource_name.begins_with(family):
			return
	if radio and fan:
		gallery.hide()
	else:
		var retained := _copy_with_materials(gallery)
		for i in range(13, -1, -1):
			if (i < 8 and fan) or (i >= 8 and radio):
				retained.surface_remove(i)
		_replace(gallery, retained)
	# Measured top face of Casework010, 1 mm below the old gallery origin.
	if radio:
		_place(radio, "TideRadio", Vector3(4.207, 2.097, -1.257))
	if fan:
		_place(fan, "WindowSeaFan", Vector3(4.208, 2.097, -1.684), -84.)
		_place(fan, "DoorSeaFan", Vector3(4.226, 2.097, .118), -98., .354 / .246)


func _desk(desk: MeshInstance3D, samples: PackedScene) -> void:
	if not samples or not desk or not desk.mesh is ArrayMesh:
		return
	var source := desk.mesh
	var copy := _copy_with_materials(desk)
	var to_room := global_transform.affine_inverse() * desk.global_transform
	var found := 0
	for i in range(source.get_surface_count() - 1, -1, -1):
		var mat := source.surface_get_material(i)
		if not mat or not RACK.has(mat.resource_name):
			continue
		var counts: Vector2i = RACK[mat.resource_name]
		var arrays := source.surface_get_arrays(i)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if indices.size() != counts.x * 3:
			return
		# Fail closed if a new room revision reorders the desk's triangles.
		for j in range(counts.y * 3, indices.size()):
			if not RACK_AREA.has_point(to_room * vertices[indices[j]]):
				return
		copy.surface_remove(i)
		if counts.y > 0:
			arrays[Mesh.ARRAY_INDEX] = indices.slice(0, counts.y * 3)
			copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			copy.surface_set_material(copy.get_surface_count() - 1, desk.get_active_material(i))
		found += 1
	if found != RACK.size():
		return
	_replace(desk, copy)
	var rack := _place(samples, "WaterSamples", Vector3(3.970, .826, -.260))
	var parts := rack.find_children("*", "MeshInstance3D", true, false)
	if parts.is_empty():
		return
	var body := parts[0] as MeshInstance3D
	var paint := body.get_active_material(0) as BaseMaterial3D
	if not paint or not paint.albedo_texture or not paint.roughness_texture:
		return
	var to_rack := rack.global_transform.affine_inverse()
	var box := to_rack * body.global_transform * body.get_aabb()
	liquid = ShaderMaterial.new()
	liquid.shader = LIQUID
	liquid.set_shader_parameter("glaze", paint.albedo_texture)
	liquid.set_shader_parameter("finish", paint.roughness_texture)
	liquid.set_shader_parameter("world_to_rack", to_rack)
	liquid.set_shader_parameter("extent", box.size)
	body.set_surface_override_material(0, liquid)


func add_targets(targets: Array[Dictionary]) -> void:
	if has_node("TideRadio"):
		targets.append({"id":"tide_radio","title":"潮汐收音机","verb":"换台","kind":7,
			"point":$TideRadio.global_position+Vector3(-.068,.14,0),"span":.38,"line":"收到远方的呼叫。"})
	if has_node("WaterSamples"):
		targets.append({"id":"sea_samples","title":"三联海水样本","verb":"轻敲","kind":5,
			"point":$WaterSamples.global_position+Vector3(-.04,.148,0),"span":.244,"line":"三种海水，冒出了不同大小的气泡。"})
	if has_node("WindowSeaFan"):
		targets.append({"id":"window_fan","title":"窗边海扇","verb":"照料","kind":3,
			"point":$WindowSeaFan.global_position+Vector3(0,.15,0),"span":.22,"line":"细枝间亮起一簇新芽。"})
	if has_node("DoorSeaFan"):
		targets.append({"id":"door_fan","title":"门边海扇","verb":"照料","kind":3,
			"point":$DoorSeaFan.global_position+Vector3(0,.21,0),"span":.31,"line":"海扇接住了窗外的微光。"})


func tune(fx: Node3D, point: Vector3) -> String:
	station = (station+1)%CALLS.size()
	if _phrase: _phrase.kill()
	_phrase = create_tween()
	# The first note comes from the standard music interaction.
	for pitch in CALLS[station]:
		_phrase.tween_interval(.235)
		_phrase.tween_callback(_note.bind(fx,point,pitch))
	return "潮汐电台   %02d   ·   %s" % [station+1,STATIONS[station]]


func _note(fx: Node3D, point: Vector3, pitch: int) -> void:
	if is_visible_in_tree() and is_instance_valid(fx):
		fx.chime(pitch,point)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		liquid.set_shader_parameter("seconds", _room.get("t"))
