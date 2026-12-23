// The ground tiles. Rain darkens them; snow builds up in patches, then covers everything but the water.
shader_type canvas_item;

uniform float wet = 0.0;
uniform float snow = 0.0;

varying vec2 world_px;

void vertex() {
	world_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0)), y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void fragment() {
	vec3 col = COLOR.rgb;
	bool water = col.b > col.r + 0.25 && col.b > col.g + 0.05;
	col = mix(col, col * vec3(0.74, 0.78, 0.88), wet * (water ? 0.25 : 1.0));
	if (!water && snow > 0.01) {
		vec2 p = floor(world_px);
		float n = noise(p / 11.0) * 0.6 + noise(p / 4.0) * 0.25 + bayer(p) * 0.15;
		// paths and soil (warm colours) keep a patchy, trodden look so you can still see where they go
		bool warm = COLOR.r > COLOR.g + 0.06;
		float lum = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
		if (warm) {
			// trodden snow: blue-grey, with a little dirt showing through where it's thin
			if (n < snow * 1.25 - 0.08) {
				col = lum < 0.3 ? vec3(0.62, 0.66, 0.80) : (n > snow * 1.1 - 0.12 ? vec3(0.74, 0.77, 0.88) : vec3(0.80, 0.84, 0.94));
			}
		} else if (n < snow * 1.3 - 0.05) {
			col = lum < 0.2 ? vec3(0.60, 0.68, 0.84) : (lum < 0.42 ? vec3(0.84, 0.89, 0.97) : vec3(0.95, 0.97, 1.0));
		}
	}
	COLOR.rgb = col;
}
