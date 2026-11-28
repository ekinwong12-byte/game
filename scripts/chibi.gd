class_name Chibi
extends RefCounted
## Builds a premium-chibi character for a catalog entry: a new sculpted mesh (big rounded
## head, layered glossy eyes, sculpted hair, layered outfit, shoes) skinned to the shared
## KayKit humanoid rig, so every existing animation (walk, sit, cook, serve, idle) plays on it.
## Hat, face accessory and hand prop are separate meshes on bone attachments.
## tools/build_chibi.gd exports each character to assets/characters/chibi/<id>.glb.

const RIG := "res://addons/kaykit_character_pack_adventures/Characters/gltf/Knight.glb"
## Animations stored in each GLB: everything the game plays (idle, walk, sit on chairs and
## cushions, cook = Interact, serve/clear = PickUp) plus two extras.
const KEEP_ANIMS := ["Idle", "Walking_A", "Sit_Chair_Idle", "Sit_Floor_Idle", "Interact", "PickUp", "Cheer", "Use_Item"]

const HEAD_C := Vector3(0, 1.69, 0.03)
const HEAD_R := Vector3(0.53, 0.48, 0.47)
const FEM_HAIR := ["bob", "bun", "ponytail", "twintails", "glam_waves", "long_wavy"]
const FEM_WORDS := ["waitress", "woman", "girl", "mom", "grandma", "queen", "countess", "diva", "hostess", "auntie",
	"nurse", "sundress", "idol", "lady", "influencer", "fashion", "pastry", "chocolatier", "dessert", "exec", "teacher"]
const CHUBBY_WORDS := ["pitmaster", "butcher", "roast", "polo_dad", "mogul", "king", "mayor", "granny", "grill", "sheikh", "duke", "grand_culinarian"]
const BROAD_WORDS := ["firefighter", "police", "jock", "champion", "athlete", "builder", "sailor", "agent", "commander"]

var e: Dictionary
var rng := RandomNumberGenerator.new()
var pal := {}
var skin: Color
var hair: Color
var top: Color
var bottom: Color
var a1: Color
var a2: Color
var hat_col: Color
var fem := false
var body := "slim"            # slim, chubby, broad, kid, elder
var torso: Array = []         # profile Vector2(y, r)
var depth := 0.8
var bones := {}
var body_kit: ChibiKit
var mats := {}


# ======================================================================= API
## Returns a ready-to-use character scene (skeleton + AnimationPlayer + meshes).
static func create(entry: Dictionary) -> Node3D:
	var c := Chibi.new()
	return c._create(entry)


func _create(entry: Dictionary) -> Node3D:
	e = entry
	rng.seed = hash(str(entry.get("id", "x")))
	var p: Dictionary = e.get("palette", {})
	skin = Color(p.get("skin", "#F2C6A0"))
	hair = Color(p.get("hair", "#3B281E"))
	top = Color(p.get("top", "#4A90D9"))
	bottom = Color(p.get("bottom", "#333333"))
	a1 = Color(p.get("accent1", "#DC2626"))
	a2 = Color(p.get("accent2", "#FFFFFF"))
	hat_col = Color(p.get("hat", p.get("accent1", "#FFFFFF")))
	# warm pastel grade, as in the concept art
	for k in ["top", "bottom", "a1", "a2", "hat_col", "hair"]:
		var c: Color = get(k)
		var g := Color.from_hsv(c.h, c.s * 0.78, minf(c.v * 1.02 + 0.03, 1.0))
		set(k, g.lerp(Color("fff4e6"), 0.06))
	var id: String = e.get("id", "")
	var lname: String = (id + " " + str(e.get("name", ""))).to_lower()
	fem = e.get("hair", "") in FEM_HAIR or FEM_WORDS.any(func(w): return w in lname)
	if e.get("face_accessory", "") in ["beard", "mustache"] or "king" in lname or "grandpa" in lname or "duke" in lname:
		fem = false
	if e.get("subcategory", "") == "kid" or float(e.get("height_m", 1.25)) < 1.12:
		body = "kid"
	elif CHUBBY_WORDS.any(func(w): return w in lname):
		body = "chubby"
	elif BROAD_WORDS.any(func(w): return w in lname):
		body = "broad"
	elif e.get("subcategory", "") == "senior":
		body = "elder"
	_materials()
	var root := _rig()
	var skel: Skeleton3D = root.find_child("Skeleton3D", true, false)
	for i in skel.get_bone_count():
		bones[skel.get_bone_name(i)] = i
	body_kit = ChibiKit.new(pal, _weigh)
	_torso_profile()
	_legs()
	_outfit()
	_head()
	_face()
	_hair()
	var hat_kit := ChibiKit.new(pal)
	var face_kit := ChibiKit.new(pal)
	var prop_kit := ChibiKit.new(pal)
	_hat(hat_kit)
	_face_accessory(face_kit)
	_prop(prop_kit)
	# palette texture is final once every kit has registered its colours
	var tex := ImageTexture.create_from_image(ChibiKit.palette_image(pal))
	for k in mats:
		mats[k].albedo_texture = tex
	var body_mi := MeshInstance3D.new()
	body_mi.name = "Body"
	body_mi.mesh = body_kit.commit(mats)
	skel.add_child(body_mi)
	body_mi.skeleton = NodePath("..")
	body_mi.skin = skel.create_skin_from_rest_transforms()
	_attach(skel, "head", "Hat", hat_kit)
	_attach(skel, "head", "FaceAccessory", face_kit)
	# grip space: +Y up and +Z forward while idling or walking (measured on the rig)
	var grip := Basis.from_euler(Vector3(PI / 2, 0, 0)) * Basis(Vector3(0, -1, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1))
	_attach(skel, "handslot.r", "Prop", prop_kit, Transform3D(grip, Vector3.ZERO))
	root.name = id
	root.set_meta("character_data", e)
	return root


func _materials() -> void:
	for k in ["matte", "gloss"]:
		var m := StandardMaterial3D.new()
		m.resource_name = "chibi_" + k
		m.roughness = 0.62 if k == "matte" else 0.22
		m.metallic_specular = 0.35 if k == "matte" else 0.75
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mats[k] = m


## The shared humanoid rig with only the animations the game uses.
func _rig() -> Node3D:
	var root: Node3D = load(RIG).instantiate()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		mi.get_parent().remove_child(mi)
		mi.free()
	for ba in root.find_children("*", "BoneAttachment3D", true, false):
		ba.get_parent().remove_child(ba)
		ba.free()
	var ap: AnimationPlayer = root.find_child("AnimationPlayer", true, false)
	var lib := AnimationLibrary.new()
	var src: AnimationLibrary = ap.get_animation_library("")
	for a in KEEP_ANIMS:
		if src.has_animation(a):
			lib.add_animation(a, src.get_animation(a).duplicate(true))
	ap.remove_animation_library("")
	ap.add_animation_library("", lib)
	return root


func _attach(skel: Skeleton3D, bone: String, node_name: String, kit: ChibiKit, local = null) -> void:
	if kit.vertex_count() == 0:
		return
	var att := BoneAttachment3D.new()
	att.name = node_name + "Slot"
	att.bone_name = bone
	skel.add_child(att)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = kit.commit(mats)
	# kits are modelled in rest (skeleton) space; bring them into the bone's space
	mi.transform = skel.get_bone_global_rest(bones[bone]).affine_inverse() if local == null else local
	att.add_child(mi)


# =================================================================== weights
func _b(n: String) -> int:
	return bones.get(n, 0)


func _chain(c: float, joints: Array, bw: float) -> Array:
	var k := 0
	for i in range(1, joints.size()):
		if c >= joints[i][0]:
			k = i
	# blend with the neighbouring bone near each joint
	if k + 1 < joints.size() and c > joints[k + 1][0] - bw:
		var t := clampf((c - (joints[k + 1][0] - bw)) / (2.0 * bw), 0.0, 1.0)
		return [[joints[k][1], joints[k + 1][1]], [1.0 - t, t]]
	if k > 0 and c < joints[k][0] + bw:
		var t := clampf((c - (joints[k][0] - bw)) / (2.0 * bw), 0.0, 1.0)
		return [[joints[k - 1][1], joints[k][1]], [1.0 - t, t]]
	return [[joints[k][1]], [1.0]]


func _weigh(p: Vector3, mode) -> Array:
	var bw: Array
	if mode is int:
		bw = [[mode], [1.0]]
	elif mode == "torso":
		bw = _chain(p.y, [[-INF, _b("hips")], [0.62, _b("spine")], [0.95, _b("chest")], [1.27, _b("head")]], 0.07)
	elif mode == "arm":
		var s := "l" if p.x > 0.0 else "r"
		bw = _chain(absf(p.x), [[-INF, _b("chest")], [0.2, _b("upperarm." + s)], [0.46, _b("lowerarm." + s)], [0.73, _b("hand." + s)]], 0.05)
	elif mode == "leg":
		var s := "l" if p.x > 0.0 else "r"
		bw = _chain(-p.y, [[-INF, _b("hips")], [-0.5, _b("upperleg." + s)], [-0.3, _b("lowerleg." + s)], [-0.16, _b("foot." + s)]], 0.05)
	elif mode == "skirt":
		# hips, with the lower hem following the thighs so legs don't poke through when sitting
		var t := clampf((0.5 - p.y) / 0.45, 0.0, 1.0) * 0.65
		var side := clampf(p.x / 0.12, -1.0, 1.0)
		var wl := t * clampf(0.5 + side * 0.5, 0.0, 1.0)
		var wr := t * clampf(0.5 - side * 0.5, 0.0, 1.0)
		bw = [[_b("hips"), _b("upperleg.l"), _b("upperleg.r")], [1.0 - t, wl, wr]]
	else:
		bw = [[_b(str(mode))], [1.0]]
	var ids := PackedInt32Array([0, 0, 0, 0])
	var ws := PackedFloat32Array([0, 0, 0, 0])
	for i in mini(bw[0].size(), 4):
		ids[i] = bw[0][i]
		ws[i] = bw[1][i]
	return [ids, ws]


