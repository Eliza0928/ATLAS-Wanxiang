extends Node3D
## One short-lived response in world space. Coordinates inside the rig are
## measured in object widths. The placement holder and its tray never move.
const DURATION := [2.6, 2.7, 3.25, 3.0, 2.85, 2.8, 2.35, 2.45, 3.2, 1.15]
const COLORS := ["ffd077", "ffb5cc", "ffdb85", "9effbb", "ffefd5", "81edff", "87eaff", "ffdc86", "8fd9ff", "ffe491"]
var _kind := -1
var _time := 0.0
var _size := 1.0
var _half := 0.45
var _rig: Node3D
var _model: Node3D
var _rest: Transform3D
var _lamp: OmniLight3D
var _parts: Array[MeshInstance3D] = []
var _sphere := SphereMesh.new()
var _hoop := TorusMesh.new()
var _tone: AudioStreamWAV


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_process(false)
	_sphere.radius = 1
	_sphere.height = 2
	_sphere.radial_segments = 12
	_sphere.rings = 6
	_hoop.inner_radius = 0.96
	_hoop.outer_radius = 1.04
	_hoop.rings = 48
	_hoop.ring_segments = 6


func reset() -> void:
	set_process(false)
	if is_instance_valid(_model):
		_model.transform = _rest
	_model = null
	if is_instance_valid(_rig):
		_rig.free()
	_parts.clear()
	_rig = null
	_lamp = null
	_kind = -1


func _exit_tree() -> void:
	if is_instance_valid(_model):
		_model.transform = _rest


func play(kind: int, point: Vector3, span: float, prop: Node3D = null) -> void:
	reset()
	if kind < 0 or kind >= DURATION.size() or not is_inside_tree():
		return
	_kind = kind
	_time = 0.0
	_size = clampf(span, 0.12, 0.8)
	_half = 0.38
	if is_instance_valid(prop) and prop.get_child_count() > 0:
		_model = prop.get_child(0) as Node3D
		if _model:
			_rest = _model.transform
			_half = float(prop.get_meta("height", span)) / (2.0 * _size)
	_rig = Node3D.new()
	add_child(_rig)
	_rig.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * _size), point)
	var glow := Color(COLORS[kind])
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = glow
	paint.emission_enabled = true
	paint.emission = glow
	paint.emission_energy_multiplier = 0.9 if kind != 4 else 0.1
	var accent := paint.duplicate() as StandardMaterial3D
	accent.albedo_color = Color("ffe597") if kind in [3, 8] else Color.WHITE
	accent.emission = accent.albedo_color
	var count: int = [12, 12, 18, 16, 24, 16, 12, 12, 7, 20][kind]
	for i in count:
		var part := MeshInstance3D.new()
		var ring := (kind in [0, 1] and i < 2) or (kind == 6 and i < 3) or (kind == 8 and i < 3)
		part.mesh = _hoop if ring else _sphere
		part.material_override = accent if (i % 3 == 2 and kind != 4) else paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rig.add_child(part)
		_parts.append(part)
	if kind in [0, 1, 8]:
		_lamp = OmniLight3D.new()
		_lamp.light_color = glow
		_lamp.omni_range = _size * 3.8
		_lamp.position.y = 0.48
		_rig.add_child(_lamp)
	chime(kind,point)
	_animate(0.0)
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	if _time >= DURATION[_kind] or not is_instance_valid(_rig):
		reset()
		return
	_animate(_time / DURATION[_kind])


func _put(index: int, offset: Vector3, dimensions: Vector3, opacity: float, axes := Basis.IDENTITY) -> void:
	var part := _parts[index]
	part.visible = opacity > 0.01
	if part.visible:
		part.transform = Transform3D(axes * Basis.from_scale(dimensions.max(Vector3.ONE * 0.0001)), offset)
		part.transparency = 1.0 - clampf(opacity, 0.0, 1.0)


