shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D glaze : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform int kind = 0;
uniform float pulse = 0.;

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec3 color = pow(max(texture(glaze,UV).rgb,vec3(0.)),vec3(.88));
	vec2 finish = texture(orm,UV).gb;
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.5);
	float brass = smoothstep(.035,.32,color.r-color.b);
	ALBEDO = color;
	ROUGHNESS = clamp(.19+.75*finish.x,.34,.77);
	METALLIC = .42*finish.y;
	SPECULAR = .28;
	CLEARCOAT = .05;
	CLEARCOAT_ROUGHNESS = .38;
	float sky = .72+.28*smoothstep(-.73,.61,dot(NORMAL,vec3(-.14,.95,.28)));
	if (kind == 0) {
		float glass = smoothstep(.025,.35,color.g+color.b*.7-color.r*.86);
		float core = smoothstep(.56,.96,color.r)*smoothstep(.23,.65,color.g);
		EMISSION = color*(.32+glass*.57+core*.48)*(.98+pulse*.069);
		EMISSION += vec3(.06,.19,.22)*rim*glass;
		CLEARCOAT = .25;
	} else {
		EMISSION = color*sky*(kind == 1 ? .41 : .53);
		EMISSION += vec3(.099,.055,.019)*rim*brass;
	}
}
