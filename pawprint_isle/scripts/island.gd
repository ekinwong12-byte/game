class_name Island
extends Node3D
## The island's ground: a round grassy island with a sandy beach, a pond, dirt paths and the sea.
## Everything else asks it for the ground height and whether a spot is land, beach or water.

const RADIUS := 40.0          # average distance from the centre to the shoreline
const BEACH := 6.5            # width of the sand band inside the shoreline
const WATER_Y := -0.3
const SIZE := 120.0
const CELLS := 140
## Your house's inside lives far out past the sea, where the camera can't see the island.
const INTERIOR := Vector3(0, 0, 300)
const INTERIOR_HALF := Vector2(5.0, 4.0)     # half width (x) and half depth (z) of the room

var noise := FastNoiseLite.new()
var detail := FastNoiseLite.new()
## Dirt paths: pairs of Vector2 end points.
var paths: Array = []


func _init() -> void:
	noise.seed = 7
	noise.frequency = 0.9
	detail.seed = 11
	detail.frequency = 0.08


func build() -> void:
	_build_paths()
	_build_ground()
	_build_water()


func _build_paths() -> void:
	paths.clear()
	var stops: Array = [Data.PLAYER_HOME]
	for v in Data.VILLAGERS:
		stops.append(v["home"])
	for p in stops:
		# Doors face south; the path curves round the side of the house to reach them.
		var home: Vector2 = p
		var door := home + Vector2(0, 2.6)
		var side := -1.0 if home.x > 0.0 else 1.0
		var corner := Vector2(home.x + side * 3.2, door.y)
		paths.append([Data.PLAZA, corner])
		paths.append([corner, door])
	paths.append([Data.PLAZA, Data.POND + (Data.PLAZA - Data.POND).normalized() * 6.5])
	paths.append([Data.PLAZA, Vector2(0, 34)])


# ---------------------------------------------------------------------------------------------
# Queries
# ---------------------------------------------------------------------------------------------

func shore_radius(x: float, z: float) -> float:
	var a := atan2(z, x)
	return RADIUS + noise.get_noise_2d(cos(a) * 2.0, sin(a) * 2.0) * 7.0


## Positive on land: metres inland from the shoreline.
func inland(x: float, z: float) -> float:
	return shore_radius(x, z) - Vector2(x, z).length()


## True inside the house room (with a little margin from the walls).
func in_interior(x: float, z: float, margin := 0.0) -> bool:
	return absf(x - INTERIOR.x) < INTERIOR_HALF.x - margin and absf(z - INTERIOR.z) < INTERIOR_HALF.y - margin


func height_at(x: float, z: float) -> float:
	if in_interior(x, z):
		return INTERIOR.y
	var e := inland(x, z)
	var h := 0.0
	if e < BEACH:
		if e > 0.0:
			h = lerpf(-0.5, 0.0, e / BEACH)
		else:
			h = -0.5 + e * 0.25
		h = maxf(h, -3.0)
	var pd := Vector2(x, z).distance_to(Data.POND)
	if pd < Data.POND_RADIUS + 1.2:
		var dip := lerpf(-1.3, 0.0, smoothstep(Data.POND_RADIUS - 2.5, Data.POND_RADIUS + 1.2, pd))
		h = minf(h, dip)
	return h


func is_water(x: float, z: float) -> bool:
	return height_at(x, z) < WATER_Y - 0.05


func is_walkable(x: float, z: float) -> bool:
	if absf(z - INTERIOR.z) < 30.0:
		return in_interior(x, z, 0.35)
	return height_at(x, z) > WATER_Y - 0.06


func is_beach(x: float, z: float) -> bool:
	var e := inland(x, z)
	return e > 0.5 and e < BEACH - 0.8


func is_grass(x: float, z: float) -> bool:
	return inland(x, z) > BEACH + 0.5 and Vector2(x, z).distance_to(Data.POND) > Data.POND_RADIUS + 1.5