func _animate(t: float) -> void:
	var fade := smoothstep(0.0, 0.09, t) * (1.0 - smoothstep(0.77, 1.0, t))
	var lift := smoothstep(0.0, 0.21, t) * (1.0 - smoothstep(0.79, 1.0, t))
	var camera := get_viewport().get_camera_3d()
	var view := camera.global_basis if camera else Basis.IDENTITY
	if _lamp:
		_lamp.light_energy = fade * _size * _size * (1.8 + 0.25 * sin(t * 15.0))
	if is_instance_valid(_model):
		var pivot := Vector3.UP * _half * _size
		var rot := Basis.IDENTITY
		var move := Vector3.ZERO
		match _kind:
			2:
				var flip := smoothstep(0.04, 0.34, t) + smoothstep(0.66, 0.96, t)
				rot = Basis(Vector3.BACK, PI * flip)
				move.y = lift * 0.24
			3:
				rot = Basis.from_scale(Vector3(1.0, 1.0 + lift * 0.18, 1.0))
				pivot = Vector3.ZERO
			4:
				move.y = 0.32 * lift
				rot = Basis(Vector3.FORWARD, 0.23 * lift * sin(t * PI))
			5:
				move = Vector3(sin(t * TAU) * 0.08, 0.14 + 0.045 * sin(4.0 * PI * t), 0) * lift
				rot = Basis(Vector3.BACK, 0.09 * sin(t * TAU) * lift)
		_model.transform = Transform3D(rot, pivot - rot * pivot + move * _size) * _rest
	match _kind:
		0, 1: _lantern(t, fade)
		2: _sand(t, fade)
		3: _bloom(t, fade)
		4: _steam(t, fade, lift)
		5: _bubbles(t, fade)
		6: _rain(t, fade)
		7: _melody(t, fade, view)
		8: _planets(t, fade)
		9: _shine(t, fade, view)


func _lantern(t: float, fade: float) -> void:
	for i in 2:
		var u := fposmod(t * 2.0 + i * 0.5, 1.0)
		_put(i, Vector3.UP * (u * 0.75 - 0.26), Vector3.ONE * (0.4 + u * 0.53), fade * sin(u * PI) * 0.44)
	for i in range(2, _parts.size()):
		var a := i * TAU / 10.0 + t * TAU
		var wave := sin(3.0 * a + 6.0 * t)
		var d := 0.52 + 0.09 * wave
		var p := Vector3(cos(a) * d, 0.24 + 0.19 * wave, sin(a) * d)
		if _kind == 1:
			p = Vector3(cos(a) * d, 0.16 + sin(a) * d, cos(a * 3.0) * 0.25)
		_put(i, p, Vector3.ONE * (0.028 + wave * 0.012), fade)


func _sand(t: float, fade: float) -> void:
	for i in _parts.size():
		var u := fposmod(t * 2.8 + i / 18.0, 1.0)
		var a := i * 2.4 + t * 4.0
		var d := 0.06 + 1.8 * pow(u - 0.5, 2)
		_put(i, Vector3(cos(a) * d, 0.88 - u * 1.1, sin(a) * d), Vector3(0.02, 0.035, 0.02), fade * sin(PI * u))


func _bloom(t: float, fade: float) -> void:
	for i in 8:
		var a := i * 2.4
		var axis := Basis(Vector3.UP, a) * Basis(Vector3.BACK, -0.64 - 0.19 * sin(t * TAU + a))
		var root := Vector3(cos(a), 0, -sin(a)) * 0.16 + Vector3.UP * (_half * 0.64)
		var growth := smoothstep(i * 0.036, 0.31 + i * 0.036, t) * fade
		var length := (0.34 + 0.1 * cos(a)) * growth
		_put(i * 2, root + axis.y * length * 0.5, Vector3(0.064 * growth, length * 0.55, 0.027), growth, axis)
		_put(i * 2 + 1, root + axis.y * length, Vector3.ONE * 0.056 * growth, growth)


func _steam(t: float, fade: float, lift: float) -> void:
	var base := _half + (lift * 0.32 if is_instance_valid(_model) else 0.0)
	for i in _parts.size():
		var u := fposmod(t * 1.86 + (i % 8) / 8.0 + 0.21 * floorf(i / 8.0), 1.0)
		var phase := floorf(i / 8.0) * TAU / 3.0 + u * 5.5 - t * 4.3
		var d := 0.07 + 0.08 * u
		var pos := Vector3(d * cos(phase), base + u * 1.04, d * sin(phase))
		_put(i, pos, Vector3(0.065, 0.115, 0.064) * (0.65 + u), fade * sin(u * PI) * 0.33)


