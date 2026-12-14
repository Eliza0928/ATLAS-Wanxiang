shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D ground : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 furniture;
varying float facing;

void vertex(){
	furniture = VERTEX;
	facing = NORMAL.y;
}

void fragment(){
	vec2 st = (furniture.xz - vec2(1.71,-1.91)).yx * vec2(.83,.61);
	float face = smoothstep(.787,.799,furniture.y)*smoothstep(.42,.94,facing);
	vec3 paint = texture(ground,UV).rgb;
	vec3 oak = texture(wood,st).rgb;
	// Preserve the original edge band and the light reflected by the book.
	float height = dot(oak,vec3(.22,.67,.11));
	vec3 veneer = paint * clamp(.6+height*1.46,.66,1.28);
	ALBEDO = mix(paint, mix(veneer,oak*vec3(1.29,1.46,1.53),.26),face);
	ROUGHNESS = mix(.58,.39+.42*texture(grain,st).r,face);
	SPECULAR = .28;
	// The desktop is part of a UV atlas. Orient the fine grain in object
	// space, independent of the rotations of the individually baked islands.
	vec2 ripple = texture(relief,st).rg*2.-1.;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(ripple.y,0.,ripple.x)*.5*face);
}
