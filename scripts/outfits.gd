class_name Outfits
## Builds role looks (chef, waiter, customer, VIP) on top of the KayKit characters:
## recolours clothes with shaders/outfit.gdshader and adds simple accessories.

const SHADER := preload("res://shaders/outfit.gdshader")

const SKIN := [Color("efc3a2"), Color("e2b08b"), Color("d39a72"), Color("b07850"), Color("8a5a3c"), Color("5e3b28")]
const HAIR := [Color("1d1714"), Color("3b2618"), Color("6b4428"), Color("b98a4e"), Color("e0c27a"),
		Color("a2432a"), Color("8d8d8d"), Color("d8d8d8"), Color("d46a9a"), Color("4a7bd0")]
const SHIRTS := [Color("e2574c"), Color("f2a541"), Color("f3d34a"), Color("5fb36b"), Color("3fa7a0"),
		Color("4a90d9"), Color("6f6bd6"), Color("b565c9"), Color("ef7fa8"), Color("f4f1e8"),
		Color("2f3640"), Color("8fb7d6"), Color("c2d66b"), Color("9a6b4f")]
const PANTS := [Color("3f5f8f"), Color("2c3e5c"), Color("c8b48a"), Color("2b2b2b"), Color("6d6d6d"),
		Color("6a4a32"), Color("4f6b3a"), Color("8c3a3a")]
const SHOES := [Color("1e1e1e"), Color("4a3326"), Color("e8e8e8"), Color("7a2e2e")]
const HATS := ["none", "none", "none", "cap", "beanie", "sunhat", "beret"]

const CUSTOMER_BASES := ["Knight", "Mage", "Rogue", "Rogue_Hooded", "Barbarian"]


static func customer_look(vip := false) -> Dictionary:
	var shirt: Color = SHIRTS.pick_random()
	var look := {
		"base": CUSTOMER_BASES.pick_random(),
		"skin": SKIN.pick_random(),
		"hair": HAIR[randi() % (HAIR.size() if randf() < 0.15 else 8)],
		"shirt": shirt,
		"shirt2": shirt.darkened(0.45),
		"sleeves": shirt if randf() < 0.6 else SHIRTS.pick_random(),
		"pants": PANTS.pick_random(),
		"shoes": SHOES.pick_random(),
		"hat": HATS.pick_random(),
		"hat_color": SHIRTS.pick_random(),
		"glasses": randf() < 0.25,
		"scale": randf_range(0.78, 0.9),
	}
	if vip:
		look.merge({"shirt": Color("2b2140"), "shirt2": Color("d9b44a"), "sleeves": Color("2b2140"),
			"pants": Color("1f1a2e"), "shoes": Color("111111"), "hat": "tophat", "glasses": randf() < 0.5,
			"base": ["Knight", "Rogue", "Mage"].pick_random(), "vip": true}, true)
	return look


static func chef_look() -> Dictionary:
	return {"base": "Knight", "skin": SKIN.pick_random(), "hair": HAIR[randi() % 7],
		"shirt": Color("f7f5ef"), "shirt2": Color("d9d4c7"), "sleeves": Color("f7f5ef"),
		"pants": Color("3a3a3a"), "shoes": Color("1a1a1a"), "hat": "toque", "neckerchief": Color("d9433a"),
		"glasses": false, "scale": 0.86}


static func waiter_look() -> Dictionary:
	return {"base": "Rogue", "skin": SKIN.pick_random(), "hair": HAIR[randi() % 7],
		"shirt": Color("1f1f24"), "shirt2": Color("f4f2ec"), "sleeves": Color("f4f2ec"),
		"pants": Color("1b1b1f"), "shoes": Color("0f0f0f"), "hat": "none", "bowtie": Color("c8282e"),
		"apron": Color("161618"), "glasses": false, "scale": 0.86}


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


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


static func _part(mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c)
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


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _attach(skel: Skeleton3D, bone: String, parts: Array) -> void:
	if skel.find_bone(bone) < 0:
		return
	var att := BoneAttachment3D.new()
	skel.add_child(att)
	att.bone_name = bone
	for p in parts:
		att.add_child(p)


