class_name Art
## Cartoon models for every Catalog item and themed dish. KayKit pieces are used where they
## fit (tables, chairs, plants, lamps); everything else is built from simple shapes.
## Item origin = centre of its footprint on the floor; wall items have their back at z = 0
## and face +Z; ceiling items hang from about y = 3.8.

const RB := "res://addons/kaykit_restaurant_bits/gltf/"
const FB := "res://addons/kaykit_furniture_bits/gltf/"
const WOOD := Color("8a5a35")
const DARK_WOOD := Color("4a2f1d")
const GOLD := Color("e0b23c")
const WHITE := Color("f7f4ec")


# ------------------------------------------------------------------ helpers
static func _p(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE, metal := false) -> MeshInstance3D:
	var mi := Outfits._part(mesh, c, pos, rot, scl, metal)
	parent.add_child(mi)
	return mi


static func _box(x: float, y: float, z: float) -> BoxMesh:
	return Outfits._box(x, y, z)


static func _cyl(t: float, b: float, h: float) -> CylinderMesh:
	return Outfits._cyl(t, b, h)


static func _sph(r: float) -> SphereMesh:
	return Outfits._sphere(r)


static func _kay(main, path: String, parent: Node3D, pos := Vector3.ZERO, rot_y := 0.0, s := 1.0, tint := Color(0, 0, 0, 0)) -> Node3D:
	var n: Node3D = main._scene(path).instantiate()
	parent.add_child(n)
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * s
	if tint.a > 0.0:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m := StandardMaterial3D.new()
			m.albedo_color = tint
			m.roughness = 0.8
			mi.material_override = m
	return n


