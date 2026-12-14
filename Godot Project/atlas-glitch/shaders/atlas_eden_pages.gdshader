shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Both books use the same open, curved spread. Project the impression in
// mesh space, preserving the paper, page edges and leather on the original UVs.
uniform sampler2D original : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D print_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 sheet;
varying float upward;

void vertex() {
	sheet = VERTEX;
	upward = NORMAL.y;
}

void fragment() {
	vec3 base = texture(original, UV).rgb;
	vec2 q = sheet.xz / vec2(0.371, 0.204) + vec2(0.5);
	vec2 edge = min(q, 1.0 - q);
	float paper = smoothstep(0.037, 0.054, sheet.y) * smoothstep(0.3, 0.78, upward);
	float inside = smoothstep(0.0, 0.005, min(edge.x, edge.y));
	vec3 ink = texture(print_map, q).rgb;
	ALBEDO = base * mix(vec3(1.0), ink, inside * paper);
	ROUGHNESS = mix(0.65, 0.86, paper);
	SPECULAR = mix(0.27, 0.15, paper);
}
