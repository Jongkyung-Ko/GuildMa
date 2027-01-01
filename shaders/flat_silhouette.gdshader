shader_type canvas_item;

// The shape of the picture in one flat colour. Draws the aura around a fighter.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = vec4(tint.rgb, tint.a * smoothstep(0.15, 0.6, texture(TEXTURE, UV).a));
}
