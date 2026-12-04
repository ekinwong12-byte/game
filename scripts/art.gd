class_name Art
## Builds catalog items from the supplied 3D models (assets/styles, vertex-coloured GLBs) and
## the KayKit Bistro pieces, arranges seats around tables, and adds effects: fire, water,
## fountain spray and lights. Item origin = centre of its footprint on the floor; wall items
## have their back at z = 0 and face +Z; ceiling items have their height built in.

const RB := "res://addons/kaykit_restaurant_bits/gltf/"
const FB := "res://addons/kaykit_furniture_bits/gltf/"
const WATER_SHADER := preload("res://shaders/water.gdshader")

## Table top height (for vases and food) per table.
const TOP_Y := {"bistro_round_table": 1.0, "french_cafe_table": 1.0, "italian_trattoria_table": 1.0,
	"japanese_low_table": 0.45, "oldstyle_banquet_table": 1.0, "shared_parasol_table": 1.0}

static var _vc_mat: StandardMaterial3D
static var _scene_cache := {}


## One shared material for every supplied model: their colours are stored per vertex.
static func vertex_color_material() -> StandardMaterial3D:
	if _vc_mat == null:
		_vc_mat = StandardMaterial3D.new()
		_vc_mat.vertex_color_use_as_albedo = true
		_vc_mat.roughness = 0.85
	return _vc_mat


static func _load(path: String) -> PackedScene:
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path)
	return _scene_cache[path]


## Instances a supplied model, with the vertex-colour material and sensible shadow settings.
static func model(id: String, shadows := true) -> Node3D:
	var n: Node3D = _load(Catalog.model_path(id)).instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = vertex_color_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


static func _kay(path: String, parent: Node3D, pos := Vector3.ZERO, rot_y := 0.0, s := 1.0) -> Node3D:
	var n: Node3D = _load(path).instantiate()
	parent.add_child(n)
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * s
	return n


