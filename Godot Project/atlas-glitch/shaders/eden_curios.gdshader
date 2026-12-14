shader_type spatial;

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform bool flower;
uniform float light_level = 0.5;
uniform float weather = 0.;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	vec3 pigment = texture(color_map, UV).rgb;
	vec2 finish = texture(surface_map, UV).gb;
	float edge = pow(1.0-clamp(dot(VIEW, NORMAL), 0., 1.), 3.);
	ALBEDO = pigment;
	METALLIC = finish.g * .78;
	ROUGHNESS = clamp(finish.r, .30, .88);
	SPECULAR = .32;
	EMISSION = pigment * .048;
	if (flower) {
		// Mask the core in the fitted mesh's local coordinates, before desk scaling.
		float d = distance(local_point, vec3(-.01404,.78112,-.00202));
		float core = (1.-smoothstep(.17,.188,d)) * smoothstep(.025,.18,pigment.r-pigment.b);
		float petals = (1.-smoothstep(.165,.32,d)) * max(0.,pigment.r-.06);
		vec3 gold = vec3(1.,.52,.14);
		EMISSION += gold * core * (.85+1.64*light_level+.25*edge);
		EMISSION += gold * petals * (.17+.23*light_level);
	} else {
		float gold = smoothstep(.12,.47,pigment.r-pigment.b) * smoothstep(.27,.61,pigment.r);
		float sun = 1.-smoothstep(.12,.17,distance(local_point,vec3(.012,.589,.218)));
		float sky = smoothstep(.23,.34,local_point.y);
		vec3 tint = mix(vec3(.11,.27,.37),vec3(.07,.21,.64),weather*.5);
		EMISSION += pigment * gold * (.085+sun*(.64-.26*weather));
		EMISSION += tint * sky * (edge*.62 + (.045+.10*weather)*(1.-gold));
	}
}
