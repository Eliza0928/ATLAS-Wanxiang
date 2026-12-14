shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D titanium : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
varying float face;

void vertex() {
	// The source has its decorated face towards +Z. Finish the compressed
	// sidewalls in satin titanium, keeping the original mapped face and screws.
	face = smoothstep(.61, .855, VERTEX.z) * smoothstep(-.10, .46, NORMAL.z);
}

void fragment() {
	vec3 face_color = texture(titanium, UV).rgb;
	vec2 finish = texture(orm, UV).gb;
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 r = normalize(mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL));
	float teal = smoothstep(.008,.065,min(face_color.g,face_color.b)-face_color.r);
	float lume = dot(face_color,vec3(.213,.715,.072));
	vec3 side = mix(vec3(.105,.077,.059),vec3(.34,.245,.15),
		.28+.36*sqrt(lume)+.26*n.y);
	vec3 gold = pow(face_color,vec3(.84)) * vec3(1.055,.955,.82);
	vec3 enamel = mix(face_color*vec3(.72,1.64,1.85),vec3(.006,.25,.31),.54);
	vec3 color = mix(side, mix(gold,enamel,teal), face);
	float edge = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	float highlight = pow(max(dot(r,normalize(vec3(.38,.83,.46))),0.),19.);
	float sky = .29+.19*max(n.y,0.)+.12*max(n.z,0.);
	ALBEDO = color;
	METALLIC = mix(.48*finish.y,.19,teal*face);
	ROUGHNESS = clamp(.20+.36*finish.x-.10*teal*face,.20,.62);
	SPECULAR = .32;
	CLEARCOAT = .17+.16*teal*face;
	CLEARCOAT_ROUGHNESS = .26;
	EMISSION = color*(sky + .10*edge + .37*teal*face);
	EMISSION += vec3(.33,.25,.15)*highlight*(1.-teal*face);
}
