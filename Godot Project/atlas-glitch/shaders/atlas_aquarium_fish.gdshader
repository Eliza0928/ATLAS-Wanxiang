shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D scales : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D finish_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 center;
uniform float span;
uniform float beat;
uniform float flow;
uniform float stroke;
uniform float portrait;
uniform int species;
varying vec3 local_pos;

void vertex() {
	// Each source is modelled with its nose on -X. The forebody stays rigid.
	vec3 p = (VERTEX-center) / span;
	float rear = clamp(p.x+.5, 0., 1.);
	float start = species == 0 ? .41 : .27;
	float lever = max(0., (rear-start)/(1.-start));
	float wave = beat - rear*4.15;
	float amp = stroke * (species == 0 ? .084 : .112);
	float swing = amp*lever*lever*sin(wave);
	float gradient = amp*lever*(2.*sin(wave)/(1.-start) - 4.15*lever*cos(wave));
	p.z += swing;
	p.x -= .48*swing*swing;
	NORMAL = normalize(vec3(NORMAL.x-gradient*NORMAL.z,NORMAL.yz));

	// The firefish's long first dorsal ray folds gently. Shorter fins undulate
	// from root to tip, with the paired fins rowing out of phase with the tail.
	float h = p.y + (species == 1 ? .084 : .025);
	float dorsal = smoothstep(species == 1 ? .104 : .155, .285, h);
	float fringe = smoothstep(.121, .225, abs(h)) * smoothstep(.33, .56, rear);
	float fan = sin(beat*1.34 - rear*8.5 + h*2.9);
	p.z += (.018*dorsal + .013*fringe)*fan;
	p.x += .014*dorsal*cos(beat*.75-2.3*h);
	float side = sign(p.z);
	float paddle = smoothstep(.038, species == 2 ? .125 : .079, abs(p.z));
	paddle *= smoothstep(.2,.38,rear)*(1.-smoothstep(.49,.63,rear));
	float row = beat*1.61 + side*.28;
	p.z += side*paddle*.014*sin(row);
	p.y += .011*paddle*cos(row);
	p.x += .013*paddle*sin(row-.76);
	float gill = smoothstep(.1,.23,rear)*(1.-smoothstep(.23,.34,rear));
	p.z *= 1.+.026*gill*sin(beat*.48);
	VERTEX = p*span+center;
	local_pos = p;
}

void fragment() {
	vec3 pigment = texture(scales,UV).rgb;
	float luminance = dot(pigment,vec3(.2126,.7152,.0722));
	pigment = max(vec3(0.),mix(vec3(luminance),pigment,1.12));
	vec2 finish = texture(finish_map,UV).gb;
	float rim = pow(1.-clamp(dot(NORMAL, VIEW),0.,1.),3.);
	float ink = (1.-smoothstep(.018,.094,luminance))*(1.-smoothstep(.22,.39,local_pos.x+.5));
	float arc = sin(16.*local_pos.x-8.*local_pos.y+flow*.91);
	float glint = pow(max(0.,sin(arc*1.3 + local_pos.x*7.5 + flow*.61)),6.);
	float up = smoothstep(-.12,.13,local_pos.y);
	ALBEDO = pigment;
	ROUGHNESS = mix(clamp(finish.x,.26,.79),.13,ink);
	METALLIC = min(finish.y*.46,.46);
	SPECULAR = .42+.26*ink;
	EMISSION = pigment * (vec3(.36,.39,.43) + portrait*.093 + up*glint*.18);
	EMISSION += vec3(.42,.85,.98)*rim*(.035+.085*up);
}
