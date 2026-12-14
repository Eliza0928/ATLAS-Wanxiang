extends Node3D
## Three miniature reef visitors in the original Desk010 aquarium.
## The room owns the clock. Calling advance during the close-up also works
## when the surrounding SceneTree is paused.

const SKIN := preload("res://shaders/atlas_aquarium_fish.gdshader")
const SOURCE := "res://assets/marine_visitors/abyss_%s_v001.glb"
const SPECIES := ["clown_triggerfish", "firefish", "longnose_hawkfish"]
const NAMES := ["小丑炮弹鱼", "雷达鱼", "长吻鹰鱼"]
const MARKS := [
	"黑色腹部散着白色圆斑，背上是细密的金色网纹。",
	"头顶有一根细长的背鳍，珍珠白的身体向尾端渐变成火红。",
	"吻部长而尖，浅色身上交织着红色格纹。",
]
const LENGTHS := [.084, .076, .081]
const FOCUS := Vector3(3.819, 1.053, -1.952)
const WAVE := [4.11, .14, 2.31]
const DEPTH := [3.859, 3.86, 3.866]
const HEIGHT := [1.047, 1.089, 1.004]
const RANGE := [.087, .143, .097]
const RATE := [.66, .57, .78]
const OFFSET := [.009, .0, .022]


var selected := -1
var observing := false
var bodies: Array[Node3D] = []
var _skins: Array[ShaderMaterial] = []
var _beats := [0.0, 1.44, 4.85]
var _time := 0.0
var _course := 0.0
var _feed_slot := [0, -1, 1]
var _food := 0.0
var _rush := 0.0


static func install(room: Node3D) -> Node3D:
	if not room:
		return null
	var parent := room.get("lumen") as Node3D
	if not parent:
		return null
	var previous := parent.get_node_or_null("AquariumFish")
	if previous:
		return previous
	var school := new()
	school.name = "AquariumFish"
	parent.add_child(school)
	return school


func _ready() -> void:
	for i in SPECIES.size():
		var scene := load(SOURCE % SPECIES[i]) as PackedScene
		if not scene:
			push_error("Missing aquarium visitor " + SPECIES[i])
			return
		var source := scene.instantiate() as Node3D
		var piece := source as MeshInstance3D
		if not piece:
			piece = source.find_child("*", true, false) as MeshInstance3D
		if not piece or not piece.mesh or piece.mesh.get_surface_count() != 1:
			source.free()
			push_error("Unexpected aquarium mesh " + SPECIES[i])
			return
		var base := piece.get_active_material(0) as BaseMaterial3D
		var box := piece.get_aabb()
		var skin := ShaderMaterial.new()
		skin.shader = SKIN
		skin.set_shader_parameter("scales", base.albedo_texture)
		skin.set_shader_parameter("finish_map", base.roughness_texture)
		skin.set_shader_parameter("species", i)
		skin.set_shader_parameter("center", box.get_center())
		skin.set_shader_parameter("span", box.size.x)
		var body := Node3D.new()
		body.name = SPECIES[i]
		add_child(body)
		var fish := MeshInstance3D.new()
		fish.name = "FinsAndScales"
		fish.mesh = piece.mesh
		fish.material_override = skin
		fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Face local +Z so navigation can steer all three bodies in the same basis.
		var pose := Basis(Vector3.UP, PI*.5).scaled(Vector3.ONE*(LENGTHS[i]/box.size.x))
		fish.transform = Transform3D(pose, -(pose*box.get_center()))
		fish.extra_cull_margin = .014
		body.add_child(fish)
		source.free()
		bodies.append(body)
		_skins.append(skin)
		_move(i, 0., true)


func count() -> int:
	return bodies.size()


func fish_name(i: int) -> String:
	return NAMES[i] if i >= 0 and i < count() else ""


func field_mark(i: int) -> String:
	return MARKS[i] if i >= 0 and i < count() else ""


func fish_position(i: int) -> Vector3:
	return bodies[i].global_position if i >= 0 and i < count() else focus_point()


func focus_point() -> Vector3:
	return to_global(FOCUS)


func observe(index := -1) -> void:
	observing = true
	select_fish(index)


func select_fish(index: int) -> void:
	selected = index if index >= 0 and index < count() else -1


func restore() -> void:
	observing = false
	selected = -1


func feed() -> void:
	# Preserve left-to-right order when food arrives. Crossing all three at
	# the surface would conceal the fish behind the nearest silhouette.
	if _rush <= .01:
		var order := bodies.duplicate()
		order.sort_custom(func(a: Node3D,b: Node3D): return a.position.z < b.position.z)
		for k in order.size():
			_feed_slot[bodies.find(order[k])] = k-1
	_food = 5.4


func _lane(i: int, t: float) -> Vector3:
	# Different turn radii keep the low swimmer inside the two planted banks.
	var a: float = WAVE[i] + t*RATE[i] + .078*sin(t*.93+i)
	var x: float = DEPTH[i] - .034*cos(a)
	var y: float = HEIGHT[i] + .004*sin(2.*a+.55*i) + .002*sin(t*1.71+i)
	var z: float = FOCUS.z + OFFSET[i] + RANGE[i]*sin(a)
	return Vector3(x,y,z)


