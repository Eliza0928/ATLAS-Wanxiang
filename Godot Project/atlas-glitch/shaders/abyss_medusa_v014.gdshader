// Same six surfaces and rest-space motion as the original companion.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform int layer_id = 0;
uniform float seconds;
uniform float violet = 1.0;
uniform float carried;
uniform float maturity : hint_range(0.0, 1.0) = 0.0;
varying vec3 rest;

void vertex() {
	rest = VERTEX;
	float phase = seconds * 1.75;
	float skirt = 1.0 - smoothstep(0.075, 0.45, rest.y);
	float trail = smoothstep(0.0, 0.78, 0.14 - rest.y);
	float pump = 0.033 * sin(phase - 1.2 * skirt);
	VERTEX.xz *= 1.0 + pump * (0.18 + 0.82 * skirt);
	VERTEX.y += (0.010 + 0.010 * skirt) * cos(phase + skirt * 0.7);
	VERTEX.x += trail * (0.030 + 0.017 * carried) * sin(seconds * 1.41 + rest.y * 5.0 + rest.z * 5.0);
	VERTEX.z += trail * 0.031 * cos(seconds * 1.27 + rest.y * 4.8 + rest.x * 5.0);
}

// Anchor tiny photophores to the bell. Wrap column indices at the back seam.
float photophores(float angle, float height, float breath) {
	vec2 uv = vec2(angle * (56.0 / TAU), height * 10.0 + 0.41 * sin(angle * 12.0));
	vec2 cell = floor(uv);
	cell.x = mod(cell.x, 56.0);
	float hash = fract(sin(dot(cell, vec2(17.23, 73.14))) * 6851.83);
	vec2 delta = fract(uv) - 0.5 + 0.26 * vec2(cos(hash * 9.0), sin(hash * 27.0));
	float radius = length(delta);
	float seed = smoothstep(0.25, 0.85, hash);
	float light = 1.0 - smoothstep(0.035, 0.145, radius);
	light += 0.22 * (1.0 - smoothstep(0.10, 0.39, radius));
	return light * seed * (0.68 + 0.32 * sin(breath + hash * TAU));
}

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - face, 2.1);
	float grown = smoothstep(0.0, 1.0, maturity);
	float phase = seconds * 1.75 + (rest.y - 0.445) * 5.0;
	float pulse = 0.5 + 0.5 * sin(phase);
	vec3 pearl = vec3(1.28, 2.12, 2.58);
	vec3 aqua = mix(vec3(0.08, 1.64, 1.85), vec3(0.28, 1.11, 2.04), violet);
	vec3 blush = mix(vec3(1.74, 0.47, 0.82), vec3(1.91, 0.46, 1.24), violet);
	vec3 glow;
	float opacity;
	if (layer_id == 0) {
		// The authored scallop at the hem has twelve lobes, each 2.6 cm high.
		float angle = atan(rest.z, rest.x + 0.000001);
		float hem = 0.099 + 0.024 * cos(angle * 12.0);
		float h = clamp((rest.y - hem) / (0.445 - hem), 0.0, 1.0);
		float arc = angle * 12.0 + 0.35 * sin(h * 5.0);
		float rib = pow(0.5 + 0.5 * cos(arc), 6.0);
		float veil = 1.0 - smoothstep(0.52, 0.95, h);
		float dots = photophores(angle, h, phase) * veil;
		float fringe = exp(-h * 16.0);
		float belt = exp(-abs(h - 0.115 - 0.025 * cos(arc * 2.0)) * 53.0);
		float veins = pow(0.5 + 0.5 * cos(arc * 3.0 + sin(h * 14.0)), 8.0) * veil;
		vec3 lower = mix(vec3(0.31, 0.085, 0.46), vec3(0.38, 0.095, 0.52), violet);
		vec3 crown = mix(vec3(0.12, 0.69, 0.88), vec3(0.23, 0.50, 0.91), violet);
		vec3 tissue = mix(lower, crown, smoothstep(0.03, 0.93, h));
		tissue += blush * (0.14 + 0.055 * pulse) * (1.0 - h);
		tissue += aqua * (0.19 * rib + 0.06 * veins + 0.28 * fringe);
		glow = tissue + pearl * (0.62 * edge + 0.43 * fringe + 0.13 * belt + dots);
		glow += grown * (0.24 * blush * belt + 0.48 * aqua * dots);
		opacity = clamp(0.59 + 0.14 * h + 0.31 * edge + 0.27 * fringe + 0.25 * dots, 0.0, 0.97);
	} else if (layer_id == 1 || layer_id == 3) {
		float bell = smoothstep(0.065, 0.126, rest.y);
		float current = pow(0.5 + 0.5 * sin(phase * 1.5 + rest.y * 17.0 + rest.z * 6.0), 6.0);
		vec3 filament = mix(aqua, blush, layer_id == 1 ? 0.82 : 0.08);
		glow = filament * (0.51 + 0.35 * face + current * 0.43);
		glow += pearl * (0.10 + 0.28 * edge + 0.19 * bell);
		opacity = 0.57 + 0.21 * bell + 0.16 * current;
	} else if (layer_id == 2) {
		float heart = smoothstep(0.06, 0.124, rest.y);
		vec3 inner = mix(blush, vec3(2.05, 0.81, 0.82), 0.85 * face * face);
		glow = mix(blush * (0.50 + 0.16 * face), inner * (0.8 + 0.23 * pulse), heart);
		opacity = 0.46 + 0.46 * heart;
	} else if (layer_id == 4) {
		float lobe = smoothstep(0.046, 0.102, rest.y);
		glow = mix(vec3(0.42, 0.20, 0.88), blush, 0.28 * face + 0.26 * lobe);
		glow += aqua * (0.13 + 0.28 * edge + 0.16 * lobe);
		opacity = 0.43 + 0.41 * lobe;
	} else {
		vec3 drop = mix(vec3(0.24, 0.67, 1.36), vec3(1.85, 0.76, 1.18), face * face);
		glow = drop * (0.84 + 0.39 * pulse) + 0.49 * pearl * pow(face, 7.0);
		opacity = 0.78 + 0.17 * face;
	}
	// The juvenile still needs to read against the sunlit ocean.
	ALBEDO = glow * (0.45 + 0.08 * pulse) * (1.0 + 0.32 * grown + 0.08 * carried);
	ALPHA = opacity;
}
