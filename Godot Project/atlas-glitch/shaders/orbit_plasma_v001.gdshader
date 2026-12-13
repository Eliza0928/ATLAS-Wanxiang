shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform float plume_length = 1.15;
uniform float phase = 0.0;
uniform float exhaust_time = 0.0;
varying vec2 plume_uv;

void vertex() {
	plume_uv = vec2(UV.x, 0.5 - VERTEX.z / plume_length);
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, VERTEX.z, 1.0)).xyz;
	vec3 axis = normalize(MODEL_MATRIX[2].xyz);
	vec3 across = cross(axis, normalize(CAMERA_POSITION_WORLD - center));
	across = length(across) > 0.001 ? normalize(across) : normalize(MODEL_MATRIX[0].xyz);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(center + across * VERTEX.x, 1.0)).xyz;
}

void fragment() {
	float t = clamp(plume_uv.y, 0.0, 1.0);
	float pulse = 0.92 + 0.08 * sin(exhaust_time * 9.0 + phase);
	float width = mix(0.8, 0.06, pow(t, 0.8)) * pulse;
	float side = abs(plume_uv.x * 2.0 - 1.0) / width;
	float soft = exp(-side * side * 3.5) * (1.0 - smoothstep(0.45, 1.0, t));
	float flow = 0.88 + 0.12 * sin(t * 35.0 - exhaust_time * 18.0 + phase);
	vec3 blue = vec3(0.30, 0.64, 1.0);
	vec3 violet = vec3(0.52, 0.32, 1.0);
	vec3 tint = mix(blue, violet, smoothstep(0.15, 0.9, t));
	tint = mix(tint, vec3(0.65, 0.85, 1.0), exp(-t * 10.0) * exp(-side * side * 6.0));
	ALBEDO = tint * 1.35;
	ALPHA = soft * flow * 0.72;
}
