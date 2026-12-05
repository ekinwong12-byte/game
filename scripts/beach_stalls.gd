class_name BeachStalls
extends RefCounted
## The Seaside Cafe's three beach stalls on the sand, built from the beach stall concept art:
##   Ice Cream Stall  (the Ice-Cream Cart upgrade)   - palm thatch, a pink-and-white awning, a
##                    freezer case of gelato tubs, sundaes and cones, a chalkboard menu, a pink surfboard
##   Surf Stall       (the Surfboard Rental upgrade) - rugged wood and rope, a wave sign, arrow
##                    signpost, a rack of boards, sunglasses, wax, drinks and a lifebuoy
##   Beach Stall      (the Beach Bar upgrade)         - a wide thatched stall with striped drapes,
##                    coconuts, drink dispensers, towels, sun hats, sunscreen and floaties
## Each stall is modular: a deck, posts, a counter and a thatched roof (shared helpers), then its
## own props. Everything is merged by FoodHall.bake into a few meshes per stall (fast on the GL
## Compatibility renderer and on phones). The front faces +z (towards the restaurant).
## Every stall has a service spot: a vendor behind the counter and a beachgoer at the counter
## while it is open (BeachBiz shows or hides them with the beach crowd and the hour).

const DIR := "res://assets/beachstalls/"
const SAND := Color("f1dca8")
const WOOD := Color("b07a44")
const WOOD_DARK := Color("7a4a26")
const ROPE := Color("d9b97a")

static var _mats := {}


static func tex(file: String, uv := Vector3.ONE, alpha := false, two_sided := false) -> StandardMaterial3D:
	var key := file + str(uv) + str(alpha) + str(two_sided)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(DIR + file)
	m.uv1_scale = uv
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
	if alpha or two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


static func planks() -> StandardMaterial3D:
	return FoodHall.tex("planks.png", Vector3(2, 2, 1), false, Color(1.0, 0.86, 0.68))


# ------------------------------------------------------------------ shared parts
## A raised plank deck with a front step.
static func deck(s: Node3D, w: float, d: float, z := -0.1) -> void:
	FoodHall.box(s, Vector3(w, 0.16, d), planks(), Vector3(0, 0.08, z))
	FoodHall.box(s, Vector3(w + 0.04, 0.05, 0.08), WOOD_DARK, Vector3(0, 0.15, z + d * 0.5))
	FoodHall.box(s, Vector3(w * 0.45, 0.08, 0.3), planks(), Vector3(0, 0.04, z + d * 0.5 + 0.15))


## A post with two rope bindings.
static func post(s: Node3D, x: float, z: float, h: float, c := WOOD_DARK, r := 0.075) -> void:
	FoodHall.cyl(s, r, r * 1.1, h, c, Vector3(x, h * 0.5, z), 8)
	for y in [h - 0.25, 0.5]:
		FoodHall.cyl(s, r + 0.022, r + 0.022, 0.1, ROPE, Vector3(x, y, z), 8)


