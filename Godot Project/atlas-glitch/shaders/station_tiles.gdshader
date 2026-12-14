shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D finish_map : filter_linear_mipmap_anisotropic;
uniform int kind = 0; // deck, starboard, port
varying vec3 local;
varying vec3 world;
void vertex(){
	local=VERTEX;
	world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
float slit(vec2 p,vec2 b,float r,float aa){
	vec2 q=abs(p)-b+r;
	float d=min(max(q.x,q.y),0.0)+length(max(q,vec2(0.0)))-r;
	return 1.0-smoothstep(-aa,aa,d);
}
void fragment(){
	vec3 tex=texture(pigment,UV).rgb;
	vec2 rm=texture(finish_map,UV).gb;
	vec3 finish=tex;
	vec3 glow=vec3(0.0);
	float rough=rm.x;
	float metal=rm.y;
	if(kind==0){
		// Keep the blue enamel. Mute the broad brass perimeter, retaining
		// a champagne edge on locks and handles and the real spiral.
		vec2 p=abs(local.xz);
		float aa=max(.00035,length(fwidth(local.xz))*.38);
		float copper=smoothstep(.024,.29,tex.r-tex.b*.80);
		float outer=smoothstep(.393,.485,max(p.x,p.y));
		float luma=dot(tex,vec3(.25,.64,.11));
		vec3 blue=vec3(.039,.066,.102)+tex*vec3(.60,.63,.57);
		vec3 trim=mix(vec3(.29,.186,.092),vec3(.153,.19,.235),outer);
		trim=mix(trim,vec3(.42,.264,.115),slit(p-vec2(.408,.394),vec2(.033,.034),.017,aa));
		trim=mix(trim,vec3(.124,.155,.19),1.0-outer);
		float clear=slit(vec2(local.x,p.y-.38),vec2(.121,.017),.012,aa);
		trim=mix(trim,vec3(.32,.196,.1),clear);
		float threads=smoothstep(.004,.007,aa);
		finish=mix(blue,trim*(.56+luma*.65),copper);
		float falloff=1.0-smoothstep(.486,.563,max(p.x,p.y));
		finish*=.38+.62*falloff;
		float reveal=slit(vec2(p.x-.464,p.y),vec2(.003,.417),.002,aa)+slit(vec2(p.y-.464,p.x),vec2(.003,.417),.002,aa);
		finish*=1.0-.64*reveal;
		finish=mix(finish,blue,.22*threads);
		metal=clamp(.08+.20*rm.y+.17*copper,.11,.45);
		rough=clamp(.315+rm.x*.33,.38,.63);
		float indicator=slit(vec2(local.x+.398,local.z),vec2(.004,.082),.004,aa);
		glow=finish*vec3(.212,.245,.272)+vec3(.16,.54,.66)*indicator*(1.0-threads*.65);
	}else{
		vec2 p=local.xy;
		float aa=max(.00035,length(fwidth(p))*.38);
		float val=dot(tex,vec3(.21,.68,.11));
		float outer=smoothstep(.66,.8,abs(p.x));
		finish=vec3(.019,.035,.057)+tex*vec3(.78,.81,.91);
		finish*=mix(1.0,.69,outer);
		float rim=slit(vec2(abs(p.x)-.739,p.y),vec2(.003,.99),.003,aa);
		finish=mix(finish,vec3(.42,.285,.143),rim*.85);
		rough=clamp(.30+rm.x*.33,.35,.67);
		metal=.12+.37*rm.y;
		if(kind==1){
			float chart=1.0-smoothstep(1.34,1.83,length((world.zy-vec2(-1.45,2.77))*vec2(1.0,.90)));
			finish=mix(finish,vec3(.015,.044,.091)+finish*.27,chart);
			float line=slit(vec2(abs(p.x)-.6055,p.y),vec2(.006,.426),.006,aa);
			float guide=slit(p-vec2(.0,1.79),vec2(.332,.012),.012,aa);
			float lower=slit(p-vec2(.4415,-1.9705),vec2(.068,.008),.006,aa);
			glow=(vec3(.27,.89,1.0)*line*.85+vec3(.8,.925,1.0)*guide*1.35+vec3(1.0,.54,.12)*lower*1.6)*(1.0-chart);
			float seal=slit(p-vec2(.4415,-1.6955),vec2(.118),.118,aa)-slit(p-vec2(.4415,-1.6955),vec2(.10),.1,aa);
			finish=mix(finish,vec3(.44,.194,.07)*(.53+val),seal);
		}
	}
	ALBEDO=finish;
	METALLIC=metal;
	ROUGHNESS=rough;
	EMISSION=glow;
}
