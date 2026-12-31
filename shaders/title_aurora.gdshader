shader_type canvas_item;

// Title logo. A band of light crosses the letters from left to right and leaves an aurora
// behind it, which then keeps waving. title_screen.gd animates sweep.

uniform float sweep = 2.0;          // Position of the light: 0 = left edge, 1 = right edge.
uniform vec2 text_size = vec2(290.0, 60.0);

const vec3 MINT = vec3(0.45, 1.0, 0.78);
const vec3 SKY = vec3(0.45, 0.82, 1.0);
const vec3 VIOLET = vec3(0.78, 0.62, 1.0);
const vec3 ROSE = vec3(1.0, 0.68, 0.86);
const vec3 GOLD = vec3(1.0, 0.88, 0.45); // Keeps rose to mint from turning grey.

varying vec2 pos;
varying vec3 tint;

void vertex() {
	pos = VERTEX / text_size;
	tint = COLOR.rgb;
}

// Loops through the five colours, one per unit.
vec3 aurora(float p) {
	p = mod(p, 5.0);
	vec3 c = mix(MINT, SKY, smoothstep(0.0, 1.0, p));
	c = mix(c, VIOLET, smoothstep(1.0, 2.0, p));
	c = mix(c, ROSE, smoothstep(2.0, 3.0, p));
	c = mix(c, GOLD, smoothstep(3.0, 4.0, p));
	return mix(c, MINT, smoothstep(4.0, 5.0, p));
}

void fragment() {
	// The shadow is drawn with the same material. It is dark, so it keeps its colour.
	float lit = step(0.5, max(tint.r, tint.g));

	float wave = 0.22 * sin(pos.x * 7.0 - TIME * 1.1) + 0.12 * sin(pos.x * 13.0 + TIME * 0.7);
	vec3 veil = aurora(pos.x * 1.7 + (pos.y + wave) * 0.9 - TIME * 0.28);
	float ridge = 0.5 + 0.5 * sin((pos.y + wave) * 6.0 + pos.x * 5.0 - TIME * 1.3);
	veil = mix(veil * 0.88, mix(veil, vec3(1.0), 0.45), ridge * ridge);

	// The light leans like a reflection on metal.
	float behind = sweep - (pos.x + (0.5 - pos.y) * 0.12);
	float reached = smoothstep(0.0, 0.22, behind);
	float glint = exp(-pow(behind / 0.07, 2.0));

	vec3 c = mix(tint * 0.72, veil, reached);
	c = mix(c, vec3(1.0), glint * 0.9);
	COLOR.rgb = mix(COLOR.rgb, c, lit);
}
