shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, fog_disabled;
uniform int part = 0;
varying vec3 tank;
varying float fade;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	tank = place - vec3(3.90045,.9506,-1.952);
	fade = 1.;
	if (part == 2) {
		place = MODEL_MATRIX[3].xyz;
		float seed = INSTANCE_CUSTOM.x;
		float phase = fract(seed + TIME * INSTANCE_CUSTOM.y);
		float radius = INSTANCE_CUSTOM.z * (.78 + phase * .36);
		place.y += phase * INSTANCE_CUSTOM.w;
		place.z += .006 * sin(phase*12.+seed*16.)+.004*cos(TIME*1.5+phase*9.);
		vec4 eye = VIEW_MATRIX * vec4(place,1.);
		eye.xy += VERTEX.xy * radius;
		POSITION = PROJECTION_MATRIX * eye;
		fade = smoothstep(0.,.07,phase) * (1.-smoothstep(.93,1.,phase));
	} else {
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.);
	}
}

void fragment() {
	if (part == 2) {
		vec2 q = UV * 2. - 1.;
		float d = length(q);
		float edge = max(.03,fwidth(d));
		float bead = smoothstep(.42,.87,d) * (1.-smoothstep(.84,.92+edge,d));
		float glint = 1.-smoothstep(.02,.36+edge*.24,length(q + vec2(.31,.39)));
		float caustic = 1.-smoothstep(.0,.32,length(q - vec2(.15,.60)));
		ALBEDO = mix(vec3(.155,.647,.91),vec3(1.,1.32,1.4),glint+caustic*.54);
		ALPHA = fade * clamp(bead*.79 + glint + caustic*.59,0.,.98);
	} else {
		float h = clamp(tank.y/.1932,0.,1.);
		float edge = pow(1. - abs(dot(VIEW,NORMAL)), 3.);
		if (part == 0) {
			float glisten = smoothstep(.988,1.,h + .008*sin(tank.z*80.+TIME));
			float seam = 1.-smoothstep(.0,.003,abs(abs(tank.z)-.268));
			ALBEDO = vec3(.25,.84,1.);
			ALPHA = .017 + .115*edge + seam*.15 + .046*glisten;
		} else {
			float wave = tank.y - .192 + .0015*cos(tank.z*54.+TIME*.91) + .0008*sin(tank.z*98.-TIME*1.6);
			float rim = 1.-smoothstep(.0,.0022,abs(wave));
			float ripples = sin(tank.z*85.+TIME+sin(tank.x*94.-TIME*1.38));
			float glint = pow(.5+.5*ripples,6.);
			ALBEDO = mix(vec3(.014,.39,.53),vec3(.31,.93,1.),h*.47+rim*.46);
			ALPHA = .028 + .064*(1.-h) + edge*(.047+glint*.22) + rim*.34;
		}
	}
}
