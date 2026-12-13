extends Node3D

@onready var camera: Camera3D = $Camera
@onready var props = $Furniture.get_children()
var view_index := 0
var yaw := 0.0
var pitch := 0.0
var zoom := 1.0
var shell_sides := [[], [], [], []] # -X, +X, -Z, +Z

func _ready() -> void:
	# The current shell has a detailed visual mesh and separate hidden collision proxies.
	for part: MeshInstance3D in $Shell/Visuals.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = part.global_transform * part.get_aabb()
		var c := box.get_center()
		if c.y > 5.58:
			part.hide()
		elif c.y > 0.05:
			if c.x < -3.95: shell_sides[0].append(part)
			if c.x > 3.95: shell_sides[1].append(part)
			if c.z < -3.95: shell_sides[2].append(part)
			if c.z > 3.95: shell_sides[3].append(part)
	show_view(0)

func show_view(index: int) -> void:
	view_index = wrapi(index, 0, props.size() + 1)
	$Shell.visible = view_index == 0
	for i in props.size():
		props[i].visible = view_index == 0 or i == view_index - 1
	yaw = 0.0
	pitch = 0.0
	zoom = 1.0
	update_camera()

func update_camera() -> void:
	var target := Vector3(0, 2.5, 0)
	var offset := Vector3(-11, 9, 14)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 13.2 * zoom
	if view_index > 0:
		var prop: Node3D = props[view_index - 1]
		var bounds := AABB()
		for mesh in prop.find_children("*", "MeshInstance3D", true, false):
			var world_bounds: AABB = mesh.global_transform * mesh.get_aabb()
			bounds = world_bounds if not bounds.has_volume() else bounds.merge(world_bounds)
		target = bounds.get_center()
		offset = prop.global_basis.orthonormalized() * Vector3(-1.3, 0.72, -1.6) * bounds.size.length()
		camera.size = maxf(bounds.size.length() * 0.92, 0.45) * zoom
	offset = offset.rotated(offset.cross(Vector3.UP).normalized(), pitch).rotated(Vector3.UP, yaw)
	camera.position = target + offset
	camera.look_at(target)
	if view_index == 0:
		var hide_side := [camera.position.x < -4.5, camera.position.x > 4.5, camera.position.z < -4.5, camera.position.z > 4.5]
		for side in shell_sides:
			for part in side: part.show()
		for i in shell_sides.size():
			if hide_side[i]:
				for part in shell_sides[i]: part.hide()
	camera.near = maxf(0.025, offset.length() - camera.size * 1.35) if view_index > 0 else 0.05

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_RIGHT: show_view(view_index + 1)
		elif event.keycode == KEY_LEFT: show_view(view_index - 1)
		elif event.keycode >= KEY_0 and event.keycode <= KEY_7: show_view(event.keycode - KEY_0)
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x * 0.006
		pitch = clampf(pitch - event.relative.y * 0.004, -0.75, 0.85)
		update_camera()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom = maxf(0.42, zoom / 1.13)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom = minf(2.0, zoom * 1.13)
		update_camera()
