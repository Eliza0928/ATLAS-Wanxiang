extends RefCounted
const SEA := preload("res://shaders/abyss_pelagic_v006.gdshader")
const STONE := preload("res://shaders/abyss_reef_v006.gdshader")
const WAVE := preload("res://shaders/ocean_swell_v001.png")
const CORAL := preload("res://shaders/ocean_floor_v001.jpg")
const NEAR := 1 << 14
var key:DirectionalLight3D

func setup(room:Node3D) -> void:
	var portal:=room.get_node("Layout").find_child("AbyssOcean",true,false) as MeshInstance3D
	portal.scale=Vector3(3.,3.,1.)
	var rock:=preload("res://shaders/abyss_basalt_v006.gdshader")
	for label in ["AbyssReef","AbyssTideGarden"]:
		var group:=room.get_node("Layout").find_child(label,true,false) as MeshInstance3D
		for i in group.mesh.get_surface_count():
			var surface:=group.mesh.surface_get_material(i)
			if surface and surface.resource_name in ["Ocean | basalt","Ocean | shelf","Abyss | blue titanium"]:
				var mat:=ShaderMaterial.new()
				mat.shader=rock
				mat.set_shader_parameter("mineral",CORAL)
				group.set_surface_override_material(i,mat)
	room.sky.shader=SEA
	room.sky.set_shader_parameter("ripple",WAVE)
	room.sky.set_shader_parameter("violet",float(room.mood))
	room.shelf_finish.shader=STONE
	room.shelf_finish.set_shader_parameter("floor_color",CORAL)
	room.shelf_finish.set_shader_parameter("ripple",WAVE)
	key=DirectionalLight3D.new()
	key.name="SurfaceBounce"
	key.light_cull_mask=NEAR
	key.light_color=Color("#ffefdb")
	key.light_energy=.93
	key.light_specular=.53
	key.light_volumetric_fog_energy=0.0
	key.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	key.basis=Basis.looking_at(Vector3(.36,-.65,-.76))
	room.add_child(key)
	# The cool edge comes from behind, illuminating fins without bleaching the cabin.
	var rim:=DirectionalLight3D.new()
	rim.name="CyanBackscatter"
	rim.light_cull_mask=NEAR
	rim.light_color=Color("#62deff")
	rim.light_energy=.68
	rim.light_specular=.62
	rim.light_volumetric_fog_energy=0.
	rim.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	rim.basis=Basis.looking_at(Vector3(-.15,-.43,.82))
	room.add_child(rim)
	room.water.set_shader_parameter("caustics_speed",.018)
	room.water.set_shader_parameter("caustics_scale",5.5)
	room.water.set_shader_parameter("caustics_power",1.87)
	room.water.set_shader_parameter("caustics_strength",.615 if room.mood==1 else .68)

func advance(seconds:float) -> void:
	key.light_energy=.93+.10*sin(seconds*.55)+.045*sin(seconds*1.08)
