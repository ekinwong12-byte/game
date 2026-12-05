class_name Sarawak
extends RefCounted
## Sarawak, Malaysia surroundings for the restaurant (built by Neighborhood):
## - a Dayak longhouse (rumah panjang) on stilts behind the restaurant, with belian plank walls,
##   an attap (palm-thatch) roof, a ruai veranda with railing, a notched-log ladder and an
##   Orang Ulu motif board along the eaves
## - coconut palms, banana plants and bunga raya (hibiscus) bushes
## - a carved kelirieng-style pole topped by a kenyalang (rhinoceros hornbill)
## - Orang Ulu motif banners along the street and a "Selamat Datang" welcome arch over the path
##   to the door, with red-yellow-black bunting
## - a Kuching cat statue on the sidewalk
## Textures are drawn by tools/make_sarawak_textures.py. Everything is added to the
## neighbourhood node, so plots the restaurant expands onto still clear themselves.

const DIR := "res://assets/sarawak/"

static var _mats := {}


static func build(nb: Node3D, with_longhouse := true) -> void:
	if with_longhouse:
		longhouse(nb, Vector3(2, 0, -25.5), 44.0)   # (the Seaside Cafe has the beach there instead)
	for p in [Vector3(-16, 0, -7), Vector3(-29, 0, 4), Vector3(13, 0, -15), Vector3(31, 0, -9), Vector3(-40, 0, 6),
			Vector3(42, 0, 8), Vector3(-8, 0, 24.5), Vector3(16, 0, 24.5), Vector3(29, 0, 2.5), Vector3(-14, 0, -15.5)]:
		if not with_longhouse and p == Vector3(31, 0, -9):
			continue   # (the Seaside Cafe: it would stand in front of the Surf and Ice Cream Stalls)
		palm(nb, p)
	for p in [Vector3(-21, 0, -1), Vector3(-30, 0, -8), Vector3(19.5, 0, -14), Vector3(-26, 0, 11.5), Vector3(33.5, 0, 4.5)]:
		banana(nb, p)
	for p in [Vector3(-19.5, 0, 10.4), Vector3(-12.5, 0, 10.6), Vector3(27.6, 0, 9.4), Vector3(21.4, 0, 9.4),
			Vector3(-22.3, 0, -9.5), Vector3(-4.5, 0, 10.7), Vector3(9.0, 0, 10.7)]:
		hibiscus(nb, p)
	if not with_longhouse:
		SeaAreas.beach_arch(nb, Vector3(24.5, 0, 9.9))   # the Seaside Cafe: a beach welcome instead
		return
	hornbill_pole(nb, Vector3(-27.6, 0, -2.0))
	welcome_arch(nb, Vector3(24.5, 0, 9.9))
	for x in [-38.0, -28.0, -14.0, 0.0, 14.0, 32.0, 44.0]:
		banner(nb, Vector3(x, 0, 10.4))
	kuching_cat(nb, Vector3(-9.0, 0.06, 11.2))


# ------------------------------------------------------------------ materials
static func _tex_mat(file: String, uv := Vector3.ONE, cull := true) -> StandardMaterial3D:
	var key := file + str(uv) + str(cull)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(DIR + file)
	m.uv1_scale = uv
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if not cull:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


static func _col(c: Color, cull := true, rough := 0.85) -> StandardMaterial3D:
	var key := c.to_html() + str(cull) + str(rough)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if not cull:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


