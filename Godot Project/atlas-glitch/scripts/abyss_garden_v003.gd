extends RefCounted
## Two loose fronds frame each end of the view, leaving the swimming corridor clear.
const FROND = preload("res://shaders/abyss_frond_v003.gdshader")
const ENAMEL = preload("res://shaders/abyss_inlay_v003.gdshader")

static func apply(layout: Node3D) -> ShaderMaterial:
	var deck := layout.find_child("AbyssDeck",true,false) as MeshInstance3D
	for slot in deck.mesh.get_surface_count():
		var base := deck.get_active_material(slot) as BaseMaterial3D
		if base.resource_name in ["Abyss | inset deck","Abyss | alcove cushions","Abyss | tide green"]:
			var band := ShaderMaterial.new()
			band.shader = ENAMEL
			band.set_shader_parameter("pigment",base.albedo_color)
			deck.set_surface_override_material(slot,band)
	var rng := RandomNumberGenerator.new()
	rng.seed = 219755
	var points := PackedVector3Array()
	var data := PackedVector2Array()
	var indices := PackedInt32Array()
	# Low beds of ribbon weed cross the sill, with taller blades at both ends.
	for site: Vector4 in [Vector4(-3.93,.19,-5.16,1.42),Vector4(-3.14,.13,-4.93,.78),
			Vector4(-2.01,.15,-4.97,.47),Vector4(-.81,.088,-5.13,.41),
			Vector4(.77,.08,-5.22,.42),Vector4(1.84,.13,-4.96,.60),
			Vector4(2.78,.18,-5.09,.72),Vector4(3.97,.14,-5.24,1.66)]:
		for f in 29:
			var a := rng.randf_range(-PI,PI)
			var dx := rng.randf_range(-.35,.35)
			var h: float = site.w*rng.randf_range(.4,1.13)*(1.-absf(dx)*.80)
			var foot := Vector3(site.x+dx,site.y,site.z+rng.randf_range(-.12,.12))
			var bend: float = rng.randf_range(-.38,.42)*h
			var stride := rng.randf_range(.014,.044)
			var spin := rng.randf_range(.45,2.9)
			var shade := rng.randf()
			for i in 11:
				var v := i/10.
				var centre := foot + Vector3(bend*v*v+.073*sin(v*5.7+a)*v,h*v,.094*v*cos(a+3.*v))
				var phi := a + v*spin
				var wide := stride*(.27+sin(PI*pow(v,.88))*.85)*(1.-pow(v,5.))
				var tangent := Vector3(cos(phi),0,sin(phi))
				var k := points.size()
				points.append(centre-tangent*wide)
				points.append(centre+tangent*wide)
				data.append(Vector2(-1.-shade,v))
				data.append(Vector2(1.+shade,v))
				if i>0:
					indices.append_array(PackedInt32Array([k-2,k-1,k,k,k-1,k+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = data
	arrays[Mesh.ARRAY_INDEX] = indices
	var patch := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	patch.mesh = mesh
	patch.name = "AbyssRibbonGarden"
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var frond := ShaderMaterial.new()
	frond.shader = FROND
	patch.material_override = frond
	layout.add_child(patch)
	return frond
