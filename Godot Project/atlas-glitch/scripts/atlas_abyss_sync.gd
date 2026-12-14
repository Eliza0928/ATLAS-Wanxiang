extends Node3D
## Restore the authored fittings without replacing the Residents room, camera,
## furniture collisions, inventory or interaction controller.
const Swap := preload("res://scripts/abyss_decor_base_v007.gd")
const DIAL := "res://models/abyss_feeder_dial_v001.glb"
const EELGRASS := "res://models/abyss_eelgrass_v001.glb"
const GRASS_HEIGHT := 0.38
const GRASS_SEAT := Vector3(2.35, 0.221, -5.51)
# Artwork ends at Z -1.852 and the brass timer starts at Z -1.598.
# A 216 mm body leaves 19 mm of clearance on both sides.
const PRESS_FOOT := Vector3(3.600, .826, -1.725)
const PRESS_SCALE := .80
const DIAL_CUT := {
	"AbyssLab_Amber_glow": [1872,1222,1872], "AbyssLab_Phosphor": [1059,728,1059],
	"AbyssLab_Reef_monitor": [188,0,188],
}

var room
var game
var grass_meshes: Array[MeshInstance3D] = []
var chronometer := preload("res://scripts/abyss_hourglass_v011.gd").new()
var beacon := preload("res://scripts/abyss_beacon_v014.gd").new()
var press
var shell_voice := AudioStreamPlayer3D.new()
const SHELL_POINT := Vector3(-4.008,.977,2.503)
var furnishings := preload("res://scripts/abyss_current_furnishings_v013.gd").new()


static func install(host) -> Node3D:
	var sea = host.abyss_update
	if not sea or not sea.lumen_enabled:
		return null
	var existing := sea.get_node_or_null("AbyssSync") as Node3D
	if existing:
		return existing
	var collection := new()
	collection.name = "AbyssSync"
	collection.game = host
	collection.room = sea
	sea.add_child(collection)
	collection._fit()
	return collection


func _fit() -> void:
	for part in [preload("res://scripts/abyss_canopy_v011.gd").new(),
			preload("res://scripts/abyss_window_trim_v011.gd").new(),
			preload("res://scripts/abyss_gill_v011.gd").new()]:
		if part.setup(room, self):
			part.set_enabled(true)
		else:
			push_warning("No compatible mounting for " + part.MODEL)
	_install_shell()
	_fit_clock(game.hourglasses[0].pivot)
	_fit_dial(room.get_node("Layout/AbyssFeeder"))
	_install_eelgrass(load(EELGRASS) as PackedScene)
	furnishings.name = "CurrentFurnishings"
	add_child(furnishings)
	furnishings.setup(room)
	beacon.name = "ReturnBeacon"
	add_child(beacon)
	# The original v015 position overlapped the player's custom art slot.
	# Keep the print tray between the aquarium and the diving instruments.
	# The visitor portrait sheet lives in the mounted Residents pack. Resolve
	# this script after the ReleaseAssets autoload has registered that sheet.
	press = load("res://scripts/abyss_fish_press_v015.gd").new()
	press.name = "FishPress"
	press.position = PRESS_FOOT
	press.scale = Vector3.ONE * PRESS_SCALE
	press.rotation.y = -PI * .5
	add_child(press)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _fit_clock(pivot: Node3D) -> void:
	# Replace only the visual on the existing flip pivot. Its marker, particles,
	# hotkeys and the guest's gravity controls stay in the same place.
	var prior := pivot.get_child(0) as Node3D
	if chronometer.setup(room, pivot):
		chronometer.root.position = Vector3.ZERO
		var model := chronometer.root.get_child(0) as Node3D
		model.position = Vector3.ZERO
		model.scale = Vector3.ONE * (.42 / 1.800064)
		prior.hide()
	else:
		chronometer.root.free()
		push_warning("Retaining original diving hourglass")


func _install_shell() -> void:
	# Leave the two velvet pads in front of the pearl free for player creations.
	var shell := preload("res://models/lambis_shell_2k_v001.glb").instantiate() as Node3D
	shell.name = "LambisShell"
	shell.position = Vector3(SHELL_POINT.x,.9402,SHELL_POINT.z)
	shell.scale = Vector3.ONE*1.52
	shell.rotation.y = .12
	add_child(shell)
	var surface := shell as MeshInstance3D
	if not surface:
		surface = shell.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var source := surface.get_active_material(0) as BaseMaterial3D
	var nacre := ShaderMaterial.new()
	nacre.shader = preload("res://shaders/abyss_nacre_v003.gdshader")
	nacre.set_shader_parameter("pattern_map",source.albedo_texture)
	nacre.set_shader_parameter("relief_map",source.normal_texture)
	nacre.set_shader_parameter("surface_map",source.roughness_texture)
	surface.set_surface_override_material(0,nacre)
	room._add_contact(shell, Vector3.ZERO, .067)
	var contact := shell.get_node("Contact") as Sprite3D
	contact.position.y=.0008
	contact.scale.y=.56
	shell_voice.name = "ShellResonance"
	shell_voice.position = SHELL_POINT
	shell_voice.unit_size = 1.3
	shell_voice.max_distance = 3.
	shell_voice.volume_db = -9.
	add_child(shell_voice)


