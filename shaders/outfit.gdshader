shader_type spatial;
// Recolors a KayKit character's palette texture: skin and eyes are kept (or retinted),
// clothing is repainted with an outfit colour while keeping the baked shading.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform bool recolor_skin = false;
uniform vec4 skin_color : source_color = vec4(0.94, 0.74, 0.6, 1.0);
uniform bool recolor_clothes = false;
uniform vec4 primary : source_color = vec4(1.0);
uniform vec4 secondary : source_color = vec4(0.15, 0.15, 0.15, 1.0);
uniform bool recolor_hair = false;
uniform vec4 hair_color : source_color = vec4(0.3, 0.18, 0.1, 1.0);
uniform float dark_split = 0.06;

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	// the top-left swatch of every KayKit palette is the skin colour
	vec3 sref = texture(albedo_tex, vec2(0.0625, 0.04)).rgb;
	float l = luma(c);
	float ls = luma(sref);
	vec3 cn = c / max(l, 1e-4);
	vec3 sn = sref / max(ls, 1e-4);
	// skin lives in the first column of the palette; this keeps light-brown hair from matching
	bool is_skin = UV.x < 0.125 && distance(cn, sn) < 0.16 && l > ls * 0.45 && l < ls * 1.6;
	vec3 outc = c;
	if (is_skin) {
		if (recolor_skin) {
			outc = skin_color.rgb * clamp(l / ls, 0.65, 1.0);
		}
	} else if (recolor_clothes) {
		float shade = clamp(0.75 + l * 1.2, 0.72, 1.12);
		outc = (l < dark_split ? secondary.rgb : primary.rgb) * shade;
	} else if (recolor_hair && l > 0.015) {
		outc = hair_color.rgb * clamp(0.6 + l * 2.0, 0.65, 1.25);
	}
	ALBEDO = outc;
	ROUGHNESS = 0.85;
}
