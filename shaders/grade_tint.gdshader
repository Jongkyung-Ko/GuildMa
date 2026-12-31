shader_type canvas_item;

// Shift a monster toward a grade color while keeping the sprite readable.
uniform vec3 grade_rgb = vec3(0.55, 0.42, 1.0);
uniform float grade_mix = 0.78;

#include "res://shaders/smooth_sprite.gdshaderinc"

void fragment() {
	#include "res://shaders/smooth_sprite_fragment.gdshaderinc"
	vec4 tex = smooth_px;
	// The strength was tuned while the picture was multiplied in twice; keep that look.
	vec4 base = vec4(tex.rgb, 1.0) * tint;
	if (tex.a < 0.02) {
		COLOR = tex * tint;
	} else {
		float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		vec3 tinted = grade_rgb * (0.95 + lum * 0.85);
		vec3 mixed = mix(tex.rgb, tinted, grade_mix);
		COLOR = vec4(min(mixed, vec3(1.45)), tex.a) * base;
	}
}
