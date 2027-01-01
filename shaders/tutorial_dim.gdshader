shader_type canvas_item;

// One dark sheet over the screen with a clear hole, so there are no seams between parts.
uniform vec4 hole; // left, top, right, bottom in the sheet's own units
varying vec2 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	if (spot.x > hole.x && spot.x < hole.z && spot.y > hole.y && spot.y < hole.w) {
		COLOR.a = 0.0;
	}
}
