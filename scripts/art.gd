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
	if false and SARAWAK_3D.has(str(it.sprite)):   # superseded by the Sarawak model set below
		var m := pack_model(SARAWAK_3D[it.sprite])
		m.scale = Vector3.ONE * float(it.h) / 0.76    # the planters are 0.7-0.77 m tall
		r.add_child(m)
		return
	var kind: String = it.kind
	if kind != "rug" and SARAWAK_GLB.has(str(it.sprite)):
		var h: float = it.h
		var m := sarawak_model(str(it.sprite), h)
		match kind:
			"wall":
				m.position = Vector3(0, float(it.y) - h * 0.5, float(SARAWAK_GLB[it.sprite][1]) * 0.5 + 0.02)   # back on the wall
			"ceiling":
				m.position = Vector3(0, float(it.y), 0)
				var cord := MeshInstance3D.new()
				cord.mesh = Outfits._cyl(0.012, 0.012, 1.4)
				cord.material_override = Outfits._mat(Color("3a2a1c"))
				cord.position = Vector3(0, float(it.y) + h + 0.7, 0)
				r.add_child(cord)
		r.add_child(m)
		return
	var tex := _tex(SARAWAK_DECOR + str(it.sprite) + ".png")
	if tex == null:
		return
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


# ------------------------------------------------------------------ Sarawak GLB models (assets/sarawak/models)
## The 60 Sarawak models: textured cut-out solids made from the decor artwork, each normalised to
## 1 unit. Per piece: [file, depth in metres]. Height comes from the catalogue ("h"); the depth is
## set per piece so the sides stay short (the source models are very thick, which smears the side
## colours); the base sits on the floor and the piece is centred on its spot.
const SARAWAK_MODELS := "res://assets/sarawak/models/"
const SARAWAK_GLB := {
	"totem_pole": ["01_carved_pillar", 0.45], "kenyalang_statue": ["02_hornbill", 0.4], "lantern_post": ["03_wall_lantern", 0.2],
	"floor_lantern": ["04_ornate_lantern", 0.5], "potted_palm": ["05_green_flower", 0.5], "heliconia_pot": ["06_heliconia", 0.4],
	"bunga_raya_pot": ["07_red_flower", 0.5], "yellow_orchids": ["08_yellow_orchid", 0.35], "pink_orchids": ["09_pink_flower", 0.45],
	"leafy_pot": ["10_tropical_plant", 0.5], "wide_planter": ["11_broadleaf_pot", 0.55], "low_planter": ["12_low_planter", 0.55],
	"stump_table": ["13_carved_display", 0.9], "rattan_sofa": ["14_red_sofa", 0.75], "rattan_loveseat": ["15_woven_sofa", 0.75],
	"carved_chair": ["16_carved_chair", 0.45], "rattan_chair": ["17_rattan_chair", 0.45], "bamboo_chair": ["18_bamboo_chair", 0.45],
	"rattan_armchair": ["19_woven_armchair", 0.55], "rattan_drum_stool": ["20_woven_stool", 0.5], "carved_drum": ["21_carved_stool", 0.55],
	"bamboo_stool": ["22_bamboo_stool", 0.4], "woven_drum": ["23_patterned_drum", 0.55], "pua_bench": ["24_patterned_bench", 0.5],
	"painted_cabinet": ["25_service_counter", 0.55], "dish_cabinet": ["26_dish_cabinet", 0.55], "drinks_station": ["27_drink_dispenser", 0.65],
	"buffet_counter": ["28_food_display", 0.8], "feather_stand": ["29_feather_ornament", 0.22], "ingan_basket": ["30_woven_jar", 0.5],
	"lidded_basket": ["31_lidded_jar", 0.5], "gong_stand": ["32_gong", 0.3], "bell_stand": ["33_bell", 0.3],
	"fern_planter": ["34_leaf_planter", 0.6], "hibiscus_planter": ["35_hibiscus_planter", 0.6], "palm_planter": ["36_tropical_planter", 0.6],
	"carved_railing": ["37_carved_railing", 0.12], "carved_gate": ["38_carved_railing_alt", 0.12], "rattan_screen": ["39_folding_screen", 0.1],
	"kenyalang_panel": ["40_hornbill_trim", 0.1], "carved_panel": ["41_carved_panel", 0.1], "woven_panel": ["42_woven_panel", 0.08],
	"pua_weave": ["43_textile_panel", 0.05], "pua_hanging_a": ["44_hanging_textile", 0.05], "pua_hanging_b": ["45_hanging_textile_alt", 0.05],
	"sun_disc": ["46_round_shield", 0.08], "woven_fan": ["47_woven_fan", 0.05], "terendak_hat": ["48_woven_hat", 0.14],
	"buffalo_horns": ["49_horn_ornament", 0.3], "terabai_shield_a": ["50_shield_gold", 0.1], "terabai_shield_b": ["51_shield_red", 0.1],
	"terabai_shield_c": ["52_shield_black", 0.1], "spirit_paddle_a": ["53_hanging_paddle", 0.06], "spirit_paddle_b": ["54_hanging_paddle_alt", 0.06],
	"rattan_dome_lamp": ["55_pendant_dome", 0.6], "rattan_lantern": ["56_pendant_woven", 0.45], "belian_lantern": ["57_pendant_lantern", 0.45],
	"hanging_fern": ["58_hanging_greenery", 0.4], "hanging_hibiscus": ["59_hanging_flowers", 0.4], "bamboo_chimes": ["60_wind_chime", 0.12],
}
static var _flat_meshes := {}
const SIDE_STRIP := 0.22   # how far into the drawing (in UV) the side faces reach


