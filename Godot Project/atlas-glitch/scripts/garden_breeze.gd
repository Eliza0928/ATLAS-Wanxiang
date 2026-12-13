extends Node
var butterflies: Array[Node3D] = []
var origins: Array[Transform3D] = []
var leaves: Array[Node3D] = []
var leaf_origins: Array[Transform3D] = []
var clock := 0.0
func setup(room:Node3D):
	for node in room.find_children("*","MeshInstance3D",true,false):
		var key:=str(node.name).to_lower().replace(" ","").replace("_","")
		if key.begins_with("edenbutterfly"):
			butterflies.append(node);origins.append(node.transform)
			# Original generated butterflies are single meshes; deform wings locally.
			var box: AABB = node.get_aabb()
			var normal_axis:=0;var span_axis:=0
			for j in 3:
				if box.size[j]<box.size[normal_axis]:normal_axis=j
				if box.size[j]>box.size[span_axis]:span_axis=j
			for i in node.mesh.get_surface_count():
				var original=node.get_active_material(i)
				if not original is StandardMaterial3D:continue
				var shader:=Shader.new()
				shader.code="""shader_type spatial;
render_mode cull_disabled;
uniform sampler2D color_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool has_texture = false;
uniform vec3 center;
uniform int span_axis = 0;
uniform int normal_axis = 1;
uniform float phase = 0.0;
void vertex(){float side=VERTEX[span_axis]-center[span_axis]; VERTEX[normal_axis]+=abs(side)*sin(TIME*15.0+phase)*0.55;}
void fragment(){ALBEDO=tint.rgb; if(has_texture){ALBEDO*=texture(color_tex,UV).rgb;} ROUGHNESS=0.8;}
"""
				var material:=ShaderMaterial.new();material.shader=shader
				material.set_shader_parameter("tint",original.albedo_color)
				material.set_shader_parameter("has_texture",original.albedo_texture!=null)
				if original.albedo_texture:material.set_shader_parameter("color_tex",original.albedo_texture)
				material.set_shader_parameter("center",box.get_center());material.set_shader_parameter("span_axis",span_axis);material.set_shader_parameter("normal_axis",normal_axis)
				material.set_shader_parameter("phase",butterflies.size()*1.7)
				node.set_surface_override_material(i,material)
		elif key.begins_with("edenoverheadleaf") or key.begins_with("edenunderstoryspray"):
			var blade := node.get_active_material(0) as StandardMaterial3D
			if blade and ("spray" in key or "crown" in key):
				blade.vertex_color_use_as_albedo = true
				blade.vertex_color_is_srgb = false
			leaves.append(node);leaf_origins.append(node.transform)
func apply_time(seconds:float):
	clock=seconds
	for i in butterflies.size():
		var phase:=seconds*.85+i*2.4
		butterflies[i].transform=origins[i]
		butterflies[i].position+=Vector3(.18*sin(phase),.10*sin(phase*1.5),.13*(cos(phase)-1))
		butterflies[i].rotate_y(.16*sin(phase))
	for i in leaves.size():
		leaves[i].transform=leaf_origins[i]
		leaves[i].rotate_y(.008*sin(seconds*.7+i*.4))
		leaves[i].rotate_z(.006*sin(seconds*.9+i*.7))
func _process(dt):apply_time(clock+dt)
