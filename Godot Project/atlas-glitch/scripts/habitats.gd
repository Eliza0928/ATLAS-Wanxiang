extends Node3D

const Frame = preload("res://scripts/memory_frame.gd")
const Journey = preload("res://scripts/home_journey.gd")
const Art = preload("res://scripts/atlas_art.gd")
var journey_strip := Control.new()
var journey_stamps := [false,false,false]
var journey_notice: Label
var notice_tween: Tween
var room_since := 0.0
enum Story { FIND, CARRY, LINKED, READ }
var story := Story.FIND
var robot_companion: CharacterBody3D
var _jump_requested := false
var orbit_cleanup: Node3D
var orbit_save_path := "user://orbit_cleanup_v001.json"
var abyss_save_path := "user://abyss_ocean_v006.json"
var objective: Label
var marker := Label3D.new()
var projection := Frame.new()
var photo := Frame.new()
var photo_mount := Transform3D(Basis(Vector3.UP, PI), Vector3(-.8, 1.5, 3.55))
var flipped := false
var turning := false
var tried_gravity := false

const HERO = preload("res://scripts/player_character.gd")
const TIDES = preload("res://shaders/tides.gdshader")
const NAMES = {
	"Beacon":["发光水母","能源灯"],
	"Bed":["贝壳床","睡眠舱"], "Desk":["标本工作台","驾驶模拟器"],
	"Arcade":["珊瑚游戏屏","街机"], "Fitness":["贝壳单车","跑步机"],
	"Hatch":["舱门","舱门"], "Storage":["珍藏柜","储物柜"],
	"Lounge":["贝壳沙发","磁悬浮休闲椅"], "Seat":["工作椅","高背蛋椅"], "Rotor":["水流叶轮","通风扇"]
}
const REPLACED_ORBIT_PROPS := ["Bed", "Desk", "Seat", "Lounge", "Fitness"]
var furnishing_bodies: Array[Array] = [[], []]
const ORBIT_TERMINAL := Vector3(-2.85, 0, 4.0)
const ORBIT_ENTRY := Vector3(2.25, 0.9, 3.75)
const ABYSS_ENTRY := Vector3(2.25, 0.9, 3.65)
var cockpit: Node3D
var canopy_animation: AnimationPlayer
var canopy_body: StaticBody3D
var canopy_open := false
var seated := false
var sleep_pod: Node3D
var sleep_animation: AnimationPlayer
var sleep_lid_open := false
var resting := false
var saved_bed_third := false
var screens: Array[StaticBody3D] = []
var rooms: Array[Node3D] = []
var pieces := [{},{}]
var items := {}
var player := CharacterBody3D.new()
var avatar: Node3D
var camera := Camera3D.new()
var eden_update: Node3D
var wrist_save_path := "user://atlas_wrist_v001.cfg"
var wrist_terminal
var residents
var resident_save_path := "user://atlas_residents_v001.json"
var garden_market
var market_save_path := "user://garden_market_v001.cfg"
var room_selector: CanvasLayer
var pause_menu
var shared_bodies: Array[StaticBody3D] = []
var abyss_flooded := true
var dry_environment: Environment
var abyss_update: Node3D
var main_environment: WorldEnvironment
var env := Environment.new()
var lamps: Array[OmniLight3D] = []
var orbit_ceiling_lamps: Array[SpotLight3D] = []
var sparks := MultiMeshInstance3D.new()
var room_help: Label
var glass_hint: Label
var expanded_help := false
var hud: Label
var prompt: Label
var reticle: Label
var world := 0
var third := false
var magnet := false
var hourglasses: Array[Node3D] = []
var reversed_gravity := false
var replay_view := false
var magnetic_hourglass: Node3D
var hourglass_grip: BoneAttachment3D
var magnet_approaching := false
var magnet_up := Vector3.UP
var surface_frame := Basis.IDENTITY
var camera_frame := Basis.IDENTITY
var magnet_anchor := Vector3.ZERO
var held := ""
var focus := ""
const ORBIT_GAZE := .222
var yaw := ORBIT_GAZE
var pitch := 0.0
var clock := 0.0
var stride := 0.0
@onready var window_accents: Node3D = $OrbitWindowVista/WindowAccents
var dim_by_room := [false, false, false]
var dim: bool:
	get: return dim_by_room[world]
	set(value): dim_by_room[world] = value
var spinning := true
var opened := false
var playing := true
var message := ""
var until := 0.0
var view := Basis.IDENTITY
var eye := Vector3.ZERO

var storage: StaticBody3D
var storage_home := 0.0

