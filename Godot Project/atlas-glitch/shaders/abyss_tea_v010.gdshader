shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 pigment : source_color;
uniform float rough;
uniform float metal;
uniform int kind;
uniform vec3 center;
uniform float age = 0.;
varying vec3 p;
void vertex() { p=(MODEL_MATRIX * vec4(VERTEX,1.)).xyz-center; }
float grain(vec3 q) {
	q=fract(q*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void fragment() {
	vec3 color=pigment.rgb;
	if (kind==0 && p.y>.74 && abs(p.y-.743)<.0003) { color*=vec3(.55,.54,.58); }
	float fresnel=pow(1.-max(0.,dot(NORMAL,VIEW)),2.);
	float edge=0.;
	float r=length(p.xz);
	if (kind==1) {
		float a=atan(p.z,p.x);
		float light=.48+.25*sin(58.*r+sin(9.*a+age*.35)*2.2)+.27*sin(26.*r-4.*a+.65*age);
		float band=smoothstep(.28,.389,r);
		color=mix(vec3(.036,.192,.202),vec3(.091,.378,.371),.5*light+.5*band);
		float pearl=pow(.5+.5*cos(37.*r+1.52*sin(12.*a+2.3*r)-age*.35),9.);
		color+=vec3(.049,.098,.078)*pearl;
		edge=.025+.19*band;
	} else if(kind==2) {
		float crumb=grain(floor(p*1450.));
		color*=.84+.17*crumb;
		color*=mix(vec3(1.1,.8,.57),vec3(1.04,.98,.9),smoothstep(.668,.711,p.y));
	} else if(kind==3) {
		color*=mix(vec3(.98,.94,1.),vec3(.69,.97,.94),fresnel*.8);
	} else if(kind==5) {
		edge=.65;
	}
	ALBEDO=color;
	ROUGHNESS=clamp(rough+.065,.24,.73);
	METALLIC=metal*.76;
	SPECULAR=.28;
	CLEARCOAT=kind==2 ? .0 : .24;
	CLEARCOAT_ROUGHNESS=.27;
	EMISSION=color*(.175+edge+(kind==4 ? .135 : .0));
}
