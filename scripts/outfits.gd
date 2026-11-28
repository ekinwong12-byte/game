class_name Outfits
## Turns character descriptions (from assets/characters/models_catalog.json) into looks on the
## KayKit characters: clothes are recoloured with shaders/outfit.gdshader, and hats, face
## accessories, outfit details and hand props are built from simple shapes.

const SHADER := preload("res://shaders/outfit.gdshader")

const TALL_HATS := ["toque_tall", "toque_med", "baker_puff", "tophat", "tophat_tall", "crown", "cowboy"]
const LONG_HAIR := ["ponytail", "twintails", "glam_waves", "long_wavy"]
const BUN_HAIR := ["bun", "bob"]
const BALD := ["none", "bald_sides"]
const SKIRTS := {"dress": 0.42, "gown": 0.62, "kimono": 0.6, "royal_robe": 0.62, "thobe": 0.62, "coat_long": 0.4}


## Builds a look dictionary from one catalog entry.
static func from_catalog(e: Dictionary) -> Dictionary:
	var p: Dictionary = e.get("palette", {})
	var top := Color(p.get("top", "#4A90D9"))
	var bottom := Color(p.get("bottom", "#333333"))
	var a1 := Color(p.get("accent1", "#DC2626"))
	var a2 := Color(p.get("accent2", "#FFFFFF"))
	var hair_style: String = e.get("hair", "short_part")
	var outfit: String = e.get("outfit", "jacket_tee")
	var face: String = e.get("face_accessory", "none")
	var base := "Knight"
	if outfit == "hoodie":
		base = "Rogue_Hooded"
	elif face == "beard" or hair_style in BALD:
		base = "Barbarian"
	elif hair_style in LONG_HAIR:
		base = "Rogue"
	elif hair_style in BUN_HAIR:
		base = "Mage"
	var skin := Color(p.get("skin", "#E2B08B"))
	var hair := Color(p.get("hair", "#3B281E"))
	if base == "Barbarian" and face != "beard":
		hair = skin.darkened(0.12)  # clean-shaven: blend the beard and brows into the skin
	var height: float = e.get("height_m", 1.25)
	if e.get("hat", "none") in TALL_HATS:
		height -= 0.22
	var look := {
		"id": e.get("id", ""), "name": e.get("name", ""), "category": e.get("category", "customers"),
		"base": base, "skin": skin, "hair": hair, "outfit": outfit,
		"shirt": top, "shirt2": top.darkened(0.45), "sleeves": top,
		"pants": bottom, "shoes": bottom.darkened(0.6),
		"hat": e.get("hat", "none"), "hat_color": Color(p.get("hat", p.get("accent1", "#FFFFFF"))),
		"face": face, "prop": e.get("prop", "none"), "a1": a1, "a2": a2,
		"scale": 0.86 * clampf(height / 1.25, 0.84, 1.06),
	}
	match outfit:
		"chef_coat":
			look.neckerchief = a1
			look.shirt2 = a2.darkened(0.15)
		"apron_shirt":
			look.bib_apron = a1
		"striped_apron":
			look.bib_apron = a1
			look.stripes = a2
		"waist_apron_vest":
			look.sleeves = a2
			look.bowtie = a1
			look.apron = bottom.darkened(0.15)
		"tuxedo":
			look.bowtie = a1
			look.shirt_front = a2
		"suit":
			look.tie = a1
			look.shirt_front = a2
		"sweater_vest":
			look.sleeves = a2
		"jacket_tee":
			look.shirt_front = a1
		"overalls":
			look.overalls = bottom
			look.sleeves = top
		"uniform":
			look.badge = a1
		"kimono":
			look.sash = a1
		"royal_robe":
			look.cape = a1
			look.trim = a2
	if SKIRTS.has(outfit):
		look.skirt = top
		look.skirt_len = SKIRTS[outfit]
		if outfit != "coat_long":
			look.pants = top.darkened(0.2)
	return look