func _ready():
	for i in 2:
		var room: Node3D = [$Abyss,$Orbit][i]
		rooms.append(room)
		for mesh in room.get_children():
			var id := str(mesh.name).get_slice("_",0)
			if id in ["Explorer", "Weight"] or (i == 1 and (id in REPLACED_ORBIT_PROPS or id in ["Hull", "Decor"])):
				mesh.queue_free()
				continue
			pieces[i][id] = mesh
			if i == 0 and id == "Hull":
				var water := ShaderMaterial.new()
				water.shader = TIDES
				mesh.material_overlay = water
	var shell := $OrbitShell
	shell.reparent(rooms[1], false)
	for panel in shell.get_children():
		if panel.get_meta("solid", false):
			furnishing_bodies[1].append(solid("Hull", panel.position, panel.mesh.size))
	# Transparent pressure glazing is flush with the front opening.
	furnishing_bodies[1].append(solid("Hull", Vector3(0,2.8,-4.55), Vector3(8.4,5.6,.10)))
	var exterior := Node3D.new()
	rooms[1].add_child(exterior)
	pieces[1].Satellite.queue_free()
	pieces[1].erase("Satellite")
	var spaceship := Node3D.new()
	spaceship.set_script(load("res://scripts/orbit_spaceship.gd"))
	rooms[1].add_child(spaceship)
	pieces[1].Stars.hide()
	exterior.rotation.y = -PI / 2
	pieces[1].Planet.hide()
	var vista: Node3D = $OrbitWindowVista
	vista.reparent(rooms[1], false)
	pieces[1].Planet = vista.get_node("Earth")
	pieces[1].Arcade.position = ORBIT_TERMINAL
	pieces[1].Arcade.rotation.y = PI
	pieces[1].Hatch.position = Vector3(2.25,0,4.57)
	pieces[1].Hatch.hide()
	pieces[1].Hatch.rotation.y = PI
	pieces[1].Rotor.position = Vector3(-4.23,4.65,-2.65)
	pieces[1].Rotor.rotation = Vector3(0,PI/2,0)
	for s in [-1,1]:
		furnishing_bodies[0].append(solid("Hull", Vector3(s*4.6,3,0),Vector3(.2,6,9)))
		furnishing_bodies[0].append(solid("Hull", Vector3(0,3,s*4.6),Vector3(9,6,.2)))
		furnishing_bodies[0].append(solid("Hull", Vector3(0,3+s*3.1,0),Vector3(9,.2,9)))
	for id in NAMES:
		var mesh: MeshInstance3D = pieces[0][id]
		if id == "Beacon":
			var body := RigidBody3D.new()
			body.name = id
			add_child(body)
			items[id] = body
			# Clear both the cockpit collider and the sight line to the glass.
			body.position = Vector3(-.52,1.29,.50)
			body.continuous_cd = true
			body.can_sleep = false
			body.collision_layer = 2
			body.collision_mask = 7
			var shape := SphereShape3D.new()
			shape.radius = .28
			collider(body,shape)
			for i in 2:
				var obj: Node3D = pieces[i][id]
				obj.reparent(body,false)
				obj.position = Vector3.ZERO
		elif id in ["Arcade", "Hatch", "Rotor"]:
			for i in 2:
				var part: MeshInstance3D = pieces[i][id]
				var bounds := part.transform * part.get_aabb()
				if i == 1 and id == "Hatch": bounds = AABB(Vector3(1.5,0,4.51),Vector3(1.5,2.5,.12))
				var body := solid(id, bounds.get_center(), bounds.size)
				furnishing_bodies[i].append(body)
				if id == "Arcade": screens.append(body)
		elif id in REPLACED_ORBIT_PROPS:
			var bounds := mesh.get_aabb()
			furnishing_bodies[0].append(solid(id,mesh.position+bounds.get_center(),bounds.size))
		else:
			var bounds := mesh.get_aabb().merge(pieces[1][id].get_aabb())
			solid(id,mesh.position+bounds.get_center(),bounds.size)
	var furnishings := $OrbitFurnishings
	furnishings.reparent(rooms[1], false)
	for prop in furnishings.get_children():
		if prop.name == "Robot":
			robot_companion = load("res://scripts/orbit_robot_follow.gd").new()
			robot_companion.game = self
			prop.add_child(robot_companion)
			continue
		if prop.name == "SleepPod":
			sleep_pod = prop
			sleep_animation = prop.find_children("*","AnimationPlayer",true,false)[0]
			for part: MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
				var surface := AnimatableBody3D.new()
				surface.sync_to_physics = false
				surface.set_meta("id","OrbitBed")
				part.add_child(surface)
				var shape: ConcavePolygonShape3D = part.mesh.create_trimesh_shape()
				shape.backface_collision = true
				collider(surface,shape)
				furnishing_bodies[1].append(surface)
			continue
		if prop.name == "FlightSimulator":
			cockpit = prop
			canopy_animation = cockpit.find_children("*", "AnimationPlayer", true, false)[0]
			var keel := solid("Cockpit", cockpit.to_global(Vector3(0,.44,0)), Vector3(1.64,.88,2.46))
			furnishing_bodies[1].append(keel)
			canopy_body = solid("Cockpit", cockpit.to_global(Vector3(0,1.33,-.21)), Vector3(1.30,.9,1.79))
			continue
		var bounds := AABB()
		for part: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
			var local: Transform3D = prop.global_transform.affine_inverse() * part.global_transform
			var part_bounds: AABB = local * part.get_aabb()
			bounds = bounds.merge(part_bounds) if bounds.has_volume() else part_bounds
		var body := solid(prop.get_meta("action", ""), prop.to_global(bounds.get_center()), bounds.size)
		body.basis = prop.global_basis
		furnishing_bodies[1].append(body)
	player.collision_layer = 4
	player.collision_mask = 1
	add_child(player)
	var capsule := CapsuleShape3D.new()
	capsule.radius = .31
	capsule.height = 1.74
	collider(player,capsule)
	player.position = Vector3(ORBIT_ENTRY.x, .875, ORBIT_ENTRY.z)
	avatar = HERO.new()
	player.add_child(avatar)
	hourglass_grip = BoneAttachment3D.new()
	avatar.skeleton.add_child(hourglass_grip)
	hourglass_grip.bone_name = "LeftHandMiddle1"
	magnetic_hourglass = preload("res://models/orbit_magnetic_hourglass_v001.glb").instantiate()
	add_child(magnetic_hourglass)
	magnetic_hourglass.hide()
	add_child(camera)
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = 62.0
	camera.near = .035
	camera.current = true
	lighting()
	soften_orbit_accents()
	preload("res://scripts/orbit_art.gd").setup(self)
	interface()
	setup_memory()
	setup_abyss_update()
	setup_eden_update()
	for i in 2:
		var glass := preload("res://scripts/eden_hourglass.gd").new()
		rooms[i].add_child(glass)
		# Keep the glass within reach without a steep pitch during the gravity roll.
		glass.setup(null, Vector3(1.04, 1.14, 1.65) if i == 1 else Vector3(1.03, 1.34, 1.70))
		hourglasses.append(glass)
	hourglasses.append(eden_update.hourglass)
	room_selector=load("res://scripts/room_selector.gd").new()
	room_selector.game=self
	add_child(room_selector)
	wrist_terminal = preload("res://scripts/wrist_terminal.gd").new()
	add_child(wrist_terminal)
	garden_market = preload("res://scripts/garden_market.gd").new()
	garden_market.save_path = market_save_path
	add_child(garden_market)
	preload("res://scripts/atlas_abyss_sync.gd").install(self)
	preload("res://scripts/atlas_eden_sync.gd").install(self)
	preload("res://scripts/atlas_interior_finish.gd").install(self)
	preload("res://scripts/station_props.gd").install(self)
	preload("res://scripts/station_tiles.gd").install(self)
	switch_to(1)
	var orbit_fx := Node3D.new()
	orbit_fx.set_script(load("res://scripts/orbit_fx.gd"))
	add_child(orbit_fx)
	orbit_cleanup = load("res://scripts/orbit_cleanup.gd").new()
	add_child(orbit_cleanup)
	for i in 3: journey_stamps[i] = Journey.completed(self,i)
	if journey_stamps.count(true) == 3: display_seal()
	pause_menu = preload("res://scripts/pause_menu.gd").new()
	add_child(pause_menu)
	residents = preload("res://scripts/atlas_residents.gd").new()
	add_child(residents)
	update_camera()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("ATLAS ready: ",rooms.size()," rooms, journey ",journey_stamps.count(true),"/3")

func collider(body,shape):
	var c := CollisionShape3D.new()
	c.shape = shape
	body.add_child(c)

func solid(id,pos,size) -> StaticBody3D:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = pos
	body.set_meta("id",id)
	if id=="Storage":
		storage = body
		storage_home = pos.x
	var box := BoxShape3D.new()
	box.size = size
	collider(body,box)
	return body

func soften_orbit_accents() -> void:
	# Keep imported materials unchanged; each room instance gets its own overrides.
	var targets: Array[Node] = [rooms[1].get_node("OrbitShell"), rooms[1].get_node("OrbitFurnishings"), pieces[1].Arcade]
	for target in targets:
		var meshes := target.find_children("*", "MeshInstance3D", true, false)
		if target is MeshInstance3D: meshes.append(target)
		for mesh: MeshInstance3D in meshes:
			if mesh.mesh == null: continue
			var ceiling_strip := "CeilingBand" in mesh.name
			for surface in mesh.mesh.get_surface_count():
				var base := mesh.get_active_material(surface) as StandardMaterial3D
				if base == null or not base.emission_enabled: continue
				var peak := maxf(base.emission.r, maxf(base.emission.g, base.emission.b))
				if peak <= 0: continue
				var cap := 1.1 if ceiling_strip else .24
				var paint := base.duplicate() as StandardMaterial3D
				paint.emission_energy_multiplier = minf(base.emission_energy_multiplier, cap / peak)
				mesh.set_surface_override_material(surface, paint)

