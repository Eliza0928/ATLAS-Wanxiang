shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D glaze : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform int kind = 0;
uniform float time_s = 0.0;
varying vec3 local_point;
void vertex() {
	local_point = VERTEX;
}
void fragment() {
	if (kind == 0) {
		vec3 pigment = texture(glaze, UV).rgb;
		vec3 maps = texture(orm, UV).rgb;
		vec3 gold = pow(max(pigment, vec3(.001)), vec3(.77)) * vec3(1.12,.97,.72);
		ALBEDO = gold;
		ROUGHNESS = mix(.32,.59,maps.g);
		METALLIC = mix(.36,.61,maps.b);
		SPECULAR = .48;
		EMISSION = .28 * gold;
	} else {
		float grain = fract(sin(dot(floor(local_point*382.), vec3(32.19,63.31,97.53))) * 4375.23);
		float glint = smoothstep(.96,.999,grain) * .14;
		float fall = kind == 2 ? .13 * sin(time_s*13. + local_point.y*174.) : 0.;
		vec3 mint = mix(vec3(.26,.51,.17),vec3(.54,.79,.36),.30+.43*grain+fall);
		ALBEDO = mint + glint;
		ROUGHNESS = .73;
		METALLIC = .03;
		SPECULAR = .31;
		EMISSION = .34 * mint + vec3(glint);
	}
}
