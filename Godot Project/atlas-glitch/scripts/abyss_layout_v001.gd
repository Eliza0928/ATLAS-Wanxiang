extends Node3D
## Standalone F6 layout preview. All animation stays on local scene instances.

const EYE_MIN := Vector3(-4.27, 0.30, -4.24)
const EYE_MAX := Vector3(4.27, 5.68, 4.24)
# Eye clearances include a small margin outside the visible furniture.
const FURNITURE := [
	AABB(Vector3(-4.5, 0, -1.47), Vector3(3.04, 1.48, 2.9)),
	AABB(Vector3(-4.5, 0, 1.51), Vector3(1.21, 1.48, 2.53)),
	AABB(Vector3(2.28, 0, -2.74), Vector3(2.22, 1.69, 3.30)),
	AABB(Vector3(2.57, 0.25, 0.52), Vector3(1.89, 2.32, 1.91)), # Hanging seat + 12 cm
	AABB(Vector3(-1.748, -0.12, 3.5525), Vector3(1.896, 1.897, 0.975)), # Pearl console + 12 cm
	AABB(Vector3(-3.49, 0, -4.30), Vector3(1.68, 1.47, 1.72)),
	AABB(Vector3(2.43, 0, -4.14), Vector3(1.10, 1.42, 1.33)),
]

class Swimmer:
	var body: Node3D
	var home: Transform3D
	var forward: Vector3
	var rank: int
	var slot: Vector3
	var target: Vector3
	var radius := 0.23
	var turn := 0.0

	func _init(node: Node3D, number: int) -> void:
		body = node
		home = body.global_transform
		forward = Vector3.RIGHT if number % 2 == 1 else Vector3.LEFT
		rank = (number - 1) >> 1
		if node is MeshInstance3D:
			var size: Vector3 = node.get_aabb().size * home.basis.get_scale().abs()
			radius = clampf(size[size.max_axis_index()] * 0.49, 0.16, 0.36)

@onready var camera: Camera3D = $Camera3D
@onready var whale := $Layout.find_child("AbyssWhale", true, false) as Node3D
@onready var manta := $Layout.find_child("AbyssFish_20", true, false) as Node3D
@onready var jelly := $Layout.find_child("AbyssJelly", true, false) as Node3D
@onready var coral := $Layout.find_child("AbyssCoral", true, false) as Node3D
@onready var feeder := $Layout.find_child("AbyssFeeder", true, false) as Node3D
@onready var prompt: Label = $HUD/Prompt

var host: Node3D
var entrance: Transform3D
var whale_home: Transform3D
var manta_home: Transform3D
var jelly_home: Vector3
var school: Array[Swimmer] = []
var coral_materials: Array[BaseMaterial3D] = []
var coral_base: Array[float] = []
var bubbles := MultiMesh.new()
var velocity := Vector3.ZERO
var clock := 0.0
var food_until := 0.0
var response := 0.0
var carrying := false
var explain_until := 0.0

func _ready() -> void:
	entrance = camera.transform
	whale_home = whale.global_transform
	manta_home = manta.global_transform
	jelly_home = jelly.global_position
	for node in $Layout.find_children("AbyssFish_*", "Node3D", true, false):
		var suffix := String(node.name).trim_prefix("AbyssFish_")
		if suffix.is_valid_int() and node != manta:
			school.append(Swimmer.new(node, suffix.to_int()))
	prepare_school()
	prepare_coral(coral)
	$CoralLight.global_position = coral.global_position + Vector3(0, 0.45, 0.28)
	prepare_bubbles()
	reset_preview()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func reset_preview() -> void:
	camera.transform = entrance
	velocity = Vector3.ZERO
	clock = 0.0
	response = 0.0
	food_until = 0.0
	explain_until = 0.0
	carrying = false
	jelly.global_position = jelly_home
	for fish in school:
		fish.body.global_transform = fish.home
		fish.turn = 0.0
	animate_room(0.0)