static func _p(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := Outfits._part(mesh, c, pos, rot, scl)
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------------ seats
## Seats of a table in local space: pos, dir (seat -> table centre), floor (sit on a cushion),
## food (where the plate goes).
static func seats(id: String) -> Array:
	var out: Array = []
	var four := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	match id:
		"bistro_round_table":
			for d in four:
				out.append({"pos": d * 1.8, "dir": -d, "floor": false, "food": d * 0.78 + Vector3(0, 1.0, 0), "seat_h": 0.5, "seat_c": 0.05})
		"french_cafe_table":
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
				out.append({"pos": d * 1.0, "dir": -d, "floor": false, "food": d * 0.3 + Vector3(0, 1.0, 0), "seat_h": 0.55, "seat_c": 0.08})
		"italian_trattoria_table":
			for d in four:
				out.append({"pos": d * 1.55, "dir": -d, "floor": false, "food": d * 0.62 + Vector3(0, 1.02, 0), "seat_h": 0.55, "seat_c": 0.08})
		"japanese_low_table":
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
				out.append({"pos": d * 1.45, "dir": -d, "floor": true, "food": d * 0.55 + Vector3(0, 0.47, 0), "seat_h": 0.14, "seat_c": 0.0})
			for d in [Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				out.append({"pos": d * 1.1, "dir": -d, "floor": true, "food": d * 0.35 + Vector3(0, 0.47, 0), "seat_h": 0.14, "seat_c": 0.0})
		"oldstyle_banquet_table":
			for x in [-1.25, 0.0, 1.25]:
				for sz in [1.0, -1.0]:
					out.append({"pos": Vector3(x, 0, sz * 1.4), "dir": Vector3(0, 0, -sz), "floor": false, "food": Vector3(x, 1.02, sz * 0.45), "seat_h": 0.55, "seat_c": 0.08})
		"sarawak_round_table":
			for d in four:
				out.append({"pos": d * 1.8, "dir": -d, "floor": false, "food": d * 0.78 + Vector3(0, 1.0, 0), "seat_h": 0.5, "seat_c": 0.05})
		"sarawak_long_table":
			for x in [-1.25, 0.0, 1.25]:
				for sz in [1.0, -1.0]:
					out.append({"pos": Vector3(x, 0, sz * 1.4), "dir": Vector3(0, 0, -sz), "floor": false, "food": Vector3(x, 1.0, sz * 0.45), "seat_h": 0.5, "seat_c": 0.05})
		"shared_parasol_table":
			for d in four:
				out.append({"pos": d * 1.21, "dir": -d, "floor": false, "food": d * 0.55 + Vector3(0, 1.0, 0), "seat_h": 0.78, "seat_c": 0.0})
	return out


# ------------------------------------------------------------------ items
## Builds an item. Lights, glowing parts and fire are appended to `glows` so the day/night
## cycle can drive them.
static func build(id: String, glows: Array) -> Node3D:
	var it := Catalog.item(id)
	var r := Node3D.new()
	var kind: String = it.get("kind", "floor")
	if it.has("sprite"):
		_sprite_item(it, r)
	elif id in ["sarawak_round_table", "sarawak_long_table"]:
		_sarawak_table(id, r)
	elif id.begins_with("bistro_"):
		_bistro(id, r, glows)
	else:
		r.add_child(model(id, kind in ["table", "floor"]))
		if Catalog.TABLE_SEAT_MODEL.has(id):
			for s in seats(id):
				var seat := model(Catalog.TABLE_SEAT_MODEL[id])
				r.add_child(seat)
				seat.position = s.pos
				seat.rotation.y = atan2(s.dir.x, s.dir.z)  # seat models face +Z: turn them to the table
	match it.get("fx", ""):
		"light":
			var l: Array = it.light
			_light(r, Vector3(l[0], l[1], l[2]), Color("ffcf8a"), glows, 6.0, 1.3)
		"fire":
			var f: Array = it.fire
			_fire(r, Vector3(f[0], f[1], f[2]), glows)
		"water":
			_water(r, it.water)
		"fountain":
			_water(r, it.water)
			_fountain_spray(r, Vector3(0, 1.35, 0))
	return r


static func _bistro(id: String, r: Node3D, glows: Array) -> void:
	match id:
		"bistro_round_table":
			_kay(RB + "table_round_A.gltf", r)
			for s in seats(id):
				_kay(RB + "chair_A.gltf", r, s.pos, atan2(s.dir.x, s.dir.z))
		"bistro_cactus":
			_kay(FB + "cactus_medium_A.gltf", r, Vector3.ZERO, randf() * TAU, 0.85)
		"bistro_floor_lamp":
			_kay(FB + "lamp_standing.gltf", r, Vector3.ZERO, 0.0, 0.85)
		"bistro_bookcase":
			_kay(FB + "cabinet_medium_decorated.gltf", r)
		"bistro_armchair":
			_kay(FB + "armchair_pillows.gltf", r)
		"bistro_rug":
			_kay(FB + "rug_oval_A.gltf", r, Vector3(0, 0.01, 0))
		"bistro_painting":
			var f := _kay(FB + "pictureframe_medium.gltf", r, Vector3(0, 2.2, 0))
			_p(f, Outfits._box(0.56, 0.72, 0.02), Color("e9c46a"), Vector3(0, 0, 0.16))
			_p(f, Outfits._box(0.56, 0.27, 0.025), Color("f4a261"), Vector3(0, -0.22, 0.165))
			_p(f, Outfits._sphere(0.11), Color("2a9d8f"), Vector3(0.1, 0.1, 0.16), Vector3.ZERO, Vector3(1, 1, 0.1))
		"bistro_pendant":
			_p(r, Outfits._cyl(0.015, 0.015, 1.2), Color("222222"), Vector3(0, 3.4, 0))
			_p(r, Outfits._cyl(0.12, 0.45, 0.35), Color("2f6f5e"), Vector3(0, 2.7, 0))
			var bulb := _p(r, Outfits._sphere(0.14), Color("ffe6b0"), Vector3(0, 2.55, 0))
			bulb.material_override = _glow_mat(Color("ffe6b0"), glows)


static func _glow_mat(c: Color, glows: Array, max_e := 2.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.3
	glows.append({"material": m, "max": max_e, "phase": randf() * TAU, "steady": true})
	return m


static func _light(parent: Node3D, pos: Vector3, c: Color, glows: Array, rng := 6.0, energy := 1.4) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = rng
	l.light_energy = 0.0
	parent.add_child(l)
	l.position = pos
	glows.append({"light": l, "max": energy, "decor": true})


## Flickering flames and warm light, lit day and night.
static func _fire(parent: Node3D, pos: Vector3, glows: Array) -> void:
	var p := CPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.7
	p.local_coords = true
	p.direction = Vector3.UP
	p.spread = 18.0
	p.gravity = Vector3(0, 1.2, 0)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.18
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.3, 1.0))
	ramp.set_color(1, Color(1.0, 0.25, 0.05, 0.0))
	p.color_ramp = ramp
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	parent.add_child(p)
	p.position = pos
	var l := OmniLight3D.new()
	l.light_color = Color("ff9a4a")
	l.omni_range = 5.5
	parent.add_child(l)
	l.position = pos + Vector3(0, 0.4, 0.6)
	glows.append({"light": l, "max": 1.5, "fire": true, "phase": randf() * TAU, "decor": true})


static func _water(parent: Node3D, w: Array) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w[3], w[4])
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = WATER_SHADER
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = Vector3(w[0], w[1], w[2])