# ===================================================================== body
func _torso_profile() -> void:
	var r := [0.0, 0.17, 0.245, 0.262, 0.255, 0.25, 0.225, 0.15, 0.0]
	var ys := [0.34, 0.36, 0.44, 0.6, 0.8, 0.98, 1.12, 1.21, 1.25]
	match body:
		"chubby":
			r = [0.0, 0.2, 0.3, 0.335, 0.335, 0.3, 0.25, 0.16, 0.0]
			depth = 0.88
		"broad":
			r = [0.0, 0.17, 0.24, 0.255, 0.27, 0.29, 0.27, 0.17, 0.0]
		"kid":
			r = [0.0, 0.16, 0.225, 0.24, 0.235, 0.228, 0.205, 0.14, 0.0]
		"elder":
			r = [0.0, 0.17, 0.25, 0.27, 0.265, 0.25, 0.22, 0.15, 0.0]
	if fem and body == "slim":
		r = [0.0, 0.18, 0.255, 0.25, 0.225, 0.235, 0.215, 0.145, 0.0]
	torso.clear()
	for i in r.size():
		torso.append(Vector2(ys[i], r[i]))


func _tr(y: float) -> float:
	for i in range(1, torso.size()):
		if y <= torso[i].x:
			var t: float = (y - torso[i - 1].x) / maxf(torso[i].x - torso[i - 1].x, 0.0001)
			return lerpf(torso[i - 1].y, torso[i].y, clampf(t, 0.0, 1.0))
	return 0.0


## Part of the torso surface between y0 and y1, puffed out by `grow`.
func _band(y0: float, y1: float, grow: float, close_bottom := false, close_top := false) -> Array:
	var prof: Array = []
	if close_bottom:
		prof.append(Vector2(y0, 0.0))
	var n := 6
	for i in n + 1:
		var y := lerpf(y0, y1, float(i) / n)
		prof.append(Vector2(y, _tr(y) * grow + 0.006))
	if close_top:
		prof.append(Vector2(y1, 0.0))
	return prof


func _layer(y0: float, y1: float, col: Color, grow := 1.03, phi0 := -PI, phi1 := PI, mode = "torso") -> void:
	body_kit.lathe(_band(y0, y1, grow), Transform3D.IDENTITY, col, mode, depth, 22, phi0, phi1)


func _front_z(y: float, grow := 1.0) -> float:
	return _tr(y) * depth * grow + 0.008


func _legs() -> void:
	var outfit: String = e.get("outfit", "")
	var shorts: bool = outfit in ["jacket_tee", "hoodie"] and rng.randf() < 0.3 or "summer" in e.id or "skater" in e.id or "kid" in e.id
	var pants := bottom
	for s in [-1.0, 1.0]:
		var hip := Vector3(0.15 * s, 0.5, 0.0)
		var knee := Vector3(0.165 * s, 0.3, 0.01)
		var ankle := Vector3(0.17 * s, 0.13, -0.01)
		var lr := 0.11 if body != "chubby" else 0.125
		if shorts:
			body_kit.tube(hip, knee + Vector3(0, 0.04, 0), lr, lr * 0.95, pants, "leg", 12, false)
			body_kit.tube(knee + Vector3(0, 0.06, 0), ankle, lr * 0.75, lr * 0.7, skin, "leg", 10, false)
			body_kit.tube(ankle + Vector3(0, 0.05, 0), ankle - Vector3(0, 0.03, 0), lr * 0.78, lr * 0.78, Color("f4f1ea"), "leg", 10, false)
		else:
			body_kit.tube(hip, knee, lr, lr * 0.92, pants, "leg", 12, false)
			body_kit.tube(knee, ankle, lr * 0.92, lr * 0.85, pants, "leg", 12, false)
			body_kit.sphere(knee, lr * 0.92, pants, "leg")
		# chunky rounded shoes with a sole
		var shoe := _shoe_color()
		body_kit.ellipsoid(Vector3(0.17 * s, 0.075, 0.045), Vector3(0.115, 0.085, 0.165), shoe, "leg", Basis.IDENTITY, 14, 8, true)
		body_kit.ellipsoid(Vector3(0.17 * s, 0.025, 0.045), Vector3(0.12, 0.03, 0.17), shoe.darkened(0.45) if shoe.get_luminance() > 0.5 else Color("f2efe8"), "leg")


func _shoe_color() -> Color:
	var o: String = e.get("outfit", "")
	if o in ["jacket_tee", "hoodie"] or e.get("subcategory", "") in ["teen", "sporty", "student"]:
		return [Color("f5f5f2"), Color("e85d4a"), Color("3c6fd8"), Color("2b2b2b")][rng.randi() % 4]
	if o in ["royal_robe", "gown"]:
		return a1.darkened(0.2)
	return Color("3a2518") if rng.randf() < 0.6 else Color("1f1f24")


func _arm_set(sleeve: String, col: Color, cuff_col := Color.TRANSPARENT, wide := false) -> void:
	var thick := 1.12 if body == "chubby" else (1.08 if body == "broad" else 1.0)
	for s in [-1.0, 1.0]:
		var sh := Vector3(0.17 * s, 1.1, 0.0)
		var el := Vector3(0.46 * s, 1.11, -0.005)
		var wr := Vector3(0.72 * s, 1.11, 0.0)
		body_kit.sphere(sh, 0.115 * thick, col if sleeve != "none" else skin, "arm")
		if sleeve == "none":
			body_kit.tube(sh, el, 0.085 * thick, 0.075 * thick, skin, "arm", 10, false)
			body_kit.tube(el, wr, 0.075 * thick, 0.068 * thick, skin, "arm", 10, false)
		elif sleeve == "short":
			body_kit.tube(sh, Vector3(0.4 * s, 1.11, 0), 0.105 * thick, 0.1 * thick, col, "arm", 12, false)
			body_kit.tube(Vector3(0.38 * s, 1.11, 0), el, 0.08 * thick, 0.075 * thick, skin, "arm", 10, false)
			body_kit.tube(el, wr, 0.075 * thick, 0.068 * thick, skin, "arm", 10, false)
		else:
			var r_end := 0.15 if wide else 0.085
			body_kit.tube(sh, el, 0.1 * thick, 0.092 * thick, col, "arm", 12, false)
			body_kit.tube(el, wr, 0.092 * thick, r_end * thick, col, "arm", 12, false)
			body_kit.sphere(el, 0.092 * thick, col, "arm")
			if cuff_col.a > 0.0:
				body_kit.tube(wr - Vector3(0.05 * s, 0, 0), wr + Vector3(0.01 * s, 0, 0), 0.094 * thick, 0.094 * thick, cuff_col, "arm", 12, false)
		# mitten hand with a thumb
		body_kit.ellipsoid(Vector3(0.81 * s, 1.1, 0.0), Vector3(0.1, 0.095, 0.085) * thick, skin, "arm")
		body_kit.ellipsoid(Vector3(0.775 * s, 1.105, 0.075), Vector3(0.04, 0.035, 0.045), skin, "arm")