# ------------------------------------------------------------------ apply
static func apply(model: Node3D, look: Dictionary) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		var keep := ("Arm" in n or "Body" in n or "Head" in n or "Leg" in n)
		mi.visible = keep
		if not keep:
			continue
		var base_mat := mi.get_active_material(0) as BaseMaterial3D
		if base_mat == null:
			continue
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("albedo_tex", base_mat.albedo_texture)
		m.set_shader_parameter("recolor_skin", true)
		m.set_shader_parameter("skin_color", look.skin)
		if "Head" in n:
			m.set_shader_parameter("recolor_hair", true)
			m.set_shader_parameter("hair_color", look.hair if not "Hooded" in n else look.shirt)
		elif "Body" in n:
			_clothes(m, look.shirt, look.shirt2)
		elif "Arm" in n:
			_clothes(m, look.sleeves, look.shirt2)
		elif "Leg" in n:
			_clothes(m, look.pants, look.shoes)
		mi.material_override = m
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel:
		_accessories(skel, look)


static func _clothes(m: ShaderMaterial, a: Color, b: Color) -> void:
	m.set_shader_parameter("recolor_clothes", true)
	m.set_shader_parameter("primary", a)
	m.set_shader_parameter("secondary", b)


# ------------------------------------------------------------- primitives
static func _mat(c: Color, metal := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.35 if metal else 0.85
	m.metallic = 0.6 if metal else 0.0
	return m


static func _part(mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE, metal := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c, metal)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	return mi


static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 20
	return c


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 16
	s.rings = 8
	return s


static func _dome(r: float) -> SphereMesh:
	var s := _sphere(r)
	s.is_hemisphere = true
	s.height = r
	return s


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _attach(skel: Skeleton3D, bone: String, parts: Array, offset := Transform3D.IDENTITY) -> void:
	if parts.is_empty() or skel.find_bone(bone) < 0:
		return
	var att := BoneAttachment3D.new()
	skel.add_child(att)
	att.bone_name = bone
	var holder := Node3D.new()
	holder.transform = offset
	att.add_child(holder)
	for p in parts:
		holder.add_child(p)


# -------------------------------------------------------------- accessories
static func _accessories(skel: Skeleton3D, look: Dictionary) -> void:
	_attach(skel, "head", _hat(look) + _face(look))
	_attach(skel, "chest", _chest(look))
	_attach(skel, "hips", _hips(look))
	var prop := _prop(look.get("prop", "none"), look)
	# props are modelled pointing along +Y; tilt them forward out of the hand
	_attach(skel, "handslot.r", prop, Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)), Vector3.ZERO))


