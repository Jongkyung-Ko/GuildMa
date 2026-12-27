shader_type canvas_item;

// Shift a monster toward a grade color while keeping the sprite readable.
uniform vec3 grade_rgb = vec3(0.55, 0.42, 1.0);
uniform float grade_mix = 0.78;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.02) {
		COLOR = tex * COLOR;
	} else {
		float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		vec3 tinted = grade_rgb * (0.95 + lum * 0.85);
		vec3 mixed = mix(tex.rgb, tinted, grade_mix);
		COLOR = vec4(min(mixed, vec3(1.45)), tex.a) * COLOR;
	}
}
