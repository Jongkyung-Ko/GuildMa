shader_type canvas_item;

// Mix sprite colors toward pure white, then overbright for the flash.
uniform float bleach : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 whitened = mix(tex.rgb, vec3(1.0), bleach);
	whitened = mix(whitened, vec3(1.0), flash * 0.85);
	whitened *= 1.0 + flash * 1.6;
	COLOR = vec4(whitened, tex.a) * COLOR;
}