## Head-bone space: the neck is at 0, the top of the head is about 0.95 up, the face is at z~0.5.
static func _hat(look: Dictionary) -> Array:
	var c: Color = look.get("hat_color", Color.WHITE)
	var white := Color("fbfbf8")
	var h: Array = []
	match look.get("hat", "none"):
		"toque_tall", "toque_med":
			var tall: bool = look.hat == "toque_tall"
			var band_h := 0.55 if tall else 0.4
			h.append(_part(_cyl(0.4, 0.42, band_h), white, Vector3(0, 0.82 + band_h / 2, 0)))
			var top_y := 0.82 + band_h + 0.08
			for i in 5:
				var a := i * TAU / 5.0
				h.append(_part(_sphere(0.26), white, Vector3(cos(a) * 0.22, top_y, sin(a) * 0.22)))
			h.append(_part(_sphere(0.3), white, Vector3(0, top_y + 0.08, 0)))
		"skullcap":
			h.append(_part(_dome(0.53), c, Vector3(0, 0.72, -0.02), Vector3.ZERO, Vector3(1, 0.7, 1)))
		"baker_puff":
			h.append(_part(_cyl(0.46, 0.46, 0.14), c, Vector3(0, 0.84, 0)))
			h.append(_part(_sphere(0.58), c, Vector3(0, 1.08, -0.04), Vector3.ZERO, Vector3(1, 0.62, 1)))
		"bandana":
			h.append(_part(_dome(0.54), c, Vector3(0, 0.74, -0.02), Vector3.ZERO, Vector3(1, 0.75, 1)))
			h.append(_part(_box(0.16, 0.16, 0.16), c.darkened(0.15), Vector3(0, 0.78, -0.55), Vector3(0, 0, PI / 4)))
		"cap":
			h.append(_part(_sphere(0.5), c, Vector3(0, 0.82, 0), Vector3.ZERO, Vector3(1.03, 0.55, 1.03)))
			h.append(_part(_box(0.62, 0.05, 0.42), c.darkened(0.15), Vector3(0, 0.8, 0.55), Vector3(-0.12, 0, 0)))
		"visor":
			h.append(_part(_cyl(0.53, 0.53, 0.12), c, Vector3(0, 0.8, 0)))
			h.append(_part(_box(0.62, 0.04, 0.42), c.darkened(0.1), Vector3(0, 0.78, 0.58), Vector3(-0.15, 0, 0)))
		"beanie":
			h.append(_part(_sphere(0.52), c, Vector3(0, 0.84, -0.02), Vector3.ZERO, Vector3(1.0, 0.62, 1.0)))
			h.append(_part(_cyl(0.53, 0.53, 0.14), c.darkened(0.2), Vector3(0, 0.72, -0.02)))
			h.append(_part(_sphere(0.12), white, Vector3(0, 1.18, -0.02)))
		"sunhat":
			h.append(_part(_cyl(0.9, 0.95, 0.04), Color("e8d39a"), Vector3(0, 0.84, 0)))
			h.append(_part(_cyl(0.42, 0.5, 0.32), Color("e8d39a"), Vector3(0, 1.0, 0)))
			h.append(_part(_cyl(0.51, 0.51, 0.08), c, Vector3(0, 0.89, 0)))
		"beret":
			h.append(_part(_cyl(0.5, 0.56, 0.16), c, Vector3(0.08, 0.95, 0), Vector3(0, 0, -0.18)))
		"cowboy":
			h.append(_part(_cyl(0.95, 0.95, 0.05), c, Vector3(0, 0.86, 0), Vector3(0.08, 0, 0)))
			h.append(_part(_cyl(0.38, 0.46, 0.4), c, Vector3(0, 1.06, 0)))
			h.append(_part(_cyl(0.47, 0.47, 0.07), c.darkened(0.4), Vector3(0, 0.9, 0)))
		"sailor":
			h.append(_part(_cyl(0.5, 0.48, 0.24), white, Vector3(0, 0.92, 0)))
			h.append(_part(_cyl(0.51, 0.51, 0.08), c, Vector3(0, 0.84, 0)))
		"fedora":
			h.append(_part(_cyl(0.72, 0.72, 0.04), c, Vector3(0, 0.86, 0)))
			h.append(_part(_cyl(0.38, 0.45, 0.34), c, Vector3(0, 1.04, 0)))
			h.append(_part(_cyl(0.46, 0.46, 0.08), c.darkened(0.45), Vector3(0, 0.92, 0)))
		"hardhat":
			h.append(_part(_dome(0.56), Color("f2c230") if c.v < 0.2 else c, Vector3(0, 0.76, 0)))
			h.append(_part(_cyl(0.66, 0.66, 0.04), Color("f2c230") if c.v < 0.2 else c, Vector3(0, 0.78, 0.04)))
		"headphones", "cat_headset":
			h.append(_part(_box(0.08, 0.08, 1.1), c, Vector3(0, 1.0, 0), Vector3(0, PI / 2, 0)))
			for x in [-0.55, 0.55]:
				h.append(_part(_cyl(0.16, 0.16, 0.12), c.darkened(0.3), Vector3(x, 0.5, 0), Vector3(0, 0, PI / 2)))
			if look.hat == "cat_headset":
				for x in [-0.32, 0.32]:
					h.append(_part(_box(0.2, 0.2, 0.08), c, Vector3(x, 1.0, 0), Vector3(0, 0, PI / 4)))
		"tophat", "tophat_tall":
			var th := 0.62 if look.hat == "tophat" else 0.85
			var tc := c if c.v > 0.05 else Color("141414")
			h.append(_part(_cyl(0.78, 0.8, 0.05), tc, Vector3(0, 0.86, 0)))
			h.append(_part(_cyl(0.42, 0.44, th), tc, Vector3(0, 0.87 + th / 2, 0)))
			h.append(_part(_cyl(0.45, 0.45, 0.1), Color("d9b44a"), Vector3(0, 0.94, 0)))
		"bowler":
			h.append(_part(_cyl(0.66, 0.66, 0.04), c, Vector3(0, 0.84, 0)))
			h.append(_part(_dome(0.45), c, Vector3(0, 0.86, 0)))
		"crown":
			var gold := Color("e8b92e")
			h.append(_part(_cyl(0.42, 0.4, 0.22), gold, Vector3(0, 0.98, 0), Vector3.ZERO, Vector3.ONE, true))
			for i in 6:
				var a := i * TAU / 6.0
				h.append(_part(_box(0.12, 0.2, 0.06), gold, Vector3(cos(a) * 0.38, 1.16, sin(a) * 0.38),
					Vector3(0, -a + PI / 2, PI / 4), Vector3.ONE, true))
			h.append(_part(_sphere(0.07), Color("d9283a"), Vector3(0, 1.0, 0.42)))
		"tiara":
			h.append(_part(_cyl(0.5, 0.5, 0.06), Color("d8dde6"), Vector3(0, 0.86, 0), Vector3(-0.25, 0, 0), Vector3.ONE, true))
			h.append(_part(_box(0.14, 0.14, 0.04), Color("8fd3ff"), Vector3(0, 0.98, 0.42), Vector3(0, 0, PI / 4)))
		"ghutra":
			h.append(_part(_dome(0.58), white, Vector3(0, 0.74, -0.02), Vector3.ZERO, Vector3(1, 0.8, 1)))
			h.append(_part(_box(1.0, 0.7, 0.08), white, Vector3(0, 0.45, -0.5)))
			h.append(_part(_cyl(0.55, 0.55, 0.08), Color("1a1a1a"), Vector3(0, 0.88, -0.02)))
	return h


