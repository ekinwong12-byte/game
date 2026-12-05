class_name SeaAreas
extends RefCounted
## How the Seaside Cafe's expansions look (Restaurant 2): the same kinds of area as the main
## restaurant's, built for the beach. Zones calls these when game.seaside().
##   Beach Deck (sidewalk_cafe) - a sun-bleached driftwood deck with rope railings, tiki torches,
##                                beach umbrellas, a surfboard sign, lifebuoys and palms
##   Boathouse Lounge (east_wing) - the annex hung with oars, lifebuoys, a ship's wheel and nets
##   Sunset Roof Deck / Sea View Suites - over the bay instead of the city: sea all round, a sandy
##                                shore with palms and beach houses, sailboats, the lighthouse
##   Pier Restaurant (pier)     - a big deck at the end of a pier over the open sea, with rope
##                                railings, lanterns, a little lighthouse, moored boats and gulls




# ------------------------------------------------------------------ Beach Deck
static func beach_deck(zones, root: Node3D, r: Rect2) -> void:
	var game = zones.game
	var drift := Color("cdbfa6")
	var rope := Color("d8c08a")
	if game.area_styles.get("sidewalk_cafe", {}).has("floors"):
		game.style_floor(root, r)
	else:
		FoodHall.box(root, Vector3(r.size.x, 0.2, r.size.y), FoodHall.tex("planks.png", Vector3(6, 3, 1), false, Color(1.0, 0.94, 0.84)),
			Vector3(r.get_center().x, -0.1, r.get_center().y))
	var d := FoodHall.node(root, Vector3.ZERO)
	# sand drifted against the edge, and the step down
	FoodHall.box(d, Vector3(r.size.x + 0.6, 0.08, 0.6), Color("f1dca8"), Vector3(r.get_center().x, -0.02, r.end.y + 0.32))
	FoodHall.box(d, Vector3(0.6, 0.08, r.size.y), Color("f1dca8"), Vector3(r.end.x + 0.32, -0.02, r.get_center().y))
	# rope railings: driftwood posts with two sagging ropes, along the front and right side
	var sides := [[Vector3(r.position.x, 0, r.end.y), Vector3(r.end.x, 0, r.end.y)], [Vector3(r.end.x, 0, r.position.y + 0.6), Vector3(r.end.x, 0, r.end.y)]]
	for side in sides:
		var a: Vector3 = side[0]
		var b: Vector3 = side[1]
		var n := int(a.distance_to(b) / 1.6)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			FoodHall.cyl(d, 0.08, 0.1, 1.0, drift, p + Vector3(0, 0.5, 0), 6)
			FoodHall.ball(d, 0.09, drift.darkened(0.1), p + Vector3(0, 1.02, 0), Vector3(1, 0.6, 1), 6)
			if k < n:
				var q := a.lerp(b, float(k + 1) / n)
				for y in [0.85, 0.5]:
					_rope(d, p + Vector3(0, y, 0), q + Vector3(0, y, 0), rope, 0.12)
	# tiki torches at the corners (they glow at night)
	for c in [Vector3(r.position.x + 0.25, 0, r.end.y - 0.25), Vector3(r.end.x - 0.25, 0, r.end.y - 0.25), Vector3(r.end.x - 0.25, 0, r.position.y + 0.7)]:
		_torch(d, c)
	# beach umbrellas leaning over the back corners
	for c in [[Vector3(r.position.x + 0.8, 0, r.position.y + 0.8), Color("e8453c")], [Vector3(r.end.x - 1.2, 0, r.position.y + 0.9), Color("3a88d0")]]:
		var u := FoodHall.node(d, c[0])
		FoodHall.cyl(u, 0.04, 0.04, 2.6, Color("f4f1ea"), Vector3(0, 1.3, 0), 6)
		var can := MeshInstance3D.new()
		can.mesh = SeasideScenery._striped_canopy(c[1])
		can.material_override = SeasideScenery._vc_mat()
		u.add_child(can)
		can.position = Vector3(0, 2.5, 0)
		can.scale = Vector3.ONE * 0.8
	# the sign: a big surfboard standing at the front-left corner, with the deck's name
	var sb := FoodHall.node(d, Vector3(r.position.x - 0.45, 0, r.end.y - 0.4), Vector3(0, 0.25, 0))
	FoodHall.ball(sb, 0.5, Color("2fa0c8"), Vector3(0, 1.35, 0), Vector3(0.45, 2.6, 0.1), 16)
	FoodHall.ball(sb, 0.5, Color("fbf6ea"), Vector3(0, 1.35, 0.01), Vector3(0.1, 2.5, 0.1), 8)
	FoodHall.box(sb, Vector3(0.5, 0.08, 0.4), drift, Vector3(0, 0.04, 0))
	var name_l := Label3D.new()
	name_l.text = game.exp_name("sidewalk_cafe").replace(" ", "\n")
	name_l.font_size = 40
	name_l.pixel_size = 0.007
	name_l.line_spacing = -8
	name_l.modulate = Color("fff6e0")
	name_l.outline_size = 9
	name_l.outline_modulate = Color("0e3a52")
	name_l.position = Vector3(0, 1.4, 0.08)
	name_l.rotation.z = PI / 2
	sb.add_child(name_l)
	# lifebuoys on the railing, a chalkboard, palms and a stack of crates
	for x in [r.position.x + 3.0, r.end.x - 3.4]:
		_lifebuoy(d, Vector3(x, 0.68, r.end.y + 0.08), 0.0)
	var cb := FoodHall.node(d, Vector3(r.end.x - 1.0, 0, r.end.y - 0.6), Vector3(0, -0.3, 0))
	FoodHall.box(cb, Vector3(0.8, 1.15, 0.06), Color("6a4024"), Vector3(0, 0.6, 0), Vector3(-0.15, 0, 0))
	FoodHall.quad(cb, Vector2(0.62, 0.86), FoodHall.tex("chalk_dessert.png"), Vector3(0, 0.62, 0.05), Vector3(-0.15, 0, 0))
	for c in [Vector3(r.position.x + 0.5, 0, r.position.y + 2.4), Vector3(r.end.x - 0.5, 0, r.position.y + 2.6)]:
		FoodHall.pot_plant(d, c, Color("f4f1ea"), "banana", 0.55)
	FoodHall.bake(d)
	_glows(game, root, Vector3(r.get_center().x, 2.6, r.get_center().y))


