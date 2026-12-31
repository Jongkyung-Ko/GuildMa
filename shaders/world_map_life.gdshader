shader_type canvas_item;

// The painted world maps come alive: rivers, waterfalls and lava flow, lakes glitter, fog drifts,
// snow or ash falls, vents smoke, painted lights breathe and fireflies, petals or embers float.
// The maps come from tools/world_map/. A world leaves out what it does not have.
// flow: RG = direction and speed of the current, B = where it flows.
// light: R = lava, G = lake, B = waterfall.
// air: R = snow or ash, G = fog, B = painted smoke.
// puff: R = shade, G = opacity of one billow of smoke.
// glow: painted lights. mote: color of what floats in the air.
uniform sampler2D flow : filter_linear, repeat_disable;
uniform sampler2D light : filter_linear, repeat_disable;
uniform sampler2D air : filter_linear, repeat_disable;
uniform sampler2D puff : filter_linear, repeat_disable;
uniform sampler2D glow : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D mote : filter_linear, repeat_disable, hint_default_black;
uniform vec3 flake_color = vec3(1.0);
// 0 = snow, 1 = ash: smaller, sparser, uneven and blown sideways.
uniform float ash = 0.0;
// Strength of the light bands on lakes.
uniform float lake_shine = 0.45;
uniform vec3 fog_color = vec3(0.8, 0.86, 0.92);
// Erupting crater. Far off the plate where there is none.
uniform vec2 crater = vec2(-1000.0);
// Where smoke rises: position, size, paleness (0 = dark smoke, 1 = pale).
uniform int vent_count = 0;
uniform vec4 vents[6];

const vec2 PLATE = vec2(1280.0, 720.0);
const int PUFFS = 16;
const float PUFF_LIFE = 13.0;

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i).x, hash2(i + vec2(1.0, 0.0)).x, f.x),
			mix(hash2(i + vec2(0.0, 1.0)).x, hash2(i + vec2(1.0, 1.0)).x, f.x), f.y);
}

float clouds(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 17.0) * 0.3 + noise(p * 4.3 + 41.0) * 0.15;
}

// The painting carried along the current. Two copies half a beat apart hide each other's jump back.
vec3 carried(sampler2D art, vec3 base, vec2 p, vec3 map, float beat, float reach, float drop, out float foam) {
	vec2 dir = map.rg * 2.0 - 1.0;
	float t = TIME * beat + noise(p * 0.02) * 2.0;
	vec3 sum = vec3(0.0);
	foam = 0.0;
	for (int i = 0; i < 2; i++) {
		float phase = fract(t + float(i) * 0.5);
		float share = 1.0 - abs(phase * 2.0 - 1.0);
		vec2 from = p - dir * reach * (phase - 0.5);
		// Never drag the shore into the stream.
		float inside = texture(flow, from / PLATE).b;
		sum += mix(base, textureLod(art, from / PLATE, 0.0).rgb, inside) * share;
		// Falling water draws long threads, the rest rounder patches.
		// Blend the results, not the scales: a changing scale breaks into specks at the edge.
		vec2 q = p - dir * 26.0 * phase;
		float seed = float(i) * 31.0;
		foam += mix(noise(q * 0.34 + seed), noise(q * vec2(0.55, 0.15) + seed), drop) * share;
	}
	return mix(base, sum, map.b);
}

// Flakes on a grid that slides down. Returns how much of a flake covers this point.
float flakes(vec2 p, float cell, float fall, float radius) {
	vec2 q = p + vec2(-fall * mix(0.28, 1.1, ash), -fall * mix(1.0, 0.7, ash)) * TIME;
	q.x += sin(TIME * 0.7 + p.y * 0.03) * 4.0;
	vec2 id = floor(q / cell);
	vec2 r = hash2(id);
	vec2 at = (id + 0.2 + r * 0.6) * cell;
	vec2 d = q - at;
	if (ash > 0.5) {
		float a = r.x * 6.28 + TIME * (r.y - 0.5) * 3.0;
		d = vec2(d.x * cos(a) - d.y * sin(a), (d.x * sin(a) + d.y * cos(a)) * 2.2);
		radius *= 0.55 + r.x * 0.4;
	}
	return smoothstep(radius, radius * 0.35, length(d)) * step(mix(0.25, 0.6, ash), r.y);
}

