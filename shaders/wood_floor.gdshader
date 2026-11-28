shader_type spatial;
// Dining room floor. mode 0: procedural wood planks (bistro). Other modes show the asset
// pack's floor texture for the style, tiled in world space, with a little tonal variation.

uniform int mode = 0;
uniform sampler2D style_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tile_m = 4.0;
uniform float glossy = 0.0;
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

vec3 planks(vec2 p) {
	float row = floor(p.y / plank_width);
	float along = p.x + hash(row) * plank_length;
	float board = floor(along / plank_length);
	float h = hash(row * 7.31 + board * 3.17);
	vec3 col = wood_color.rgb * (0.82 + 0.28 * h);
	float grain = sin(p.y * 46.0 + sin(along * 1.7 + h * 6.0) * 2.2 + h * 20.0);
	col *= 0.94 + 0.06 * grain;
	float sz = fract(p.y / plank_width);
	float sx = fract(along / plank_length);
	float seam = max(1.0 - smoothstep(0.0, 0.035, min(sz, 1.0 - sz)), 1.0 - smoothstep(0.0, 0.01, min(sx, 1.0 - sx)));
	return col * (1.0 - 0.4 * seam);
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 col;
	if (mode == 0) {
		col = planks(p);
	} else {
		col = texture(style_tex, p / tile_m).rgb;
		float var = hash(floor(p.x * 2.0) * 13.1 + floor(p.y * 2.0) * 7.7);
		col *= 0.94 + 0.1 * var;
	}
	ALBEDO = col;
	ROUGHNESS = mix(0.75, 0.3, glossy);
}
