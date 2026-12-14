shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// Positions relative to the middle of the tank floor. All distances in metres.
uniform int part = 0;
uniform vec3 origin = vec3(3.90045, 0.9506, -1.952);
varying vec3 p;
varying vec3 n;

float hash(vec2 v) {
	vec3 p3 = fract(v.xyx * vec3(.1031,.103,.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 v) {
	vec2 i = floor(v);
	vec2 f = fract(v);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i+vec2(1.,0.)), f.x),
		mix(hash(i+vec2(0.,1.)), hash(i+vec2(1.)), f.x), f.y);
}

float lace(vec2 coord) {
	vec2 q = coord * vec2(87.,94.);
	q += 1.65 * sin(q.yx * .63 + vec2(.74,-.57) * TIME);
	q += .76 * cos(q.yx + vec2(-.5,.34) * TIME);
	float lines = sin(q.x) + .83 * cos(q.y) + .33 * sin(q.x+q.y*.64);
	return .11 / (.12 + abs(lines)) * (.6 + .4 * cos(q.y*.58));
}

// The five original stipes are built from a stem and pairs of rounded
// leaves. Taper the cross section gently without separating the leaves.
vec2 stipe(vec3 at) {
	if (at.z < -.07) {
		if (at.x > .0) { return vec2(.0476, -.1911 + .125*(at.y+.031)); }
		return vec2(-.0476, -.1355 + .154*(at.y+.031));
	}
	if (at.z < .10) { return vec2(.0748, .0346 + .137*(at.y+.031)); }
	if (at.x > .0) { return vec2(.0272, .1775 + .125*(at.y+.031)); }
	return vec2(-.0612, .2247 + .187*(at.y+.031));
}

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz - origin;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (part == 1 || part == 3) {
		if (part == 1) {
			vec2 d = p.xz - stipe(p);
			VERTEX.xz -= d*(.70 - .62*smoothstep(.008,.021,length(d)));
			VERTEX.z += .0038*sin(p.y*85.+p.x*51.) + p.y*.048;
			VERTEX.y += length(d)*.72 - d.y*.34;
		}
		// The blade roots stay fixed even during the strongest current.
		float weight = part == 1 ? smoothstep(.0, .14, p.y) : UV.y * UV.y;
		vec2 bend = vec2(sin(1.3*TIME + p.z*30.+p.y*19.),
			.78*cos(TIME*1.54 + p.x*57.+p.y*17.));
		VERTEX.xz += weight * .005 * bend;
	} else if (part == 2) {
		VERTEX *= 1.0 + .19 * (noise(p.zy*165. + p.x*40.) - .5);
	}
}

void fragment() {
	vec2 pattern = p.zy + vec2(.38, .59) * p.x;
	float light = lace(pattern);
	float top = .5 + .5 * dot(normalize(n), normalize(vec3(-.4,.87,-.26)));
	vec3 tint = COLOR.rgb;
	if (part == 0) {
		// A stratified sand face visible below the sill, then ripples and
		// grains on the upper surface, dimmer beneath the two outcrops.
		vec2 plane = vec2(p.z, p.x + p.y);
		float grain = noise(plane*1100.);
		float grit = noise(plane*359.);
		float crest = sin(p.x*151.+sin(p.z*36.)*1.3+noise(plane*39.)*3.);
		float band = noise(vec2(p.z*23.,p.y*366.+.68*sin(26.*p.z)));
		float surface = smoothstep(-.042, .001, p.y);
		float shade = .47 + .53*smoothstep(.015,.11,length((p.xz-vec2(.063,.199))*vec2(1.,.8)));
		shade *= .44 + .56*smoothstep(.018,.119,length(p.xz-vec2(.061,-.206)));
		tint = mix(vec3(.064,.119,.146), vec3(.51,.405,.276), surface);
		tint *= (.48 + .55*grain + .41*grit + .15*band + .09*crest);
		float roots = smoothstep(.005,.050, length(p.xz-stipe(p)));
		tint *= (.48 + .56 * top) * shade * (.72 + .28*roots);
		tint += vec3(.31,.51,.48) * lace(plane)*surface*shade;
	} else if (part == 1 || part == 3) {
		// Keep the original five green stems and blend new ribbon leaves
		// around them. The central rib and fine striations follow leaf UVs.
		float tip = part == 1 ? smoothstep(.0,.156,p.y) : UV.y;
		float mid = 1. - smoothstep(0.,.13,abs(UV.x-.5));
		vec3 leaf = part == 1 ? vec3(.041,.267,.121) : COLOR.rgb;
		tint = mix(vec3(.002,.062,.077), leaf, .28+.72*tip);
		tint *= .42 + .57*top + .23*light + .23*mid + .075*cos(UV.x*46.);
		if (part == 1) {
			tint *= .80 + .20*noise(pattern*195.);
			tint += vec3(.024,.056,.02) * smoothstep(.042,.11,p.y);
		}
		tint += vec3(.13,.18,.037)*pow(tip,4.);
	} else if (part == 2 || part == 6) {
		float grain = noise(pattern * 465.);
		float islands = noise(pattern * 109.);
		tint *= .29 + top * (.39+.35*islands+.46*grain) + light*.46;
		tint += vec3(.016,.053,.06)*smoothstep(.4,.9,grain);
		tint *= .67 + .33*smoothstep(-.005,.027,p.y);
	} else if (part == 7) {
		tint = mix(vec3(.021,.060,.073),vec3(.23,.236,.172),top);
		tint *= .57 + .52*noise(pattern*382.) + .34*light;
	} else if (part == 4) {
		if (!FRONT_FACING) { discard; }
		// A cool backing and refracted light seen through the rear pane.
		float depth = clamp(p.y/.197, .0, 1.);
		float ray = p.z - p.y*.36 + .003*sin(27.*p.y + TIME*.49) + .26*(p.x-.126);
		float shafts = pow(noise(vec2(ray*25.,TIME*.106)), 3.);
		shafts += .33 * pow(noise(vec2(ray*86.,TIME*.16)), 2.);
		tint = mix(vec3(.001,.014,.051),vec3(.01,.132,.214),depth);
		tint += vec3(.04,.205,.19)*shafts*(.15+.85*depth);
		tint += vec3(.053,.16,.16)*pow(depth,5.)*(.32+light);
		tint *= (1.-.55*smoothstep(.136,.285,abs(p.z))) * (.58+.42*smoothstep(-.12,.11,p.x));
	} else {
		// Calcareous rim, fluted walls and a dark hollow in each sponge.
		float rim = smoothstep(.72,.80,UV.y)*(1.-smoothstep(.82,.94,UV.y));
		tint *= (.37+.84*top+.14*light+.072*sin(UV.x*75.4)) * (1.-.84*smoothstep(.84,1.,UV.y));
		tint += rim * vec3(.38,.29,.13);
		tint *= .5+.5*smoothstep(0.,.037,p.y);
	}
	ALBEDO = tint;
}