static func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	return mi


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _cyl(top: float, bottom: float, h: float, seg := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _ball(r: float, seg := 12) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return s


static func _node(nb: Node3D, pos: Vector3, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	nb.add_child(n)
	n.position = pos
	n.rotation.y = yaw
	return n


# ------------------------------------------------------------------ longhouse
static func longhouse(nb: Node3D, pos: Vector3, length: float) -> void:
	var root := _node(nb, pos)
	var depth := 7.0
	var floor_y := 2.2
	var wall_h := 3.0
	var planks := _tex_mat("planks.png", Vector3(length / 2.5, 1.2, 1))
	var dark_wood := _col(Color("4a3020"))
	# stilts (tiang) under the house and the veranda
	for i in int(length / 3.0) + 1:
		var x := -length / 2.0 + i * 3.0
		for z in [-depth / 2.0 + 0.3, 0.0, depth / 2.0 - 0.3, depth / 2.0 + 2.6]:
			_mesh(root, _cyl(0.16, 0.2, floor_y, 6), dark_wood, Vector3(x, floor_y / 2.0, z))
	# floor platform and the open ruai veranda in front
	_mesh(root, _box(length, 0.25, depth), dark_wood, Vector3(0, floor_y, 0))
	_mesh(root, _box(length, 0.2, 3.0), _tex_mat("planks.png", Vector3(length / 3.0, 0.5, 1)), Vector3(0, floor_y, depth / 2.0 + 1.5))
	# walls
	_mesh(root, _box(length, wall_h, depth - 0.6), planks, Vector3(0, floor_y + wall_h / 2.0, -0.3))
	# doors (bilik entrances) and small windows along the front
	for i in int(length / 5.5):
		var x := -length / 2.0 + 2.75 + i * 5.5
		_mesh(root, _box(1.1, 2.0, 0.08), _col(Color("2d1c12")), Vector3(x, floor_y + 1.05, depth / 2.0 - 0.6))
		_mesh(root, _box(0.9, 0.6, 0.06), _col(Color("1d140e")), Vector3(x + 1.8, floor_y + 1.7, depth / 2.0 - 0.6))
	# veranda railing
	var rail := _col(Color("6b4a2e"))
	_mesh(root, _box(length, 0.1, 0.12), rail, Vector3(0, floor_y + 0.95, depth / 2.0 + 2.95))
	for i in int(length / 1.2) + 1:
		_mesh(root, _box(0.08, 0.9, 0.08), rail, Vector3(-length / 2.0 + i * 1.2, floor_y + 0.5, depth / 2.0 + 2.95))
	# notched-log ladder (tangga) up to the veranda
	var ladder := _mesh(root, _cyl(0.22, 0.25, 3.1, 8), dark_wood, Vector3(3.0, floor_y / 2.0, depth / 2.0 + 3.6), Vector3(deg_to_rad(-38), 0, 0))
	for k in 6:
		_mesh(ladder, _box(0.36, 0.06, 0.2), _col(Color("2f1f14")), Vector3(0, -1.3 + k * 0.5, 0.2))
	# attap roof: a long prism over walls and veranda, with a ridge
	var roof_mat := _tex_mat("attap.png", Vector3(length / 3.0, 3.0, 1), false)
	var roof_w := depth + 4.2
	var roof := _prism(length + 1.6, roof_w, 2.6)
	_mesh(root, roof, roof_mat, Vector3(0, floor_y + wall_h - 0.05, 1.1))
	_mesh(root, _box(length + 1.8, 0.18, 0.3), _col(Color("5a3d22")), Vector3(0, floor_y + wall_h + 2.6, 1.1))
	# Orang Ulu motif fascia along the front eave
	var band := QuadMesh.new()
	band.size = Vector2(length + 1.4, 0.6)
	_mesh(root, band, _tex_mat("motif_h.png", Vector3((length + 1.4) / 1.2, 1, 1), false),
		Vector3(0, floor_y + wall_h + 0.02, 1.1 + roof_w / 2.0 + 0.02), Vector3(deg_to_rad(-20), 0, 0))
	# carved finials at both ridge ends
	for sx in [-1.0, 1.0]:
		_mesh(root, _cyl(0.02, 0.22, 1.4, 6), _col(Color("2a1a10")),
			Vector3(sx * (length / 2.0 + 0.8), floor_y + wall_h + 3.1, 1.1), Vector3(0, 0, sx * -0.5))


## A triangular roof prism (ridge along X), open-ended, with UVs for the thatch texture.
static func _prism(length: float, width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hl := length / 2.0
	var hw := width / 2.0
	for side in [-1.0, 1.0]:
		var a := Vector3(-hl, 0, side * hw)
		var b := Vector3(hl, 0, side * hw)
		var c := Vector3(hl, height, 0)
		var d := Vector3(-hl, height, 0)
		var n := Vector3(0, hw, side * height).normalized()
		var quad := [[a, Vector2(0, 1)], [b, Vector2(1, 1)], [c, Vector2(1, 0)], [a, Vector2(0, 1)], [c, Vector2(1, 0)], [d, Vector2(0, 0)]]
		if side < 0:
			quad = [quad[0], quad[2], quad[1], quad[3], quad[5], quad[4]]
		for v in quad:
			st.set_normal(n)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	return st.commit()


# ------------------------------------------------------------------ plants
static func palm(nb: Node3D, pos: Vector3) -> void:
	var root := _node(nb, pos, randf() * TAU)
	var s := randf_range(0.9, 1.2)
	root.scale = Vector3.ONE * s
	var lean := randf_range(0.05, 0.18)
	var trunk_dark := _col(Color("6e5a44"))
	var trunk_light := _col(Color("8a735a"))
	var top := Vector3.ZERO
	for k in 9:
		var seg := _mesh(root, _cyl(0.19 - k * 0.008, 0.21 - k * 0.008, 0.75, 8), trunk_dark if k % 2 == 0 else trunk_light,
			top + Vector3(0, 0.36, 0), Vector3(0, 0, -lean * (1.0 + k * 0.12)))
		top += Vector3(sin(lean * (1.0 + k * 0.12)) * 0.72, cos(lean) * 0.72, 0)
	var leaf := _col(Color("3f8a3a"), false, 0.7)
	var leaf2 := _col(Color("5aa548"), false, 0.7)
	var frond := _frond_mesh(3.0, 0.75)
	for k in 9:
		var yaw := k * TAU / 9.0 + randf_range(-0.15, 0.15)
		var f := _mesh(root, frond, leaf if k % 2 == 0 else leaf2, top + Vector3(0, 0.05, 0), Vector3(0, yaw, 0))
		f.rotate_object_local(Vector3.RIGHT, randf_range(-0.25, 0.1))
	for k in 3:
		var a := k * TAU / 3.0
		_mesh(root, _ball(0.16, 8), _col(Color("5c4a22")), top + Vector3(cos(a) * 0.22, -0.18, sin(a) * 0.22))


## A coconut frond: a drooping midrib with narrow leaflets either side.
static func _frond_mesh(length: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	var pts: Array[Vector3] = []
	for i in n + 1:
		var t := float(i) / n
		pts.append(Vector3(0, 0.9 * t - 1.9 * t * t, length * t))
	for i in n:
		var a := pts[i]
		var b := pts[i + 1]
		var t := (i + 0.5) / n
		var w := width * sin(PI * minf(t * 1.15, 1.0)) + 0.05
		for side in [-1.0, 1.0]:
			var tip := a.lerp(b, 0.5) + Vector3(side * w, -0.22 * w, 0.35 * w)
			st.set_normal(Vector3.UP)
			st.add_vertex(a)
			st.add_vertex(b)
			st.add_vertex(tip)
	st.generate_normals()
	return st.commit()


static func banana(nb: Node3D, pos: Vector3) -> void:
	var root := _node(nb, pos, randf() * TAU)
	root.scale = Vector3.ONE * randf_range(0.85, 1.1)
	var stem := _col(Color("6f8a3a"))
	var leaf := _col(Color("4f9e3c"), false, 0.6)
	var leaf_dry := _col(Color("8f9a4a"), false, 0.8)
	var paddle := _paddle_mesh(2.2, 0.55)
	for k in 3:
		var off := Vector3(cos(k * 2.1) * 0.35, 0, sin(k * 2.1) * 0.35)
		var h := randf_range(1.6, 2.3)
		_mesh(root, _cyl(0.12, 0.17, h, 8), stem, off + Vector3(0, h / 2.0, 0))
		for j in 4:
			var yaw := j * TAU / 4.0 + k
			var l := _mesh(root, paddle, leaf if j != 3 else leaf_dry, off + Vector3(0, h, 0), Vector3(0, yaw, 0))
			l.rotate_object_local(Vector3.RIGHT, randf_range(-0.5, -0.15))


## A long banana leaf: wide paddle with a midrib crease, curving down at the end.
static func _paddle_mesh(length: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 10
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var p0 := Vector3(0, 0.9 * t0 - 1.3 * t0 * t0, length * t0)
		var p1 := Vector3(0, 0.9 * t1 - 1.3 * t1 * t1, length * t1)
		var w0 := width * sin(PI * clampf(t0 * 1.05, 0.0, 1.0))
		var w1 := width * sin(PI * clampf(t1 * 1.05, 0.0, 1.0))
		for side in [-1.0, 1.0]:
			var e0 := p0 + Vector3(side * w0, -0.08 * w0, 0)
			var e1 := p1 + Vector3(side * w1, -0.08 * w1, 0)
			st.add_vertex(p0)
			st.add_vertex(p1)
			st.add_vertex(e1)
			st.add_vertex(p0)
			st.add_vertex(e1)
			st.add_vertex(e0)
	st.generate_normals()
	return st.commit()


## Bunga raya: a glossy shrub with big red five-petal flowers.
static func hibiscus(nb: Node3D, pos: Vector3) -> void:
	var root := _node(nb, pos, randf() * TAU)
	var green := _col(Color("2f7a35"), true, 0.55)
	var green2 := _col(Color("3d8c3f"), true, 0.55)
	for b in [[Vector3(0, 0.55, 0), 0.6], [Vector3(0.45, 0.45, 0.2), 0.45], [Vector3(-0.4, 0.45, -0.15), 0.48]]:
		_mesh(root, _ball(b[1], 10), green if randf() < 0.5 else green2, b[0])
	var petal := _col(Color("d81f2a"), true, 0.45)
	var centre := _col(Color("ffd23f"))
	for k in 6:
		var a := randf() * TAU
		var up := randf_range(0.6, 1.0)
		var p := Vector3(cos(a) * 0.55, 0.45 + up * 0.45, sin(a) * 0.55)
		var flower := _node(root, p)
		flower.look_at_from_position(root.global_position + p, root.global_position + p * 2.0 + Vector3(0, 0.6, 0), Vector3.UP)
		flower.position = p
		for j in 5:
			var pa := j * TAU / 5.0
			_mesh(flower, _ball(0.1, 8), petal, Vector3(cos(pa) * 0.1, sin(pa) * 0.1, 0), Vector3.ZERO, Vector3(1.2, 1.2, 0.35))
		_mesh(flower, _cyl(0.015, 0.015, 0.22, 4), centre, Vector3(0, 0, -0.08), Vector3(PI / 2.0, 0, 0))


# ------------------------------------------------------------------ culture
## A carved pole with Orang Ulu motifs, topped by a kenyalang (rhinoceros hornbill),
## the state bird of Sarawak.
static func hornbill_pole(nb: Node3D, pos: Vector3) -> void:
	var root := _node(nb, pos, 0.5)
	_mesh(root, _cyl(0.55, 0.65, 0.4, 10), _col(Color("5a4a3a")), Vector3(0, 0.2, 0))
	var motif := _tex_mat("motif.png", Vector3(3, 1.5, 1))
	_mesh(root, _cyl(0.3, 0.34, 4.6, 12), motif, Vector3(0, 2.7, 0))
	_mesh(root, _cyl(0.42, 0.42, 0.18, 12), _col(Color("2a1a10")), Vector3(0, 5.05, 0))
	hornbill(root, Vector3(0, 5.15, 0), 1.3)


## A kenyalang (rhinoceros hornbill) figure, facing +z.
static func hornbill(root: Node3D, at: Vector3, size: float, yaw := 0.0) -> void:
	var bird := _node(root, at, yaw)
	bird.scale = Vector3.ONE * size
	var black := _col(Color("1b1716"), true, 0.5)
	var white := _col(Color("f2eee6"))
	var yellow := _col(Color("f2c12e"), true, 0.4)
	var orange := _col(Color("e8642a"), true, 0.4)
	_mesh(bird, _ball(0.32, 14), black, Vector3(0, 0.42, 0), Vector3(-0.3, 0, 0), Vector3(0.9, 0.95, 1.35))
	_mesh(bird, _ball(0.2, 12), white, Vector3(0, 0.3, 0.12), Vector3.ZERO, Vector3(0.85, 0.6, 1.1))   # pale belly
	_mesh(bird, _box(0.28, 0.06, 0.6), white, Vector3(0, 0.36, -0.52), Vector3(0.35, 0, 0))          # white tail
	_mesh(bird, _box(0.29, 0.065, 0.12), black, Vector3(0, 0.37, -0.68), Vector3(0.35, 0, 0))        # black tail band
	for sx in [-1.0, 1.0]:
		_mesh(bird, _ball(0.24, 10), black, Vector3(sx * 0.27, 0.48, -0.05), Vector3(0, 0, sx * 0.3), Vector3(0.35, 0.8, 1.35))
	_mesh(bird, _ball(0.19, 12), black, Vector3(0, 0.82, 0.32))                                       # head
	for sx in [-1.0, 1.0]:
		_mesh(bird, _ball(0.04, 6), white, Vector3(sx * 0.15, 0.86, 0.38))
	var beak := _mesh(bird, _cyl(0.0, 0.1, 0.62, 10), yellow, Vector3(0, 0.74, 0.72), Vector3(deg_to_rad(105), 0, 0))
	beak.scale = Vector3(1, 1, 0.8)
	_mesh(bird, _ball(0.13, 10), orange, Vector3(0, 0.94, 0.58), Vector3(deg_to_rad(-20), 0, 0), Vector3(0.7, 0.55, 1.9))  # casque
	for sx in [-0.08, 0.08]:
		_mesh(bird, _cyl(0.025, 0.025, 0.3, 4), _col(Color("3a2a1c")), Vector3(sx, 0.08, 0.05))


## A tall cloth banner with the Orang Ulu motif on a pole.
static func banner(nb: Node3D, pos: Vector3) -> void:
	var root := _node(nb, pos)
	_mesh(root, _cyl(0.05, 0.06, 4.2, 6), _col(Color("3b2a1c")), Vector3(0, 2.1, 0))
	_mesh(root, _box(0.75, 2.4, 0.03), _tex_mat("motif.png", Vector3(1, 1, 1), false), Vector3(0.42, 2.85, 0))
	_mesh(root, _cyl(0.02, 0.02, 0.9, 4), _col(Color("3b2a1c")), Vector3(0.42, 4.05, 0), Vector3(0, 0, PI / 2.0))
	for k in 5:
		_mesh(root, _cyl(0.01, 0.01, 0.35, 3), _col([Color("c42820"), Color("f4ba30"), Color("1a1410")][k % 3]),
			Vector3(0.1 + k * 0.16, 1.5, 0))


## "Selamat Datang" (welcome) arch over the path to the door, wrapped in motif boards and
## strung with red-yellow-black bunting.
static func welcome_arch(nb: Node3D, pos: Vector3) -> void:
	var root := _node(nb, pos)
	var wood := _col(Color("4a3020"))
	for sx in [-1.0, 1.0]:
		_mesh(root, _box(0.35, 4.2, 0.35), wood, Vector3(sx * 2.1, 2.1, 0))
		_mesh(root, _box(0.37, 2.4, 0.37), _tex_mat("motif.png", Vector3(1, 0.6, 1)), Vector3(sx * 2.1, 2.2, 0))
	_mesh(root, _box(5.0, 0.7, 0.3), wood, Vector3(0, 4.35, 0))
	_mesh(root, _prism(5.6, 1.4, 0.7), _tex_mat("attap.png", Vector3(2, 1, 1), false), Vector3(0, 4.7, 0))
	# signboard in front of the roof, tilted up towards the street so it reads from above
	var board := _node(root, Vector3(0, 4.6, 0.95))
	board.rotation.x = deg_to_rad(-55)
	_mesh(board, _box(4.6, 0.95, 0.08), _col(Color("3a2416")), Vector3.ZERO)
	var trim := QuadMesh.new()
	trim.size = Vector2(4.6, 0.2)
	for y in [-0.42, 0.42]:
		_mesh(board, trim, _tex_mat("motif_h.png", Vector3(4.0, 1, 1)), Vector3(0, y, 0.045))
	var sign := Label3D.new()
	sign.text = "SELAMAT DATANG"
	sign.font_size = 96
	sign.pixel_size = 0.0042
	sign.modulate = Color("ffd166")
	sign.outline_modulate = Color("2a160c")
	sign.outline_size = 16
	sign.position = Vector3(0, 0, 0.06)
	board.add_child(sign)
	bunting(root, Vector3(-2.1, 3.9, 0.2), Vector3(-6.5, 3.2, 0.6))
	bunting(root, Vector3(2.1, 3.9, 0.2), Vector3(6.0, 3.2, 0.6))


## A string of small triangular pennants in Sarawak's red, yellow and black.
static func bunting(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var cols := [Color("c42820"), Color("f4ba30"), Color("1a1410")]
	var n := int(a.distance_to(b) / 0.45)
	var flag := _flag_mesh()
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(b, t) + Vector3(0, -sin(t * PI) * 0.5, 0)
		var yaw := atan2(b.x - a.x, b.z - a.z) + PI / 2.0
		_mesh(parent, flag, _col(cols[i % 3], false), p, Vector3(0, yaw, 0))


static func _flag_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.add_vertex(Vector3(-0.16, 0, 0))
	st.add_vertex(Vector3(0.16, 0, 0))
	st.add_vertex(Vector3(0, -0.34, 0))
	st.generate_normals()
	return st.commit()


## Kuching ("cat") is Sarawak's capital, famous for its cat statues.
static func kuching_cat(nb: Node3D, pos: Vector3) -> void:
	var root := _node(nb, pos, PI + 0.3)
	_mesh(root, _box(1.3, 0.6, 1.3), _col(Color("b9b0a2")), Vector3(0, 0.3, 0))
	var white := _col(Color("f4f1ea"), true, 0.5)
	var cat := _node(root, Vector3(0, 0.6, 0))
	cat.scale = Vector3.ONE * 1.4
	_mesh(cat, _ball(0.3, 12), white, Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(1.0, 1.15, 0.9))
	_mesh(cat, _ball(0.22, 12), white, Vector3(0, 0.75, 0.05))
	for sx in [-1.0, 1.0]:
		_mesh(cat, _cyl(0.0, 0.08, 0.16, 4), white, Vector3(sx * 0.12, 0.96, 0.05), Vector3(0, 0, sx * -0.25))
		_mesh(cat, _ball(0.035, 6), _col(Color("2b6f3a")), Vector3(sx * 0.08, 0.8, 0.24))
	_mesh(cat, _ball(0.025, 6), _col(Color("e88aa0")), Vector3(0, 0.73, 0.27))
	_mesh(cat, _cyl(0.04, 0.05, 0.55, 6), white, Vector3(0.28, 0.12, -0.15), Vector3(0, 0, PI / 2.0 - 0.3))
