// Local deformation follows the original swim paths. Preserve silhouettes, eye and markings.
shader_type spatial;
render_mode cull_disabled;
uniform float seconds;
uniform bool ray;
uniform int part;
uniform vec3 paint : source_color;
varying vec3 local;
void vertex(){
	local=VERTEX;
	if(ray) {
		float fin=smoothstep(.09,.92,abs(local.z));
		VERTEX.y+=.204*fin*sin(seconds*1.47-abs(local.z)*2.9-local.x*.84);
		VERTEX.y+=.043*smoothstep(.3,1.25,local.x)*cos(seconds*1.26+local.x);
	} else {
		float tail=smoothstep(.0,3.25,local.x);
		VERTEX.y+=.335*tail*sin(seconds*1.25-local.x*1.1);
		VERTEX.z+=.082*tail*cos(seconds*1.19-local.x*.90);
		VERTEX.y+=.11*smoothstep(.70,1.29,abs(local.z))*cos(seconds*.95+local.x);
	}
}
void fragment(){
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	float rim=pow(1.-abs(dot(NORMAL,VIEW)),3.);
	float a=.5+.5*sin(local.x*6.+local.z*5.7+seconds*.77+1.55*cos(local.y*5.8-local.x*1.8-seconds*.31));
	float l=smoothstep(-.04,.92,n.y);
	float pattern=pow(a,6.)*.32+.68;
	vec3 base=paint;
	if(part==0 && !ray){
		float line=1.-smoothstep(.008,.054,abs(local.y-.14-.08*cos(local.x*1.3)));
		base=mix(vec3(.008,.047,.143),vec3(.037,.27,.51),.19+.81*l);
		base+=vec3(.006,.036,.052)*line;
	}
	ALBEDO=base*(.58+.48*pattern);
	ROUGHNESS=.52;
	SPECULAR=.23;
	EMISSION=base*(ray?.19:.055)+vec3(.022,.15,.24)*rim*(ray?.62:.51)+vec3(.006,.04,.06)*l*pattern;
}
