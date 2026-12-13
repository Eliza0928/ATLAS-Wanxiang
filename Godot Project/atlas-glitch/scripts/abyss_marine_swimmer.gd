extends Node3D
## One of the nine visible residents is represented by the featured visitor.
const SKIN := preload("res://shaders/abyss_marine_swimmer.gdshader")
const ASSET := "res://assets/marine_visitors/abyss_%s_v001.glb"
const ARRIVAL := 4.0
const DEPARTURE := 2.2
# Visible length in metres, beat frequency in radians/second, body wave strength.
const SWIM := {
	"lanternfish": Vector3(0.72, 4.8, 0.85), "barreleye": Vector3(0.89, 3.4, 0.65),
	"coelacanth": Vector3(1.35, 2.7, 0.78), "longnose_hawkfish": Vector3(0.81, 4.5, 0.86),
	"crescent_bigeye": Vector3(0.94, 4.0, 0.84), "zebra_shark": Vector3(1.74, 2.9, 1.32),
	"firefish": Vector3(0.72, 4.9, 0.92), "clown_triggerfish": Vector3(1.08, 3.4, 0.73),
	"oarfish": Vector3(1.95, 2.7, 1.12), "reef_manta": Vector3(1.82, 2.4, 1.0)
}

var carrier := Node3D.new()
var active_key := ""
var active_model: Node3D
var _skin: ShaderMaterial
var _age := 0.0
var _queued := ""
var _queued_scene: PackedScene
var _exit_time := 0.0
var _exit_from: Vector3
var _exit_tangent: Vector3
var _exit_to: Vector3
var _edition: StringName
var _resident: Node3D


func _ready() -> void:
	carrier.name = "VisitingFish"
	add_child(carrier)
	for mode in [&"details_enabled", &"reverie_enabled", &"lumen_enabled"]:
		if mode in get_parent():
			_edition = mode
			break
	invite("clown_triggerfish")


func invite(key: String) -> bool:
	if not SWIM.has(key):
		return false
	var scene := load(ASSET % key) as PackedScene
	if not scene:
		return false
	if not active_model:
		return _arrive(key, scene)
	if _queued.is_empty():
		_exit_time = 0.0
		_exit_from = carrier.position
		_exit_tangent = -carrier.basis.x.normalized()
		var side := signf(_exit_tangent.x) if absf(_exit_tangent.x) > 0.35 else signf(_exit_from.x)
		_exit_to = Vector3(5.9 if side >= 0.0 else -5.9, 2.60, -7.75)
	_queued = key
	_queued_scene = scene
	return true


func _arrive(key: String, scene: PackedScene) -> bool:
	var model := scene.instantiate() as Node3D
	if not model:
		return false
	var piece := model as MeshInstance3D
	if not piece:
		var meshes := model.find_children("*", "MeshInstance3D", true, false)
		if meshes.size() == 1:
			piece = meshes[0]
	# The validated game exports have a single textured primitive, already Y-up.
	if not piece or not piece.mesh or piece.mesh.get_surface_count() != 1:
		model.free()
		return false
	var base := piece.get_active_material(0) as BaseMaterial3D
	if not base or not base.albedo_texture:
		model.free()
		return false
	var bounds := piece.get_aabb()
	var settings: Vector3 = SWIM[key]
	var size_factor := settings.x / bounds.size.x
	var reversed := key == "barreleye"
	var pose := Basis(Vector3.UP, PI if reversed else 0.0).scaled(Vector3.ONE * size_factor)
	var skin := ShaderMaterial.new()
	skin.shader = SKIN
	skin.set_shader_parameter("scales", base.albedo_texture)
	skin.set_shader_parameter("finish_map", base.roughness_texture)
	skin.set_shader_parameter("tail_sign", -1.0 if reversed else 1.0)
	skin.set_shader_parameter("span", bounds.size.x)
	skin.set_shader_parameter("centre", bounds.get_center())
	skin.set_shader_parameter("stroke", settings.z)
	skin.set_shader_parameter("manta", key == "reef_manta")
	skin.set_shader_parameter("ribbon", key == "oarfish")
	piece.material_override = skin
	piece.layers = 1 << 14 # The same underwater key and rim as the resident school.
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.extra_cull_margin = bounds.size.x * 0.25
	model.transform = Transform3D(pose, -(pose * bounds.get_center()))
	if active_model:
		active_model.free()
	carrier.add_child(model)
	active_model = model
	active_key = key
	_skin = skin
	_age = 0.0
	_swim()
	return true


func _process(delta: float) -> void:
	var room := get_parent()
	var enabled := _edition == &"" or bool(room.get(_edition))
	if enabled and "journal_world" in room:
		enabled = not room.get("journal_world").visiting
	visible = enabled and active_model != null
	_reserve_school_place(visible)
	if not visible:
		return
	_age += delta
	if _queued.is_empty():
		_swim()
	else:
		_exit_time += delta
		if _exit_time >= DEPARTURE:
			if _arrive(_queued, _queued_scene):
				_age = _exit_time - DEPARTURE
				_swim()
			_queued = ""
			_queued_scene = null
		else:
			var f := _exit_time / DEPARTURE
			_face_course(_leaving(f), _leaving(f + 0.002) - _leaving(f))
	var settings: Vector3 = SWIM[active_key]
	_skin.set_shader_parameter("beat", fmod(_age * settings.y, TAU))


func _reserve_school_place(taken: bool) -> void:
	if not taken:
		if is_instance_valid(_resident):
			_resident.show()
		_resident = null
	elif not is_instance_valid(_resident) and "reef" in get_parent():
		var slots: Array = get_parent().get("reef").slots
		if slots.size() == 9 and slots.back().body.visible:
			# The ninth path is outside the three observation/recall slots.
			_resident = slots.back().body
			_resident.hide()


func _exit_tree() -> void:
	_reserve_school_place(false)


func _leaving(fraction: float) -> Vector3:
	var approach := _exit_to - Vector3(signf(_exit_to.x) * 1.2, 0.05, -0.3)
	return _exit_from.bezier_interpolate(_exit_from + _exit_tangent * 0.68, approach, _exit_to, fraction)


func _path(t: float) -> Vector3:
	# A continuous current carries the newcomer in from beyond the jamb, then around
	# an oval. At the front of the oval the fish crosses the glass in full profile.
	var front := Vector3(0.48, 2.35, -5.78)
	if t < ARRIVAL:
		return Vector3(5.55, 2.74, -7.5).bezier_interpolate(
			Vector3(3.88, 2.57, -7.08), front + Vector3(0.82, -0.045, 0.0), front, t / ARRIVAL)
	var angle := (t - ARRIVAL) * 0.29
	return front + Vector3(-2.12 * sin(angle), 0.075 * sin(angle * 1.7), 0.74 * (cos(angle) - 1.0))


func _swim() -> void:
	var point := _path(_age)
	_face_course(point, _path(_age + 0.018) - point)


func _face_course(point: Vector3, course: Vector3) -> void:
	var dir := course.normalized()
	var yaw := atan2(dir.z, -dir.x)
	var pitch := -asin(clampf(dir.y, -1.0, 1.0))
	var bank := 0.05 * sin(_age * 1.6)
	if active_key == "reef_manta":
		bank += 0.40 * cos(yaw)
	carrier.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch)
			* Basis(Vector3.RIGHT, bank), point)
