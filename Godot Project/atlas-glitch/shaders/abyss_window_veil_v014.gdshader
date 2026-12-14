// Integrate short shafts of light between the observation glass and the first
// opaque surface. The two coordinates of a ray are where it passed the glass.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, blend_add;

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float seconds;
uniform float violet;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float shaft(vec2 origin, vec2 step_uv, vec2 centre, vec2 radius) {
	vec2 p = (origin - centre) / radius;
	vec2 d = step_uv / radius;
	// The light has a Gaussian cross section. Integrate in the ray direction
	// using a smooth approximation of erf to avoid stepping through the cabin.
	float speed = max(0.0001, length(d));
	float closest = -dot(p, d) / (speed * speed);
	vec2 perpendicular = p + closest * d;
	float overlap = tanh(1.18 * speed * (1.0 - closest)) + tanh(1.18 * speed * closest);
	return exp(-dot(perpendicular, perpendicular)) * overlap * 0.886 / speed;
}

void fragment() {
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, depth));
	vec4 hit = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 ray = mat3(INV_VIEW_MATRIX) * (hit.xyz / hit.w);
	vec3 eye = CAMERA_POSITION_WORLD;
	float fraction = 1.0;
	if (ray.z < -0.001) {
		fraction = clamp((-4.44 - eye.z) / ray.z, 0.0, 1.0);
	}
	ray *= fraction;
	vec2 incline = vec2(0.46, 0.82);
	vec2 start = eye.xy + incline * (eye.z + 4.44);
	vec2 step_uv = ray.xy + incline * ray.z;
	float sway = 0.09 * sin(seconds * 0.27);
	vec2 left = vec2(-0.96 + sway, 3.71);
	vec2 right = vec2(2.61 - sway, 3.19);
	float light = shaft(start, step_uv, left, vec2(0.42, 0.66));
	light += 0.65 * shaft(start, step_uv, left + vec2(0.6, 0.18), vec2(0.107, 0.45));
	light += 0.26 * shaft(start, step_uv, left - vec2(0.72, 0.11), vec2(0.19, 0.64));
	light += 0.69 * shaft(start, step_uv, right, vec2(0.32, 0.68));
	light += 0.31 * shaft(start, step_uv, right - vec2(0.42, 0.04), vec2(0.10, 0.66));
	vec3 colour = mix(vec3(0.16, 0.79, 0.95), vec3(0.32, 0.49, 1.0), violet);
	ALBEDO = colour * min(0.29, light * length(ray) * 0.078) * (0.92 + 0.08 * cos(0.67 * seconds));
	ALPHA = 1.0;
}
