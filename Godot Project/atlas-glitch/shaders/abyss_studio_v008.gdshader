shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D glaze : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform int kind = 0;
uniform vec3 variation = vec3(1.);
uniform float low_y = -1.;
uniform float height = 2.;
varying float h;

void vertex() {
	h = clamp((VERTEX.y - low_y) / max(.001,height),0.,1.);
}

void fragment() {
	vec3 pigment = texture(glaze,UV).rgb;
	vec2 finish = texture(orm,UV).gb;
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	vec3 color = pow(max(pigment,vec3(.0)),vec3(.84))*variation;
	ALBEDO = color;
	ROUGHNESS = clamp(.16+.79*finish.x,.26,.88);
	METALLIC = .62*finish.y;
	float sky = .61+.39*smoothstep(-.7,.7,dot(NORMAL,vec3(-.28,.94,.19)));
	if (kind == 0) {
		// Porcelain planter and softly luminous veins on the broad kelp leaves.
		float blade = smoothstep(.19,.39,h) * smoothstep(.02,.16,color.g-color.r*.74);
		float speckle = smoothstep(.44,.93,color.g)*smoothstep(.22,.66,color.b);
		EMISSION = color*vec3(.33,.36,.39)*sky;
		EMISSION += blade*(color*vec3(.04,.18,.17)+vec3(.028,.42,.40)*speckle+vec3(.008,.074,.055)*rim);
		CLEARCOAT = .31-.19*blade;
		CLEARCOAT_ROUGHNESS = .3;
	} else if (kind == 1) {
		// Keep the enamel and handle dark. Only warm colours inside the tube glow.
		float tube = smoothstep(.145,.235,h)*(1.-smoothstep(.68,.757,h));
		float jelly = tube*smoothstep(.105,.36,color.r-max(.9*color.g,.57*color.b));
		EMISSION = color*vec3(.38,.39,.43)*sky + color*vec3(.65,.41,.28)*jelly;
		EMISSION += tube*vec3(.005,.055,.089)*smoothstep(.08,.4,color.b);
		CLEARCOAT = .51;
		CLEARCOAT_ROUGHNESS = .24;
	} else {
		// Let the reef darken toward its foot so the original sea floor reads through.
		ALBEDO = color * vec3(.8,.91,.95);
		ROUGHNESS = max(ROUGHNESS,.66);
		METALLIC = .0;
		EMISSION = color*vec3(.38,.35,.32)*sky*(.22+.78*smoothstep(.08,.50,h));
	}
}