## The model for a Sarawak piece, `h` tall and `depth` deep, base on y = 0, centred, front +Z.
static func sarawak_model(sprite: String, h: float) -> Node3D:
	var root := Node3D.new()
	var entry: Array = SARAWAK_GLB.get(sprite, [])
	if entry.is_empty() or not ResourceLoader.exists(SARAWAK_MODELS + entry[0] + ".glb"):
		return root
	var n: Node3D = _load(SARAWAK_MODELS + entry[0] + ".glb").instantiate()
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mat: Material = mi.get_active_material(0)
		mi.mesh = _flat_normals(mi.mesh)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var b: AABB = mi.transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var k := h / maxf(box.size.y, 0.001)
	var depth_k := float(entry[1]) / maxf(box.size.z, 0.001)
	n.scale = Vector3(k, k, depth_k)
	n.position = Vector3(-box.get_center().x * k, -box.position.y * k, -box.get_center().z * depth_k)
	root.add_child(n)
	return root


## The source meshes have no normals: give them flat (per-face) normals, once per mesh.
static func _flat_normals(mesh: Mesh) -> Mesh:
	if mesh == null:
		return mesh
	if _flat_meshes.has(mesh):
		return _flat_meshes[mesh]
	var out := ArrayMesh.new()
	var mid_z := mesh.get_aabb().get_center().z
	for s in mesh.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from(mesh, s)
		st.deindex()
		st.generate_normals()
		var arr := st.commit_to_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		if uv.size() == v.size():
			# Side faces of the extrusion all sample one edge pixel, which smears into stripes.
			# Pull the UVs of their rear edge inward (towards the middle of the drawing), so each
			# side shows a strip of the carving or weave running in from that edge instead.
			for i in v.size():
				if absf(n[i].z) < 0.5 and v[i].z < mid_z:
					var inward := (Vector2(0.5, 0.5) - uv[i])
					if inward.length() > 0.001:
						uv[i] += inward.normalized() * SIDE_STRIP
			arr[Mesh.ARRAY_TEX_UV] = uv
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_flat_meshes[mesh] = out
	return out
