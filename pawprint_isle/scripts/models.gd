class_name Models
extends RefCounted
## Builds every procedural model on the island out of simple rounded shapes:
## chibi animal villagers, the player, trees, flowers, rocks, houses, the market stall and item props.
## Characters face +Z; turn them with rotation.y = atan2(dir.x, dir.z).

static var _mats := {}
static var _meshes := {}


# ---------------------------------------------------------------------------------------------
# Materials and meshes (cached)
# ---------------------------------------------------------------------------------------------

static func mat(c: Color, rough := 0.85, emit := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [c.to_html(true), rough, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	if c.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


static func sphere(r: float, segs := 16) -> SphereMesh:
	var key := "s%.3f_%d" % [r, segs]
	if not _meshes.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = segs
		m.rings = maxi(4, segs / 2)
		_meshes[key] = m
	return _meshes[key]


static func capsule(r: float, h: float) -> CapsuleMesh:
	var key := "c%.3f_%.3f" % [r, h]
	if not _meshes.has(key):
		var m := CapsuleMesh.new()
		m.radius = r
		m.height = maxf(h, r * 2.0)
		m.radial_segments = 12
		m.rings = 4
		_meshes[key] = m
	return _meshes[key]


static func cylinder(top: float, bottom: float, h: float, segs := 12) -> CylinderMesh:
	var key := "y%.3f_%.3f_%.3f_%d" % [top, bottom, h, segs]
	if not _meshes.has(key):
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = h
		m.radial_segments = segs
		m.rings = 1
		_meshes[key] = m
	return _meshes[key]


static func box(size: Vector3) -> BoxMesh:
	var key := "b%s" % [size]
	if not _meshes.has(key):
		var m := BoxMesh.new()
		m.size = size
		_meshes[key] = m
	return _meshes[key]


static func prism(size: Vector3) -> PrismMesh:
	var key := "p%s" % [size]
	if not _meshes.has(key):
		var m := PrismMesh.new()
		m.size = size
		_meshes[key] = m
	return _meshes[key]


static func part(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, scl := Vector3.ONE,
		rot := Vector3.ZERO, nm := "", emit := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, 0.85, emit)
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	if nm != "":
		mi.name = nm
	parent.add_child(mi)
	return mi


static func pivot(parent: Node3D, nm: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = pos
	parent.add_child(n)
	return n


## A soft dark blob under a character or prop: makes everything feel grounded.
static func blob_shadow(parent: Node3D, radius: float) -> void:
	var mi := part(parent, cylinder(radius, radius, 0.01, 20), Color(0.1, 0.15, 0.1, 0.28), Vector3(0, 0.03, 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Shadow"


# ---------------------------------------------------------------------------------------------
# Characters
# ---------------------------------------------------------------------------------------------

## spec: species (cat, dog, bunny, bear, frog, hedgehog, human), fur, accent, shirt,
## and for humans skin, hair, pants.
static func build_critter(spec: Dictionary) -> Node3D:
	var root := Node3D.new()
	var species := str(spec.get("species", "cat"))
	var fur: Color = spec.get("fur", Color(1, 0.9, 0.8))
	var accent: Color = spec.get("accent", fur.darkened(0.15))
	var shirt: Color = spec.get("shirt", Color(0.5, 0.7, 1.0))
	var skin := fur
	if species == "human":
		skin = spec.get("skin", Color(1.0, 0.85, 0.72))
	var legs: Color = spec.get("pants", skin if species != "human" else Color(0.35, 0.45, 0.7))
	var shoe := Color(0.45, 0.3, 0.25) if species == "human" else skin.darkened(0.08)
	var dark := Color(0.13, 0.1, 0.12)

	blob_shadow(root, 0.32)

	# Legs pivot at the hips so they can swing.
	for side in [-1.0, 1.0]:
		var hip := pivot(root, "LegL" if side < 0.0 else "LegR", Vector3(0.11 * side, 0.3, 0))
		part(hip, capsule(0.085, 0.3), legs, Vector3(0, -0.12, 0))
		part(hip, sphere(0.095), shoe, Vector3(0, -0.25, 0.035), Vector3(1.0, 0.6, 1.3))

	# Body
	var body := pivot(root, "Body", Vector3(0, 0.3, 0))
	part(body, sphere(0.25), shirt, Vector3(0, 0.17, 0), Vector3(1.0, 1.05, 0.9))
	part(body, sphere(0.12), shirt.lightened(0.35), Vector3(0, 0.33, 0.12), Vector3(1.3, 0.45, 0.8))  # collar
	if species != "human":
		part(body, sphere(0.15), accent if species != "frog" else fur.lightened(0.4), Vector3(0, 0.08, 0.13), Vector3(1.0, 0.9, 0.6))

	# Arms pivot at the shoulders.
	for side in [-1.0, 1.0]:
		var sh := pivot(root, "ArmL" if side < 0.0 else "ArmR", Vector3(0.24 * side, 0.6, 0))
		sh.rotation.z = 0.3 * side
		part(sh, capsule(0.065, 0.24), shirt, Vector3(0, -0.1, 0))
		part(sh, sphere(0.07), skin, Vector3(0, -0.23, 0))

	# Head (everything on the face moves with it)
	var head := pivot(root, "Head", Vector3(0, 0.7, 0))
	part(head, sphere(0.33, 20), skin, Vector3(0, 0.26, 0), Vector3(1.08, 0.95, 1.0))
	if species == "frog":
		for side in [-1.0, 1.0]:
			part(head, sphere(0.11), skin, Vector3(0.15 * side, 0.5, 0.1))
			part(head, sphere(0.075), Color.WHITE, Vector3(0.15 * side, 0.53, 0.17))
			part(head, sphere(0.045), dark, Vector3(0.15 * side, 0.54, 0.23), Vector3(0.9, 1.1, 0.5))
			part(head, sphere(0.016), Color.WHITE, Vector3(0.15 * side + 0.015, 0.56, 0.255))
		part(head, box(Vector3(0.2, 0.018, 0.02)), dark, Vector3(0, 0.17, 0.32))
	else:
		for side in [-1.0, 1.0]:
			part(head, sphere(0.055), dark, Vector3(0.12 * side, 0.28, 0.29), Vector3(0.8, 1.15, 0.5))
			part(head, sphere(0.018), Color.WHITE, Vector3(0.12 * side + 0.02, 0.31, 0.315))
	for side in [-1.0, 1.0]:
		part(head, sphere(0.06), Color(1.0, 0.55, 0.6, 0.75), Vector3(0.21 * side, 0.18, 0.26), Vector3(1.3, 0.6, 0.3))

	match species:
		"cat":
			_muzzle(head, accent.lightened(0.5), Color(1.0, 0.55, 0.6))
			for side in [-1.0, 1.0]:
				part(head, prism(Vector3(0.2, 0.22, 0.08)), skin, Vector3(0.19 * side, 0.55, -0.02), Vector3.ONE, Vector3(0, 0, -0.35 * side))
				part(head, prism(Vector3(0.11, 0.13, 0.05)), Color(1.0, 0.7, 0.72), Vector3(0.19 * side, 0.53, 0.015), Vector3.ONE, Vector3(0, 0, -0.35 * side))
				part(head, sphere(0.05), accent, Vector3(0.1 * side, 0.5, 0.15), Vector3(1.4, 0.6, 0.6))
			var tail := pivot(body, "Tail", Vector3(0, 0.1, -0.2))
			part(tail, capsule(0.045, 0.45), accent, Vector3(0, 0.15, -0.08), Vector3.ONE, Vector3(-0.6, 0, 0))
		"dog":
			_muzzle(head, accent, dark)
			for side in [-1.0, 1.0]:
				part(head, sphere(0.13), fur.darkened(0.12), Vector3(0.31 * side, 0.3, -0.02), Vector3(0.45, 1.1, 0.7), Vector3(0, 0, 0.35 * side))
			var tail := pivot(body, "Tail", Vector3(0, 0.15, -0.2))
			part(tail, capsule(0.055, 0.2), fur, Vector3(0, 0.06, -0.05), Vector3.ONE, Vector3(-0.8, 0, 0))
		"bunny":
			part(head, sphere(0.03), Color(1.0, 0.5, 0.6), Vector3(0, 0.2, 0.33))
			for side in [-1.0, 1.0]:
				part(head, capsule(0.07, 0.48), skin, Vector3(0.11 * side, 0.72, -0.03), Vector3(1, 1, 0.7), Vector3(0, 0, -0.12 * side))
				part(head, capsule(0.04, 0.36), accent, Vector3(0.11 * side, 0.72, 0.012), Vector3(1, 1, 0.5), Vector3(0, 0, -0.12 * side))
			part(body, sphere(0.085), Color.WHITE, Vector3(0, 0.1, -0.24))
		"bear":
			_muzzle(head, accent, dark)
			for side in [-1.0, 1.0]:
				part(head, sphere(0.1), skin, Vector3(0.22 * side, 0.52, -0.02), Vector3(1, 1, 0.6))
				part(head, sphere(0.055), accent, Vector3(0.22 * side, 0.52, 0.02), Vector3(1, 1, 0.4))
			part(body, sphere(0.07), skin, Vector3(0, 0.08, -0.24))
		"hedgehog":
			_muzzle(head, accent.lightened(0.6), dark)
			var spike_col := accent
			for i in range(9):
				var a := -1.2 + i * 0.3
				part(head, cylinder(0.0, 0.08, 0.26, 6), spike_col, Vector3(sin(a) * 0.25, 0.36 + cos(a * 1.3) * 0.08, -0.2),
					Vector3.ONE, Vector3(-1.1, 0, -a * 0.8))
			for i in range(5):
				var a2 := -0.8 + i * 0.4
				part(body, cylinder(0.0, 0.07, 0.22, 6), spike_col, Vector3(sin(a2) * 0.18, 0.22, -0.2), Vector3.ONE, Vector3(-1.3, 0, -a2))
			for side in [-1.0, 1.0]:
				part(head, sphere(0.06), skin, Vector3(0.22 * side, 0.5, 0.02))
		"frog":
			pass
		"human":
			_human_hair(head, spec, skin)
	return root


## Hair styles, eye colour and hats for the player (see the character creator).
const HAIR_STYLES := ["Short", "Bob", "Pigtails", "Spiky", "Bun", "Long"]
const HATS := ["None", "Leaf", "Cap", "Beanie", "Flower", "Straw Hat", "Bunny Ears"]


static func _human_hair(head: Node3D, spec: Dictionary, skin: Color) -> void:
	var hair: Color = spec.get("hair", Color(0.45, 0.28, 0.18))
	var style := str(spec.get("hair_style", "Short"))
	var eye: Color = spec.get("eyes", Color(0.13, 0.1, 0.12))
	# Recolour the eyes (they were built dark).
	for c in head.get_children():
		var mi := c as MeshInstance3D
		if mi != null and mi.mesh is SphereMesh and is_equal_approx((mi.mesh as SphereMesh).radius, 0.055):
			mi.material_override = mat(eye)
	part(head, sphere(0.35, 20), hair, Vector3(0, 0.33, -0.06), Vector3(1.1, 0.9, 1.02))
	part(head, sphere(0.12), hair, Vector3(-0.12, 0.47, 0.22), Vector3(1.4, 0.6, 0.8), Vector3(0, 0, 0.3))
	part(head, sphere(0.1), hair, Vector3(0.14, 0.46, 0.22), Vector3(1.3, 0.6, 0.8), Vector3(0, 0, -0.4))
	match style:
		"Bob":
			for side in [-1.0, 1.0]:
				part(head, sphere(0.16), hair, Vector3(0.27 * side, 0.2, -0.02), Vector3(0.7, 1.2, 1.0))
			part(head, sphere(0.3), hair, Vector3(0, 0.2, -0.12), Vector3(1.15, 0.9, 0.9))
		"Pigtails":
			for side in [-1.0, 1.0]:
				part(head, sphere(0.04), Color(1.0, 0.45, 0.55), Vector3(0.33 * side, 0.36, -0.08))
				part(head, capsule(0.09, 0.36), hair, Vector3(0.42 * side, 0.2, -0.1), Vector3.ONE, Vector3(0, 0, 0.4 * side))
		"Spiky":
			for i in range(6):
				var a := -1.1 + i * 0.44
				part(head, cylinder(0.0, 0.09, 0.24, 6), hair, Vector3(sin(a) * 0.24, 0.55 + cos(a) * 0.05, -0.05 - absf(a) * 0.04),
					Vector3.ONE, Vector3(-0.3, 0, -a * 0.9))
		"Bun":
			part(head, sphere(0.14), hair, Vector3(0, 0.62, -0.12))
			part(head, cylinder(0.08, 0.08, 0.04, 10), Color(1.0, 0.45, 0.55), Vector3(0, 0.55, -0.1), Vector3.ONE, Vector3(-0.4, 0, 0))
		"Long":
			part(head, sphere(0.3), hair, Vector3(0, 0.12, -0.16), Vector3(1.15, 1.25, 0.8))
			part(head, capsule(0.24, 0.6), hair, Vector3(0, -0.05, -0.2), Vector3(1.2, 1.0, 0.6))
	part(head, sphere(0.025), skin.darkened(0.15), Vector3(0, 0.2, 0.33))
	part(head, box(Vector3(0.07, 0.015, 0.02)), Color(0.6, 0.3, 0.3), Vector3(0, 0.13, 0.315))
	var hat_col: Color = spec.get("hat_color", Color(0.95, 0.45, 0.4))
	match str(spec.get("hat", "Leaf")):
		"Leaf":
			part(head, sphere(0.06), Color(0.4, 0.8, 0.35), Vector3(0.05, 0.65, 0.0), Vector3(1.4, 0.4, 0.8), Vector3(0, 0.5, 0.4))
		"Cap":
			part(head, sphere(0.36, 20), hat_col, Vector3(0, 0.4, -0.04), Vector3(1.05, 0.7, 1.05))
			part(head, cylinder(0.2, 0.2, 0.03, 14), hat_col.darkened(0.1), Vector3(0, 0.45, 0.28), Vector3(1.0, 1.0, 0.8))
		"Beanie":
			part(head, sphere(0.37, 20), hat_col, Vector3(0, 0.42, -0.04), Vector3(1.05, 0.75, 1.05))
			part(head, sphere(0.08), Color.WHITE, Vector3(0, 0.72, -0.04))
		"Flower":
			for i in range(5):
				var a2 := TAU * i / 5.0
				part(head, sphere(0.045), hat_col, Vector3(0.22 + cos(a2) * 0.06, 0.55 + sin(a2) * 0.06, 0.12))
			part(head, sphere(0.035), Color(1.0, 0.85, 0.3), Vector3(0.22, 0.55, 0.14))
		"Straw Hat":
			part(head, cylinder(0.55, 0.55, 0.03, 20), Color(0.95, 0.82, 0.5), Vector3(0, 0.5, -0.03))
			part(head, cylinder(0.28, 0.32, 0.2, 16), Color(0.95, 0.82, 0.5), Vector3(0, 0.6, -0.03))
			part(head, cylinder(0.325, 0.325, 0.06, 16), hat_col, Vector3(0, 0.53, -0.03))
		"Bunny Ears":
			for side in [-1.0, 1.0]:
				part(head, capsule(0.06, 0.42), Color.WHITE, Vector3(0.12 * side, 0.75, -0.04), Vector3(1, 1, 0.6), Vector3(0, 0, -0.15 * side))
				part(head, capsule(0.035, 0.3), Color(1.0, 0.7, 0.8), Vector3(0.12 * side, 0.75, -0.015), Vector3(1, 1, 0.4), Vector3(0, 0, -0.15 * side))


static func _muzzle(head: Node3D, col: Color, nose: Color) -> void:
	part(head, sphere(0.11), col, Vector3(0, 0.17, 0.27), Vector3(1.3, 0.8, 0.8))
	part(head, sphere(0.04), nose, Vector3(0, 0.21, 0.355), Vector3(1.2, 0.8, 0.8))


## Poses a critter. t is time in seconds; move is 0 (standing) .. 1 (walking) .. 2 (running).
static func animate(root: Node3D, t: float, move: float) -> void:
	var speed := 9.0 + move * 3.0
	var swing := sin(t * speed) * minf(move, 1.5)
	var ll := root.get_node_or_null("LegL") as Node3D
	var lr := root.get_node_or_null("LegR") as Node3D
	var al := root.get_node_or_null("ArmL") as Node3D
	var ar := root.get_node_or_null("ArmR") as Node3D
	var body := root.get_node_or_null("Body") as Node3D
	var head := root.get_node_or_null("Head") as Node3D
	if ll != null:
		ll.rotation.x = swing * 0.6
		lr.rotation.x = -swing * 0.6
	if al != null:
		al.rotation.x = -swing * 0.5
		ar.rotation.x = swing * 0.5
	var bob := absf(sin(t * speed)) * 0.035 * minf(move, 1.5)
	var breathe := sin(t * 2.0) * 0.012 * (1.0 - minf(move, 1.0))
	if body != null:
		body.position.y = 0.3 + bob
		body.scale = Vector3(1.0 - breathe, 1.0 + breathe, 1.0 - breathe)
	if head != null:
		head.position.y = 0.7 + bob + breathe * 0.5
		head.rotation.z = sin(t * 1.3) * 0.05 * (1.0 - minf(move, 1.0))
	var tail := root.get_node_or_null("Body/Tail") as Node3D
	if tail != null:
		tail.rotation.y = sin(t * 5.0) * 0.4


## A happy little hop with arms up (when catching something or receiving a gift).
static func cheer(root: Node3D) -> void:
	var tw := root.create_tween()
	var al := root.get_node_or_null("ArmL") as Node3D
	var ar := root.get_node_or_null("ArmR") as Node3D
	if al != null:
		al.rotation.z = -2.6
		ar.rotation.z = 2.6
	tw.tween_property(root, "position:y", 0.35, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.4)
	if al != null:
		tw.tween_property(al, "rotation:z", -0.3, 0.15)
		tw.parallel().tween_property(ar, "rotation:z", 0.3, 0.15)


# ---------------------------------------------------------------------------------------------
# Nature
# ---------------------------------------------------------------------------------------------

const TRUNK := Color(0.55, 0.38, 0.25)

## Returns {node, crown, spots}: spots are local positions where fruit hangs.
static func build_tree(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var root := Node3D.new()
	blob_shadow(root, 0.9)
	var crown := Node3D.new()
	crown.name = "Crown"
	var spots := []
	var g := Color(0.35, 0.72, 0.35).lerp(Color(0.5, 0.78, 0.3), rng.randf())
	match kind:
		"palm":
			var lean := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
			var p := Vector3.ZERO
			for i in range(6):
				part(root, cylinder(0.13 - i * 0.008, 0.16 - i * 0.008, 0.48, 8), Color(0.7, 0.55, 0.38).darkened(0.08 * (i % 2)),
					p + Vector3(0, 0.24, 0), Vector3.ONE, Vector3(lean.z * 0.5, 0, -lean.x * 0.5))
				p += Vector3(lean.x * 0.25, 0.46, lean.z * 0.25)
			crown.position = p
			root.add_child(crown)
			for i in range(7):
				var a := TAU * i / 7.0
				var leaf := Node3D.new()
				leaf.rotation = Vector3(0, a, 0)
				crown.add_child(leaf)
				part(leaf, box(Vector3(0.42, 0.04, 1.5)), Color(0.3, 0.68, 0.3), Vector3(0, -0.2, 0.68), Vector3.ONE, Vector3(0.4, 0, 0))
			part(crown, sphere(0.2), Color(0.35, 0.6, 0.25), Vector3.ZERO)
			for i in range(3):
				var a2 := TAU * i / 3.0 + 0.4
				spots.append(Vector3(cos(a2) * 0.22, -0.2, sin(a2) * 0.22))
		"cedar":
			part(root, cylinder(0.14, 0.2, 1.0), TRUNK, Vector3(0, 0.5, 0))
			crown.position = Vector3(0, 0.9, 0)
			root.add_child(crown)
			var dg := g.darkened(0.2)
			part(crown, cylinder(0.0, 1.0, 1.3, 10), dg, Vector3(0, 0.6, 0))
			part(crown, cylinder(0.0, 0.8, 1.1, 10), dg.lightened(0.06), Vector3(0, 1.2, 0))
			part(crown, cylinder(0.0, 0.55, 0.9, 10), dg.lightened(0.12), Vector3(0, 1.75, 0))
		_:
			part(root, cylinder(0.17, 0.25, 1.5, 10), TRUNK, Vector3(0, 0.75, 0))
			for side in [-1.0, 1.0]:
				part(root, cylinder(0.05, 0.08, 0.6, 6), TRUNK, Vector3(0.22 * side, 1.25, 0), Vector3.ONE, Vector3(0, 0, -0.7 * side))
			crown.position = Vector3(0, 1.5, 0)
			root.add_child(crown)
			part(crown, sphere(0.95), g, Vector3(0, 0.65, 0))
			part(crown, sphere(0.68), g.lightened(0.06), Vector3(0.6, 0.35, 0.25))
			part(crown, sphere(0.7), g.darkened(0.05), Vector3(-0.55, 0.4, -0.1))
			part(crown, sphere(0.62), g.lightened(0.03), Vector3(0.1, 0.32, -0.6))
			part(crown, sphere(0.6), g.lightened(0.1), Vector3(-0.1, 1.25, 0.1))
			spots = [Vector3(0.55, 0.2, 0.75), Vector3(-0.6, 0.35, 0.6), Vector3(0.05, 0.05, 0.95)]
	return {"node": root, "crown": crown, "spots": spots}


static func build_fruit(id: String) -> Node3D:
	var n := Node3D.new()
	var col: Color = Data.item(id)["color"]
	match id:
		"coconut":
			part(n, sphere(0.16), col, Vector3.ZERO)
		"pear":
			part(n, sphere(0.12), col, Vector3(0, -0.03, 0))
			part(n, sphere(0.08), col, Vector3(0, 0.09, 0))
			part(n, cylinder(0.012, 0.012, 0.08, 4), TRUNK, Vector3(0, 0.18, 0))
		_:
			part(n, sphere(0.13), col, Vector3.ZERO)
			part(n, cylinder(0.012, 0.012, 0.08, 4), TRUNK, Vector3(0, 0.15, 0))
			part(n, sphere(0.04), Color(0.35, 0.7, 0.3), Vector3(0.05, 0.16, 0), Vector3(1.5, 0.4, 0.8))
	return n


static func build_flower(id: String) -> Node3D:
	var n := Node3D.new()
	var col: Color = Data.item(id)["color"]
	part(n, cylinder(0.018, 0.022, 0.32, 5), Color(0.3, 0.6, 0.3), Vector3(0, 0.16, 0))
	part(n, sphere(0.06), Color(0.35, 0.68, 0.32), Vector3(0.06, 0.1, 0), Vector3(1.4, 0.3, 0.7), Vector3(0, 0, 0.5))
	if id == "tulip":
		part(n, sphere(0.085), col, Vector3(0, 0.36, 0), Vector3(1, 1.25, 1))
	elif id == "bluebell":
		for i in range(3):
			part(n, cylinder(0.02, 0.055, 0.08, 8), col, Vector3(0.04 * (i - 1), 0.27 + i * 0.05, 0.03))
	else:
		for i in range(6):
			var a := TAU * i / 6.0
			part(n, sphere(0.05), col, Vector3(cos(a) * 0.065, 0.34, sin(a) * 0.065), Vector3(1.3, 0.5, 1.3))
		part(n, sphere(0.04), Color(1.0, 0.8, 0.2), Vector3(0, 0.35, 0))
	return n


static func build_rock(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	blob_shadow(n, 0.7)
	var grey := Color(0.62, 0.62, 0.66).lerp(Color(0.7, 0.66, 0.6), rng.randf())
	part(n, sphere(0.55, 7), grey, Vector3(0, 0.32, 0), Vector3(1.2, 0.85, 1.0), Vector3(0, rng.randf() * TAU, 0))
	part(n, sphere(0.25, 6), grey.lightened(0.08), Vector3(0.5, 0.15, 0.25))
	return n


static func build_shell(id: String) -> Node3D:
	var n := Node3D.new()
	var col: Color = Data.item(id)["color"]
	match id:
		"conch":
			part(n, cylinder(0.0, 0.1, 0.28, 8), col, Vector3(0, 0.08, 0), Vector3.ONE, Vector3(0, 0, 1.3))
		"sand_dollar":
			part(n, cylinder(0.11, 0.11, 0.025, 14), col, Vector3(0, 0.02, 0))
		"coral":
			for i in range(4):
				part(n, capsule(0.025, 0.2), col, Vector3(0.04 * (i - 1.5), 0.1, 0), Vector3.ONE, Vector3(0, 0, 0.35 * (i - 1.5)))
		_:
			part(n, sphere(0.11, 10), col, Vector3(0, 0.03, 0), Vector3(1.0, 0.35, 0.85))
	return n


## A small prop for anything lying on the ground.
static func build_item_prop(id: String) -> Node3D:
	var it := Data.item(id)
	match str(it["kind"]):
		"fruit":
			return build_fruit(id)
		"shell":
			return build_shell(id)
		"flower":
			return build_flower(id)
	var n := Node3D.new()
	var col: Color = it["color"]
	match id:
		"branch":
			part(n, cylinder(0.025, 0.035, 0.6, 6), col, Vector3(0, 0.04, 0), Vector3.ONE, Vector3(0, 0.4, PI / 2))
			part(n, cylinder(0.015, 0.02, 0.2, 5), col, Vector3(0.1, 0.06, 0.06), Vector3.ONE, Vector3(0, -0.6, PI / 2))
		"pebble", "clay":
			part(n, sphere(0.1, 8), col, Vector3(0, 0.06, 0), Vector3(1.2, 0.8, 1))
		"amethyst":
			part(n, prism(Vector3(0.12, 0.25, 0.12)), col, Vector3(0, 0.13, 0))
			part(n, prism(Vector3(0.08, 0.17, 0.08)), col.lightened(0.2), Vector3(0.08, 0.09, 0.03), Vector3.ONE, Vector3(0, 0, -0.4))
		_:
			# A wrapped present.
			part(n, box(Vector3(0.3, 0.26, 0.3)), col, Vector3(0, 0.13, 0))
			part(n, box(Vector3(0.32, 0.27, 0.06)), Color(1.0, 0.95, 0.6), Vector3(0, 0.13, 0))
			part(n, box(Vector3(0.06, 0.27, 0.32)), Color(1.0, 0.95, 0.6), Vector3(0, 0.13, 0))
	return n


# ---------------------------------------------------------------------------------------------
# Buildings
# ---------------------------------------------------------------------------------------------

static func build_house(wall: Color, roof: Color, label: String) -> Node3D:
	var n := Node3D.new()
	blob_shadow(n, 2.2)
	part(n, box(Vector3(3.2, 0.25, 3.0)), Color(0.75, 0.7, 0.65), Vector3(0, 0.12, 0))
	part(n, box(Vector3(3.0, 2.0, 2.8)), wall, Vector3(0, 1.2, 0))
	part(n, prism(Vector3(3.7, 1.5, 3.4)), roof, Vector3(0, 2.95, 0))
	part(n, box(Vector3(0.4, 0.9, 0.4)), wall.darkened(0.25), Vector3(0.85, 3.2, -0.5))
	part(n, box(Vector3(0.8, 1.3, 0.1)), Color(0.6, 0.4, 0.28), Vector3(0, 0.9, 1.42), Vector3.ONE, Vector3.ZERO, "Door")
	part(n, sphere(0.05), Color(1.0, 0.85, 0.3), Vector3(0.25, 0.9, 1.5))
	for side in [-1.0, 1.0]:
		part(n, box(Vector3(0.7, 0.7, 0.08)), Color(0.55, 0.4, 0.3), Vector3(0.95 * side, 1.45, 1.42))
		part(n, box(Vector3(0.58, 0.58, 0.1)), Color(1.0, 0.92, 0.6), Vector3(0.95 * side, 1.45, 1.43), Vector3.ONE, Vector3.ZERO,
			"Window" + ("L" if side < 0.0 else "R"), 0.0)
		part(n, box(Vector3(0.75, 0.12, 0.25)), Color(0.55, 0.4, 0.3), Vector3(0.95 * side, 1.05, 1.5))
		for k in range(3):
			part(n, sphere(0.07), [Color(1, 0.5, 0.6), Color(1, 0.9, 0.4), Color(0.7, 0.6, 1.0)][k], Vector3(0.95 * side + (k - 1) * 0.2, 1.15, 1.52))
	# Mailbox
	part(n, cylinder(0.04, 0.04, 0.9, 6), Color(0.55, 0.4, 0.3), Vector3(1.4, 0.45, 2.0))
	part(n, box(Vector3(0.3, 0.25, 0.4)), roof, Vector3(1.4, 0.95, 2.0))
	if label != "":
		var l := Label3D.new()
		l.text = label
		l.font_size = 56
		l.outline_size = 14
		l.pixel_size = 0.006
		l.modulate = Color(0.4, 0.27, 0.2)
		l.outline_modulate = Color(1, 0.97, 0.9)
		l.position = Vector3(0, 1.85, 1.45)
		n.add_child(l)
	return n


static func build_stall() -> Node3D:
	var n := Node3D.new()
	blob_shadow(n, 1.9)
	var wood := Color(0.72, 0.52, 0.34)
	part(n, box(Vector3(3.0, 0.95, 1.0)), wood, Vector3(0, 0.48, 0.4))
	part(n, box(Vector3(3.15, 0.08, 1.15)), wood.lightened(0.15), Vector3(0, 0.98, 0.4))
	for x in [-1.4, 1.4]:
		for z in [-0.6, 0.85]:
			part(n, cylinder(0.06, 0.06, 2.5, 6), wood.darkened(0.15), Vector3(x, 1.25, z))
	for i in range(7):
		var col := Color(0.95, 0.45, 0.4) if i % 2 == 0 else Color(1.0, 0.96, 0.88)
		part(n, box(Vector3(0.46, 0.06, 1.9)), col, Vector3(-1.38 + i * 0.46, 2.55, 0.2), Vector3.ONE, Vector3(0.22, 0, 0))
		part(n, sphere(0.23, 10), col, Vector3(-1.38 + i * 0.46, 2.32, 1.15), Vector3(1, 0.5, 0.5))
	# Fruit baskets on the counter
	var fx := [-1.0, -0.3, 0.4, 1.05]
	var fruit := ["apple", "orange", "pear", "peach"]
	for i in range(4):
		part(n, cylinder(0.22, 0.17, 0.16, 10), Color(0.8, 0.62, 0.4), Vector3(fx[i], 1.1, 0.45))
		for k in range(3):
			part(n, sphere(0.08), Data.item(fruit[i])["color"], Vector3(fx[i] + (k - 1) * 0.08, 1.22 + (k % 2) * 0.04, 0.45))
	var board := Label3D.new()
	board.text = "Acorn Market"
	board.font_size = 72
	board.outline_size = 16
	board.pixel_size = 0.006
	board.modulate = Color(0.45, 0.28, 0.18)
	board.outline_modulate = Color(1, 0.96, 0.85)
	board.position = Vector3(0, 2.95, 0.95)
	n.add_child(board)
	return n


## The fish shadow / bobber helpers.
static func build_bobber() -> Node3D:
	var n := Node3D.new()
	part(n, sphere(0.07), Color(0.95, 0.2, 0.2), Vector3(0, 0.03, 0))
	part(n, sphere(0.07), Color.WHITE, Vector3(0, -0.02, 0), Vector3(1, 0.6, 1))
	return n


## Instantiates a decor model and scales it so its largest side is [code]size[/code] metres.
static func build_decor(id: String) -> Node3D:
	var it := Data.item(id)
	var holder := Node3D.new()
	var path := str(it.get("model", ""))
	var scene = load(path) if path != "" and ResourceLoader.exists(path) else null
	if scene is PackedScene:
		var inst: Node3D = scene.instantiate()
		holder.add_child(inst)
		var aabb := _aabb_of(inst, Transform3D.IDENTITY)
		var biggest := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		if biggest > 0.001:
			var s := float(it.get("size", 1.0)) / biggest
			inst.scale = Vector3.ONE * s
			inst.position = Vector3(-(aabb.position.x + aabb.size.x * 0.5) * s, -aabb.position.y * s, -(aabb.position.z + aabb.size.z * 0.5) * s)
	else:
		holder.add_child(build_item_prop("gift"))
	blob_shadow(holder, float(it.get("size", 1.0)) * 0.45)
	return holder


static func _aabb_of(node: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var has := false
	var here := xf
	if node is Node3D:
		here = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out = here * (node as MeshInstance3D).get_aabb()
		has = true
	for c in node.get_children():
		var sub := _aabb_of(c, here)
		if sub.size != Vector3.ZERO:
			out = sub if not has else out.merge(sub)
			has = true
	return out