static func _face(look: Dictionary) -> Array:
	var f: Array = []
	var dark := Color("1c1c1c")
	match look.get("face", "none"):
		"mustache":
			f.append(_part(_box(0.34, 0.08, 0.06), look.hair if look.base != "Barbarian" else Color("3b281e"),
				Vector3(0, 0.25, 0.53)))
		"blush":
			for x in [-0.3, 0.3]:
				f.append(_part(_box(0.13, 0.06, 0.02), Color("f28ba0"), Vector3(x, 0.3, 0.5)))
		"glasses_round":
			for x in [-0.2, 0.2]:
				f.append(_part(_cyl(0.12, 0.12, 0.03), dark, Vector3(x, 0.42, 0.51), Vector3(PI / 2, 0, 0)))
				f.append(_part(_cyl(0.09, 0.09, 0.035), Color("cfe9ff"), Vector3(x, 0.42, 0.515), Vector3(PI / 2, 0, 0)))
			f.append(_part(_box(0.14, 0.03, 0.03), dark, Vector3(0, 0.44, 0.51)))
		"glasses_square", "sunglasses", "star_shades":
			var lens := Color("9fd3ff")
			if look.face == "sunglasses":
				lens = Color("141414")
			elif look.face == "star_shades":
				lens = Color("ffd23f")
			for x in [-0.2, 0.2]:
				f.append(_part(_box(0.24, 0.16, 0.04), dark if look.face != "star_shades" else Color("ff5fa2"),
					Vector3(x, 0.42, 0.5), Vector3(0, 0, PI / 4 if look.face == "star_shades" else 0.0)))
				f.append(_part(_box(0.18, 0.1, 0.02), lens, Vector3(x, 0.42, 0.52)))
			f.append(_part(_box(0.16, 0.04, 0.04), dark, Vector3(0, 0.45, 0.5)))
		"monocle":
			f.append(_part(_cyl(0.12, 0.12, 0.03), Color("d9b44a"), Vector3(0.2, 0.42, 0.52), Vector3(PI / 2, 0, 0), Vector3.ONE, true))
		"cyber_visor":
			f.append(_part(_box(0.72, 0.13, 0.06), Color("29e6ff"), Vector3(0, 0.42, 0.5)))
		"earpiece":
			f.append(_part(_sphere(0.07), dark, Vector3(0.52, 0.36, 0.05)))
	return f


