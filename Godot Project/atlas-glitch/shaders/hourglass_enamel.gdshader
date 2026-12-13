shader_type spatial;
// Keep the original metal etching. Only recolor the luminous green channel.
uniform sampler2D base : source_color, filter_linear_mipmap;
uniform vec3 accent : source_color = vec3(0.42, 0.92, 0.94);
uniform float pulse : hint_range(0, 1) = 0.0;
void fragment() {
	vec3 a = texture(base, UV).rgb;
	float mask = smoothstep(.005, .18, a.g - max(a.r,a.b));
	ALBEDO = mix(vec3(.105,.16,.19) + a*.48, accent*.45, mask);
	ROUGHNESS = .34;
	METALLIC = .6 - .35*mask;
	EMISSION = accent * (mask * min(1.1,a.g*1.6)) * (1.0 + 1.4*pulse);
}
