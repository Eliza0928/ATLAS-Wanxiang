extends Node3D

const FACES := {
	"calm": preload("res://textures/orbit_diy_robot_face_calm_v005.png"),
	"surprised": preload("res://textures/orbit_diy_robot_face_surprised_v005.png"),
	"focused": preload("res://textures/orbit_diy_robot_face_focused_v005.png"),
	"sleep": preload("res://textures/orbit_diy_robot_face_sleep_v005.png"),
}

@export var idle_animation_enabled := true
var current_expression := "smile"
var _display: MeshInstance3D
var _slot := -1
var _base: StandardMaterial3D
var _material: StandardMaterial3D
var _rng := RandomNumberGenerator.new()
var _auto_expression := true
var _next_blink := 2.4
var _blink_time := -1.0
var _next_glance := 1.1
var _gaze := Vector2.ZERO
var _gaze_target := Vector2.ZERO
var _expression_age := 0.0

func _ready() -> void:
	_display = find_child("FaceDisplay", true, false) as MeshInstance3D
	if not _display: return
	for i in _display.mesh.get_surface_count():
		var mat := _display.get_active_material(i) as StandardMaterial3D
		if mat and "smile" in mat.resource_name.to_lower():
			_slot = i
			_base = mat
			break
	_rng.randomize()
	_next_blink = _rng.randf_range(1.8, 3.2)
	if _slot >= 0: _apply_expression("smile")

func _apply_expression(expression: String) -> void:
	var previous := _display.get_active_material(_slot) as StandardMaterial3D
	_material = _base.duplicate() as StandardMaterial3D
	# Preserve the room's restrained screen emission when swapping expressions.
	if previous:
		_material.emission_energy_multiplier = minf(_material.emission_energy_multiplier, previous.emission_energy_multiplier)
	_material.texture_repeat = false
	if expression == "off":
		_material.albedo_texture = null
		_material.albedo_color = Color.from_string("020608", Color.BLACK)
		_material.emission_enabled = false
	elif expression != "smile":
		_material.albedo_texture = FACES[expression]
		_material.emission_texture = FACES[expression]
	_display.set_surface_override_material(_slot, _material)
	current_expression = expression

func set_expression(expression: String) -> bool:
	if _slot < 0 or (expression != "smile" and expression != "off" and not FACES.has(expression)):
		return false
	_auto_expression = false
	_blink_time = -1.0
	_expression_age = 0.0
	_apply_expression(expression)
	return true

func resume_idle() -> void:
	if _slot < 0: return
	_auto_expression = true
	_expression_age = 0.0
	_next_blink = 1.8
	_blink_time = -1.0
	_apply_expression("smile")

func blink() -> void:
	if current_expression not in ["off", "sleep"] and _blink_time < 0.0:
		_blink_time = 0.0

func _process(delta: float) -> void:
	if not idle_animation_enabled or _slot < 0 or not is_visible_in_tree(): return
	# Parent room may install instance-local lighting overrides after _ready.
	_material = _display.get_active_material(_slot) as StandardMaterial3D
	if _material == null or current_expression in ["off", "sleep"]: return
	_expression_age += delta
	_next_blink -= delta
	_next_glance -= delta
	if _next_glance <= 0.0:
		_gaze_target = Vector2.ZERO if _rng.randf() < .45 else Vector2(_rng.randf_range(-.018,.018), _rng.randf_range(-.006,.006))
		_next_glance = _rng.randf_range(2.0,4.5)
	_gaze = _gaze.lerp(_gaze_target, 1.0-exp(-delta*5.0))
	if _next_blink <= 0.0 and _blink_time < 0.0: blink()
	var openness := 1.0
	if _blink_time >= 0.0:
		_blink_time += delta
		if _blink_time < .065:
			openness = lerpf(1.0,.055,smoothstep(0.0,.065,_blink_time))
		elif _blink_time < .10:
			openness = .055
			# Swap artwork while eyes are closed, avoiding a visible hard cut.
			if _auto_expression and _expression_age > 7.0:
				_apply_expression("calm" if current_expression == "smile" else "smile")
				_expression_age = 0.0
		elif _blink_time < .23:
			openness = lerpf(.055,1.0,smoothstep(.10,.23,_blink_time))
		else:
			_blink_time = -1.0
			_next_blink = _rng.randf_range(2.8,5.2)
	# Face artwork only: status strip lives on a separate material surface.
	var scale_y := 1.0 / openness
	_material.uv1_scale = Vector3(1.0,scale_y,1.0)
	_material.uv1_offset = Vector3(-_gaze.x,.45*(1.0-scale_y)-_gaze.y*scale_y,0.0)