func listen() -> String:
	if not shell_voice.stream:
		# A short filtered surf wash with two narrow, gently beating resonances.
		var rng := RandomNumberGenerator.new()
		rng.seed = 7028
		var rate := 22050
		var bytes := PackedByteArray()
		bytes.resize(rate*6)
		var slow := 0.
		var foam := 0.
		for i in rate*3:
			var t := float(i)/rate
			var noise := rng.randf_range(-1.,1.)
			foam += .25*(noise-foam)
			slow += .05*(foam-slow)
			var swell := sin(PI*t/3.)*(.76+.23*sin(4.8*t))
			var hum := .063*sin(1312.*t+.28*sin(7.*t))+.038*sin(1322.*t)
			var sound := (slow*1.7+foam*.23+hum)*swell
			bytes.encode_s16(i*2,int(clampf(sound,-1.,1.)*32000))
		var wave := AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = rate
		wave.data = bytes
		shell_voice.stream = wave
	shell_voice.play()
	return "听，螺壳里藏着一阵退潮声。"


func add_targets(targets: Array[Dictionary]) -> void:
	targets.append({"id":"lambis_shell","title":"蜘蛛螺","verb":"听潮","point":SHELL_POINT,
		"span":.207,"kind":6,"line":""})
	targets.append({"id":"fish_press", "title":"鱼影压印机", "verb":"印明信片",
		"point":press.to_global(Vector3(-.032, .076, .016)), "span":.238, "kind":4, "line":""})


func print_visitor() -> String:
	var key: String = room.get_node("MarineSwimmer").active_key
	if press.imprint(key, game.camera):
		return "印下了%s的身影。" % press.DESK.SPECIES[key]
	return "等纸从滚筒里出来，再印一张吧。"


func _process(delta: float) -> void:
	if not is_visible_in_tree() or game.world != 0:
		if shell_voice.playing: shell_voice.stop()
		return
	if get_tree().paused and not (game.residents and game.residents.play and game.residents.play.moments.visible):
		return
	# The lamp and leaves remain alive when viewing the sea from the chair.
	beacon.advance(room.t, room.mood)
	if is_instance_valid(chronometer.root):
		chronometer.advance(delta)
	press.advance(delta, game.camera)
	var t: float = room.t
	var bend := 0.50 + 0.37 * sin(t * 0.65) + 0.11 * sin(t * 1.29)
	for part in grass_meshes:
		part.set_blend_shape_value(0, bend)


func _fit_dial(host: MeshInstance3D) -> void:
	# Preserve the transparent hopper and the original feeding target.
	var right := Vector3(cos(.69), 0, sin(.69))
	var normal := Vector3(-sin(.69)*sin(.978), cos(.978), cos(.69)*sin(.978))
	var center := Vector3(-.333*sin(.69), -.04, .333*cos(.69))
	var seat := Transform3D(Basis(right, normal.cross(right), normal), center + normal * .0122)
	var pair := _cut_dial(host, seat)
	if pair.is_empty():
		push_warning("Retaining original feeder controls")
		return
	var model := (load(DIAL) as PackedScene).instantiate() as Node3D
	var mount := Node3D.new()
	mount.name = "FeederDial"
	add_child(mount)
	mount.add_child(model)
	var bounds := AABB()
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var box := mount.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	if not bounds.has_volume():
		mount.free()
		return
	var factor := .274 / maxf(bounds.size.x, bounds.size.y)
	var fitted := Vector3(factor, factor, minf(factor, .062 / bounds.size.z))
	var anchor := bounds.get_center()
	anchor.z = bounds.position.z
	mount.global_transform = host.global_transform * seat * Transform3D(Basis.from_scale(fitted), -anchor * fitted)
	mount.set_meta("contact_plane", host.global_transform * seat)
	_light_controls(mount)
	var pairs: Array[Dictionary] = [pair]
	Swap.apply(pairs, true)


func _light_controls(mount: Node3D) -> void:
	# The working face points away from the panoramic window. A shielded local light
	# keeps the engraved marks legible while leaving the resident fish and tank unlit.
	for piece: MeshInstance3D in mount.find_children("*","MeshInstance3D",true,false):
		for s in piece.mesh.get_surface_count():
			var source := piece.get_active_material(s) as BaseMaterial3D
			if not source: continue
			var finish := source.duplicate() as BaseMaterial3D
			finish.metallic *= 0.75
			finish.emission_enabled = true
			finish.emission = Color.BLACK
			finish.emission_texture = source.albedo_texture
			finish.emission_energy_multiplier = 0.17
			piece.set_surface_override_material(s, finish)
	var seat: Transform3D = mount.get_meta("contact_plane")
	var lamp := SpotLight3D.new()
	lamp.name = "ReadingLight"
	mount.add_child(lamp)
	lamp.look_at_from_position(seat * Vector3(-0.11,0.13,0.41),seat.origin)
	lamp.light_color = Color("#ffead6")
	lamp.light_energy = 0.30
	lamp.light_specular = 0.26
	lamp.spot_range = 0.67
	lamp.spot_angle = 34.
	lamp.light_volumetric_fog_energy = 0.


