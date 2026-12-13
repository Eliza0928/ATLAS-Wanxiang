shader_type spatial;
render_mode unshaded, depth_draw_never, blend_mix;
// Recessed chart of three tilted orbits. Smooth sub-pixel strokes at grazing angles.
float pen(float delta, float width) {
	float aa = max(.0008, fwidth(delta)*.65);
	return 1.-smoothstep(width-aa,width+aa,abs(delta));
}
void fragment() {
	vec2 p = UV - .5;
	float dist = length(p);
	float a = atan(p.y,p.x);
	float dial = pen(dist-.45,.0016) + .42*pen(dist-.47,.001);
	float tick = smoothstep(.86,.99,cos(a*72.));
	dial += tick * smoothstep(.42,.43,dist) * (1.-smoothstep(.44,.45,dist));
	float stars = 0.;
	for (int i = 0; i < 3; i++) {
		float angle = float(i)*1.0472 + .18;
		vec2 axis = vec2(cos(angle),sin(angle));
		vec2 q = vec2(dot(p,axis),dot(p,vec2(-axis.y,axis.x)));
		dial += pen(length(q * vec2(1.,2.4))-.36,.0024);
		stars += 1.-smoothstep(.010,.016,length(q-vec2(.36,0.)));
	}
	vec2 d = sqrt(abs(p));
	stars += 1.-smoothstep(.262,.277,d.x+d.y);
	ALBEDO = mix(vec3(.24,.62,.75),vec3(1.,.63,.27),clamp(stars,0.,1.));
	ALPHA = clamp(.48*dial + .91*stars,0.,1.);
}
