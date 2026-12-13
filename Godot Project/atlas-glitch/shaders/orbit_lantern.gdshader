shader_type spatial;
// Etched fluted glass on the moving beacon. Object space follows the rigid body.
varying vec3 position;
void vertex() {
	position = VERTEX;
}
void fragment() {
	float angle = atan(position.z,position.x);
	float h = abs(position.y);
	float ribs = pow(max(0.,cos(10.*angle)),16.);
	float alloy = max(smoothstep(.186,.192,h),ribs);
	float detail = (1.-smoothstep(.002,.006,abs(h-.164)));
	float light = .85 + .1*sin(TIME * PI * .5);
	ALBEDO = mix(vec3(.89,.36,.085),vec3(.16,.089,.04),alloy);
	METALLIC = .64*alloy;
	ROUGHNESS = .32;
	EMISSION = vec3(1.,.38,.10) * light * (1.-.66*alloy) * (1.-.5*detail) * (1.1-.55*smoothstep(.06,.22,h));
}
