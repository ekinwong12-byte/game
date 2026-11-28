shader_type spatial;
// Dining room floor in world space.
// mode: 0 wood planks (bistro), 1 marble checker (french), 2 terracotta tiles (italian),
//       3 tatami mats (japanese), 4 parquet blocks (old style)

uniform int mode = 0;
uniform vec4 wood_color : source_color = vec4(0.72, 0.5, 0.31, 1.0);
uniform float plank_width = 0.85;
uniform float plank_length = 3.2;

varying vec3 world_pos;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 planks(vec2 p, vec3 base, float w, float len) {
	float row = floor(p.y / w);
	float along = p.x + hash(row) * len;
	float board = floor(along / len);
	float h = hash(row * 7.31 + board * 3.17);
	vec3 col = base * (0.82 + 0.28 * h);
	float grain = sin(p.y * 46.0 + sin(along * 1.7 + h * 6.0) * 2.2 + h * 20.0);
	col *= 0.94 + 0.06 * grain;
	float sz = fract(p.y / w);
	float sx = fract(along / len);
	float seam = max(1.0 - smoothstep(0.0, 0.035, min(sz, 1.0 - sz)), 1.0 - smoothstep(0.0, 0.01, min(sx, 1.0 - sx)));
	return col * (1.0 - 0.4 * seam);
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 col;
	if (mode == 1) {
		vec2 c = floor(p / 1.0);
		float checker = mod(c.x + c.y, 2.0);
		vec3 a = vec3(0.95, 0.94, 0.92);
		vec3 b = vec3(0.16, 0.16, 0.18);
		col = mix(a, b, checker);
		float vein = smoothstep(0.96, 1.0, sin(p.x * 3.1 + sin(p.y * 2.3) * 2.0 + hash2(c) * 6.0));
		col = mix(col, checker > 0.5 ? vec3(0.35) : vec3(0.75), vein * 0.5);
		vec2 f = fract(p);
		col *= 1.0 - 0.25 * (step(f.x, 0.015) + step(f.y, 0.015));
	} else if (mode == 2) {
		vec2 c = floor(p / 0.7);
		vec2 f = fract(p / 0.7);
		col = vec3(0.78, 0.42, 0.26) * (0.8 + 0.3 * hash2(c));
		float grout = step(f.x, 0.05) + step(f.y, 0.05);
		col = mix(col, vec3(0.86, 0.8, 0.7), clamp(grout, 0.0, 1.0));
	} else if (mode == 3) {
		vec2 big = floor(p / 1.8);
		bool turned = mod(big.x + big.y, 2.0) > 0.5;
		vec2 q = turned ? p.yx : p;
		vec2 mat_cell = vec2(fract(q.x / 1.8), fract(q.y / 0.9));
		float border = step(mat_cell.y, 0.06) + step(1.0 - mat_cell.y, 0.06);
		float weave = 0.95 + 0.05 * sin(q.x * 90.0);
		col = vec3(0.78, 0.76, 0.5) * weave * (0.92 + 0.12 * hash2(floor(q / vec2(1.8, 0.9))));
		col = mix(col, vec3(0.18, 0.24, 0.16), clamp(border, 0.0, 1.0));
		col *= 1.0 - 0.3 * step(mat_cell.x, 0.012);
	} else if (mode == 4) {
		vec2 c = floor(p / 1.2);
		vec2 f = fract(p / 1.2);
		bool flip = mod(c.x + c.y, 2.0) > 0.5;
		float strip = floor((flip ? f.x : f.y) * 4.0);
		float along = flip ? f.y : f.x;
		float h = hash2(c * 4.0 + strip);
		col = vec3(0.55, 0.33, 0.17) * (0.8 + 0.35 * h);
		col *= 0.95 + 0.05 * sin(along * 60.0 + h * 9.0);
		float g = fract((flip ? f.x : f.y) * 4.0);
		col *= 1.0 - 0.35 * (step(g, 0.05) + step(f.x, 0.01) + step(f.y, 0.01));
	} else {
		col = planks(p, wood_color.rgb, plank_width, plank_length);
	}
	ALBEDO = col;
	ROUGHNESS = mode == 1 ? 0.35 : 0.75;
}
