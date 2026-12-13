shader_type canvas_item;
render_mode unshaded;

uniform float angle = 0.0;
varying float brightness;

void vertex() {
	float latitude = (INSTANCE_CUSTOM.y - 0.5) * PI;
	float longitude = INSTANCE_CUSTOM.x * TAU + angle;
	float depth = cos(latitude) * cos(longitude);
	vec2 surface = vec2(cos(latitude) * sin(longitude), sin(latitude));
	mat2 tilt = mat2(vec2(cos(0.13), sin(0.13)), vec2(-sin(0.13), cos(0.13)));
	VERTEX = tilt * surface * 170.0 + VERTEX * mix(0.60, 1.42, INSTANCE_CUSTOM.z);
	brightness = (0.50 + 0.47 * abs(surface.y)) * (0.68 + 0.32 * depth);
}

void fragment() {
	float dot_alpha = 1.0 - smoothstep(0.27, 0.5, distance(UV, vec2(0.5)));
	COLOR = vec4(vec3(0.80, 0.84, 0.87), brightness * dot_alpha);
}
