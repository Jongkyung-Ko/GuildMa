// Battle sprites are cut out with hard edges and drawn at about 40-60% of their size.
// These two files shrink them evenly, round the stair steps, drop the leftover specks of the
// old background and add a dark rim about one screen pixel wide.
// Include this one at the top, and smooth_sprite_fragment.gdshaderinc inside fragment().
// The sprite needs a linear texture filter and no offset.

const float RIM_ROOM = 6.0; // Texels added around the frame, so the rim is not cut off.
const float RIM_CELLS = 1.8;
uniform float rim_alpha = 0.85;
// Frame size in texels when the frames are cut from one sheet; zero when each is its own picture.
// Frames cut from a sheet must not use flip_h.
uniform vec2 sheet_cell = vec2(0.0);

varying vec4 tint;
varying vec2 frame_at; // Texel within the frame.

// Corners lie at zero and the frame size, or at minus and plus half of it when centred.
vec2 corner_side(vec2 vertex) {
	return vec2(vertex.x > 0.25 ? 1.0 : -1.0, vertex.y > 0.25 ? 1.0 : -1.0);
}

void vertex() {
	tint = COLOR;
	bool whole = sheet_cell.x < 1.0;
	vec2 side = corner_side(VERTEX);
	vec2 uv_side = whole ? sign(UV - 0.5) : side;
	frame_at = (whole ? UV / TEXTURE_PIXEL_SIZE : VERTEX) + uv_side * RIM_ROOM;
	VERTEX += side * RIM_ROOM;
	UV += uv_side * RIM_ROOM * TEXTURE_PIXEL_SIZE;
}