# ==================================================================== outfit
func _outfit() -> void:
	var o: String = e.get("outfit", "jacket_tee")
	var gold := Color("e3b23c")
	# trousers / lower torso
	body_kit.lathe(_band(0.34, 0.68, 1.0, true, false), Transform3D.IDENTITY, bottom, "torso", depth, 22)
	match o:
		"chef_coat":
			_shirt(top)
			_layer(0.5, 0.98, top.darkened(0.04), 1.04)                    # coat skirt over the hips
			for row in 4:
				for side in [-1.0, 1.0]:
					var y := 0.98 - row * 0.12
					_button(Vector3(0.075 * side, y, _front_z(y, 1.04)), a2.darkened(0.25) if a2.get_luminance() > 0.8 else a2)
			_neckerchief(a1)
			_arm_set("long", top, top.darkened(0.08))
		"apron_shirt", "striped_apron":
			_shirt(top)
			_apron(a1, o == "striped_apron", 0.28)
			_arm_set("short" if rng.randf() < 0.5 else "long", top, top.darkened(0.1))
			if rng.randf() < 0.5:
				_neckerchief(a2)
		"waist_apron_vest":
			_shirt(a2)
			_open_front(0.66, 1.16, top, 0.12)
			_waist_apron(a1)
			_bow_tie(Color("1b1b1f") if a1.get_luminance() > 0.5 else a1)
			_arm_set("long", a2, a2.darkened(0.08))
		"tuxedo":
			_shirt(Color("f6f4ee"))
			_open_front(0.55, 1.17, top, 0.16, true)
			_tails(top)
			_bow_tie(a1)
			_arm_set("long", top, Color("f6f4ee"))
		"suit":
			_shirt(a2)
			_open_front(0.55, 1.17, top, 0.15, true)
			_tie(a1)
			_arm_set("long", top, a2)
		"jacket_tee":
			_shirt(a2)
			_open_front(0.56, 1.16, top, 0.2, rng.randf() < 0.5)
			_arm_set("long", top, top.darkened(0.15))
		"hoodie":
			_shirt(top)
			_layer(0.62, 0.74, top.darkened(0.1), 1.05)                     # waistband
			body_kit.lathe(_pocket_profile(), Transform3D(Basis.IDENTITY, Vector3.ZERO), top.darkened(0.06), "torso", depth, 14, -0.9, 0.9)
			body_kit.torus(Vector3(0, 1.2, -0.06), 0.19, 0.075, top.darkened(0.05), "torso", Basis.from_euler(Vector3(-0.35, 0, 0)))
			for s in [-1.0, 1.0]:
				body_kit.tube(Vector3(0.06 * s, 1.14, _front_z(1.14) + 0.01), Vector3(0.07 * s, 0.94, _front_z(0.94) + 0.02), 0.012, 0.012, a2, "torso", 6)
			_arm_set("long", top, top.darkened(0.1))
		"sweater_vest":
			_shirt(a2)
			_layer(0.6, 1.1, top, 1.05)
			for k in 3:
				var y := 0.72 + k * 0.12
				body_kit.torus(Vector3(0, y, _front_z(y, 1.05)), 0.035, 0.01, top.darkened(0.2), "torso", Basis.from_euler(Vector3(PI / 2, 0, PI / 4)), 0.0, TAU, 4, 4)
			if rng.randf() < 0.5:
				_tie(a1)
			else:
				_collar(a2)
			_arm_set("long", a2, a2.darkened(0.1))
		"overalls":
			_shirt(top)
			body_kit.lathe(_band(0.6, 1.02, 1.04), Transform3D.IDENTITY, bottom, "torso", depth, 14, -0.75, 0.75)
			for s in [-1.0, 1.0]:
				body_kit.tube(Vector3(0.12 * s, 1.0, _front_z(1.0, 1.04)), Vector3(0.11 * s, 1.2, 0.0), 0.03, 0.03, bottom, "torso", 6)
				_button(Vector3(0.11 * s, 0.99, _front_z(0.99, 1.04) + 0.01), gold)
			body_kit.lathe(_pocket_profile(0.8, 0.93), Transform3D.IDENTITY, bottom.darkened(0.12), "torso", depth * 1.04, 8, -0.35, 0.35)
			_arm_set("long" if rng.randf() < 0.5 else "short", top, top.darkened(0.1))
		"coat_long":
			_shirt(a2)
			_open_front(0.68, 1.17, top, 0.12, true)
			_long_skirt(1.16, 0.42, 0.33, top, 0.12)
			body_kit.torus(Vector3(0, 0.7, 0), _tr(0.7) * 1.06 + 0.01, 0.025, top.darkened(0.25), "torso", Basis.from_scale(Vector3(1, 1, depth)))
			_arm_set("long", top, top.darkened(0.12))
			if rng.randf() < 0.6:
				_scarf(a1)
		"uniform":
			_shirt(top)
			_layer(0.6, 0.67, Color("2a2a2e"), 1.06)                       # belt
			_button(Vector3(0, 0.635, _front_z(0.635, 1.06) + 0.01), gold, 0.035)
			for s in [-1.0, 1.0]:
				body_kit.box(Vector3(0.12 * s, 0.98, _front_z(0.98) + 0.01), Vector3(0.1, 0.09, 0.02), top.darkened(0.12), "torso")
			body_kit.star(Vector3(0.12, 1.07, _front_z(1.07) + 0.03), 0.04, 0.015, a1, "torso", Basis.IDENTITY, true)
			_collar(top.darkened(0.08))
			_arm_set("short" if "nurse" in e.id or "mail" in e.id else "long", top, top.darkened(0.1))
		"kimono":
			_shirt(top)
			_long_skirt(0.7, 0.13, 0.34, top, 0.0)
			# crossed collar and a wide obi
			for s in [-1.0, 1.0]:
				body_kit.tube(Vector3(0.12 * s, 1.2, _front_z(1.2) - 0.02), Vector3(-0.05 * s, 0.75, _front_z(0.75, 1.05)), 0.03, 0.03, a2, "torso", 6)
			_layer(0.68, 0.84, a1, 1.07)
			body_kit.ellipsoid(Vector3(0, 0.76, -_front_z(0.76, 1.07) - 0.04), Vector3(0.16, 0.1, 0.07), a1, "torso")
			_arm_set("long", top, top, true)
		"dress", "gown":
			var long: bool = o == "gown"
			_shirt(top, long)
			_long_skirt(0.7, 0.16 if long else 0.36, 0.44 if long else 0.4, top if long or rng.randf() < 0.5 else bottom, 0.0, true)
			_layer(0.68, 0.74, a1, 1.06)
			if long:
				body_kit.ellipsoid(Vector3(0.0, 0.72, -_front_z(0.72, 1.06) - 0.03), Vector3(0.12, 0.08, 0.05), a1, "torso")
			_arm_set("none" if long else "short", top)
			if long:
				_necklace(a2 if a2.get_luminance() > 0.6 else Color("e8e3d8"))
		"royal_robe":
			_shirt(top)
			_long_skirt(0.75, 0.12, 0.42, top, 0.0, true)
			_layer(0.68, 0.76, gold, 1.06)
			# cape and ermine collar
			body_kit.lathe([Vector2(1.2, 0.27), Vector2(0.8, 0.38), Vector2(0.1, 0.5)], Transform3D.IDENTITY, a1, "torso", 0.95, 18, PI * 0.55, PI * 1.45)
			body_kit.torus(Vector3(0, 1.18, -0.01), 0.24, 0.07, Color("f7f4ee"), "torso", Basis.from_scale(Vector3(1, 1, 0.9)))
			for k in 6:
				var a := k * TAU / 6.0
				body_kit.sphere(Vector3(sin(a) * 0.29, 1.2, cos(a) * 0.26), 0.018, Color("1c1c1c"), "torso")
			_arm_set("long", top, Color("f7f4ee"))
		"thobe":
			_shirt(top)
			_long_skirt(0.7, 0.12, 0.33, top, 0.0)
			_collar(top.darkened(0.05))
			for k in 3:
				_button(Vector3(0, 1.1 - k * 0.07, _front_z(1.1 - k * 0.07) + 0.005), a1, 0.015)
			_arm_set("long", top, top.darkened(0.05))
		_:
			_shirt(top)
			_arm_set("long", top)


func _shirt(col: Color, low_neck := false) -> void:
	body_kit.lathe(_band(0.6, 1.25 if not low_neck else 1.2, 1.01, false, true), Transform3D.IDENTITY, col, "torso", depth, 24)


func _button(p: Vector3, col: Color, r := 0.022) -> void:
	body_kit.ellipsoid(p, Vector3(r, r, r * 0.55), col, "torso", Basis.IDENTITY, 8, 5, true)


func _collar(col: Color) -> void:
	for s in [-1.0, 1.0]:
		var b := Basis.from_euler(Vector3(0.3, 0.35 * s, -0.55 * s))
		body_kit.ellipsoid(Vector3(0.08 * s, 1.18, _front_z(1.18) - 0.01), Vector3(0.08, 0.05, 0.02), col, "torso", b)


func _neckerchief(col: Color) -> void:
	body_kit.torus(Vector3(0, 1.17, -0.005), 0.13, 0.04, col, "torso", Basis.from_scale(Vector3(1, 1, 0.95)))
	body_kit.ellipsoid(Vector3(0, 1.08, _front_z(1.1) + 0.02), Vector3(0.08, 0.09, 0.03), col, "torso", Basis.from_euler(Vector3(0, 0, PI / 4)))


func _bow_tie(col: Color) -> void:
	var z := _front_z(1.16) + 0.02
	for s in [-1.0, 1.0]:
		body_kit.ellipsoid(Vector3(0.05 * s, 1.16, z), Vector3(0.05, 0.035, 0.025), col, "torso")
	body_kit.sphere(Vector3(0, 1.16, z + 0.01), 0.022, col.darkened(0.2), "torso")


func _tie(col: Color) -> void:
	var z0 := _front_z(1.15) + 0.012
	body_kit.ellipsoid(Vector3(0, 1.15, z0), Vector3(0.035, 0.03, 0.02), col, "torso")
	body_kit.lathe([Vector2(0, 0.0), Vector2(0.02, 0.04), Vector2(0.24, 0.035), Vector2(0.27, 0.0)],
		Transform3D(Basis.from_euler(Vector3(PI + 0.12, 0, 0)), Vector3(0, 1.14, z0)), col, "torso", 0.35, 6)


func _necklace(col: Color) -> void:
	for k in 9:
		var a := lerpf(-1.2, 1.2, k / 8.0)
		var y := 1.12 - cos(a) * 0.06
		body_kit.sphere(Vector3(sin(a) * 0.17, y, cos(a) * _front_z(y) * 0.95), 0.022, col, "torso", true)


func _scarf(col: Color) -> void:
	body_kit.torus(Vector3(0, 1.2, 0.0), 0.17, 0.065, col, "torso", Basis.from_scale(Vector3(1, 1, 0.95)))
	body_kit.tube(Vector3(0.09, 1.16, _front_z(1.16) + 0.04), Vector3(0.12, 0.88, _front_z(0.9) + 0.06), 0.05, 0.045, col, "torso", 8)
	for k in 3:
		body_kit.box(Vector3(0.12, 0.86 - k * 0.0, _front_z(0.88) + 0.06), Vector3(0.1, 0.015, 0.03), col.darkened(0.2), "torso")


## An open jacket/vest: two front panels plus the back, leaving a gap down the middle.
func _open_front(y0: float, y1: float, col: Color, gap: float, lapels := false) -> void:
	_layer(y0, y1, col, 1.05, gap, PI * 2.0 - gap)
	for k in 3:
		var y := y1 - 0.14 - k * 0.15
		if y > y0 + 0.05:
			_button(Vector3(0.0 - gap * 0.5 * _tr(y) - 0.035, y, _front_z(y, 1.05) - 0.008), col.darkened(0.35), 0.018)
	if lapels:
		for s in [-1.0, 1.0]:
			var p := Vector3(0.09 * s, 1.08, _front_z(1.08, 1.05) + 0.008)
			body_kit.lathe([Vector2(0, 0), Vector2(0.0, 0.035), Vector2(0.2, 0.05), Vector2(0.24, 0.0)],
				Transform3D(Basis.from_euler(Vector3(PI, 0, -0.45 * s)), p + Vector3(0, 0.12, 0)), col.darkened(0.2), "torso", 0.25, 6)


func _apron(col: Color, stripes: bool, top_y: float) -> void:
	var y_top := 1.05
	body_kit.lathe([Vector2(y_top, _tr(y_top) * 1.06), Vector2(0.7, _tr(0.7) * 1.07), Vector2(0.5, _tr(0.5) * 1.07 + 0.01), Vector2(0.3, 0.3)],
		Transform3D.IDENTITY, col, "skirt", depth, 14, -0.95, 0.95)
	if stripes:
		for k in 4:
			var y := 0.95 - k * 0.15
			body_kit.lathe([Vector2(y, _tr(y) * 1.07 + 0.004), Vector2(y - 0.045, _tr(y - 0.045) * 1.07 + 0.006)],
				Transform3D.IDENTITY, a2, "skirt", depth, 14, -0.95, 0.95)
	for s in [-1.0, 1.0]:
		body_kit.tube(Vector3(0.14 * s, y_top, _front_z(y_top, 1.06)), Vector3(0.1 * s, 1.24, -0.02), 0.022, 0.022, col.darkened(0.1), "torso", 6)
	body_kit.torus(Vector3(0, 0.7, 0), _tr(0.7) * 1.07, 0.018, col.darkened(0.15), "torso", Basis.from_scale(Vector3(1, 1, depth)))
	body_kit.box(Vector3(0, 0.6, _front_z(0.6, 1.07) + 0.012), Vector3(0.16, 0.09, 0.015), col.darkened(0.12), "skirt")
	body_kit.ellipsoid(Vector3(0, 0.7, -_front_z(0.7, 1.07) - 0.02), Vector3(0.08, 0.05, 0.03), col.darkened(0.1), "torso")


