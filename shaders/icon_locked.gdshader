shader_type canvas_item;
// A locked icon: no colour, and dark.

void fragment() {
	float g = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(vec3(g), COLOR.rgb, 0.08) * 0.72;
}
