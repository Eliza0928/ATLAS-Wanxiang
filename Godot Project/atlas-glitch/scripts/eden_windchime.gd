extends Node3D
## A fixed top pivot, gentle breeze and one soft hover response. No quest/reward state.
var pivot: Node3D
var chime: MeshInstance3D
var camera: Camera3D
var weather
var base_rotation := Vector3.ZERO
var materials: Array[StandardMaterial3D] = []
var sound := AudioStreamPlayer3D.new()
var clock := 0.0
var hovered := false
var glow := 0.0
var cooldown := 0.0
var ring_count := 0
var auto_pick := true
var hover_body := StaticBody3D.new()
const SOUND = preload("res://audio/eden_chime_soft_v001.wav")

func setup(room: Node3D, view_camera: Camera3D, weather_controller):
	name="EdenWindchime"
	camera=view_camera
	weather=weather_controller
	for node in room.find_children("*", "Node3D", true, false):
		var key=str(node.name).to_lower().replace(" ","").replace("_","")
		if key=="edenwindchimepivot":pivot=node
		if key=="edenmemorychime" and node is MeshInstance3D:chime=node
	assert(pivot!=null and chime!=null,"Mounted windchime required")
	base_rotation=pivot.rotation
	for i in chime.mesh.get_surface_count():
		var original=chime.get_active_material(i)
		if original is StandardMaterial3D:
			var material:StandardMaterial3D=original.duplicate()
			material.emission_enabled=true
			material.emission=Color(.8,.49,.19)
			material.emission_energy_multiplier=0
			chime.set_surface_override_material(i,material)
			materials.append(material)
	hover_body.name="WindchimeHoverTarget"
	hover_body.collision_layer=16
	hover_body.collision_mask=0
	var shape:=CollisionShape3D.new()
	shape.shape=chime.mesh.create_trimesh_shape()
	hover_body.add_child(shape)
	chime.add_child(hover_body)
	pivot.add_child(sound)
	sound.name="SoftChime"
	sound.stream=SOUND
	sound.position=Vector3(0,-.5,0)
	sound.volume_db=-12
	sound.unit_size=3
	sound.max_distance=12

func set_hover(value: bool):
	if value==hovered:return
	hovered=value
	if hovered and cooldown<=0:
		if DisplayServer.get_name() != "headless": sound.play()
		cooldown=2.8
		ring_count+=1

func pick(screen_position:Vector2)->bool:
	var origin=camera.project_ray_origin(screen_position)
	var direction=camera.project_ray_normal(screen_position)
	var query:=PhysicsRayQueryParameters3D.create(origin,origin+direction*16,17)
	var hit=get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider==hover_body

func apply_motion(seconds:float,amount:float):
	var strength=1.0
	if weather!=null and weather.mode==2:strength=1.2
	var amplitude=deg_to_rad(2.3)*strength*(1.0+amount*.65)
	pivot.rotation=base_rotation+Vector3(amplitude*.45*sin(seconds*.91+.4),0,amplitude*(sin(seconds*.73)+.18*sin(seconds*1.57)))

func _physics_process(_dt):
	if not auto_pick or pivot==null:return
	var viewport=get_viewport()
	var point=viewport.get_visible_rect().size*.5 if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else viewport.get_mouse_position()
	set_hover(pick(point))

func _process(dt):
	if pivot==null:return
	clock+=dt
	cooldown=maxf(0,cooldown-dt)
	glow=move_toward(glow,1.0 if hovered else 0.0,dt*3.5)
	apply_motion(clock,glow)
	for material in materials:material.emission_energy_multiplier=glow*.4
