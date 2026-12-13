shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float seconds;
uniform sampler2D floor_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ripple : repeat_enable, filter_linear_mipmap;
uniform float clarity : hint_range(0.0, 2.0) = 1.0;
uniform float glimmer : hint_range(0.0, 2.0) = 1.0;
varying vec3 stone;
void vertex() {
	stone = VERTEX;
}
float pebble(vec2 p) {
	vec3 k = fract(p.xyx * vec3(.1031, .1030, .0973));
	k += dot(k, k.yzx + 33.33);
	return fract((k.x + k.y) * k.z);
}
float field(vec2 p) {
	vec2 ij = floor(p);
	vec2 w = fract(p);
	w = w*w*(3.0 - 2.0*w);
	return mix(mix(pebble(ij),pebble(ij+vec2(1,0)),w.x),
		mix(pebble(ij+vec2(0,1)),pebble(ij+1.0),w.x),w.y);
}
void fragment() {
	float distant = UV.x;
	float crown = UV.y;
	float level = smoothstep(-1.15, 5.2, stone.y);
	vec2 p = vec2(stone.x + .23*stone.z, stone.y - .61*stone.z);
	float grain = field(p * vec2(2.4, 3.2));
	float ledges = field(p*vec2(1.55,5.7) + grain*.65);
	float cracks = field(p*vec2(8.7,12.3) + ledges*.9);
	vec3 n = normalize(cross(dFdx(stone),dFdy(stone)));
	if(n.z < 0.0) n = -n;
	float up = smoothstep(-.15,.98,dot(n,normalize(vec3(-.36,.95,.09))));
	float rock = .32*grain + .35*ledges + .13*cracks + .20*up;
	float rim = smoothstep(.76,1.,crown) * (.36 + .64*rock);
	float shaft = field(vec2((stone.x - stone.y*.46)*.82 + seconds*.025, 7.12));
	float wash = (.49 + .51*shaft) * (.38 + .62*level);
	vec3 near_water = mix(vec3(.001,.008,.041),vec3(.008,.032,.115),level);
	vec3 far_water = mix(vec3(.004,.021,.090),vec3(.014,.070,.204),level);
	vec3 body = mix(near_water,far_water,distant);
	float texture_gain = mix(1.0,.46,distant)*clarity;
	body *= 1.0 + (rock-.48) * texture_gain * .96;
	float light = (.3*up + .68*rim + .16*rock) * wash;
	body += vec3(.0022,.026,.056) * light * glimmer;
	body += vec3(.008,.0007,.021) * smoothstep(1.0,8.0,stone.x) * (.36+.64*distant);
	vec2 map = vec2(stone.x+.16*stone.z,stone.y-.64*stone.z);
	vec3 reef = texture(floor_color,map*.43).rgb;
	float mottled = clamp(dot(reef,vec3(.22,.65,.13))*3.16,.0,1.);
	vec2 surf = map*.066 + vec2(.012,-.008)*seconds;
	float glint = texture(ripple, surf).g + texture(ripple,surf.yx*1.37+vec2(-.024,.017)*seconds).r;
	float wake = smoothstep(1.05,1.29,glint);
	body *= mix(.63,1.48,mottled)*(.93+.14*grain);
	body += vec3(.004,.047,.053)*(.17+.65*up+.27*rim)*(.34+.66*mottled);
	body += vec3(.011,.065,.078)*wake*(.12+.68*up+.20*mottled)*(.28+.72*wash);
	vec3 haze = mix(vec3(.002,.032,.091),vec3(.008,.12,.19),level);
	ALBEDO = mix(body,haze,distant*.55);
}