## Chest-bone space: the neck is ~0.27 up, the chest front is at z~0.35.
static func _chest(look: Dictionary) -> Array:
	var c: Array = []
	if look.has("neckerchief"):
		c.append(_part(_box(0.46, 0.14, 0.12), look.neckerchief, Vector3(0, 0.24, 0.28)))
		c.append(_part(_box(0.16, 0.2, 0.06), look.neckerchief, Vector3(0, 0.12, 0.34), Vector3(0, 0, PI / 4)))
	if look.has("shirt_front"):
		c.append(_part(_box(0.26, 0.32, 0.04), look.shirt_front, Vector3(0, 0.08, 0.35)))
	if look.has("bowtie"):
		c.append(_part(_box(0.13, 0.13, 0.05), look.bowtie, Vector3(-0.08, 0.2, 0.37), Vector3(0, 0, PI / 4)))
		c.append(_part(_box(0.13, 0.13, 0.05), look.bowtie, Vector3(0.08, 0.2, 0.37), Vector3(0, 0, PI / 4)))
		c.append(_part(_box(0.06, 0.06, 0.06), look.bowtie.darkened(0.3), Vector3(0, 0.2, 0.39)))
	if look.has("tie"):
		c.append(_part(_box(0.1, 0.36, 0.04), look.tie, Vector3(0, 0.04, 0.38)))
	if look.has("bib_apron"):
		c.append(_part(_box(0.5, 0.36, 0.04), look.bib_apron, Vector3(0, 0.02, 0.36)))
		if look.has("stripes"):
			for x in [-0.12, 0.12]:
				c.append(_part(_box(0.05, 0.36, 0.045), look.stripes, Vector3(x, 0.02, 0.365)))
	if look.has("overalls"):
		c.append(_part(_box(0.46, 0.32, 0.04), look.overalls, Vector3(0, 0.0, 0.36)))
		for x in [-0.18, 0.18]:
			c.append(_part(_box(0.07, 0.3, 0.04), look.overalls, Vector3(x, 0.2, 0.3), Vector3(-0.3, 0, 0)))
	if look.has("badge"):
		c.append(_part(_box(0.12, 0.12, 0.04), look.badge, Vector3(0.16, 0.12, 0.36), Vector3(0, 0, PI / 4), Vector3.ONE, true))
	if look.has("cape"):
		c.append(_part(_box(0.8, 0.95, 0.06), look.cape, Vector3(0, -0.3, -0.38), Vector3(0.12, 0, 0)))
		c.append(_part(_box(0.84, 0.12, 0.5), look.get("trim", Color.WHITE), Vector3(0, 0.22, -0.1)))
	return c


## Hips-bone space: the waist is ~0.2 up, the front of the legs is at z~0.3.
static func _hips(look: Dictionary) -> Array:
	var h: Array = []
	if look.has("apron"):
		h.append(_part(_box(0.66, 0.42, 0.03), look.apron, Vector3(0, 0.0, 0.31), Vector3(0.12, 0, 0)))
		h.append(_part(_box(0.74, 0.06, 0.05), look.apron.lightened(0.25), Vector3(0, 0.2, 0.29)))
	if look.has("bib_apron"):
		h.append(_part(_box(0.62, 0.46, 0.03), look.bib_apron, Vector3(0, 0.0, 0.32), Vector3(0.1, 0, 0)))
		if look.has("stripes"):
			for x in [-0.12, 0.12]:
				h.append(_part(_box(0.05, 0.46, 0.035), look.stripes, Vector3(x, 0.0, 0.335), Vector3(0.1, 0, 0)))
	if look.has("skirt"):
		var l: float = look.skirt_len
		h.append(_part(_cyl(0.4, 0.58, l), look.skirt, Vector3(0, 0.22 - l / 2, 0)))
	if look.has("sash"):
		h.append(_part(_cyl(0.44, 0.44, 0.14), look.sash, Vector3(0, 0.22, 0)))
	return h