func _move(i: int, dt: float, initial := false) -> void:
	var body := bodies[i]
	var goal := _lane(i,_course)
	var velocity := (_lane(i,_course+.022)-_lane(i,_course-.022))/.044
	var heading := velocity.normalized()
	var bank := -.083*sin(_time*RATE[i]+WAVE[i])
	var show := selected == i
	if show:
		# In profile the +Z side of the original model faces the front glass.
		goal = FOCUS + Vector3(.0008*sin(_time),.0011*sin(_time*1.9),.0016*cos(_time*1.4))
		goal.y += _rush*.0025*sin(_time*4.6)
		heading = Vector3(-.058+.04*sin(_time*1.5),.016*sin(_time*2.1),-1.).normalized()
		bank = .025*sin(_time*.91)
	elif selected >= 0:
		# Retreat behind the portrait, one on either side. The clear centre
		# also lets the camera move closer without passing through a neighbour.
		var side := -1. if i == (selected+1)%count() else 1.
		goal = Vector3(3.862+.006*sin(_time+i), 1.061-.025*side+.003*sin(_time+i),
				FOCUS.z+side*(.143+.007*sin(_time*1.24+i)))
		heading = Vector3(-.22+.13*sin(_time*.93),.08*sin(_time*1.7+i),-side).normalized()
	elif _rush > 0.:
		var close := Vector3(3.844+.012*cos(_time+i),1.087+.006*sin(_time*3.5+i),
				FOCUS.z+.098*_feed_slot[i]+.01*sin(_time*2.1+i))
		goal = goal.lerp(close,_rush)
		var up := Vector3(-.27,.25+.18*sin(_time*4.4+i),1. if _feed_slot[i]<0 else -1.).normalized()
		# Turn around the vertical axis, including when the old course was opposite.
		var yaw := lerp_angle(atan2(heading.x,heading.z),atan2(up.x,up.z),_rush)
		heading = Vector3(sin(yaw),lerpf(heading.y,up.y,_rush),cos(yaw)).normalized()
	var speed := 6.9 if show else 4.65
	var pos := goal if initial else body.position.lerp(goal,1.-exp(-speed*dt))
	var look := Basis.looking_at(heading,Vector3.UP,true).rotated(heading,bank)
	var pose := look if initial else body.basis.slerp(look,1.-exp(-8.9*dt))
	body.transform = Transform3D(pose.orthonormalized(),pos)
	var activity := .41 + _rush*.18 if show else (.55 if selected >= 0 else .79 + _rush*.49)
	var rate := (6.2 + .81*i)*(.68 + .42*activity) + .55*sin(_time*1.5+i)
	_beats[i] = fposmod(_beats[i]+dt*rate,TAU)
	_skins[i].set_shader_parameter("beat",_beats[i])
	_skins[i].set_shader_parameter("stroke",activity+.041*sin(_time*2.17+i))
	_skins[i].set_shader_parameter("flow",_time)
	_skins[i].set_shader_parameter("portrait",1. if show else 0.)


func advance(delta: float) -> void:
	if delta <= 0.:
		return
	_time += delta
	if _rush == 0.:
		_course += delta
	_food = maxf(0.,_food-delta)
	_rush = move_toward(_rush,1. if _food > 1. else 0.,delta*1.28)
	for i in count():
		_move(i,delta)
	_separate()


func _separate() -> void:
	# Each fish has its own height band. While changing course or sharing a
	# feeding station, pass in depth so the tall dorsal fins do not intersect.
	for _pass in 3:
		for i in count():
			for j in i:
				var a := bodies[i]
				var b := bodies[j]
				if a.position.x > b.position.x:
					a = bodies[j]
					b = bodies[i]
				var d := b.position-a.position
				var cross_section := Vector2(d.y/.05,d.z/.091).length_squared()
				if cross_section >= 1.:
					continue
				var gap := .056*sqrt(1.-cross_section) - d.x
				if gap > 0.:
					var share := .0 if selected >= 0 and a == bodies[selected] else .5
					var retreat := minf(gap*share,maxf(.0,a.position.x-3.829))
					a.position.x -= retreat
					b.position.x += gap-retreat
		for i in count():
			var body := bodies[i]
			if i != selected:
				body.position.x = clampf(body.position.x,3.829,3.914)
			# Clear the original grasses at both ends, even mid-turn.
			var high := smoothstep(1.076,1.086,body.position.y)
			body.position.z = maxf(body.position.z,lerpf(-2.027,-2.108,high))
			if body.position.z > -1.823 or body.position.z < -2.067:
				body.position.x = minf(body.position.x,3.876)


func pick(camera: Camera3D, screen_pos: Vector2) -> int:
	if not camera or not is_visible_in_tree():
		return -1
	var origin := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	var nearest := INF
	var choice := -1
	for i in count():
		var body := bodies[i]
		var inverse := body.global_transform.affine_inverse()
		var from: Vector3 = inverse*origin/LENGTHS[i]
		var ray: Vector3 = inverse.basis*direction/LENGTHS[i]
		var mid := -.082 if i == 1 else -.025
		var height: float = [.232,.126,.188][i]
		var distance := _hit(from,ray,Vector3(0,mid,.085),Vector3(.13,height,.439))
		distance = minf(distance,_hit(from,ray,Vector3(0,mid,-.363),Vector3(.114,.14,.167)))
		if i == 1:
			distance = minf(distance,_hit(from,ray,Vector3(0,.14,.035),Vector3(.053,.19,.128)))
		if distance < nearest:
			nearest = distance
			choice = i
	return choice


# Intersect padded body, tail and dorsal-fin ellipsoids in the moving fish's
# frame. A nearer silhouette always wins when two swimmers cross on screen.
func _hit(origin: Vector3, ray: Vector3, center: Vector3, radius: Vector3) -> float:
	var o := (origin-center)/radius
	var d := ray/radius
	var b := o.dot(d)
	var a := d.length_squared()
	var disc := b*b-a*(o.length_squared()-1.)
	if disc < 0.:
		return INF
	var t := (-b-sqrt(disc))/a
	return t if t > 0. else INF
