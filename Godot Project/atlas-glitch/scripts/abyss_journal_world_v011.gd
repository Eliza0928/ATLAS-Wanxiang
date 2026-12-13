extends RefCounted
## A display on the starboard desk and a visit from the ray already outside the window.

const DESK_BOOK := Vector3(3.671, 0.865, -0.211)
const DISPLAY_FOOT := Vector3(3.66, 0.8264, 0.18)
const PLINTH_HEIGHT := 0.016
const LAMP_SEAT := Vector3(4.225, 2.783, -1.72)
const JAR_SEAT := Vector3(3.956, 0.826, 0.094)
const VISIT_SECONDS := 12.0

var visiting := false
var display: Node3D
var _lamp: Node3D
var _jar: Node3D
var _ray: Node3D
var _home_basis: Basis
var _swim_pose: Transform3D
var _visible_pose: Transform3D
var _elapsed := 0.0
var _heading := 0.0


func setup(room: Node3D) -> bool:
	if is_instance_valid(display):
		return display.get_parent() == room
	if not is_instance_valid(room) or not room.is_inside_tree():
		return false
	var old_lamp := room.find_child("ShellLamp", true, false) as Node3D
	var old_jar := room.find_child("Specimen008", true, false) as Node3D
	_ray = room.get("manta") as Node3D
	if not old_lamp or not old_jar or not _ray or not room.find_child("Journal010", true, false):
		return false
	var home: Transform3D = room.get("manta_home")
	_home_basis = home.basis.orthonormalized()
	display = Node3D.new()
	display.name = "JournalExhibit011"
	room.add_child(display)
	display.position = DISPLAY_FOOT
	# Reuse the runtime copies of abyss_shell_lamp_v001 and abyss_specimen_v001.
	# Their shader overrides, contact shadows and original foot alignment are already fitted.
	_lamp = _copy_keepsake(old_lamp, LAMP_SEAT, 0.64, "JournalShellLamp")
	_jar = _copy_keepsake(old_jar, JAR_SEAT, 0.93, "JournalSpecimen")
	var warm_light := OmniLight3D.new()
	warm_light.name = "JournalLamplight"
	_lamp.add_child(warm_light)
	warm_light.global_position = display.global_position + Vector3.UP * 0.105
	warm_light.light_color = Color("#ffd5a4")
	warm_light.light_energy = 0.12
	warm_light.omni_range = 0.58
	warm_light.light_specular = 0.16
	warm_light.light_volumetric_fog_energy = 0.0
	_add_plinth()
	set_exhibit(-1)
	return true


func _copy_keepsake(source: Node3D, original_seat: Vector3, factor: float, label: String) -> Node3D:
	var copy := source.duplicate(0) as Node3D
	copy.name = label
	copy.scale = source.scale * factor
	copy.position = (source.position - original_seat) * factor + Vector3.UP * PLINTH_HEIGHT
	if source.has_meta("fitted_bounds"):
		var old_bounds: AABB = source.get_meta("fitted_bounds")
		var corner := DISPLAY_FOOT + Vector3.UP * PLINTH_HEIGHT + (old_bounds.position - original_seat) * factor
		copy.set_meta("fitted_bounds", AABB(corner, old_bounds.size * factor))
	display.add_child(copy)
	return copy


func _add_plinth() -> void:
	for ring in [[0.145, 0.007, Color("#af8952")], [0.14, 0.009, Color("#215057")]]:
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 48
		cylinder.top_radius = ring[0]
		cylinder.bottom_radius = ring[0]
		cylinder.height = ring[1]
		var enamel := StandardMaterial3D.new()
		enamel.albedo_color = ring[2]
		enamel.metallic = 0.45
		enamel.roughness = 0.31
		cylinder.material = enamel
		var layer := MeshInstance3D.new()
		layer.mesh = cylinder
		display.add_child(layer)
		layer.position.y = 0.0035 if cylinder.height < 0.008 else 0.0115


func desk_point() -> Vector3:
	return DESK_BOOK


func set_exhibit(index: int) -> void:
	if not is_instance_valid(display):
		return
	display.visible = index == 0 or index == 1
	_lamp.visible = index == 0
	_jar.visible = index == 1


func begin_visit() -> bool:
	if visiting or not is_instance_valid(_ray):
		return false
	_swim_pose = _ray.global_transform
	_visible_pose = _swim_pose
	var nose := -(_swim_pose.basis * _home_basis.inverse()).x
	_heading = atan2(nose.z, -nose.x)
	_elapsed = 0.0
	visiting = true
	return true


func advance_visit(delta: float) -> bool:
	if not visiting:
		return false
	# The room has just evaluated its usual swim at the current game time.
	# Retain it for an exact handoff, including on cancellation mid-pass.
	if not _ray.global_transform.is_equal_approx(_visible_pose):
		_swim_pose = _ray.global_transform
	_elapsed = minf(VISIT_SECONDS, _elapsed + maxf(0.0, delta))
	if _elapsed >= VISIT_SECONDS:
		cancel_visit()
		return true
	if delta <= 0.0:
		return false
	var approach := smoothstep(0.0, 4.6, _elapsed)
	var leave := smoothstep(7.4, VISIT_SECONDS, _elapsed)
	var weight := approach * (1.0 - leave)
	var phase := _elapsed / VISIT_SECONDS
	# The whale's lane is at Y 2.75. Let the ray cross higher so its wings read against water.
	var pass_center := Vector3(lerpf(1.62, -1.62, phase), 4.23 + 0.13 * sin(TAU * phase),
			-6.85 - 0.32 * cos(TAU * phase) - 0.32)
	var point := _swim_pose.origin.lerp(pass_center, weight)
	var travel := point - _visible_pose.origin
	var heading_before := _heading
	if Vector2(travel.x, travel.z).length_squared() > 1e-9:
		_heading = rotate_toward(_heading, atan2(travel.z, -travel.x), 1.35 * delta)
	var roll := 0.28 + 0.12 * sin(_elapsed * 1.1) - 0.16 * angle_difference(heading_before, _heading) / delta
	var climb := clampf(-travel.normalized().y, -0.25, 0.25)
	var turn := Basis(Vector3.UP, _heading) * Basis(Vector3.BACK, climb) * Basis(Vector3.RIGHT, roll)
	var basis := _swim_pose.basis.orthonormalized().slerp(turn * _home_basis, weight)
	_visible_pose = Transform3D(basis.scaled_local(_swim_pose.basis.get_scale()), point)
	_ray.global_transform = _visible_pose
	return false


func cancel_visit() -> void:
	if visiting and is_instance_valid(_ray) and _ray.global_transform.is_equal_approx(_visible_pose):
		_ray.global_transform = _swim_pose
	visiting = false
