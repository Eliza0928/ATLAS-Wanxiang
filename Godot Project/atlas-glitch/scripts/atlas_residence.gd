extends Node3D
## A single, live Habitats scene hosts all three residents. Only this node's
## children belong to the showroom. Its owner handles the wallet and input.

const SPOT_NAMES := [
	["观海展台", "珍藏书柜", "研究桌"],
	["观星展台", "咖啡吧台", "唱片柜"],
	["云海展台", "花园书桌", "窗边沙发"],
]
# Local contact planes of the v1.0.2 furnishings, in metres. Leave the existing
# journal, shell tray, turntable, market item and hourglass clear.
const SEATS := [
	[Vector3(-1.08, 0.95, -3.76), Vector3(-3.70, 0.94, 2.325), Vector3(3.575, 0.826, -1.937)],
	[Vector3(-1.76, 0.95, -3.76), Vector3(-1.072, 0.90, 3.944), Vector3(4.19, 0.431, 2.74)],
	[Vector3(2.25, 0.95, -3.59), Vector3(2.375, 0.80, -1.715), Vector3(-0.524, 0.542, -3.193)],
]
const SPANS := [[0.43, 0.148, 0.17], [0.43, 0.137, 0.267], [0.43, 0.172, 0.22]]
const LIMITS := [
	[Vector2i(10, 10), Vector2i(4, 6), Vector2i(4, 10)],
	[Vector2i(10, 10), Vector2i(3, 10), Vector2i(6, 12)],
	[Vector2i(10, 10), Vector2i(5, 7), Vector2i(7, 7)],
]
# These positions are for the player's capsule, outside furniture collisions.
const LOOK_FROM := [
	[Vector3(-1.01, 1.635, -2.65), Vector3(-2.91, 1.635, 2.32), Vector3(1.919, 1.635, -1.98)],
	[Vector3(-1.68, 1.635, -2.61), Vector3(-1.061, 1.635, 3.23), Vector3(3.28, 1.635, 2.67)],
	[Vector3(2.14, 1.635, -2.57), Vector3(1.759, 1.635, -0.72), Vector3(-0.488, 1.635, -2.147)],
]
const DESKS := [Vector3(3.92, 1.22, -1.0), Vector3(-2.85, 1.2, 3.77), Vector3(2.55, 1.04, -1.55)]
const DOOR := Vector3(2.25, 1.25, 4.48)
const TREE := Vector3(-1.45, 1.10, 0.30)

var room: Node3D
var who := -1
var eye: Camera3D
var _assets: RefCounted
var _displays: Dictionary = {}
var _pedestal: Node3D


func attach(game: Node3D, factory: RefCounted) -> void:
	room = game
	eye = game.camera
	setup(game.world, factory)


func setup(resident: int, asset_factory: RefCounted) -> void:
	if resident < 0 or resident >= SPOT_NAMES.size():
		return
	_assets = asset_factory
	var moving: bool = room.world != resident
	if moving:
		room.switch_to(resident)
	if who != room.world:
		for prop: Node3D in _displays.values():
			prop.free()
		_displays.clear()
		if _pedestal:
			_pedestal.free()
			_pedestal = null
		who = room.world
	if moving and who == resident:
		# Cross-room visits start in the doorway. Native Tab changes keep
		# Habitats' own placement and orientation.
		_look_from(Vector3(2.25, 1.66, 3.65), Vector3(0, 1.59, -2.8))


func spot_names() -> Array:
	return SPOT_NAMES[who]


func placement_limits(spot: int) -> Vector2i:
	return LIMITS[who][spot] if spot >= 0 and spot < 3 else Vector2i.ZERO


func refresh(items: Array) -> void:
	if who != room.world:
		setup(room.world, _assets)
	# Keep meshes and finishes alive across centimetre adjustments.
	var prior := _displays
	_displays = {}
	var need_pedestal := false
	for item: Dictionary in items:
		var spot := int(item.spot)
		if int(item.owner) != who or spot < 0 or spot >= 3:
			continue
		var id := int(item.id)
		var prop := prior.get(id) as Node3D
		if prop and int(prop.get_meta("spot")) == spot:
			prior.erase(id)
		else:
			prop = _assets.build(item, SPANS[who][spot]) as Node3D
			if not prop:
				continue
			prop.set_meta("spot", spot)
			if who == 2 and spot == 2:
				# A light wooden tray keeps the ornament level on the soft seat.
				_disc(prop, Color("#90512b"), -0.035, -0.006, 0.136, 0.145)
				_disc(prop, Color("#f4b974"), -0.006, 0, 0.145, 0.143)
			add_child(prop)
		var bounds := placement_limits(spot)
		var x := clampi(int(item.get("dx", 0)), -bounds.x, bounds.x)
		var z := clampi(int(item.get("dz", 0)), -bounds.y, bounds.y)
		prop.position = SEATS[who][spot] + Vector3(x, 0, z) * 0.01
		var facing: Vector3 = LOOK_FROM[who][spot] - SEATS[who][spot]
		prop.rotation.y = atan2(facing.x, facing.z) + deg_to_rad(float(item.angle))
		_displays[id] = prop
		if spot == 0:
			need_pedestal = true
	for prop: Node3D in prior.values():
		prop.free()
	if need_pedestal and not _pedestal:
		_build_pedestal(SEATS[who][0])
	elif not need_pedestal and _pedestal:
		_pedestal.free()
		_pedestal = null


