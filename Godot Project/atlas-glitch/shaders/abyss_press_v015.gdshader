// The original fitted GLB is a single piece. Turn the handle in mesh
// coordinates about its measured shaft, without moving the four feet.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D finish : hint_default_white, filter_linear_mipmap_anisotropic;
uniform float turn = 0.0;
uniform float light = 0.0;
varying float roller;

void vertex() {
	vec2 pivot = vec2(0.112, -0.278);
	vec2 radial = VERTEX.yz - pivot;
	roller = (1.0 - smoothstep(0.16, 0.23, length(radial))) * (1.0 - step(0.49, abs(VERTEX.x + 0.22)));
	if (VERTEX.x > 0.454 && length(radial) < 0.36) {
		float a = turn * smoothstep(0.454, 0.486, VERTEX.x);
		mat2 spin = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX.yz = pivot + spin * radial;
		NORMAL.yz = spin * NORMAL.yz;
	}
}

void fragment() {
	vec3 ink = texture(pigment, UV).rgb;
	vec2 orm = texture(finish, UV).gb;
	ALBEDO = ink;
	ROUGHNESS = clamp(orm.x, 0.31, 0.86);
	METALLIC = orm.y * 0.64;
	EMISSION = ink * 0.12 + vec3(0.8, 0.49, 0.20) * roller * light;
}