func lighting():
	var we := WorldEnvironment.new()
	main_environment = we
	we.environment = env
	add_child(we)
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = .52
	env.ssao_intensity = 2.0
	env.ssao_power = 1.5
	env.ssao_light_affect = .45
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.048
	env.adjustment_saturation = .98
	env.ssao_detail = .65
	env.glow_enabled = true
	env.glow_intensity = .65
	for pos in [Vector3(-2,4.5,1),Vector3(2.5,4,-1),Vector3(0,2,-3),Vector3.ZERO]:
		var l := OmniLight3D.new()
		lamps.append(l)
		if lamps.size()==4:
			items.Beacon.add_child(l)
		else:
			add_child(l)
		l.position = pos
		l.omni_range = 3 if lamps.size()==4 else 8
		l.omni_attenuation = .8
		l.shadow_enabled = lamps.size()==1
		if l.shadow_enabled:
			l.light_size = .32
			l.shadow_bias = .045
			l.shadow_normal_bias = .6
		if lamps.size() <= 3: l.light_specular = .31
	# Retain the rear ceiling fill; front pair removed after lighting review.
	for pos in [Vector3(0,5.86,3.60)]:
		var ceiling_light := SpotLight3D.new()
		ceiling_light.name = "CeilingStripLight%d" % orbit_ceiling_lamps.size()
		rooms[1].add_child(ceiling_light)
		ceiling_light.position = pos
		ceiling_light.rotation.x = -PI / 2
		ceiling_light.light_color = Color("e9e4dc")
		ceiling_light.light_energy = .38
		ceiling_light.light_specular = .18
		ceiling_light.light_size = .6
		ceiling_light.spot_range = 10.0
		ceiling_light.spot_angle = 80.0
		ceiling_light.spot_angle_attenuation = .5
		ceiling_light.spot_attenuation = .8
		ceiling_light.shadow_enabled = orbit_ceiling_lamps.is_empty()
		orbit_ceiling_lamps.append(ceiling_light)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bubble := SphereMesh.new()
	bubble.radius = .018
	bubble.height = .036
	bubble.radial_segments = 8
	bubble.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(.45,.9,1,.43)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bubble.material = mat
	mm.mesh = bubble
	mm.instance_count = 145
	sparks.multimesh = mm
	add_child(sparks)

func switch_to(index:int):
	if index < 0 or index >= rooms.size(): return
	if residents and residents.play and residents.play.moments.visible:
		residents.play.moments.close()
	if wrist_terminal != null: wrist_terminal.clear_guide()
	until = 0.0
	var previous_world := world
	# Map the recessed airlock back inside the other habitat on a Tab swap.
	if world == 1 and index == 0 and player.position.z > 4.45:
		player.position = ABYSS_ENTRY
	if resting and not leave_sleep_pod(): return
	if seated and not leave_cockpit():
		return
	if previous_world == 2 and index != 2:
		for id in items:
			var b: RigidBody3D = items[id]
			b.freeze=b.get_meta("eden_freeze",false)
			b.collision_layer=b.get_meta("eden_layer",2)
			b.collision_mask=b.get_meta("eden_mask",7)
	replay_view = false
	world = index
	room_since = clock
	_jump_requested = false
	if robot_companion != null: robot_companion.sync_room()
	focus = ""
	if index == 2 or previous_world == 2:
		player.position = Vector3(2.25,.93,3.65)
		player.velocity = Vector3.ZERO
		yaw = [.55, ORBIT_GAZE, .32][index]
		pitch=-.02
	for b in shared_bodies:
		b.collision_layer=0 if index==2 else 1
		b.collision_mask=0 if index==2 else 1
	garden_market.visible = index == 2
	eden_update.set_active(index == 2)
	for id in items:
		var b: RigidBody3D=items[id]
		b.visible=index!=2
		if index==2 and previous_world!=2:
			b.set_meta("eden_freeze",b.freeze)
			b.set_meta("eden_layer",b.collision_layer)
			b.set_meta("eden_mask",b.collision_mask)
			b.freeze=true
			b.collision_layer=0
			b.collision_mask=0
	canopy_body.collision_layer = (8 if canopy_open else 1) if world == 1 else 0
	canopy_body.collision_mask = canopy_body.collision_layer & 1
	reset_gravity()
	for i in 2:
		rooms[i].visible = i==world
		for body: StaticBody3D in furnishing_bodies[i]:
			body.collision_layer = 1 if i == world else 0
			body.collision_mask = 1 if i == world else 0
		for id in items:
			pieces[i][id].visible = i==world
	var sea := world==0
	if story >= Story.LINKED and items.Beacon.freeze:
		items.Beacon.position = photo_mount * Vector3(0, -.95, .38) if sea else ORBIT_TERMINAL + Vector3(0,.78,-.58)
	env.background_color = Color("0b6081") if sea else Color("02040b")
	if sea and held=="Beacon" and story==Story.FIND: story=Story.CARRY
	env.fog_enabled = sea
	env.fog_light_color = Color("297595")
	env.fog_density = .032
	env.ambient_light_color = Color("91dcff") if sea else Color("728bbc")
	env.ambient_light_energy = .34 if sea else .18
	env.tonemap_exposure = 1.0 if sea else .97
	env.glow_intensity = .65 if sea else .28
	for i in 4:
		lamps[i].light_color = Color((["82faff","47daff","ffc68b","ffb670"] if sea else ["81caff","ffcf96","dbe6ff","ffad64"])[i])
		lamps[i].light_energy = ([2.7,2.45,1.05,.7] if sea else [2.87,.22,.31,.29])[i]
		if i == 3: lamps[i].light_specular = 1.0 if sea else .025
		if i < 3:
			lamps[i].position = ([Vector3(-2,4.5,1),Vector3(2.5,4,-1),Vector3(0,2,-3)] if sea else [Vector3(-.6,3.6,-3.82),Vector3(-2.65,2.5,2.18),Vector3(1.75,3.7,1.65)])[i]
			lamps[i].omni_range = 8.0 if sea else [9.5,4.6,6.4][i]
	apply_water_state()
	if abyss_update != null:
		abyss_update.visible = sea
		abyss_update.process_mode = Node.PROCESS_MODE_INHERIT if sea else Node.PROCESS_MODE_DISABLED
		if not sea: abyss_update.close_book_for_room()
		abyss_update.get_node("HUD").visible = sea
		for id in pieces[0]:
			pieces[0][id].hide()
	sync_lighting()
	lamps[3].visible=world!=2
	if world==2:
		main_environment.environment=eden_update.room_environment
		marker.hide()
		objective.text="探索云端花园 · Caps Lock 切换天气"
	update_camera()
	if residents != null: residents.room_changed()

func sync_lighting():
	var station := world == 1 and not dim
	for i in 3: lamps[i].visible = station
	for lamp in orbit_ceiling_lamps: lamp.visible = station
	window_accents.visible = station
	if world == 0:
		for light in abyss_update.get_children():
			if light is Light3D: light.visible = not dim

func apply_water_state():
	var underwater := world == 0 and abyss_flooded
	sparks.visible = underwater
	if world == 0:
		var sea_environment: Environment = abyss_update.get_node("WorldEnvironment").get_meta("sea_environment")
		main_environment.environment = sea_environment if underwater else dry_environment
		abyss_update.volume.visible = underwater
		abyss_update.get_node("Bubbles").visible = underwater
		abyss_update.get_node("Drift").visible = underwater
	else:
		main_environment.environment = env
	for id in items:
		var b: RigidBody3D = items[id]
		b.gravity_scale = 0.0 if underwater else 1.0
		b.linear_damp = 1.85 if underwater else .08
		b.angular_damp = 2 if underwater else .3
		b.sleeping = false

func label(parent, anchor:Vector2, offset:Vector2, size:Vector2, font:int):
	var l := Label.new()
	parent.add_child(l)
	l.anchor_left=anchor.x
	l.anchor_top=anchor.y
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.offset_left=offset.x
	l.offset_top=offset.y
	l.anchor_right=anchor.x
	l.anchor_bottom=anchor.y
	l.offset_right=offset.x+size.x
	l.offset_bottom=offset.y+size.y
	l.add_theme_font_size_override("font_size",font)
	l.add_theme_constant_override("outline_size",5)
	l.add_theme_color_override("font_outline_color",Color(0,.035,.065,.84))
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	return l