static func _fountain_spray(parent: Node3D, pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 1.0
	p.local_coords = true
	p.direction = Vector3.UP
	p.spread = 14.0
	p.gravity = Vector3(0, -6.5, 0)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 2.6
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 4
	mesh.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.9, 1.0, 0.8)
	mesh.material = mat
	p.mesh = mesh
	parent.add_child(p)
	p.position = pos


## Steam puffs (espresso machine).
static func steam(parent: Node3D, pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 1.6
	p.local_coords = true
	p.direction = Vector3.UP
	p.spread = 10.0
	p.gravity = Vector3(0.1, 0.3, 0)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.6))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	var mesh := SphereMesh.new()
	mesh.radius = 0.08
	mesh.height = 0.16
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	parent.add_child(p)
	p.position = pos
	return p


## A themed dish from the asset pack, sized to sit on a plate.
static func food(model_id: String) -> Node3D:
	var n := model(model_id, false)
	n.scale = Vector3.ONE * 0.85
	return n


# ------------------------------------------------------------------ Sarawak
const SARAWAK_DECOR := "res://assets/sarawak/decor/"
const SARAWAK_FOOD := "res://assets/sarawak/food/"
static var _tex_cache := {}


static func _tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


static func dish_texture(icon: String) -> Texture2D:
	if "/" in icon:
		return _tex("res://assets/" + icon + ".png")   # (the Seaside Cafe's dishes)
	return _tex(SARAWAK_FOOD + icon + ".png")


## A Sarawak dish: its picture (bowl or plate included), always turned to the camera.
static func dish_sprite(icon: String) -> Node3D:
	var root := Node3D.new()
	var tex := dish_texture(icon)
	if tex == null:
		return root
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = 0.7 / float(tex.get_width())     # about 70 cm across: readable from the camera
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.centered = true
	s.offset = Vector2(0, tex.get_height() * 0.5)   # base on the table
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.shaded = false
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(s)
	return root


## A decor piece drawn in the Sarawak decor sheet:
## floor and ceiling pieces stand upright and turn to face the camera (2.5D), wall pieces hang
## flat on the wall, rugs lie flat on the floor.
static func _sprite_item(it: Dictionary, r: Node3D) -> void:
	if SARAWAK_3D.has(str(it.sprite)) and ResourceLoader.exists(MODELS3D + SARAWAK_3D[it.sprite] + ".glb"):
		var m := pack_model(SARAWAK_3D[it.sprite])
		m.scale = Vector3.ONE * float(it.h) / 0.76    # the planters are 0.7-0.77 m tall
		r.add_child(m)
		return
	var tex := _tex(SARAWAK_DECOR + str(it.sprite) + ".png")
	if tex == null:
		return
	var kind: String = it.kind
	if kind == "rug":
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = it.size
		q.mesh = pm
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.roughness = 0.95
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position.y = 0.02
		r.add_child(q)
		return
	var s := Sprite3D.new()
	s.texture = tex
	var h: float = it.h
	s.pixel_size = h / float(tex.get_height())
	s.centered = false
	s.offset = Vector2(-tex.get_width() * 0.5, 0)       # base centred on the item's spot
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.shaded = true
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	match kind:
		"wall":
			s.position = Vector3(0, float(it.y) - h * 0.5, 0.06)   # flat on the wall, facing the room
		"ceiling":
			s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			s.position = Vector3(0, float(it.y), 0)
			var cord := MeshInstance3D.new()
			cord.mesh = Outfits._cyl(0.012, 0.012, 1.4)
			cord.material_override = Outfits._mat(Color("3a2a1c"))
			cord.position = Vector3(0, float(it.y) + h + 0.7, 0)
			r.add_child(cord)
		_:
			s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	r.add_child(s)