func _unhandled_input(event: InputEvent) -> void:
	if host != null: return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera.rotation.y -= event.relative.x * 0.0024
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.0024, -1.45, 1.45)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_H:
				$HUD.visible = not $HUD.visible
			KEY_R:
				reset_preview()
			KEY_F:
				food_until = clock + 9.0
			KEY_E:
				if carrying or jelly_in_reach():
					carrying = not carrying
					explain_until = 0.0
				else:
					explain_until = clock + 2.0

func jelly_in_reach() -> bool:
	var offset := jelly.global_position - camera.global_position
	return offset.length() < 2.5 and offset.normalized().dot(-camera.global_basis.z) > 0.90

func _physics_process(delta: float) -> void:
	if host != null:
		if host.world != 0: return
		clock += delta
		camera.global_transform = host.camera.global_transform
		animate_room(delta)
		return
	clock += delta
	var movement := Vector3.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		movement.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		movement.z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		movement.y = float(Input.is_key_pressed(KEY_SPACE)) - float(Input.is_key_pressed(KEY_CTRL))
	var desired := movement.limit_length().rotated(Vector3.UP, camera.rotation.y) * 2.6
	velocity = velocity.lerp(desired, 1.0 - exp(-5.0 * delta))
	# Resolve axes separately so the camera can slide along larger props.
	for axis in 3:
		var next := camera.position
		next[axis] += velocity[axis] * delta
		for box: AABB in FURNITURE:
			if box.has_point(next):
				next[axis] = camera.position[axis]
				velocity[axis] = 0.0
				break
		camera.position = next.clamp(EYE_MIN, EYE_MAX)
	animate_room(delta)

func animate_room(delta: float) -> void:
	var feeding := clock < food_until
	response = move_toward(response, 1.0 if feeding else 0.0, delta / (4.3 if feeding else 5.7))
	var bloom := smoothstep(0.0, 1.0, response)
	swim(delta, bloom)
	for i in coral_materials.size():
		coral_materials[i].emission_energy_multiplier = coral_base[i] + bloom * 1.15
	$CoralLight.light_energy = 0.12 + 1.35 * bloom
	var target := jelly_home + Vector3.UP * (0.075 * sin(clock * 1.4))
	if carrying:
		target = (camera.global_transform * Vector3(0.42, -0.22, -1.08)).clamp(EYE_MIN, EYE_MAX)
	if host == null:
		jelly.global_position = jelly.global_position.lerp(target, 1.0 - exp(-8.0 * delta))
	else:
		jelly.global_position = host.items.Beacon.global_position
		jelly.visible = host.world == 0
	$JellyLight.global_position = jelly.global_position
	$JellyLight.light_energy = 0.14 + 0.030 * sin(clock * 1.8)
	for i in bubbles.instance_count:
		var h := fmod(i * 1.67 + clock * (0.12 + 0.014 * (i % 9)), 5.88)
		var p := Vector3(sin(i * 11.37) * 4.1 + 0.07 * sin(clock + i), h, cos(i * 4.91) * 4.1)
		var size := (0.005 + 0.0018 * (i % 7)) * smoothstep(0.0, 0.4, minf(h, 5.88 - h))
		bubbles.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), p))
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		prompt.text = "单击画面继续游动"
	elif clock < explain_until:
		prompt.text = "靠近并对准漂浮的水母"
	elif carrying:
		prompt.text = "E  让水母回到原处"
	elif jelly_in_reach():
		prompt.text = "E  拾取水母"
	elif feeding:
		prompt.text = "鱼群正在向投喂器靠拢" if response < 1.0 else "珊瑚亮了起来"
	else:
		prompt.text = ""