func _waist_apron(col: Color) -> void:
	body_kit.lathe([Vector2(0.72, _tr(0.72) * 1.07), Vector2(0.5, _tr(0.5) * 1.08), Vector2(0.24, 0.31)],
		Transform3D.IDENTITY, col, "skirt", depth, 14, -1.05, 1.05)
	body_kit.torus(Vector3(0, 0.71, 0), _tr(0.71) * 1.07, 0.02, col.darkened(0.15), "torso", Basis.from_scale(Vector3(1, 1, depth)))


func _tails(col: Color) -> void:
	body_kit.lathe([Vector2(0.62, _tr(0.62) * 1.05), Vector2(0.3, 0.28)], Transform3D.IDENTITY, col, "skirt", depth, 12, PI * 0.7, PI * 1.3)


func _pocket_profile(y0 := 0.72, y1 := 0.86) -> Array:
	return [Vector2(y0, _tr(y0) * 1.06), Vector2(y1, _tr(y1) * 1.06)]


## Skirts, robes and long coats: from y_top down to y_bottom, flaring to r_bottom.
func _long_skirt(y_top: float, y_bottom: float, r_bottom: float, col: Color, front_gap: float, hem := false) -> void:
	var prof: Array = [Vector2(y_top, _tr(y_top) * 1.04 + 0.005), Vector2(lerpf(y_top, y_bottom, 0.35), lerpf(_tr(y_top) * 1.05, r_bottom, 0.45)),
		Vector2(y_bottom, r_bottom)]
	body_kit.lathe(prof, Transform3D.IDENTITY, col, "skirt", depth, 26, -PI + front_gap, PI - front_gap)
	if hem:
		body_kit.torus(Vector3(0, y_bottom, 0), r_bottom, 0.02, col.lightened(0.25), "skirt", Basis.from_scale(Vector3(1, 1, depth)), 0.0, TAU, 26, 6)


# ====================================================================== head
func _head() -> void:
	body_kit.tube(Vector3(0, 1.12, 0), Vector3(0, 1.32, 0.0), 0.1, 0.1, skin, "torso", 12, false)
	body_kit.ellipsoid(HEAD_C, HEAD_R, skin, "head", Basis.IDENTITY, 40, 26)
	for s in [-1.0, 1.0]:
		body_kit.ellipsoid(HEAD_C + Vector3(0.52 * s, -0.08, -0.02), Vector3(0.055, 0.085, 0.06), skin.darkened(0.04), "head")


## Point on the face surface at (x, y), pushed out by `out`, and a basis facing outward there.
func _on_face(x: float, y: float, out := 0.0) -> Array:
	var dx := x / HEAD_R.x
	var dy := (y - HEAD_C.y) / HEAD_R.y
	var z := HEAD_C.z + HEAD_R.z * sqrt(maxf(1.0 - dx * dx - dy * dy, 0.02))
	var p := Vector3(x, y, z)
	var n := Vector3(x / (HEAD_R.x * HEAD_R.x), (y - HEAD_C.y) / (HEAD_R.y * HEAD_R.y), (z - HEAD_C.z) / (HEAD_R.z * HEAD_R.z)).normalized()
	return [p + n * out, Basis.looking_at(-n, Vector3.UP)]


func _face() -> void:
	var head := "head"
	var eye_cols := [Color("5a3825"), Color("6b4226"), Color("3d2a1e"), Color("4a7fc1"), Color("3f8a5a"), Color("7a4fb0"), Color("8a5a2b")]
	var eye_col: Color = eye_cols[rng.randi() % 3] if rng.randf() < 0.7 else eye_cols[rng.randi() % eye_cols.size()]
	var ex := 0.18 if body != "kid" else 0.175
	var ey := 1.62
	var roll := rng.randf()
	var expression := "open"
	if roll < 0.12:
		expression = "happy"
	elif roll < 0.2:
		expression = "wink"
	var dark := Color("2a1a14")
	for s in [-1.0, 1.0]:
		var closed: bool = expression == "happy" or (expression == "wink" and s > 0)
		var f := _on_face(ex * s, ey, -0.012)
		var p: Vector3 = f[0]
		var b: Basis = f[1]
		if closed:
			# a happy ^ arc
			body_kit.torus(p + b * Vector3(0, -0.02, 0.02), 0.06, 0.016, dark, head, b * Basis.from_euler(Vector3(PI / 2, 0, 0)), PI * 1.15, PI * 1.85, 10, 6)
		else:
			body_kit.ellipsoid(p, Vector3(0.09, 0.118, 0.04), dark, head, b, 16, 10, true)
			body_kit.ellipsoid(p + b * Vector3(0, -0.012, 0.018), Vector3(0.07, 0.09, 0.03), eye_col, head, b, 14, 8, true)
			body_kit.ellipsoid(p + b * Vector3(0, -0.035, 0.03), Vector3(0.05, 0.04, 0.02), eye_col.lightened(0.35), head, b, 10, 6, true)
			body_kit.ellipsoid(p + b * Vector3(0, 0.0, 0.034), Vector3(0.035, 0.05, 0.02), dark, head, b, 10, 6, true)
			body_kit.sphere(p + b * Vector3(-0.028 * s, 0.04, 0.05), 0.026, Color.WHITE, head, true)
			body_kit.sphere(p + b * Vector3(0.025 * s, -0.04, 0.045), 0.012, Color.WHITE, head, true)
			if fem:
				for k in 2:
					body_kit.ellipsoid(p + b * Vector3((0.085 + k * 0.02) * s, 0.08 - k * 0.03, 0.0), Vector3(0.03, 0.012, 0.012), dark, head,
						b * Basis.from_euler(Vector3(0, 0, (0.5 + k * 0.4) * s)))
		# eyebrows
		var fb := _on_face(ex * s, ey + 0.16, 0.0)
		var brow := hair.darkened(0.2) if e.get("hair", "") != "none" else skin.darkened(0.35)
		var tilt: float = (-0.18 if rng.randf() < 0.6 else 0.12) * s
		if "critic" in e.id or "inspector" in e.id or "agent" in e.id:
			tilt = 0.25 * s
		body_kit.ellipsoid(fb[0], Vector3(0.07, 0.017 if fem else 0.024, 0.015), brow, head, fb[1] * Basis.from_euler(Vector3(0, 0, tilt)))
		# blush
		var fc := _on_face(0.3 * s, 1.5, -0.004)
		var blush := 0.5 if e.get("face_accessory", "") == "blush" else 0.28
		body_kit.ellipsoid(fc[0], Vector3(0.075, 0.04, 0.012), skin.lerp(Color("ff7f8f"), blush), head, fc[1])
	# nose and mouth
	var fn := _on_face(0.0, 1.52, 0.0)
	body_kit.ellipsoid(fn[0], Vector3(0.028, 0.02, 0.02), skin.darkened(0.08), head, fn[1])
	var fm := _on_face(0.0, 1.44, -0.006)
	var mouth_roll := rng.randf()
	var lip := Color("a8434a") if not (fem and e.category == "vips") else a1.darkened(0.1).lerp(Color("c2334a"), 0.6)
	if mouth_roll < 0.35:
		# open happy mouth
		body_kit.ellipsoid(fm[0], Vector3(0.05, 0.035, 0.015), Color("6e2a2f"), head, fm[1] * Basis.from_euler(Vector3(0, 0, 0)))
		body_kit.ellipsoid(fm[0] + fm[1] * Vector3(0, -0.015, 0.006), Vector3(0.028, 0.014, 0.01), Color("ff8f9a"), head, fm[1])
	elif mouth_roll < 0.5:
		# cat mouth
		for s in [-1.0, 1.0]:
			body_kit.torus(fm[0] + fm[1] * Vector3(0.02 * s, 0.01, 0.0), 0.022, 0.007, lip, head, fm[1] * Basis.from_euler(Vector3(PI / 2, 0, 0)), 0.1, PI - 0.1, 8, 5)
	else:
		body_kit.torus(fm[0] + fm[1] * Vector3(0, 0.03, 0.0), 0.045, 0.009, lip, head, fm[1] * Basis.from_euler(Vector3(PI / 2, 0, 0)), PI * 0.15, PI * 0.85, 10, 5)
	if rng.randf() < 0.15 and body != "elder":
		for k in 5:
			var ff := _on_face(rng.randf_range(-0.32, 0.32), rng.randf_range(1.5, 1.56), -0.002)
			body_kit.sphere(ff[0], 0.008, skin.darkened(0.25), head)


