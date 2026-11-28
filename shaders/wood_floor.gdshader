shader_type spatial;
// Procedural wooden planks in world space: staggered boards, per-board tint, grain and seams.

uniform vec4 wood_color : source_color = vec4(0.72, 0.5, 0.31, 1.0);
uniform float plank_width = 0.85;
uniform float plank_length = 3.2;

varying vec3 world_pos;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float row = floor(world_pos.z / plank_width);
	float along = world_pos.x + hash(row) * plank_length;
	float board = floor(along / plank_length);
	float h = hash(row * 7.31 + board * 3.17);
	vec3 col = wood_color.rgb * (0.82 + 0.28 * h);
	// soft grain lines that wobble along the board
	float grain = sin(world_pos.z * 46.0 + sin(along * 1.7 + h * 6.0) * 2.2 + h * 20.0);
	col *= 0.94 + 0.06 * grain;
	// darker seams between boards
	float sz = fract(world_pos.z / plank_width);
	float sx = fract(along / plank_length);
	float seam = max(1.0 - smoothstep(0.0, 0.035, min(sz, 1.0 - sz)),
			1.0 - smoothstep(0.0, 0.01, min(sx, 1.0 - sx)));
	col *= 1.0 - 0.4 * seam;
	ALBEDO = col;
	ROUGHNESS = 0.75;
}
