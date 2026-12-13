shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled;

uniform vec4 atmosphere_color : source_color = vec4(0.23, 0.48, 1.0, 1.0);
uniform float planet_radius = 4.8;
uniform float scale_height = 0.012;
uniform float intensity = 0.8;
uniform vec3 light_position = vec3(-12.0, 12.0, -6.0);
varying vec3 world_position;
varying vec3 planet_center;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	planet_center = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec3 ray = normalize(world_position - CAMERA_POSITION_WORLD);
	vec3 to_center = planet_center - CAMERA_POSITION_WORLD;
	float along = dot(to_center, ray);
	vec3 closest = CAMERA_POSITION_WORLD + ray * along - planet_center;
	float impact = length(closest) / planet_radius;
	// The ray's tangent height creates a soft halo beyond the solid silhouette.
	float altitude = max(impact - 1.0, 0.0);
	float outer = exp(-altitude / scale_height);
	outer *= 1.0 - smoothstep(0.035, 0.05, altitude);
	// Only a narrow inner limb receives haze; preserve surface texture contrast.
	float inner = pow(clamp(impact, 0.0, 1.0), 24.0);
	float profile = impact < 1.0 ? inner : outer;
	float near_distance = sqrt(max(planet_radius * planet_radius - dot(closest, closest), 0.0));
	vec3 limb_normal = normalize(closest - ray * near_distance);
	vec3 sunlight = normalize(light_position - planet_center);
	float day = mix(0.06, 1.0, smoothstep(-0.25, 0.65, dot(limb_normal, sunlight)));
	ALBEDO = atmosphere_color.rgb * intensity * day;
	ALPHA = profile;
}