# ====================================================================== hair
func _hair() -> void:
	var style: String = e.get("hair", "short_part")
	var hat: String = e.get("hat", "none")
	var covered: bool = hat in ["toque_tall", "toque_med", "baker_puff", "skullcap", "beanie", "hardhat", "tophat", "tophat_tall",
		"bowler", "fedora", "cowboy", "sailor", "ghutra", "cap", "sunhat"]
	var h := hair
	var hl := hair.lightened(0.12)
	var C := HEAD_C + Vector3(0, 0.015, -0.01)
	var R := HEAD_R * 1.055
	if style == "none":
		return
	match style:
		"short_part", "fringe_crop", "pompadour", "spiky", "curly", "mohawk":
			if style != "mohawk":
				body_kit.shell(C, R, h, "head", 52.0, 84.0, 112.0)
		"bald_sides":
			body_kit.shell(C, R * 0.99, h, "head", 92.0, 96.0, 112.0, 70.0)
			return
		"afro":
			body_kit.shell(C + Vector3(0, 0.12, -0.06), HEAD_R * Vector3(1.35, 1.3, 1.3), h, "head", 50.0, 92.0, 120.0)
			for k in 26:
				var a := rng.randf() * TAU
				var t := rng.randf_range(0.1, 1.6)
				var d := Vector3(sin(t) * sin(a), cos(t), sin(t) * cos(a))
				if d.z > 0.6 and d.y < 0.55:
					continue
				body_kit.sphere(C + Vector3(0, 0.12, -0.06) + d * HEAD_R * 1.3, 0.13, h if k % 3 else hl, "head")
			return
		_:
			body_kit.shell(C, R, h, "head", 50.0, 95.0, 118.0)
	# fringe / bangs
	var bang_style := style
	if covered and style in ["spiky", "pompadour", "curly"]:
		bang_style = "short_part"
	match bang_style:
		"short_part":
			for k in 5:
				var a := lerpf(-0.9, 0.55, k / 4.0)
				_lock(a, 0.92 + 0.05 * (k % 2), Vector3(0.13, 0.17, 0.08), -0.5, h if k % 2 else hl)
		"fringe_crop", "bob", "bun", "ponytail", "twintails":
			for k in 7:
				var a := lerpf(-0.95, 0.95, k / 6.0)
				_lock(a, 0.95, Vector3(0.1, 0.17, 0.07), 0.0, h if k % 2 else hl)
		"glam_waves", "long_wavy":
			for k in 5:
				var a := lerpf(-0.95, 0.2, k / 4.0)
				_lock(a, 0.9 + k * 0.03, Vector3(0.13, 0.19, 0.08), -0.6, h if k % 2 else hl)
		"spiky":
			for k in 9:
				var a := k * TAU / 9.0
				var d := Vector3(sin(a) * 0.6, 0.75, cos(a) * 0.6 - 0.15).normalized()
				var base := C + d * HEAD_R * 0.95
				body_kit.tube(base, base + d * 0.28 + Vector3(0, 0.05, 0), 0.12, 0.0, h if k % 2 else hl, "head", 8)
			for k in 5:
				_lock(lerpf(-0.8, 0.8, k / 4.0), 0.95, Vector3(0.09, 0.2, 0.07), 0.25 * (k - 2), h)
		"pompadour":
			body_kit.ellipsoid(C + Vector3(0.03, 0.42, 0.22), Vector3(0.34, 0.18, 0.24), hl, "head", Basis.from_euler(Vector3(-0.4, 0, 0.08)))
			body_kit.ellipsoid(C + Vector3(-0.08, 0.38, 0.3), Vector3(0.2, 0.12, 0.16), h, "head", Basis.from_euler(Vector3(-0.5, 0, -0.2)))
		"curly":
			for k in 22:
				var a := rng.randf() * TAU
				var t := rng.randf_range(0.0, 1.35)
				var d := Vector3(sin(t) * sin(a), cos(t), sin(t) * cos(a))
				if d.z > 0.55 and d.y < 0.75:
					continue
				body_kit.sphere(C + d * HEAD_R * 1.08, 0.105, h if k % 2 else hl, "head")
			for k in 5:
				_lock(lerpf(-0.8, 0.8, k / 4.0), 0.93, Vector3(0.1, 0.11, 0.09), 0.0, hl)
		"mohawk":
			body_kit.shell(C, R * 0.995, h.darkened(0.3).lerp(skin, 0.4), "head", 60.0, 90.0, 112.0)
			for k in 7:
				var t := lerpf(0.55, -1.6, k / 6.0)
				var d := Vector3(0, cos(t), sin(t))
				var base := C + d * HEAD_R * 0.98
				body_kit.tube(base, base + (d + Vector3(0, 0.35, 0)).normalized() * 0.42, 0.13, 0.0, a1 if k % 2 else h, "head", 8)
	# extra volume per style
	match style:
		"bob":
			for s in [-1.0, 1.0]:
				body_kit.ellipsoid(C + Vector3(0.44 * s, -0.12, -0.04), Vector3(0.16, 0.3, 0.3), h, "head")
			body_kit.ellipsoid(C + Vector3(0, -0.05, -0.22), Vector3(0.48, 0.36, 0.3), h, "head")
		"bun":
			if not covered:
				body_kit.sphere(C + Vector3(0, 0.46, -0.18), 0.19, h, "head")
				body_kit.torus(C + Vector3(0, 0.34, -0.15), 0.12, 0.03, a1, "head", Basis.from_euler(Vector3(-0.4, 0, 0)))
			for s in [-1.0, 1.0]:
				body_kit.ellipsoid(C + Vector3(0.45 * s, -0.18, 0.08), Vector3(0.06, 0.16, 0.06), h, "head")
		"ponytail":
			body_kit.torus(C + Vector3(0, 0.12, -0.5), 0.07, 0.03, a1, "head", Basis.from_euler(Vector3(PI / 2 - 0.3, 0, 0)))
			body_kit.ellipsoid(C + Vector3(0, -0.08, -0.6), Vector3(0.13, 0.26, 0.12), h, "head", Basis.from_euler(Vector3(0.35, 0, 0)))
			body_kit.ellipsoid(C + Vector3(0, -0.38, -0.62), Vector3(0.09, 0.16, 0.08), hl, "head", Basis.from_euler(Vector3(0.1, 0, 0)))
		"twintails":
			for s in [-1.0, 1.0]:
				var base := C + Vector3(0.48 * s, 0.12, -0.12)
				body_kit.sphere(base, 0.06, a1, "head")
				body_kit.ellipsoid(base + Vector3(0.12 * s, -0.25, -0.02), Vector3(0.13, 0.28, 0.12), h, "head", Basis.from_euler(Vector3(0, 0, 0.3 * s)))
				body_kit.ellipsoid(base + Vector3(0.18 * s, -0.55, 0.0), Vector3(0.09, 0.16, 0.09), hl, "head", Basis.from_euler(Vector3(0, 0, -0.2 * s)))
		"glam_waves", "long_wavy":
			for k in 4:
				var y := -0.05 - k * 0.2
				for s in [-1.0, 0.0, 1.0]:
					var x: float = 0.36 * s * (1.0 - k * 0.08)
					var z := -0.25 if s == 0.0 else -0.12
					body_kit.ellipsoid(C + Vector3(x + 0.04 * sin(k * 2.0), y, z), Vector3(0.18, 0.15, 0.17), h if (k + int(s)) % 2 else hl, "head")
		"short_part", "fringe_crop":
			body_kit.ellipsoid(C + Vector3(0, -0.06, -0.3), Vector3(0.42, 0.32, 0.22), h, "head")


## A sculpted teardrop lock of hair hanging over the forehead at azimuth `a` (0 = front centre):
## rooted up on the scalp and tapering to a point. size: x = width, y = length, z = thickness.
func _lock(a: float, th: float, size: Vector3, tilt: float, col: Color) -> void:
	var root_th := th - 0.42
	var d0 := Vector3(sin(a) * sin(root_th), cos(root_th), cos(a) * sin(root_th))
	var d1 := Vector3(sin(a) * sin(th), cos(th), cos(a) * sin(th))
	var p0 := HEAD_C + d0 * HEAD_R * 1.04
	var tip := HEAD_C + d1 * HEAD_R * 1.07 + Vector3(sin(tilt) * size.y * 0.6, 0, 0)
	tip = p0 + (tip - p0).normalized() * size.y * 1.6
	var axis := (tip - p0).normalized()
	var out := d1
	var x := axis.cross(out).normalized()
	var z := x.cross(axis).normalized()
	var frame := Transform3D(Basis(x * size.x, axis, z * size.x), p0)
	var L := p0.distance_to(tip)
	body_kit.lathe([Vector2(-0.02, 0.0), Vector2(0.0, 0.7), Vector2(L * 0.3, 1.0), Vector2(L * 0.7, 0.62), Vector2(L, 0.0)],
		frame, col, "head", size.z / maxf(size.x, 0.001), 10)


