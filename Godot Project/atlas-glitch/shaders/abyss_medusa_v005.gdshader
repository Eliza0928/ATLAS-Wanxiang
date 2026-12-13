// The bell, lace and filaments share the same rest-space deformation.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
uniform int layer_id = 0;
uniform float seconds;
uniform float violet = 1.;
uniform float carried;
uniform float maturity : hint_range(0.,1.) = 0.;
varying vec3 rest;
void vertex() {
	rest=VERTEX;
	float phase=seconds*1.75;
	float skirt=1.-smoothstep(.075,.45,rest.y);
	float trail=smoothstep(.0,.78,.14-rest.y);
	float pump=.033*sin(phase-1.2*skirt);
	VERTEX.xz *= 1.+pump*(.18+.82*skirt);
	VERTEX.y += (.010+.010*skirt)*cos(phase+skirt*.7);
	VERTEX.x += trail*(.030+.017*carried)*sin(seconds*1.41+rest.y*5.+rest.z*5.);
	VERTEX.z += trail*.031*cos(seconds*1.27+rest.y*4.8+rest.x*5.);
}
float pearl(vec2 uv) {
	vec2 cell=floor(uv);
	float n=fract(sin(dot(cell,vec2(18.47,71.67)))*1964.469);
	vec2 a=fract(uv)-.5+.26*vec2(sin(n*12.),cos(n*8.));
	return (1.-smoothstep(.022,.117,length(a)))*smoothstep(.53,.88,n);
}
void fragment(){
	float v=clamp(dot(NORMAL,VIEW),0.,1.);
	float edge=pow(1.-v,2.2);
	float ang=atan(rest.z,rest.x+.00001);
	float h=clamp((rest.y-.104)/.34,0.,1.);
	float b=.5+.5*sin(1.75*seconds-1.65*(1.-h));
	float pulse=.83+.17*b;
	vec3 cyan=vec3(.07,1.15,1.55);
	vec3 rose=mix(vec3(.42,.31,1.35),vec3(.98,.25,.69),violet);
	vec3 glow=vec3(0.);
	float alpha=1.;
	if(layer_id==0){
		float rib=pow(abs(cos(ang*6.+.48*cos(h*4.))),9.);
		float fern=pow(max(.0,cos(ang*24.+.9*sin(h*13.+2.3*ang))),14.)*(1.-smoothstep(.50,.97,h));
		float spots=pearl(vec2(ang*8.0,h*14.+sin(ang*6.)*.7))*(1.-smoothstep(.48,.90,h));
		float belt=exp(-pow(abs((h-.094-.046*sin(ang*12.))*29.),2.));
		vec3 base=mix(vec3(.017,.068,.33),vec3(.063,.49,.82),h);
		base=mix(base,rose,.34*(1.-h)+.19*rib);
		glow=base+cyan*(.95*edge+.072*fern+.5*belt+.90*spots)+rose*.16*pow(rib,2.);
		alpha=clamp(.38+.24*h+.44*edge+.2*belt+.42*spots+.1*fern,.31,.96);
	} else if(layer_id==1 || layer_id==3){
		float fade=smoothstep(-.62,.12,rest.y);
		float spark=pow(.5+.5*sin(rest.y*29.-seconds*2.0+rest.z*8.),8.);
		vec3 color=mix(cyan,rose,layer_id==1?.72:.12);
		glow=color*(.44+.33*v+.44*edge+.33*spark)+vec3(.074,.10,.22);
		alpha=rest.y>.09?.74:.45+.39*fade;
	} else if(layer_id==2){
		float core=pow(v,2.);
		glow=mix(rose,vec3(1.45,.65,.89),core*.7)*(.54+.35*b+.26*edge);
		alpha=.53+.3*core;
	} else if(layer_id==4) {
		glow=mix(vec3(.12,.09,.50),vec3(.57,.19,.92),.38*v+.62*edge)+cyan*.11;
		alpha=.62;
	} else {
		glow=mix(cyan,vec3(1.75,.96,.76),.67)*(.78+.52*v);
		alpha=.90;
	}
	float grown=smoothstep(.0,1.,maturity);
	if(layer_id==0){
		float rim=exp(-pow(abs((h-.21-.033*sin(ang*12.+seconds*.4))*48.),2.));
		float pearls=pow(.5+.5*cos(ang*24.+seconds*.53),7.);
		glow+=grown*rim*mix(cyan,vec3(1.62,.60,.75),.55)*(.6+1.8*pearls);
		glow+=grown*edge*vec3(.18,.48,.73);
	}
	ALBEDO=glow*pulse*(1.+.11*carried)*mix(.32,1.58,grown);
	ALPHA=alpha;
}
