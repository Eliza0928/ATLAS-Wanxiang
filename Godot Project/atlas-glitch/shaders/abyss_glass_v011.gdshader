shader_type spatial;
render_mode cull_back,blend_mix,shadows_disabled,specular_disabled;
varying vec3 local_normal;
void vertex() {
	local_normal = NORMAL;
}
void fragment() {
	vec3 n = normalize(local_normal);
	float rim = pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.),2.4);
	float strip = pow(max(0., dot(n, normalize(vec3(.69,.26,.67)))),28.);
	strip += .74*pow(max(0.,dot(n,normalize(vec3(-.76,.12,.58)))),43.);
	ALBEDO = mix(vec3(.30,.51,.46),vec3(.82,.95,.85),rim+.14*strip);
	ROUGHNESS = .12;
	METALLIC = .03;
	SPECULAR = .75;
	EMISSION = vec3(.46,.66,.58)*(.13+.62*rim+.69*strip);
	ALPHA = clamp( .075+.51*rim+.33*strip,.055,.75);
}