func in_pond(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(Data.POND) < Data.POND_RADIUS + 1.5


func path_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 999.0
	for seg in paths:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best


## A random spot of the given kind ("grass", "beach"), or Vector2.INF.
func random_spot(kind: String, rng: RandomNumberGenerator) -> Vector2:
	for i in range(60):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (RADIUS + 6.0)
		var x := cos(a) * r
		var z := sin(a) * r
		if kind == "grass" and is_grass(x, z):
			return Vector2(x, z)
		if kind == "beach" and is_beach(x, z):
			return Vector2(x, z)
	return Vector2.INF


# ---------------------------------------------------------------------------------------------
# Meshes
# ---------------------------------------------------------------------------------------------

func _ground_color(x: float, z: float, h: float) -> Color:
	var e := inland(x, z)
	var grass_a := Color(0.47, 0.76, 0.36)
	var grass_b := Color(0.56, 0.82, 0.4)
	var grass := grass_a.lerp(grass_b, clampf(detail.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0))
	var sand := Color(0.98, 0.9, 0.7)
	var wet := Color(0.85, 0.76, 0.58)
	var col := grass
	var sand_mix := 1.0 - smoothstep(BEACH - 0.8, BEACH + 0.6, e)
	col = grass.lerp(sand, sand_mix)
	if h < WATER_Y + 0.12:
		col = sand.lerp(wet, clampf((WATER_Y + 0.12 - h) * 3.0, 0.0, 1.0))
	if in_pond(x, z) and h < -0.05:
		col = Color(0.55, 0.5, 0.38).lerp(col, clampf((h + 0.6) * 1.5, 0.0, 1.0))
	var pd := path_distance(x, z)
	if pd < 1.3 and sand_mix < 0.5 and h > -0.05:
		col = col.lerp(Color(0.82, 0.68, 0.48), 1.0 - smoothstep(0.75, 1.3, pd))
	var plaza := Vector2(x, z).length()
	if plaza < 7.5:
		col = col.lerp(Color(0.88, 0.78, 0.6), 1.0 - smoothstep(6.2, 7.5, plaza))
	return col


func _build_ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := SIZE / CELLS
	var half := SIZE * 0.5
	var heights := []
	var cols := []
	for j in range(CELLS + 1):
		for i in range(CELLS + 1):
			var x := -half + i * step
			var z := -half + j * step
			var h := height_at(x, z)
			heights.append(h)
			cols.append(_ground_color(x, z, h))
	for j in range(CELLS):
		for i in range(CELLS):
			var idx := [j * (CELLS + 1) + i, j * (CELLS + 1) + i + 1, (j + 1) * (CELLS + 1) + i, (j + 1) * (CELLS + 1) + i + 1]
			var pts := []
			for k in idx:
				var ii: int = k % (CELLS + 1)
				var jj: int = k / (CELLS + 1)
				pts.append(Vector3(-half + ii * step, heights[k], -half + jj * step))
			# Skip cells that are deep underwater everywhere.
			if heights[idx[0]] < -2.9 and heights[idx[1]] < -2.9 and heights[idx[2]] < -2.9 and heights[idx[3]] < -2.9:
				continue
			for k in [0, 1, 2, 1, 3, 2]:
				st.set_color(cols[idx[k]])
				st.add_vertex(pts[k])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	mi.material_override = m
	add_child(mi)
	# A sandy sea floor far below so the deep sea never shows the sky.
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	floor_mi.mesh = pm
	floor_mi.position.y = -3.0
	floor_mi.material_override = Models.mat(Color(0.75, 0.7, 0.55))
	add_child(floor_mi)


const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;

uniform vec4 shallow : source_color = vec4(0.45, 0.88, 0.9, 0.7);
uniform vec4 deep : source_color = vec4(0.15, 0.5, 0.75, 0.92);
uniform float island_radius = 40.0;
uniform vec2 pond_center = vec2(16.0, -14.0);
uniform float pond_radius = 5.5;
uniform float night = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wpos.x * 0.35 + TIME * 1.2) * 0.04 + cos(wpos.z * 0.3 + TIME) * 0.04;
}

void fragment() {
	float d = length(wpos.xz);
	float shore = smoothstep(island_radius - 2.0, island_radius + 18.0, d);
	float pond = 1.0 - smoothstep(0.0, pond_radius, length(wpos.xz - pond_center));
	vec4 c = mix(shallow, deep, shore * (1.0 - pond));
	float ripple = sin(wpos.x * 1.7 + TIME * 1.5) * sin(wpos.z * 1.3 - TIME * 1.1);
	float sparkle = smoothstep(0.88, 1.0, ripple) * 0.35;
	ALBEDO = c.rgb + vec3(sparkle) * (1.0 - night * 0.7);
	ALPHA = c.a;
	ROUGHNESS = 0.15;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
"""

var water_mat: ShaderMaterial


func _build_water() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	pm.subdivide_width = 80
	pm.subdivide_depth = 80
	mi.mesh = pm
	mi.position.y = WATER_Y
	var sh := Shader.new()
	sh.code = WATER_SHADER
	water_mat = ShaderMaterial.new()
	water_mat.shader = sh
	water_mat.set_shader_parameter("island_radius", RADIUS)
	water_mat.set_shader_parameter("pond_center", Data.POND)
	water_mat.set_shader_parameter("pond_radius", Data.POND_RADIUS)
	mi.material_override = water_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func set_night(amount: float) -> void:
	if water_mat != null:
		water_mat.set_shader_parameter("night", amount)