static func _rope(root: Node3D, a: Vector3, b: Vector3, c: Color, sag: float) -> void:
	var n := 4
	for k in n:
		var t0 := float(k) / n
		var t1 := float(k + 1) / n
		var p0 := a.lerp(b, t0) - Vector3(0, sin(PI * t0) * sag, 0)
		var p1 := a.lerp(b, t1) - Vector3(0, sin(PI * t1) * sag, 0)
		var mid := (p0 + p1) * 0.5
		var seg := FoodHall.cyl(root, 0.025, 0.025, p0.distance_to(p1), c, mid, 5)
		seg.look_at_from_position(mid, p1, Vector3.UP if absf((p1 - p0).normalized().y) < 0.99 else Vector3.RIGHT)
		seg.rotate_object_local(Vector3.RIGHT, PI / 2)


static func _torch(root: Node3D, at: Vector3) -> void:
	FoodHall.cyl(root, 0.04, 0.05, 1.9, Color("8a5a35"), at + Vector3(0, 0.95, 0), 6)
	FoodHall.cyl(root, 0.1, 0.07, 0.22, Color("c8a060"), at + Vector3(0, 1.95, 0), 8)
	FoodHall.cyl(root, 0.0, 0.08, 0.22, FoodHall.glow(Color("ff9a2a"), 2.6), at + Vector3(0, 2.16, 0), 6)


static func _lifebuoy(root: Node3D, at: Vector3, yaw: float) -> void:
	FoodHall._lifebuoy_at(root, at, yaw)


