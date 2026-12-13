shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float seconds;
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
	ALBEDO = body;
}



