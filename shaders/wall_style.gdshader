shader_type spatial;
// Restyles the KayKit restaurant walls. The original texture has a teal lower half and a
// cream upper half; those two areas get a pattern for the chosen style, trims are kept.
// mode: 0 bistro (original), 1 french panels, 2 italian brick, 3 japanese shoji, 4 old-style damask

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform int mode = 0;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 outc = c;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	bool lower = c.g > c.r * 1.15 && c.b > c.r;          // teal band
	bool upper = !lower && c.r > c.b + 0.03 && l > 0.45; // cream band
	float h = wp.x + wp.z;   // walls are axis-aligned: one of these runs along the wall
	float y = wp.y;
	if (mode == 1 && (lower || upper)) {
		vec3 base = lower ? vec3(0.93, 0.9, 0.84) : vec3(0.95, 0.82, 0.82);
		vec2 p = vec2(fract(h / 1.3), fract(y / (lower ? 1.6 : 2.0)));
		float edge = min(min(p.x, 1.0 - p.x), min(p.y, 1.0 - p.y));
		float molding = smoothstep(0.08, 0.1, edge) - smoothstep(0.11, 0.13, edge);
		outc = mix(base, vec3(0.85, 0.7, 0.35), molding * 0.8);
	} else if (mode == 2 && (lower || upper)) {
		float row = floor(y / 0.22);
		float bx = (h + mod(row, 2.0) * 0.25) / 0.5;
		vec2 cell = vec2(floor(bx), row);
		vec2 f = vec2(fract(bx), fract(y / 0.22));
		float mortar = step(f.x, 0.06) + step(f.y, 0.1);
		vec3 brick = vec3(0.68, 0.33, 0.22) * (0.82 + 0.3 * hash(cell));
		outc = mix(brick, vec3(0.85, 0.8, 0.72), clamp(mortar, 0.0, 1.0));
	} else if (mode == 3 && (lower || upper)) {
		if (lower) {
			float plank = fract(h / 0.3);
			outc = vec3(0.29, 0.18, 0.11) * (0.85 + 0.25 * hash(vec2(floor(h / 0.3), 1.0))) * (1.0 - 0.35 * step(plank, 0.05));
		} else {
			vec2 g = vec2(fract(h / 0.45), fract(y / 0.6));
			float grid = step(g.x, 0.07) + step(g.y, 0.06);
			outc = mix(vec3(0.97, 0.94, 0.86), vec3(0.24, 0.15, 0.09), clamp(grid, 0.0, 1.0));
		}
	} else if (mode == 4 && (lower || upper)) {
		if (lower) {
			vec2 p = vec2(fract(h / 1.0), fract(y / 1.4));
			float edge = min(min(p.x, 1.0 - p.x), min(p.y, 1.0 - p.y));
			outc = vec3(0.23, 0.14, 0.09) * (1.0 + 0.25 * smoothstep(0.08, 0.1, edge));
		} else {
			vec2 q = vec2(h / 0.5, y / 0.5);
			float d = abs(fract(q.x + q.y) - 0.5) + abs(fract(q.x - q.y) - 0.5);
			float motif = smoothstep(0.45, 0.4, d) * 0.6 + smoothstep(0.12, 0.08, length(fract(q) - 0.5)) * 0.4;
			outc = mix(vec3(0.42, 0.11, 0.2), vec3(0.85, 0.66, 0.3), motif);
		}
	}
	ALBEDO = outc;
	ROUGHNESS = 0.85;
}
