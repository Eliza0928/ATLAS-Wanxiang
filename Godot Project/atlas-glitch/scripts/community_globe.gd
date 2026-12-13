extends Control
## Quiet points are other residences. Only the three featured habitats respond.
signal selected(room: int)
const ROOM_NAMES := ["深海共生舱","轨道观星站","云端花园"]
const ACCENTS := [Color("#35d9e5"),Color("#ffa650"),Color("#b2e970")]
const SITES := [Vector2(114,185),Vector2(243,89),Vector2(267,252)]
var angle := 0.0
var particles := MultiMeshInstance2D.new()
var motion := ShaderMaterial.new()
var current := 0
var sites: Array[Button] = []

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_particles()
	resized.connect(func(): particles.position = size*.5)
	for i in SITES.size():
		var button := Button.new()
		button.flat = true
		button.size = Vector2(42,42)
		button.position = SITES[i] - button.size * .5
		button.tooltip_text = ROOM_NAMES[i]
		button.accessibility_name = ROOM_NAMES[i]
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal","pressed","hover","focus"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		add_child(button)
		sites.append(button)
		button.draw.connect(_draw_site.bind(i))
		button.pressed.connect(func(): select(i))
		button.mouse_entered.connect(button.queue_redraw)
		button.mouse_exited.connect(button.queue_redraw)
		button.focus_entered.connect(button.queue_redraw)
		button.focus_exited.connect(button.queue_redraw)

func select(room: int):
	current = room
	for site in sites: site.queue_redraw()
	selected.emit(room)

func _draw_site(i: int):
	var site := sites[i]
	var center := site.size * .5
	var color: Color = ACCENTS[i]
	site.draw_circle(center,16,Color(color,.13),true,-1,true)
	site.draw_circle(center,10,Color(color,.34),true,-1,true)
	site.draw_circle(center,5,color,true,-1,true)
	site.draw_circle(center,2,Color.WHITE,true,-1,true)
	if i == current or site.has_focus() or site.is_hovered():
		site.draw_arc(center,18,0,TAU,48,color,1.6,true)

func _draw():
	var center := size * .5
	draw_circle(center,177,Color("#0b1520"),true,-1,true)

func _build_particles():
	# One instanced draw for the room cloud. Custom data stores longitude, latitude and size.
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2,2)
	var cloud := MultiMesh.new()
	cloud.transform_format = MultiMesh.TRANSFORM_2D
	cloud.use_custom_data = true
	cloud.mesh = mesh
	cloud.instance_count = 5700
	cloud.custom_aabb = AABB(Vector3(-180,-180,-1),Vector3(360,360,2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 257268
	for i in cloud.instance_count:
		cloud.set_instance_transform_2d(i,Transform2D.IDENTITY)
		cloud.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),1))
	motion.shader = preload("res://shaders/community_globe.gdshader")
	particles.multimesh = cloud
	particles.material = motion
	particles.position = size*.5
	add_child(particles)

func _process(delta: float):
	if not is_visible_in_tree(): return
	angle = fmod(angle + delta*.19, TAU)
	motion.set_shader_parameter("angle", angle)
	for i in sites.size():
		var local: Vector2 = (SITES[i]-size*.5).rotated(-.13) / 170.
		var radius := sqrt(1.-local.y*local.y)
		var longitude := asin(local.x/radius) + angle
		var projected := Vector2(radius*sin(longitude), local.y).rotated(.13)
		sites[i].position = size*.5 + projected*170. - sites[i].size*.5
