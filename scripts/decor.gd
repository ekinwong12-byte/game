class_name Decor
## The Decor Shop catalogue and the builders that place each decoration in the restaurant.
## Furniture comes from KayKit Furniture Bits (CC0); flowers, lights, paintings and the
## awning are built from simple shapes.

const FB := "res://addons/kaykit_furniture_bits/gltf/"

const ITEMS := [
	{"id": "plants", "name": "Potted Cacti", "desc": "greenery in the corners", "cost": 60, "ambience": 1},
	{"id": "vases", "name": "Table Flowers", "desc": "a vase on every table", "cost": 70, "ambience": 1},
	{"id": "rugs", "name": "Table Rugs", "desc": "cozy rugs under tables", "cost": 90, "ambience": 1},
	{"id": "bookshelf", "name": "Bookshelf Nook", "desc": "books and keepsakes", "cost": 110, "ambience": 1},
	{"id": "planters", "name": "Flower Planters", "desc": "blooms along the front", "cost": 130, "ambience": 2},
	{"id": "gallery", "name": "Gallery Wall", "desc": "paintings on the walls", "cost": 160, "ambience": 2},
	{"id": "lamps", "name": "Floor Lamps", "desc": "warm evening glow", "cost": 180, "ambience": 2},
	{"id": "awning", "name": "Awning & Sign", "desc": "+15% passers-by stop in", "cost": 200, "ambience": 1},
	{"id": "lounge", "name": "Waiting Lounge", "desc": "queue waits 40% longer", "cost": 220, "ambience": 1},
	{"id": "fairy_lights", "name": "Fairy Lights", "desc": "twinkling string lights", "cost": 280, "ambience": 3},
]

const FLOWER_COLORS := [Color("ff6b8b"), Color("ffd23f"), Color("ff9f43"), Color("c56cf0"), Color("ffffff"), Color("ff4757")]
const BULB_COLORS := [Color("fff1c1"), Color("ffd27a"), Color("ff9ec4"), Color("9ee6ff")]


static func item(id: String) -> Dictionary:
	for it in ITEMS:
		if it.id == id:
			return it
	return {}


## Builds a decoration. Returns the nodes created so the caller can animate them in.
## `glows` collects lights and glowing materials that brighten in the evening.
static func build(main, id: String, glows: Array) -> Array:
	var made: Array = []
	match id:
		"plants":
			for p in [Vector3(-11.35, 0, -2.7), Vector3(11.35, 0, -2.7), Vector3(11.35, 0, 9.5)]:
				made.append(_furniture(main, "cactus_medium_A", p, randf() * TAU, 0.8))
			for p in [Vector3(-6.3, 1.0, -4.5), Vector3(6.3, 1.0, -4.5), Vector3(-10.2, 1.0, -4.5)]:
				made.append(_furniture(main, "cactus_small_A", p, randf() * TAU, 0.8))
		"vases", "rugs":
			for t in main.tables:
				made.append_array(build_for_table(main, id, t))
		"bookshelf":
			made.append(_furniture(main, "cabinet_medium_decorated", Vector3(-11.25, 0, 9.0), PI / 2))
			made.append(_furniture(main, "shelf_B_large_decorated", Vector3(-11.75, 1.9, -2.7), PI / 2, 0.75))
		"planters":
			var x: float = main.min_x + 3.0
			while x < 11.0:
				made.append(_planter(main, Vector3(x, 0, 10.55)))
				x += 4.5
		"gallery":
			made.append(_painting(main, "pictureframe_large_A", Vector3(-11.75, 2.3, 4.0), PI / 2, 1))
			made.append(_painting(main, "pictureframe_small_A", Vector3(-11.75, 2.6, 2.6), PI / 2, 2))
			made.append(_painting(main, "pictureframe_small_A", Vector3(-11.75, 2.0, 5.4), PI / 2, 3))
			made.append(_painting(main, "pictureframe_medium", Vector3(11.75, 2.3, -2.7), -PI / 2, 4))
		"lamps":
			for p in [Vector3(-11.3, 0, 1.6), Vector3(11.3, 0, 1.6), Vector3(-11.3, 0, 6.5)]:
				var lamp := _furniture(main, "lamp_standing", p, 0.0, 0.85)
				var light := OmniLight3D.new()
				light.light_color = Color("ffc982")
				light.omni_range = 6.0
				light.light_energy = 0.0
				lamp.add_child(light)
				light.position = Vector3(0, 2.3, 0)
				glows.append({"light": light, "max": 1.6})
				made.append(lamp)
		"awning":
			made.append(_awning(main))
		"lounge":
			made.append(_furniture(main, "couch_pillows", Vector3(17.0, 0, 6.5), PI))
			made.append(_furniture(main, "armchair_pillows", Vector3(14.3, 0, 6.7), PI))
			made.append(_furniture(main, "table_low", Vector3(19.6, 0, 6.6), PI / 2, 0.7))
			made.append(_furniture(main, "cactus_medium_B", Vector3(20.8, 0, 7.2), 0.0, 0.8))
		"fairy_lights":
			var w: float = main.min_x + 0.4
			made.append(_string_lights(main, Vector3(w, 3.7, -3.2), Vector3(w, 3.7, 9.8), glows))
			made.append(_string_lights(main, Vector3(11.6, 3.7, -3.2), Vector3(11.6, 3.7, 9.8), glows))
			made.append(_string_lights(main, Vector3(w, 3.7, -3.4), Vector3(11.6, 3.7, -3.4), glows))
	return made