static func _glow_mat(c: Color, glows: Array, max_e := 2.5, steady := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.3
	glows.append({"material": m, "max": max_e, "phase": randf() * TAU, "steady": steady})
	return m


static func _light(parent: Node3D, pos: Vector3, c: Color, glows: Array, rng := 6.0, energy := 1.4) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = rng
	l.light_energy = 0.0
	parent.add_child(l)
	l.position = pos
	glows.append({"light": l, "max": energy})


static func _glowing(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, glows: Array, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _glow_mat(c, glows)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _chair(main, parent: Node3D, pos: Vector3, face_dir: Vector3, tint := Color(0, 0, 0, 0), model := "chair_A") -> void:
	_kay(main, RB + model + ".gltf", parent, pos, atan2(face_dir.x, face_dir.z), 1.0, tint)


# ------------------------------------------------------------------ seats
## Seats of a table in local space: pos, dir (seat -> table centre), floor (sit on a cushion),
## food (where the plate goes).
static func seats(id: String) -> Array:
	var out: Array = []
	match id:
		"table_bistro":
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				out.append({"pos": d * 1.8, "dir": -d, "floor": false, "food": d * 0.78 + Vector3(0, 1.0, 0)})
		"table_french":
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
				out.append({"pos": d * 1.15, "dir": -d, "floor": false, "food": d * 0.3 + Vector3(0, 0.98, 0)})
		"table_italian":
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				out.append({"pos": d * 1.6, "dir": -d, "floor": false, "food": d * 0.62 + Vector3(0, 1.0, 0)})
		"table_japanese":
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
				out.append({"pos": d * 1.4, "dir": -d, "floor": true, "food": d * 0.55 + Vector3(0, 0.52, 0)})
			for d in [Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				out.append({"pos": d * 1.1, "dir": -d, "floor": true, "food": d * 0.35 + Vector3(0, 0.52, 0)})
		"table_oldstyle":
			for x in [-1.25, 0.0, 1.25]:
				for sz in [1.0, -1.0]:
					out.append({"pos": Vector3(x, 0, sz * 1.5), "dir": Vector3(0, 0, -sz), "floor": false,
						"food": Vector3(x, 1.02, sz * 0.45)})
	return out


# ------------------------------------------------------------------ items
static func build(main, id: String, glows: Array) -> Node3D:
	var r := Node3D.new()
	match id:
		# ---------------------------------------------------------- tables
		"table_bistro":
			_kay(main, RB + "table_round_A.gltf", r)
			for s in seats(id):
				_chair(main, r, s.pos, s.dir)
		"table_french":
			_p(r, _cyl(0.6, 0.6, 0.06), Color("eceae4"), Vector3(0, 0.97, 0))
			_p(r, _cyl(0.05, 0.05, 0.95), Color("2b2b2b"), Vector3(0, 0.48, 0))
			_p(r, _cyl(0.32, 0.36, 0.05), Color("2b2b2b"), Vector3(0, 0.03, 0))
			_p(r, _cyl(0.05, 0.06, 0.18), Color("ffffff"), Vector3(0, 1.09, 0))
			_p(r, _sph(0.06), Color("ff6b8b"), Vector3(0, 1.22, 0))
			for s in seats(id):
				_chair(main, r, s.pos, s.dir, Color("3a2416"), "chair_B")
		"table_italian":
			_p(r, _box(2.0, 0.08, 2.0), WOOD, Vector3(0, 0.96, 0))
			for x in [-0.85, 0.85]:
				for z in [-0.85, 0.85]:
					_p(r, _box(0.12, 0.96, 0.12), DARK_WOOD, Vector3(x, 0.48, z))
			for i in 5:
				for j in 5:
					_p(r, _box(0.44, 0.02, 0.44), Color("d9433a") if (i + j) % 2 == 0 else WHITE, Vector3(-0.88 + i * 0.44, 1.01, -0.88 + j * 0.44))
			_p(r, _cyl(0.07, 0.09, 0.3), Color("2f4a2a"), Vector3(0, 1.17, 0))
			_p(r, _sph(0.1), Color("d9b07a"), Vector3(0, 1.1, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
			for s in seats(id):
				_chair(main, r, s.pos, s.dir, Color("9a6b3d"))
		"table_japanese":
			_p(r, _box(2.0, 0.1, 1.3), Color("3b2418"), Vector3(0, 0.46, 0))
			for x in [-0.85, 0.85]:
				for z in [-0.52, 0.52]:
					_p(r, _box(0.12, 0.42, 0.12), Color("2a1810"), Vector3(x, 0.21, z))
			_p(r, _box(1.2, 0.02, 0.35), Color("c9a86a"), Vector3(0, 0.52, 0))
			_p(r, _cyl(0.06, 0.07, 0.14), Color("f2efe6"), Vector3(0.3, 0.6, 0))
			for s in seats(id):
				_p(r, _box(0.85, 0.14, 0.85), Color("b8342c") if s.dir.z == 0 else Color("355c8a"), s.pos + Vector3(0, 0.07, 0))
		"table_oldstyle":
			_p(r, _box(3.8, 0.08, 1.6), WHITE, Vector3(0, 1.0, 0))
			for z in [-0.8, 0.8]:
				_p(r, _box(3.8, 0.4, 0.03), WHITE, Vector3(0, 0.8, z))
			for x in [-1.9, 1.9]:
				_p(r, _box(0.03, 0.4, 1.6), WHITE, Vector3(x, 0.8, 0))
			for x in [-1.7, 1.7]:
				for z in [-0.65, 0.65]:
					_p(r, _box(0.12, 0.6, 0.12), DARK_WOOD, Vector3(x, 0.3, z))
			_p(r, _box(3.4, 0.02, 0.4), Color("7a1f3d"), Vector3(0, 1.05, 0))
			_candelabra(r, Vector3(0, 1.05, 0), glows)
			for s in seats(id):
				_chair(main, r, s.pos, s.dir, Color("7a1f3d"))
		# ---------------------------------------------------------- bistro
		"cactus":
			_kay(main, FB + "cactus_medium_A.gltf", r, Vector3.ZERO, randf() * TAU, 0.85)
		"floor_lamp":
			_kay(main, FB + "lamp_standing.gltf", r, Vector3.ZERO, 0.0, 0.85)
			_light(r, Vector3(0, 2.3, 0), Color("ffc982"), glows, 6.0, 1.5)
		"bookcase":
			_kay(main, FB + "cabinet_medium_decorated.gltf", r)
		"armchair":
			_kay(main, FB + "armchair_pillows.gltf", r)
		"rug_oval":
			var rug := _kay(main, FB + "rug_oval_A.gltf", r, Vector3(0, 0.01, 0))
			rug.scale = Vector3(1.0, 1.0, 1.0)
		"painting":
			_framed_art(main, r, "pictureframe_medium", Vector2(0.56, 0.72), [Color("f4a261"), Color("2a9d8f"), Color("e9c46a")])
		"pendant":
			_p(r, _cyl(0.015, 0.015, 1.2), Color("222222"), Vector3(0, 3.4, 0))
			_p(r, _cyl(0.12, 0.45, 0.35), Color("2f6f5e"), Vector3(0, 2.7, 0))
			_glowing(r, _sph(0.14), Color("ffe6b0"), Vector3(0, 2.55, 0), glows)
			_light(r, Vector3(0, 2.3, 0), Color("ffd9a8"), glows, 5.0, 1.0)
		# -------------------------------------------------------- japanese
		"paper_lantern":
			_p(r, _cyl(0.04, 0.04, 0.7), DARK_WOOD, Vector3(0, 0.35, 0))
			_p(r, _box(0.5, 0.06, 0.5), DARK_WOOD, Vector3(0, 0.03, 0))
			_glowing(r, _cyl(0.32, 0.32, 0.8), Color("fbe9d0"), Vector3(0, 1.1, 0), glows)
			for y in [0.72, 1.5]:
				_p(r, _cyl(0.33, 0.33, 0.06), Color("b8342c"), Vector3(0, y, 0))
			_light(r, Vector3(0, 1.2, 0), Color("ffc58a"), glows, 4.5, 1.2)
		"bamboo":
			_p(r, _box(0.8, 0.3, 0.8), Color("6b6b66"), Vector3(0, 0.15, 0))
			for i in 5:
				var a := i * TAU / 5.0
				var h := randf_range(2.0, 3.0)
				var x := cos(a) * 0.22
				var z := sin(a) * 0.22
				_p(r, _cyl(0.05, 0.06, h), Color("7fae3e"), Vector3(x, h * 0.5 + 0.2, z))
				_p(r, _sph(0.22), Color("5f9a35"), Vector3(x * 1.5, h + 0.15, z * 1.5), Vector3.ZERO, Vector3(1, 0.45, 1))
		"bonsai":
			_p(r, _box(0.7, 0.25, 0.5), Color("3a5a7a"), Vector3(0, 0.6, 0))
			_p(r, _box(0.9, 0.48, 0.7), DARK_WOOD, Vector3(0, 0.24, 0))
			_p(r, _cyl(0.05, 0.09, 0.5), Color("5a3a22"), Vector3(0.05, 0.95, 0), Vector3(0, 0, -0.4))
			for b in [[Vector3(-0.15, 1.2, 0), 0.24], [Vector3(0.22, 1.12, 0.05), 0.2], [Vector3(0.02, 1.32, -0.05), 0.18]]:
				_p(r, _sph(b[1]), Color("4f8a3a"), b[0], Vector3.ZERO, Vector3(1.3, 0.6, 1.1))
		"shoji_screen":
			for k in 3:
				var x := -0.8 + k * 0.8
				_p(r, _box(0.78, 1.9, 0.05), Color("f6efdc"), Vector3(x, 1.05, 0))
				_p(r, _box(0.8, 0.05, 0.08), DARK_WOOD, Vector3(x, 2.02, 0))
				_p(r, _box(0.8, 0.05, 0.08), DARK_WOOD, Vector3(x, 0.1, 0))
				for y in [0.55, 1.0, 1.5]:
					_p(r, _box(0.78, 0.03, 0.07), DARK_WOOD, Vector3(x, y, 0))
				_p(r, _box(0.04, 1.95, 0.08), DARK_WOOD, Vector3(x - 0.39, 1.05, 0))
			_p(r, _box(0.04, 1.95, 0.08), DARK_WOOD, Vector3(1.2, 1.05, 0))
		"lucky_cat":
			_p(r, _box(0.7, 0.5, 0.7), Color("b8342c"), Vector3(0, 0.25, 0))
			_p(r, _sph(0.32), WHITE, Vector3(0, 0.82, 0), Vector3.ZERO, Vector3(1, 1.1, 0.9))
			_p(r, _sph(0.28), WHITE, Vector3(0, 1.32, 0))
			for x in [-0.17, 0.17]:
				_p(r, _box(0.12, 0.14, 0.06), WHITE, Vector3(x, 1.58, 0), Vector3(0, 0, PI / 4))
				_p(r, _sph(0.035), Color("1c1c1c"), Vector3(x * 0.6, 1.36, 0.25))
			_p(r, _sph(0.1), WHITE, Vector3(0.3, 1.45, 0.05))
			_p(r, _cyl(0.1, 0.1, 0.03), GOLD, Vector3(0, 0.95, 0.27), Vector3(PI / 2, 0, 0), Vector3.ONE, true)
			_p(r, _box(0.5, 0.05, 0.05), Color("d9433a"), Vector3(0, 1.08, 0.24))
		"torii":
			var red := Color("d1402f")
			for x in [-1.2, 1.2]:
				_p(r, _cyl(0.12, 0.14, 2.6), red, Vector3(x, 1.3, 0))
			_p(r, _box(3.2, 0.18, 0.3), Color("222222"), Vector3(0, 2.75, 0))
			_p(r, _box(2.8, 0.14, 0.22), red, Vector3(0, 2.35, 0))
			_p(r, _box(0.16, 0.4, 0.12), red, Vector3(0, 2.55, 0))
		"koi_pond":
			_p(r, _box(3.0, 0.3, 2.0), Color("8a8a84"), Vector3(0, 0.15, 0))
			_p(r, _box(2.6, 0.05, 1.6), Color("3f8fbf"), Vector3(0, 0.3, 0))
			for f in [[Vector3(-0.5, 0.34, 0.2), Color("f28c28")], [Vector3(0.4, 0.34, -0.3), Color("ffffff")], [Vector3(0.6, 0.34, 0.4), Color("e8482c")]]:
				_p(r, _sph(0.12), f[1], f[0], Vector3(0, randf() * TAU, 0), Vector3(1.8, 0.4, 0.8))
			for x in [-1.1, 1.0]:
				_p(r, _sph(0.2), Color("7a7a74"), Vector3(x, 0.38, 0.7), Vector3.ZERO, Vector3(1, 0.6, 1))
			_p(r, _sph(0.22), Color("4f9a45"), Vector3(-0.2, 0.33, -0.5), Vector3.ZERO, Vector3(1, 0.2, 1))
		"scroll":
			_p(r, _box(0.7, 1.4, 0.03), Color("f2ead3"), Vector3(0, 2.2, 0.04))
			_p(r, _box(0.6, 0.8, 0.035), Color("e8dcc0"), Vector3(0, 2.25, 0.05))
			_p(r, _sph(0.16), Color("d1402f"), Vector3(0.1, 2.4, 0.06), Vector3.ZERO, Vector3(1, 1, 0.1))
			for y in [1.47, 2.93]:
				_p(r, _cyl(0.04, 0.04, 0.85), DARK_WOOD, Vector3(0, y, 0.05), Vector3(0, 0, PI / 2))
		"lantern_string":
			_p(r, _box(3.0, 0.02, 0.02), Color("222222"), Vector3(0, 3.6, 0))
			for k in 4:
				var x := -1.2 + k * 0.8
				_glowing(r, _cyl(0.17, 0.17, 0.4), Color("e8482c") if k % 2 == 0 else Color("fbe9d0"), Vector3(x, 3.25, 0), glows)
			_light(r, Vector3(0, 3.0, 0), Color("ffb070"), glows, 5.0, 1.0)
		# ------------------------------------------------------- old style
		"fern":
			_p(r, _cyl(0.22, 0.3, 0.9), Color("e9e3d4"), Vector3(0, 0.45, 0))
			_p(r, _cyl(0.3, 0.25, 0.12), Color("e9e3d4"), Vector3(0, 0.95, 0))
			_p(r, _cyl(0.26, 0.2, 0.28), Color("b86a3c"), Vector3(0, 1.15, 0))
			for i in 7:
				var a := i * TAU / 7.0
				_p(r, _box(0.12, 0.04, 0.7), Color("3f8a3a"), Vector3(cos(a) * 0.3, 1.4, sin(a) * 0.3), Vector3(0.6, -a + PI / 2, 0))
		"globe":
			_p(r, _cyl(0.06, 0.25, 0.9), DARK_WOOD, Vector3(0, 0.45, 0))
			_p(r, _sph(0.38), Color("3f7fb5"), Vector3(0, 1.3, 0))
			_p(r, _sph(0.2), Color("7fae62"), Vector3(0.18, 1.38, 0.2), Vector3.ZERO, Vector3(1, 0.7, 0.6))
			_p(r, _cyl(0.42, 0.42, 0.03), GOLD, Vector3(0, 1.3, 0), Vector3(PI / 2.5, 0, 0), Vector3.ONE, true)
		"velvet_armchair":
			var v := Color("7a1f3d")
			_p(r, _box(1.2, 0.45, 1.0), v, Vector3(0, 0.45, 0))
			_p(r, _box(1.2, 1.0, 0.25), v, Vector3(0, 1.0, -0.42))
			for x in [-0.6, 0.6]:
				_p(r, _box(0.2, 0.5, 1.0), v.darkened(0.15), Vector3(x, 0.75, 0))
			for x in [-0.5, 0.5]:
				for z in [-0.4, 0.4]:
					_p(r, _cyl(0.05, 0.04, 0.25), GOLD, Vector3(x, 0.12, z), Vector3.ZERO, Vector3.ONE, true)
		"grandfather_clock":
			_p(r, _box(0.7, 2.4, 0.5), DARK_WOOD, Vector3(0, 1.2, 0))
			_p(r, _box(0.8, 0.2, 0.55), DARK_WOOD.darkened(0.2), Vector3(0, 2.5, 0))
			_p(r, _cyl(0.24, 0.24, 0.04), WHITE, Vector3(0, 2.0, 0.26), Vector3(PI / 2, 0, 0))
			_p(r, _box(0.03, 0.18, 0.02), Color("111111"), Vector3(0, 2.05, 0.29))
			_p(r, _box(0.12, 0.03, 0.02), Color("111111"), Vector3(0.05, 2.0, 0.29))
			_p(r, _box(0.35, 1.0, 0.03), Color("2a1810"), Vector3(0, 1.0, 0.25))
			_p(r, _cyl(0.1, 0.1, 0.03), GOLD, Vector3(0, 0.75, 0.27), Vector3(PI / 2, 0, 0), Vector3.ONE, true)
		"piano":
			var black := Color("161616")
			_p(r, _box(2.0, 0.5, 1.4), black, Vector3(0, 1.05, -0.1))
			_p(r, _box(1.2, 0.5, 0.8), black, Vector3(0.4, 1.05, -0.9))
			_p(r, _box(1.9, 0.04, 1.3), black, Vector3(0.1, 1.75, -0.4), Vector3(-0.7, 0, 0))
			_p(r, _box(1.8, 0.08, 0.3), WHITE, Vector3(0, 1.0, 0.75))
			for k in 8:
				_p(r, _box(0.06, 0.04, 0.16), black, Vector3(-0.75 + k * 0.22, 1.06, 0.7))
			for p in [Vector3(-0.85, 0.4, 0.4), Vector3(0.85, 0.4, 0.4), Vector3(0.4, 0.4, -1.1)]:
				_p(r, _cyl(0.07, 0.06, 0.8), black, p)
			_p(r, _box(0.9, 0.5, 0.4), black, Vector3(0, 0.25, 1.25))
		"rug_persian":
			_p(r, _box(4.0, 0.02, 3.0), Color("7a1f3d"), Vector3(0, 0.01, 0))
			_p(r, _box(3.6, 0.025, 2.6), Color("1f3b6b"), Vector3(0, 0.012, 0))
			_p(r, _box(3.1, 0.03, 2.1), Color("a8323e"), Vector3(0, 0.014, 0))
			_p(r, _box(1.2, 0.035, 0.8), GOLD, Vector3(0, 0.016, 0), Vector3(0, PI / 4, 0))
		"portrait":
			_p(r, _box(1.1, 1.3, 0.08), GOLD, Vector3(0, 2.3, 0.04), Vector3.ZERO, Vector3.ONE, true)
			_p(r, _box(0.9, 1.1, 0.09), Color("2d3a33"), Vector3(0, 2.3, 0.05))
			_p(r, _sph(0.2), Color("e2b08b"), Vector3(0, 2.45, 0.1), Vector3.ZERO, Vector3(0.8, 1, 0.1))
			_p(r, _sph(0.32), Color("3b2418"), Vector3(0, 2.0, 0.1), Vector3.ZERO, Vector3(1, 0.8, 0.1))
		"fireplace":
			var brick := Color("8c4a3a")
			_p(r, _box(2.4, 2.0, 0.8), brick, Vector3(0, 1.0, 0.4))
			_p(r, _box(2.7, 0.15, 1.0), WHITE, Vector3(0, 2.05, 0.45))
			_p(r, _box(1.3, 1.0, 0.82), Color("1c1210"), Vector3(0, 0.55, 0.42))
			for x in [-0.25, 0.0, 0.25]:
				_p(r, _cyl(0.07, 0.07, 0.8), DARK_WOOD, Vector3(x, 0.15, 0.6), Vector3(0, 0, PI / 2))
			_glowing(r, _sph(0.28), Color("ff8a2a"), Vector3(0, 0.38, 0.6), glows, Vector3.ZERO)
			_glowing(r, _sph(0.16), Color("ffd23f"), Vector3(0.05, 0.6, 0.62), glows)
			_light(r, Vector3(0, 0.8, 1.2), Color("ff9a4a"), glows, 5.5, 1.6)
			_p(r, _box(0.3, 0.35, 0.15), GOLD, Vector3(-0.7, 2.3, 0.4), Vector3.ZERO, Vector3.ONE, true)
		"chandelier":
			_p(r, _cyl(0.02, 0.02, 0.8), GOLD, Vector3(0, 3.6, 0), Vector3.ZERO, Vector3.ONE, true)
			_p(r, _cyl(0.55, 0.3, 0.12), GOLD, Vector3(0, 3.1, 0), Vector3.ZERO, Vector3.ONE, true)
			for k in 6:
				var a := k * TAU / 6.0
				_p(r, _cyl(0.03, 0.03, 0.2), WHITE, Vector3(cos(a) * 0.55, 3.25, sin(a) * 0.55))
				_glowing(r, _sph(0.06), Color("ffe6a8"), Vector3(cos(a) * 0.55, 3.4, sin(a) * 0.55), glows)
				_p(r, _sph(0.05), Color("d8f0ff"), Vector3(cos(a) * 0.4, 2.95, sin(a) * 0.4))
			_light(r, Vector3(0, 2.8, 0), Color("ffe1b0"), glows, 7.0, 1.6)
		# --------------------------------------------------------- italian
		"wine_barrel":
			_p(r, _cyl(0.42, 0.42, 0.95), Color("8a5a35"), Vector3(0, 0.48, 0), Vector3(0, 0, 0), Vector3(1, 1, 1))
			for y in [0.15, 0.48, 0.81]:
				_p(r, _cyl(0.44, 0.44, 0.06), Color("3a3a3a"), Vector3(0, y, 0), Vector3.ZERO, Vector3.ONE, true)
			_p(r, _cyl(0.06, 0.07, 0.3), Color("2f4a2a"), Vector3(0.12, 1.1, 0))
		"olive_tree":
			_p(r, _cyl(0.32, 0.25, 0.5), Color("c86a3c"), Vector3(0, 0.25, 0))
			_p(r, _cyl(0.05, 0.09, 1.5), Color("6b5a44"), Vector3(0, 1.1, 0), Vector3(0, 0, 0.12))
			for b in [[Vector3(-0.2, 1.85, 0), 0.42], [Vector3(0.25, 1.95, 0.1), 0.38], [Vector3(0, 2.2, -0.1), 0.34]]:
				_p(r, _sph(b[1]), Color("8a9a5b"), b[0])
		"wine_rack":
			_p(r, _box(2.0, 1.8, 0.5), DARK_WOOD, Vector3(0, 0.9, 0))
			for i in 4:
				for j in 4:
					_p(r, _cyl(0.07, 0.07, 0.12), Color("4a1020") if (i + j) % 3 else Color("2f4a2a"),
						Vector3(-0.7 + i * 0.47, 0.3 + j * 0.42, 0.24), Vector3(PI / 2, 0, 0))
		"vine_arch":
			for x in [-1.3, 1.3]:
				_p(r, _box(0.15, 2.6, 0.15), WOOD, Vector3(x, 1.3, 0))
			_p(r, _box(3.0, 0.15, 0.5), WOOD, Vector3(0, 2.6, 0))
			for i in 9:
				_p(r, _sph(0.28), Color("4f8a3a"), Vector3(-1.4 + i * 0.35, 2.7 + randf() * 0.15, randf_range(-0.15, 0.15)))
				if i % 2 == 0:
					_p(r, _sph(0.1), Color("6a2a6a"), Vector3(-1.4 + i * 0.35, 2.4, 0.1), Vector3.ZERO, Vector3(1, 1.6, 1))
			for x in [-1.3, 1.3]:
				for y in [0.8, 1.5]:
					_p(r, _sph(0.2), Color("4f8a3a"), Vector3(x, y, 0.05))
		"vespa":
			var mint := Color("8fd8c4")
			_p(r, _box(0.5, 0.5, 1.4), mint, Vector3(0, 0.6, -0.1))
			_p(r, _box(0.45, 0.2, 0.7), Color("6b4428"), Vector3(0, 0.95, -0.25))
			_p(r, _box(0.4, 0.9, 0.2), mint, Vector3(0, 0.85, 0.6), Vector3(-0.2, 0, 0))
			_p(r, _cyl(0.03, 0.03, 0.7), Color("cccccc"), Vector3(0, 1.35, 0.68), Vector3(0, 0, PI / 2), Vector3.ONE, true)
			_p(r, _sph(0.1), Color("fff6d8"), Vector3(0, 1.25, 0.78))
			for z in [-0.6, 0.65]:
				_p(r, _cyl(0.25, 0.25, 0.15), Color("1c1c1c"), Vector3(0, 0.25, z), Vector3(0, 0, PI / 2))
			r.rotation.y = 0.0
		"pizza_oven":
			var brick := Color("b5573a")
			_p(r, _box(2.2, 0.9, 2.0), Color("8a8a84"), Vector3(0, 0.45, 0))
			_p(r, _sph(1.0), brick, Vector3(0, 0.9, 0), Vector3.ZERO, Vector3(1, 0.85, 0.95))
			_p(r, _box(0.7, 0.55, 0.3), Color("1c1210"), Vector3(0, 1.25, 0.85))
			_glowing(r, _sph(0.22), Color("ff8a2a"), Vector3(0, 1.15, 0.8), glows)
			_p(r, _cyl(0.15, 0.18, 0.9), brick.darkened(0.2), Vector3(0.3, 2.0, -0.3))
			_light(r, Vector3(0, 1.4, 1.4), Color("ff9a4a"), glows, 5.0, 1.4)
		"plate_rack":
			_p(r, _box(2.0, 0.08, 0.3), WOOD, Vector3(0, 1.9, 0.15))
			_p(r, _box(2.0, 0.08, 0.3), WOOD, Vector3(0, 2.55, 0.15))
			var cols := [Color("2f6fd0"), Color("f3d34a"), Color("e2574c"), Color("4f9a45"), Color("ffffff")]
			for row in 2:
				for k in 5:
					_p(r, _cyl(0.17, 0.17, 0.03), cols[(k + row) % cols.size()], Vector3(-0.8 + k * 0.4, 2.12 + row * 0.65, 0.08), Vector3(PI / 2.3, 0, 0))
		# ---------------------------------------------------------- french
		"lavender":
			_p(r, _cyl(0.3, 0.24, 0.45), Color("d9cdb4"), Vector3(0, 0.22, 0))
			for i in 9:
				var a := i * TAU / 9.0
				var x := cos(a) * 0.18
				var z := sin(a) * 0.18
				_p(r, _cyl(0.015, 0.015, 0.5), Color("6b8f4a"), Vector3(x, 0.7, z))
				_p(r, _cyl(0.04, 0.05, 0.22), Color("8e6ad0"), Vector3(x, 1.0, z))
		"easel_menu":
			for x in [-0.35, 0.35]:
				_p(r, _box(0.06, 1.6, 0.06), WOOD, Vector3(x, 0.8, 0.1), Vector3(-0.12, 0, 0))
			_p(r, _box(0.06, 1.5, 0.06), WOOD, Vector3(0, 0.75, -0.25), Vector3(0.25, 0, 0))
			_p(r, _box(0.8, 1.0, 0.05), Color("2d3a33"), Vector3(0, 1.1, 0.15), Vector3(-0.12, 0, 0))
			for k in 4:
				_p(r, _box(0.5 - k * 0.07, 0.03, 0.02), WHITE, Vector3(0, 1.4 - k * 0.18, 0.2), Vector3(-0.12, 0, 0))
		"paris_lamp":
			var green := Color("2f4f3f")
			_p(r, _cyl(0.06, 0.1, 2.8), green, Vector3(0, 1.4, 0))
			_p(r, _cyl(0.22, 0.3, 0.3), green, Vector3(0, 0.15, 0))
			_glowing(r, _cyl(0.22, 0.12, 0.45), Color("fff1c1"), Vector3(0, 3.0, 0), glows)
			_p(r, _cyl(0.05, 0.28, 0.18), green, Vector3(0, 3.3, 0))
			_light(r, Vector3(0, 2.8, 0), Color("ffd8a0"), glows, 6.0, 1.4)
		"macaron_case":
			_p(r, _box(1.6, 0.9, 0.8), Color("f3dbe4"), Vector3(0, 0.45, 0))
			_p(r, _box(1.5, 0.5, 0.7), Color("dff1f5"), Vector3(0, 1.15, 0))
			var macs := [Color("ff9ec4"), Color("9ee6c9"), Color("ffd27a"), Color("b9a4f0"), Color("9ecbff")]
			for k in 10:
				_p(r, _cyl(0.1, 0.1, 0.08), macs[k % macs.size()], Vector3(-0.56 + (k % 5) * 0.28, 1.0 + (k / 5) * 0.2, 0.05))
		"eiffel":
			var iron := Color("6b5a44")
			_p(r, _box(0.8, 0.12, 0.8), Color("d9cdb4"), Vector3(0, 0.06, 0))
			for x in [-0.28, 0.28]:
				for z in [-0.28, 0.28]:
					_p(r, _box(0.07, 1.1, 0.07), iron, Vector3(x * 0.75, 0.6, z * 0.75), Vector3(-z * 0.5, 0, x * 0.5))
			_p(r, _box(0.5, 0.06, 0.5), iron, Vector3(0, 1.1, 0))
			_p(r, _cyl(0.04, 0.16, 1.2), iron, Vector3(0, 1.75, 0))
			_p(r, _cyl(0.01, 0.04, 0.4), iron, Vector3(0, 2.55, 0))
		"flower_cart":
			_p(r, _box(2.0, 0.6, 1.0), Color("5a8fd8"), Vector3(0, 0.75, 0))
			for x in [-0.8, 0.8]:
				_p(r, _cyl(0.35, 0.35, 0.08), DARK_WOOD, Vector3(x, 0.35, 0.55), Vector3(PI / 2, 0, 0))
			for i in 14:
				_p(r, _sph(0.14), Decor.FLOWER_COLORS.pick_random(), Vector3(-0.85 + (i % 7) * 0.28, 1.15 + (i / 7) * 0.12, -0.25 + (i / 7) * 0.4))
			_p(r, _box(0.06, 1.2, 0.06), WOOD, Vector3(1.05, 1.0, 0))
			_p(r, _cyl(0.05, 1.0, 0.4), Color("ffffff"), Vector3(0, 2.1, 0))
		"rug_runner":
			_p(r, _box(3.4, 0.02, 1.2), Color("5a8fd8"), Vector3(0, 0.01, 0))
			for z in [-0.35, 0.0, 0.35]:
				_p(r, _box(3.4, 0.025, 0.12), WHITE, Vector3(0, 0.012, z))
		"mirror":
			_p(r, _box(1.1, 1.5, 0.08), GOLD, Vector3(0, 2.2, 0.04), Vector3.ZERO, Vector3.ONE, true)
			var glass := _p(r, _box(0.9, 1.3, 0.09), Color("cfe6f0"), Vector3(0, 2.2, 0.05), Vector3.ZERO, Vector3.ONE, true)
			glass.material_override.metallic = 0.9
			_p(r, _sph(0.14), GOLD, Vector3(0, 3.0, 0.08), Vector3.ZERO, Vector3(1.4, 1, 0.4), true)
	return r


static func _candelabra(r: Node3D, base: Vector3, glows: Array) -> void:
	_p(r, _cyl(0.04, 0.12, 0.45), GOLD, base + Vector3(0, 0.22, 0), Vector3.ZERO, Vector3.ONE, true)
	for x in [-0.22, 0.0, 0.22]:
		_p(r, _cyl(0.03, 0.03, 0.22), WHITE, base + Vector3(x, 0.55, 0))
		_glowing(r, _sph(0.035), Color("ffcf6a"), base + Vector3(x, 0.69, 0), glows)
	_p(r, _box(0.5, 0.03, 0.03), GOLD, base + Vector3(0, 0.44, 0), Vector3.ZERO, Vector3.ONE, true)


static func _framed_art(main, r: Node3D, frame: String, size: Vector2, pal: Array) -> void:
	var f := _kay(main, FB + frame + ".gltf", r, Vector3(0, 2.2, 0))
	_p(f, _box(size.x, size.y, 0.02), pal[2], Vector3(0, 0, 0.16))
	_p(f, _box(size.x, size.y * 0.38, 0.025), pal[0], Vector3(0, -size.y * 0.31, 0.165))
	_p(f, _sph(size.x * 0.2), pal[1], Vector3(size.x * 0.18, size.y * 0.15, 0.16), Vector3.ZERO, Vector3(1, 1, 0.1))


# ------------------------------------------------------------------- food
## Models for the themed dishes (placed on a plate by main.make_plate).
static func food(id: String) -> Node3D:
	var r := Node3D.new()
	match id:
		"sushi":
			for k in 5:
				var x := -0.28 + k * 0.14
				_p(r, _box(0.11, 0.08, 0.2), WHITE, Vector3(x, 0.05, 0))
				_p(r, _box(0.12, 0.04, 0.22), Color("f2785a") if k % 2 == 0 else Color("e8482c"), Vector3(x, 0.11, 0))
			_p(r, _sph(0.06), Color("8fc04a"), Vector3(0.3, 0.05, 0.15))
		"ramen":
			_p(r, _cyl(0.32, 0.2, 0.26), Color("d1402f"), Vector3(0, 0.13, 0))
			_p(r, _cyl(0.29, 0.29, 0.02), Color("e8b05a"), Vector3(0, 0.24, 0))
			_p(r, _sph(0.08), WHITE, Vector3(0.1, 0.27, 0.05), Vector3.ZERO, Vector3(1, 0.6, 1))
			_p(r, _sph(0.045), Color("ffb020"), Vector3(0.1, 0.3, 0.05))
			_p(r, _box(0.15, 0.02, 0.1), Color("2f4a2a"), Vector3(-0.1, 0.26, -0.08))
			for k in 2:
				_p(r, _cyl(0.012, 0.012, 0.5), DARK_WOOD, Vector3(-0.15 + k * 0.05, 0.4, 0.1), Vector3(0, 0, 1.1))
		"pizza":
			_p(r, _cyl(0.4, 0.4, 0.05), Color("e3b06a"), Vector3(0, 0.03, 0))
			_p(r, _cyl(0.35, 0.35, 0.02), Color("d1402f"), Vector3(0, 0.06, 0))
			for k in 6:
				_p(r, _cyl(0.07, 0.07, 0.02), Color("fff3c8"), Vector3(cos(k) * 0.2, 0.075, sin(k * 1.3) * 0.2))
			for k in 3:
				_p(r, _box(0.06, 0.01, 0.04), Color("3f8a3a"), Vector3(cos(k * 2.1) * 0.12, 0.09, sin(k * 2.1) * 0.12))
		"pasta":
			_p(r, _sph(0.26), Color("f2d06b"), Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
			_p(r, _sph(0.14), Color("d1402f"), Vector3(0, 0.15, 0), Vector3.ZERO, Vector3(1, 0.45, 1))
			_p(r, _box(0.08, 0.02, 0.05), Color("3f8a3a"), Vector3(0.03, 0.2, 0))
		"croissant":
			for k in 3:
				_p(r, _sph(0.11 - abs(k - 1) * 0.02), Color("d99a45"), Vector3(-0.15 + k * 0.15, 0.07, abs(k - 1) * 0.08), Vector3.ZERO, Vector3(1, 0.8, 1.3))
			_p(r, _cyl(0.1, 0.08, 0.14), WHITE, Vector3(0.28, 0.07, -0.18))
			_p(r, _cyl(0.085, 0.085, 0.01), Color("6b4428"), Vector3(0.28, 0.14, -0.18))
		"crepe":
			_p(r, _box(0.5, 0.05, 0.3), Color("e8c27a"), Vector3(0, 0.03, 0), Vector3(0, 0.3, 0))
			_p(r, _box(0.4, 0.03, 0.2), Color("e8c27a").darkened(0.1), Vector3(0, 0.07, 0.02), Vector3(0, 0.3, 0))
			for k in 3:
				_p(r, _sph(0.05), Color("d9283a"), Vector3(-0.1 + k * 0.1, 0.1, 0))
		"tea":
			_p(r, _cyl(0.02, 0.02, 0.5), GOLD, Vector3(0, 0.25, 0), Vector3.ZERO, Vector3.ONE, true)
			for k in 3:
				var y := 0.08 + k * 0.17
				var rad := 0.3 - k * 0.07
				_p(r, _cyl(rad, rad, 0.02), WHITE, Vector3(0, y, 0))
				for c in 3:
					var a := c * TAU / 3.0 + k
					_p(r, _box(0.08, 0.06, 0.08), [Color("ff9ec4"), Color("ffd27a"), Color("9ee6c9")][c], Vector3(cos(a) * rad * 0.6, y + 0.04, sin(a) * rad * 0.6))
	return r
