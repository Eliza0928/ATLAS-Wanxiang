shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform int finish = 0;
uniform float breath = 1.0;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	float edge = 1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0);
	float rim = edge * edge;
	float dist = length(local_point.xz);
	float band = sin(32.0*dist + 4.0*sin(local_point.x*7.0 + local_point.z*3.0));
	float shine = pow(max(dot(NORMAL,normalize(vec3(.51,.35,.79))),0.0), 22.0);
	vec3 milk = vec3(1.0,.77,.58);
	vec3 tint = mix(vec3(.90,.58,.62),vec3(.48,.85,.93),
					smoothstep(.0,.95,edge+.13*band+.18*sin(dist*5.0)));
	ROUGHNESS = .27;
	SPECULAR = .46;
	if (finish == 1) {
		// Brushed champagne with warm reflected light from the inlays.
		vec3 gold = mix(vec3(.47,.145,.033),vec3(1.,.65,.25),.45+.35*band+.2*edge);
		ALBEDO = gold;
		METALLIC = .68;
		ROUGHNESS = .24;
		EMISSION = gold*(.31+rim*.65) + milk*shine*.52;
	} else if (finish == 2) {
		// Recessed, satin blue enamel with a pool of reflected light.
		ALBEDO = vec3(.016,.064,.123);
		METALLIC = .34;
		ROUGHNESS = .46;
		EMISSION = vec3(.005,.031,.064)*(.38+.62*smoothstep(.2,1.75,dist));
	} else if (finish == 3 || finish == 4) {
		// Panel coordinates are shared by all five arms. No transparency pass
		// is needed for the apparent depth of the laminated coloured glass.
		float t = UV.x;
		float width = abs(2.*UV.y-1.);
		float arch = 1. - smoothstep(.45,1.,width);
		float stria = .5+.5*sin(width*13.+t*6.+2.*sin(9.*t));
		vec3 glass = mix(vec3(.038,.36,.70),vec3(.08,.94,.79),smoothstep(.03,.88,t));
		if (finish == 4) {
			glass = mix(vec3(1.,.44,.23),vec3(.97,.105,.29),smoothstep(.04,.97,t));
		}
		glass = mix(glass,milk,.09*stria+.15*rim+.12*(1.-t));
		ALBEDO = glass*.55;
		EMISSION = glass*breath*(.31+.36*arch+.065*stria) + milk*shine*.24;
		ROUGHNESS = .18;
	} else if (finish == 5 || finish == 6) {
		vec3 glass = mix(vec3(1.,.78,.48), vec3(1.,.43,.24), min(1.,1.7*edge));
		float power = finish == 6 ? 1.48 : 1.29;
		ALBEDO = milk*.74;
		EMISSION = glass*power*breath*(1.0-.51*edge)+tint*rim*.35;
		ROUGHNESS = .18;
	} else {
		ALBEDO = tint;
		EMISSION = (.18+.083*band+.22*rim)*tint + milk*.082;
		METALLIC = .19;
	}
}

void light() {
	// The existing cabin omni is only a few centimetres from the moonstone.
	// Keep its highlights local without altering the illumination of the room.
	vec3 li = min(LIGHT_COLOR * ATTENUATION, vec3(.8));
	float n = max(dot(NORMAL, LIGHT),0.);
	vec3 half_vector = normalize(VIEW + LIGHT);
	float spec = pow(max(dot(NORMAL,half_vector),0.),32.);
	DIFFUSE_LIGHT += li * (.15*n);
	SPECULAR_LIGHT += li * (.29*spec*n);
}