## Props in hand-slot space, modelled along +Y.
static func _prop(prop: String, look: Dictionary) -> Array:
	var wood := Color("8a5a35")
	var steel := Color("c9cdd3")
	var gold := Color("e8b92e")
	var r: Array = []
	match prop:
		"spatula":
			r = [_part(_cyl(0.03, 0.03, 0.45), wood, Vector3(0, 0.2, 0)), _part(_box(0.2, 0.22, 0.02), steel, Vector3(0, 0.52, 0), Vector3.ZERO, Vector3.ONE, true)]
		"frying_pan":
			r = [_part(_cyl(0.03, 0.03, 0.35), Color("222222"), Vector3(0, 0.15, 0)),
				_part(_cyl(0.24, 0.2, 0.06), Color("2a2a2a"), Vector3(0, 0.5, 0), Vector3(PI / 2, 0, 0))]
		"rolling_pin":
			r = [_part(_cyl(0.07, 0.07, 0.6), Color("d9b07a"), Vector3(0, 0.1, 0), Vector3(0, 0, PI / 2))]
		"whisk":
			r = [_part(_cyl(0.03, 0.03, 0.3), steel, Vector3(0, 0.12, 0), Vector3.ZERO, Vector3.ONE, true),
				_part(_sphere(0.1), steel, Vector3(0, 0.38, 0), Vector3.ZERO, Vector3(1, 1.6, 1), true)]
		"cleaver":
			r = [_part(_cyl(0.035, 0.035, 0.25), wood, Vector3(0, 0.1, 0)), _part(_box(0.2, 0.28, 0.03), steel, Vector3(0.06, 0.38, 0), Vector3.ZERO, Vector3.ONE, true)]
		"baguette":
			r = [_part(_cyl(0.07, 0.06, 0.75), Color("d9a45b"), Vector3(0, 0.25, 0))]
		"ladle":
			r = [_part(_cyl(0.025, 0.025, 0.45), steel, Vector3(0, 0.2, 0), Vector3.ZERO, Vector3.ONE, true),
				_part(_dome(0.1), steel, Vector3(0, 0.46, 0.04), Vector3(PI, 0, 0), Vector3.ONE, true)]
		"coffee_pot", "teacup":
			var cup: bool = prop == "teacup"
			r = [_part(_cyl(0.1 if cup else 0.12, 0.08 if cup else 0.13, 0.12 if cup else 0.26), Color("f4f1e8") if cup else Color("3b3b3b"), Vector3(0, 0.12, 0))]
			if cup:
				r.append(_part(_cyl(0.16, 0.16, 0.02), Color("f4f1e8"), Vector3(0, 0.05, 0)))
		"cake_stand", "silver_tray", "cloche_tray", "burger_plate":
			r = [_part(_cyl(0.32, 0.32, 0.03), steel if prop != "burger_plate" else Color("f4f1e8"), Vector3(0, 0.1, 0.1), Vector3(-PI / 2, 0, 0), Vector3.ONE, prop != "burger_plate")]
			if prop == "cake_stand":
				r.append(_part(_cyl(0.18, 0.2, 0.2), Color("f7a8c4"), Vector3(0, 0.1, 0.22), Vector3(-PI / 2, 0, 0)))
			elif prop == "cloche_tray":
				r.append(_part(_dome(0.24), steel, Vector3(0, 0.1, 0.12), Vector3(-PI / 2, 0, 0), Vector3.ONE, true))
			elif prop == "burger_plate":
				r.append(_part(_cyl(0.15, 0.16, 0.14), Color("d08a3e"), Vector3(0, 0.1, 0.2), Vector3(-PI / 2, 0, 0)))
		"golden_fork":
			r = [_part(_cyl(0.025, 0.025, 0.4), gold, Vector3(0, 0.18, 0), Vector3.ZERO, Vector3.ONE, true)]
			for x in [-0.05, 0.0, 0.05]:
				r.append(_part(_box(0.02, 0.14, 0.02), gold, Vector3(x, 0.44, 0), Vector3.ZERO, Vector3.ONE, true))
		"notepad", "menu", "clipboard", "book_stack", "smartphone", "gamepad", "palette":
			var col: Color = {"notepad": Color("fff6d8"), "menu": Color("7a1f2b"), "clipboard": Color("9a6b3d"),
				"book_stack": look.get("a1", Color("2f6fd0")), "smartphone": Color("151515"), "gamepad": Color("2b2b33"),
				"palette": Color("e3c59a")}[prop]
			var size: Vector3 = {"notepad": Vector3(0.18, 0.24, 0.03), "menu": Vector3(0.26, 0.36, 0.03), "clipboard": Vector3(0.24, 0.32, 0.03),
				"book_stack": Vector3(0.26, 0.08, 0.2), "smartphone": Vector3(0.1, 0.18, 0.02), "gamepad": Vector3(0.24, 0.1, 0.12),
				"palette": Vector3(0.3, 0.02, 0.24)}[prop]
			r = [_part(_box(size.x, size.y, size.z), col, Vector3(0, 0.12, 0))]
			if prop == "book_stack":
				r.append(_part(_box(0.24, 0.08, 0.18), look.get("a2", Color("e0a84a")), Vector3(0, 0.2, 0)))
				r.append(_part(_box(0.22, 0.07, 0.17), Color("5fb36b"), Vector3(0, 0.28, 0)))
			elif prop == "clipboard":
				r.append(_part(_box(0.2, 0.26, 0.035), Color("f8f8f8"), Vector3(0, 0.11, 0.005)))
			elif prop == "palette":
				for i in 4:
					r.append(_part(_sphere(0.035), [Color("e2574c"), Color("4a90d9"), Color("f3d34a"), Color("5fb36b")][i],
						Vector3(-0.09 + i * 0.06, 0.14, 0.05)))
		"wine_bottle", "microphone", "magnifying_glass", "wand":
			if prop == "wine_bottle":
				r = [_part(_cyl(0.07, 0.07, 0.26), Color("2f4a2a"), Vector3(0, 0.15, 0)), _part(_cyl(0.025, 0.04, 0.12), Color("2f4a2a"), Vector3(0, 0.34, 0))]
			elif prop == "microphone":
				r = [_part(_cyl(0.03, 0.025, 0.24), Color("222222"), Vector3(0, 0.12, 0)), _part(_sphere(0.07), steel, Vector3(0, 0.27, 0), Vector3.ZERO, Vector3.ONE, true)]
			elif prop == "magnifying_glass":
				r = [_part(_cyl(0.025, 0.025, 0.22), wood, Vector3(0, 0.1, 0)), _part(_cyl(0.12, 0.12, 0.03), gold, Vector3(0, 0.32, 0), Vector3(PI / 2, 0, 0), Vector3.ONE, true)]
			else:
				r = [_part(_cyl(0.015, 0.02, 0.4), Color("2a1b12"), Vector3(0, 0.18, 0)), _part(_box(0.1, 0.1, 0.03), gold, Vector3(0, 0.4, 0), Vector3(0, 0, PI / 4), Vector3.ONE, true)]
		"handbag", "briefcase":
			var bag: Color = look.get("a1", Color("7a3b2e")) if prop == "handbag" else Color("5a3a22")
			r = [_part(_box(0.3 if prop == "handbag" else 0.42, 0.22 if prop == "handbag" else 0.3, 0.1), bag, Vector3(0, -0.18, 0), Vector3(-PI / 2, 0, 0))]
		"cane", "umbrella":
			r = [_part(_cyl(0.025, 0.025, 0.95), Color("3a2516") if prop == "cane" else look.get("a1", Color("2f6fd0")), Vector3(0, -0.35, 0), Vector3(-PI / 2, 0, 0))]
		"wrench":
			r = [_part(_box(0.05, 0.36, 0.03), steel, Vector3(0, 0.16, 0), Vector3.ZERO, Vector3.ONE, true), _part(_box(0.14, 0.08, 0.03), steel, Vector3(0, 0.36, 0), Vector3.ZERO, Vector3.ONE, true)]
		"guitar":
			r = [_part(_cyl(0.2, 0.2, 0.08), Color("b5652b"), Vector3(0, 0.0, 0), Vector3(PI / 2, 0, 0)),
				_part(_box(0.06, 0.5, 0.04), Color("3a2516"), Vector3(0, 0.38, 0))]
		"camera":
			r = [_part(_box(0.22, 0.14, 0.1), Color("1e1e1e"), Vector3(0, 0.1, 0)), _part(_cyl(0.05, 0.05, 0.08), Color("444444"), Vector3(0, 0.1, 0.08), Vector3(PI / 2, 0, 0))]
		"trophy":
			r = [_part(_cyl(0.07, 0.05, 0.06), gold, Vector3(0, 0.05, 0), Vector3.ZERO, Vector3.ONE, true),
				_part(_cyl(0.13, 0.06, 0.18), gold, Vector3(0, 0.2, 0), Vector3.ZERO, Vector3.ONE, true)]
	return r
