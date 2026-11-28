shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Gently rippling, slightly transparent water for ponds and fountains.

uniform vec4 shallow : source_color = vec4(0.35, 0.75, 0.9, 0.75);
uniform vec4 deep : source_color = vec4(0.12, 0.42, 0.68, 0.85);

void fragment() {
	vec2 uv = UV * 6.0;
	float w = sin(uv.x * 3.1 + TIME * 1.7) * 0.5 + sin(uv.y * 2.7 - TIME * 1.3) * 0.5;
	float glint = smoothstep(0.75, 0.98, sin((uv.x + uv.y) * 2.3 + TIME * 2.1) * 0.5 + 0.5);
	vec3 c = mix(deep.rgb, shallow.rgb, w * 0.25 + 0.5) + vec3(glint * 0.35);
	ALBEDO = c;
	ALPHA = mix(deep.a, shallow.a, 0.5);
	ROUGHNESS = 0.1;
	SPECULAR = 0.8;
}
