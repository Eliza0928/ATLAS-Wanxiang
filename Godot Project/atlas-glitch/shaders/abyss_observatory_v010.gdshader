shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int kind = 0;
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	if (kind == 0) {
		// Large shell lamellae and a fine, wandering line of pearl in the ceramic.
		vec2 p = pos.zx * vec2(2.1, 8.5);
		float wave = p.y + sin(p.x*1.92)*.41 + sin(p.x*3.75 + sin(p.y))*.26;
		float line = abs(sin(wave*3.8 + .35*sin(p.x*4.6+wave)));
		float pearl = 1.-smoothstep(.014,.083,line);
		float rim = pow(1.-max(dot(NORMAL,VIEW),0.),2.);
		vec3 tint = mix(vec3(.17,.34,.49), vec3(.62,.72,.71), .53+.22*sin(wave*2.)+.14*sin(wave*5.));
		tint += vec3(.12,.095,.055)*pearl;
		ALBEDO = tint;
		EMISSION = tint*(.118+.10*rim);
		METALLIC = .16;
		ROUGHNESS = .34;
		SPECULAR = .30;
	} else {
		vec3 sheet = texture(atlas, UV).rgb;
		float foil = kind == 2 ? smoothstep(.34,.78,sheet.r) : 0.;
		ALBEDO = sheet * (kind == 1 ? .45 : .66);
		EMISSION = sheet * (kind == 1 ? .56 : .55+.18*foil);
		METALLIC = .36*foil;
		ROUGHNESS = .77-.46*foil;
		SPECULAR = .15+.22*foil;
	}
}
