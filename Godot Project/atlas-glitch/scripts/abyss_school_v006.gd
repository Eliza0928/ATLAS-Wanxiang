extends RefCounted
## The nine path anchors remain in the old layout. A fish never changes model because
## the camera moved. Only discoveries replace a slot, behind a short depth fade.
const FORMS := [
	preload("res://models/ocean_clownfish_v001.glb"),
	preload("res://models/ocean_reef_fish_v001.glb"),
	preload("res://models/ocean_parrotfish_v001.glb"),
	preload("res://models/ocean_yellow_tang_v001.glb"),
	preload("res://models/ocean_lionfish_v001.glb"),
	preload("res://models/ocean_mackerel_v001.glb")
]
const BASE := [0,5,0,5,1,5,0,5,1]
const GUEST := [0,3,1]
const LENGTHS := [.455,.412,.635,.507,.572,.543]

class Resident:
	var body: Node3D
	var pivot: Node3D
	var player: AnimationPlayer
	var meshes: Array[MeshInstance3D] = []
	var species := -1
	var waiting := -1
	var arriving := false
	var exit_time := 0.
	var visit := -1.
	var heading := 0.
	var from: Vector3
	var destination: Vector3
	var entry_side := 1.
	var phase := 0.
	var desired: Vector3

var slots: Array[Resident]=[]
var paint := {}
var clips := {}
var source: Node3D
var time := 0.

func setup(room:Node3D,mask:int) -> void:
	source=room
	for i in room.school.size():
		var track:MeshInstance3D=room.school[i].body
		track.mesh=null
		var slot:=Resident.new()
		slot.body=Node3D.new()
		slot.body.name="Resident%02d"%(i+1)
		room.add_child(slot.body)
		slot.phase=i*2.399963
		slot.heading=signf(room.school[i].forward.x)*PI*.5
		slots.append(slot)
	reset(mask)

func reset(mask:int) -> void:
	time=0.
	for i in slots.size():
		var s:=slots[i]
		var index:=GUEST.find(i)
		var species:int=2+index if index>=0 and (mask & (1<<index)) else BASE[i]
		s.waiting=-1
		s.arriving=false
		s.visit=-1.
		s.exit_time=0.
		s.body.position=source.school[i].body.global_position
		s.heading=signf(source.school[i].forward.x)*PI*.5
		s.body.rotation=Vector3(0,s.heading,0)
		if species!=s.species: _mount(s,species,i)
		_fade(s,0.)

func _coat(base:BaseMaterial3D,sp:int) -> BaseMaterial3D:
	var key:=str(sp)+"/"+base.resource_name
	if paint.has(key):return paint[key]
	var m:=base.duplicate() as BaseMaterial3D
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=base.resource_name
	if part=="Eye" or part.begins_with("Iris"):
		m.roughness=.17
		m.metallic=.14
		m.clearcoat_enabled=true
		m.clearcoat=.63
		m.clearcoat_roughness=.15
	elif not "Black" in part and not part in ["Mouth","Gill"]:
		m.roughness=.5 if m.albedo_texture else .61
		m.emission_enabled=true
		m.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission=Color(.95,.98,1.)
		m.emission_energy_multiplier=.14 if m.albedo_texture else .12
		if m.albedo_texture:m.emission_texture=m.albedo_texture
		m.rim_enabled=true
		m.rim=.105
		m.rim_tint=.74
		if m.normal_texture:
			m.normal_enabled=true
			m.normal_scale=.76
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paint[key]=m
	return m

func _mount(s:Resident,kind:int,i:int) -> void:
	if s.pivot: s.pivot.free()
	s.meshes.clear()
	s.species=kind
	var model:=FORMS[kind].instantiate() as Node3D
	s.pivot=model
	s.body.add_child(model)
	var bounds:=AABB()
	for node in model.find_children("*","MeshInstance3D",true,false):
		var piece:=node as MeshInstance3D
		var box: AABB=(s.body.global_transform.affine_inverse()*piece.global_transform)*piece.get_aabb()
		bounds=box if s.meshes.is_empty() else bounds.merge(box)
		s.meshes.append(piece)
		piece.layers=1<<14
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.extra_cull_margin=.06
		for j in piece.mesh.get_surface_count():
			var m:=piece.mesh.surface_get_material(j) as BaseMaterial3D
			if m: piece.set_surface_override_material(j,_coat(m,kind))
	var span:float=LENGTHS[kind]*(1.-.042*(i%4))
	var scale_factor:=span/bounds.size.z
	model.scale=Vector3.ONE*scale_factor
	model.position=-bounds.get_center()*scale_factor
	s.player=model.get_node("AnimationPlayer")
	if not clips.has(kind):
		var clip:=s.player.get_animation("Swim").duplicate() as Animation
		clip.loop_mode=Animation.LOOP_LINEAR
		var library:=AnimationLibrary.new()
		library.add_animation("Current",clip)
		clips[kind]=library
	s.player.add_animation_library("Reef",clips[kind])
	s.player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	s.player.play("Reef/Current")
	s.player.seek(fposmod(.382*i+.16,1.)*s.player.current_animation_length,true)