func style_hud_line(line: Label, left: bool):
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#081625e6")
	box.border_color = Color("#8bdfef")
	box.border_width_left = 2 if left else 0
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.set_corner_radius_all(8)
	line.add_theme_stylebox_override("normal", box)
	line.add_theme_constant_override("outline_size", 0)
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if left: line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

func interface():
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = label(layer,Vector2.ZERO,Vector2(24,20),Vector2(456,38),16)
	style_hud_line(hud, true)
	prompt = label(layer,Vector2(.5,1),Vector2(-275,-112),Vector2(550,38),17)
	style_hud_line(prompt, false)
	reticle = label(layer,Vector2(.5,.5),Vector2(-12,-16),Vector2(24,32),21)
	reticle.text = "·"
	reticle.add_theme_font_size_override("font_size", 30)
	glass_hint = label(layer,Vector2.RIGHT,Vector2(-262,20),Vector2(238,44),17)
	style_hud_line(glass_hint,false)
	var face := glass_hint.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	face.border_width_left = 0
	face.content_margin_left = 48
	face.bg_color = Color("081d2feb")
	glass_hint.add_theme_stylebox_override("normal",face)
	glass_hint.add_theme_color_override("font_color", Color("a4f4ef"))
	glass_hint.draw.connect(draw_hourglass)
	layer.add_child(journey_strip)
	journey_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	journey_strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	journey_strip.size = Vector2(238,40)
	journey_strip.position = Vector2(glass_hint.position.x,70)
	journey_strip.draw.connect(draw_journey)
	journey_notice = label(layer,Vector2(.5,.0),Vector2(-187,136),Vector2(374,46),18)
	style_hud_line(journey_notice,false)
	journey_notice.add_theme_color_override("font_color",Art.GOLD)
	journey_notice.hide()

	room_help = label(layer,Vector2(.5,1),Vector2(-430,-60),Vector2(860,44),15)
	style_hud_line(room_help,false)
	update_room_help()

func draw_hourglass():
	var green := Color("80ebe9")
	for side in [-1, 1]:
		var edge := Vector2(20, 22 + side * 10)
		glass_hint.draw_line(edge - Vector2(9,0),edge + Vector2(9,0),green,2,true)
		glass_hint.draw_polyline(PackedVector2Array([edge - Vector2(7,0),Vector2(20,22),edge + Vector2(7,0)]),green,1.5,true)
	glass_hint.draw_colored_polygon(PackedVector2Array([Vector2(16,29), Vector2(20,25), Vector2(24,29)]),green)

func info(s):
	message = s
	until = clock+2.0

func draw_journey():
	Art.box(journey_strip,Rect2(0,0,238,40),Color("081625e6"),8)
	var n := journey_stamps.count(true)
	for i in 3:
		var point := Vector2(21+i*20,20)
		if journey_stamps[i]: Art.star(journey_strip,point,9,Art.ACCENTS[i])
		else: journey_strip.draw_arc(point,5.,0,TAU,24,Color("849bae"),1.4,true)
	var caption := "长按 Tab   漫游  %d/3" % n if n < 3 else "长按 Tab   三境纪念章"
	Art.write(journey_strip,Vector2(79,26),caption,15,Art.PAPER if n < 3 else Art.GOLD)

func display_seal():
	for glass in hourglasses:
		if not glass.has_node("JourneySeal"):
			glass.add_child(preload("res://scripts/journey_seal.gd").new())

func update_journey():
	journey_strip.visible = glass_hint.visible
	if not journey_strip.is_visible_in_tree(): return
	# Defer feedback while the cockpit, a modal or a memory playback owns the screen.
	var earned := -1
	for i in 3:
		if not journey_stamps[i] and Journey.completed(self,i):
			journey_stamps[i] = true
			earned = i
	if earned < 0: return
	journey_strip.queue_redraw()
	var n := journey_stamps.count(true)
	if n == 3:
		display_seal()
		journey_notice.text = "三境纪念章已点亮    ·    星环已升起在沙漏上方"
	else:
		journey_notice.text = "%s    ·    居所漫游  %d / 3" % [["鱼群已来访","轨道已清理","书桌已布置"][earned], n]
	if notice_tween: notice_tween.kill()
	journey_notice.show()
	journey_notice.modulate.a = 0
	notice_tween = create_tween()
	notice_tween.tween_property(journey_notice,"modulate:a",1.,.22)
	notice_tween.tween_interval(3.)
	notice_tween.tween_property(journey_notice,"modulate:a",0.,.4)
	notice_tween.tween_callback(journey_notice.hide)

func _input(e):
	if e is InputEventKey and room_selector != null and room_selector.handle_input(e):
		get_viewport().set_input_as_handled()

func _unhandled_input(e):
	if room_selector != null and room_selector.handle_input(e): return
	if orbit_cleanup != null and orbit_cleanup.active:
		if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			orbit_cleanup.aim_relative(e.relative)
			return
		if e is InputEventMouseButton and e.pressed:
			if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			elif e.button_index==MOUSE_BUTTON_LEFT: orbit_cleanup.fire()
			return
	if world == 0 and abyss_update != null and abyss_update.menu_open():
		return
	if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and clock>.16:
		if replay_view: return
		yaw -= e.relative.x*.0027
		pitch = clampf(pitch-e.relative.y*.0027,-1.38,1.38)
	if e is InputEventMouseButton and e.pressed:
		if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		elif e.button_index==MOUSE_BUTTON_LEFT:
			if focus == "Hourglass": use_hourglass()
			elif world == 2: return
			elif held!="": release(true)
			else: interact()
		elif e.button_index==MOUSE_BUTTON_RIGHT: release(false)
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				if replay_view: replay_view = false
				else: pause_menu.open()
			KEY_G: use_hourglass()
			KEY_F1: expanded_help = not expanded_help
			KEY_V:
				if not seated and not resting: third = not third
			KEY_SPACE:
				if not seated and not resting and not magnet_approaching and player.is_on_floor():
					_jump_requested = true
			KEY_F: interact()
			KEY_F8:
				if world == 2:
					eden_update.hd_quality = not eden_update.hd_quality
					eden_update.apply_quality()
					info("高清模式" if eden_update.hd_quality else "流畅模式")
			KEY_X:
				if world == 1 and (resting or focus == "OrbitBed") and held.is_empty(): toggle_sleep_pod()
				elif world == 1 and (seated or focus == "Cockpit") and held.is_empty(): toggle_canopy()
			KEY_B:
				if world == 0: abyss_update.toggle_book()
				elif world == 2: garden_market.open()
			KEY_1, KEY_2:
				if world == 0: abyss_update.set_look(0 if e.keycode == KEY_1 else 1)
			KEY_L:
				if world != 2: dim = not dim
			KEY_R: pause_menu.open("reset")
			KEY_CAPSLOCK:
				if world==0: use_hourglass()
				elif world==2:
					eden_update.weather.cycle()
				elif not resting and not seated:
					if magnet: reset_gravity()
					else: activate_magnet()
				else: info("离开舱位后可使用磁力靴")

func toggle_canopy():
	if canopy_animation.is_playing(): return
	canopy_open = not canopy_open
	if canopy_open:
		canopy_animation.play("CanopyOpen")
	else:
		canopy_animation.play_backwards("CanopyOpen")
	canopy_body.collision_layer = 8 if canopy_open else 1
	canopy_body.collision_mask = canopy_body.collision_layer & 1

