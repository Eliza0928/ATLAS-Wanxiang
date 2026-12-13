shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

varying vec3 star_color;
varying float brightness;
varying float halo;

// Stable per-star selection leaves open sky without changing the source cloud.
void vertex() {
	vec4 center = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	vec4 clip = PROJECTION_MATRIX * center;
	float phase = INSTANCE_CUSTOM.x * 6.283185;
	float rate = mix(0.62, 1.58, INSTANCE_CUSTOM.y);
	float twinkle = 1.0 + 0.085*sin(TIME*rate + phase) + 0.025*sin(TIME*rate*1.61 - phase*2.0);
	float magnitude = pow(INSTANCE_CUSTOM.z, 3.0);
	halo = smoothstep(0.95, 1.0, INSTANCE_CUSTOM.z);
	float px = (mix(1.3, 2.1, magnitude) + 5.5*halo) * clamp(VIEWPORT_SIZE.y / 800.0, 0.9, 2.2);
	px *= step(0.76, INSTANCE_CUSTOM.w);
	clip.xy += VERTEX.xy * px * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
	// Bring out the source color temperature; a near-neutral source remains near-white.
	vec3 c = COLOR.rgb / max(max(COLOR.r,COLOR.g),max(COLOR.b,0.001));
	float warm = smoothstep(-0.055,0.12,c.r-c.b);
	star_color = mix(vec3(0.32,0.55,1.0), vec3(1.0,0.53,0.22),warm) * mix(vec3(1.0),c,0.45);
	brightness = twinkle * mix(0.12,1.65,magnitude);
}

void fragment() {
	float r2 = dot(UV-0.5,UV-0.5)*4.0;
	float core = exp(-mix(2.8,18.0,halo)*r2);
	float glow = halo * 0.12 * exp(-3.0*r2);
	ALBEDO = brightness * (mix(star_color,vec3(1.0),0.16)*core + star_color*glow);
	ALPHA = 1.0 - smoothstep(0.64,1.0,r2);
}
