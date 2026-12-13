shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Physical metre coordinates stay continuous across all inset panels in a bay.
varying flat int finish;
varying float bevel;
varying vec3 world;
uniform float lantern_time = 0.;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	finish = int(round(UV2.x));
	bevel = UV2.y;
}

void fragment() {
	vec3 base = vec3(.005,.012,.031);
	float high = smoothstep(.15,5.25,UV.y);
	float glow = .105;
	float metal = .21;
	float rough = .51;
	if (finish == 1) {
		base = mix(vec3(.015,.036,.11), vec3(.025,.164,.238), high);
	} else if (finish == 2) {
		base = mix(vec3(.010,.023,.062), vec3(.021,.108,.20), high);
	} else if (finish == 3) {
		base = vec3(.064,.138,.206);
		metal = .63;
	} else if (finish == 4) {
		base = vec3(.012,.029,.067);
		metal = .55;
	} else if (finish == 5) {
		base = vec3(.69,.389,.152);
		metal = .66;
		rough = .31;
		glow = .38;
	} else if (finish == 6) {
		base = vec3(.092,.702,.87);
		glow = 1.47;
	} else if (finish == 7) {
		base = vec3(.568,.904,1.);
		glow = 1.78;
	} else if (finish == 8) {
		base = vec3(.0015,.004,.012);
	} else if (finish == 9) {
		base = mix(vec3(.010,.019,.045),vec3(.022,.065,.122),high);
	} else if (finish == 10) {
		base = vec3(.024,.239,.354);
		glow = .98;
	} else if (finish == 11) {
		base = vec3(1.,.52,.146);
		glow = 1.4;
	}
	if (finish==1 || finish==2 || finish==9) {
		float grazed = 1. - clamp(dot(NORMAL,VIEW),0.,1.);
		float cove = exp(-abs(UV.y-4.342)*8.);
		float toe = exp(-abs(UV.y-.133)*6.);
		base *= .91 + .16*high + .06*cos(UV.x*2.5);
		base += vec3(.004,.056,.073)*(cove+.45*toe);
		base += bevel * vec3(.026,.063,.079);
		base += vec3(.011,.034,.041)*grazed*grazed;
		// Contact shade along the inset seams and short spill from the guide lights.
		vec2 size_m = COLOR.ba * 9.;
		if (min(size_m.x, size_m.y) > .23) {
			vec2 edge_m = (.5 - abs(COLOR.rg - .5)) * size_m;
			float edge = min(edge_m.x, edge_m.y);
			base *= .61 + .39 * smoothstep(-.025, .152, edge);
			base *= .865 + .135 * smoothstep(.0, .64, edge);
			float spill = 1. - smoothstep(.36, .97, abs(UV.y - 3.47));
			base += vec3(.006, .097, .133) * exp(-edge_m.x * 9.) * spill;
			base += vec3(.002, .039, .049) * exp(-edge_m.y * 11.) * cove;
		}
		glow = .32 + .14*high + .24*bevel;
		rough = .49 - bevel*.135;
	}
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = .32;
	EMISSION = base * glow;
	// Light refracted from the five hanging drops onto the curved port lining.
	if (world.x < -4.24 && abs(world.z+2.05)<1.37 && (finish==1 || finish==2 || finish==9)) {
		vec2 delta = (world.zy-vec2(-2.045,2.36))*vec2(1.09,.90);
		float r = length(delta);
		float a = atan(delta.y,delta.x);
		float turn = .12*sin(lantern_time*.7);
		float refract = .5+.5*cos(5.*a+turn+.8*r);
		float band = r-.54-.14*refract;
		float scallops = exp(-band*band*55.)*(.16+.84*refract);
		float wash = exp(-3.*r*r);
		float breath = .9+.1*sin(lantern_time*1.05);
		EMISSION += breath*(vec3(.039,.206,.26)*wash+vec3(.018,.086,.092)*scallops);
		EMISSION += vec3(.105,.042,.012)*exp(-4.*r*r)*max(.0,-sin(a));
	}
}
