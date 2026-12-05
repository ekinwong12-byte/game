class_name FoodHall
extends RefCounted
## The Seaside Cafe's Boardwalk Food Hall: six themed stalls along the back of the court (where
## the main restaurant's Hawker Court has its three Sarawak stalls). Each stall keeps the same
## footprint (about 3 m wide, standing in the back strip of the court), so tables, paths and
## self-service seating are exactly as before.
##   Sarawak         - dark carved wood, an attap roof, a hornbill, rattan lamps, laksa and kolo mee
##   Japanese        - a tiled roof, noren curtains, paper lanterns, a sushi case and ramen
##   Italian         - stone walls, a terracotta roof with ivy, a wood-fired pizza oven, wine
##   French          - a striped awning, gold trim, a pastry case, baguettes, lavender
##   Dessert & Drinks- pastel pink, scallop tiles, globe lamps, cakes, juice dispensers, coffee
##   Grill           - black iron and dark wood, pendant lamps, a smoking grill, barrels
## Every stall is built from small primitive pieces and then baked: pieces with plain colours are
## merged into one vertex-coloured mesh, and the textured ones into one mesh per texture, so a
## stall draws in a handful of calls (works the same on the GL Compatibility renderer and web).

const DIR := "res://assets/foodhall/"
const STALLS := ["sarawak", "japanese", "italian", "french", "dessert", "grill"]
const WIDTH := 3.0
const GAP := 0.3

static var _mats := {}


# ------------------------------------------------------------------ building the hall
## Builds the six stalls into root along the back of the court rect r.
static func build(game, root: Node3D, r: Rect2) -> void:
	var x0 := r.position.x + (r.size.x - (WIDTH * 6.0 + GAP * 5.0)) * 0.5 + WIDTH * 0.5
	for i in STALLS.size():
		var s := Node3D.new()
		root.add_child(s)
		s.position = Vector3(x0 + i * (WIDTH + GAP), 0, r.position.y + 1.3)
		var id: String = STALLS[i]
		match id:
			"sarawak": _sarawak(s)
			"japanese": _japanese(s)
			"italian": _italian(s)
			"french": _french(s)
			"dessert": _dessert(s)
			"grill": _grill(s)
		bake(s)
		# a warm light inside each stall after dark (off by day: Main lights the _glows at night)
		var light := OmniLight3D.new()
		light.light_color = Color("ffc890")
		light.omni_range = 3.6
		light.light_energy = 0.0
		s.add_child(light)
		light.position = Vector3(0, 2.2, 0.4)
		game._glows.append({"light": light, "max": 0.9})
		# the stall's cook, behind the counter
		game.extras._person("foodhall_" + id, "chefs", s.global_position + Vector3(0, 0, -0.72), 0.0)


# ------------------------------------------------------------------ materials
static func col(c: Color, rough := 0.85, cull := true) -> StandardMaterial3D:
	return Sarawak._col(c, cull, rough)


static func tex(file: String, uv := Vector3.ONE, alpha := false, tint := Color.WHITE, two_sided := false) -> StandardMaterial3D:
	var key := "t" + file + str(uv) + str(alpha) + tint.to_html() + str(two_sided)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(DIR + file) if ResourceLoader.exists(DIR + file) else load(Sarawak.DIR + file)
	m.albedo_color = tint
	m.uv1_scale = uv
	m.roughness = 0.85
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


static func glow(c: Color, energy := 1.8) -> StandardMaterial3D:
	var key := "g" + c.to_html() + str(energy)
	if not _mats.has(key):
		_mats[key] = Zones._glow_mat(c, energy)
	return _mats[key]


static func glass() -> StandardMaterial3D:
	if not _mats.has("glass"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.85, 0.95, 1.0, 0.22)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic = 0.2
		_mats["glass"] = m
	return _mats["glass"]


static func liquid(c: Color) -> StandardMaterial3D:
	var key := "l" + c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c.r, c.g, c.b, 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.35
		m.roughness = 0.2
		_mats[key] = m
	return _mats[key]


