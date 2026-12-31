shader_type canvas_item;
render_mode unshaded;

// Water arcs from the fountain statue into the basin, with a splash where each one lands.
uniform vec3 water : source_color = vec3(0.78, 0.93, 1.0);
uniform float strength = 0.9;

const int JETS = 6;

varying vec2 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	float light = 0.0;
	for (int i = 0; i < JETS; i++) {
		// Landing spots spread over the front half of the basin. Origin of the quad: basin center at (70, 62).
		float side = (float(i) - 2.5) / 2.5;
		float seed = float(i) * 1.7;
		vec2 from = vec2(70.0 + side * 15.0, 47.0 + (1.0 - side * side) * 4.0);
		vec2 to = vec2(70.0 + side * 40.0, 62.0 + sqrt(1.0 - side * side * 0.72) * 9.5);
		float rise = 22.0 + sin(TIME * 0.9 + seed) * 1.5;
		// Middle jets fall almost straight toward the viewer, so they are measured by height as well.
		float span = to.x - from.x;
		float best = 9.0;
		float along = 0.0;
		for (int k = 0; k <= 14; k++) {
			float t = float(k) / 14.0;
			vec2 a = vec2(from.x + span * t, mix(from.y, to.y, t) - 4.0 * rise * t * (1.0 - t));
			float t2 = min(t + 1.0 / 14.0, 1.0);
			vec2 b = vec2(from.x + span * t2, mix(from.y, to.y, t2) - 4.0 * rise * t2 * (1.0 - t2));
			vec2 ab = b - a;
			float h = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
			float d = length(p - a - ab * h);
			if (d < best) {
				best = d;
				along = t + h / 14.0;
			}
		}
		float beads = 0.62 + 0.38 * sin(along * 24.0 - TIME * 9.0 + seed);
		float width = mix(0.95, 1.9, along);
		light = max(light, (1.0 - smoothstep(width * 0.35, width, best)) * mix(1.0, beads, 0.35 + along * 0.65));
		// Two rings per landing spot.
		for (int r = 0; r < 2; r++) {
			float age = fract(TIME * 0.9 + seed * 0.37 + float(r) * 0.5);
			float ring = abs(length((p - to) * vec2(1.0, 2.6)) - age * 9.0);
			light = max(light, (1.0 - smoothstep(0.3, 1.3, ring)) * (1.0 - age) * 0.7);
		}
	}
	COLOR = vec4(water, light * strength);
}
