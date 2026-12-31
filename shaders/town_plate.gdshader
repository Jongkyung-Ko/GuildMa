shader_type canvas_item;
render_mode unshaded;

// The village painting with trees in the wind, moving water and living light.
#include "res://shaders/town_life.gdshaderinc"

varying vec2 plate_pos;

void vertex() {
	plate_pos = VERTEX;
}

void fragment() {
	COLOR = vec4(life_light(texture(TEXTURE, life_uv(UV, plate_pos)).rgb, UV, plate_pos), 1.0);
}
