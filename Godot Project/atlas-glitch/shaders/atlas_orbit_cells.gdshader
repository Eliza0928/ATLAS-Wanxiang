shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec2 cell;

void vertex() {
	cell = (VERTEX.xy / vec2(0.183, 0.119) + 0.5) * vec2(6.0, 4.0);
}

void fragment() {
	vec2 offset = abs(fract(cell) - 0.5);
	float edge = max(max(offset.x, offset.y), dot(offset, vec2(0.59)));
	float aa = clamp(max(fwidth(cell.x), fwidth(cell.y)), 0.02, 0.3);
	float bus = smoothstep(0.446 - aa * 0.4, 0.446 + aa * 0.4, edge);
	float glint = 0.5 + 0.5 * sin(5.3 * floor(cell.x) + 2.7 * floor(cell.y));
	vec3 silicon = mix(vec3(0.018, 0.05, 0.25), vec3(0.023, 0.21, 0.48), glint);
	ALBEDO = mix(silicon, vec3(0.42, 0.69, 0.94), bus);
	METALLIC = 0.44;
	ROUGHNESS = 0.34;
	EMISSION = ALBEDO * (0.35 + 0.16 * bus);
}
