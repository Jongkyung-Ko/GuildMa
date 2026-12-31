shader_type canvas_item;

// Title background: clouds drift behind the castle, and torchlight moves behind its windows.
// TEXTURE: the castle and the land. Alpha 0 is open sky.
// sky: clouds that repeat sideways. They cover the upper three quarters of the picture.
// lights: R = lit window or torch, G = glow around it, B = one number per light.
uniform sampler2D lights : filter_linear, repeat_disable;
uniform sampler2D sky : filter_linear, repeat_enable;
uniform float strength = 1.0;
uniform float cloud_speed = 2.0; // Units of the 1280x720 design per second.

const vec2 DESIGN = vec2(1280.0, 720.0);
const vec2 SKY_SIZE = vec2(1808.0, 540.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * DESIGN;
	// The flags blow to the right, so the clouds go there too. A small slow swell reshapes them.
	vec2 swell = vec2(noise(p * 0.012 + TIME * 0.03), noise(p * 0.012 + 40.0 - TIME * 0.025)) - 0.5;
	vec2 cloud = vec2(p.x - mod(TIME * cloud_speed, SKY_SIZE.x), p.y) + swell * vec2(9.0, 5.0);
	vec2 sky_uv = vec2(cloud.x / SKY_SIZE.x, clamp(cloud.y / SKY_SIZE.y, 0.002, 0.998));
	vec4 land = texture(TEXTURE, UV);
	vec3 base = mix(texture(sky, sky_uv).rgb, land.rgb, land.a);
	vec2 map = texture(lights, UV).rg;
	ivec2 size = textureSize(lights, 0);
	float id = floor(texelFetch(lights, clamp(ivec2(UV * vec2(size)), ivec2(0), size - 1), 0).b * 255.0 + 0.5);

	// Each fire breathes slowly, trembles, and now and then dips.
	float t = mod(TIME, 1000.0) + id * 3.7;
	float fire = 0.5 * noise(vec2(t * 0.42, id)) + 0.32 * noise(vec2(t * 1.0, id + 9.0)) + 0.18 * noise(vec2(t * 2.0, id + 21.0));
	fire = clamp((fire - 0.5) * 2.3 + 0.5, 0.0, 1.0);

	// Flames licking upward behind the glass move the light inside a window.
	float lick = noise(vec2(p.x * 0.16 + id, p.y * 0.11 + t * 0.75));
	float inner = mix(0.66, 1.42, fire * 0.62 + lick * 0.38);

	vec3 warm = mix(vec3(1.0, 0.42, 0.12), vec3(1.0, 0.66, 0.28), fire);
	// A low flame turns redder. Dimming only multiplies, so the hue never flips.
	vec3 low = mix(vec3(1.0, 0.8, 0.66), vec3(1.0), smoothstep(0.0, 0.5, fire));
	vec3 c = base * mix(vec3(1.0), inner * low, map.r * strength);
	c += warm * map.r * smoothstep(0.5, 1.0, fire * 0.6 + lick * 0.4) * 0.35 * strength;
	// Light thrown out on the stone around the window.
	c *= 1.0 - 0.22 * map.g * (1.0 - fire) * (1.0 - map.r) * strength;
	c += (base * 1.5 + 0.1) * warm * map.g * smoothstep(0.25, 1.0, fire) * 0.65 * strength;
	COLOR = vec4(c, 1.0);
}
