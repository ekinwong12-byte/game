shader_type spatial;
render_mode cull_back;
// The sea behind the Seaside Cafe: turquoise shallows turning deep blue, waves rolling in to a
// line of foam at the shore, and sparkles on the water. World-space, so the plane can be any size.

uniform float shore_z = -36.0;      // the water's edge (the sea lies towards -z)
uniform vec4 shallow : source_color = vec4(0.36, 0.84, 0.86, 1.0);
uniform vec4 mid : source_color = vec4(0.16, 0.62, 0.80, 1.0);
uniform vec4 deep : source_color = vec4(0.08, 0.36, 0.62, 1.0);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = shore_z - world.z;                    // metres out to sea
	vec3 c = mix(shallow.rgb, mid.rgb, smoothstep(0.0, 14.0, d));
	c = mix(c, deep.rgb, smoothstep(12.0, 60.0, d));
	// rolling swells
	float sw = sin(world.z * 0.55 + TIME * 1.1 + sin(world.x * 0.08) * 2.0);
	c += vec3(0.05) * sw * (1.0 - smoothstep(10.0, 50.0, d));
	// sparkles
	float g = sin(world.x * 1.7 + TIME * 1.9) * sin(world.z * 2.3 - TIME * 1.4) * sin((world.x - world.z) * 0.9 + TIME);
	c += vec3(0.35, 0.4, 0.4) * smoothstep(0.8, 0.98, g) * (0.3 + 0.7 * smoothstep(2.0, 20.0, d));
	// waves washing up: a foam line that moves in and out, plus a second one further out
	float wash = 1.2 + 0.9 * sin(TIME * 0.8 + world.x * 0.12) + 0.3 * sin(world.x * 0.5 + TIME * 1.3);
	float foam = 1.0 - smoothstep(0.0, 0.5, abs(d - wash));
	foam = max(foam, (1.0 - smoothstep(0.0, 0.35, abs(d - wash - 3.5 - sin(TIME * 0.6 + world.x * 0.07)))) * 0.6);
	foam = max(foam, 1.0 - smoothstep(0.0, 0.6, d));          // always white right at the edge
	c = mix(c, vec3(0.97, 0.99, 1.0), clamp(foam, 0.0, 1.0) * 0.9);
	ALBEDO = c;
	ROUGHNESS = 0.15;
	SPECULAR = 0.7;
}
