// Plants, trees and props. Wind bends the sprite in whole-pixel steps (more at the top, none at the
// base), and snow settles on the top edges as a white cap inside the outline.
shader_type canvas_item;

uniform float wind = 0.2;        // 0 calm .. 1 gale, set by weather.gd
uniform float wind_time = 0.0;   // wind phase, advanced by weather.gd so speed changes never jump
uniform float wind_dir = 1.0;    // +1 blows to the right
uniform float snow = 0.0;        // 0 .. 1 snow cover
uniform float sway = 1.0;        // how much this kind of thing bends
uniform float stiff = 0.3;       // fraction of the height at the bottom that never moves
uniform float margin = 0.0;      // px the quad grows sideways so a bent top isn't clipped
uniform vec2 cell = vec2(0.0);   // size of one sprite in an atlas; 0 means the whole texture

varying float phase;
varying vec4 tint;

void vertex() {
	vec2 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	phase = origin.x * 0.043 + origin.y * 0.029;
	tint = COLOR;
	if (margin > 0.0) {
		float side = UV.x < 0.5 ? -1.0 : 1.0;
		VERTEX.x += side * margin;
		UV.x += side * margin * TEXTURE_PIXEL_SIZE.x;
	}
}

float bend_at(float row, float h) {
	float free_rows = h * (1.0 - stiff);
	float b = clamp((free_rows - row) / free_rows, 0.0, 1.0);
	float gust = sin(wind_time * 0.37 + phase * 0.5) * 0.5 + 0.5;
	float w = sin(wind_time + phase) * (0.45 + wind * 0.9) + wind_dir * wind * (1.0 + gust * 1.6);
	return round(b * b * w * sway * (1.0 + wind * 1.5));
}

void fragment() {
	vec2 tex_size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = floor(UV * tex_size);
	vec2 csize = cell.x > 0.0 ? cell : tex_size;
	vec2 org = cell.x > 0.0 ? floor((p + 0.001) / csize) * csize : vec2(0.0);
	float row = p.y - org.y;
	vec2 sp = vec2(p.x - bend_at(row, csize.y), p.y);
	vec4 c = vec4(0.0);
	if (sp.x >= org.x && sp.x < org.x + csize.x) {
		c = texture(TEXTURE, (sp + 0.5) * TEXTURE_PIXEL_SIZE);
	}
	if (snow > 0.02 && c.a > 0.5) {
		// how many pixels down from the sprite's top edge is this one?
		float depth = 0.0;
		for (int k = 1; k <= 3; k++) {
			vec2 q = vec2(p.x - bend_at(row - float(k), csize.y), p.y - float(k));
			bool outside = q.y < org.y || q.x < org.x || q.x >= org.x + csize.x;
			float a = outside ? 0.0 : texture(TEXTURE, (q + 0.5) * TEXTURE_PIXEL_SIZE).a;
			if (a < 0.5) { depth = float(k); break; }
		}
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		if (depth == 1.0 && snow > 0.15 && lum > 0.2) {
			c.rgb = vec3(0.93, 0.96, 1.0);
		} else if (depth == 2.0 && snow > 0.45 && lum > 0.2) {
			c.rgb = mod(p.x, 3.0) == 0.0 ? vec3(0.74, 0.82, 0.94) : vec3(0.93, 0.96, 1.0);
		} else if (depth == 1.0 && snow > 0.15) {
			c.rgb = mix(c.rgb, vec3(0.42, 0.48, 0.66), 0.5);
		}
	}
	COLOR = c * tint;
}