func _cut_dial(host: MeshInstance3D, seat: Transform3D) -> Dictionary:
	var original := host.mesh as ArrayMesh
	var edited := original.duplicate() as ArrayMesh
	edited.shadow_mesh = null
	var overrides: Array[Material] = []
	var changed := 0
	var seat_inverse := seat.affine_inverse()
	var box := AABB(Vector3(-0.144,-0.144,-0.005),Vector3(0.288,0.288,0.040))
	for i in original.get_surface_count():
		overrides.append(host.get_surface_override_material(i))
		if overrides[i]: edited.surface_set_material(i, overrides[i])
	for i in range(original.get_surface_count()-1,-1,-1):
		var mat := original.surface_get_material(i)
		if not mat or not DIAL_CUT.has(mat.resource_name): continue
		var run: Array = DIAL_CUT[mat.resource_name]
		var arrays := original.surface_get_arrays(i)
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if ids.size() != int(run[0]) * 3: return {}
		var first := int(run[1])*3
		var end := int(run[2])*3
		for j in range(first,end):
			if not box.has_point(seat_inverse * vertices[ids[j]]): return {}
		var kept := ids.slice(0,first)
		kept.append_array(ids.slice(end))
		edited.surface_remove(i)
		if not kept.is_empty():
			arrays[Mesh.ARRAY_INDEX] = kept
			edited.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			edited.surface_set_material(edited.get_surface_count()-1, overrides[i] if overrides[i] else mat)
		changed += 1
	if changed != DIAL_CUT.size(): return {}
	return {"node":host, "original":original, "detail":edited, "overrides":overrides}


func _install_eelgrass(asset: PackedScene) -> void:
	if not asset: return
	var specimen := asset.instantiate() as Node3D
	if not specimen: return
	var mount := Node3D.new()
	mount.name = "Eelgrass"
	add_child(mount)
	mount.add_child(specimen)
	var parts: Array[Node] = specimen.find_children("*", "MeshInstance3D", true, false)
	if specimen is MeshInstance3D: parts.append(specimen)
	var bounds := AABB()
	for part: MeshInstance3D in parts:
		if part.mesh:
			var local_box := mount.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
			bounds = bounds.merge(local_box) if bounds.has_surface() else local_box
	if bounds.size.y <= 0.0001:
		mount.free()
		return
	var scale_factor := GRASS_HEIGHT / bounds.size.y
	mount.scale = Vector3.ONE * scale_factor
	mount.rotation.y = deg_to_rad(-14.)
	# The delivered origin is the centre of the root pad; its leaning leaves
	# intentionally make the canopy's bounding box asymmetric.
	var bottom := Vector3(0.0, bounds.position.y, 0.0)
	mount.position = GRASS_SEAT - mount.basis * bottom
	for part: MeshInstance3D in parts:
		if part.mesh is ArrayMesh:
			# Share the fish's daylight and cyan rim so the olive blades and
			# grains in the dark sand read through the observation window.
			part.layers |= room.optics.NEAR
			_add_blade_sway(part)


func _add_blade_sway(part: MeshInstance3D) -> void:
	# A morph target keeps every original UV, PBR texture and surface material. Lower
	# vertices (sand, rhizomes, stones) receive exactly zero displacement.
	var source := part.mesh as ArrayMesh
	var bent := ArrayMesh.new()
	bent.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	bent.add_blend_shape("Tidal bend")
	var to_world := part.global_transform
	var to_local := to_world.basis.inverse()
	var overrides: Array[Material] = []
	for s in source.get_surface_count():
		overrides.append(part.get_surface_override_material(s))
		var surface := source.surface_get_arrays(s)
		var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX].duplicate()
		for j in vertices.size():
			var point := to_world * vertices[j]
			var height := clampf((point.y - GRASS_SEAT.y) / GRASS_HEIGHT, 0.0, 1.0)
			var bend := smoothstep(0.24, 1.0, height)
			var wake := 0.86 + 0.14 * sin((point.x + point.z) * 17.0)
			vertices[j] += to_local * (Vector3(0.061, -0.009, 0.010) * bend * wake)
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = vertices
		shape[Mesh.ARRAY_NORMAL] = surface[Mesh.ARRAY_NORMAL]
		shape[Mesh.ARRAY_TANGENT] = surface[Mesh.ARRAY_TANGENT]
		bent.add_surface_from_arrays(source.surface_get_primitive_type(s), surface, [shape])
		bent.surface_set_material(s, source.surface_get_material(s))
	part.mesh = bent
	for s in overrides.size():
		part.set_surface_override_material(s, overrides[s])
	var axis_scale := to_world.basis.get_scale().abs()
	part.extra_cull_margin = 0.08 / maxf(0.001, axis_scale[axis_scale.min_axis_index()])
	grass_meshes.append(part)
