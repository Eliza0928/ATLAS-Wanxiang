shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D nacre : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D metal_rough : filter_linear_mipmap_anisotropic;
uniform int fitting = 0;
varying float outside;
varying vec2 fitting_xy;

void vertex() {
	// Inner gores receive the mint bounce from the lamp. The outer shell catches warm light.
	vec3 outward = normalize(vec3(VERTEX.x, .72 * (VERTEX.y + .62), VERTEX.z));
	outside = smoothstep(-.22, .22, dot(NORMAL, outward));
	fitting_xy = VERTEX.xz;
}

void fragment() {
	vec3 paint = pow(texture(nacre, UV).rgb, vec3(.85));
	vec2 finish = texture(metal_rough, UV).gb;
	float champagne = smoothstep(.10, .42, (paint.r - paint.b) / max(.22, paint.r));
	vec3 lining = mix(paint * vec3(.76, 1.11, 1.15) + vec3(.012, .055, .053), paint, champagne * .68);
	vec3 pearl = mix(lining, paint, outside);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = pearl;
	METALLIC = finish.y * mix(.22, .55, champagne);
	ROUGHNESS = clamp(.24 + .47 * finish.x, .28, .66);
	SPECULAR = .35;
	CLEARCOAT = .21;
	CLEARCOAT_ROUGHNESS = .32;
	EMISSION = pearl * mix(.42, .55, outside);
	EMISSION += .065 * rim * mix(vec3(.34, .71, .78), vec3(.94, .49, .24), champagne);
	if (fitting != 0) {
		float r = length(fitting_xy);
		if (fitting == 1) {
			float groove = 1.0 - smoothstep(.0009, .0025, abs(r - .172));
			vec3 brass = mix(vec3(.72, .44, .205), vec3(.25, .12, .055), groove * .69);
			ALBEDO = brass;
			METALLIC = .57;
			ROUGHNESS = .31;
			EMISSION = brass * (.33 + .13 * rim);
		} else {
			float core = 1.0 - smoothstep(.015, .144, r);
			float band = smoothstep(.116, .124, r) * (1.0 - smoothstep(.133, .14, r));
			vec3 opal = mix(vec3(.90, .54, .25), vec3(1., .85, .63), core);
			ALBEDO = opal;
			METALLIC = 0.;
			ROUGHNESS = .36;
			EMISSION = opal * (.68 + .52 * core - .20 * band);
		}
	}
}
