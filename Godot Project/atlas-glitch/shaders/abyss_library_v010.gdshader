shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = .5;
uniform float metal = .0;
uniform int finish = 0;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

// Soft occlusion directly under the objects on the two fixed horizontal slabs.
float footprint(vec2 pos, vec2 centre, vec2 size) {
	vec2 delta = abs(pos - centre) - size;
	return smoothstep(-.022, .056, max(delta.x,delta.y));
}

void fragment() {
	vec3 p = local_pos;
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 r = normalize(mat3(INV_VIEW_MATRIX) * reflect(-VIEW, normalize(NORMAL)));
	float edge = pow(clamp(1. - dot(NORMAL, VIEW), .001, 1.), 2.);
	float key = smoothstep(-.32,.9,dot(n,vec3(.34,.79,-.51)));
	float bounce = smoothstep(.35,.98,dot(n,vec3(.52,-.35,.77)));
	float gleam = pow(clamp(dot(r,normalize(vec3(.73,.66,-.27))),.001,1.),19.);
	float strip = pow(clamp(dot(r,normalize(vec3(.32,.82,.48))),.001,1.),37.);
	vec3 sky = mix(vec3(.28,.37,.56),vec3(1.2,1.17,1.06),key) + vec3(.06,.16,.21)*bounce;
	vec3 c = tint.rgb;
	vec3 shine = vec3(.0);
	float lift = .26;
	float ao = 1.;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = .23;
	if (finish == 1) {
		// A pearly, fine-grained wave on the glazed panels and shell inlay.
		float wave = sin(24. * p.y + 3.4 * sin(6.7 * p.z + 2.1 * p.x) + 1.1 * sin(17. * p.x + 9. * p.z));
		c *= 1. + .055 * wave;
		c += edge * vec3(.023, .048, .068) + vec3(.014,.007,.016) * (1. + wave);
		CLEARCOAT = .27;
		CLEARCOAT_ROUGHNESS = .34;
		shine = vec3(.95,.79,.68)*gleam*.17 + vec3(.25,.67,.92)*strip*.21;
		lift = .254;
		if (abs(p.y - .94) < .0016 && n.y > .7) {
			float books = footprint(p.xz,vec2(.09,.6),vec2(.15,.212));
			float tray = smoothstep(.68,1.39,length((p.xz - vec2(.026,.005))/vec2(.147,.22)));
			float base = smoothstep(.14,.24,length(p.xz - vec2(.019,-.639)));
			ao = .21 + .79 * min(books,min(tray,base));
		} else if (abs(p.y - 2.162) < .0015 && n.y > .7) {
			float books = footprint(p.xz,vec2(-.171,-.138),vec2(.116,.348));
			float toy = smoothstep(.07,.19,length(p.xz - vec2(-.132,.437)));
			float pot = smoothstep(.065,.136,length(p.xz - vec2(-.174,-.716)));
			ao = .17 + .83 * min(books,min(toy,pot));
		}
	} else if (finish == 2) {
		lift = .385 + edge * .17;
		METALLIC *= .82;
		shine = vec3(1.,.72,.41)*(gleam*.31 + strip*.62);
	} else if (finish == 3) {
		float filter_width = max(length(fwidth(p)), .00001);
		float cloth = sin(1750. * (p.y + p.x)) * sin(1520. * p.z);
		c *= 1. + .09 * cloth * (1. - smoothstep(.0005, .0024, filter_width));
		lift = .34;
		shine = edge * c * .17;
	} else if (finish == 4) {
		float band = .5 + .5*sin(31. * p.y + 3.1*sin(p.z*18. + p.x*9.));
		float pearl = .24 + .21*band + .47*key;
		c = mix(vec3(1.,.35,.136),vec3(1.,.85,.61),pearl);
		sky = vec3(1.);
		lift = .86 - .39 * edge + .24 * gleam;
	} else if (finish == 5) {
		sky = vec3(1.);
		lift = 1.26;
	}
	ALBEDO = c * ao;
	EMISSION = (c * sky * lift + shine) * ao;
}
