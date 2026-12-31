// Shared by the town plate and the hover glow, so both always show the same moving picture.
// life: R = sway in the wind, G = water, B = light that flickers.
uniform sampler2D life : filter_linear, repeat_disable;
uniform vec2 pool_center = vec2(652.0, 434.0);
uniform float wind = 1.0;
uniform float shine = 0.35;

// Where to read the painting so that crowns and cloth move in the wind.
vec2 life_uv(vec2 uv, vec2 pos) {
	float sway = texture(life, uv).r;
	// A slow gust travels across the town. Leaves add a small quick tremble.
	float gust = 0.65 + 0.35 * sin(TIME * 0.37 - pos.x * 0.004);
	float bend = sin(TIME * 1.25 - pos.x * 0.013 + pos.y * 0.006) * 4.0 + sin(TIME * 2.6 + pos.x * 0.03) * 1.1;
	float leaf = sin(TIME * 4.3 + pos.x * 0.21 + pos.y * 0.17) * 0.55;
	vec2 push = vec2(bend * gust + leaf, leaf * 0.5) * sway * wind;
	return uv + push / vec2(1280.0, 720.0);
}

vec3 life_light(vec3 color, vec2 uv, vec2 pos) {
	vec3 map = texture(life, uv).rgb;
	// Rings run outward over the basin.
	float ripple = sin(length((pos - pool_center) * vec2(1.0, 3.0)) * 0.55 - TIME * 4.0)
		+ sin(pos.x * 0.33 + pos.y * 0.9 + TIME * 2.1);
	color += color * map.g * ripple * 0.16;
	// Neighbouring lights breathe out of step.
	float phase = pos.x * 0.021 + pos.y * 0.034;
	float pulse = sin(TIME * 1.7 + phase) * 0.6 + sin(TIME * 4.1 + phase * 2.7) * 0.4;
	color += color * map.b * pulse * shine;
	return color;
}