## Items that belong to each table (also called when a new table is bought).
static func build_for_table(main, id: String, t: Dictionary) -> Array:
	var c: Vector3 = t.center
	if id == "rugs":
		var rug := _furniture(main, "rug_oval_A", c + Vector3(0, 0.01, 0), 0.0, 1.0)
		rug.scale = Vector3(1.55, 1.0, 2.3)
		return [rug]
	if id == "vases":
		var root := Node3D.new()
		main.add_child(root)
		root.position = c + Vector3(0, float(t.get("top_y", 1.0)), 0)
		var col: Color = FLOWER_COLORS.pick_random()
		root.add_child(Outfits._part(Outfits._cyl(0.1, 0.08, 0.24), Color("8fd3ff").lerp(Color.WHITE, 0.3), Vector3(0, 0.12, 0)))
		for i in 3:
			var a := i * TAU / 3.0
			root.add_child(Outfits._part(Outfits._cyl(0.012, 0.012, 0.22), Color("3f8f3a"), Vector3(cos(a) * 0.04, 0.32, sin(a) * 0.04)))
			root.add_child(Outfits._part(Outfits._sphere(0.07), col if i != 1 else FLOWER_COLORS.pick_random(),
				Vector3(cos(a) * 0.06, 0.44, sin(a) * 0.06)))
		return [root]
	return []


static func _furniture(main, model: String, pos: Vector3, rot_y := 0.0, s := 1.0) -> Node3D:
	var n: Node3D = main._scene(FB + model + ".gltf").instantiate()
	main.add_child(n)
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * s
	return n


