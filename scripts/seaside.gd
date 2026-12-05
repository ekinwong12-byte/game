class_name SeasideScenery
extends Node3D
## The Seaside Cafe's beach (the second restaurant): behind the cafe, where the Sarawak longhouse
## stands at the main restaurant, there is a sandy beach and the sea. Striped umbrellas and
## towels, loungers, a lifeguard tower, a wooden pier with a little hut, sailboats bobbing
## offshore, a lighthouse on the rocks, seagulls circling and waves washing up the sand.

const VOLLEY_EAST := Vector3(50.0, 0, -23.6)
const SHORE_Z := -28.0                  # the water's edge
const SAND := Rect2(-90.0, -31.0, 180.0, 14.5)   # x, z, width, depth (from the back alley to the sea)
const STRIPES := [Color("e8453c"), Color("3a88d0"), Color("ffcf3a"), Color("2fa07a"), Color("ff8ac0")]

var _boats: Array = []      # {"node", "phase", "speed", "x0"}
var _gulls: Array = []      # {"node", "centre", "r", "speed", "phase", "wings": [l, r]}
var _t := 0.0
var wind := 0.15          # 0..1: how hard the sea breeze blows (Windy days: umbrellas flap, boats rock)
var _swaying: Array = []   # umbrella canopies: {"node", "phase"}


static func create(nb: Node3D) -> SeasideScenery:
	var s := SeasideScenery.new()
	nb.add_child(s)
	s._build()
	return s