# ======================================================================= hat
func _hat(k: ChibiKit) -> void:
	var hat: String = e.get("hat", "none")
	var c := hat_col
	var top_y := HEAD_C.y + HEAD_R.y        # top of the head
	var H := "head"
	match hat:
		"toque_tall", "toque_med", "baker_puff":
			var tall: float = {"toque_tall": 0.55, "toque_med": 0.38, "baker_puff": 0.22}[hat]
			k.lathe([Vector2(0, 0), Vector2(0, 0.47), Vector2(0.16, 0.48), Vector2(0.17, 0.44), Vector2(0.17 + tall, 0.47), Vector2(0.2 + tall, 0)],
				Transform3D(Basis.IDENTITY, Vector3(0, top_y - 0.2, 0.0)), c, H, 1.0, 24)
			for i in 7:
				var a := i * TAU / 7.0
				k.sphere(Vector3(sin(a) * 0.34, top_y + tall + 0.02, cos(a) * 0.34), 0.2, c, H)
			k.sphere(Vector3(0, top_y + tall + 0.12, 0), 0.3, c, H)
			k.torus(Vector3(0, top_y - 0.12, 0.0), 0.49, 0.035, c.darkened(0.08), H)
		"skullcap":
			k.shell(HEAD_C + Vector3(0, 0.02, -0.01), HEAD_R * 1.08, c, H, 52.0, 80.0, 100.0)
		"bandana":
			k.lathe([Vector2(0, 0.52), Vector2(0.14, 0.5)], Transform3D(Basis.from_euler(Vector3(-0.12, 0, 0)), Vector3(0, top_y - 0.27, 0.0)), c, H, 0.95, 24)
			k.ellipsoid(Vector3(0, top_y - 0.2, -0.5), Vector3(0.08, 0.06, 0.05), c, H)
			for s in [-1.0, 1.0]:
				k.ellipsoid(Vector3(0.08 * s, top_y - 0.32, -0.55), Vector3(0.05, 0.13, 0.03), c, H, Basis.from_euler(Vector3(0.3, 0, 0.4 * s)))
		"cap":
			k.shell(HEAD_C + Vector3(0, 0.04, -0.01), HEAD_R * 1.09, c, H, 58.0, 82.0, 92.0)
			k.ellipsoid(Vector3(0, top_y - 0.18, 0.5), Vector3(0.32, 0.03, 0.22), c.darkened(0.15), H, Basis.from_euler(Vector3(-0.15, 0, 0)))
			k.sphere(Vector3(0, top_y + 0.06, 0.03), 0.04, c.darkened(0.2), H)
		"beret":
			k.ellipsoid(Vector3(0.06, top_y - 0.02, -0.02), Vector3(0.56, 0.15, 0.52), c, H, Basis.from_euler(Vector3(-0.1, 0, -0.22)))
			k.tube(Vector3(0.05, top_y + 0.1, 0.0), Vector3(0.05, top_y + 0.17, 0.0), 0.025, 0.02, c.darkened(0.2), H, 6)
		"cowboy":
			k.lathe([Vector2(0, 0), Vector2(0, 0.38), Vector2(0.3, 0.34), Vector2(0.33, 0.0)], Transform3D(Basis.IDENTITY, Vector3(0, top_y - 0.12, -0.02)), c, H, 1.0, 20)
			k.lathe([Vector2(0.1, 0.85), Vector2(0, 0.6), Vector2(0.0, 0.36)], Transform3D(Basis.IDENTITY, Vector3(0, top_y - 0.13, -0.02)), c.darkened(0.08), H, 0.9, 24)
			k.torus(Vector3(0, top_y - 0.05, -0.02), 0.37, 0.025, a1, H)
		"sailor":
			k.lathe([Vector2(0, 0.46), Vector2(0.2, 0.5), Vector2(0.24, 0.0)], Transform3D(Basis.from_euler(Vector3(-0.15, 0, 0)), Vector3(0, top_y - 0.14, -0.02)), c, H, 1.0, 22)
			k.torus(Vector3(0, top_y - 0.1, -0.02), 0.47, 0.03, Color("2c4a8f"), H, Basis.from_euler(Vector3(-0.15, 0, 0)))
			k.sphere(Vector3(0, top_y - 0.04, 0.47), 0.05, Color("2c4a8f"), H)
		"visor":
			k.torus(Vector3(0, top_y - 0.2, 0.0), 0.5, 0.04, c, H, Basis.from_scale(Vector3(1, 1, 0.95)))
			k.ellipsoid(Vector3(0, top_y - 0.2, 0.52), Vector3(0.3, 0.025, 0.2), c, H, Basis.from_euler(Vector3(-0.2, 0, 0)))
		"sunhat":
			k.lathe([Vector2(0, 0), Vector2(0, 0.38), Vector2(0.22, 0.36), Vector2(0.27, 0.0)], Transform3D(Basis.IDENTITY, Vector3(0, top_y - 0.14, -0.02)), c, H, 1.0, 22)
			k.lathe([Vector2(-0.07, 0.74), Vector2(0, 0.56), Vector2(0.01, 0.36)], Transform3D(Basis.IDENTITY, Vector3(0, top_y - 0.14, -0.02)), c, H, 0.95, 28)
			k.torus(Vector3(0, top_y - 0.07, -0.02), 0.375, 0.035, a1, H)
			for i in 3:
				k.sphere(Vector3(0.28 + i * 0.05, top_y - 0.03, 0.22), 0.06, Color("ff8fa8") if i % 2 == 0 else Color("fff1a8"), H)
		"beanie":
			k.shell(HEAD_C + Vector3(0, 0.05, -0.01), HEAD_R * 1.1, c, H, 62.0, 82.0, 92.0)
			k.torus(Vector3(0, top_y - 0.27, 0.0), 0.5, 0.06, c.darkened(0.12), H, Basis.from_euler(Vector3(-0.1, 0, 0)))
			k.sphere(Vector3(0, top_y + 0.1, -0.02), 0.11, a2, H)
		"fedora", "bowler":
			var crown := 0.3 if hat == "fedora" else 0.24
			k.lathe([Vector2(0, 0), Vector2(0, 0.38), Vector2(crown * 0.7, 0.37), Vector2(crown, 0.28), Vector2(crown + 0.03, 0.0)],
				Transform3D(Basis.IDENTITY, Vector3(0, top_y - 0.12, -0.02)), c, H, 0.95, 22)
			var brim := 0.62 if hat == "fedora" else 0.5
			k.lathe([Vector2(0.03, brim), Vector2(0, brim * 0.85), Vector2(0.0, 0.36)], Transform3D(Basis.IDENTITY, Vector3(0, top_y - 0.12, -0.02)), c, H, 0.92, 24)
			k.torus(Vector3(0, top_y - 0.06, -0.02), 0.385, 0.03, a1 if hat == "fedora" else c.darkened(0.3), H, Basis.from_scale(Vector3(1, 1, 0.95)))
		"hardhat":
			k.shell(HEAD_C + Vector3(0, 0.07, 0.0), HEAD_R * 1.12, c, H, 75.0, 82.0, 88.0, 0.0, Basis.IDENTITY, 24, 9, true)
			k.torus(Vector3(0, top_y - 0.27, 0.02), 0.58, 0.04, c, H, Basis.IDENTITY, 0.0, TAU, 24, 6, true)
			k.tube(Vector3(0, top_y - 0.05, -0.4), Vector3(0, top_y + 0.07, 0.42), 0.05, 0.05, c.darkened(0.1), H, 8)
		"headphones", "cat_headset":
			k.torus(Vector3(0, top_y - 0.28, 0.0), 0.56, 0.045, Color("2b2b33"), H, Basis.from_euler(Vector3(PI / 2, 0, 0)), PI, TAU, 20, 6, true)
			for s in [-1.0, 1.0]:
				k.tube(Vector3(0.52 * s, top_y - 0.45, 0.0), Vector3(0.62 * s, top_y - 0.45, 0.0), 0.15, 0.15, c, H, 16, true, 1.0, true)
			if hat == "cat_headset":
				for s in [-1.0, 1.0]:
					k.tube(Vector3(0.28 * s, top_y - 0.08, 0.0), Vector3(0.38 * s, top_y + 0.2, 0.02), 0.12, 0.0, c, H, 3)
					k.tube(Vector3(0.29 * s, top_y - 0.04, 0.04), Vector3(0.36 * s, top_y + 0.14, 0.05), 0.06, 0.0, Color("ff9ec4"), H, 3)
		"tophat", "tophat_tall":
			var hh := 0.5 if hat == "tophat" else 0.78
			k.lathe([Vector2(0, 0), Vector2(0, 0.33), Vector2(hh, 0.36), Vector2(hh, 0.0)], Transform3D(Basis.from_euler(Vector3(0, 0, -0.08)), Vector3(0.02, top_y - 0.12, -0.02)), c, H, 0.95, 22)
			k.lathe([Vector2(0.03, 0.55), Vector2(0, 0.5), Vector2(0, 0.33)], Transform3D(Basis.from_euler(Vector3(0, 0, -0.08)), Vector3(0.02, top_y - 0.12, -0.02)), c, H, 0.92, 24)
			k.torus(Vector3(0.03, top_y - 0.02, -0.02), 0.34, 0.035, a1, H, Basis.from_euler(Vector3(0, 0, -0.08)))
		"crown", "tiara":
			var gold := Color("e9b830")
			if hat == "crown":
				k.lathe([Vector2(0, 0.3), Vector2(0.18, 0.33)], Transform3D(Basis.IDENTITY, Vector3(0, top_y - 0.06, -0.02)), gold, H, 1.0, 20, -PI, PI, true)
				for i in 6:
					var a := i * TAU / 6.0
					var base := Vector3(sin(a) * 0.32, top_y + 0.1, cos(a) * 0.32 - 0.02)
					k.tube(base, base + Vector3(0, 0.16, 0), 0.06, 0.0, gold, H, 6, true, 1.0, true)
					k.sphere(base + Vector3(0, 0.18, 0), 0.03, gold, H, true)
					k.sphere(Vector3(sin(a) * 0.335, top_y + 0.03, cos(a) * 0.335 - 0.02), 0.035, [Color("d6283b"), Color("2b6ad6"), Color("2fa860")][i % 3], H, true)
			else:
				k.torus(Vector3(0, top_y - 0.1, -0.02), 0.44, 0.022, Color("dfe4ea"), H, Basis.from_euler(Vector3(-0.5, 0, 0)), PI * 0.1, PI * 0.9, 16, 6, true)
				for i in 5:
					var a := lerpf(-0.7, 0.7, i / 4.0)
					var p := Vector3(sin(a) * 0.42, top_y - 0.02 + (0.1 if i == 2 else 0.04), cos(a) * 0.38)
					k.tube(p - Vector3(0, 0.08, 0), p + Vector3(0, 0.05, 0), 0.035, 0.0, Color("dfe4ea"), H, 4, true, 1.0, true)
					k.sphere(p - Vector3(0, 0.06, 0.02), 0.03, Color("8ad0ff") if i == 2 else Color("f2b5d4"), H, true)
		"ghutra":
			k.shell(HEAD_C + Vector3(0, 0.03, -0.02), HEAD_R * 1.1, c, H, 48.0, 150.0, 160.0)
			k.torus(Vector3(0, top_y - 0.12, -0.02), 0.45, 0.045, Color("1d1d1d"), H, Basis.from_scale(Vector3(1, 1, 0.95)))


# ================================================================ face extras
func _face_accessory(k: ChibiKit) -> void:
	var f: String = e.get("face_accessory", "none")
	var H := "head"
	match f:
		"mustache":
			for s in [-1.0, 1.0]:
				var m := _on_face(0.07 * s, 1.475, 0.01)
				k.ellipsoid(m[0], Vector3(0.085, 0.035, 0.035), hair.darkened(0.1), H, m[1] * Basis.from_euler(Vector3(0, 0, 0.35 * s)))
				k.sphere(m[0] + Vector3(0.08 * s, 0.025, -0.02), 0.025, hair.darkened(0.1), H)
		"beard":
			k.shell(HEAD_C + Vector3(0, -0.02, 0.02), HEAD_R * 1.04, hair, H, 64.0, 58.0, 0.0, 0.0, Basis.from_euler(Vector3(PI, 0, 0)), 24, 7)
			for s in [-1.0, 1.0]:
				var m := _on_face(0.07 * s, 1.475, 0.01)
				k.ellipsoid(m[0], Vector3(0.08, 0.035, 0.03), hair.darkened(0.1), H, m[1] * Basis.from_euler(Vector3(0, 0, 0.25 * s)))
		"glasses_round", "glasses_square", "sunglasses", "star_shades", "monocle":
			var frame := Color("2a2220") if f != "star_shades" else a1
			if "teacher" in e.id or "professor" in e.id or "grandma" in e.id:
				frame = Color("8a5a2b")
			var sides: Array = [1.0] if f == "monocle" else [-1.0, 1.0]
			for s in sides:
				var g := _on_face(0.18 * s, 1.615, 0.04)
				var b: Basis = g[1]
				match f:
					"glasses_round", "monocle":
						k.torus(g[0], 0.115, 0.014, frame if f != "monocle" else Color("e3b23c"), H, b * Basis.from_euler(Vector3(PI / 2, 0, 0)), 0.0, TAU, 20, 6, true)
					"glasses_square":
						for q in [[Vector3(0, 0.09, 0), Vector3(0.24, 0.025, 0.02)], [Vector3(0, -0.09, 0), Vector3(0.24, 0.025, 0.02)],
								[Vector3(0.11, 0, 0), Vector3(0.025, 0.2, 0.02)], [Vector3(-0.11, 0, 0), Vector3(0.025, 0.2, 0.02)]]:
							k.box(g[0] + b * q[0], q[1], frame, H, b, true)
					"sunglasses":
						k.ellipsoid(g[0], Vector3(0.13, 0.1, 0.02), Color("15151a"), H, b, 14, 8, true)
					"star_shades":
						k.star(g[0], 0.15, 0.03, a1, H, b, true)
						k.star(g[0] + b * Vector3(0, 0, 0.018), 0.1, 0.01, Color("201a2a"), H, b, true)
				if f != "monocle":
					k.tube(g[0] + b * Vector3(0.12 * s, 0.02, -0.01), Vector3(0.53 * s, 1.63, 0.02), 0.012, 0.012, frame, H, 5, true, 1.0, true)
			if f == "monocle":
				k.tube(Vector3(0.27, 1.55, 0.44), Vector3(0.3, 1.25, 0.38), 0.006, 0.006, Color("e3b23c"), H, 4)
			elif f != "monocle":
				var br := _on_face(0.0, 1.62, 0.045)
				k.box(br[0], Vector3(0.1, 0.022, 0.02), frame, H, br[1], true)
		"cyber_visor":
			k.torus(Vector3(0, 1.62, 0.03), 0.52, 0.06, Color("38e0ff"), H, Basis.from_scale(Vector3(1, 0.9, 0.95)), -PI * 0.95, -PI * 0.05, 24, 6, true)
		"earpiece":
			k.sphere(HEAD_C + Vector3(-0.56, -0.08, 0.0), 0.04, Color("1d1d1d"), H, true)
			k.tube(HEAD_C + Vector3(-0.56, -0.1, 0.02), HEAD_C + Vector3(-0.3, -0.35, 0.35), 0.008, 0.008, Color("1d1d1d"), H, 4)


