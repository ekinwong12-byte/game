shader_type spatial;
// Restyles the KayKit restaurant walls with the asset pack's wall textures. The original
// texture has a teal lower half and a cream upper half; those areas show the style texture
// (tiled in world space so it lines up across wall pieces), trims and frames are kept.
// mode 0 = original bistro look.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D style_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform int mode = 0;
uniform float tile_m = 2.0;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 outc = c;
	if (mode != 0) {
		float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
		bool lower = c.g > c.r * 1.15 && c.b > c.r;
		bool upper = !lower && c.r > c.b + 0.03 && l > 0.45;
		if (lower || upper) {
			vec2 uv = vec2(wp.x + wp.z, -wp.y) / tile_m;
			vec3 t = texture(style_tex, uv).rgb;
			// keep a little of the original shading; darken the lower band like a wainscot
			outc = t * (lower ? 0.78 : 1.0) * clamp(0.75 + l * 0.35, 0.8, 1.05);
		}
	}
	ALBEDO = outc;
	ROUGHNESS = 0.85;
}