func leave_cockpit() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = player.get_child(0).shape
	query.collision_mask = 1
	for offset in [Vector3(1.53,.9,-.1), Vector3(-1.53,.9,-.1), Vector3(0,.9,-1.92)]:
		var point := cockpit.to_global(offset)
		query.transform = Transform3D(Basis.IDENTITY, point)
		if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			seated = false
			player.position = point
			player.velocity = Vector3.ZERO
			player.collision_layer = 4
			player.collision_mask = 1
			update_camera()
			return true
	info("舱口旁暂时没有足够的落脚空间")
	return false

func toggle_sleep_pod():
	if sleep_animation.is_playing(): return
	# Keep a standing player clear of the path of the moving front bow.
	var local := sleep_pod.to_local(player.position)
	if not resting and absf(local.x)<1.18 and local.z < .05 and local.z > -1.75:
		info("请从舱侧或再退一步操作舱盖")
		return
	sleep_lid_open = not sleep_lid_open
	if sleep_lid_open: sleep_animation.play("SleepCanopyOpen")
	else: sleep_animation.play_backwards("SleepCanopyOpen")

func leave_sleep_pod() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = player.get_child(0).shape
	q.collision_mask = 1
	for offset in [Vector3(-1.43,.9,-.42),Vector3(0,.9,-1.91),Vector3(1.43,.9,-.42)]:
		var point := sleep_pod.to_global(offset)
		q.transform=Transform3D(Basis.IDENTITY,point)
		if get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
			resting=false
			third=saved_bed_third
			player.position=point
			player.velocity=Vector3.ZERO
			player.collision_layer=4
			player.collision_mask=1
			update_camera()
			return true
	info("舱口暂时受阻")
	return false

func glass_action() -> String:
	if seated or resting: return "离舱后可用"
	if world == 0: return "瞬间排水" if abyss_flooded else "瞬间注水"
	if world == 1: return "恢复重力" if magnet else "翻转重力"
	return "重新回放" if eden_update.echo.playing else "时光回放"

func use_hourglass():
	if seated or resting:
		info("离开舱位后可使用沙漏")
		return
	match world:
		0:
			abyss_flooded = not abyss_flooded
			player.velocity.y = 0.0
			apply_water_state()
			info("注水完成  ·  Q 上浮 / E 下潜" if abyss_flooded else "排水完成  ·  已恢复重力")
		1:
			if magnet:
				reset_gravity()
				info("重力已恢复")
				return
			# Whole-room inversion is vertical, independent of the reticle.
			tried_gravity = true
			reversed_gravity = true
			magnet = true
			# Roll around the current heading so the window stays in sight.
			magnet_up = Vector3.DOWN
			surface_frame = Basis(Basis(Vector3.UP, yaw).z, PI)
			player.up_direction = magnet_up
			player.basis = surface_frame
			player.velocity.y = 0.0
			for body in items.values():
				body.gravity_scale = -1.0
				body.sleeping = false
			info("重力已翻转  ·  G 恢复")
		2:
			eden_update.echo.replay()
			replay_view = true
			until = 0
	hourglasses[world].activate()

func interact():
	if focus == "Hourglass" or world == 2:
		use_hourglass()
		return
	if world == 0 and held.is_empty():
		# The docked jellyfish is also an observation site below the photo.
		if memory_action() or abyss_update.interact_site(): return
	if world==1 and (resting or focus=="OrbitBed") and held.is_empty():
		if sleep_animation.is_playing(): return
		if not sleep_lid_open: toggle_sleep_pod()
		elif resting: leave_sleep_pod()
		else:
			var approach := sleep_pod.to_local(player.position)
			if approach.z > .22 or absf(approach.x)>2.1 or approach.z < -2.65:
				info("请从床脚或舱侧入口登舱")
				return
			resting=true
			saved_bed_third=third
			third=false
			reset_gravity()
			player.collision_layer=0
			player.collision_mask=0
			player.position=sleep_pod.to_global(Vector3(0,.83,.49))
			player.velocity=Vector3.ZERO
			yaw=sleep_pod.global_rotation.y
			pitch=.08
			update_camera()
		return
	if seated or (world == 1 and focus == "Cockpit" and held.is_empty()):
		if canopy_animation.is_playing(): return
		if not canopy_open:
			toggle_canopy()
		elif seated:
			leave_cockpit()
		else:
			seated = true
			reset_gravity()
			player.collision_layer = 0
			player.collision_mask = 0
			player.position = cockpit.to_global(Vector3(0,.88,-.10))
			player.velocity = Vector3.ZERO
			yaw = cockpit.rotation.y
			pitch = -.10
			update_camera()
		return
	if world == 1 and memory_action():
		return
	if held!="":
		release(false)
		return
	if focus in items:
		held = focus
		if held=="Beacon" and world==0 and story==Story.FIND:
			story = Story.CARRY
		var b: RigidBody3D = items[held]
		b.freeze = true
		b.collision_layer = 0
		b.collision_mask = 0
		b.rotation = Vector3.ZERO
		return
	match focus:
		"Hatch":
			switch_to((world+1)%rooms.size())
			player.position = ORBIT_ENTRY if world == 1 else ABYSS_ENTRY
			player.velocity = Vector3.ZERO
			yaw = 0.0 if world == 1 else PI
			update_camera()
		"Desk","Bed","Seat","Lounge": dim = not dim
		"Rotor","Fitness": spinning = not spinning
		"Storage": opened = not opened
		"Arcade": playing = not playing
		_: info("靠近并对准物件")

func release(toss:bool):
	if world==2: return
	if held=="": return
	var b: RigidBody3D = items[held]
	b.freeze = false
	b.collision_layer = 2
	b.collision_mask = 7
	b.linear_velocity = player.velocity-view.z*(7.5 if toss else .4)
	b.angular_velocity = view.x*3 if toss else Vector3.ZERO
	held = ""

func ray(a:Vector3,b:Vector3,mask:=1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a,b,mask)
	return get_world_3d().direct_space_state.intersect_ray(q)

func reset_gravity():
	var roll_back := reversed_gravity and world == 1 and not seated and not resting
	if reversed_gravity:
		if roll_back:
			var heading := surface_frame * Basis(Vector3.UP, yaw)
			yaw = atan2(heading.z.x, heading.z.z)
			player.velocity.y = 0.0
		reversed_gravity = false
		for body in items.values():
			body.gravity_scale = 1.0
			body.sleeping = false
		if world == 1: hourglasses[1].activate()
		else: hourglasses[1].reset_effect()
	magnet = false
	magnetic_hourglass.hide()
	magnet_approaching = false
	magnet_up = Vector3.UP
	surface_frame = Basis.IDENTITY
	if not roll_back: camera_frame = Basis.IDENTITY
	player.up_direction = Vector3.UP
	player.basis = Basis.IDENTITY

func activate_magnet():
	# Query the enclosing shell, even when the reticle looks past a furnishing.
	var query := PhysicsRayQueryParameters3D.create(eye,eye-view.z*20,1)
	var excluded: Array[RID] = []
	var space := get_world_3d().direct_space_state
	while true:
		query.exclude = excluded
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			info("请瞄准舱壁或天花板")
			return
		if hit.collider.get_meta("id","") == "Hull" and hit.collider in furnishing_bodies[1]:
			tried_gravity = true
			magnet = true
			set_magnet_surface(hit.normal,hit.position)
			update_camera()
			info("重力沙漏已启动磁力靴 · 再按 Caps Lock 解除吸附")
			return
		excluded.append(hit.rid)

