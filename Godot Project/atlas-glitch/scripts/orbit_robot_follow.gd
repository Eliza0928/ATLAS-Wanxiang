extends CharacterBody3D
## Slow floor companion with collision-sampled routes and distance hysteresis.
const CELL := .32
const ORIGIN := Vector2(-4.0,-4.0)
const START_DISTANCE := 2.7
const STOP_DISTANCE := 2.3
const BODY_RADIUS := .56
var game: Node3D
var model: Node3D
var skeleton: Skeleton3D
var following := false
var route := PackedVector2Array()
var grid := AStarGrid2D.new()
var _probe := CapsuleShape3D.new()
var _plan_in := .8
var _phase := 0.0
var _walk_blend := 0.0
var _body_bone := -1
var _left_bone := -1
var _right_bone := -1

func _ready() -> void:
	model = get_parent()
	name = "CompanionBody"
	var shape := CapsuleShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = 1.38
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = .69
	add_child(collider)
	_probe.radius = BODY_RADIUS+.045
	_probe.height = 1.40
	floor_snap_length = .12
	set_meta("id", "Robot")
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if not rigs.is_empty():
		skeleton = rigs[0]
		_body_bone = skeleton.find_bone("DEF-body")
		_left_bone = skeleton.find_bone("DEF-foot.L")
		_right_bone = skeleton.find_bone("DEF-foot.R")
	grid.region = Rect2i(0,0,26,26)
	grid.cell_size = Vector2.ONE*CELL
	grid.offset = ORIGIN
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	sync_room()

func sync_room() -> void:
	var active: bool = game.world == 1
	collision_layer = 1 if active else 0
	collision_mask = 5 if active else 0
	if not active:
		velocity = Vector3.ZERO
		route.clear()
		following = false
		_walk_blend = 0.0
		pose_walk(0.0,0.0)
	else:
		_plan_in = .8

func _cell(point: Vector2) -> Vector2i:
	return Vector2i(((point-ORIGIN)/CELL).round())

func _plan(player_point: Vector2) -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.collision_mask = 1
	query.exclude = [get_rid()]
	var space := get_world_3d().direct_space_state
	var keepout := minf(1.55,Vector2(global_position.x,global_position.z).distance_to(player_point)-.08)
	for x in 26:
		for z in 26:
			var point := ORIGIN+Vector2(x,z)*CELL
			query.transform.origin = Vector3(point.x,.73,point.y)
			var blocked := point.distance_to(player_point)<keepout or not space.intersect_shape(query,1).is_empty()
			grid.set_point_solid(Vector2i(x,z), blocked)
	var start := _cell(Vector2(global_position.x,global_position.z))
	route.clear()
	if not grid.region.has_point(start): return
	grid.set_point_solid(start,false)
	var best := INF
	# Choose a reachable stopping place around the player, not the player cell.
	for i in 20:
		var point := player_point+Vector2.from_angle(i*TAU/20.0)*2.12
		var goal := _cell(point)
		if not grid.region.has_point(goal) or grid.is_point_solid(goal): continue
		var candidate := grid.get_point_path(start,goal)
		if candidate.is_empty(): continue
		var length := 0.0
		for j in range(1,candidate.size()): length += candidate[j-1].distance_to(candidate[j])
		if length < best:
			best = length
			route = candidate
	if route.size()>1: route.remove_at(0)

func _physics_process(delta: float) -> void:
	if game.world != 1 or not model.is_visible_in_tree(): return
	var player_point := Vector2(game.player.global_position.x,game.player.global_position.z)
	var here := Vector2(global_position.x,global_position.z)
	var distance := here.distance_to(player_point)
	var waiting: bool = game.magnet or game.seated or game.resting or game.player.position.y>1.85 or (game.room_selector != null and game.room_selector.visible)
	if distance>START_DISTANCE or distance<1.35: following = true
	elif distance>=1.7 and distance<=STOP_DISTANCE: following = false
	_plan_in -= delta
	if following and not waiting and _plan_in<=0.0:
		_plan(player_point)
		_plan_in = 1.0
	var desired := Vector3.ZERO
	if following and not waiting:
		while not route.is_empty() and here.distance_to(route[0])<.14: route.remove_at(0)
		if not route.is_empty():
			var offset := route[0]-here
			var direction := Vector3(offset.x,0,offset.y).normalized()
			# Never actively close the last gap when a player approaches us.
			if distance>=1.7 or direction.dot(Vector3(player_point.x-here.x,0,player_point.y-here.y))<=0:
				desired = direction*(.62 if distance>3.0 else .43)
				var target_yaw := atan2(-direction.x,-direction.z)
				model.rotation.y = rotate_toward(model.rotation.y,target_yaw,delta*1.6)
	var planar := Vector3(velocity.x,0,velocity.z).move_toward(desired,delta*1.15)
	velocity = planar+Vector3.UP*(velocity.y-9.8*delta)
	var previous := global_position
	move_and_slide()
	var landed := global_position
	model.global_position = landed
	position = Vector3.ZERO
	var distance_moved := Vector2(landed.x-previous.x,landed.z-previous.z).length()
	var speed := distance_moved/maxf(delta,.001)
	_walk_blend = move_toward(_walk_blend,clampf(speed/.40,0,1),delta*4.0)
	if speed>.01: _phase = fmod(_phase+distance_moved/.46*TAU,TAU)
	pose_walk(_phase,_walk_blend)

func pose_walk(phase: float, amount: float) -> void:
	if skeleton == null or _body_bone<0 or _left_bone<0 or _right_bone<0: return
	var body_rest := skeleton.get_bone_rest(_body_bone)
	skeleton.set_bone_pose_rotation(_body_bone,body_rest.basis.get_rotation_quaternion()*Quaternion(Vector3.FORWARD,sin(phase)*.035*amount))
	skeleton.set_bone_pose_position(_body_bone,body_rest.origin+Vector3(sin(phase)*.009,absf(sin(phase))*.008,0)*amount)
	for side in 2:
		var t := fposmod(phase/TAU+side*.5,1.0)
		var stride: float
		var lift := 0.0
		if t<.5:
			stride = lerpf(-.115,.115,t*2.0)
		else:
			var swing := (t-.5)*2.0
			stride = lerpf(.115,-.115,smoothstep(0.0,1.0,swing))
			lift = sin(swing*PI)*.045
		var bone := _left_bone if side==0 else _right_bone
		skeleton.set_bone_pose_position(bone,skeleton.get_bone_rest(bone).origin+Vector3(0,lift,stride)*amount)