## Accessory positions are in bone space (head bone sits at the neck, the head top is ~0.95 above).
static func _accessories(skel: Skeleton3D, look: Dictionary) -> void:
	var head: Array = []
	var hat_c: Color = look.get("hat_color", Color.WHITE)
	match look.get("hat", "none"):
		"toque":
			var white := Color("fbfbf8")
			head.append(_part(_cyl(0.4, 0.42, 0.42), white, Vector3(0, 1.02, 0)))
			for i in 5:
				var a := i * TAU / 5.0
				head.append(_part(_sphere(0.26), white, Vector3(cos(a) * 0.22, 1.3, sin(a) * 0.22)))
			head.append(_part(_sphere(0.3), white, Vector3(0, 1.38, 0)))
		"cap":
			head.append(_part(_sphere(0.5), hat_c, Vector3(0, 0.82, 0), Vector3.ZERO, Vector3(1.03, 0.55, 1.03)))
			head.append(_part(_box(0.62, 0.05, 0.42), hat_c.darkened(0.15), Vector3(0, 0.8, 0.55), Vector3(-0.12, 0, 0)))
		"beanie":
			head.append(_part(_sphere(0.52), hat_c, Vector3(0, 0.84, -0.02), Vector3.ZERO, Vector3(1.0, 0.62, 1.0)))
			head.append(_part(_cyl(0.53, 0.53, 0.14), hat_c.darkened(0.2), Vector3(0, 0.72, -0.02)))
			head.append(_part(_sphere(0.12), Color("f4f1e8"), Vector3(0, 1.18, -0.02)))
		"sunhat":
			head.append(_part(_cyl(0.9, 0.95, 0.04), Color("e8d39a"), Vector3(0, 0.84, 0)))
			head.append(_part(_cyl(0.42, 0.5, 0.32), Color("e8d39a"), Vector3(0, 1.0, 0)))
			head.append(_part(_cyl(0.51, 0.51, 0.08), hat_c, Vector3(0, 0.89, 0)))
		"beret":
			head.append(_part(_cyl(0.5, 0.56, 0.16), hat_c, Vector3(0.08, 0.95, 0), Vector3(0, 0, -0.18)))
		"tophat":
			head.append(_part(_cyl(0.78, 0.8, 0.05), Color("141414"), Vector3(0, 0.86, 0)))
			head.append(_part(_cyl(0.42, 0.44, 0.62), Color("141414"), Vector3(0, 1.18, 0)))
			head.append(_part(_cyl(0.45, 0.45, 0.1), Color("d9b44a"), Vector3(0, 0.94, 0)))
	if look.get("glasses", false):
		var frame := Color("1c1c1c")
		for x in [-0.2, 0.2]:
			head.append(_part(_box(0.24, 0.16, 0.04), frame, Vector3(x, 0.42, 0.5)))
			head.append(_part(_box(0.18, 0.1, 0.02), Color("9fd3ff"), Vector3(x, 0.42, 0.52)))
		head.append(_part(_box(0.16, 0.04, 0.04), frame, Vector3(0, 0.45, 0.5)))
	if not head.is_empty():
		_attach(skel, "head", head)

	var chest: Array = []
	if look.has("neckerchief"):
		chest.append(_part(_box(0.46, 0.14, 0.12), look.neckerchief, Vector3(0, 0.24, 0.28)))
		chest.append(_part(_box(0.16, 0.2, 0.06), look.neckerchief, Vector3(0, 0.12, 0.34), Vector3(0, 0, PI / 4)))
	if look.has("bowtie"):
		chest.append(_part(_box(0.13, 0.13, 0.05), look.bowtie, Vector3(-0.08, 0.2, 0.36), Vector3(0, 0, PI / 4)))
		chest.append(_part(_box(0.13, 0.13, 0.05), look.bowtie, Vector3(0.08, 0.2, 0.36), Vector3(0, 0, PI / 4)))
		chest.append(_part(_box(0.06, 0.06, 0.06), look.bowtie.darkened(0.3), Vector3(0, 0.2, 0.38)))
	if look.get("vip", false):
		chest.append(_part(_box(0.12, 0.3, 0.05), Color("d9b44a"), Vector3(0, 0.05, 0.37)))
	if not chest.is_empty():
		_attach(skel, "chest", chest)

	if look.has("apron"):
		_attach(skel, "hips", [
			_part(_box(0.66, 0.42, 0.03), look.apron, Vector3(0, 0.0, 0.31), Vector3(0.12, 0, 0)),
			_part(_box(0.74, 0.06, 0.05), look.apron.lightened(0.25), Vector3(0, 0.2, 0.29)),
		])