# ------------------------------------------------------------------ little builders
static func m(p: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	return Sarawak._mesh(p, mesh, mat, pos, rot, scl)


static func box(p: Node3D, size: Vector3, c, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return m(p, Sarawak._box(size.x, size.y, size.z), c if c is Material else col(c), pos, rot)


static func cyl(p: Node3D, top: float, bottom: float, h: float, c, pos: Vector3, seg := 10, rot := Vector3.ZERO) -> MeshInstance3D:
	return m(p, Sarawak._cyl(top, bottom, h, seg), c if c is Material else col(c), pos, rot)


static func ball(p: Node3D, r: float, c, pos: Vector3, scl := Vector3.ONE, seg := 8) -> MeshInstance3D:
	return m(p, Sarawak._ball(r, seg), c if c is Material else col(c), pos, Vector3.ZERO, scl)


static func quad(p: Node3D, size: Vector2, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	return m(p, q, mat, pos, rot)


static func node(p: Node3D, pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	p.add_child(n)
	n.position = pos
	n.rotation = rot
	return n


## The parts every stall has: a raised floor, back and side walls, a counter with a decorated
## front, a glass display case, a shelf of goods and a chalkboard menu.
static func shell(s: Node3D, wall, front: Material, top, floor_c, case_w := 1.6) -> void:
	box(s, Vector3(WIDTH + 0.1, 0.1, 1.95), floor_c, Vector3(0, 0.05, -0.3))
	box(s, Vector3(WIDTH, 2.7, 0.1), wall, Vector3(0, 1.35, -1.25))
	for x in [-1.0, 1.0]:
		box(s, Vector3(0.1, 2.7, 0.8), wall, Vector3(x * (WIDTH * 0.5 - 0.05), 1.35, -0.85))
	box(s, Vector3(WIDTH - 0.1, 0.92, 0.6), top, Vector3(0, 0.46, 0.1))
	quad(s, Vector2(WIDTH - 0.18, 0.78), front, Vector3(0, 0.47, 0.405))
	box(s, Vector3(WIDTH + 0.02, 0.07, 0.74), top, Vector3(0, 0.955, 0.1))
	box(s, Vector3(WIDTH, 0.06, 0.08), Color("2a1c12"), Vector3(0, 0.04, 0.4))   # kick plate
	# the display case: a glass box on a base, with a light strip
	box(s, Vector3(case_w, 0.06, 0.52), Color("d8d2c8"), Vector3(-0.35, 1.02, 0.12))
	box(s, Vector3(case_w, 0.42, 0.5), glass(), Vector3(-0.35, 1.26, 0.12))
	box(s, Vector3(case_w, 0.03, 0.52), Color("d8d2c8"), Vector3(-0.35, 1.48, 0.12))
	box(s, Vector3(case_w - 0.1, 0.02, 0.04), glow(Color("fff0c8"), 1.2), Vector3(-0.35, 1.455, 0.32))


static func chalkboard(s: Node3D, id: String, pos: Vector3, size := Vector2(0.62, 0.78)) -> void:
	quad(s, size, tex("chalk_%s.png" % id), pos)


static func sign_board(s: Node3D, id: String, size: Vector2, pos: Vector3, tilt := -0.35) -> void:
	quad(s, size, tex("sign_%s.png" % id, Vector3.ONE, true), pos, Vector3(tilt, 0, 0))


static func shelf(s: Node3D, x: float, w: float, ys: Array, c) -> void:
	for y in ys:
		box(s, Vector3(w, 0.04, 0.28), c, Vector3(x, y, -1.07))
		for sx in [-1.0, 1.0]:
			box(s, Vector3(0.03, 0.1, 0.24), c, Vector3(x + sx * (w * 0.5 - 0.08), y - 0.06, -1.07))


static func bottles(s: Node3D, x: float, y: float, n: int, cols: Array, spacing := 0.13, h := 0.3) -> void:
	for k in n:
		var c: Color = cols[k % cols.size()]
		var bx := x + (k - (n - 1) * 0.5) * spacing
		cyl(s, 0.045, 0.045, h * 0.7, c, Vector3(bx, y + h * 0.35, -1.08), 8)
		cyl(s, 0.016, 0.04, h * 0.3, c, Vector3(bx, y + h * 0.85, -1.08), 6)


static func jars(s: Node3D, x: float, y: float, n: int, cols: Array, spacing := 0.15) -> void:
	for k in n:
		var bx := x + (k - (n - 1) * 0.5) * spacing
		cyl(s, 0.055, 0.055, 0.16, glass(), Vector3(bx, y + 0.08, -1.08), 8)
		cyl(s, 0.048, 0.048, 0.11, cols[k % cols.size()], Vector3(bx, y + 0.06, -1.08), 8)
		cyl(s, 0.058, 0.058, 0.03, Color("c8a060"), Vector3(bx, y + 0.175, -1.08), 8)


static func bowl_stack(s: Node3D, pos: Vector3, n: int, c := Color("f6f2ea")) -> void:
	for k in n:
		cyl(s, 0.12, 0.08, 0.06, c, pos + Vector3(0, 0.03 + k * 0.055, 0), 10)


static func pot_plant(s: Node3D, pos: Vector3, pot_c: Color, kind: String, scl := 1.0) -> void:
	var p := node(s, pos)
	p.scale = Vector3.ONE * scl
	cyl(p, 0.26, 0.2, 0.42, pot_c, Vector3(0, 0.21, 0), 12)
	cyl(p, 0.28, 0.28, 0.05, pot_c.darkened(0.15), Vector3(0, 0.42, 0), 12)
	match kind:
		"banana":
			Sarawak.banana(p, Vector3(0, 0.4, 0))
		"hibiscus":
			Sarawak.hibiscus(p, Vector3(0, 0.4, 0))
		"lemon":
			cyl(p, 0.04, 0.06, 0.8, Color("6a4a2a"), Vector3(0, 0.8, 0), 6)
			ball(p, 0.42, Color("3f7f34"), Vector3(0, 1.35, 0), Vector3(1, 0.85, 1))
			for k in 9:
				var a := k * 2.4
				ball(p, 0.07, Color("f6d23a"), Vector3(cos(a) * 0.36, 1.2 + (k % 3) * 0.14, sin(a) * 0.3 + 0.1), Vector3.ONE, 6)
		"blossom":
			cyl(p, 0.03, 0.05, 0.9, Color("5a3a2a"), Vector3(0, 0.85, 0), 6, Vector3(0, 0, 0.15))
			cyl(p, 0.02, 0.03, 0.5, Color("5a3a2a"), Vector3(0.18, 1.2, 0), 6, Vector3(0, 0, -0.6))
			for k in 11:
				var a := k * 2.1
				ball(p, 0.13 + 0.03 * (k % 3), Color("f6b8cc") if k % 3 else Color("fbd8e4"),
					Vector3(cos(a) * 0.3, 1.25 + 0.12 * sin(k * 1.3), sin(a) * 0.22), Vector3.ONE, 6)
		"lavender":
			for k in 16:
				var a := k * 2.4
				var rr := 0.05 + 0.012 * k
				cyl(p, 0.008, 0.008, 0.45, Color("5a8a4a"), Vector3(cos(a) * rr, 0.62, sin(a) * rr), 4, Vector3(sin(a) * 0.25, 0, cos(a) * 0.25))
				cyl(p, 0.025, 0.025, 0.16, Color("8a6ad0"), Vector3(cos(a) * rr * 1.6, 0.9, sin(a) * rr * 1.6), 5, Vector3(sin(a) * 0.25, 0, cos(a) * 0.25))
		"hydrangea":
			ball(p, 0.3, Color("4a8a4a"), Vector3(0, 0.62, 0), Vector3(1, 0.7, 1))
			for k in 6:
				var a := k * TAU / 6.0
				ball(p, 0.14, Color("8aa0f0") if k % 2 else Color("b08ae0"), Vector3(cos(a) * 0.17, 0.75 + 0.05 * (k % 2), sin(a) * 0.17), Vector3.ONE, 6)
		"herbs":
			for k in 7:
				var a := k * 0.9
				ball(p, 0.12, Color("4a9a3a") if k % 2 else Color("3a7a2e"), Vector3(cos(a) * 0.14, 0.55 + 0.05 * (k % 3), sin(a) * 0.14), Vector3.ONE, 6)
			for k in 4:
				ball(p, 0.05, Color("e0402a"), Vector3(-0.12 + k * 0.08, 0.64, 0.16), Vector3.ONE, 6)
		_:   # a leafy bush
			for k in 6:
				var a := k * TAU / 6.0
				ball(p, 0.18, Color("3f8a3a") if k % 2 else Color("57a046"), Vector3(cos(a) * 0.14, 0.6 + 0.08 * (k % 2), sin(a) * 0.14), Vector3.ONE, 6)


static func ivy(s: Node3D, a: Vector3, b: Vector3, n: int, drop := 0.6) -> void:
	for k in n:
		var t := (k + 0.5) / n
		var p := a.lerp(b, t)
		ball(s, 0.07 + 0.025 * (k % 3), Color("3f8a3a") if k % 2 else Color("5aa048"), p, Vector3(1.3, 0.8, 0.8), 6)
		if k % 2 == 0:   # a trailing strand
			var h := drop * (0.4 + 0.6 * fmod(k * 0.37, 1.0))
			box(s, Vector3(0.05, h, 0.05), Color("4a9a3a"), p + Vector3(0.03, -h * 0.5, 0.05))
			ball(s, 0.045, Color("5aa048"), p + Vector3(0.03, -h, 0.05), Vector3.ONE, 5)


static func steam(s: Node3D, at: Vector3, width: float, smoky := false) -> void:
	var p := CPUParticles3D.new()
	p.amount = 8
	p.lifetime = 1.6
	p.mesh = Sarawak._ball(0.07 if not smoky else 0.1, 6)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.95, 0.95, 0.95, 0.35) if not smoky else Color(0.7, 0.68, 0.66, 0.35)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = sm
	p.direction = Vector3.UP
	p.spread = 15
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.6
	p.gravity = Vector3.ZERO
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(width, 0.02, 0.1)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.6
	p.position = at
	s.add_child(p)


static func hanging_lamp(s: Node3D, pos: Vector3, shade: Color, kind := "dome") -> void:
	box(s, Vector3(0.015, 2.7 - pos.y, 0.015), Color("2a2a2a"), Vector3(pos.x, (2.7 + pos.y) * 0.5, pos.z))
	match kind:
		"dome":
			cyl(s, 0.04, 0.2, 0.2, col(shade, 0.4), pos, 14)
			cyl(s, 0.17, 0.17, 0.02, glow(Color("ffe2a8"), 2.2), pos + Vector3(0, -0.1, 0), 14)
		"globe":
			ball(s, 0.13, glow(Color("fff1d0"), 1.6), pos, Vector3.ONE, 12)
			cyl(s, 0.04, 0.04, 0.05, Color("c8a060"), pos + Vector3(0, 0.14, 0), 8)
		"rattan":
			cyl(s, 0.06, 0.24, 0.26, col(shade, 0.9, false), pos, 12)
			ball(s, 0.08, glow(Color("ffd890"), 2.0), pos + Vector3(0, -0.08, 0), Vector3.ONE, 8)


static func _lifebuoy_at(root: Node3D, at: Vector3, yaw := 0.0) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.16
	ring.outer_radius = 0.27
	ring.rings = 12
	ring.ring_segments = 6
	m(root, ring, col(Color("f06a3a")), at, Vector3(PI / 2, yaw, 0))
	for k in 4:
		var a := k * PI / 2 + PI / 4
		box(root, Vector3(0.1, 0.12, 0.12), Color("fbf6ea"), at + Vector3(cos(a) * 0.215, sin(a) * 0.215, 0.0), Vector3(0, yaw, 0))


static func post(s: Node3D, x: float, z: float, h: float, c, w := 0.12) -> void:
	box(s, Vector3(w, h, w), c, Vector3(x, h * 0.5, z))


# ------------------------------------------------------------------ 1. Sarawak
static func _sarawak(s: Node3D) -> void:
	var dark := Color("3e2312")
	var wood := Color("6a3c1e")
	shell(s, tex("planks.png", Vector3(2, 2, 1), false, Color(0.85, 0.72, 0.62)), tex("carved.png", Vector3(2, 1, 1)), dark, dark)
	for x in [-1.48, 1.48]:
		post(s, x, 0.45, 2.75, wood, 0.14)
		box(s, Vector3(0.18, 0.18, 0.18), Color("e2b04a"), Vector3(x, 0.92, 0.45))   # gold collars
	box(s, Vector3(WIDTH + 0.2, 0.2, 0.16), tex("carved.png", Vector3(3, 0.6, 1)), Vector3(0, 2.62, 0.47))   # carved fascia
	# attap roof, gable to the front, with crossed horns at the ends
	var roof := node(s, Vector3(0, 2.72, -0.42), Vector3(0, PI / 2, 0))
	m(roof, Sarawak._prism(2.15, WIDTH + 0.55, 0.95), Sarawak._tex_mat("attap.png", Vector3(2, 2, 1), false), Vector3.ZERO)
	box(roof, Vector3(2.25, 0.1, 0.1), dark, Vector3(0, 0.95, 0))
	for side in [-1.0, 1.0]:
		box(s, Vector3(0.08, 1.2, 0.08), dark, Vector3(0, 3.75, 0.62), Vector3(0, 0, side * 1.0))
	sign_board(s, "sarawak", Vector2(2.5, 0.78), Vector3(0, 3.02, 0.62))
	Sarawak.hornbill(s, Vector3(1.12, 3.32, 0.6), 0.5, -0.5)
	for x in [-0.75, 0.75]:
		hanging_lamp(s, Vector3(x, 2.18, -0.2), Color("c89a58"), "rattan")
	# shelves: bowls and jars of sambal and kaya
	shelf(s, -0.55, 1.7, [1.45, 1.95], wood)
	for k in 4:
		bowl_stack(s, Vector3(-1.2 + k * 0.42, 1.47, -1.08), 2 + k % 2)
	jars(s, -0.55, 1.97, 7, [Color("c8321f"), Color("e09a1c"), Color("6a8a2a")])
	chalkboard(s, "sarawak", Vector3(0.95, 1.75, -1.19))
	# laksa bowls and kolo mee in the case
	for k in 4:
		var b := node(s, Vector3(-0.92 + k * 0.38, 1.06, 0.12))
		cyl(b, 0.15, 0.1, 0.1, Color("f6f2ea"), Vector3(0, 0.05, 0), 12)
		if k % 2 == 0:
			cyl(b, 0.13, 0.13, 0.02, Color("e0601e"), Vector3(0, 0.09, 0), 12)
			ball(b, 0.035, Color("ff8a6a"), Vector3(0.05, 0.1, 0.03), Vector3(1.5, 0.7, 1))
			ball(b, 0.035, Color("fff8e8"), Vector3(-0.04, 0.1, -0.03), Vector3(1, 0.5, 1))
		else:
			ball(b, 0.11, Color("f2d27a"), Vector3(0, 0.09, 0), Vector3(1, 0.45, 1))
			box(b, Vector3(0.09, 0.02, 0.04), Color("c8323a"), Vector3(0.02, 0.13, 0))
	# the laksa pot steaming at the end of the counter
	cyl(s, 0.22, 0.2, 0.32, col(Color("b8bcc2"), 0.3), Vector3(0.95, 1.15, 0.1), 14)
	cyl(s, 0.2, 0.2, 0.02, Color("c8501e"), Vector3(0.95, 1.31, 0.1), 14)
	steam(s, Vector3(0.95, 1.38, 0.1), 0.15)
	cyl(s, 0.06, 0.05, 0.12, Color("c8321f"), Vector3(0.55, 1.05, 0.25), 8)
	# a terendak sun hat hung on the side wall, banana and hibiscus by the posts
	cyl(s, 0.02, 0.32, 0.12, tex("motif.png"), Vector3(-1.39, 1.85, -0.65), 16, Vector3(0, 0, PI / 2))
	pot_plant(s, Vector3(-1.3, 0, 0.8), Color("8a4a2a"), "banana", 0.55)
	pot_plant(s, Vector3(1.3, 0, 0.8), Color("8a4a2a"), "hibiscus", 0.5)


# ------------------------------------------------------------------ 2. Japanese
static func _japanese(s: Node3D) -> void:
	var wood := Color("8a5a32")
	var dark := Color("3a2414")
	shell(s, Color("d8b88a"), tex("slats.png", Vector3(1.5, 1, 1)), Color("c8955a"), Color("5a3a22"))
	for x in [-1.48, 1.48]:
		post(s, x, 0.45, 2.6, dark, 0.13)
	box(s, Vector3(WIDTH + 0.2, 0.16, 0.16), dark, Vector3(0, 2.55, 0.45))
	# a tiled roof with up-turned eaves
	var roof := node(s, Vector3(0, 2.62, -0.4), Vector3(0, PI / 2, 0))
	m(roof, Sarawak._prism(2.3, WIDTH + 0.7, 0.75), tex("jp_roof.png", Vector3(1, 1, 1), false, Color.WHITE, true), Vector3.ZERO)
	box(roof, Vector3(2.4, 0.12, 0.14), Color("1c2230"), Vector3(0, 0.76, 0))
	for side in [-1.0, 1.0]:
		box(s, Vector3(0.2, 0.08, 0.12), Color("1c2230"), Vector3(side * (WIDTH * 0.5 + 0.38), 2.7, 0.72), Vector3(0, 0, side * 0.5))
	sign_board(s, "japanese", Vector2(2.3, 0.72), Vector3(0, 3.02, 0.6), -0.3)
	# noren curtains under the eave, in four panels
	for k in 4:
		quad(s, Vector2(0.62, 0.5), tex("noren.png", Vector3(0.5, 1, 1)), Vector3(-0.99 + k * 0.66, 2.2, 0.5))
	box(s, Vector3(WIDTH - 0.2, 0.03, 0.03), Color("8a6a48"), Vector3(0, 2.46, 0.5))
	# paper lanterns on the posts
	for x in [-1.48, 1.48]:
		cyl(s, 0.15, 0.15, 0.36, glow(Color("fff6e4"), 1.3), Vector3(x, 1.95, 0.62), 12)
		for y in [1.76, 2.14]:
			cyl(s, 0.12, 0.12, 0.04, Color("2a1c14"), Vector3(x, y, 0.62), 10)
		box(s, Vector3(0.12, 0.12, 0.01), Color("d42a1e"), Vector3(x, 1.95, 0.775))
	# shelves: sake bottles, tea cups, a maneki-neko
	shelf(s, -0.55, 1.7, [1.45, 1.95], wood)
	bottles(s, -0.55, 1.47, 9, [Color("f4f1ea"), Color("3a6a3a"), Color("f4f1ea"), Color("8a2a2a")], 0.17, 0.32)
	for k in 6:
		cyl(s, 0.05, 0.04, 0.07, Color("e8e0d0") if k % 2 else Color("3a4a6a"), Vector3(-1.2 + k * 0.2, 2.0, -1.08), 8)
	var cat := node(s, Vector3(0.05, 1.97, -1.06))
	ball(cat, 0.08, Color("fbf6ea"), Vector3(0, 0.08, 0), Vector3(1, 1.1, 0.9))
	ball(cat, 0.07, Color("fbf6ea"), Vector3(0, 0.2, 0))
	box(cat, Vector3(0.03, 0.08, 0.03), Color("fbf6ea"), Vector3(0.07, 0.25, 0.01), Vector3(0, 0, -0.3))
	chalkboard(s, "japanese", Vector3(0.95, 1.75, -1.19))
	# sushi in the case: nigiri rows
	var fish := [Color("ff8a5a"), Color("c8202a"), Color("f6d24a"), Color("fbf0e8")]
	for row in 2:
		for k in 6:
			var p := Vector3(-0.98 + k * 0.25, 1.09, 0.02 + row * 0.2)
			box(s, Vector3(0.14, 0.05, 0.07), Color("fbfaf4"), p)
			box(s, Vector3(0.16, 0.025, 0.08), fish[(k + row) % 4], p + Vector3(0, 0.035, 0))
	# ramen bowls and a stockpot
	for k in 2:
		var b := node(s, Vector3(0.6 + k * 0.32, 1.0, 0.25))
		cyl(b, 0.13, 0.08, 0.1, Color("1c1814"), Vector3(0, 0.05, 0), 12)
		cyl(b, 0.115, 0.115, 0.02, Color("e8c088"), Vector3(0, 0.09, 0), 12)
		ball(b, 0.035, Color("fff8e8"), Vector3(0.04, 0.1, 0.02), Vector3(1, 0.5, 1))
		box(b, Vector3(0.07, 0.01, 0.07), Color("d8a868"), Vector3(-0.04, 0.1, -0.03))
		box(b, Vector3(0.012, 0.012, 0.3), Color("c8a060"), Vector3(0.06, 0.13, 0), Vector3(0.3, 0.2, 0))
	cyl(s, 0.2, 0.19, 0.34, col(Color("b8bcc2"), 0.3), Vector3(0.85, 0.17 + 0.96, -0.3), 14)
	steam(s, Vector3(0.85, 1.38, -0.3), 0.12)
	bowl_stack(s, Vector3(1.25, 0.99, 0.15), 4, Color("1c1814"))
	pot_plant(s, Vector3(-1.3, 0, 0.8), Color("3a3a40"), "blossom", 0.75)
	pot_plant(s, Vector3(1.3, 0, 0.8), Color("3a3a40"), "bush", 0.5)


# ------------------------------------------------------------------ 3. Italian
static func _italian(s: Node3D) -> void:
	var stone := tex("stone.png", Vector3(1.5, 1.5, 1))
	shell(s, stone, tex("grill_panel.png", Vector3(1, 1, 1), false, Color("4f7a46")), Color("f2ede2"), Color("b8a68a"), 1.4)
	box(s, Vector3(WIDTH - 0.18, 0.16, 0.02), tex("majolica.png", Vector3(6, 0.5, 1)), Vector3(0, 0.82, 0.412))
	for x in [-1.48, 1.48]:
		box(s, Vector3(0.26, 2.7, 0.26), stone, Vector3(x, 1.35, 0.42))
	box(s, Vector3(WIDTH + 0.3, 0.22, 0.3), stone, Vector3(0, 2.6, 0.42))
	# terracotta roof with ivy along the eave
	var roof := node(s, Vector3(0, 2.7, -0.4), Vector3(0, PI / 2, 0))
	m(roof, Sarawak._prism(2.25, WIDTH + 0.6, 0.7), tex("terracotta.png", Vector3(2, 2, 1), false, Color.WHITE, true), Vector3.ZERO)
	box(roof, Vector3(2.35, 0.1, 0.14), Color("9a4424"), Vector3(0, 0.7, 0))
	ivy(s, Vector3(-1.75, 2.72, 0.62), Vector3(1.75, 2.72, 0.62), 14, 0.5)
	sign_board(s, "italian", Vector2(2.0, 0.78), Vector3(0, 3.05, 0.62), -0.3)
	# the wood-fired oven at the back right, glowing
	var oven := node(s, Vector3(0.82, 0, -0.82))
	box(oven, Vector3(1.0, 1.05, 0.7), tex("brick.png", Vector3(1, 1, 1)), Vector3(0, 0.52, 0))
	ball(oven, 0.5, tex("brick.png", Vector3(2, 1, 1)), Vector3(0, 1.05, -0.02), Vector3(1, 0.85, 0.75), 16)
	box(oven, Vector3(0.36, 0.26, 0.05), glow(Color("ff7a1e"), 2.6), Vector3(0, 1.2, 0.34))
	box(oven, Vector3(0.46, 0.06, 0.08), Color("6a4a3a"), Vector3(0, 1.36, 0.35))
	for k in 3:
		box(oven, Vector3(0.5, 0.08, 0.08), Color("8a5a35"), Vector3(0, 0.15 + k * 0.1, 0.38), Vector3(0, 0.1 * k, 0))   # firewood
	cyl(oven, 0.08, 0.1, 0.9, tex("brick.png"), Vector3(0, 1.75, -0.2), 8)
	# shelf of wine and olive oil, pasta jars; chalkboard on the left
	shelf(s, -0.12, 0.9, [1.45, 1.95], Color("7a5232"))
	bottles(s, -0.12, 1.47, 5, [Color("3a5a2a"), Color("5a1a24"), Color("3a5a2a")], 0.15, 0.34)
	bottles(s, -0.12, 1.97, 5, [Color("c8a030"), Color("5a1a24")], 0.15, 0.3)
	chalkboard(s, "italian", Vector3(-1.0, 1.75, -1.19), Vector2(0.6, 0.74))
	# pizzas in the case, pasta jars and a cheese wheel on the counter
	for k in 3:
		var p := Vector3(-0.85 + k * 0.42, 1.08, 0.12)
		cyl(s, 0.18, 0.18, 0.03, Color("e0b060"), p, 16)
		cyl(s, 0.155, 0.155, 0.01, Color("d0402a"), p + Vector3(0, 0.02, 0), 16)
		for t in 4:
			var a := t * 1.7 + k
			cyl(s, 0.035, 0.035, 0.012, Color("fbf4e0"), p + Vector3(cos(a) * 0.08, 0.03, sin(a) * 0.08), 8)
		ball(s, 0.025, Color("3a8a3a"), p + Vector3(0.03, 0.035, -0.04), Vector3(1, 0.3, 1), 5)
	for k in 3:
		var jp := Vector3(0.6 + k * 0.18, 0.99, 0.28)
		cyl(s, 0.07, 0.07, 0.3, glass(), jp + Vector3(0, 0.15, 0), 10)
		cyl(s, 0.06, 0.06, 0.24, Color("f2d27a") if k != 1 else Color("e8b050"), jp + Vector3(0, 0.12, 0), 10)
		cyl(s, 0.075, 0.075, 0.03, Color("c8a060"), jp + Vector3(0, 0.31, 0), 10)
	cyl(s, 0.17, 0.17, 0.14, Color("f2d27a"), Vector3(1.18, 1.06, 0.12), 14)
	for k in 5:
		ball(s, 0.05, Color("d42a1e"), Vector3(1.05 + (k % 3) * 0.1, 1.17 + (k / 3) * 0.06, 0.32), Vector3.ONE, 6)
	pot_plant(s, Vector3(-1.3, 0, 0.8), Color("c0603a"), "lemon", 0.7)
	pot_plant(s, Vector3(1.3, 0, 0.8), Color("c0603a"), "herbs", 0.8)


# ------------------------------------------------------------------ 4. French
static func _french(s: Node3D) -> void:
	var cream := Color("f3ead6")
	var gold := Color("c79a3a")
	shell(s, cream, tex("fleur.png", Vector3(2, 1, 1)), Color("f6f1e6"), Color("d8cdb8"), 1.6)
	box(s, Vector3(WIDTH, 0.05, 0.05), col(gold, 0.4), Vector3(0, 0.9, 0.42))
	for x in [-1.47, 1.47]:
		box(s, Vector3(0.2, 2.8, 0.2), cream, Vector3(x, 1.4, 0.42))
		box(s, Vector3(0.26, 0.08, 0.26), col(gold, 0.4), Vector3(x, 2.8, 0.42))
		box(s, Vector3(0.26, 0.1, 0.26), col(gold, 0.4), Vector3(x, 0.05, 0.42))
	# the façade over the awning, a gold cornice and the arched sign
	box(s, Vector3(WIDTH + 0.2, 0.8, 0.16), cream, Vector3(0, 3.05, 0.42))
	box(s, Vector3(WIDTH + 0.34, 0.08, 0.26), col(gold, 0.4), Vector3(0, 3.48, 0.42))
	box(s, Vector3(WIDTH + 0.2, 0.06, 1.8), col(Color("5a6a80"), 0.5), Vector3(0, 3.42, -0.42))
	for k in 7:   # zinc roof seams
		box(s, Vector3(0.03, 0.04, 1.8), col(Color("8a98aa"), 0.4), Vector3(-1.5 + k * 0.5, 3.46, -0.42))
	sign_board(s, "french", Vector2(2.45, 0.92), Vector3(0, 3.15, 0.56), -0.25)
	# navy and cream striped awning with a scalloped edge
	var n := 10
	for k in n:
		var sx := -WIDTH * 0.5 + (k + 0.5) * WIDTH / n
		var c := Color("223060") if k % 2 == 0 else Color("f6f1e6")
		box(s, Vector3(WIDTH / n, 0.04, 0.6), col(c, 0.85, false), Vector3(sx, 2.47, 0.72), Vector3(0.55, 0, 0))
		cyl(s, 0.0, WIDTH / n * 0.5, 0.13, col(c, 0.85, false), Vector3(sx, 2.25, 0.98), 3, Vector3(PI, 0, 0))
	# brass lanterns by the posts
	for x in [-1.62, 1.62]:
		box(s, Vector3(0.14, 0.22, 0.14), glow(Color("ffd890"), 1.8), Vector3(x, 2.05, 0.55))
		cyl(s, 0.0, 0.11, 0.1, col(gold, 0.4), Vector3(x, 2.21, 0.55), 4, Vector3(0, PI / 4, 0))
		box(s, Vector3(0.18, 0.03, 0.03), col(gold, 0.4), Vector3(x * 0.95, 2.28, 0.48))
	# teapots and jars on the shelves
	shelf(s, -0.55, 1.7, [1.45, 1.95], col(Color("e8dcc4")))
	for k in 4:
		var tp := Vector3(-1.2 + k * 0.42, 1.47, -1.08)
		ball(s, 0.08, Color("fbf6ea") if k % 2 else Color("8ab0d8"), tp + Vector3(0, 0.08, 0), Vector3(1, 0.85, 1))
		cyl(s, 0.01, 0.02, 0.1, Color("fbf6ea") if k % 2 else Color("8ab0d8"), tp + Vector3(0.09, 0.1, 0), 5, Vector3(0, 0, -0.9))
	jars(s, -0.55, 1.97, 7, [Color("d87a3a"), Color("c8323a"), Color("f2c040")])
	chalkboard(s, "french", Vector3(0.95, 1.75, -1.19))
	# pastries: croissants, fruit tarts, macarons, éclairs
	for k in 4:
		var c := Vector3(-0.98 + k * 0.17, 1.08, 0.02)
		for b in 3:
			ball(s, 0.04 - 0.008 * absf(b - 1), Color("d89a40"), c + Vector3((b - 1) * 0.05, 0.0, 0), Vector3(1, 0.8, 1.1), 6)
	for k in 3:
		var t := Vector3(-0.85 + k * 0.22, 1.07, 0.22)
		cyl(s, 0.08, 0.07, 0.04, Color("e0b068"), t, 12)
		cyl(s, 0.065, 0.065, 0.015, Color("c8202a") if k != 1 else Color("f6c84a"), t + Vector3(0, 0.025, 0), 12)
	for k in 6:
		cyl(s, 0.035, 0.035, 0.03, [Color("f6a8c0"), Color("a8e0b0"), Color("f6e08a"), Color("c8a8f0")][k % 4], Vector3(-0.22 + k * 0.08, 1.07, 0.04), 10)
	for k in 3:
		box(s, Vector3(0.16, 0.05, 0.05), Color("e0b068"), Vector3(0.0, 1.08, 0.18 + k * 0.08))
		box(s, Vector3(0.15, 0.02, 0.045), Color("5a3018"), Vector3(0.0, 1.115, 0.18 + k * 0.08))
	# a basket of baguettes and a cake stand
	var bk := node(s, Vector3(0.95, 0.99, 0.22))
	box(bk, Vector3(0.36, 0.16, 0.24), Color("b88a4a"), Vector3(0, 0.08, 0))
	for k in 4:
		cyl(bk, 0.035, 0.035, 0.5, Color("d8a050"), Vector3(-0.1 + k * 0.07, 0.28, -0.02), 8, Vector3(0.15, 0, 0.25 - k * 0.15))
	cyl(s, 0.14, 0.14, 0.02, Color("fbf6ea"), Vector3(0.45, 1.12, 0.15), 14)
	cyl(s, 0.02, 0.03, 0.12, Color("fbf6ea"), Vector3(0.45, 1.05, 0.15), 6)
	cyl(s, 0.09, 0.09, 0.1, Color("f6e8d8"), Vector3(0.45, 1.18, 0.15), 14)
	pot_plant(s, Vector3(-1.3, 0, 0.8), Color("f4f1ea"), "lavender", 0.85)
	pot_plant(s, Vector3(1.3, 0, 0.8), Color("f4f1ea"), "hydrangea", 0.8)


# ------------------------------------------------------------------ 5. Dessert & Drinks
static func _dessert(s: Node3D) -> void:
	var pink := Color("eab4bc")
	var white := Color("fbf6f0")
	shell(s, pink, tex("scallop.png", Vector3(2.5, 1, 1)), white, Color("e8d8d0"), 1.4)
	for x in [-1.47, 1.47]:
		box(s, Vector3(0.18, 2.75, 0.18), white, Vector3(x, 1.37, 0.42))
	# a flat pink roof with a scalloped trim and ivy
	box(s, Vector3(WIDTH + 0.3, 0.16, 2.0), pink.darkened(0.12), Vector3(0, 2.82, -0.4))
	for z in [0.6, -1.4]:
		box(s, Vector3(WIDTH + 0.36, 0.08, 0.08), white, Vector3(0, 2.92, z))
	for x in [-1.68, 1.68]:
		box(s, Vector3(0.08, 0.08, 2.06), white, Vector3(x, 2.92, -0.4))
	for k in 5:   # pink-and-white stripes on top, like a sweet shop's roof
		box(s, Vector3(0.3, 0.02, 1.9), white, Vector3(-1.2 + k * 0.6, 2.91, -0.4))
	for k in 12:
		ball(s, 0.13, white, Vector3(-1.62 + k * 0.295, 2.72, 0.6), Vector3(1, 0.75, 0.4), 8)
	ivy(s, Vector3(-1.7, 2.96, 0.58), Vector3(-0.6, 2.96, 0.58), 5, 0.0)
	ivy(s, Vector3(0.6, 2.96, 0.58), Vector3(1.7, 2.96, 0.58), 5, 0.0)
	ivy(s, Vector3(-1.6, 2.9, 0.62), Vector3(-0.9, 2.9, 0.62), 4, 0.8)
	ivy(s, Vector3(0.9, 2.9, 0.62), Vector3(1.6, 2.9, 0.62), 4, 0.8)
	sign_board(s, "dessert", Vector2(2.35, 0.88), Vector3(0, 3.38, 0.5), -0.3)
	for x in [-0.8, 0.0, 0.8]:
		hanging_lamp(s, Vector3(x, 2.25, 0.1), white, "globe")
	# shelves of sweets jars and cups; chalkboard
	shelf(s, -0.55, 1.7, [1.45, 1.95], white)
	jars(s, -0.55, 1.47, 9, [Color("ff8ac0"), Color("8ad0f0"), Color("f6d24a"), Color("a8e0a0")], 0.17)
	for k in 6:
		cyl(s, 0.05, 0.04, 0.09, white if k % 2 else Color("f6a8c0"), Vector3(-1.2 + k * 0.2, 2.02, -1.08), 8)
	chalkboard(s, "dessert", Vector3(0.95, 1.75, -1.19))
	# cakes in the case
	var cakes := [[Color("fbe8ee"), Color("f06a8a")], [Color("6a3a22"), Color("f6f1e6")], [Color("fbf4d8"), Color("f6c84a")], [Color("f6c8d8"), Color("c83a5a")]]
	for k in 4:
		var c := Vector3(-0.92 + k * 0.33, 1.05, 0.12)
		cyl(s, 0.14, 0.14, 0.02, Color("e8e8e8"), c, 14)
		cyl(s, 0.11, 0.11, 0.08, cakes[k][0], c + Vector3(0, 0.05, 0), 14)
		cyl(s, 0.112, 0.112, 0.025, cakes[k][1], c + Vector3(0, 0.1, 0), 14)
		ball(s, 0.025, Color("d81a2a"), c + Vector3(0, 0.125, 0), Vector3.ONE, 6)
	# a tiered stand of cupcakes on the counter's left end
	var ts := node(s, Vector3(-1.28, 0.99, 0.28))
	for t in 3:
		cyl(ts, 0.16 - t * 0.04, 0.16 - t * 0.04, 0.015, Color("fbf6f0"), Vector3(0, 0.05 + t * 0.14, 0), 14)
		for k in 4 - t:
			var a := k * TAU / (4 - t)
			var cp := Vector3(cos(a) * (0.1 - t * 0.03), 0.08 + t * 0.14, sin(a) * (0.1 - t * 0.03))
			cyl(ts, 0.03, 0.022, 0.04, Color("e0a868"), cp, 8)
			ball(ts, 0.032, [Color("f6a8c0"), Color("fbf6f0"), Color("8a5a3a")][(k + t) % 3], cp + Vector3(0, 0.03, 0), Vector3(1, 0.8, 1), 6)
	cyl(ts, 0.01, 0.01, 0.42, Color("e8e8e8"), Vector3(0, 0.22, 0), 5)
	# juice dispensers and the coffee machine
	for k in 2:
		var j := Vector3(0.48 + k * 0.28, 0.99, 0.18)
		box(s, Vector3(0.2, 0.06, 0.2), Color("c8c8cc"), j + Vector3(0, 0.03, 0))
		cyl(s, 0.09, 0.09, 0.32, glass(), j + Vector3(0, 0.24, 0), 12)
		cyl(s, 0.08, 0.08, 0.24, liquid(Color("ff9a1e") if k == 0 else Color("e0303a")), j + Vector3(0, 0.2, 0), 12)
		cyl(s, 0.095, 0.095, 0.03, Color("c8c8cc"), j + Vector3(0, 0.41, 0), 12)
		box(s, Vector3(0.03, 0.05, 0.05), Color("3a3a3a"), j + Vector3(0, 0.1, 0.1))
	var cm := node(s, Vector3(1.18, 0.99, 0.02))
	box(cm, Vector3(0.3, 0.36, 0.3), col(Color("2a2a2e"), 0.3), Vector3(0, 0.18, 0))
	box(cm, Vector3(0.31, 0.05, 0.31), col(Color("d8d8dc"), 0.2), Vector3(0, 0.37, 0))
	box(cm, Vector3(0.22, 0.04, 0.12), col(Color("d8d8dc"), 0.2), Vector3(0, 0.22, 0.18))
	cyl(cm, 0.04, 0.03, 0.06, Color("fbf6f0"), Vector3(0, 0.05, 0.17), 8)
	for k in 3:
		cyl(cm, 0.04, 0.035, 0.07, Color("fbf6f0"), Vector3(-0.08 + k * 0.08, 0.41, 0.02), 8)
	pot_plant(s, Vector3(-1.3, 0, 0.8), Color("fbf6f0"), "bush", 0.55)
	pot_plant(s, Vector3(1.3, 0, 0.8), Color("fbf6f0"), "hydrangea", 0.7)


# ------------------------------------------------------------------ 6. Grill / House Specials
static func _grill(s: Node3D) -> void:
	var iron := col(Color("2a2a2e"), 0.45)
	var wood := tex("planks.png", Vector3(2, 2, 1), false, Color(0.5, 0.38, 0.3))
	shell(s, wood, tex("grill_panel.png", Vector3(2, 1, 1)), Color("3a3634"), Color("4a3a2e"), 1.2)
	# the iron frame: posts, beams and rivets
	for x in [-1.5, 1.5]:
		for z in [0.45, -1.2]:
			box(s, Vector3(0.14, 2.9, 0.14), iron, Vector3(x, 1.45, z))
		for y in [0.6, 1.4, 2.2]:
			ball(s, 0.025, Color("9a9aa0"), Vector3(x, y, 0.53), Vector3.ONE, 5)
	box(s, Vector3(WIDTH + 0.2, 0.2, 0.16), iron, Vector3(0, 2.85, 0.45))
	box(s, Vector3(WIDTH + 0.2, 0.2, 0.16), iron, Vector3(0, 2.85, -1.2))
	for x in [-1.5, 1.5]:
		box(s, Vector3(0.16, 0.2, 1.8), iron, Vector3(x, 2.85, -0.38))
	box(s, Vector3(WIDTH + 0.1, 0.08, 1.75), wood, Vector3(0, 2.96, -0.38))
	for k in 5:   # greenery growing on the roof
		pot_plant(s, Vector3(-1.2 + k * 0.6, 2.98, -0.8 + (k % 2) * 0.25), Color("5a4a3a"), "bush" if k % 2 else "herbs", 0.55)
	sign_board(s, "grill", Vector2(2.35, 0.95), Vector3(0, 3.35, 0.58), -0.3)
	for x in [-0.8, 0.0, 0.8]:
		hanging_lamp(s, Vector3(x, 2.25, -0.05), Color("1e1e22"), "dome")
	# sauces and spices on the shelves
	shelf(s, -0.55, 1.7, [1.45, 1.95], Color("4a3424"))
	bottles(s, -0.55, 1.47, 8, [Color("8a2a1a"), Color("3a2a1a"), Color("c87a2a")], 0.18, 0.3)
	jars(s, -0.55, 1.97, 8, [Color("c8502a"), Color("6a4a2a"), Color("d8b040")], 0.18)
	chalkboard(s, "grill", Vector3(0.95, 1.75, -1.19))
	# the grill: glowing coals under the bars, steaks, skewers and corn, and smoke
	var g := node(s, Vector3(0.45, 0.99, 0.1))
	box(g, Vector3(1.3, 0.14, 0.5), iron, Vector3(0, 0.07, 0))
	box(g, Vector3(1.2, 0.02, 0.42), glow(Color("ff6a1e"), 1.8), Vector3(0, 0.145, 0))
	for k in 9:
		box(g, Vector3(0.02, 0.02, 0.44), col(Color("4a4a4e"), 0.4), Vector3(-0.56 + k * 0.14, 0.17, 0))
	for k in 3:
		box(g, Vector3(0.22, 0.05, 0.14), Color("6a2e18"), Vector3(-0.42 + k * 0.28, 0.2, -0.08), Vector3(0, 0.3 * k, 0))
		for t in 3:
			box(g, Vector3(0.2, 0.052, 0.012), Color("2a120a"), Vector3(-0.42 + k * 0.28, 0.2, -0.12 + t * 0.04), Vector3(0, 0.3 * k + 0.6, 0))
	for k in 3:
		box(g, Vector3(0.45, 0.015, 0.015), Color("d9b98a"), Vector3(0.0, 0.2, 0.1 + k * 0.05))
		for t in 4:
			box(g, Vector3(0.06, 0.05, 0.05), Color("8a3c14") if t % 2 == 0 else Color("6aa040"), Vector3(-0.15 + t * 0.1, 0.2, 0.1 + k * 0.05))
	for k in 2:
		cyl(g, 0.04, 0.04, 0.2, Color("f2c83a"), Vector3(0.48, 0.2, -0.1 + k * 0.12), 8, Vector3(0, 0, PI / 2))
	steam(s, Vector3(0.45, 1.3, 0.1), 0.5, true)
	# platters of grilled food in the case (left) and barrels at the sides
	for k in 3:
		var p := Vector3(-0.95 + k * 0.36, 1.06, 0.12)
		cyl(s, 0.15, 0.13, 0.03, Color("e8e2d6"), p, 12)
		box(s, Vector3(0.16, 0.05, 0.1), Color("6a2e18"), p + Vector3(-0.02, 0.04, 0))
		ball(s, 0.035, Color("4a9a3a"), p + Vector3(0.08, 0.04, 0.04), Vector3.ONE, 5)
	for x in [-1.3, 1.3]:
		var b := node(s, Vector3(x, 0, 0.78))
		b.scale = Vector3.ONE * 0.75
		cyl(b, 0.27, 0.27, 0.8, Color("7a4a26"), Vector3(0, 0.4, 0), 12)
		cyl(b, 0.3, 0.3, 0.2, Color("8a5a30"), Vector3(0, 0.4, 0), 12)
		for y in [0.12, 0.68]:
			cyl(b, 0.285, 0.285, 0.04, iron, Vector3(0, y, 0), 12)
		cyl(b, 0.25, 0.25, 0.02, Color("5a3418"), Vector3(0, 0.81, 0), 12)


# ------------------------------------------------------------------ baking
static var _vc_mats := {}


## Merges the MeshInstance3D pieces under root into one mesh per material (plain colours share a
## vertex-coloured material), keeping lights, labels and particles as they are.
static func bake(root: Node3D) -> void:
	var meshes: Array = []
	var keep: Array = []
	_collect(root, meshes, keep)
	var inv := root.global_transform.affine_inverse()
	var groups := {}
	var order: Array = []
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		var xf: Transform3D = inv * mi.global_transform
		var nb := xf.basis.inverse().transposed()
		var flip := xf.basis.determinant() < 0.0
		for si in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(si)
			var key
			var c := Color.WHITE
			if _plain(mat):
				var sm := mat as StandardMaterial3D
				key = "vc|%d|%.2f|%.2f" % [sm.cull_mode, sm.roughness, sm.metallic]
				c = sm.albedo_color
				if not _vc_mats.has(key):
					var vm := StandardMaterial3D.new()
					vm.vertex_color_use_as_albedo = true
					vm.vertex_color_is_srgb = true
					vm.roughness = sm.roughness
					vm.metallic = sm.metallic
					vm.cull_mode = sm.cull_mode
					_vc_mats[key] = vm
			else:
				key = mat
			if not groups.has(key):
				groups[key] = {"v": [], "n": [], "uv": [], "c": [], "i": [], "mat": _vc_mats[key] if key is String else mat}
				order.append(key)
			var g: Dictionary = groups[key]
			var arr := mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms = arr[Mesh.ARRAY_NORMAL]
			var uvs = arr[Mesh.ARRAY_TEX_UV]
			var vcols = arr[Mesh.ARRAY_COLOR]
			var idx = arr[Mesh.ARRAY_INDEX]
			var gv: Array = g.v
			var gn: Array = g.n
			var guv: Array = g.uv
			var gc: Array = g.c
			var gi: Array = g.i
			var base: int = gv.size()
			for k in verts.size():
				gv.append(xf * verts[k])
				gn.append((nb * norms[k]).normalized() if norms != null and norms.size() > k else Vector3.UP)
				guv.append(uvs[k] if uvs != null and uvs.size() > k else Vector2.ZERO)
				gc.append(c * vcols[k] if vcols != null and vcols.size() > k else c)
			if idx == null or idx.is_empty():
				idx = PackedInt32Array(range(verts.size()))
			for t in range(0, idx.size() - 2, 3):
				if flip:
					gi.append_array([base + idx[t], base + idx[t + 2], base + idx[t + 1]])
				else:
					gi.append_array([base + idx[t], base + idx[t + 1], base + idx[t + 2]])
	var am := ArrayMesh.new()
	for key in order:
		var g: Dictionary = groups[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(g.v)
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(g.n)
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(g.uv)
		arrays[Mesh.ARRAY_COLOR] = PackedColorArray(g.c)
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(g.i)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		am.surface_set_material(am.get_surface_count() - 1, g.mat)
	for n in keep:
		n.reparent(root, true)
	for c in root.get_children():
		if not c in keep:
			c.free()
	var out := MeshInstance3D.new()
	out.mesh = am
	out.name = "Baked"
	root.add_child(out)


static func _plain(mat: Material) -> bool:
	if not mat is StandardMaterial3D:
		return false
	var sm := mat as StandardMaterial3D
	return sm.albedo_texture == null and not sm.emission_enabled and sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
		and not sm.vertex_color_use_as_albedo and sm.albedo_color.a >= 0.999


static func _collect(n: Node, meshes: Array, keep: Array) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			meshes.append(c)
			_collect(c, meshes, keep)
		elif c is Node3D and c.get_class() == "Node3D":
			_collect(c, meshes, keep)
		else:
			keep.append(c)
