shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D pattern_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic;

void fragment() {
	vec3 sample_color = texture(pattern_map, UV).rgb;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 nacre = mix(vec3(1.0, 0.72, 0.56), vec3(0.42, 0.89, 0.96), smoothstep(0.07, 0.88, edge));
	// A thin pearly glaze preserves bands on the spines even in the blue shadow.
	ALBEDO = mix(sqrt(sample_color), nacre, 0.12 + 0.23 * edge);
	NORMAL_MAP = texture(relief_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.84;
	ROUGHNESS = mix(0.28, 0.56, texture(surface_map, UV).g);
	CLEARCOAT = 0.32;
	CLEARCOAT_ROUGHNESS = 0.31;
	SPECULAR = 0.43;
}
