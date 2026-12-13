// The first UV channel stores axial height and growth at the branch tips.
// Use the visible surface depth, so the light stays on the colony when viewed from behind.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, fog_disabled, shadows_disabled;
uniform float seconds;
uniform float maturity : hint_range(0.,1.) = 0.;
uniform float bloom : hint_range(0.0,1.0);
varying vec3 rest;
varying vec3 pigment;
void vertex() {
	rest=VERTEX;
	pigment=COLOR.rgb;
}
float polyp(vec3 p) {
	vec3 cell=floor(p);
	vec3 point=fract(p)-.5;
	vec3 h=fract(cell*.1031);
	h+=dot(h,h.yzx+33.33);
	vec3 s=fract((h.xxy+h.yxx)*h.zyx);
	float r=length(point-.43*(s-.5));
	return (1.-smoothstep(.05,.19,r))*(.33+.67*s.z);
}
void fragment() {
	float axis=UV.x;
	float tip=UV.y;
	float facing=clamp(dot(normalize(NORMAL),VIEW),0.,1.);
	float edge=pow(1.-facing,2.35);
	float detail=1.-smoothstep(.003,.012,max(length(dFdx(rest)),length(dFdy(rest))));
	float spots=polyp(rest*37.+vec3(.3,.22,.1))*detail;
	float flash=exp(-pow(abs((axis-bloom*1.18)*7.2),2.))*bloom;
	float pulse=.5+.5*sin(2.2*seconds-6.*axis+rest.x*2.5);
	vec3 tint=mix(pigment,vec3(1.,.51,.33),tip*.27);
	vec3 rim=mix(vec3(.20,.18,.39),vec3(.98,.50,.37),smoothstep(.0,.53,pigment.r));
	vec3 base=tint*(.11+.18*facing+.15*axis)+rim*edge*.135;
	vec3 bud_color=mix(vec3(.63,.33,.68),vec3(1.,.65,.34),smoothstep(0.,1.,maturity));
	vec3 buds=bud_color*tip*tip*(.235+.055*pulse+.36*bloom);
	vec3 flecks=mix(rim,vec3(1.,.75,.58),.48)*spots*(.21+.78*tip);
	ALBEDO=base+buds+flecks+flash*vec3(.37,.16,.092);
	ALPHA=1.;
}