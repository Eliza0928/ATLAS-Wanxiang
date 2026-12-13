extends RefCounted
## Blossom clusters grow from the actual crown meshes. All flowers use one
## instanced mesh, without new collision surfaces, texture files or lights.
var rng := RandomNumberGenerator.new()
var poses: Array[Transform3D] = []
var colors: Array[Color] = []

func plant(room: Node3D) -> MultiMeshInstance3D:
	rng.seed = 1907
	for crown: MeshInstance3D in room.find_children("*","MeshInstance3D",true,false):
		var key := crown.name.to_lower()
		if not ("overhead leaf" in key and ("crown" in key or "spray" in key)): continue
		var bounds: AABB = crown.global_transform * crown.get_aabb()
		var center := room.to_local(bounds.get_center())
		if center.x > 1.16 or rng.randf() > .69: continue
		var length := rng.randf_range(.14,.57)
		var count := int(length * 21.)
		var start := center + Vector3(rng.randf_range(-.13,.13),.035,.055)
		var tint := Color("fff2dc") if rng.randf() < .23 else Color("ff9eaa")
		for i in count:
			var k := float(i) / float(count)
			var a := float(i) * 2.4
			var radial := Vector3(cos(a),0,sin(a))
			var pos := start + radial*(.074-.052*k) - Vector3.UP*k*length
			_add(pos,(radial + Vector3.DOWN*(k+.32)).normalized(),(.096-.054*k)*rng.randf_range(.75,1.13),tint.lerp(Color("fff5dc"),k*.68))
	# Rest a few small, cupped flowers among the moss at the bed and reading nook.
	for strip in [Vector3(-1.08,0,1.08),Vector3(-1.85,0,1.68),Vector3(-1.36,0,-1.1),Vector3(.82,0,-2.42),Vector3(2.97,0,-2.18),Vector3(-2.96,0,.24)]:
		for i in 14:
			var pos: Vector3 = strip + Vector3(rng.randf_range(-.36,.36),.023,rng.randf_range(-.19,.19))
			var normal := Vector3(rng.randf_range(-.3,.3),1,rng.randf_range(-.3,.3)).normalized()
			_add(pos,normal,rng.randf_range(.046,.107), Color("ffb8a4").lerp(Color("fffbe8"),rng.randf()))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = _flower()
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
		batch.set_instance_color(i,colors[i])
	var blooms := MultiMeshInstance3D.new()
	blooms.name = "PearlBlossoms"
	blooms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blooms.multimesh = batch
	room.add_child(blooms)
	return blooms

func _add(at: Vector3, axis: Vector3, size: float, tint: Color) -> void:
	var basis := Basis(Quaternion(Vector3.UP,axis)).rotated(axis,rng.randf_range(0.,TAU))
	poses.append(Transform3D(basis.scaled(Vector3.ONE*size),at))
	colors.append(tint.srgb_to_linear())

func _flower() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Color(1.,.45,.08)
	for i in 5:
		var a := float(i)*TAU/5.
		var along := Vector3(cos(a),0,sin(a))
		var across := Vector3(-sin(a),0,cos(a))
		var base := Vector3.UP*.10
		var points := [Vector3.ZERO,along*.40-across*.29,along*.79-across*.38+Vector3.UP*.16,
				along*.96-across*.23+Vector3.UP*.34,along*.90+Vector3.UP*.29,
				along*.96+across*.23+Vector3.UP*.34,along*.79+across*.38+Vector3.UP*.16,
				along*.40+across*.29,Vector3.ZERO]
		for j in 8:
			surface.set_color(center)
			surface.set_normal(Vector3.UP)
			surface.add_vertex(base + along*.18)
			for index in [j+1,j]:
				var p: Vector3 = points[index]
				surface.set_normal((Vector3.UP-p*.48).normalized())
				surface.set_color(Color.WHITE if p.length()>.5 else Color(1.,.66,.43))
				surface.add_vertex(p)
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .84
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission = Color("ffe6d2")
	mat.emission_energy_multiplier = .43
	surface.set_material(mat)
	return surface.commit()
