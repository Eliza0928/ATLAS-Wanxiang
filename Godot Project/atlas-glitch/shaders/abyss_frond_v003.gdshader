shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float seconds;
varying float seed;
varying float bend;
void vertex(){
	seed=abs(UV.x)-1.;
	bend=sin(seconds*.77+VERTEX.x*1.7-UV.y*2.43+.65*seed);
	VERTEX.x+=UV.y*UV.y*(.025+.05*seed)*bend;
	VERTEX.z+=UV.y*.03*sin(seconds*.47+VERTEX.x*3.);
}
void fragment(){
	float edge=abs(UV.x)/(1.+seed);
	float crest=pow(UV.y,2.);
	float vein=(1.-smoothstep(.0,.115,edge))*.4+smoothstep(.73,.97,edge)*.26;
	vec3 color=mix(vec3(.006,.12,.23),vec3(.012,.54,.49),seed);
	color=mix(color,vec3(.21,.12,.49),smoothstep(.67,.91,seed));
	vec3 sea=color*(.07+.53*crest+.26*vein)*(.71+.23*bend)+vec3(.003,.008,.038);
	ALBEDO=sea+vec3(.019,.12,.133)*smoothstep(.75,.995,UV.y);
}