func set_magnet_surface(normal: Vector3, point: Vector3):
	var axis := normal.abs().max_axis_index()
	var up := Vector3.ZERO
	up[axis] = signf(normal[axis])
	if up.is_equal_approx(-magnet_up):
		surface_frame = Basis(surface_frame.x,PI)*surface_frame
	elif not up.is_equal_approx(magnet_up):
		surface_frame = Basis(Quaternion(magnet_up,up))*surface_frame
	surface_frame = surface_frame.orthonormalized()
	magnet_up = up
	player.up_direction = up
	player.basis = surface_frame
	player.velocity = Vector3.ZERO
	magnet_anchor = point + up*(player.get_child(0).shape.height*.5)
	magnet_approaching = true

func update_camera():
	var facing := camera_frame*Basis(Vector3.UP,yaw)
	view = facing*Basis(Vector3.RIGHT,pitch)
	var eye_offset := .17 if resting else (.56 if seated or third else .76)
	eye = player.position + facing.y * eye_offset
	camera.basis = view
	camera.position = eye
	if third and not seated:
		var offset := view.z*3.03+view.x*.18-view.y*.35
		var hit := ray(eye,eye+offset)
		var fraction := 1.0
		if hit: fraction = maxf(0,(eye.distance_to(hit.position)-.16)/offset.length())
		# At the airlock there is only 60 cm behind the player. Slide
		# alongside the shoulder if both the wall and furniture permit it.
		if fraction < .55:
			var shoulder := offset * fraction + (view.x * .66 + view.y * .39) * (1.0 - smoothstep(.16, .55, fraction))
			if ray(eye, eye + shoulder * 1.08).is_empty():
				offset = shoulder
				fraction = 1.0
		camera.position += offset*fraction
	avatar.visible = not seated and third and camera.position.distance_to(eye)>.80
	if replay_view and eden_update.hourglass.elapsed >= 1.12:
		camera.position = Vector3(1.10, 1.92, 3.30)
		camera.look_at(eden_update.echo.anchor.global_position + Vector3(.54, .91, -.18))
		avatar.hide()
	if magnet and not reversed_gravity:
		magnetic_hourglass.show()
		if avatar.visible:
			magnetic_hourglass.global_transform = Transform3D(avatar.global_basis.orthonormalized(), hourglass_grip.global_position)
		else:
			# Keep the prop within the player's capsule when facing a nearby wall.
			var display_pose := Transform3D(Basis(Vector3.FORWARD, -.12).scaled(Vector3.ONE * .34), Vector3(-.13, -.048, -.235))
			magnetic_hourglass.global_transform = camera.global_transform * display_pose

func _physics_process(dt):
	clock += dt
	garden_market.launcher.visible = not replay_view and not room_selector.visible
	var browsing: bool = (room_selector != null and room_selector.visible) or (world == 0 and abyss_update != null and abyss_update.menu_open())
	for line in [hud, objective, reticle, room_help, glass_hint, journey_strip]:
		line.visible = not browsing
	if browsing: journey_notice.hide()
	prompt.visible = not browsing and not prompt.text.is_empty()
	if room_selector != null and room_selector.visible:
		player.velocity=Vector3.ZERO
		return
	if world == 0 and abyss_update != null and abyss_update.menu_open():
		player.velocity = Vector3.ZERO
		return
	if resting:
		focus="OrbitBed"
		update_camera()
		animate(dt)
		return
	if seated:
		focus = "Cockpit"
		update_camera()
		animate(dt)
		return
	var up := magnet_up
	camera_frame = camera_frame.slerp(surface_frame,1.0-exp(-dt*9)).orthonormalized()
	var facing := player.basis*Basis(Vector3.UP,yaw)
	var x := float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
	var z := float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))
	var move := facing.x*x+facing.z*z
	if replay_view and (not eden_update.echo.playing or move.length_squared() > 0 or _jump_requested or Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_E)):
		replay_view = false
	if magnet_approaching:
		player.velocity = ((magnet_anchor-player.position)/dt).limit_length(5.0)-up*.35
	elif world==0 and abyss_flooded:
		move += up*(float(Input.is_key_pressed(KEY_Q))-float(Input.is_key_pressed(KEY_E)))
		player.velocity = player.velocity.lerp(move.limit_length()*2.8,1-exp(-4*dt))
		var jelly: RigidBody3D = items.Beacon
		if not jelly.freeze:
			jelly.apply_central_force(Vector3.UP*(clampf(1.78-jelly.position.y,-1,1)*1.7+.31*sin(clock*1.8)))
	else:
		var vertical := player.velocity.dot(up)
		var elevation := float(Input.is_key_pressed(KEY_Q))-float(Input.is_key_pressed(KEY_E))
		if world != 0 and elevation != 0.0:
			vertical = elevation*3.0 + 9.8*dt
		var speed := 5.8 if world == 2 and Input.is_key_pressed(KEY_SHIFT) else 3.6
		player.velocity = (player.velocity-up*vertical).move_toward(move.limit_length()*speed,dt*19)+up*(vertical-9.8*dt)
	if _jump_requested and player.is_on_floor():
		player.velocity += up*(4.2-player.velocity.dot(up))
	_jump_requested = false
	player.move_and_slide()
	if world == 2:
		var speed_xz := Vector2(player.velocity.x, player.velocity.z).length()
		eden_update.soundscape.update_steps(dt, player.position, player.is_on_floor(), speed_xz)
	if magnet_approaching:
		if player.is_on_floor():
			for i in player.get_slide_collision_count():
				var contact := player.get_slide_collision(i)
				if contact.get_normal().dot(up) > .95 and contact.get_collider().get_meta("id","") == "Hull":
					magnet_approaching = false
					break
		if magnet_approaching and player.get_position_delta().length_squared() < .000001:
			reset_gravity()
			info("吸附路径受阻，请移到空旷处")
	elif magnet and not reversed_gravity and player.is_on_floor() and move.length_squared() > .01:
		for i in player.get_slide_collision_count():
			var contact := player.get_slide_collision(i)
			if contact.get_collider().get_meta("id","") != "Hull": continue
			var normal := contact.get_normal()
			if absf(normal.dot(up)) < .05 and move.normalized().dot(normal) < -.55:
				set_magnet_surface(normal,contact.get_position()+up*.58)
				break
	var swimming := world == 0 and abyss_flooded
	stride += dt*(4 if swimming else 8)
	if not third:
		avatar.rotation.y = yaw
	elif x != 0.0 or z != 0.0:
		var travel_yaw := yaw + atan2(-x,-z)
		avatar.rotation.y = rotate_toward(avatar.rotation.y,travel_yaw,dt*9.0)
	avatar.rotation.x = -.83 if swimming else 0.0
	var swing := sin(stride)*(.55 if move.length()>.1 else (.12 if swimming else 0.0))
	avatar.set_stride(swing,held!="")
	avatar.position.y = .05*sin(clock*2.1) if swimming else avatar.sole_lift(swing)
	update_camera()
	var hit := ray(camera.position,camera.position-view.z*7,11)
	focus = ""
	if hit and eye.distance_to(hit.position)<3.15 and (hit.position-eye).dot(-view.z)>0:
		var obj = hit.collider
		focus = str(obj.name) if obj is RigidBody3D else obj.get_meta("id","")
	# Test the visible prop against the nearest hit without blocking movement.
	var center := hourglasses[world].global_position
	var along := (center - camera.position).dot(-view.z)
	var closest := camera.position - view.z * along
	if not replay_view and eye.distance_to(center) < 3.15 and along > 0 and closest.distance_to(center) < .26:
		if hit.is_empty() or camera.position.distance_to(hit.position) >= along - .12:
			if world != 2 or not eden_update.desk_curios.aimed_at_orb(camera.position, -view.z):
				focus = "Hourglass"
	if held!="" and world!=2:
		var target := eye-view.z*1.1+view.x*.39-view.y*.28
		var block := ray(eye,target)
		if block: target = eye.lerp(target,maxf(0,(eye.distance_to(block.position)-.38)/eye.distance_to(target)))
		items[held].position = target
	animate(dt)