## A warm light over the area at night (Main turns the _glows up after dark).
static func _glows(game, root: Node3D, at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color("ffb46a")
	light.omni_range = 7.0
	light.light_energy = 0.0
	root.add_child(light)
	light.position = at
	game._glows.append({"light": light, "max": 1.0})


# ------------------------------------------------------------------ Boathouse Lounge
## Nautical things on the walls of the annex: oars, lifebuoys, a ship's wheel, a net with floats,
## a rowing boat hung under the eaves, rope coils and lanterns.
static func boathouse(zones, root: Node3D, r: Rect2) -> void:
	var d := FoodHall.node(root, Vector3.ZERO)
	var wood := Color("8a5a35")
	var back := r.position.y + 0.34
	# oars crossed on the back wall
	for k in 3:
		var x := r.position.x + 1.6 + k * 0.5
		var o := FoodHall.node(d, Vector3(x, 1.7, back), Vector3(0, 0, 0.35 - k * 0.35))
		FoodHall.cyl(o, 0.03, 0.03, 1.5, wood, Vector3.ZERO, 6)
		FoodHall.box(o, Vector3(0.18, 0.42, 0.03), Color("2fa0c8") if k != 1 else Color("e8453c"), Vector3(0, -0.85, 0))
	# the ship's wheel
	var w := FoodHall.node(d, Vector3(r.get_center().x, 1.75, back))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.36
	rim.outer_radius = 0.43
	rim.rings = 16
	rim.ring_segments = 6
	FoodHall.m(w, rim, FoodHall.col(wood), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	FoodHall.cyl(w, 0.08, 0.08, 0.1, Color("6a4428"), Vector3.ZERO, 10, Vector3(PI / 2, 0, 0))
	for k in 8:
		var a := k * PI / 4
		FoodHall.box(w, Vector3(0.04, 1.06, 0.04), wood, Vector3.ZERO, Vector3(0, 0, a))
	# a fishing net with floats, at the right of the back wall
	var nx := r.end.x - 2.0
	for k in 7:
		FoodHall.box(d, Vector3(0.015, 1.1, 0.015), Color("c8b088"), Vector3(nx - 0.9 + k * 0.3, 1.75, back), Vector3(0, 0, 0.15))
		FoodHall.box(d, Vector3(1.9, 0.015, 0.015), Color("c8b088"), Vector3(nx, 1.25 + k * 0.15, back))
	for k in 5:
		FoodHall.ball(d, 0.06, Color("f6b23a") if k % 2 else Color("e8453c"), Vector3(nx - 0.8 + k * 0.4, 1.2 + (k % 2) * 0.5, back + 0.02), Vector3.ONE, 6)
	# lifebuoys on the side walls
	_lifebuoy(d, Vector3(r.position.x + 0.34, 1.6, r.get_center().y), PI / 2)
	_lifebuoy(d, Vector3(r.end.x - 0.34, 1.6, r.get_center().y - 0.6), PI / 2)
	# a rowing boat hung upside down under the roof
	var b := FoodHall.node(d, Vector3(r.get_center().x, 3.0, r.position.y + 1.2))
	FoodHall.m(b, Sarawak._prism(3.2, 0.95, 0.42), FoodHall.col(Color("fbf6ea"), 0.85, false), Vector3.ZERO, Vector3(0, PI / 2, 0))
	FoodHall.box(b, Vector3(3.2, 0.06, 1.0), Color("2fa0c8"), Vector3(0, 0.0, 0), Vector3(0, PI / 2, 0))
	for x in [-1.2, 1.2]:
		FoodHall.box(d, Vector3(0.02, 0.6, 0.02), Color("c8b088"), Vector3(r.get_center().x, 3.35, r.position.y + 1.2 + x))
	# rope coils by the door
	for x in [r.position.x + 0.6, r.end.x - 0.6]:
		var coil := TorusMesh.new()
		coil.inner_radius = 0.12
		coil.outer_radius = 0.26
		coil.rings = 12
		coil.ring_segments = 6
		for k in 3:
			FoodHall.m(d, coil, FoodHall.col(Color("d8c08a")), Vector3(x, 0.05 + k * 0.08, r.end.y - 0.5))
	FoodHall.bake(d)


# ------------------------------------------------------------------ the bay, for the upper floors
## Upper floors at the Seaside Cafe look out over the bay: open sea all round, a sandy shore with
## palms and pastel beach houses in front, sailboats and the lighthouse.
static func bay_view(zones, root: Node3D, r: Rect2, top_y: float, low_y := -9.0) -> void:
	var c := r.get_center()
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(320, 280)
	sea.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sea.gdshader")
	mat.set_shader_parameter("shore_z", c.y + 30.0)
	sea.material_override = mat
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sea)
	sea.position = Vector3(c.x, low_y, c.y - 110.0)
	# the shore in front, with palms, huts and beach houses
	var shore := FoodHall.node(root, Vector3(c.x, low_y, c.y))
	FoodHall.box(shore, Vector3(320, 0.2, 60), Color("f1dca8"), Vector3(0, 0, 60.0))
	FoodHall.box(shore, Vector3(320, 0.2, 2.5), Color("d8bf88"), Vector3(0, 0.02, 31.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.position.x)
	var pastels := [Color("ffd6e0"), Color("c8ecf6"), Color("fff0b8"), Color("d6f2d0"), Color("f6dcc8")]
	for k in 9:
		var hx := -48.0 + k * 12.0 + rng.randf_range(-2, 2)
		var hz := rng.randf_range(38.0, 50.0)
		var h := rng.randf_range(4.0, 7.0)
		FoodHall.box(shore, Vector3(6, h, 5), pastels[k % pastels.size()], Vector3(hx, h * 0.5, hz))
		FoodHall.m(shore, Sarawak._prism(6.6, 5.6, 2.0), FoodHall.col(Color("c8503a") if k % 2 else Color("4a6a8a"), 0.85, false), Vector3(hx, h, hz))
	# the building you're on: cream walls with windows, down to the sand
	var bh := top_y - low_y
	FoodHall.box(root, Vector3(r.size.x + 0.4, bh, r.size.y + 0.4), Color("f3ead6"), Vector3(c.x, low_y + bh * 0.5, c.y))
	for k in int(r.size.x / 2.2):
		for row in 2:
			FoodHall.box(root, Vector3(1.0, 1.3, 0.05), Color("5a8ab0"), Vector3(r.position.x + 1.2 + k * 2.2, low_y + 2.0 + row * 3.0, r.end.y + 0.23))
	FoodHall.bake(shore)
	# sailboats and a lighthouse out on the water
	for k in 5:
		var bt := FoodHall.node(root, Vector3(c.x - 40 + k * 20 + rng.randf_range(-5, 5), low_y + 0.1, c.y - rng.randf_range(25, 60)), Vector3(0, rng.randf_range(-1, 1), 0))
		FoodHall.m(bt, Sarawak._prism(4.4, 1.4, 0.7), FoodHall.col(Color("fbf6ea"), 0.85, false), Vector3(0, 0.6, 0), Vector3(PI, PI / 2, 0))
		FoodHall.box(bt, Vector3(0.1, 4.0, 0.1), Color("8a5a35"), Vector3(0, 2.6, 0))
		FoodHall.box(bt, Vector3(0.04, 3.2, 1.8), [Color("e8453c"), Color("fbf6ea"), Color("3a88d0")][k % 3], Vector3(0, 2.7, -0.8))
		FoodHall.bake(bt)
	var lh := FoodHall.node(root, Vector3(c.x + 46, low_y, c.y - 40))
	FoodHall.ball(lh, 4.0, Color("8a8a8a"), Vector3.ZERO, Vector3(1.2, 0.5, 1.0), 8)
	for i in 5:
		FoodHall.cyl(lh, 1.3 - (i + 1) * 0.12, 1.3 - i * 0.12, 2.4, Color("e8453c") if i % 2 else Color("fbf6ea"), Vector3(0, 2.6 + i * 2.4, 0), 14)
	FoodHall.cyl(lh, 0.6, 0.6, 1.1, FoodHall.glow(Color("fff1b0"), 3.0), Vector3(0, 14.6, 0), 12)
	FoodHall.cyl(lh, 0.05, 0.9, 0.9, Color("e8453c"), Vector3(0, 15.6, 0), 12)
	FoodHall.bake(lh)


# ------------------------------------------------------------------ the Pier Restaurant
## A wide deck out at the end of a pier: planks on stout posts over the sea, rope railings,
## lantern posts, a little lighthouse beacon at the corner, a bell, moored boats and gulls.
static func pier(zones, root: Node3D, f: Dictionary) -> void:
	var game = zones.game
	var deck_r: Rect2 = f.rects[0]
	var walk_r: Rect2 = f.rects[1]
	var c := deck_r.get_center()
	# the sea all round (the shore is far off behind the camera)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 220)
	sea.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sea.gdshader")
	mat.set_shader_parameter("shore_z", c.y + 70.0)
	sea.material_override = mat
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sea)
	sea.position = Vector3(c.x, -1.4, c.y - 40.0)
	var d := FoodHall.node(root, Vector3.ZERO)
	var post_c := Color("6b4428")
	var planks := FoodHall.tex("planks.png", Vector3(deck_r.size.x / 2.4, deck_r.size.y / 2.4, 1), false, Color(0.95, 0.86, 0.74))
	if game.area_styles.get("pier", {}).has("floors"):
		game.style_floor(d, deck_r)
	else:
		FoodHall.box(d, Vector3(deck_r.size.x, 0.24, deck_r.size.y), planks, Vector3(c.x, -0.12, c.y))
	FoodHall.box(d, Vector3(walk_r.size.x, 0.24, walk_r.size.y + 20.0), FoodHall.tex("planks.png", Vector3(1, 8, 1), false, Color(0.95, 0.86, 0.74)),
		Vector3(walk_r.get_center().x, -0.12, walk_r.position.y + (walk_r.size.y + 20.0) * 0.5))
	# stout posts under the deck and along the walkway
	for x in range(int(deck_r.position.x), int(deck_r.end.x) + 1, 3):
		for z in [deck_r.position.y, deck_r.end.y]:
			FoodHall.cyl(d, 0.18, 0.2, 2.2, post_c, Vector3(x, -1.2, z), 8)
	for z in range(int(walk_r.position.y), int(walk_r.end.y) + 21, 3):
		for x in [walk_r.position.x, walk_r.end.x]:
			FoodHall.cyl(d, 0.14, 0.16, 2.2, post_c, Vector3(x, -1.2, z), 8)
	# rope railings round the deck (gap at the walkway) and along the walkway
	var rope := Color("d8c08a")
	var segs := [[Vector3(deck_r.position.x, 0, deck_r.position.y), Vector3(deck_r.end.x, 0, deck_r.position.y)],
		[Vector3(deck_r.position.x, 0, deck_r.position.y), Vector3(deck_r.position.x, 0, deck_r.end.y)],
		[Vector3(deck_r.end.x, 0, deck_r.position.y), Vector3(deck_r.end.x, 0, deck_r.end.y)],
		[Vector3(deck_r.position.x, 0, deck_r.end.y), Vector3(walk_r.position.x, 0, deck_r.end.y)],
		[Vector3(walk_r.end.x, 0, deck_r.end.y), Vector3(deck_r.end.x, 0, deck_r.end.y)],
		[Vector3(walk_r.position.x, 0, deck_r.end.y), Vector3(walk_r.position.x, 0, walk_r.end.y + 20.0)],
		[Vector3(walk_r.end.x, 0, deck_r.end.y), Vector3(walk_r.end.x, 0, walk_r.end.y + 20.0)]]
	for sg in segs:
		var a: Vector3 = sg[0]
		var b: Vector3 = sg[1]
		var n := maxi(1, int(a.distance_to(b) / 2.0))
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			FoodHall.cyl(d, 0.08, 0.09, 1.1, post_c, p + Vector3(0, 0.55, 0), 6)
			if k < n:
				var q := a.lerp(b, float(k + 1) / n)
				for y in [0.95, 0.55]:
					_rope(d, p + Vector3(0, y, 0), q + Vector3(0, y, 0), rope, 0.12)
	# lantern posts at the corners and along the walkway
	for p in [Vector3(deck_r.position.x + 0.3, 0, deck_r.position.y + 0.3), Vector3(deck_r.end.x - 0.3, 0, deck_r.position.y + 0.3),
			Vector3(deck_r.position.x + 0.3, 0, deck_r.end.y - 0.3), Vector3(deck_r.end.x - 0.3, 0, deck_r.end.y - 0.3),
			Vector3(walk_r.position.x + 0.15, 0, walk_r.end.y + 4.0), Vector3(walk_r.end.x - 0.15, 0, walk_r.end.y + 4.0)]:
		FoodHall.box(d, Vector3(0.12, 2.4, 0.12), Color("2a2a2e"), p + Vector3(0, 1.2, 0))
		FoodHall.box(d, Vector3(0.24, 0.3, 0.24), FoodHall.glow(Color("ffd890"), 2.0), p + Vector3(0, 2.5, 0))
		FoodHall.cyl(d, 0.0, 0.2, 0.16, Color("2a2a2e"), p + Vector3(0, 2.73, 0), 4, Vector3(0, PI / 4, 0))
	# a little red-and-white beacon tower on the back-left corner and a ship's bell
	var bt := FoodHall.node(d, Vector3(deck_r.position.x - 1.1, 0, deck_r.position.y - 0.6))
	FoodHall.cyl(bt, 1.0, 1.2, 0.5, post_c, Vector3(0, -0.1, 0), 10)
	for i in 3:
		FoodHall.cyl(bt, 0.55 - (i + 1) * 0.08, 0.55 - i * 0.08, 1.4, Color("e8453c") if i % 2 else Color("fbf6ea"), Vector3(0, 0.85 + i * 1.4, 0), 12)
	FoodHall.cyl(bt, 0.32, 0.32, 0.5, FoodHall.glow(Color("fff1b0"), 2.6), Vector3(0, 5.0, 0), 10)
	FoodHall.cyl(bt, 0.0, 0.45, 0.45, Color("e8453c"), Vector3(0, 5.5, 0), 10)
	var bell := FoodHall.node(d, Vector3(deck_r.end.x - 0.9, 0, deck_r.position.y + 0.3))
	FoodHall.box(bell, Vector3(0.1, 2.0, 0.1), post_c, Vector3(-0.35, 1.0, 0))
	FoodHall.box(bell, Vector3(0.8, 0.1, 0.1), post_c, Vector3(0, 2.0, 0))
	FoodHall.cyl(bell, 0.08, 0.2, 0.3, FoodHall.col(Color("d8a840"), 0.3), Vector3(0.15, 1.75, 0), 12)
	# lobster pots and crates stacked by the rail, a fishing rod, nets
	for k in 3:
		FoodHall.box(d, Vector3(0.6, 0.45, 0.45), Color("a8784a") if k % 2 else Color("8a5a35"), Vector3(deck_r.end.x - 0.6, 0.22 + (k / 2) * 0.45, deck_r.end.y - 1.6 - (k % 2) * 0.5))
	FoodHall.bake(d)
	# moored boats and gulls (the boats bob with the scenery's own animation if it's there)
	for k in 3:
		var bx: float = [deck_r.position.x - 2.5, deck_r.end.x + 2.6, walk_r.end.x + 2.2][k]
		var bz: float = [c.y + 1.0, c.y - 2.0, walk_r.end.y + 7.0][k]
		var b := FoodHall.node(root, Vector3(bx, -1.1, bz), Vector3(0, 0.1 * k, 0))
		FoodHall.m(b, Sarawak._prism(3.6, 1.2, 0.55), FoodHall.col(Color("fbf6ea"), 0.85, false), Vector3(0, 0.5, 0), Vector3(PI, 0, 0))
		FoodHall.box(b, Vector3(3.4, 0.06, 1.1), [Color("3a88d0"), Color("e8453c"), Color("2fa07a")][k], Vector3(0, 0.5, 0))
		FoodHall.box(b, Vector3(0.12, 0.08, 1.0), Color("8a5a35"), Vector3(0.4, 0.56, 0))
		if k == 1:
			FoodHall.box(b, Vector3(0.08, 3.2, 0.08), Color("8a5a35"), Vector3(0, 2.1, 0))
			FoodHall.box(b, Vector3(1.6, 2.6, 0.03), FoodHall.col(Color("fbf6ea"), 0.85, false), Vector3(-0.8, 2.2, 0))
		FoodHall.bake(b)
		zones._bobbers.append({"node": b, "y0": b.position.y, "phase": k * 1.7})
	var sign_l := Label3D.new()
	sign_l.text = game.exp_name("pier")
	sign_l.font_size = 52
	sign_l.pixel_size = 0.0075
	sign_l.modulate = Color("fff1c9")
	sign_l.outline_size = 10
	sign_l.outline_modulate = Color(0.06, 0.18, 0.3)
	sign_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(sign_l)
	sign_l.position = Vector3(c.x, 3.0, deck_r.position.y - 0.2)
	var light := OmniLight3D.new()
	light.light_color = Color("ffc890")
	light.omni_range = 12.0
	light.light_energy = 0.0
	root.add_child(light)
	light.position = Vector3(c.x, 3.2, c.y)
	game._glows.append({"light": light, "max": 1.4})


## The Seaside Cafe's welcome arch on the street: driftwood posts wrapped in rope, a surfboard
## across the top with the greeting, shells, and bright pennants strung either side.
static func beach_arch(nb: Node3D, pos: Vector3) -> void:
	var root := FoodHall.node(nb, pos)
	var drift := Color("cdbfa6")
	for sx in [-1.0, 1.0]:
		FoodHall.cyl(root, 0.2, 0.24, 4.2, drift, Vector3(sx * 2.1, 2.1, 0), 8)
		for k in 6:
			FoodHall.cyl(root, 0.245, 0.245, 0.06, Color("d8c08a"), Vector3(sx * 2.1, 0.8 + k * 0.12, 0), 8)
		FoodHall._lifebuoy_at(root, Vector3(sx * 2.1, 2.6, 0.27))
	var board := FoodHall.node(root, Vector3(0, 4.35, 0.2), Vector3(deg_to_rad(-55), 0, 0))
	FoodHall.ball(board, 0.5, Color("2fa0c8"), Vector3.ZERO, Vector3(5.2, 1.05, 0.12), 20)
	FoodHall.ball(board, 0.5, Color("ffcf3a"), Vector3(0, 0, 0.012), Vector3(5.0, 0.12, 0.1), 12)
	for x in [-2.0, 2.0]:
		FoodHall.ball(board, 0.12, Color("f6c8b8"), Vector3(x, 0, 0.06), Vector3(1, 1, 0.4), 8)
	var sign := Label3D.new()
	sign.text = TranslationServer.translate("Welcome to the Beach!")
	sign.font_size = 80
	sign.pixel_size = 0.0045
	sign.modulate = Color("fffaf0")
	sign.outline_modulate = Color("0e3a52")
	sign.outline_size = 16
	sign.position = Vector3(0, 0, 0.08)
	board.add_child(sign)
	FoodHall.bake(root)
	var cols := [Color("e8453c"), Color("3a88d0"), Color("ffcf3a"), Color("2fa07a")]
	for side in [[Vector3(-2.1, 3.9, 0.2), Vector3(-6.5, 3.2, 0.6)], [Vector3(2.1, 3.9, 0.2), Vector3(6.0, 3.2, 0.6)]]:
		var a: Vector3 = side[0]
		var b: Vector3 = side[1]
		var n := int(a.distance_to(b) / 0.45)
		for i in n + 1:
			var t := float(i) / n
			var p := a.lerp(b, t) + Vector3(0, -sin(t * PI) * 0.5, 0)
			Sarawak._mesh(root, Sarawak._flag_mesh(), Sarawak._col(cols[i % 4], false), p, Vector3(0, atan2(b.x - a.x, b.z - a.z) + PI / 2.0, 0))