# ===================================================================== props
## Props are modelled in grip space (origin in the fist, +Y up, +Z forward) and follow the
## right hand slot in every animation.
func _prop(k: ChibiKit) -> void:
	var prop: String = e.get("prop", "none")
	if prop == "none":
		return
	var hand := Vector3.ZERO
	# tools are built along +Y, then tipped a little forward out of the fist
	var hold := Transform3D(Basis.from_euler(Vector3(0.45, 0, 0)), hand)
	var P := "handslot.r"
	var wood := Color("9a6a3f")
	var steel := Color("cfd4da")
	var gold := Color("e9b830")
	var T := func(p: Vector3) -> Vector3: return hold * p
	var B := hold.basis
	match prop:
		"spatula":
			k.tube(T.call(Vector3(0, -0.05, 0)), T.call(Vector3(0, 0.35, 0)), 0.028, 0.025, wood, P, 8)
			k.box(T.call(Vector3(0, 0.48, 0)), Vector3(0.18, 0.2, 0.025), steel, P, B, true)
		"frying_pan":
			k.tube(T.call(Vector3(0, -0.05, 0)), T.call(Vector3(0, 0.32, 0)), 0.03, 0.03, Color("2b2b2b"), P, 8)
			k.lathe([Vector2(0, 0), Vector2(0, 0.2), Vector2(0.07, 0.24), Vector2(0.06, 0.22), Vector2(0.01, 0.18), Vector2(0.01, 0)],
				Transform3D(B * Basis.from_euler(Vector3(-PI / 2, 0, 0)), T.call(Vector3(0, 0.55, 0))), Color("2f2f33"), P, 1.0, 20, -PI, PI, true)
			for i in 3:
				k.sphere(T.call(Vector3(-0.06 + i * 0.06, 0.55, 0.07)), 0.04, [Color("e85d4a"), Color("6cbf4f"), Color("f2c94c")][i], P)
		"rolling_pin":
			k.tube(T.call(Vector3(-0.3, 0.1, 0)), T.call(Vector3(0.3, 0.1, 0)), 0.065, 0.065, Color("e0b47c"), P, 12)
			for s in [-1.0, 1.0]:
				k.tube(T.call(Vector3(0.3 * s, 0.1, 0)), T.call(Vector3(0.42 * s, 0.1, 0)), 0.03, 0.03, wood, P, 8)
		"whisk":
			k.tube(T.call(Vector3(0, -0.05, 0)), T.call(Vector3(0, 0.22, 0)), 0.03, 0.025, Color("e85d8a") if "pastry" in e.id else steel, P, 8)
			for i in 4:
				k.torus(T.call(Vector3(0, 0.38, 0)), 0.09, 0.008, steel, P, B * Basis.from_euler(Vector3(0, i * PI / 4, PI / 2)) * Basis.from_scale(Vector3(1.0, 1.0, 1.8)), 0.0, TAU, 14, 4, true)
		"cleaver":
			k.tube(T.call(Vector3(0, -0.05, 0)), T.call(Vector3(0, 0.2, 0)), 0.035, 0.035, wood, P, 8)
			k.box(T.call(Vector3(0.06, 0.36, 0)), Vector3(0.22, 0.3, 0.025), steel, P, B, true)
		"baguette":
			k.ellipsoid(T.call(Vector3(0, 0.25, 0)), Vector3(0.07, 0.42, 0.07), Color("d9a45b"), P, B)
			for i in 4:
				k.ellipsoid(T.call(Vector3(0, 0.0 + i * 0.16, 0.055)), Vector3(0.035, 0.05, 0.02), Color("f1d29a"), P, B * Basis.from_euler(Vector3(0, 0, 0.5)))
		"ladle":
			k.tube(T.call(Vector3(0, -0.05, 0)), T.call(Vector3(0, 0.42, 0)), 0.022, 0.022, steel, P, 6)
			k.shell(T.call(Vector3(0, 0.48, 0.05)), Vector3(0.1, 0.08, 0.1), steel, P, 180.0, 180.0, 180.0, 90.0, B, 14, 5, true)
		"coffee_pot":
			k.lathe([Vector2(0, 0), Vector2(0, 0.11), Vector2(0.18, 0.12), Vector2(0.26, 0.07), Vector2(0.3, 0.04), Vector2(0.3, 0)],
				Transform3D(Basis.IDENTITY, hand + Vector3(0, -0.3, 0.12)), Color("3b3b40"), P, 1.0, 16, -PI, PI, true)
			k.tube(hand + Vector3(0, -0.14, 0.22), hand + Vector3(0, -0.06, 0.32), 0.025, 0.015, Color("3b3b40"), P, 6)
			k.sphere(hand + Vector3(0, 0.0, 0.12), 0.035, Color("a8743a"), P)
		"teacup":
			k.lathe([Vector2(0, 0.14), Vector2(0.02, 0.15), Vector2(0.025, 0.0)], Transform3D(Basis.IDENTITY, hand + Vector3(0, 0.02, 0.15)), Color("f6f1e6"), P, 1.0, 16)
			k.lathe([Vector2(0, 0), Vector2(0, 0.06), Vector2(0.1, 0.085), Vector2(0.1, 0.0)], Transform3D(Basis.IDENTITY, hand + Vector3(0, 0.04, 0.15)), Color("f6f1e6"), P, 1.0, 16, -PI, PI, true)
			k.torus(hand + Vector3(0, 0.08, 0.15), 0.085, 0.01, a1, P, Basis.IDENTITY, 0.0, TAU, 16, 4)
			k.sphere(hand + Vector3(0, 0.135, 0.15), 0.07, Color("8a5a2b"), P)
		"cake_stand", "silver_tray", "cloche_tray", "burger_plate":
			var plate := hand + Vector3(0, 0.08, 0.28)
			var plate_col := steel if prop != "burger_plate" else Color("f6f1e6")
			k.lathe([Vector2(0, 0), Vector2(0, 0.3), Vector2(0.03, 0.33), Vector2(0.035, 0.0)], Transform3D(Basis.IDENTITY, plate), plate_col, P, 1.0, 24, -PI, PI, prop != "burger_plate")
			match prop:
				"cake_stand":
					k.lathe([Vector2(0, 0), Vector2(0, 0.2), Vector2(0.16, 0.2), Vector2(0.17, 0.0)], Transform3D(Basis.IDENTITY, plate + Vector3(0, 0.03, 0)), Color("fbe3ea"), P, 1.0, 20)
					k.torus(plate + Vector3(0, 0.19, 0), 0.19, 0.025, Color("ff9ab8"), P)
					for i in 5:
						var a := i * TAU / 5.0
						k.sphere(plate + Vector3(sin(a) * 0.12, 0.22, cos(a) * 0.12), 0.035, Color("e8344b"), P, true)
				"cloche_tray":
					k.shell(plate + Vector3(0, 0.03, 0), Vector3(0.25, 0.24, 0.25), steel, P, 90.0, 90.0, 90.0, 0.0, Basis.IDENTITY, 20, 7, true)
					k.sphere(plate + Vector3(0, 0.3, 0), 0.035, steel, P, true)
				"burger_plate":
					k.ellipsoid(plate + Vector3(0, 0.07, 0), Vector3(0.16, 0.05, 0.16), Color("d9963f"), P)
					k.ellipsoid(plate + Vector3(0, 0.13, 0), Vector3(0.17, 0.03, 0.17), Color("5a3220"), P)
					k.ellipsoid(plate + Vector3(0, 0.16, 0), Vector3(0.18, 0.015, 0.18), Color("6cbf4f"), P)
					k.ellipsoid(plate + Vector3(0, 0.2, 0), Vector3(0.16, 0.07, 0.16), Color("e0a050"), P)
				"silver_tray":
					k.lathe([Vector2(0, 0), Vector2(0, 0.06), Vector2(0.12, 0.05), Vector2(0.16, 0.035), Vector2(0.16, 0.0)], Transform3D(Basis.IDENTITY, plate + Vector3(0.1, 0.03, 0)), Color("e6f0f5"), P, 1.0, 12)
					k.lathe([Vector2(0, 0), Vector2(0, 0.06), Vector2(0.12, 0.05), Vector2(0.16, 0.035), Vector2(0.16, 0.0)], Transform3D(Basis.IDENTITY, plate + Vector3(-0.1, 0.03, 0.05)), Color("e6f0f5"), P, 1.0, 12)
		"golden_fork":
			k.tube(T.call(Vector3(0, -0.05, 0)), T.call(Vector3(0, 0.32, 0)), 0.025, 0.025, gold, P, 6, true, 1.0, true)
			for x in [-0.05, -0.017, 0.017, 0.05]:
				k.tube(T.call(Vector3(x * 0.8, 0.32, 0)), T.call(Vector3(x, 0.5, 0)), 0.014, 0.01, gold, P, 5, true, 1.0, true)
		"notepad", "menu", "clipboard", "book_stack", "smartphone", "gamepad", "palette":
			var plate := hand + Vector3(0.02, 0.06, 0.12)
			match prop:
				"notepad":
					k.box(plate, Vector3(0.18, 0.25, 0.04), Color("fff6d8"), P, Basis.from_euler(Vector3(-0.4, 0, 0)))
					k.tube(plate + Vector3(-0.09, 0.12, 0.03), plate + Vector3(0.09, 0.12, 0.03), 0.015, 0.015, Color("8a8f96"), P, 6)
				"menu":
					k.box(plate + Vector3(0, 0.04, 0), Vector3(0.26, 0.36, 0.035), Color("7a1f2b"), P, Basis.from_euler(Vector3(-0.3, 0, 0)))
					k.box(plate + Vector3(0, 0.04, 0.02), Vector3(0.16, 0.04, 0.01), gold, P, Basis.from_euler(Vector3(-0.3, 0, 0)))
				"clipboard":
					k.box(plate + Vector3(0, 0.04, 0), Vector3(0.24, 0.32, 0.025), Color("9a6b3d"), P, Basis.from_euler(Vector3(-0.3, 0, 0)))
					k.box(plate + Vector3(0, 0.03, 0.017), Vector3(0.2, 0.25, 0.01), Color("fbfbfb"), P, Basis.from_euler(Vector3(-0.3, 0, 0)))
					k.box(plate + Vector3(0, 0.19, 0.04), Vector3(0.09, 0.04, 0.03), steel, P, Basis.from_euler(Vector3(-0.3, 0, 0)), true)
				"book_stack":
					for i in 3:
						k.box(hand + Vector3(0, -0.02 + i * 0.075, 0.18), Vector3(0.26 - i * 0.02, 0.07, 0.2), [a1, a2.darkened(0.2), Color("5fb36b")][i], P, Basis.from_euler(Vector3(0, i * 0.2, 0)))
				"smartphone":
					k.box(plate, Vector3(0.11, 0.2, 0.02), Color("161618"), P, Basis.from_euler(Vector3(-0.6, 0, 0)), true)
					k.box(plate + Vector3(0, 0.005, 0.012), Vector3(0.09, 0.16, 0.005), Color("6fc3ff"), P, Basis.from_euler(Vector3(-0.6, 0, 0)), true)
				"gamepad":
					k.ellipsoid(plate, Vector3(0.16, 0.06, 0.1), Color("2b2b33"), P)
					for s in [-1.0, 1.0]:
						k.sphere(plate + Vector3(0.08 * s, 0.05, 0.02), 0.025, Color("e85d4a") if s > 0 else Color("4a90d9"), P, true)
				"palette":
					k.ellipsoid(plate, Vector3(0.2, 0.02, 0.15), Color("e3c59a"), P)
					for i in 5:
						k.sphere(plate + Vector3(-0.12 + i * 0.06, 0.025, 0.05 * sin(i * 1.3)), 0.028, [Color("e2574c"), Color("4a90d9"), Color("f3d34a"), Color("5fb36b"), Color("b36fd6")][i], P, true)
		"wine_bottle":
			k.lathe([Vector2(0, 0), Vector2(0, 0.075), Vector2(0.24, 0.075), Vector2(0.32, 0.03), Vector2(0.42, 0.028), Vector2(0.42, 0)],
				Transform3D(Basis.IDENTITY, hand + Vector3(0, -0.12, 0.08)), Color("2f4a2a"), P, 1.0, 14, -PI, PI, true)
			k.lathe([Vector2(0.1, 0.078), Vector2(0.2, 0.078)], Transform3D(Basis.IDENTITY, hand + Vector3(0, -0.12, 0.08)), Color("f0e6cf"), P, 1.0, 14)
			k.tube(hand + Vector3(0, 0.28, 0.08), hand + Vector3(0, 0.32, 0.08), 0.032, 0.032, Color("8a1f2b"), P, 8)
		"microphone":
			k.tube(T.call(Vector3(0, -0.05, 0)), T.call(Vector3(0, 0.22, 0)), 0.03, 0.04, Color("1f1f24"), P, 8)
			k.sphere(T.call(Vector3(0, 0.3, 0)), 0.075, Color("c8ccd2"), P, true)
		"magnifying_glass":
			k.tube(T.call(Vector3(0, -0.05, 0)), T.call(Vector3(0, 0.2, 0)), 0.028, 0.028, wood, P, 8)
			k.torus(T.call(Vector3(0, 0.33, 0)), 0.11, 0.022, gold, P, B, 0.0, TAU, 20, 6, true)
			k.ellipsoid(T.call(Vector3(0, 0.33, 0)), Vector3(0.1, 0.008, 0.1), Color("cfe9ff"), P, B, 16, 4, true)
		"wand":
			k.tube(T.call(Vector3(0, -0.05, 0)), T.call(Vector3(0, 0.4, 0)), 0.02, 0.012, Color("1d1d1d"), P, 6)
			k.tube(T.call(Vector3(0, 0.33, 0)), T.call(Vector3(0, 0.42, 0)), 0.014, 0.012, Color("f5f5f5"), P, 6)
			k.star(T.call(Vector3(0, 0.48, 0)), 0.07, 0.02, gold, P, Basis.IDENTITY, true)
		"handbag", "briefcase":
			var bag_col: Color = a1 if prop == "handbag" else Color("5a3a22")
			var bp := hand + Vector3(0, -0.24, 0.0)
			if prop == "handbag":
				k.ellipsoid(bp, Vector3(0.17, 0.13, 0.08), bag_col, P, Basis.IDENTITY, 14, 8, true)
				k.torus(bp + Vector3(0, 0.12, 0), 0.09, 0.012, bag_col.darkened(0.3), P, Basis.from_euler(Vector3(PI / 2, 0, 0)), PI, TAU, 12, 4)
				k.sphere(bp + Vector3(0, 0.07, 0.08), 0.02, gold, P, true)
			else:
				k.box(bp + Vector3(0, -0.05, 0), Vector3(0.42, 0.3, 0.1), bag_col, P, Basis.IDENTITY, true)
				k.torus(bp + Vector3(0, 0.12, 0), 0.06, 0.014, Color("2a1a10"), P, Basis.from_euler(Vector3(PI / 2, 0, 0)), PI, TAU, 10, 4)
				for s in [-1.0, 1.0]:
					k.box(bp + Vector3(0.12 * s, 0.08, 0.055), Vector3(0.04, 0.03, 0.01), gold, P, Basis.IDENTITY, true)
		"cane":
			k.tube(hand + Vector3(0, 0.02, 0.05), hand + Vector3(0, -1.0, 0.12), 0.025, 0.025, Color("3a2516"), P, 8)
			k.torus(hand + Vector3(0, 0.04, 0.0), 0.06, 0.025, gold if e.category == "vips" else Color("3a2516"), P, Basis.from_euler(Vector3(0, PI / 2, PI / 2)), PI, TAU, 10, 6, true)
		"umbrella":
			k.tube(hand + Vector3(0, -0.6, 0.1), hand + Vector3(0, 0.05, 0.05), 0.02, 0.02, Color("2a2a2a"), P, 6)
			k.lathe([Vector2(0, 0.0), Vector2(0.02, 0.06), Vector2(0.4, 0.09), Vector2(0.42, 0.0)], Transform3D(Basis.from_euler(Vector3(PI, 0, 0)), hand + Vector3(0, -0.15, 0.1)), a1, P, 1.0, 8)
		"wrench":
			k.box(T.call(Vector3(0, 0.15, 0)), Vector3(0.05, 0.36, 0.03), steel, P, B, true)
			k.torus(T.call(Vector3(0, 0.38, 0)), 0.06, 0.025, steel, P, B * Basis.from_euler(Vector3(PI / 2, 0, 0)), 0.6, TAU - 0.6, 12, 5, true)
		"guitar":
			var gp := hand + Vector3(0.1, -0.15, 0.25)
			k.ellipsoid(gp, Vector3(0.22, 0.24, 0.07), Color("c2722f"), P, Basis.from_euler(Vector3(0, 0, 0.6)), 16, 8, true)
			k.ellipsoid(gp + Vector3(-0.14, 0.18, 0), Vector3(0.16, 0.17, 0.07), Color("c2722f"), P, Basis.from_euler(Vector3(0, 0, 0.6)), 16, 8, true)
			k.tube(gp + Vector3(-0.1, 0.15, 0.04), gp + Vector3(-0.42, 0.6, 0.04), 0.03, 0.028, Color("3a2516"), P, 6)
			k.sphere(gp + Vector3(0.03, 0.02, 0.07), 0.05, Color("2a1a10"), P)
		"camera":
			var cp := hand + Vector3(0.05, 0.0, 0.18)
			k.box(cp, Vector3(0.24, 0.15, 0.1), Color("1f1f24"), P, Basis.IDENTITY, true)
			k.tube(cp + Vector3(0, 0, 0.05), cp + Vector3(0, 0, 0.14), 0.055, 0.05, Color("3a3a40"), P, 12, true, 1.0, true)
			k.sphere(cp + Vector3(0, 0, 0.14), 0.035, Color("6fa8dc"), P, true)
			k.box(cp + Vector3(0.07, 0.09, 0), Vector3(0.05, 0.03, 0.04), Color("b8bec6"), P, Basis.IDENTITY, true)
		"trophy":
			var tp := hand + Vector3(0, 0.0, 0.15)
			k.lathe([Vector2(0, 0), Vector2(0, 0.08), Vector2(0.05, 0.07), Vector2(0.06, 0.025), Vector2(0.14, 0.025), Vector2(0.16, 0.07),
				Vector2(0.32, 0.13), Vector2(0.33, 0.0)], Transform3D(Basis.IDENTITY, tp), gold, P, 1.0, 16, -PI, PI, true)
			for s in [-1.0, 1.0]:
				k.torus(tp + Vector3(0.14 * s, 0.25, 0), 0.05, 0.012, gold, P, Basis.from_euler(Vector3(PI / 2, 0, 0)), 0.0, TAU, 10, 4, true)
			k.star(tp + Vector3(0, 0.2, 0.12), 0.04, 0.01, Color("fff3c0"), P, Basis.IDENTITY, true)
