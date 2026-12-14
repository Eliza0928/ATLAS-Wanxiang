// The three ceramics share one texture atlas. Measure the liquid masks in
// rack space so folds in the UV islands can't move the luminous colours.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D glaze : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D finish : hint_default_white, filter_linear_mipmap_anisotropic;
uniform mat4 world_to_rack;
uniform vec3 extent;
uniform float seconds;
varying vec3 rack;

void vertex() {
	rack = (world_to_rack * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / extent;
}

void fragment() {
	vec3 pigment = texture(glaze, UV).rgb;
	vec2 orm = texture(finish, UV).gb;
	// Outer bottles are taller than the central amber bottle. Keep the
	// metal collars, stopper caps and the navy enamel base out of the glow.
	float slot = clamp(round(rack.x / 0.293), -1.0, 1.0);
	float radial = (rack.x - slot * 0.293) / 0.115;
	float height = 0.67 + 0.065 * abs(slot) + 0.034 * slot;
	float liquid = smoothstep(0.225, 0.325, rack.y) * (1.0 - smoothstep(height, height + 0.083, rack.y));
	liquid *= 1.0 - smoothstep(0.74, 1.1, abs(radial));
	vec3 tint = slot < -0.5 ? vec3(0.026, 0.93, 0.84)
			: (slot < 0.5 ? vec3(1.0, 0.49, 0.08) : vec3(1.0, 0.15, 0.19));
	float pulse = 0.92 + 0.08 * sin(seconds * 1.2 - slot * 1.25);
	float centre = exp(-2.0 * radial * radial - 23.0 * pow(abs(rack.y - 0.45), 2.0));
	float relief = smoothstep(0.012, 0.19, max(pigment.r, max(pigment.g, pigment.b)));
	ALBEDO = pigment;
	METALLIC = clamp(orm.y * (0.56 - liquid * 0.49), 0.0, 0.56);
	ROUGHNESS = clamp(orm.x * 0.78, 0.31, 0.75);
	SPECULAR = 0.34;
	EMISSION = pigment * 0.085 + tint * (0.22 + 0.61 * centre) * pulse * liquid * relief;
}
