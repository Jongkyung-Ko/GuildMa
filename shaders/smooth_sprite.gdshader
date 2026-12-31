shader_type canvas_item;

#include "res://shaders/smooth_sprite.gdshaderinc"

void fragment() {
	#include "res://shaders/smooth_sprite_fragment.gdshaderinc"
	COLOR = smooth_px * tint;
}
