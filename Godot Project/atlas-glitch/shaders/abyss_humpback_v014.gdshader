shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D finish : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D swell : repeat_enable, filter_linear_mipmap;
uniform float seconds;
uniform float curvature = 0.016;
uniform float violet;
varying vec3 water_pos;
varying float dorsal;

void vertex() {
	// Metres in the fitted mesh. The snout points along -X. The tail is a
	// vertical travelling wave with its pitch lagging behind the peduncle.
	vec3 rest = VERTEX;
	float phase = 1.39 * seconds;
	float u = clamp((rest.x - 0.12) / 3.055, 0.0, 1.0);
	float wave = phase - u * 2.42;
	float lift = 0.57 * u * u * sin(wave);
	float slope = 0.57 / 3.055 * (2.0 * u * sin(wave) - 2.42 * u * u * cos(wave));
	VERTEX.y += lift;
	VERTEX.x -= 0.5 * u * lift * lift / 3.055;
	NORMAL = normalize(vec3(NORMAL.x - slope * NORMAL.y, NORMAL.yz));

	// Feather each long pectoral fin around the measured shoulder, leaving
	// the rib cage and the tips of the flukes outside the influence region.
	float side = sign(rest.z);
	float shoulder = smoothstep(-2.00, -1.53, rest.x) * (1.0 - smoothstep(-0.69, -0.38, rest.x));
	float wing = smoothstep(0.54, 0.92, abs(rest.z)) * (1.0 - smoothstep(-0.25, 0.09, rest.y));
	float angle = side * shoulder * wing * (0.12 + 0.17 * sin(phase * 0.57 + 0.34 * side));
	mat2 roll = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
	vec2 joint = vec2(-0.16, side * 0.59);
	VERTEX.yz = joint + roll * (VERTEX.yz - joint);
	NORMAL.yz = roll * NORMAL.yz;

	// Follow a curved spine through each turn. Rotate each cross-section
	// about its centre so the flukes keep their span and trail the head.
	float k = max(0.001, curvature);
	float bend = VERTEX.x * k;
	float s = sin(bend);
	float c = cos(bend);
	vec2 spine = vec2(s, c - 1.0) / k;
	VERTEX.xz = spine + vec2(s, c) * VERTEX.z;
	NORMAL.xz = mat2(vec2(c, -s), vec2(s, c)) * NORMAL.xz;
	water_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dorsal = max(0.0, NORMAL.y);
}

void fragment() {
	vec3 pigment = texture(skin, UV).rgb;
	vec2 orm = texture(finish, UV).gb;
	vec2 st = water_pos.xz + vec2(0.29, 0.45) * water_pos.y;
	float a = texture(swell, st * 0.13 + seconds * vec2(0.014, -0.008)).g;
	float b = texture(swell, st.yx * 0.19 + seconds * vec2(-0.008, 0.017)).r;
	float caustic = smoothstep(0.015, 0.16, abs(a + b - 1.0));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
	vec3 skylight = mix(vec3(0.27, 0.75, 0.79), vec3(0.39, 0.58, 0.95), violet);
	ALBEDO = pigment * vec3(0.85, 1.02, 1.18);
	ROUGHNESS = clamp(orm.x, 0.36, 0.78);
	METALLIC = min(orm.y, 0.08);
	SPECULAR = 0.27;
	EMISSION = pigment * (vec3(0.17, 0.25, 0.31) + skylight * caustic * dorsal * 0.95);
	EMISSION += skylight * (0.022 + 0.094 * rim);
}