## A palm-thatch hip roof: four sloped faces up to a ridge, a ragged straw fringe round the eaves
## and a rolled ridge cap. (w, d) is the eave rectangle; y0 the eave height.
static func thatch_roof(s: Node3D, w: float, d: float, h: float, y0: float, z := 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w * 0.5
	var hd := d * 0.5
	var r := maxf(hw - hd, 0.05)
	var a := Vector3(-hw, 0, hd)
	var b := Vector3(hw, 0, hd)
	var c := Vector3(hw, 0, -hd)
	var e := Vector3(-hw, 0, -hd)
	var t0 := Vector3(-r, h, 0)
	var t1 := Vector3(r, h, 0)
	var slope_fb := sqrt(hd * hd + h * h)
	var slope_lr := sqrt((hw - r) * (hw - r) + h * h)
	for face in [[a, b, t1, t0, Vector3.RIGHT, slope_fb], [c, e, t0, t1, Vector3.LEFT, slope_fb],
			[b, c, t1, Vector3.ZERO, Vector3.FORWARD, slope_lr], [e, a, t0, Vector3.ZERO, Vector3.BACK, slope_lr]]:
		var p0: Vector3 = face[0]
		var p1: Vector3 = face[1]
		var p2: Vector3 = face[2]
		var along: Vector3 = face[4]
		var slen: float = face[5]
		var n := (p1 - p0).cross(p2 - p0).normalized()
		if n.y < 0.0:
			n = -n
		var tris: Array = [[p0, p1, p2]]
		if face[3] != Vector3.ZERO:
			tris.append([p0, p2, face[3]])
		for tri in tris:
			for v: Vector3 in tri:
				st.set_normal(n)
				st.set_uv(Vector2(v.dot(along) * 0.55, (h - v.y) / h * slen * 1.1))
				st.add_vertex(v)
	var roof := FoodHall.m(s, st.commit(), tex("thatch.png", Vector3.ONE, false, true), Vector3(0, y0, z))
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# the ragged fringe under the eaves, tilted out a little
	for side in [[Vector3(0, 0, hd), w, 0.0], [Vector3(0, 0, -hd), w, PI], [Vector3(hw, 0, 0), d, PI / 2], [Vector3(-hw, 0, 0), d, -PI / 2]]:
		var len: float = side[1]
		var q := FoodHall.quad(s, Vector2(len + 0.1, 0.42), tex("fringe.png", Vector3(len / 2.0, 1, 1), true),
			Vector3(0, y0 - 0.16, z) + side[0], Vector3(-0.25, side[2], 0))
		q.rotation_order = EULER_ORDER_YXZ
	FoodHall.cyl(s, 0.12, 0.12, r * 2.0 + 0.3, Color("a8823c"), Vector3(0, y0 + h, z), 8, Vector3(0, 0, PI / 2))


## A string of warm bulbs along a beam (the bulbs glow).
static func bulbs(s: Node3D, from: Vector3, to: Vector3, n: int, sag := 0.12) -> void:
	for k in n:
		var t := (k + 0.5) / n
		var p := from.lerp(to, t) + Vector3(0, -sin(t * PI) * sag, 0)
		FoodHall.ball(s, 0.045, FoodHall.glow(Color("ffe2a0"), 2.0), p, Vector3(1, 1.2, 1), 6)
	FoodHall.box(s, Vector3(from.distance_to(to), 0.012, 0.012), Color("3a2a1a"), (from + to) * 0.5 + Vector3(0, -sag * 0.6, 0),
		Vector3(0, -atan2(to.z - from.z, to.x - from.x), 0))


## A hanging lantern: a little glass box in a dark frame with a glowing core.
static func lantern(s: Node3D, pos: Vector3) -> void:
	FoodHall.box(s, Vector3(0.18, 0.03, 0.18), Color("2a2a2a"), pos + Vector3(0, 0.14, 0))
	FoodHall.box(s, Vector3(0.15, 0.22, 0.15), FoodHall.glow(Color("ffc870"), 1.6), pos)
	for x in [-0.08, 0.08]:
		for zz in [-0.08, 0.08]:
			FoodHall.box(s, Vector3(0.02, 0.26, 0.02), Color("2a2a2a"), pos + Vector3(x, 0, zz))
	FoodHall.cyl(s, 0.03, 0.03, 0.08, Color("2a2a2a"), pos + Vector3(0, 0.2, 0), 6)


## A surfboard standing up (an ellipsoid board with a stripe down the middle).
static func surfboard(s: Node3D, pos: Vector3, c: Color, stripe: Color, tilt := 0.0, h := 1.9) -> void:
	var n := FoodHall.node(s, pos, Vector3(0, 0, tilt))
	FoodHall.ball(n, 1.0, c, Vector3(0, h * 0.5, 0), Vector3(0.24, h * 0.5, 0.05), 12)
	FoodHall.ball(n, 1.0, stripe, Vector3(0, h * 0.5, 0.012), Vector3(0.05, h * 0.47, 0.045), 10)


static func coconut(s: Node3D, pos: Vector3, straw := true) -> void:
	FoodHall.ball(s, 0.11, Color("6a9a2e"), pos, Vector3(1, 0.9, 1), 8)
	FoodHall.cyl(s, 0.05, 0.05, 0.01, Color("f4eedc"), pos + Vector3(0, 0.095, 0), 8)
	if straw:
		FoodHall.cyl(s, 0.01, 0.01, 0.22, Color("ff6a9a"), pos + Vector3(0.03, 0.18, 0), 4, Vector3(0, 0, -0.35))
		FoodHall.ball(s, 0.035, Color("ff5a8a"), pos + Vector3(-0.06, 0.1, 0.05), Vector3.ONE, 5)


static func decal(s: Node3D, file: String, size: Vector2, pos: Vector3, rot := Vector3.ZERO) -> void:
	FoodHall.quad(s, size, tex(file, Vector3.ONE, true), pos, rot)


static func shop_sign(s: Node3D, id: String, size: Vector2, pos: Vector3, tilt := -0.2) -> void:
	FoodHall.quad(s, size, tex("sign_%s.png" % id, Vector3.ONE, true), pos, Vector3(tilt, 0, 0))


static func palm_pot(s: Node3D, pos: Vector3, scl := 0.8) -> void:
	FoodHall.pot_plant(s, pos, Color("c8803a"), "banana", scl)


# ------------------------------------------------------------------ 1. Ice Cream Stall
static func ice_cream(s: Node3D) -> void:
	var white := Color("fbf6ec")
	var pink := Color("f7a8c8")
	deck(s, 3.6, 2.6)
	for x in [-1.55, 1.55]:
		for z in [0.75, -1.15]:
			post(s, x, z, 2.5, Color("d8b07a"))
	# back wall: whitewashed planks, shelves of cones and sundae glasses
	FoodHall.box(s, Vector3(3.1, 2.2, 0.08), FoodHall.tex("planks.png", Vector3(2, 2, 1), false, Color(1.0, 0.97, 0.92)), Vector3(0, 1.25, -1.15))
	for y in [1.45, 1.9]:
		FoodHall.box(s, Vector3(2.6, 0.04, 0.26), Color("e8c89a"), Vector3(0, y, -1.0))
	for k in 6:   # sundaes in glasses on the top shelf
		var p := Vector3(-1.1 + k * 0.44, 1.92, -1.0)
		FoodHall.cyl(s, 0.07, 0.03, 0.16, FoodHall.glass(), p + Vector3(0, 0.08, 0), 8)
		FoodHall.ball(s, 0.065, [pink, Color("fff1c9"), Color("b8e8c8"), Color("c8a0e8")][k % 4], p + Vector3(0, 0.18, 0), Vector3(1, 0.8, 1), 8)
		FoodHall.ball(s, 0.025, Color("e8253c"), p + Vector3(0, 0.25, 0), Vector3.ONE, 5)
	for k in 5:   # cone stacks and topping jars on the lower shelf
		var p := Vector3(-1.0 + k * 0.5, 1.47, -1.0)
		if k % 2 == 0:
			for t in 3:
				FoodHall.cyl(s, 0.05, 0.012, 0.14, Color("e0a050"), p + Vector3(0, 0.07 + t * 0.05, 0), 8, Vector3(PI, 0, 0))
		else:
			FoodHall.jars(s, p.x, 1.47, 2, [Color("ff8ac0"), Color("8a5a3a"), Color("f6d24a")], 0.13)
	# the counter: a painted wave front with a scallop shell, a white top
	FoodHall.box(s, Vector3(3.0, 0.92, 0.62), white, Vector3(0, 0.62, 0.3))
	FoodHall.quad(s, Vector2(2.96, 0.84), tex("wave_panel.png", Vector3(2, 1, 1)), Vector3(0, 0.62, 0.615))
	decal(s, "shell.png", Vector2(0.48, 0.48), Vector3(0, 0.6, 0.63))
	FoodHall.box(s, Vector3(3.12, 0.07, 0.74), Color("f4ece0"), Vector3(0, 1.11, 0.3))
	# the freezer case: glass over tubs of gelato
	var fc := FoodHall.node(s, Vector3(-0.35, 1.15, 0.3))
	FoodHall.box(fc, Vector3(1.6, 0.1, 0.56), Color("d8dce0"), Vector3(0, 0.05, 0))
	for k in 5:
		var tc: Color = [Color("ffa6c8"), Color("fff0a8"), Color("b8e8b0"), Color("d0b0f0"), Color("ffc890")][k]
		FoodHall.box(fc, Vector3(0.28, 0.08, 0.4), Color("e8e8ec"), Vector3(-0.6 + k * 0.3, 0.12, 0))
		FoodHall.ball(fc, 0.14, tc, Vector3(-0.6 + k * 0.3, 0.16, 0), Vector3(0.9, 0.35, 1.3), 8)
	FoodHall.box(fc, Vector3(1.6, 0.3, 0.04), FoodHall.glass(), Vector3(0, 0.3, 0.27), Vector3(-0.35, 0, 0))
	FoodHall.box(fc, Vector3(1.6, 0.03, 0.3), FoodHall.glass(), Vector3(0, 0.44, -0.08))
	FoodHall.box(fc, Vector3(1.5, 0.02, 0.03), FoodHall.glow(Color("fff0f6"), 1.2), Vector3(0, 0.43, 0.06))
	# a giant cone and a milkshake on the right of the counter
	var cn := FoodHall.node(s, Vector3(0.95, 1.15, 0.3))
	FoodHall.cyl(cn, 0.1, 0.02, 0.32, Color("e0a050"), Vector3(0, 0.16, 0), 10, Vector3(PI, 0, 0))
	FoodHall.ball(cn, 0.12, pink, Vector3(0, 0.36, 0), Vector3.ONE, 10)
	FoodHall.ball(cn, 0.09, Color("fff1d6"), Vector3(0, 0.5, 0), Vector3.ONE, 10)
	FoodHall.ball(cn, 0.035, Color("e8253c"), Vector3(0, 0.6, 0), Vector3.ONE, 6)
	FoodHall.cyl(s, 0.07, 0.05, 0.22, FoodHall.glass(), Vector3(1.3, 1.26, 0.4), 10)
	FoodHall.cyl(s, 0.06, 0.045, 0.18, Color("ffc0d8"), Vector3(1.3, 1.24, 0.4), 10)
	FoodHall.ball(s, 0.065, white, Vector3(1.3, 1.36, 0.4), Vector3(1, 0.6, 1), 8)
	FoodHall.cyl(s, 0.01, 0.01, 0.2, Color("ff5a8a"), Vector3(1.33, 1.44, 0.4), 4, Vector3(0, 0, -0.3))
	# the awning, the thatched roof and the sign with a big cone on top
	FoodHall.quad(s, Vector2(3.4, 0.72), tex("awning.png", Vector3.ONE, true), Vector3(0, 2.22, 0.98), Vector3(-0.95, 0, 0))
	FoodHall.box(s, Vector3(3.4, 0.1, 0.1), white, Vector3(0, 2.48, 0.78))
	thatch_roof(s, 3.9, 2.7, 1.0, 2.55, -0.2)
	shop_sign(s, "icecream", Vector2(2.3, 1.08), Vector3(0, 3.2, 1.02), -0.25)
	for x in [-1.05, 1.05]:
		FoodHall.ball(s, 0.11, Color("ff5a8a"), Vector3(x, 2.75, 1.08), Vector3(1, 1, 0.5), 8)
	bulbs(s, Vector3(-1.55, 2.4, 0.8), Vector3(1.55, 2.4, 0.8), 9, 0.1)
	lantern(s, Vector3(-1.75, 2.0, 0.85))
	FoodHall.box(s, Vector3(0.03, 0.3, 0.03), Color("2a2a2a"), Vector3(-1.75, 2.33, 0.85))
	# outside: a chalkboard menu on an easel, a pink surfboard, a stool, plants and a starfish
	var mb := FoodHall.node(s, Vector3(2.15, 0, 0.75), Vector3(0, -0.35, 0))
	for x in [-0.32, 0.32]:
		FoodHall.box(mb, Vector3(0.06, 1.5, 0.06), WOOD_DARK, Vector3(x, 0.75, 0), Vector3(-0.12, 0, 0))
	FoodHall.quad(mb, Vector2(0.7, 0.98), tex("menu_icecream.png"), Vector3(0, 0.95, 0.07), Vector3(-0.12, 0, 0))
	surfboard(s, Vector3(-2.05, 0.0, 0.55), Color("ffb0cc"), Color("6fd0d0"), 0.12, 1.8)
	FoodHall.cyl(s, 0.18, 0.18, 0.05, Color("c8803a"), Vector3(0.95, 0.62, 1.1), 12)
	for x in [-0.1, 0.1]:
		FoodHall.box(s, Vector3(0.04, 0.6, 0.04), WOOD_DARK, Vector3(0.95 + x, 0.3, 1.1))
	palm_pot(s, Vector3(-1.85, 0, -0.7), 0.75)
	FoodHall.pot_plant(s, Vector3(-1.55, 0.16, 1.1), Color("e8a060"), "hibiscus", 0.5)
	decal(s, "starfish.png", Vector2(0.3, 0.3), Vector3(1.55, 0.17, 1.15), Vector3(-PI / 2, 0, 0.4))


# ------------------------------------------------------------------ 2. Surf Stall
static func surf(s: Node3D) -> void:
	var rugged := Color("8a5a32")
	deck(s, 3.6, 2.6)
	for x in [-1.6, 1.6]:
		for z in [0.75, -1.15]:
			post(s, x, z, 2.6, rugged, 0.09)
	# back wall and shelves: sunglasses, drinks, wax, towels
	FoodHall.box(s, Vector3(3.2, 2.3, 0.08), FoodHall.tex("planks.png", Vector3(2, 2, 1), false, Color(0.85, 0.66, 0.48)), Vector3(0, 1.3, -1.15))
	for y in [1.4, 1.85, 2.3]:
		FoodHall.box(s, Vector3(2.8, 0.05, 0.28), rugged, Vector3(0, y, -1.0))
	for k in 5:   # sunglasses on the top shelf
		var p := Vector3(-1.1 + k * 0.55, 2.42, -0.96)
		for side in [-0.07, 0.07]:
			FoodHall.cyl(s, 0.055, 0.055, 0.02, Color("1e1e22"), p + Vector3(side, 0, 0), 10, Vector3(PI / 2, 0, 0))
		FoodHall.box(s, Vector3(0.05, 0.015, 0.015), Color("1e1e22"), p)
	FoodHall.bottles(s, -0.55, 1.87, 9, [Color("2fa0d0"), Color("ffcf3a"), Color("e8453c"), Color("6ad08a")], 0.14, 0.28)
	for k in 3:   # wax tubs
		var p := Vector3(0.55 + k * 0.25, 1.88, -1.0)
		FoodHall.cyl(s, 0.09, 0.09, 0.1, tex("wax.png", Vector3(1, 1, 1)), p, 12)
		FoodHall.cyl(s, 0.095, 0.095, 0.02, Color("2a7ad0"), p + Vector3(0, 0.06, 0), 12)
	for k in 6:   # folded towels on the low shelf
		FoodHall.box(s, Vector3(0.36, 0.08, 0.24), [Color("2fa0d0"), Color("fbf6ea"), Color("ff8a5a"), Color("ffcf3a")][k % 4],
			Vector3(-1.1 + (k % 3) * 0.42, 1.46 + (k / 3) * 0.085, -1.0))
	FoodHall.jars(s, 0.85, 1.42, 4, [Color("f6c84a"), Color("e8a060")], 0.16)
	# the counter: wood with a blue wave, a lifebuoy hanging on the front
	FoodHall.box(s, Vector3(3.0, 0.95, 0.62), rugged, Vector3(0, 0.63, 0.3))
	FoodHall.quad(s, Vector2(2.96, 0.86), tex("wave_blue.png", Vector3(2, 1, 1)), Vector3(0, 0.62, 0.615))
	FoodHall.box(s, Vector3(3.14, 0.08, 0.76), WOOD, Vector3(0, 1.13, 0.3))
	FoodHall._lifebuoy_at(s, Vector3(0.75, 0.62, 0.66))
	# on the counter: a pineapple, drinks, a wax tub and a basket
	var pa := Vector3(-1.2, 1.17, 0.35)
	FoodHall.ball(s, 0.1, Color("e8a23c"), pa + Vector3(0, 0.12, 0), Vector3(1, 1.3, 1), 8)
	for k in 5:
		FoodHall.box(s, Vector3(0.03, 0.18, 0.06), Color("3a9a3a"), pa + Vector3(0, 0.32, 0), Vector3(0, k * 0.63, 0.35))
	FoodHall.bottles(FoodHall.node(s, Vector3(-0.55, 1.17, 1.38)), 0.0, 0.0, 4, [Color("ff9a1e"), Color("2fa0d0"), Color("e8453c")], 0.14, 0.26)
	FoodHall.cyl(s, 0.1, 0.1, 0.1, tex("wax.png"), Vector3(0.2, 1.22, 0.4), 12)
	FoodHall.cyl(s, 0.17, 0.14, 0.16, Color("c89a5a"), Vector3(1.1, 1.25, 0.35), 12)
	# roof: thatch over a gable board with the wave sign
	thatch_roof(s, 3.9, 2.7, 1.05, 2.65, -0.2)
	FoodHall.box(s, Vector3(3.3, 0.18, 0.12), rugged, Vector3(0, 2.62, 0.78))
	shop_sign(s, "surf", Vector2(2.4, 1.24), Vector3(0, 3.3, 1.02), -0.25)
	bulbs(s, Vector3(-1.6, 2.5, 0.82), Vector3(1.6, 2.5, 0.82), 9, 0.1)
	for x in [-1.8, 1.8]:
		lantern(s, Vector3(x, 2.15, 0.85))
		FoodHall.box(s, Vector3(0.03, 0.3, 0.03), Color("2a2a2a"), Vector3(x, 2.48, 0.85))
	# the arrow signpost on the left, the board rack on the right
	var sp := FoodHall.node(s, Vector3(-2.15, 0, 0.6), Vector3(0, 0.25, 0))
	post(sp, 0, 0, 2.1, rugged, 0.07)
	var arrows := [["rentals", 1.85, 0.08], ["surfgear", 1.55, -0.1], ["snacks", 1.25, 0.06], ["drinks", 0.95, -0.06]]
	for a in arrows:
		FoodHall.quad(sp, Vector2(0.82, 0.23), tex("arrow_%s.png" % a[0], Vector3.ONE, true), Vector3(0.1 if a[0] in ["rentals", "snacks"] else -0.1, a[1], 0.08),
			Vector3(0, 0, a[2]))
	FoodHall.box(s, Vector3(0.8, 0.1, 0.5), rugged, Vector3(2.2, 0.25, 0.35))
	for k in 3:
		surfboard(s, Vector3(1.95 + k * 0.26, 0.2, 0.35 - k * 0.04), [Color("3a9ad0"), Color("ffa23a"), Color("6fd0d0")][k],
			[Color("fbf6ea"), Color("e8453c"), Color("1e5aa0")][k], -0.08 + k * 0.08, 2.0 - k * 0.12)
	FoodHall.box(s, Vector3(0.9, 0.06, 0.06), rugged, Vector3(2.22, 1.3, 0.42))
	palm_pot(s, Vector3(-1.9, 0, -0.8), 0.75)
	FoodHall.pot_plant(s, Vector3(1.55, 0.16, 1.1), Color("8a5a32"), "bush", 0.5)


# ------------------------------------------------------------------ 3. Beach Stall
static func beach(s: Node3D) -> void:
	deck(s, 4.8, 2.7)
	for x in [-2.15, 0.0, 2.15]:
		for z in [0.8, -1.15]:
			if x == 0.0 and z > 0.0:
				continue
			post(s, x, z, 2.6, WOOD_DARK, 0.085)
	FoodHall.box(s, Vector3(4.3, 2.3, 0.08), FoodHall.tex("planks.png", Vector3(3, 2, 1), false, Color(0.95, 0.78, 0.58)), Vector3(0, 1.3, -1.15))
	# shelves: sunscreen, drinks, rolled towels, sun hats
	for y in [1.4, 1.85, 2.3]:
		FoodHall.box(s, Vector3(3.9, 0.05, 0.28), WOOD, Vector3(0, y, -1.0))
	for k in 8:   # sunscreen bottles
		var p := Vector3(0.5 + k * 0.18, 1.42, -1.0)
		FoodHall.cyl(s, 0.05, 0.05, 0.2, Color("ff9a2a") if k % 2 else Color("ffcf3a"), p + Vector3(0, 0.1, 0), 8)
		FoodHall.cyl(s, 0.025, 0.025, 0.05, Color("fbf6ea"), p + Vector3(0, 0.22, 0), 6)
	FoodHall.bottles(s, -1.0, 1.87, 8, [Color("ff9a1e"), Color("2fa0d0"), Color("e8453c"), Color("6ad08a")], 0.15, 0.28)
	var towel_cols := [Color("2fa0d0"), Color("fbf6ea"), Color("ff8ab0"), Color("ffcf3a"), Color("6fd0d0")]
	for k in 10:   # rolled towels
		FoodHall.cyl(s, 0.08, 0.08, 0.26, towel_cols[k % 5], Vector3(-1.7 + (k % 5) * 0.2, 1.5 + (k / 5) * 0.16, -1.0), 10, Vector3(PI / 2, 0, 0))
	for k in 3:   # sun hats
		var p := Vector3(0.7 + k * 0.5, 2.33, -1.0)
		FoodHall.cyl(s, 0.2, 0.2, 0.02, Color("e8c88a"), p + Vector3(0, 0.02, 0), 14)
		FoodHall.ball(s, 0.1, Color("e8c88a"), p + Vector3(0, 0.06, 0), Vector3(1, 0.8, 1), 10)
		FoodHall.cyl(s, 0.105, 0.105, 0.03, [Color("e8453c"), Color("2fa0d0"), Color("ff8ab0")][k], p + Vector3(0, 0.06, 0), 12)
	FoodHall.jars(s, -1.0, 2.32, 6, [Color("f4e2d0"), Color("ffb4b8"), Color("6fd0d0")], 0.2)   # shell jars
	# the counter with towels draped over the front
	FoodHall.box(s, Vector3(4.1, 0.95, 0.62), WOOD, Vector3(0, 0.63, 0.3))
	FoodHall.quad(s, Vector2(4.06, 0.86), FoodHall.tex("planks.png", Vector3(3, 1, 1), false, Color(0.9, 0.72, 0.52)), Vector3(0, 0.62, 0.615))
	FoodHall.box(s, Vector3(4.24, 0.08, 0.76), Color("d8a868"), Vector3(0, 1.13, 0.3))
	for k in 3:
		var x := 0.6 + k * 0.5
		var tc: Color = towel_cols[(k + 2) % 5]
		FoodHall.box(s, Vector3(0.4, 0.7, 0.02), tc, Vector3(x, 0.8, 0.63))
		for t in 3:
			FoodHall.box(s, Vector3(0.4, 0.05, 0.022), Color("fbf6ea") if tc != Color("fbf6ea") else Color("2fa0d0"), Vector3(x, 0.6 + t * 0.18, 0.632))
	# drink dispensers and coconuts on the counter
	for k in 2:
		var j := Vector3(-1.6 + k * 0.42, 1.17, 0.3)
		FoodHall.box(s, Vector3(0.28, 0.06, 0.28), Color("c8c8cc"), j + Vector3(0, 0.03, 0))
		FoodHall.cyl(s, 0.13, 0.13, 0.42, FoodHall.glass(), j + Vector3(0, 0.29, 0), 12)
		FoodHall.cyl(s, 0.115, 0.115, 0.32, FoodHall.liquid(Color("ffa21e") if k == 0 else Color("ff5a8a")), j + Vector3(0, 0.25, 0), 12)
		FoodHall.cyl(s, 0.135, 0.135, 0.03, Color("c8c8cc"), j + Vector3(0, 0.51, 0), 12)
		FoodHall.box(s, Vector3(0.04, 0.06, 0.06), Color("3a3a3a"), j + Vector3(0, 0.12, 0.14))
		for t in 3:
			FoodHall.ball(s, 0.035, Color("ffe060") if k == 0 else Color("ff9ab8"), j + Vector3(-0.05 + t * 0.05, 0.4 - t * 0.08, 0.05), Vector3.ONE, 5)
	for k in 4:
		coconut(s, Vector3(-0.75 + k * 0.28, 1.28, 0.35 + (k % 2) * 0.12))
	FoodHall.ball(s, 0.06, Color("ff5a8a"), Vector3(-0.5, 1.4, 0.4), Vector3(1, 0.5, 1), 6)
	# a crate of coconuts out front with its sign
	var cr := FoodHall.node(s, Vector3(-1.2, 0.16, 1.05))
	FoodHall.box(cr, Vector3(0.9, 0.42, 0.5), Color("a8703f"), Vector3(0, 0.21, 0))
	FoodHall.quad(cr, Vector2(0.74, 0.4), tex("board_coconuts.png"), Vector3(0, 0.22, 0.255))
	for k in 5:
		coconut(cr, Vector3(-0.3 + (k % 3) * 0.3, 0.5, -0.08 + (k / 3) * 0.16), k % 2 == 0)
	# striped drapes tied at the sides, the roof, sign and lights
	for x in [-2.0, 2.0]:
		var dr := FoodHall.node(s, Vector3(x, 0, 0.88))
		for t in 3:
			FoodHall.box(dr, Vector3(0.13, 0.8, 0.02), Color("6fb8e8") if t % 2 == 0 else Color("fbf6ea"), Vector3(-0.13 + t * 0.13, 2.05, 0.0))
		FoodHall.ball(dr, 0.1, Color("6fb8e8"), Vector3(0, 1.55, 0), Vector3(1, 1.6, 0.6), 8)
		FoodHall.box(dr, Vector3(0.12, 0.5, 0.03), Color("6fb8e8"), Vector3(0, 1.25, 0))
		FoodHall.box(dr, Vector3(0.18, 0.06, 0.06), ROPE, Vector3(0, 1.6, 0.02))
	thatch_roof(s, 5.1, 2.8, 1.15, 2.65, -0.2)
	FoodHall.box(s, Vector3(4.5, 0.16, 0.12), WOOD_DARK, Vector3(0, 2.62, 0.82))
	shop_sign(s, "beach", Vector2(2.5, 1.17), Vector3(0, 3.35, 1.05), -0.25)
	decal(s, "starfish.png", Vector2(0.4, 0.4), Vector3(1.32, 3.0, 1.1), Vector3(-0.25, 0, 0.3))
	bulbs(s, Vector3(-2.15, 2.5, 0.85), Vector3(2.15, 2.5, 0.85), 12, 0.12)
	for x in [-2.35, 2.35]:
		lantern(s, Vector3(x, 2.15, 0.9))
		FoodHall.box(s, Vector3(0.03, 0.3, 0.03), Color("2a2a2a"), Vector3(x, 2.48, 0.9))
	# floaties, a bucket and spade, a basket of shells, plants
	var ring := TorusMesh.new()
	ring.inner_radius = 0.18
	ring.outer_radius = 0.38
	ring.rings = 16
	ring.ring_segments = 8
	FoodHall.m(s, ring, FoodHall.col(Color("ff8ab8"), 0.4), Vector3(2.65, 0.75, 0.25), Vector3(PI / 2 - 0.2, 0, 0.2))
	for k in 8:   # sprinkles on the donut floatie
		var a := k * TAU / 8.0
		FoodHall.box(s, Vector3(0.06, 0.02, 0.02), [Color("ffcf3a"), Color("6fd0d0"), Color("fbf6ea")][k % 3],
			Vector3(2.65 + cos(a) * 0.28, 0.75 + sin(a) * 0.28, 0.35), Vector3(0, 0, a))
	var dk := FoodHall.node(s, Vector3(2.55, 0.16, 1.05))
	FoodHall.ball(dk, 0.3, Color("ffd23a"), Vector3(0, 0.25, 0), Vector3(1.2, 0.8, 1), 10)
	FoodHall.ball(dk, 0.17, Color("ffd23a"), Vector3(0, 0.6, 0.18), Vector3.ONE, 10)
	FoodHall.box(dk, Vector3(0.16, 0.05, 0.12), Color("ff8a2a"), Vector3(0, 0.58, 0.36))
	for x in [-0.07, 0.07]:
		FoodHall.ball(dk, 0.025, Color("1e1e22"), Vector3(x, 0.66, 0.32), Vector3.ONE, 5)
	FoodHall.cyl(s, 0.16, 0.12, 0.26, Color("e8453c"), Vector3(1.75, 0.29, 1.15), 12)
	FoodHall.cyl(s, 0.012, 0.012, 0.4, Color("3a88d0"), Vector3(1.82, 0.45, 1.15), 4, Vector3(0, 0, -0.3))
	FoodHall.box(s, Vector3(0.12, 0.14, 0.02), Color("3a88d0"), Vector3(1.9, 0.66, 1.15))
	FoodHall.cyl(s, 0.26, 0.2, 0.26, Color("c89a5a"), Vector3(0.9, 0.29, 1.2), 12)
	decal(s, "shell.png", Vector2(0.22, 0.22), Vector3(0.85, 0.45, 1.22), Vector3(-0.6, 0, 0))
	decal(s, "starfish.png", Vector2(0.2, 0.2), Vector3(1.0, 0.44, 1.18), Vector3(-0.9, 0, 0.5))
	palm_pot(s, Vector3(-2.6, 0, -0.6), 0.85)
	FoodHall.pot_plant(s, Vector3(-2.5, 0, 0.9), Color("e8a060"), "hibiscus", 0.6)


# ------------------------------------------------------------------ 4. Seashell Gift Shop
## The Seaside Cafe's gift shop: a small thatched kiosk on the lawn behind the front path, with
## shelves of shells, starfish, snow globes and sea-glass jars, and a counter of postcards.
static func gift(s: Node3D) -> void:
	var white := Color("fbf6ec")
	deck(s, 2.6, 1.9)
	for x in [-1.1, 1.1]:
		for z in [0.65, -0.85]:
			post(s, x, z, 2.3, Color("d8b07a"))
	FoodHall.box(s, Vector3(2.2, 2.0, 0.08), FoodHall.tex("planks.png", Vector3(2, 2, 1), false, Color(0.82, 0.93, 0.98)), Vector3(0, 1.15, -0.85))
	var cols := [Color("f7a8c8"), Color("fff1c9"), Color("8fd0e8"), Color("ffb070"), Color("b8e8c8")]
	for y in [1.2, 1.65]:
		FoodHall.box(s, Vector3(1.9, 0.04, 0.24), Color("e8c89a"), Vector3(0, y, -0.7))
	for k in 5:   # shells and starfish on the top shelf
		FoodHall.ball(s, 0.08, cols[k], Vector3(-0.76 + k * 0.38, 1.73, -0.7), Vector3(1.2, 0.6, 1), 8)
	for k in 4:   # snow globes and sea-glass jars below
		var p := Vector3(-0.66 + k * 0.44, 1.22, -0.7)
		if k % 2 == 0:
			FoodHall.box(s, Vector3(0.12, 0.05, 0.12), Color("7a4a26"), p + Vector3(0, 0.025, 0))
			FoodHall.ball(s, 0.08, FoodHall.glass(), p + Vector3(0, 0.12, 0), Vector3.ONE, 10)
		else:
			FoodHall.jars(s, p.x, 1.22, 2, [Color("8fd0e8"), Color("b8e8c8")], 0.14)
	decal(s, "starfish.png", Vector2(0.4, 0.4), Vector3(-0.7, 0.9, -0.8))
	decal(s, "shell.png", Vector2(0.36, 0.36), Vector3(0.7, 0.9, -0.8))
	# the counter: a wave front, a white top with postcards and a basket of shells
	FoodHall.box(s, Vector3(2.0, 0.88, 0.5), white, Vector3(0, 0.6, 0.3))
	FoodHall.quad(s, Vector2(1.96, 0.8), tex("wave_panel.png", Vector3(1.5, 1, 1)), Vector3(0, 0.6, 0.555))
	FoodHall.box(s, Vector3(2.1, 0.06, 0.6), Color("f4ece0"), Vector3(0, 1.07, 0.3))
	for k in 4:
		FoodHall.box(s, Vector3(0.16, 0.01, 0.11), cols[k], Vector3(-0.8 + k * 0.2, 1.105, 0.32), Vector3(0, 0.15 * (k - 1.5), 0))
	FoodHall.cyl(s, 0.18, 0.14, 0.14, Color("c8a060"), Vector3(0.6, 1.17, 0.3), 10)
	for k in 4:
		FoodHall.ball(s, 0.05, cols[k], Vector3(0.52 + (k % 2) * 0.14, 1.26, 0.25 + (k / 2) * 0.1), Vector3(1.2, 0.6, 1), 6)
	FoodHall._lifebuoy_at(s, Vector3(1.0, 1.6, 0.68))
	thatch_roof(s, 2.9, 2.2, 0.75, 2.3, -0.1)
	bulbs(s, Vector3(-1.1, 2.15, 0.7), Vector3(1.1, 2.15, 0.7), 6)