func _bubbles(t: float, fade: float) -> void:
	for i in 8:
		var u := fposmod(t * 1.7 + i / 8.0, 1.0)
		var a := i * 2.4 + u * 2.6
		var p := Vector3(0.4 * cos(a), -0.24 + u * 1.4, 0.4 * sin(a))
		var d := 0.045 + 0.021 * cos(i * 4.0)
		_put(i * 2, p, Vector3.ONE * d, fade * 0.36 * sin(PI * u))
		_put(i * 2 + 1, p + Vector3(0.4, 0.6, 0.43) * d, Vector3.ONE * d * 0.28, fade * sin(PI * u))


func _rain(t: float, fade: float) -> void:
	for i in 3:
		var u := fposmod(t * 1.65 + i / 3.0, 1.0)
		_put(i, Vector3.UP * 0.02, Vector3.ONE * (0.07 + 0.68 * u), fade * (1.0 - u))
	for i in range(3, _parts.size()):
		var u := fposmod(t * 2.6 + i * 0.27, 1.0)
		var a := i * 2.4
		var p := Vector3(cos(a) * u * 0.52, u * (1.0 - u) * 2.1, sin(a) * u * 0.52)
		_put(i, p, Vector3(0.022, 0.054, 0.022), fade * sin(PI * u))


func _melody(t: float, fade: float, view: Basis) -> void:
	for i in 4:
		var u := fposmod(t * 1.22 + i * 0.25, 1.0)
		var axes := view * Basis(Vector3.BACK, 0.22 * sin(i + 5.0 * u))
		var p := Vector3.UP * (u * 0.97 + 0.14) + view.x * (0.28 * sin(u * 4.2 + i * 2.0))
		var strength := fade * sin(PI * u)
		_put(i * 3, p, Vector3(0.071, 0.046, 0.03), strength, axes)
		_put(i * 3 + 1, p + axes * Vector3(0.057, 0.106, 0), Vector3(0.016, 0.127, 0.012), strength, axes)
		_put(i * 3 + 2, p + axes * Vector3(0.096, 0.20, 0), Vector3(0.058, 0.028, 0.013), strength, axes * Basis(Vector3.BACK, -0.42))


func _planets(t: float, fade: float) -> void:
	var center := Vector3.UP * 0.52
	_put(6, center, Vector3.ONE * 0.093, fade)
	for i in 3:
		var d := 0.31 + 0.17 * i
		var axis := Basis(Vector3.UP, i * 2.2) * Basis(Vector3.RIGHT, 0.32 + i * 0.33)
		_put(i, center, Vector3.ONE * d, fade * 0.43, axis)
		var a := t * TAU * (1.62 - 0.35 * i) + i * 2.1
		_put(i + 3, center + axis * Vector3(cos(a), 0, sin(a)) * d, Vector3.ONE * (0.046 + i * 0.017), fade)


func _shine(t: float, fade: float, view: Basis) -> void:
	for i in 10:
		var a := i * 2.4
		var p := Vector3(cos(a), 0.32, sin(a)) * (0.15 + 0.5 * t) + Vector3.UP * (t * 0.9 - t * t * 0.34)
		var d := (0.06 + 0.04 * sin(10.0 * t + a)) * fade
		_put(i * 2, p, Vector3(0.014, d, 0.014), fade, view)
		_put(i * 2 + 1, p, Vector3(d * 0.73, 0.014, 0.014), fade, view)


func chime(kind: int, point: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _tone:
		var samples := PackedByteArray()
		samples.resize(11025 * 2)
		for i in 11025:
			var t := i / 22050.0
			var angle := t * TAU * 660
			var wave := sin(angle) + 0.42 * sin(1.5 * angle) + 0.23 * sin(2.03 * angle)
			var envelope := smoothstep(0.0, 0.007, t) * exp(-9.5 * t) * (1.0 - smoothstep(0.38, 0.5, t))
			samples.encode_s16(i * 2, int(wave * envelope * 16500))
		_tone = AudioStreamWAV.new()
		_tone.format = AudioStreamWAV.FORMAT_16_BITS
		_tone.mix_rate = 22050
		_tone.data = samples
	var sound := AudioStreamPlayer3D.new()
	sound.stream = _tone
	sound.pitch_scale = [0.83, 1.0, 0.75, 1.25, 1.12, 1.5, 1.33, 0.67, 0.56, 1.67][kind]
	sound.volume_db = -15.0
	sound.unit_size = 1.6
	sound.max_distance = 5.0
	if AudioServer.get_bus_index("Garden") >= 0:
		sound.bus = "Garden"
	add_child(sound)
	sound.global_position = point
	sound.finished.connect(sound.queue_free)
	sound.play()