func _m(mesh: Mesh, col: Color, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var mi := Sarawak._mesh(parent if parent else self, mesh, Sarawak._col(col), pos, rot, scl)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _node(pos: Vector3, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = pos
	n.rotation.y = yaw
	return n


func _build() -> void:
	_sand_and_sea()
	for i in 10:
		var x := -54.0 + i * 12.0 + randf_range(-2, 2)
		if absf(x + 8.0) < 4.0:
			continue     # (the pier)
		_umbrella(Vector3(x, 0, -23.8 + randf_range(-1.0, 1.0)), STRIPES[i % STRIPES.size()])
	for x in [-46.0, -20.0, 8.6, 52.0]:   # (clear of the beach stalls)
		_lounger(Vector3(x, 0, -20.6), randf_range(-0.2, 0.2))
		_lounger(Vector3(x + 2.0, 0, -20.6), randf_range(-0.2, 0.2))
	_lifeguard_tower(Vector3(4.0, 0, -23.5))
	_pier(Vector3(-8.0, 0, SHORE_Z + 2.0), 30.0)
	_lighthouse(Vector3(52.0, 0, -46.0))
	_volleyball(Vector3(-32.0, 0, -22.0))
	_volleyball(Vector3(VOLLEY_EAST.x, 0, VOLLEY_EAST.z))   # (a second court east of the stalls: beachgoers play here)
	_sandcastle(Vector3(22.0, 0, -25.5))
	_surfboards(Vector3(10.0, 0, -18.8))
	for p in [Vector3(-64, 0, -19), Vector3(-26, 0, -18.5), Vector3(-1, 0, -18.2), Vector3(34, 0, -18.4),
			Vector3(46, 0, -19), Vector3(66, 0, -18.5)]:
		Sarawak.palm(get_parent(), p)
	for p in [Vector3(44, 0, -31), Vector3(47, 0, -34), Vector3(-70, 0, -30), Vector3(-66, 0, -33), Vector3(58, 0, -40)]:
		_rock(p, randf_range(1.2, 2.4))
	for i in 4:
		_boat(Vector3(-45.0 + i * 30.0 + randf_range(-6, 6), 0, -48.0 - randf_range(0, 22)), STRIPES[(i + 1) % STRIPES.size()])
	for i in 5:
		_gull(Vector3(randf_range(-30, 30), randf_range(7, 11), randf_range(-40, -26)))
	# shells and starfish on the sand
	for i in 14:
		var p := Vector3(randf_range(-60, 60), 0.06, randf_range(-26.5, -17.5))
		if i % 3 == 0:
			_starfish(p)
		else:
			_m(Sarawak._ball(0.16, 8), Color("f4e2d0") if i % 2 else Color("f0b8a8"), p, Vector3.ZERO, Vector3(1, 0.4, 0.8))


func _sand_and_sea() -> void:
	# sand, a darker strip of wet sand by the water, and the sea beyond
	_m(Sarawak._box(SAND.size.x, 0.1, SAND.size.y), Color("f1dca8"), Vector3(SAND.get_center().x, -0.01, SAND.get_center().y))
	for i in 40:     # a few darker ripples in the sand
		_m(Sarawak._box(randf_range(1.0, 3.0), 0.02, 0.12), Color("e2c990"), Vector3(randf_range(-70, 70), 0.045, randf_range(-27, -17)),
			Vector3(0, randf_range(-0.3, 0.3), 0))
	_m(Sarawak._box(SAND.size.x, 0.1, 3.0), Color("d8bf88"), Vector3(SAND.get_center().x, 0.0, SHORE_Z + 0.6))
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(420, 280)
	sea.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sea.gdshader")
	mat.set_shader_parameter("shore_z", SHORE_Z)
	sea.material_override = mat
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	sea.position = Vector3(0, 0.07, SHORE_Z - 140.0 + 0.6)


static var _vc: StandardMaterial3D
static var _canopies := {}


static func _vc_mat() -> StandardMaterial3D:
	if _vc == null:
		_vc = StandardMaterial3D.new()
		_vc.vertex_color_use_as_albedo = true
		_vc.roughness = 0.8
		_vc.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _vc


## A beach umbrella's canopy: a shallow cone in 12 panels, coloured and white in turn.
static func _striped_canopy(col: Color) -> ArrayMesh:
	var key := col.to_html()
	if _canopies.has(key):
		return _canopies[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 12
	var top := Vector3(0, 0.5, 0)
	for k in n:
		var a0 := k * TAU / n
		var a1 := (k + 1) * TAU / n
		var c := col if k % 2 == 0 else Color("fbf6ea")
		var p0 := Vector3(sin(a0) * 1.45, 0.0, cos(a0) * 1.45)
		var p1 := Vector3(sin(a1) * 1.45, 0.0, cos(a1) * 1.45)
		var nrm := (p1 - top).cross(p0 - top).normalized()
		for v in [top, p1, p0]:
			st.set_color(c)
			st.set_normal(nrm)
			st.add_vertex(v)
		# a little scalloped flap at the edge
		for v in [p0, p1, (p0 + p1) * 0.5 + Vector3(0, -0.18, 0)]:
			st.set_color(c)
			st.set_normal(nrm)
			st.add_vertex(v)
	_canopies[key] = st.commit()
	return _canopies[key]


func _umbrella(at: Vector3, col: Color) -> void:
	var root := _node(at, randf() * TAU)
	var tilt := randf_range(-0.12, 0.12)
	root.rotation.z = tilt
	_m(Sarawak._cyl(0.04, 0.05, 2.6, 6), Color("f4f4f4"), Vector3(0, 1.3, 0), Vector3.ZERO, Vector3.ONE, root)
	var canopy := MeshInstance3D.new()
	canopy.mesh = _striped_canopy(col)
	canopy.material_override = _vc_mat()
	canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(canopy)
	canopy.position = Vector3(0, 2.3, 0)
	_swaying.append({"node": canopy, "phase": randf() * TAU})
	_m(Sarawak._ball(0.08, 6), Color("fbf6ea"), Vector3(0, 2.82, 0), Vector3.ZERO, Vector3.ONE, root)
	# a towel and a bag beside it
	var towel := _m(Sarawak._box(0.9, 0.03, 1.8), STRIPES[randi() % STRIPES.size()], Vector3(0.9, 0.03, 0.4), Vector3(0, 0.3, 0), Vector3.ONE, root)
	towel.rotation.z = -tilt
	for i in 3:
		_m(Sarawak._box(0.9, 0.032, 0.14), Color("fbf6ea"), Vector3(0.9, 0.035, -0.2 + i * 0.5), Vector3(0, 0.3, 0), Vector3.ONE, root)
	if randf() < 0.6:
		_m(Sarawak._box(0.45, 0.32, 0.25), Color("ffcf3a") if randf() < 0.5 else Color("2fa07a"), Vector3(-0.6, 0.16, 0.5), Vector3(0, 0.4, 0), Vector3.ONE, root)


func _lounger(at: Vector3, yaw: float) -> void:
	var root := _node(at, yaw)
	_m(Sarawak._box(0.7, 0.08, 1.4), Color("fbf6ea"), Vector3(0, 0.35, 0.3), Vector3.ZERO, Vector3.ONE, root)
	_m(Sarawak._box(0.7, 0.08, 0.8), Color("fbf6ea"), Vector3(0, 0.6, -0.6), Vector3(-0.7, 0, 0), Vector3.ONE, root)
	for z in [0.8, -0.3]:
		for x in [-0.3, 0.3]:
			_m(Sarawak._cyl(0.03, 0.03, 0.35, 4), Color("c8a060"), Vector3(x, 0.17, z), Vector3.ZERO, Vector3.ONE, root)
	_m(Sarawak._box(0.62, 0.05, 1.9), Color("3a88d0") if randf() < 0.5 else Color("e8453c"), Vector3(0, 0.42, 0.05), Vector3.ZERO, Vector3.ONE, root)


func _lifeguard_tower(at: Vector3) -> void:
	var root := _node(at, 0.0)
	for x in [-0.9, 0.9]:
		for z in [-0.9, 0.9]:
			var leg := _m(Sarawak._cyl(0.08, 0.1, 3.2, 6), Color("fbf6ea"), Vector3(x * 0.85, 1.6, z * 0.85), Vector3(z * 0.08, 0, -x * 0.08), Vector3.ONE, root)
			leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var hut := _m(Sarawak._box(2.2, 1.4, 2.2), Color("e8453c"), Vector3(0, 3.9, 0), Vector3.ZERO, Vector3.ONE, root)
	hut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_m(Sarawak._box(2.3, 0.3, 2.3), Color("fbf6ea"), Vector3(0, 3.6, 0), Vector3.ZERO, Vector3.ONE, root)
	_m(Sarawak._box(1.6, 0.7, 0.05), Color("2a3a4a"), Vector3(0, 4.05, 1.11), Vector3.ZERO, Vector3.ONE, root)
	_m(Sarawak._prism(2.8, 2.8, 0.7), Color("fbf6ea"), Vector3(0, 4.6, 0), Vector3.ZERO, Vector3.ONE, root)
	for i in 7:     # ramp
		_m(Sarawak._box(0.8, 0.06, 0.35), Color("c8a060"), Vector3(0, 0.3 + i * 0.45, 1.4 + (6 - i) * 0.42), Vector3.ZERO, Vector3.ONE, root)
	_m(Sarawak._cyl(0.03, 0.03, 1.4, 4), Color("f4f4f4"), Vector3(1.0, 5.6, 0), Vector3.ZERO, Vector3.ONE, root)
	_m(Sarawak._box(0.05, 0.4, 0.6), Color("ffcf3a"), Vector3(1.0, 6.05, 0.3), Vector3.ZERO, Vector3.ONE, root)
	var ring := _m(TorusMesh.new(), Color("ff6a3a"), Vector3(0, 3.9, 1.13), Vector3(PI / 2, 0, 0), Vector3.ONE * 0.45, root)
	(ring.mesh as TorusMesh).inner_radius = 0.6
	(ring.mesh as TorusMesh).outer_radius = 0.9


## A wooden pier on posts out over the water, with a hut and lamps at the end.
func _pier(at: Vector3, length: float) -> void:
	var root := _node(at, 0.0)
	var deck := _m(Sarawak._box(3.0, 0.2, length), Color("b98a5a"), Vector3(0, 0.75, -length / 2), Vector3.ZERO, Vector3.ONE, root)
	deck.material_override = Sarawak._tex_mat("planks.png", Vector3(1, length / 3.0, 1))
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var n := int(length / 3.0)
	for i in n + 1:
		for x in [-1.4, 1.4]:
			_m(Sarawak._cyl(0.14, 0.14, 2.2, 6), Color("6b4428"), Vector3(x, 0.0, -i * 3.0), Vector3.ZERO, Vector3.ONE, root)
			_m(Sarawak._cyl(0.04, 0.04, 0.9, 4), Color("8a5a35"), Vector3(x, 1.3, -i * 3.0), Vector3.ZERO, Vector3.ONE, root)
		if i < n:
			for x in [-1.4, 1.4]:
				_m(Sarawak._box(0.06, 0.06, 3.0), Color("8a5a35"), Vector3(x, 1.7, -i * 3.0 - 1.5), Vector3.ZERO, Vector3.ONE, root)
	# the hut at the end
	var hz := -length + 2.0
	var hut := _m(Sarawak._box(2.6, 2.0, 2.4), Color("5fc4e8"), Vector3(0, 1.85, hz), Vector3.ZERO, Vector3.ONE, root)
	hut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_m(Sarawak._box(1.0, 1.4, 0.05), Color("fbf6ea"), Vector3(0, 1.55, hz + 1.22), Vector3.ZERO, Vector3.ONE, root)
	_m(Sarawak._prism(3.2, 3.0, 0.9), Color("e8453c"), Vector3(0, 2.85, hz), Vector3.ZERO, Vector3.ONE, root)
	for x in [-1.4, 1.4]:
		var lamp := Sarawak._mesh(root, Sarawak._ball(0.14, 8), Zones._glow_mat(Color("ffe3a0"), 2.5), Vector3(x, 1.85, -1.0))
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# a little rowing boat tied up alongside
	var b := _node(at + Vector3(2.6, 0.1, -length * 0.6), 0.1)
	_m(Sarawak._prism(3.0, 1.0, 0.45), Color("fbf6ea"), Vector3(0, 0.45, 0), Vector3(PI, PI / 2, 0), Vector3.ONE, b)
	_m(Sarawak._box(1.0, 0.06, 2.6), Color("3a88d0"), Vector3(0, 0.46, 0), Vector3.ZERO, Vector3.ONE, b)
	_boats.append({"node": b, "phase": 1.3, "speed": 0.0, "x0": b.position.x, "y0": b.position.y})


func _lighthouse(at: Vector3) -> void:
	var root := _node(at, 0.0)
	_rock(at + Vector3(0, 0, 0), 4.5)
	_rock(at + Vector3(-3.5, 0, 2.5), 2.5)
	for i in 5:
		var tower := _m(Sarawak._cyl(1.35 - (i + 1) * 0.12, 1.35 - i * 0.12, 2.4, 16), Color("e8453c") if i % 2 else Color("fbf6ea"),
			Vector3(0, 2.6 + i * 2.4, 0), Vector3.ZERO, Vector3.ONE, root)
		tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_m(Sarawak._cyl(1.25, 1.25, 0.2, 16), Color("2a2a34"), Vector3(0, 14.0, 0), Vector3.ZERO, Vector3.ONE, root)
	var lamp := Sarawak._mesh(root, Sarawak._cyl(0.65, 0.65, 1.2, 12), Zones._glow_mat(Color("fff1b0"), 3.0), Vector3(0, 14.7, 0))
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_m(Sarawak._cyl(0.05, 0.95, 0.9, 12), Color("e8453c"), Vector3(0, 15.75, 0), Vector3.ZERO, Vector3.ONE, root)
	var light := OmniLight3D.new()
	light.light_color = Color("fff1c1")
	light.omni_range = 14.0
	light.light_energy = 0.0
	root.add_child(light)
	light.position = Vector3(0, 14.7, 0)
	if get_parent().game:
		get_parent().game._glows.append({"light": light, "max": 2.0})


func _rock(at: Vector3, s: float) -> void:
	var r := _m(Sarawak._ball(1.0, 7), Color("8a8478"), at + Vector3(0, s * 0.25, 0), Vector3(randf(), randf() * TAU, randf() * 0.3), Vector3(s, s * 0.6, s * 0.85))
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _volleyball(at: Vector3) -> void:
	var root := _node(at, 0.0)
	for x in [-3.0, 3.0]:
		_m(Sarawak._cyl(0.06, 0.06, 2.6, 6), Color("f4f4f4"), Vector3(x, 1.3, 0), Vector3.ZERO, Vector3.ONE, root)
	var net := _m(Sarawak._box(6.0, 0.8, 0.02), Color(1, 1, 1), Vector3(0, 2.1, 0), Vector3.ZERO, Vector3.ONE, root)
	var nm := StandardMaterial3D.new()
	nm.albedo_color = Color(1, 1, 1, 0.35)
	nm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net.material_override = nm
	_m(Sarawak._box(6.0, 0.06, 0.03), Color("fbf6ea"), Vector3(0, 2.5, 0), Vector3.ZERO, Vector3.ONE, root)
	_m(Sarawak._ball(0.22, 10), Color("ffcf3a"), Vector3(1.5, 0.22, 1.6), Vector3.ZERO, Vector3.ONE, root)


func _sandcastle(at: Vector3) -> void:
	var root := _node(at, 0.3)
	var sandc := Color("e6c98e")
	_m(Sarawak._box(1.8, 0.5, 1.8), sandc, Vector3(0, 0.25, 0), Vector3.ZERO, Vector3.ONE, root)
	for x in [-0.8, 0.8]:
		for z in [-0.8, 0.8]:
			_m(Sarawak._cyl(0.3, 0.36, 0.9, 8), sandc, Vector3(x, 0.45, z), Vector3.ZERO, Vector3.ONE, root)
	_m(Sarawak._cyl(0.4, 0.5, 1.2, 8), sandc, Vector3(0, 1.0, 0), Vector3.ZERO, Vector3.ONE, root)
	_m(Sarawak._cyl(0.01, 0.01, 0.8, 4), Color("8a5a35"), Vector3(0, 1.9, 0), Vector3.ZERO, Vector3.ONE, root)
	_m(Sarawak._box(0.02, 0.2, 0.3), Color("e8453c"), Vector3(0, 2.15, 0.15), Vector3.ZERO, Vector3.ONE, root)
	_m(Sarawak._cyl(0.25, 0.18, 0.35, 8), Color("3a88d0"), Vector3(1.5, 0.18, 0.4), Vector3.ZERO, Vector3.ONE, root)


func _surfboards(at: Vector3) -> void:
	var root := _node(at, 0.0)
	_m(Sarawak._box(3.0, 0.1, 0.12), Color("8a5a35"), Vector3(0, 1.4, 0), Vector3.ZERO, Vector3.ONE, root)
	for i in 4:
		var board := _m(Sarawak._ball(1.0, 10), STRIPES[(i + 2) % STRIPES.size()], Vector3(-1.1 + i * 0.72, 1.15, -0.2),
			Vector3(-0.25, 0, 0), Vector3(0.28, 1.15, 0.06), root)
		board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _starfish(p: Vector3) -> void:
	var root := _node(p, randf() * TAU)
	for k in 5:
		var a := k * TAU / 5.0
		_m(Sarawak._box(0.08, 0.04, 0.26), Color("ff8a4a"), Vector3(sin(a) * 0.12, 0.0, cos(a) * 0.12), Vector3(0, a, 0), Vector3.ONE, root)


func _boat(at: Vector3, sail: Color) -> void:
	var b := _node(at, randf_range(-0.6, 0.6))
	_m(Sarawak._prism(4.4, 1.4, 0.7), Color("fbf6ea"), Vector3(0, 0.62, 0), Vector3(PI, PI / 2, 0), Vector3.ONE, b)
	_m(Sarawak._box(1.3, 0.12, 4.0), Color("8a5a35"), Vector3(0, 0.62, 0), Vector3.ZERO, Vector3.ONE, b)
	_m(Sarawak._box(1.42, 0.14, 4.3), Color("3a88d0"), Vector3(0, 0.5, 0), Vector3.ZERO, Vector3.ONE, b)
	_m(Sarawak._cyl(0.05, 0.06, 4.6, 6), Color("8a5a35"), Vector3(0, 2.9, 0.3), Vector3.ZERO, Vector3.ONE, b)
	# a mainsail behind the mast and a jib in front (flat triangles, seen from both sides)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(0, 0.9, 0.2), Vector3(0, 5.1, 0.25), Vector3(0, 0.9, -2.0), Vector3(0, 0.9, 0.45), Vector3(0, 4.4, 0.35), Vector3(0, 0.9, 2.0)]:
		st.add_vertex(v)
	st.generate_normals()
	var sm := MeshInstance3D.new()
	sm.mesh = st.commit()
	sm.material_override = Sarawak._col(sail, false)
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(sm)
	_boats.append({"node": b, "phase": randf() * TAU, "speed": randf_range(0.25, 0.6), "x0": at.x, "y0": at.y})


func _gull(centre: Vector3) -> void:
	var g := _node(centre, 0.0)
	_m(Sarawak._ball(0.18, 6), Color("fbfbfb"), Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.8, 1.8), g)
	var wings: Array = []
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		g.add_child(pivot)
		_m(Sarawak._box(0.8, 0.03, 0.28), Color("e8ecef"), Vector3(side * 0.42, 0, 0), Vector3.ZERO, Vector3.ONE, pivot)
		_m(Sarawak._box(0.2, 0.035, 0.22), Color("3a3a44"), Vector3(side * 0.78, 0, 0), Vector3.ZERO, Vector3.ONE, pivot)
		wings.append(pivot)
	_gulls.append({"node": g, "centre": centre, "r": randf_range(5, 11), "speed": randf_range(0.18, 0.32) * (1 if randf() < 0.5 else -1),
		"phase": randf() * TAU, "wings": wings})


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	for c in _swaying:
		var cn: Node3D = c.node
		cn.rotation.z = sin(_t * (2.0 + 5.0 * wind) + c.phase) * 0.16 * wind
		cn.rotation.x = sin(_t * (1.7 + 4.0 * wind) + c.phase * 1.7) * 0.1 * wind
	var rock := 1.0 + 2.0 * wind
	for b in _boats:
		var n: Node3D = b.node
		n.position.y = b.y0 + sin(_t * 1.2 + b.phase) * 0.12 * rock
		n.rotation.z = sin(_t * 0.9 + b.phase) * 0.06 * rock
		n.rotation.x = sin(_t * 0.7 + b.phase * 2.0) * 0.03
		if b.speed > 0.0:
			n.position.x = b.x0 + sin(_t * 0.03 * b.speed + b.phase) * 14.0
	for g in _gulls:
		var n: Node3D = g.node
		var a: float = _t * g.speed + g.phase
		n.position = g.centre + Vector3(cos(a) * g.r, sin(_t * 0.7 + g.phase) * 0.6, sin(a) * g.r * 0.6)
		n.rotation.y = -a + (0.0 if g.speed > 0 else PI)
		var flap := sin(_t * 7.0 + g.phase) * 0.45
		g.wings[0].rotation.z = flap
		g.wings[1].rotation.z = -flap