## Sarawak tables: belian (ironwood) tops with a pua kumbu runner, and rattan-tinted chairs.
static func _sarawak_table(id: String, r: Node3D) -> void:
	var wood := Outfits._mat(Color("6b4126"))
	var dark := Outfits._mat(Color("3e2516"))
	var runner := StandardMaterial3D.new()
	runner.albedo_texture = _tex("res://assets/sarawak/motif.png")
	runner.roughness = 0.9
	var top_y := 0.93
	if id == "sarawak_round_table":
		_p(r, Outfits._cyl(1.05, 1.05, 0.12), Color("6b4126"), Vector3(0, top_y, 0)).material_override = wood
		_p(r, Outfits._cyl(0.18, 0.3, top_y - 0.06), Color("3e2516"), Vector3(0, (top_y - 0.06) * 0.5, 0)).material_override = dark
		_p(r, Outfits._cyl(0.6, 0.65, 0.08), Color("3e2516"), Vector3(0, 0.04, 0)).material_override = dark
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.55, 2.1)
		q.mesh = pm
		q.material_override = runner
		q.position = Vector3(0, top_y + 0.065, 0)
		r.add_child(q)
	else:
		_p(r, Outfits._box(3.3, 0.12, 1.5), Color("6b4126"), Vector3(0, top_y, 0)).material_override = wood
		for x in [-1.45, 1.45]:
			for z in [-0.6, 0.6]:
				_p(r, Outfits._box(0.14, top_y - 0.06, 0.14), Color("3e2516"), Vector3(x, (top_y - 0.06) * 0.5, z)).material_override = dark
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(3.2, 0.5)
		q.mesh = pm
		var rm: StandardMaterial3D = runner.duplicate()
		rm.albedo_texture = _tex("res://assets/sarawak/motif_h.png")
		rm.uv1_scale = Vector3(2.5, 1, 1)
		q.material_override = rm
		q.position = Vector3(0, top_y + 0.065, 0)
		r.add_child(q)
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# chairs: the KayKit chair in a rattan tone
	var rattan := Outfits._mat(Color("c9954f"))
	for st in seats(id):
		var chair: Node3D = _load(RB + "chair_A.gltf").instantiate()
		r.add_child(chair)
		chair.position = st.pos
		chair.rotation.y = atan2(st.dir.x, st.dir.z)
		for mi in chair.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = rattan


# ------------------------------------------------------------------ GLB model pack (assets/models3d)
## The model pack's meshes carry vertex colours but no normals or materials: each mesh is given
## smooth-shaded normals once (cached) and the shared vertex-colour material.
const MODELS3D := "res://assets/models3d/"
static var _lit_meshes := {}


static func pack_model(rel: String, shadows := true) -> Node3D:
	var path := MODELS3D + rel + ".glb"
	if not ResourceLoader.exists(path):
		return Node3D.new()
	var n: Node3D = _load(path).instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.mesh = _with_normals(mi.mesh)
		mi.material_override = vertex_color_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


static func _with_normals(mesh: Mesh) -> Mesh:
	if mesh == null:
		return mesh
	if _lit_meshes.has(mesh):
		return _lit_meshes[mesh]
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from(mesh, s)
		st.generate_normals()
		st.commit(out)
	_lit_meshes[mesh] = out
	return out


## Sarawak decor pieces that have a real 3D model in the pack (shown instead of the drawing).
const SARAWAK_3D := {"bunga_raya_pot": "decor/hibiscus_planter", "pink_orchids": "decor/orchid_planter",
	"potted_palm": "decor/tropical_planter"}
