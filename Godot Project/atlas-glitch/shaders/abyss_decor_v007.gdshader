shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D glaze : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform bool shell_lamp = false;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 tint = texture(glaze, UV).rgb;
	vec2 finish = texture(orm, UV).gb;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = rim * rim;
	// Diffuse bounce from the pale display shelf keeps the glaze legible at night.
	vec3 porcelain = pow(max(tint, vec3(0.0)), vec3(0.78));
	ALBEDO = porcelain;
	ROUGHNESS = clamp(finish.r * 0.76 + 0.18, 0.29, 0.76);
	METALLIC = finish.g * 0.62;
	CLEARCOAT = 0.3;
	CLEARCOAT_ROUGHNESS = 0.26;
	float bounce = 0.62 + 0.38 * smoothstep(-0.65, 0.65, dot(NORMAL, vec3(-0.32,0.88,0.34)));
	EMISSION = porcelain * (vec3(0.44, 0.39, 0.40) * bounce + vec3(0.055,0.09,0.14) * edge);
	if (shell_lamp) {
		// The pearl and its cradle share one surface. Fit the light to the local
		// pearl sphere so that the shell lip, brass and pedestal remain opaque.
		float radius = length(local_pos - vec3(-0.00374, -0.2784, -0.16254));
		float pearl = 1.0 - smoothstep(0.424, 0.449, radius);
		float spill = 1.0 - smoothstep(0.42, 1.12, radius);
		float core = clamp(1.0 - rim, 0.0, 1.0);
		vec3 warmth = mix(vec3(0.70,0.22,0.085), vec3(1.37,0.76,0.29), core * core);
		EMISSION += porcelain * vec3(0.45,0.24,0.14) * spill;
		EMISSION = mix(EMISSION, warmth, pearl);
		float line = 1.0 - smoothstep(0.010,0.019,abs(local_pos.y + 0.790));
		EMISSION += vec3(0.05,0.84,1.15) * line;
	}
}