void fragment() {
	vec2 p = UV * PLATE;
	vec3 base = texture(TEXTURE, UV).rgb;
	vec3 stream = texture(flow, UV).rgb;
	vec3 lit = texture(light, UV).rgb;
	vec3 sky = texture(air, UV).rgb;
	vec3 c = base;

	if (stream.b > 0.01) {
		float foam;
		float hot = smoothstep(0.05, 0.8, lit.r);
		bool slow = lit.r > 0.05 || sky.b > 0.05;
		c = carried(TEXTURE, base, p, stream, slow ? 0.3 : 1.05, slow ? 30.0 : mix(26.0, 12.0, lit.b), slow ? 0.0 : lit.b, foam);
		if (hot > 0.0) {
			// Bright and dark crust pass by, and the glow breathes.
			float heat = 0.5 + 0.5 * sin(TIME * 1.3 + p.x * 0.03 + p.y * 0.05);
			c *= mix(1.0, 0.62 + foam * 0.85 + heat * 0.16, stream.b * hot);
			c += vec3(1.0, 0.62, 0.18) * smoothstep(0.6, 0.85, foam) * 0.45 * stream.b * hot;
		} else if (!slow) {
			float white = smoothstep(0.58, 0.82, foam) * mix(0.45, 0.6, lit.b);
			c = mix(c, vec3(0.93, 0.98, 1.0), white * stream.b);
			c *= mix(vec3(1.0), vec3(0.66, 0.84, 0.95), smoothstep(0.42, 0.2, foam) * stream.b);
		}
	}

	if (lit.g > 0.01) {
		// Sunlight on the lake: moving bands, then short sparks that open and close.
		vec2 wave = vec2(noise(p * 0.07 + TIME * 0.35), noise(p * 0.07 + 50.0 - TIME * 0.3)) - 0.5;
		c = mix(c, textureLod(TEXTURE, (p + wave * 3.0) / PLATE, 0.0).rgb, lit.g * texture(light, (p + wave * 3.0) / PLATE).g);
		float a = noise(vec2(p.x * 0.09 + TIME * 0.55, p.y * 0.26));
		float b = noise(vec2(p.x * 0.11 - TIME * 0.45, p.y * 0.3 + 20.0));
		c += vec3(0.75, 0.95, 0.9) * smoothstep(0.34, 0.55, a * b) * lake_shine * lit.g;
		vec2 id = floor(p / 9.0);
		vec2 r = hash2(id);
		vec2 d = abs(p - (id + 0.25 + r * 0.5) * 9.0);
		float blink = pow(max(0.0, sin(TIME * (0.9 + r.x) + r.y * 40.0)), 10.0);
		float star = max(smoothstep(4.2, 0.0, d.x + d.y * 5.0), smoothstep(3.6, 0.0, d.y + d.x * 5.0));
		star = max(star, smoothstep(1.7, 0.4, length(d)));
		c += vec3(1.0, 0.97, 0.82) * star * blink * lit.g;
	}

	for (int v = 0; v < vent_count; v++) {
		vec2 vent = vents[v].xy;
		float scale = vents[v].z;
		vec2 box = (p - vent) / scale;
		if (box.x < -60.0 || box.x > 175.0 || box.y < -150.0 || box.y > 45.0) {
			continue;
		}
		// Billows leave the vent one after another, grow, lean with the wind and thin out.
		float fire = 1.0 - smoothstep(2.0, 20.0, distance(vent, crater));
		// Black smoke hides more of the fire under it.
		fire *= 1.0 + min(vents[v].w, 0.0) * 0.9;
		for (int i = 0; i < PUFFS; i++) {
			float turn = TIME / PUFF_LIFE + float(i) * 0.618 + float(v) * 0.37;
			float age = fract(turn);
			vec2 r = hash2(vec2(float(i + v * 20), floor(turn)));
			vec2 at = vec2(age * 62.0 + age * age * 62.0 + (r.x - 0.5) * 26.0, -14.0 - age * 96.0 + age * age * 18.0 + (r.y - 0.5) * 16.0);
			float size = mix(12.0, 33.0, sqrt(age)) * (0.85 + r.x * 0.3);
			vec2 d = (box - at) / size;
			if (dot(d, d) < 1.0) {
				float a = r.y * 6.28 + TIME * (r.x - 0.5) * 0.25;
				vec2 cell = texture(puff, vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a)) * 0.5 + 0.5).rg;
				// Lit from above, warm underneath while it is still near the fire.
				float shade = cell.r * 0.6 + 0.22 - d.y * 0.2;
				vec3 tone = mix(mix(vec3(0.17, 0.14, 0.16), vec3(0.36, 0.33, 0.32), vents[v].w),
						mix(vec3(0.56, 0.52, 0.56), vec3(0.8, 0.77, 0.75), vents[v].w), shade) * (0.85 + age * 0.35);
				// Black smoke has no tint of its own.
				tone = mix(tone, vec3(dot(tone, vec3(0.34, 0.33, 0.33))), clamp(-vents[v].w * 1.6, 0.0, 1.0));
				tone += vec3(0.62, 0.2, 0.04) * (1.0 - smoothstep(0.0, 0.32, age)) * (0.35 + 0.65 * smoothstep(-0.3, 0.8, d.y)) * fire;
				c = mix(c, tone, cell.g * smoothstep(0.0, 0.1, age) * (1.0 - smoothstep(0.35, 1.0, age)) * 0.85);
			}
		}
	}
	// The crater flares now and then, and sparks jump out of it.
	float near = length((p - crater) * vec2(0.75, 1.0));
	if (near < 85.0) {
		float flare = 0.4 + 0.6 * noise(vec2(TIME * 1.6, 3.0));
		c += vec3(1.0, 0.36, 0.08) * smoothstep(46.0, 0.0, near) * flare * 0.34;
		for (int i = 0; i < 9; i++) {
			float turn = TIME * 0.42 + float(i) * 0.618;
			float age = fract(turn);
			vec2 r = hash2(vec2(float(i) + 40.0, floor(turn)));
			vec2 at = crater + vec2((r.x - 0.5) * 24.0 + (r.x - 0.4) * 46.0 * age, -8.0 - (40.0 + r.y * 34.0) * age + 26.0 * age * age);
			c += vec3(1.0, 0.62, 0.2) * smoothstep(1.8, 0.4, length(p - at)) * (1.0 - age);
		}
	}

	float lamp = texture(glow, UV).r;
	if (lamp > 0.01) {
		// Neighbouring lights breathe out of step.
		float phase = noise(p * 0.035) * 12.0;
		float breath = sin(TIME * 1.5 + phase) * 0.65 + sin(TIME * 3.7 + phase * 2.3) * 0.35;
		c += (base * 0.8 + 0.06 * normalize(base + 0.01)) * lamp * breath * 0.6;
	}

	vec3 tint = texture(mote, UV).rgb;
	float air_light = max(tint.r, max(tint.g, tint.b));
	if (air_light > 0.02) {
		// Pink zones shed petals. Everywhere else small lights rise and blink.
		float petal = step(tint.g, tint.b) * step(0.9, tint.r / air_light);
		vec2 q = p + mix(vec2(-3.0, 8.0), vec2(-9.0, -11.0), petal) * TIME;
		q += vec2(sin(TIME * 0.9 + p.y * 0.05), cos(TIME * 0.7 + p.x * 0.05)) * 4.0;
		vec2 id = floor(q / 21.0);
		vec2 r = hash2(id + 7.0);
		vec2 d = q - (id + 0.25 + r * 0.5) * 21.0;
		if (petal > 0.5) {
			float a = TIME * (0.6 + r.x) + r.y * 6.28;
			d = vec2(d.x * cos(a) - d.y * sin(a), (d.x * sin(a) + d.y * cos(a)) * 1.8);
			c = mix(c, vec3(1.0, 0.78, 0.9), smoothstep(2.5, 1.3, length(d)) * smoothstep(0.1, 0.5, air_light));
		} else {
			float blink = smoothstep(-0.2, 0.9, sin(TIME * (0.8 + r.x * 0.9) + r.y * 40.0));
			float dist = length(d);
			float light_spot = (smoothstep(1.9, 0.5, dist) + smoothstep(7.0, 0.0, dist) * 0.3) * step(0.35, hash2(id + 91.0).x);
			c += (tint + 0.15 * air_light) * light_spot * blink;
		}
	}

	if (sky.g > 0.01) {
		float bank = clouds(vec2(p.x * 0.012 - TIME * 0.11, p.y * 0.028 + sin(TIME * 0.12) * 0.3));
		float wisp = clouds(vec2(p.x * 0.026 - TIME * 0.19, p.y * 0.05 + 9.0));
		float fog = smoothstep(0.34, 0.72, bank) * 0.72 + smoothstep(0.42, 0.75, wisp) * 0.35;
		c = mix(c, fog_color, clamp(fog, 0.0, 0.85) * sky.g);
	}

	if (sky.r > 0.01) {
		float snow = flakes(p, 15.0, 17.0, 1.6) * 0.85 + flakes(p + 71.0, 22.0, 27.0, 2.4)
			+ flakes(p + 133.0, 38.0, 40.0, 3.5);
		// Dark rims keep white flakes visible over white slopes.
		float rim = flakes(p, 15.0, 17.0, 2.7) + flakes(p + 71.0, 22.0, 27.0, 3.7) + flakes(p + 133.0, 38.0, 40.0, 5.0);
		c *= 1.0 - 0.2 * min(rim, 1.0) * sky.r;
		c = mix(c, flake_color, min(snow, 1.0) * sky.r);
	}
	COLOR = vec4(c, 1.0);
}
