// Part of fragment(): leaves the finished pixel, before any tint, in smooth_px.
// A 7x7 look around every pixel made battles run at half speed, so only pixels near an edge
// get it. Nine spread reads tell empty space and solid body apart first.
vec4 smooth_px = vec4(0.0);
{
	vec2 frame_size = sheet_cell.x < 1.0 ? 1.0 / TEXTURE_PIXEL_SIZE : sheet_cell;
	vec2 foot = abs(dFdx(frame_at)) + abs(dFdy(frame_at)); // Texels under one screen pixel.
	float cell = clamp(max(foot.x, foot.y) * 0.5, 0.6, 5.0);
	float most = 0.0;
	float least = 1.0;
	vec4 middle = vec4(0.0);
	for (int i = 0; i < 9; i++) {
		vec2 off = vec2(float(i % 3) - 1.0, float(i / 3) - 1.0) * 2.0 * cell;
		vec4 c = textureLod(TEXTURE, UV + off * TEXTURE_PIXEL_SIZE, 0.0);
		vec2 inside = step(vec2(0.0), frame_at + off) * step(frame_at + off, frame_size);
		c.a *= inside.x * inside.y;
		most = max(most, c.a);
		least = min(least, c.a);
		if (i == 4) {
			middle = c;
		}
	}
	if (most > 0.0 && least > 0.995) {
		// Solid body: only the light colour blend with the eight neighbours is left.
		vec3 colour = middle.rgb;
		float colour_sum = 1.0;
		for (int i = 0; i < 9; i++) {
			if (i != 4) {
				vec2 d = vec2(float(i % 3) - 1.0, float(i / 3) - 1.0);
				float cw = i % 2 == 1 ? 0.2397 : 0.0574; // exp(-distance squared / 0.7)
				colour += textureLod(TEXTURE, UV + d * cell * TEXTURE_PIXEL_SIZE, 0.0).rgb * cw;
				colour_sum += cw;
			}
		}
		smooth_px = vec4(colour / colour_sum, 1.0);
	} else if (most > 0.0) {
		vec4 tap[49];
		float peak = 0.0;
		for (int i = 0; i < 49; i++) {
			vec2 off = vec2(float(i % 7) - 3.0, float(i / 7) - 3.0) * cell;
			vec4 c = textureLod(TEXTURE, UV + off * TEXTURE_PIXEL_SIZE, 0.0);
			vec2 inside = step(vec2(0.0), frame_at + off) * step(frame_at + off, frame_size);
			c.a *= inside.x * inside.y;
			tap[i] = c;
		}
		float cover = 0.0;
		float cover_sum = 0.0;
		float rim = 0.0;
		vec3 colour = vec3(0.0);
		float colour_sum = 0.0;
		for (int i = 0; i < 49; i++) {
			int x = i % 7;
			int y = i / 7;
			vec2 d = vec2(float(x) - 3.0, float(y) - 3.0);
			float far = dot(d, d);
			float a = tap[i].a;
			float w = exp(-far / 2.4);
			cover += a * w;
			cover_sum += w;
			float cw = a * 0.00001;
			if (far < 5.5) {
				if (far < 2.5) {
					peak = max(peak, a);
				}
				// Glows and other see-through parts get no rim.
				rim = max(rim, smoothstep(0.7, 0.95, a) * (1.0 - smoothstep(RIM_CELLS - 0.6, RIM_CELLS + 0.6, sqrt(far))));
				// Pixels at the cut edge carry traces of the old background, so they count for little.
				float inner = min(min(tap[i - 1].a, tap[i + 1].a), min(tap[i - 7].a, tap[i + 7].a));
				cw += exp(-far / 0.7) * a * mix(0.06, 1.0, inner);
			}
			colour += tap[i].rgb * cw;
			colour_sum += cw;
		}
		colour /= max(colour_sum, 0.0000001);
		float body = peak * smoothstep(0.30, 0.60, cover / cover_sum / max(peak, 0.001));
		float edge = rim * rim_alpha * (1.0 - body);
		float alpha = body + edge;
		smooth_px = vec4((colour * body + colour * 0.18 * edge) / max(alpha, 0.001), alpha);
	}
}
