shader_type spatial;
// Build-mode floor grid: thin half-metre lines, stronger every 2 m, and the footprint of the
// item being placed tinted green or red.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float cell = 0.5;
uniform vec4 line_color : source_color = vec4(1.0, 0.97, 0.88, 0.22);
uniform vec4 major_color : source_color = vec4(1.0, 0.92, 0.7, 0.34);
uniform vec2 fp_min = vec2(0.0);
uniform vec2 fp_max = vec2(0.0);
uniform vec4 fp_color : source_color = vec4(0.3, 0.95, 0.45, 0.28);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grid(vec2 p) {
	vec2 g = abs(fract(p - 0.5) - 0.5) / max(fwidth(p), vec2(1e-4));
	return 1.0 - min(min(g.x, g.y), 1.0);
}

void fragment() {
	vec2 p = wp.xz / cell;
	float minor = grid(p);
	float major = grid(p / 4.0);
	vec4 c = vec4(line_color.rgb, line_color.a * minor);
	c = mix(c, vec4(major_color.rgb, major_color.a), major);
	bool inside = wp.x > fp_min.x && wp.x < fp_max.x && wp.z > fp_min.y && wp.z < fp_max.y;
	if (inside) {
		c.rgb = mix(fp_color.rgb, c.rgb, c.a * 0.5);
		c.a = max(c.a, fp_color.a);
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