func update_room_help():
	glass_hint.text = "G    沙漏   /   " + glass_action()
	var special: String = ["B  图鉴", "Caps Lock  磁力靴", "Caps Lock  天气    B  交易站"][world]
	var motion := "Q / E  升降" if world == 0 and abyss_flooded else "空格  跳跃"
	room_help.text = "WASD 移动    " + motion + "    F 交互    T 腕端    O 造物与邻里    Tab 切房    " + special + "    Esc 暂停    F1 按键"
	# The shortcut strip recedes after arrival. F1 restores it immediately.
	room_help.modulate.a = 1.0 if expanded_help else 1.0 - smoothstep(7.0, 9.0, clock - room_since)
	room_help.offset_top = -78 if expanded_help else -58
	prompt.offset_top = -126 if expanded_help else -106
	prompt.offset_bottom = prompt.offset_top + 38
	if expanded_help:
		room_help.text += "\nV  视角    长按 Tab  选房    R  复位    "
		room_help.text += ["左键投掷 / 右键放下    L  照明    N  访客", "Q / E  升降    L  照明    H  全息    X  舱盖", "Q / E  升降    Shift  跑步    M  静音    −/+  音量    F8  画质"][world]

func finish_prompt():
	update_journey()
	if clock < until: prompt.text = message
	if focus == "Hourglass":
		prompt.text = "F   触碰沙漏    ·    " + glass_action()
		marker.hide()
	prompt.visible = not prompt.text.is_empty()
	reticle.modulate = Color("80ebe9") if focus == "Hourglass" else Color.WHITE

func animate(dt):
	update_room_help()
	var state: String = ["水下浮力" if abyss_flooded else "无水步行", "反向重力" if reversed_gravity else ("磁力靴" if magnet else "标准重力"), eden_update.weather.TITLES[eden_update.weather.mode].get_slice(" ",0)][world]
	hud.text = ["01   ABYSS    /    深海共生舱","02   ORBIT    /    轨道观星站","03   EDEN    /    云端花园"][world] + "     ·     " + state + ("    ·    第三人称" if third else "    ·    第一人称")
	if world==2:
		prompt.text = ""
		if replay_view:
			prompt.text = "时光回放    /    与树相遇       ·       移动或按 Esc 返回视角"
			reticle.hide()
			hud.hide()
			objective.hide()
			room_help.hide()
			glass_hint.hide()
		elif eden_update.windchime.hovered:
			prompt.text = "记忆风铃 · 风经过时，有些声音就回来了。"
		objective.text = "时光回放    /    与树相遇" if eden_update.echo.playing else "走近古树，或触碰书桌上的沙漏，回看留影。"
		if not eden_update.echo.playing and Journey.count(self) < 3 and (not Journey.completed(self,2) or clock-room_since < 6.0):
			objective.text = Journey.hint(self)
		if held!="": objective.text += "  携带物已保留。"
		marker.hide()
		finish_prompt()
		return
	var parts: Dictionary = pieces[world]
	if world==0:
		parts.Whale.position.z = -1+sin(clock*.23)*3.4
		parts.Whale.position.y = 3.7+.45*sin(clock*.55)
		parts.Whale.rotation.x = .09*cos(clock*.55)
		parts.Shoal.position.z = 3.2*sin(clock*.43)
		parts.Shoal.position.y = 2.3+.36*sin(clock*.8)
	if spinning: parts.Rotor.rotate_object_local(Vector3.BACK,dt*(.75 if world==0 else 3.2))
	parts.Storage.position.x = move_toward(parts.Storage.position.x,-3.63 if opened else -4.07,dt)
	storage.position.x = storage_home + parts.Storage.position.x + 4.07
	parts.Arcade.scale.y = move_toward(parts.Arcade.scale.y,1.0 if playing else .27,dt*2)
	sync_lighting()
	screens[world].position.y = 1.01*parts.Arcade.scale.y
	screens[world].get_child(0).shape.size.y = 2.02*parts.Arcade.scale.y
	if sparks.visible:
		for i in sparks.multimesh.instance_count:
			var p := Vector3(sin(i*11.37)*4+.09*sin(clock+i),fmod(i*1.67+clock*(.18+.025*(i%9)),6),cos(i*4.91)*4)
			sparks.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
	prompt.text = ""
	if held!="": prompt.text = "携带  "+NAMES[held][world]+"    ·    Tab 跨界映射"
	elif focus in NAMES:
		var action = {"Beacon":"拾取","Hatch":"切换房间","Storage":"推拉","Arcade":"升降屏幕","Rotor":"启停叶轮","Fitness":"启停叶轮"}.get(focus,"切换照明")
		prompt.text = "F   "+action+"    ·    "+NAMES[focus][world]
	if world == 0 and abyss_update != null and held.is_empty():
		var ocean_hint: String = abyss_update.interaction_hint()
		if not ocean_hint.is_empty(): prompt.text = ocean_hint
	guide_memory()
	if world==1 and (resting or focus=="OrbitBed") and held.is_empty():
		if resting: hud.text="轨道观星站   ·   睡眠舱"
		if sleep_animation.is_playing(): prompt.text="舱盖移动中"
		elif not sleep_lid_open: prompt.text="F 打开睡眠舱"
		else: prompt.text=("F 起身出舱" if resting else "F 进入床位")+"　·　X 关闭舱盖　·　L 灯光"
	if seated or (world == 1 and focus == "Cockpit" and held.is_empty()):
		if seated:
			hud.text = "轨道观星站   ·   驾驶座"
			prompt.text = "F 离座　·　X 关舱并开始 30 秒陨石清理" if canopy_open else "F 打开舱盖"
		else:
			prompt.text = "F 进入驾驶座　·　X 关闭舱盖" if canopy_open else "F 打开驾驶舱"

	if world == 0:
		if wrist_terminal != null and wrist_terminal.guiding:
			objective.text = "前往投喂点，按 F 投喂鱼群并取得观察记录。"
			marker.hide()
		elif abyss_update.tracking:
			objective.text = "在观察框内持续对准来访的鱼。"
		elif abyss_update.pending_visit:
			objective.text = "前往景观窗，按 F 等候蝠鲼来访。"
		elif story == Story.FIND and held.is_empty() and focus != "Beacon" and clock-room_since < 10.0 and Journey.count(self) < 3:
			objective.text = Journey.hint(self)
			marker.hide()
	elif not resting and not magnet and held.is_empty() and story == Story.FIND:
		if Journey.count(self) < 3 and (seated or focus == "Cockpit" or (clock-room_since >= 7. and not tried_gravity)):
			objective.text = Journey.hint(self)
			if not Journey.completed(self,1) and not seated and focus != "Cockpit":
				marker.position = cockpit.position + Vector3.UP * 2.38
				marker.text = "◇  驾驶舱"
				marker.show()
	finish_prompt()

