shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D mineral : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 rock;
void vertex(){
	rock=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 v=normalize(cross(dFdx(rock),dFdy(rock)));
	if(v.z<0.)v=-v;
	vec2 p=vec2(rock.x-rock.z*.29,rock.y-rock.z*.65);
	vec3 tex=texture(mineral,p*.42).rgb;
	float chalk=clamp(dot(tex,vec3(.23,.61,.16))*3.7,0.,1.);
	float sun=pow(max(0.,dot(v,normalize(vec3(-.25,.87,.32)))),1.6);
	float haze=smoothstep(5.,15.,-rock.z);
	float wet=.5+.5*sin(2.8*p.x+4.7*p.y+.34*TIME+1.8*chalk);
	vec3 reef=mix(vec3(.0014,.004,.021),vec3(.005,.033,.072),.16+.65*chalk+.17*wet);
	reef+=vec3(.005,.049,.054)*sun*(.48+.52*wet)*(.47+.53*chalk);
	ALBEDO=mix(reef,vec3(.003,.054,.132),haze*.71);
}
