shader_type canvas_item;

// Quiet breathing for a standing sprite: feet stay put, chest widens a touch,
// head follows a moment later. Units are source pixels, measured from the feet.
uniform vec2 foot = vec2(0.0);
uniform float body = 90.0;
uniform float rise = 0.0;
uniform float period = 3.0;
uniform float phase = 0.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

vec2 rest_px(vec2 px) {
	float up = clamp((foot.y - px.y) / body, 0.0, 1.2);
	float t = TIME / period + phase - 0.06 * min(up, 1.0);
	float breath = 0.5 - 0.5 * cos(TAU * t);
	float dx = px.x - foot.x;
	float chest = exp(-pow((up - 0.42) / 0.15, 2.0)) * 0.35 * rise * breath;
	px.y += rise * smoothstep(0.12, 0.55, up) * breath;
	px.x -= clamp(dx / 22.0, -1.0, 1.0) * chest;
	return px;
}

void fragment() {
	// The art is drawn smaller than its source, so average a few taps or it shimmers.
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	vec2 step_x = dFdx(px) / 3.0;
	vec2 step_y = dFdy(px) / 3.0;
	vec4 sum = vec4(0.0);
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			vec4 c = texture(TEXTURE, rest_px(px + step_x * float(i) + step_y * float(j)) * TEXTURE_PIXEL_SIZE);
			sum += vec4(c.rgb * c.a, c.a);
		}
	}
	// COLOR already holds the unmoved texel here, so start from the vertex tint.
	COLOR = tint * vec4(sum.rgb / max(sum.a, 0.0001), sum.a / 9.0);
}