func placed_objects() -> Array[Dictionary]:
	var placed: Array[Dictionary] = []
	for id: int in _displays:
		var node: Node3D = _displays[id]
		var spot := int(node.get_meta("spot"))
		placed.append({"id": "item_%d" % id, "item": id, "prop": node, "point": _target(spot), "span": SPANS[who][spot]})
	return placed


func _target(spot: int) -> Vector3:
	for prop: Node3D in _displays.values():
		if prop.get_meta("spot") == spot:
			return prop.position + Vector3.UP * float(prop.get_meta("height", SPANS[who][spot])) * 0.5
	return SEATS[who][spot] + Vector3.UP * float(SPANS[who][spot]) * 0.5


func _look_from(start: Vector3, target: Vector3) -> bool:
	if room.resting and not room.leave_sleep_pod():
		return false
	if room.seated and not room.leave_cockpit():
		return false
	room.reset_gravity()
	room.camera_frame = Basis.IDENTITY
	room.third = false
	room.replay_view = false
	var direction := start.direction_to(target)
	room.pitch = asin(direction.y)
	room.yaw = atan2(-direction.x, -direction.z)
	room.player.position = start - Vector3.UP * 0.76
	room.player.velocity = Vector3.ZERO
	room.update_camera()
	return true


func focus_at(spot: int) -> void:
	if spot < 0 or spot >= 3:
		return
	var target := _target(spot)
	if not _look_from(LOOK_FROM[who][spot], target):
		return
	# While arranging, frame small items in close-up without putting the
	# player inside a cabinet. Habitats restores its eye point on resume.
	var distance := float(SPANS[who][spot]) * 2.6
	eye.position = target + eye.basis.z * distance


func go_to_task() -> void:
	match who:
		0: _look_from(Vector3(0.25, 1.635, -2.88), Vector3(0.22, 2.31, -6.3))
		1: _look_from(Vector3(-0.49, 1.635, -3.08), Vector3(0, 2.18, -6.1))
		2: _look_from(Vector3(-0.25, 1.635, 1.08), Vector3(-2.05, 2.09, -2.13))


func task_ready() -> bool:
	var pos: Vector3 = room.player.position
	if who == 2:
		return Vector2(pos.x - TREE.x, pos.z - TREE.z).length() < 1.5
	return pos.z < -2.0 and absf(pos.x) < 3.9


func _in_reach(point: Vector3, distance: float, cosine: float) -> bool:
	var offset := point - eye.global_position
	return room.eye.distance_to(point) <= distance and -eye.global_basis.z.dot(offset.normalized()) >= cosine


func near_desk() -> bool:
	return _in_reach(DESKS[who], 2.56, 0.67)


func near_door() -> bool:
	return _in_reach(DOOR, 2.25, 0.45)


func aimed_item() -> int:
	var best := -1
	var closest := 0.24
	for id: int in _displays:
		var spot := int(_displays[id].get_meta("spot"))
		var target := _target(spot)
		var offset := target - eye.global_position
		var ahead := -eye.global_basis.z.dot(offset)
		if ahead < 0 or room.eye.distance_to(target) > 2.9:
			continue
		var miss := (offset + eye.global_basis.z * ahead).length()
		if miss < minf(closest, float(SPANS[who][spot]) * 0.64):
			best = id
			closest = miss
	return best


func _build_pedestal(point: Vector3) -> void:
	var base := StaticBody3D.new()
	base.name = "WindowPlinth"
	base.position = Vector3(point.x, 0, point.z)
	add_child(base)
	_pedestal = base
	var body := [Color("#164460"), Color("#39405a"), Color("#b26d54")][who] as Color
	var edge := [Color("#66f6dc"), Color("#fc9e55"), Color("#ffe299")][who] as Color
	var top := [Color("#427988"), Color("#8e9aaa"), Color("#ffddbb")][who] as Color
	_disc(base, body, 0, 0.09, 0.35, 0.32)
	_disc(base, body, 0.09, point.y - 0.08, 0.23, 0.12)
	_disc(base, edge, point.y - 0.105, point.y - 0.065, 0.29, 0.36, true)
	_disc(base, body, point.y - 0.065, point.y - 0.016, 0.40, 0.43)
	_disc(base, top, point.y - 0.016, point.y, 0.43, 0.42)
	var shape := CylinderShape3D.new()
	shape.radius = 0.42
	shape.height = point.y
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = point.y * 0.5
	base.add_child(collider)


func _disc(parent: Node3D, color: Color, bottom: float, top: float, lower: float, upper: float, glowing := false) -> void:
	var shape := CylinderMesh.new()
	shape.bottom_radius = lower
	shape.top_radius = upper
	shape.height = top - bottom
	shape.rings = 1
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.metallic = 0.08 if who == 2 else 0.38
	finish.roughness = 0.38
	if glowing:
		finish.emission_enabled = true
		finish.emission = color
		finish.emission_energy_multiplier = 1.5
	shape.material = finish
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.position.y = (bottom + top) * 0.5
	parent.add_child(mesh)
