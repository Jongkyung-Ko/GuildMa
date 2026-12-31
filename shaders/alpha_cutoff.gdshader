shader_type canvas_item;

// Drops the faint checker pattern baked into the building sprites' empty area.
uniform float cutoff = 0.5;

void fragment() {
	COLOR.a *= step(cutoff, texture(TEXTURE, UV).a);
}
