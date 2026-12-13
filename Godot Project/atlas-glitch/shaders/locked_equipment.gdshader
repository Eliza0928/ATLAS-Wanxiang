shader_type canvas_item;
uniform bool locked = false;
void fragment() {
	if (locked) {
		float light = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
		COLOR.rgb = vec3(light * 0.76);
	}
}