static func _planter(main, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	main.add_child(root)
	root.position = pos
	root.add_child(Outfits._part(Outfits._box(2.6, 0.55, 0.7), Color("8a5a35"), Vector3(0, 0.27, 0)))
	root.add_child(Outfits._part(Outfits._box(2.4, 0.06, 0.55), Color("4a3020"), Vector3(0, 0.55, 0)))
	for i in 7:
		var x := -1.05 + i * 0.35
		root.add_child(Outfits._part(Outfits._sphere(0.2), Color("4f9a45").lightened(randf() * 0.15), Vector3(x, 0.66, randf_range(-0.08, 0.08))))
		root.add_child(Outfits._part(Outfits._sphere(0.1), FLOWER_COLORS.pick_random(), Vector3(x + 0.06, 0.86, randf_range(-0.1, 0.1))))
	return root


## A KayKit frame with a little abstract painting on its canvas.
static func _painting(main, frame: String, pos: Vector3, rot_y: float, seed_i: int) -> Node3D:
	var f := _furniture(main, frame, pos, rot_y)
	var size: Vector2 = {"pictureframe_large_A": Vector2(0.86, 1.0), "pictureframe_medium": Vector2(0.56, 0.72),
		"pictureframe_small_A": Vector2(0.36, 0.46)}[frame]
	var palettes := [[Color("f4a261"), Color("2a9d8f"), Color("e9c46a")], [Color("e76f51"), Color("264653"), Color("f4f1de")],
		[Color("8ecae6"), Color("ffb703"), Color("219ebc")], [Color("cdb4db"), Color("ffafcc"), Color("a2d2ff")],
		[Color("588157"), Color("dad7cd"), Color("a3b18a")]]
	var pal: Array = palettes[seed_i % palettes.size()]
	f.add_child(Outfits._part(Outfits._box(size.x, size.y, 0.02), pal[2], Vector3(0, 0, 0.16)))
	f.add_child(Outfits._part(Outfits._box(size.x, size.y * 0.38, 0.025), pal[0], Vector3(0, -size.y * 0.31, 0.165)))
	f.add_child(Outfits._part(Outfits._sphere(size.x * 0.2), pal[1], Vector3(size.x * 0.18, size.y * 0.15, 0.16), Vector3.ZERO, Vector3(1, 1, 0.1)))
	return f


static func _awning(main) -> Node3D:
	var root := Node3D.new()
	main.add_child(root)
	var style: String = main.dominant_style()
	if style not in ["bistro", "sarawak"]:
		# the asset pack's awning for the restaurant's main style, over the front door
		var aw := Art.model("shared_awning_" + style)
		root.add_child(aw)
		aw.position = Vector3(12.05, 0, 4.0)
		aw.rotation.y = PI / 2
	# name board beside the door: a hanging pub sign for old style and bistro, neon otherwise
	var board_id := "shared_sign_pub" if style in ["bistro", "oldstyle"] else "shared_sign_neon"
	var board := Art.model(board_id)
	root.add_child(board)
	board.position = Vector3(12.05, 0.3, 6.6)
	board.rotation.y = PI / 2
	var box := AABB()
	for mi in board.find_children("*", "MeshInstance3D", true, false):
		box = mi.get_aabb() if box.size == Vector3.ZERO else box.merge(mi.get_aabb())
	var name_l := Label3D.new()
	name_l.text = main.shown_name()
	name_l.font_size = 56
	name_l.pixel_size = 0.0045 if board_id == "shared_sign_pub" else 0.006
	name_l.width = 900
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.modulate = Color("fff6d8") if board_id == "shared_sign_pub" else Color("ff9ee6")
	name_l.outline_size = 10
	name_l.outline_modulate = Color(0.15, 0.08, 0.03) if board_id == "shared_sign_pub" else Color("5a1060")
	name_l.position = box.get_center() + Vector3(0, 0, box.size.z * 0.5 + 0.03)
	board.add_child(name_l)
	if style != "bistro":
		for z in [2.2, 5.8]:
			var pot2 := _furniture(main, "cactus_medium_A", Vector3(12.9, 0, z), randf() * TAU, 0.7)
			pot2.reparent(root)
		return root
	# striped canopy over the door on the outside of the right wall
	for i in 8:
		var stripe := Outfits._part(Outfits._box(1.7, 0.06, 0.42), Color("d9433a") if i % 2 == 0 else Color("fbf6ea"),
			Vector3(13.0, 3.55, 2.53 + i * 0.42), Vector3(0, 0, -0.35))
		root.add_child(stripe)
	root.add_child(Outfits._part(Outfits._box(0.08, 0.3, 3.4), Color("d9433a"), Vector3(13.8, 3.2, 4.0)))
	# chalkboard sign by the path
	var sign := Node3D.new()
	root.add_child(sign)
	sign.position = Vector3(15.6, 0, 1.7)
	sign.add_child(Outfits._part(Outfits._box(0.08, 1.6, 0.08), Color("6b4428"), Vector3(-0.75, 0.8, 0)))
	sign.add_child(Outfits._part(Outfits._box(0.08, 1.6, 0.08), Color("6b4428"), Vector3(0.75, 0.8, 0)))
	sign.add_child(Outfits._part(Outfits._box(1.6, 1.0, 0.08), Color("2d3a33"), Vector3(0, 1.15, 0)))
	sign.add_child(Outfits._part(Outfits._box(1.7, 0.08, 0.1), Color("6b4428"), Vector3(0, 1.68, 0)))
	var label := Label3D.new()
	label.text = TranslationServer.translate("OPEN\ntoday")
	label.font_size = 64
	label.pixel_size = 0.006
	label.modulate = Color("fff6d8")
	label.outline_size = 0
	label.position = Vector3(0, 1.17, 0.06)
	sign.add_child(label)
	for z in [2.2, 5.8]:
		var pot := _furniture(main, "cactus_medium_A", Vector3(12.9, 0, z), randf() * TAU, 0.7)
		pot.reparent(root)
	return root


## A sagging string of glowing bulbs between two points.
static func _string_lights(main, a: Vector3, b: Vector3, glows: Array) -> Node3D:
	var root := Node3D.new()
	main.add_child(root)
	var n := int(a.distance_to(b) / 0.55)
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t) + Vector3(0, -0.35 * sin(t * PI * 3.0) * sin(t * PI * 3.0), 0)
		var wire := MeshInstance3D.new()
		wire.mesh = Outfits._box(0.02, 0.02, prev.distance_to(p))
		wire.material_override = Outfits._mat(Color("2b2b2b"))
		root.add_child(wire)
		wire.look_at_from_position((prev + p) * 0.5, p, Vector3.UP if absf((p - prev).normalized().y) < 0.99 else Vector3.RIGHT)
		var bulb := MeshInstance3D.new()
		bulb.mesh = Outfits._sphere(0.08)
		var m := StandardMaterial3D.new()
		var col: Color = BULB_COLORS[i % BULB_COLORS.size()]
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.3
		bulb.material_override = m
		root.add_child(bulb)
		bulb.position = p + Vector3(0, -0.1, 0)
		glows.append({"material": m, "max": 2.2, "phase": randf() * TAU})
		prev = p
	return root
