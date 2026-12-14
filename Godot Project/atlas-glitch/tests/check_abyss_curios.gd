extends SceneTree
## Inspect the Residents build itself. Keep all five save paths isolated.

const Curios := preload("res://scripts/atlas_abyss_curios.gd")
const LEVEL := "res://scenes/habitats.tscn"
const ITEMS := {
	"TideRadio": [Vector3(4.207, 2.097, -1.257), .331777],
	"WindowSeaFan": [Vector3(4.208, 2.097, -1.684), .246],
	"DoorSeaFan": [Vector3(4.226, 2.097, .118), .354],
	"WaterSamples": [Vector3(3.970, .826, -.260), .228229],
}
var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		errors.append(title)
		push_error(title)


func frames(count := 4) -> void:
	for i in count:
		await process_frame


func supported(zone: AABB, top: MeshInstance3D) -> bool:
	var triangles := top.global_transform * top.mesh.get_faces()
	var origin := zone.get_center()
	origin.y = zone.position.y + .02
	for i in range(0, triangles.size(), 3):
		var hit = Geometry3D.ray_intersects_triangle(origin, Vector3.DOWN, triangles[i],
				triangles[i + 1], triangles[i + 2])
		if hit != null and absf(hit.y - zone.position.y) < .0002:
			return true
	return false


func inspect(room: Node3D, layer: Node3D) -> void:
	var lumen := room.get("lumen") as Node3D
	var gallery := lumen.find_child("GalleryRight010", true, false) as MeshInstance3D
	var shelf := lumen.find_child("Casework010", true, false) as MeshInstance3D
	var desk := lumen.find_child("Desk010", true, false) as MeshInstance3D
	check(not gallery.visible and gallery.mesh.get_surface_count() == 14, "original gallery intact and hidden")
	var original := load("res://models/abyss_observatory_v010.glb").instantiate() as Node3D
	var old := original.find_child("Desk010", true, false) as MeshInstance3D
	check(old.mesh.get_faces().size() - desk.mesh.get_faces().size() == (656+792+184) * 3, "only sample rack, three original fish and two old drawer pulls removed")
	original.free()
	check(desk.mesh.get_surface_count() == 28 and desk.is_visible_in_tree(), "original desk")
	var regions: Array[AABB] = []
	for id: String in ITEMS:
		var model := layer.get_node_or_null(id) as Node3D
		check(model and model.is_visible_in_tree(), id + " present")
		if not model:
			continue
		var body := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var zone := body.global_transform * body.get_aabb()
		var paint := body.mesh.surface_get_material(0) as BaseMaterial3D
		check(paint and paint.albedo_texture and paint.roughness_texture, id + " PBR")
		check(model.position.is_equal_approx(ITEMS[id][0]) and absf(zone.size.y - ITEMS[id][1]) < .001,
				id + " placement")
		check(model.global_basis.z.normalized().dot(Vector3.LEFT) > .975, id + " room-facing")
		check(supported(zone, desk if id == "WaterSamples" else shelf), id + " supported")
		check(not regions.any(func(other: AABB): return zone.intersects(other)), id + " separate footprint")
		regions.append(zone)
	var liquid := layer.get("liquid") as ShaderMaterial
	check(liquid and liquid.get_shader_parameter("glaze") and liquid.get_shader_parameter("finish")
			and liquid.get_shader_parameter("seconds") > 0., "three glowing samples follow the room clock")
	for id in ["Bindings010", "Folios010", "Journal010", "JournalBinding010"]:
		check(lumen.find_child(id, true, false).is_visible_in_tree(), id + " preserved")
	check(room.has_node("MarineDesk/MoonJellyCurio"), "existing jellyfish specimen")
	check(Curios.install(room) == layer and layer.get_child_count() == 4, "idempotent installation")


func run() -> void:
	var folder := OS.get_environment("TMPDIR")
	if folder.is_empty():
		folder = OS.get_environment("TEMP")
	if folder.is_empty():
		folder = "user://"
	var token := "atlas_abyss_%d_%d." % [OS.get_process_id(), Time.get_ticks_usec()]
	var base := folder.path_join(token)
	var game = load(LEVEL).instantiate()
	game.resident_save_path = base + "resident"
	game.abyss_save_path = base + "abyss"
	game.orbit_save_path = base + "orbit"
	game.market_save_path = base + "market"
	game.wrist_save_path = base + "wrist"
	root.add_child(game)
	await frames(8)
	if game.pause_menu.visible:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.pressed = true
		root.push_input(key, true)
		await frames()
	game.switch_to(0)
	await frames()
	var sea = game.abyss_update
	var layer := sea.lumen.get_node_or_null("AbyssCurios") as Node3D
	check(layer != null, "installed by Residents")
	if layer:
		inspect(sea, layer)
		var play = game.residents.play
		for id in ["abyss_jelly", "abyss_pearl", "abyss_rotor", "jelly_jar", "shell_shelf"]:
			check(play.targets.any(func(anchor): return anchor.id == id), "interaction " + id)
		for id in ["abyss_jelly", "abyss_pearl", "abyss_rotor"]:
			check(not play.detail.touch(id).is_empty(), "touch " + id)
		game.switch_to(1)
		await frames()
		check(not layer.is_visible_in_tree(), "hidden in Orbit")
		game.switch_to(0)
		await frames()
		check(layer.is_visible_in_tree() and sea.lumen.get_node("AbyssCurios") == layer, "returned to original room")
	game.free()
	await frames()
	var tmp := DirAccess.open(folder)
	for path in tmp.get_files():
		if path.begins_with(token):
			tmp.remove(path)
	print("AGENT_RESULT ", JSON.stringify({"checks": checks, "failed": errors, "success": errors.is_empty()}))
	quit(0 if errors.is_empty() else 1)
