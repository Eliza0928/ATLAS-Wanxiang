shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D scales : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D finish_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 centre;
uniform float span = 1.8;
uniform float tail_sign = 1.0;
uniform float beat = 0.0;
uniform float stroke = 1.0;
uniform bool manta = false;
uniform bool ribbon = false;

void vertex() {
	vec3 local = (VERTEX - centre) / span;
	float rear = clamp(0.5 + tail_sign * local.x, 0.0, 1.0);
	if (manta) {
		// The triangular fins flap vertically. Their roots and the head stay steady,
		// while the whip-like tail responds to a much smaller horizontal wave.
		float wing = clamp(abs(local.z) * 2.0, 0.0, 1.0);
		float ramp = smoothstep(0.10, 1.0, wing);
		float phase = beat - 1.35 * wing;
		VERTEX.y += span * 0.135 * ramp * sin(phase);
		float t = clamp((wing - 0.10) / 0.90, 0.0, 1.0);
		float derivative = 6.0 * t * (1.0 - t) / 0.90;
		float slope = 0.27 * sign(local.z) * (derivative * sin(phase) - 1.35 * ramp * cos(phase));
		NORMAL = normalize(vec3(NORMAL.x, NORMAL.y, NORMAL.z - slope * NORMAL.y));
		VERTEX.z += span * 0.018 * smoothstep(0.55, 1.0, rear) * sin(beat - 3.0 * rear);
	} else {
		// Wave amplitude increases from the rigid cheek to the tail fin. The
		// silver ribbon carries more than one wave along its extended body.
		float start = ribbon ? 0.12 : 0.30;
		float weight = max(0.0, (rear - start) / (1.0 - start));
		float wave_number = ribbon ? 7.0 : 3.0;
		float amplitude = 0.103 * stroke;
		float phase = beat - wave_number * rear;
		VERTEX.z += span * amplitude * weight * weight * sin(phase);
		float slope = tail_sign * amplitude * (2.0 * weight / (1.0 - start) * sin(phase)
			- wave_number * weight * weight * cos(phase));
		NORMAL = normalize(vec3(NORMAL.x - slope * NORMAL.z, NORMAL.y, NORMAL.z));
	}
}

void fragment() {
	vec3 pigment = texture(scales, UV).rgb;
	vec2 finish = texture(finish_map, UV).gb;
	ALBEDO = pigment;
	ROUGHNESS = clamp(finish.x, 0.22, 0.88);
	METALLIC = finish.y * 0.74;
	SPECULAR = 0.38;
	// Like the resident school, give shadowed markings a little scattered blue fill.
	EMISSION = pigment * vec3(0.19, 0.22, 0.25);
}
