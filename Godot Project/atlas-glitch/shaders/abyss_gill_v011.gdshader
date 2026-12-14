shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D enamel : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;

void fragment() {
	vec3 paint = texture(enamel, UV).rgb;
	vec2 surface = texture(orm, UV).gb;
	float energy = dot(paint, vec3(.2126,.7152,.0722));
	float teal = smoothstep(.002,.053, paint.g - paint.r*.88);
	float trim = smoothstep(.024,.17,energy) * (1.-smoothstep(.001,.05,paint.g-paint.r*.9));
	vec3 tint = mix(vec3(.92,1.15,1.03),vec3(1.18,.99,.74),trim);
	vec3 color = pow(max(paint,vec3(0.)),vec3(.88)) * tint;
	float fresnel = pow(clamp(1.-dot(normalize(NORMAL),VIEW),.001,1.),2.);
	vec3 world_normal = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	float sky = .73+.27*smoothstep(-.4,.76,world_normal.y);
	ALBEDO = color;
	ROUGHNESS = clamp(.30 + .64*surface.x,.38,.91);
	METALLIC = clamp(surface.y*.52+trim*.13,.04,.68);
	SPECULAR = .18;
	EMISSION = color*(.42+.27*trim)*sky;
	EMISSION += vec3(.011,.072,.052)*fresnel*teal + vec3(.11,.059,.018)*trim*fresnel;
}
