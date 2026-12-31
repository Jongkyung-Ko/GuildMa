shader_type canvas_item;

// Rainbow shimmer while a party combat buff is active.
// Keep the original body readable; the hue rides on top as a sparkle.
uniform float sparkle_time = 0.0;

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(0.0, 0.6666667, 0.3333333)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

#include "res://shaders/smooth_sprite.gdshaderinc"

void fragment() {
	#include "res://shaders/smooth_sprite_fragment.gdshaderinc"
	vec4 tex = smooth_px;
	// The strength was tuned while the picture was multiplied in twice; keep that look.
	vec4 base = vec4(tex.rgb, 1.0) * tint;
	if (tex.a < 0.02) {
		COLOR = tex * tint;
	} else {
		float wave = sin(UV.x * 16.0 + UV.y * 11.0 + sparkle_time * 8.0);
		float spark = smoothstep(0.55, 1.0, wave);
		float hue = fract(sparkle_time * 0.38 + UV.y * 0.7 + UV.x * 0.3);
		vec3 rainbow = hsv2rgb(vec3(hue, 0.75, 1.0));
		vec3 lit = tex.rgb + rainbow * (0.22 + spark * 0.55);
		lit = min(lit, vec3(1.35));
		COLOR = vec4(lit, tex.a) * base;
	}
}
