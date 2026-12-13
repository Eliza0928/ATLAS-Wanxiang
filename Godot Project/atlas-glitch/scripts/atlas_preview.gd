extends SubViewportContainer
## A private turntable so studio lighting never changes the resident's room.

var _stage := SubViewport.new()
var _lens := Camera3D.new()
var _contact := MeshInstance3D.new()
var _piece: Node3D
var _dragging := false
var _rest := 0.0
var _zoom := 1.0
var _height := 1.0


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_2X
	_stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_stage)
	var studio := Environment.new()
	studio.background_mode = Environment.BG_COLOR
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color = Color("#c7e6ff")
	studio.ambient_light_energy = 0.24
	studio.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	studio.tonemap_exposure = 0.82
	_lens.environment = studio
	_lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	_stage.add_child(_lens)
	_light(Vector3(-55, -32, 0), Color("#ffe7c9"), 0.83)
	_light(Vector3(-22, 114, 0), Color("#81dfff"), 1.07)
	_disc(0.59, 0.065, -0.045, Color("#264b5b"), 0.36)
	_disc(0.59, 0.012, -0.010, Color("#d5b778"), 0.58)
	_disc(0.575, 0.012, -0.006, Color("#284655"), 0.12)
	_add_contact()
	resized.connect(_frame)
	visibility_changed.connect(_stop_drag)


func _light(orientation: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = orientation
	light.light_color = color
	light.light_energy = energy
	light.light_specular = 0.46
	_stage.add_child(light)


func _disc(radius: float, height: float, y: float, color: Color, metal: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.height = height
	mesh.bottom_radius = radius
	mesh.top_radius = radius
	mesh.radial_segments = 96
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.metallic = metal
	finish.roughness = 0.41
	mesh.material = finish
	var disc := MeshInstance3D.new()
	disc.mesh = mesh
	disc.position.y = y
	_stage.add_child(disc)


func _add_contact() -> void:
	# Keep each piece grounded without allocating a shadow map per preview.
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.56, 0.81, 1.0])
	ramp.colors = PackedColorArray([
		Color(0, 0, 0, 0.88), Color(0, 0, 0, 0.61), Color(0, 0, 0, 0.13), Color(0, 0, 0, 0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var finish := StandardMaterial3D.new()
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.albedo_texture = texture
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE
	mesh.material = finish
	_contact.mesh = mesh
	_contact.position.y = 0.001
	_stage.add_child(_contact)


func display(factory: RefCounted, item: Dictionary) -> void:
	if _piece:
		_piece.free()
	_piece = factory.build(item, 1.0)
	if not _piece:
		return
	_stage.add_child(_piece)
	_height = _piece.get_meta("height")
	_contact.scale = Vector3.ONE * [0.98, 1.14, 0.75, 0.69, 0.72, 0.67][int(item.kind)]
	var turn := 62.0 if int(item.kind) == 4 else -18.0
	_piece.rotation.y = deg_to_rad(float(item.get("angle", 0)) + turn)
	_zoom = 1.0
	_rest = 0.6
	_frame()


func _frame() -> void:
	if size.x < 1 or size.y < 1:
		return
	var target := Vector3.UP * (_height * 0.50 - 0.085)
	_lens.position = target + Vector3(0.0, 1.4, 4.7)
	_lens.rotation.x = -atan2(1.4, 4.7)
	_lens.size = maxf(_height + 0.49, 1.46 * size.y / size.x) / _zoom


func _process(delta: float) -> void:
	if not _piece or not is_visible_in_tree() or _dragging:
		return
	_rest = maxf(_rest - delta, 0.0)
	if _rest <= 0.0:
		_piece.rotate_y(delta * 0.19)


func _stop_drag() -> void:
	_dragging = false
	mouse_default_cursor_shape = Control.CURSOR_DRAG


func _gui_input(event: InputEvent) -> void:
	if not _piece:
		return
	if event is InputEventMouseMotion and _dragging:
		_piece.rotate_y(event.relative.x * 0.014)
		accept_event()
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			_rest = 2.5
			mouse_default_cursor_shape = Control.CURSOR_MOVE if _dragging else Control.CURSOR_DRAG
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step := 0.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.12
			_zoom = clampf(_zoom + step, 0.76, 1.68)
			_frame()
			accept_event()