func _fade(s:Resident,value:float) -> void:
	for m in s.meshes: m.transparency=value

func call_fish(site:int) -> void:
	if site<0 or site>=3:return
	var s:=slots[GUEST[site]]
	for other in slots:
		if other!=s and other.visit>=0. and other.visit<5.4:
			other.visit=5.4
	s.entry_side=-1. if site==0 else 1.
	if s.species!=site+2:
		if s.waiting==site+2:return
		s.waiting=site+2
		s.from=s.body.position
		s.exit_time=0.
		s.visit=-1.
	else:
		s.from=s.body.position
		s.arriving=false
		_fade(s,0.)
		s.visit=0.
	s.destination=_glass_point(site)

func _glass_point(site:int) -> Vector3:
	var camera:Camera3D=source.camera
	var dir:Vector3=-camera.global_basis.z
	var focus:=Vector3([-1.86,.12,1.87][site],1.91,-5.16)
	if dir.z<-.2:
		var p:=camera.global_position+dir*((-5.16-camera.global_position.z)/dir.z)
		focus.x=clampf(p.x,-2.7,2.7)
		focus.y=clampf(p.y+.22,1.43,3.56)
	return focus

func _course(s:Resident,i:int,step:float) -> void:
	var home:Vector3=source.school[i].body.global_position
	var crosswind:=Vector3(.0,.048*sin(time*1.13+s.phase),.092*cos(time*.68+s.phase))
	s.desired=home+crosswind
	if s.waiting>=0:
		s.exit_time+=step
		var f:=smoothstep(0.,.94,s.exit_time)
		s.desired=s.from+Vector3(s.entry_side*1.38,.32,-2.7)*f
		_fade(s,smoothstep(.21,.93,s.exit_time))
		if s.exit_time>=.94:
			_mount(s,s.waiting,i)
			s.waiting=-1
			s.arriving=true
			s.visit=0.
			s.from=s.destination+Vector3(1.16*s.entry_side,.27,-1.65)
			s.desired=s.from
			s.heading=-s.entry_side*1.01
			s.body.position=s.from
			_fade(s,1.)
	elif s.visit>=0.:
		s.visit+=step
		var site:=GUEST.find(i)
		var swing:=Vector3(.39*sin(s.visit*1.16+.7)*s.entry_side,.095*sin(s.visit*2.1),.085*sin(s.visit*1.66))
		if s.visit>1.5 and s.visit<5.4:
			s.destination=s.destination.lerp(_glass_point(site),1.-exp(-step*1.22))
		var near:=s.from.lerp(s.destination+swing,smoothstep(.0,1.85,s.visit))
		s.desired=near.lerp(s.desired,smoothstep(5.4,8.8,s.visit))
		if s.arriving:
			_fade(s,1.-smoothstep(0.,.81,s.visit))
			if s.visit >= .81:s.arriving=false
		if s.visit>=8.8:s.visit=-1.

func advance(delta:float) -> void:
	time+=delta
	for i in slots.size(): _course(slots[i],i,delta)
	for pass_id in 2:
		for i in slots.size():
			var a:=slots[i]
			for j in range(i):
				var b:=slots[j]
				var gap:=a.desired-b.desired
				var need:float=(LENGTHS[a.species]+LENGTHS[b.species])*.46
				if gap.length_squared()<need*need:
					var shift:Vector3=(gap.normalized() if not gap.is_zero_approx() else Vector3.UP)*.5*(need-gap.length())
					a.desired+=shift
					b.desired-=shift
	for i in slots.size():
		var s:=slots[i]
		s.desired.z=minf(-4.98,s.desired.z)
		var velocity:=s.desired-s.body.position
		var turn:float=source.school[i].turn+signf(source.school[i].forward.x)*PI*.5
		if s.visit>=0. or s.waiting>=0:
			if s.visit>1.45 and s.visit<5.55:
				turn=-s.entry_side*(1.30+.25*sin(s.visit*1.42))
			elif velocity.length_squared()>.00000001:
				turn=atan2(velocity.x,velocity.z)
		s.heading=rotate_toward(s.heading,turn,delta*2.18)
		var bend:=clampf(angle_difference(s.heading,turn),-.24,.24)
		s.body.rotation=Vector3(.042*sin(time*2.+s.phase),s.heading,-.34*bend)
		s.body.position=s.desired
		s.player.advance(delta*(.72+.045*(i%5)+.16*source.response+(.20 if s.visit>=0. and s.visit<1.6 else .0)))