func swim(delta: float, bloom: float) -> void:
	# An ellipse keeps the whale behind the window even as it turns at the edges.
	var t := clock * 0.074
	var drift := Vector3(-4.1 * sin(t), 0.16 * sin(2.0 * t), 1.45 * (cos(t) - 1.0))
	var yaw := atan2(-1.45 * sin(t), 4.1 * cos(t))
	var pose := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.036 * sin(clock * 0.67))
	whale.global_transform = Transform3D(pose * whale_home.basis, whale_home.origin + drift)
	# Keep the larger ray in its own high current, even while the small fish feed.
	var a := clock * 0.112
	var ray_drift := Vector3(-2.95 * sin(a) + 1.45 * (1.0 - cos(a)), 0.17 * sin(a * 2.0), cos(a) - 1.0)
	var ray_yaw := atan2(-sin(a), 2.95 * cos(a) - 1.45 * sin(a))
	var bank := Basis(Vector3.UP, ray_yaw) * Basis(Vector3.RIGHT, 0.095 * sin(clock * 0.81))
	manta.global_transform = Transform3D(bank * manta_home.basis, manta_home.origin + ray_drift)
	for i in school.size():
		var fish := school[i]
		# Neighbours follow the same current with a small delay along each formation.
		var wave := clock * 0.21 - fish.rank * 0.115
		var offset := fish.forward * (0.82 * sin(wave))
		offset += Vector3(0.0, 0.11 * sin(wave * 2.2 + i), 0.19 * cos(wave))
		var approach := smoothstep(0.025 * fish.rank, 1.0, bloom)
		fish.target = fish.home.origin.lerp(fish.slot, approach)
		fish.target += offset * smoothstep(0.0, 1.6, clock) * (1.0 - 0.66 * approach)
	space_school()
	for i in school.size():
		var fish := school[i]
		var direction := fish.target - fish.body.global_position
		direction.y = 0.0
		if direction.length_squared() > 0.0000001:
			var course := fish.forward.signed_angle_to(direction.normalized(), Vector3.UP)
			fish.turn = rotate_toward(fish.turn, course, 1.75 * delta)
		var heading := Basis(Vector3.UP, fish.turn + 0.045 * sin(4.8 * clock + i))
		fish.body.global_transform = Transform3D(heading * fish.home.basis, fish.target)

func prepare_school() -> void:
	# The two schools meet at different heights just outside the feeder.
	var centre := Vector3(feeder.global_position.x - 0.85, feeder.global_position.y + 1.48, -5.82)
	for fish in school:
		var layer := -0.39 if fish.forward.x > 0.0 else 0.43
		var stagger := 0.18 * sin(fish.rank * 2.2)
		fish.slot = centre - fish.forward * (0.18 + 0.46 * fish.rank)
		fish.slot += Vector3(0.0, layer + stagger, -0.14 * fish.rank + 0.45 * layer)

func space_school() -> void:
	# Separate neighboring fish in 3D while their paths converge, not just at the end.
	for pass_index in 2:
		for i in school.size():
			var fish := school[i]
			for j in range(i):
				var other := school[j]
				var gap := fish.target - other.target
				var clearance := fish.radius + other.radius + 0.035
				if gap.length_squared() < clearance * clearance:
					var axis := gap.normalized() if not gap.is_zero_approx() else Vector3.UP
					var adjust := axis * (clearance - gap.length()) * 0.5
					fish.target += adjust
					other.target -= adjust
	for fish in school:
		fish.target = fish.target.clamp(Vector3(-4.35, 0.67, -8.1), Vector3(4.35, 5.16, -4.98))

func prepare_coral(node: Node) -> void:
	# Duplicate surfaces so brightening this colony never changes other glass or reefs.
	if node is MeshInstance3D and node.mesh:
		for i in node.mesh.get_surface_count():
			var original := node.get_active_material(i) as BaseMaterial3D
			if not original:
				continue
			var mat := original.duplicate() as BaseMaterial3D
			coral_base.append(mat.emission_energy_multiplier if mat.emission_enabled else 0.0)
			if not mat.emission_enabled or mat.emission == Color.BLACK:
				mat.emission = mat.albedo_color.lerp(Color("ff9566"), 0.48)
			mat.emission_enabled = true
			node.set_surface_override_material(i, mat)
			coral_materials.append(mat)
	for child in node.get_children():
		prepare_coral(child)

func prepare_bubbles() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.63, 0.94, 1.0, 0.29)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sphere.material = material
	bubbles.transform_format = MultiMesh.TRANSFORM_3D
	bubbles.mesh = sphere
	bubbles.instance_count = 80
	$Bubbles.multimesh = bubbles
	$Bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
