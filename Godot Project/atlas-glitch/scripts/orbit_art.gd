extends RefCounted
## Local instance finishes preserve the imported glTFs and the hit geometry.
static func setup(game) -> void:
	var station: Node3D = game.rooms[1]
	var accent: Node3D = game.window_accents
	var shell := station.get_node("OrbitShell/Visuals")
	var paints := [{}, {}]
	for node: MeshInstance3D in shell.find_children("*","MeshInstance3D",true,false):
		if not node.mesh: continue
		for slot in node.mesh.get_surface_count():
			var src := node.get_active_material(slot) as StandardMaterial3D
			if not src or src.resource_name != "MoonGray": continue
			var floor_section := "Floor" in node.name
			var palette: Dictionary = paints[int(floor_section)]
			if not palette.has(src):
				var paint := src.duplicate() as StandardMaterial3D
				paint.albedo_color = Color("41556a") if floor_section else Color("586b81")
				paint.roughness = .56
				paint.metallic = .17
				palette[src] = paint
			node.set_surface_override_material(slot, palette[src])
	for node: MeshInstance3D in game.cockpit.find_children("*","MeshInstance3D",true,false):
		if not node.mesh: continue
		for slot in node.mesh.get_surface_count():
			var src := node.get_active_material(slot) as StandardMaterial3D
			if src and "ceramic ivory" in src.resource_name:
				var paint := src.duplicate() as StandardMaterial3D
				paint.albedo_color = Color("ffefd5")
				paint.metallic = .15
				paint.roughness = .27
				node.set_surface_override_material(slot,paint)

	var lantern: MeshInstance3D = game.pieces[1].Beacon
	for slot in lantern.mesh.get_surface_count():
		var base := lantern.get_active_material(slot) as StandardMaterial3D
		if base and base.emission_enabled:
			var amber := ShaderMaterial.new()
			amber.shader = preload("res://shaders/orbit_lantern.gdshader")
			lantern.set_surface_override_material(slot, amber)
	game.lamps[0].light_specular = .26
	game.lamps[0].light_size = .6
	_fill(accent, Vector3(1.8,3.01,.52), "ffcf9c", .86, 4.7)
	_fill(accent, Vector3(3.7,1.8,-2.8), "83baff", .62, 4.12)
	_fill(accent, Vector3(3.55,.36,1.45), "ffad77", .18, 2.25)
	_fill(accent, Vector3(2.62,1.26,.68), "5adcff", .27, 1.6)
	var lights := _panel(station,"Aurora",Vector2(170,68),Vector3(-14,13,-63),
			preload("res://shaders/orbit_aurora.gdshader"))
	lights.extra_cull_margin = 2.
	var dial := _panel(accent, "OrbitDial",Vector2(2.24,2.24),Vector3(4.425,2.83,-1.45),
			preload("res://shaders/orbit_engraving.gdshader"))
	dial.rotation.y = -PI/2.
	var lettering := Label3D.new()
	lettering.name = "StationMark"
	lettering.text = "O R B I T    /    0 2"
	lettering.pixel_size = .0027
	lettering.font_size = 60
	lettering.modulate = Color("ecbc81")
	lettering.outline_size = 0
	lettering.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lettering.position = Vector3(4.425,1.55,-1.45)
	lettering.rotation.y = -PI/2.
	accent.add_child(lettering)
	# The aft hatch faces the entrance. A small enamel badge echoes the
	# wall's orbital chart without rotating the seat or changing the collider.
	var panel := game.cockpit.find_child("*Aft*avionics door",true,false) as MeshInstance3D
	if panel:
		var bounds: AABB = panel.global_transform * panel.get_aabb()
		var front := bounds.get_center()
		front.z = bounds.end.z + .021
		_dial_base(station,front, .21,.118,Color("b08750"),.72)
		_dial_base(station,front+Vector3.BACK*.008, .187,.025,Color("102d44"),.25)
		_panel(station,"AftMark",Vector2(.354,.354),front+Vector3.BACK*.011,
			preload("res://shaders/orbit_engraving.gdshader"))

static func _dial_base(room: Node3D, front: Vector3, radius: float, depth: float, tint: Color, metal: float):
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 48
	mesh.height = depth
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.metallic = metal
	paint.roughness = .36
	mesh.material = paint
	var mount := MeshInstance3D.new()
	mount.name = "BadgeRim" if metal > .5 else "Enamel"
	mount.mesh = mesh
	mount.rotation.x = PI*.5
	mount.position = front + Vector3.FORWARD * depth*.5
	room.add_child(mount)

static func _panel(parent: Node3D, label: String, extent: Vector2, at: Vector3, shader: Shader) -> MeshInstance3D:
	var plane := QuadMesh.new()
	plane.size = extent
	var paint := ShaderMaterial.new()
	paint.shader = shader
	var panel := MeshInstance3D.new()
	panel.name = label
	panel.position = at
	panel.mesh = plane
	panel.material_override = paint
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(panel)
	return panel

static func _fill(parent: Node3D, at: Vector3, tint: String, intensity: float, radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color(tint)
	lamp.light_energy = intensity
	lamp.omni_range = radius
	lamp.light_specular = .048
	lamp.light_size = .28
	lamp.omni_attenuation = .88
	lamp.light_volumetric_fog_energy = 0.
	parent.add_child(lamp)
