shader_type canvas_item;
render_mode unshaded;

// Redraws the town plate in warm light inside an ellipse. Alpha fades to nothing at the rim.
uniform vec2 center = vec2(640.0, 360.0);
uniform vec2 radius = vec2(120.0, 120.0);
uniform vec3 warm : source_color = vec3(1.0, 0.80, 0.42);
uniform float strength : hint_range(0.0, 1.0) = 0.0;

varying vec2 plate_pos;

void vertex() {
	plate_pos = VERTEX;
}

void fragment() {
	vec3 base = texture(TEXTURE, UV).rgb;
	float falloff = 1.0 - smoothstep(0.35, 1.0, length((plate_pos - center) / radius));
	// Brighten what is painted, then add a little light so dark villages still glow.
	vec3 lit = base * (vec3(1.0) + warm * 0.55) + warm * 0.10;
	COLOR = vec4(min(lit, vec3(1.0)), falloff * strength);
}
