shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D glaze : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform vec3 hook;
uniform float age = 0.;
varying vec3 position;

void vertex() {
	position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-hook;
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec3 dye = texture(glaze,UV).rgb;
	vec2 finish = texture(orm,UV).gb;
	float z = -position.y;
	float radius = length(position.xz);
	float az = atan(position.z,position.x);
	float gold = smoothstep(.028,.26,dye.r-dye.b)*smoothstep(.03,.36,dye.r);
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	float shell = smoothstep(.13,.32,z)*(1.-smoothstep(.658,.76,z));
	float green = smoothstep(.005,.26,dye.b-.86*dye.r);
	float water = sin(az*5.+age*1.05+z*7.)*.5+.5;
	vec3 opal = mix(vec3(.03,.69,1.),vec3(.05,1.,.76),water);
	vec3 wave = mix(vec3(1.0,.33,.19),opal,green);
	float glass = (1.-gold*.86)*shell;
	float jewel = smoothstep(.88,1.055,z) * (1.-.85*gold);
	float bulb = (1.-smoothstep(.065,.159,radius))*smoothstep(.55,.651,z)*(1.-smoothstep(.76,.86,z));
	float pulse = .99+.082*sin(1.05*age);
	float ripple = pow(.5+.5*sin(18.*z-2.*age+az*2.),5.);
	vec3 color = pow(max(dye,vec3(0.)),vec3(1.005));
	color *= mix(vec3(1.),vec3(.46,.91,1.12),green*glass);
	ALBEDO = color*mix(vec3(.96,.96,1.),vec3(1.1,.85,.63),gold);
	ROUGHNESS = clamp(.18+.52*finish.x,.25,.66);
	METALLIC = max(.51*gold,.29*finish.y);
	SPECULAR = .25;
	CLEARCOAT = .37;
	CLEARCOAT_ROUGHNESS = .33;
	EMISSION = color*(.25+.15*gold);
	EMISSION += pulse*glass*(color*vec3(.54,.70,.71)+wave*(.13+.34*water+.23*ripple)*(.26+.74*color.g));
	EMISSION += pulse*glass*rim*vec3(.09,.25,.28);
	EMISSION += jewel*(.43+1.0*ripple+.46*pulse)*mix(wave,color,.32);
	EMISSION += bulb*vec3(2.23,1.29,.53)*pulse;
}
