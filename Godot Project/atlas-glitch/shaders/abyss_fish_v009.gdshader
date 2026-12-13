shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D scales : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform vec3 nose = vec3(-1., 0., 0.);
uniform vec3 centre;
uniform float span = 1.;
uniform float variant : hint_range(0., 1.) = 0.;
uniform float phase = 0.;
uniform float stroke = 1.;

// Rotate in the horizontal plane about a joint on the resting spine. A smooth
// influence ramp on either side of each joint keeps the silhouette continuous.
vec3 yaw(vec3 v, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec3(c*v.x + s*v.z, v.y, c*v.z - s*v.x);
}

void vertex() {
	float rear = clamp(.5 - dot(VERTEX - centre, nose) / span, 0., 1.);
	// The head and eyes are rigid. The caudal fin follows the trunk with a lag.
	vec3 peduncle = centre - .205 * span * nose;
	vec3 spine = centre + .115 * span * nose;
	float tail = .34 * stroke * smoothstep(.645, .845, rear) * sin(phase - 1.12);
	float body = .079 * stroke * smoothstep(.31, .60, rear) * sin(phase);
	VERTEX = peduncle + yaw(VERTEX - peduncle, tail);
	VERTEX = spine + yaw(VERTEX - spine, body);
	NORMAL = yaw(NORMAL, tail + body);
}

void fragment() {
	vec3 texel = texture(scales, UV).rgb;
	vec2 finish = texture(orm, UV).gb;
	// Shift the cobalt scales and amber fins, leaving the eyes and pale markings intact.
	float amber = smoothstep(.015,.27, texel.r - texel.b) * smoothstep(.085,.42,texel.r);
	float azure = smoothstep(.015,.28, texel.b - texel.r);
	vec3 pigment = pow(max(texel, vec3(0.)), vec3(.90));
	vec3 aqua = vec3(pigment.b*.50 + pigment.r*.028, pigment.r*.81, pigment.g*.41 + pigment.r*.52);
	pigment = mix(pigment, aqua, variant * amber);
	vec3 lagoon = vec3(.68 * pigment.r, .81 * pigment.g + .57 * pigment.b, .84 * pigment.b);
	pigment = mix(pigment, lagoon, variant * azure);
	float rim = pow(1. - clamp(abs(dot(NORMAL, VIEW)), 0., 1.), 3.);
	ALBEDO = pigment;
	ROUGHNESS = clamp(finish.x * .70 + .13, .29, .71);
	METALLIC = finish.y * .24;
	SPECULAR = .32;
	EMISSION = pigment * vec3(.28,.25,.22) + vec3(.021,.058,.072) * rim;
}