func setup_memory():
	objective = label(hud.get_parent(),Vector2.ZERO,Vector2(24,61),Vector2(456,50),15)
	style_hud_line(objective, true)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective.add_theme_color_override("font_color",Color("ffe2a2"))
	add_child(marker)
	marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	marker.font_size=38
	marker.pixel_size=.004
	marker.outline_size=9
	marker.modulate=Color("ffdf8e")
	rooms[1].add_child(projection)
	rooms[0].add_child(photo)
	for frame in [photo,projection]:
		frame.build(frame==photo)
		frame.transform = pieces[0 if frame == photo else 1].Arcade.transform
		frame.translate_object_local(Vector3(0,1.31,.13))
		frame.hide()

func at_terminal() -> bool:
	if world == 0 and story >= Story.LINKED:
		# Aim at the resting frame, not the animated panel or the jellyfish below it.
		if eye.distance_to(photo_mount.origin) >= 2.65: return false
		var origin := photo_mount.inverse() * camera.position
		var direction := photo_mount.basis.inverse() * -view.z
		if origin.z <= 0 or direction.z >= -.001: return false
		var hit := origin - direction * (origin.z / direction.z)
		return absf(hit.x) <= 1.07 and absf(hit.y) <= .645
	var p: Vector3 = projection.position if world == 1 else photo_mount.origin
	return focus=="Arcade" or (eye.distance_to(p)<2.65 and -view.z.dot(eye.direction_to(p))>.69)

func memory_action() -> bool:
	if not at_terminal(): return false
	if world==1 and story==Story.CARRY and held=="Beacon":
		story=Story.LINKED
		playing=true
		held=""
		# Dock the same body. The two forms stay parented to it during swaps.
		items.Beacon.position = ORBIT_TERMINAL + Vector3(0,.78,-.58)
		items.Beacon.rotation=Vector3.ZERO
		projection.show()
		photo.show()
		lamps[3].light_color=Color("49eeff")
		return true
	if story>=Story.LINKED and held=="":
		if world==0 and not turning:
			turning=true
			flipped=not flipped
			# Face +Z is the illustration, -Z carries the handwritten message.
			# Keep both edges of the 2.14 m panel between the camera and the console.
			var depth := (camera.position - photo_mount.origin).dot(photo_mount.basis.z)
			var travel := clampf(depth * .45, .10, .86)
			var pivot := photo_mount * Vector3(0, 0, travel)
			var turn_scale := Vector3.ONE * (travel / 1.15)
			var target := photo_mount.rotated_local(Vector3.UP, PI) if flipped else photo_mount
			var tween := create_tween()
			tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tween.tween_property(photo, "transform", Transform3D(photo.basis.scaled(turn_scale), pivot), .27)
			tween.tween_property(photo, "transform", Transform3D(target.basis.scaled(turn_scale), pivot), .54)
			tween.tween_property(photo, "transform", target, .27)
			await_turn(tween)
		return true
	return false

func await_turn(tween:Tween):
	await tween.finished
	turning=false
	story=Story.READ

func guide_memory():
	var near := at_terminal()
	var lamp: RigidBody3D = items.Beacon
	marker.visible=true
	marker.position = (projection.position if world == 1 else photo.position) + Vector3.UP*(1.11+.05*sin(clock*2))
	marker.text="◇  记忆终端"
	if story<Story.LINKED:
		if held!="Beacon":
			marker.visible = world == 0 or story != Story.FIND
			marker.position=lamp.position+Vector3.UP*(.49+.04*sin(clock*3))
			marker.text="◇  记忆灯"
			if world == 0:
				objective.text = "一盏灯在呼吸。靠近并对准发光水母，按 F 拾取。"
			elif story != Story.FIND:
				objective.text = "对准能源灯按 F 拾回，带到记忆终端。"
			elif magnet:
				objective.text = "按 G 落回地面。长按 Tab 选 1，松开前往深海。"
			elif tried_gravity:
				objective.text = "想找记忆灯？长按 Tab 选 1，松开前往深海。"
			else:
				objective.text = "按 G 翻转重力，试着在天花板上行走。"
		elif world==0:
			marker.hide()
			objective.text="水母的触须间夹着半张照片。按 Tab 带它去空间站。"
		elif story==Story.FIND:
			marker.hide()
			objective.text="长按 Tab 选 1，松开带能源灯去深海，唤醒水母。"
		else:
			objective.text="能源灯亮了。靠近标记的记忆终端，按 F 接入。"
			prompt.text="F   接入记忆灯" if near else "携带能源灯    ·    走近标记"
		return
	projection.get_node("Scan").position.y=.48*sin(clock*2.2)
	lamps[3].light_energy=.38+.09*sin(clock*2)
	marker.visible=world==0 and story==Story.LINKED and not turning
	marker.text="◇  泛黄的合照"
	if world==1:
		objective.text="同一屋檐下，三个人手牵着手。长按 Tab 选 1，松开回深海看合照。" if story==Story.LINKED else "记忆已连接   ·   还有一间屋子，等着第三个人。"
		if near and held=="": prompt.text="长按 Tab 选 1，松开回深海查看合照"
	else:
		objective.text="照片背面有字。靠近合照，按 F 翻面。" if story==Story.LINKED else "「等我们长大了，要一起住在这里。」"
		if near and held=="": prompt.text="" if turning else "F   翻看合照"
	if held!="": objective.text="右键放下手中物件，继续查看记忆。"

func setup_abyss_update():
	abyss_update = load("res://scenes/abyss_integrated_v006.tscn").instantiate()
	abyss_update.host = self
	abyss_update.save_path = abyss_save_path
	rooms[0].add_child(abyss_update)
	preload("res://scripts/atlas_abyss_curios.gd").install(abyss_update)
	var school = preload("res://scripts/atlas_aquarium_fish.gd").install(abyss_update)
	if school and (school.count()!=3 or not preload("res://scripts/atlas_aquascape.gd").install(abyss_update)):
		school.free()
	abyss_update.get_node("HUD").visible = world == 0
	var source_environment: WorldEnvironment = abyss_update.get_node("WorldEnvironment")
	source_environment.set_meta("sea_environment", source_environment.environment)
	dry_environment = source_environment.environment.duplicate()
	dry_environment.fog_enabled = false
	dry_environment.volumetric_fog_enabled = false
	source_environment.environment = null
	preload("res://scripts/abyss_atmosphere.gd").setup(self)
	abyss_update.get_node("Camera3D").current = false
	camera.current = true
	# Keep the existing shared memory terminal and hatch interaction anchors.
	for body in furnishing_bodies[0]:
		if body.get_meta("id", "") not in ["Hull", "Arcade", "Hatch"]:
			body.queue_free()
	furnishing_bodies[0] = furnishing_bodies[0].filter(func(body): return not body.is_queued_for_deletion())
	for box: AABB in abyss_update.FURNITURE:
		furnishing_bodies[0].append(solid("AbyssFurniture", box.get_center(), box.size))
	for body in furnishing_bodies[0]:
		if body.get_meta("id", "") == "Hatch":
			body.position = Vector3(2.25,1.25,4.42)
		elif body.get_meta("id", "") == "Arcade":
			body.position = Vector3(-.8,1,4.1)
	pieces[0].Arcade.position = Vector3(-.8,0,4.1)
	pieces[0].Arcade.rotation.y = PI
	photo.transform = photo_mount

func setup_eden_update():
	for body in find_children("*","StaticBody3D",true,false):
		if not body.is_queued_for_deletion() and body not in furnishing_bodies[0] and body not in furnishing_bodies[1] and body!=canopy_body:
			shared_bodies.append(body)
	eden_update=load("res://scripts/eden_integrated.gd").new()
	eden_update.name="Eden"
	add_child(eden_update)
	rooms.append(eden_update)
