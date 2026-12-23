// One rectangle over the whole map: drifting cloud shadows, slow sunbeams and rolling fog banks,
// all worked out per game pixel and dithered so they stay in the pixel-art style.
shader_type canvas_item;

uniform vec2 size = vec2(640.0, 384.0);
uniform float clouds = 0.2;    // 0 .. 1 cover
uniform float sun = 1.0;       // sunbeam strength
uniform float fog = 0.0;       // 0 .. 1
uniform vec2 cloud_shift = vec2(0.0);
uniform vec2 fog_shift = vec2(0.0);
uniform float t = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) { v += noise(p) * a; p = p * 2.03 + 17.0; a *= 0.5; }
	return v;
}
float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0)), y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void fragment() {
	vec2 p = floor(UV * size);
	float d = bayer(p);
	vec4 o = vec4(0.0);

	// cloud shadows
	float n = fbm((p + cloud_shift) / 110.0);
	float edge = 0.78 - clouds * 0.5;
	float shade = smoothstep(edge, edge + 0.018, n);  // a narrow dithered rim, solid inside
	if (shade > d) o = vec4(0.05, 0.07, 0.20, 0.16);

	// sunbeams: wide soft diagonal bands that come and go
	float u = p.x + p.y * 0.55;
	float beam = sin(u / 19.0 + t * 0.21) * 0.5 + 0.5;
	beam *= smoothstep(0.35, 0.85, sin(u / 83.0 - t * 0.05) * 0.5 + 0.5);
	beam = smoothstep(0.55, 0.95, beam) * sun * (1.0 - shade);
	if (beam * 0.75 > d) o = vec4(1.0, 0.94, 0.70, 0.09);

	// fog banks, three dithered levels
	if (fog > 0.01) {
		float f = fbm((p + fog_shift) / 72.0) * 0.65 + fbm((p - fog_shift * 0.6) / 29.0) * 0.35;
		float amt = clamp((f - 1.0 + fog * 0.57) * 4.0, 0.0, 1.0);
		float level = floor(amt * 3.0 + d) / 3.0;
		float veil = 0.08 * fog;
		vec4 fc = vec4(0.88, 0.91, 0.95, veil + level * 0.6);
		o = vec4(mix(o.rgb, fc.rgb, fc.a / max(fc.a + o.a * (1.0 - fc.a), 0.001)), fc.a + o.a * (1.0 - fc.a));
	}
	COLOR = o;
}
