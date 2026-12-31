shader_type canvas_item;
render_mode unshaded;

// Redraws the town plate in warm light inside an ellipse. Alpha fades to nothing at the rim.
#include "res://shaders/town_life.gdshaderinc"

uniform vec2 center = vec2(640.0, 360.0);
uniform vec2 radius = vec2(120.0, 120.0);
uniform vec3 warm : source_color = vec3(1.0, 0.80, 0.42);
uniform float strength : hint_range(0.0, 1.0) = 0.0;

varying vec2 plate_pos;

void vertex() {
	plate_pos = VERTEX;
}

void fragment() {
	vec3 base = life_light(texture(TEXTURE, life_uv(UV, plate_pos)).rgb, UV, plate_pos);
	float falloff = 1.0 - smoothstep(0.35, 1.0, length((plate_pos - center) / radius));
	// Lift dark and middle tones most, so night villages glow and white paper keeps its detail.
	vec3 room = vec3(1.0) - base;
	vec3 lit = base + warm * room * (base * 0.95 + 0.14);
	COLOR = vec4(min(lit, vec3(1.0)), falloff * strength);
}
