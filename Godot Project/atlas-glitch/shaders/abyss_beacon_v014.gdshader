shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D glaze : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color;
uniform float tide = 0.5;
varying float height;

void vertex() {
	// The original fitted GLB keeps its vertices in the range -0.90 to +0.90.
	height = VERTEX.y / 1.80 + 0.5;
}

void fragment() {
	vec3 dye = texture(glaze, UV).rgb;
	vec2 finish = texture(orm, UV).gb;
	float glass = smoothstep(0.34, 0.48, height);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.3);
	float core = 1.0 - smoothstep(0.53, 1.0, height);
	float glow = (0.51 + 0.27 * tide) * (0.17 + 0.83 * core + 0.64 * rim);
	ALBEDO = dye;
	ROUGHNESS = mix(clamp(finish.x, 0.28, 0.74), 0.26, glass);
	METALLIC = mix(finish.y * 0.65, 0.04, glass);
	CLEARCOAT = 0.11 + 0.48 * glass;
	CLEARCOAT_ROUGHNESS = 0.28;
	EMISSION = dye * vec3(0.47, 0.34, 0.23);
	EMISSION += glass * glow * tint.rgb * (0.39 + 1.07 * dye);
}
