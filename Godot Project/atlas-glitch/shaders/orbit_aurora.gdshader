shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// Two folded curtains in the distance, behind the planets and the moving ship.
// The gradient is computed in sky coordinates, independent of the viewer's roll.
uniform float strength : hint_range(0.0, 2.0) = .73;

float hash1(float x) {
	x = fract(x * .1031);
	x *= x + 33.33;
	return fract(x * (x + x));
}
float noise1(float x) {
	float f = fract(x);
	return mix(hash1(floor(x)), hash1(floor(x) + 1.), f*f*(3.-2.*f));
}

vec3 curtain(vec2 p, float t, float drift) {
	float x = p.x - p.y*.115 + drift;
	float fold = sin(x*8.+t) + .52*sin(x*16.8-t*.7) + .24*sin(x*31.+t*.72);
	float line = .13 + .145*sin(x*4.3+t*.4) + .048*fold + .025*noise1(x*18.-t);
	float h = p.y - line;
	float rays = x*112. + fold*2.4 + t*2.;
	float veil = .29 + .52*noise1(rays*.13) + .19*noise1(rays) + .1*noise1(rays*3.5);
	float energy = smoothstep(-.024,.013,h) * exp(-max(h,0.)*(8.+4.*sin(x*11.5+t)));
	float glow = .19*exp(-abs(h)*12.);
	vec3 tint = mix(vec3(.015,.96,.69),vec3(.08,.23,1.),smoothstep(.005,.139,h));
	tint = mix(tint, vec3(.46,.085,.93), smoothstep(.082,.235,h));
	return (energy*veil*veil + glow)*tint;
}
void fragment() {
	vec2 p = (UV - .5) * vec2(2.8,-1.12) + vec2(0.,.19);
	// Integer cycles keep the engine TIME rollover seamless.
	float t = TIME * (TAU * 50.0 / 3600.0);
	vec3 light = curtain(p,t,0.) * .77 + curtain(p + vec2(.1,-.075),t+.72,.27)*.28;
	float edge = smoothstep(0.,.16,UV.x) * smoothstep(0.,.16,1.-UV.x);
	edge *= smoothstep(0.,.23,UV.y) * smoothstep(0.,.2,1.-UV.y);
	ALBEDO = light * strength * edge;
	ALPHA = 1.0;
}
