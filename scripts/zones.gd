class_name Zones
extends Node
## The extra areas bought as expansions after the Garden Terrace:
## - next door on the main grid: the Sidewalk Cafe (open-air, east plot, south) and the East Wing
##   (an indoor annex, east plot, north), both reached along the front path;
## - separate floors, built far off to the side and reached by teleporting stairs/gates: the
##   Rooftop, the Private Dining Rooms, the Basement Wine Bar and the Hawker Court.
## Each separate floor has its own walk grid; route() stitches paths across them. The Floors
## button moves the camera between them.

const STAIRS_MAIN := Vector3(9.9, 0, 2.75)      # inside, by the door (kept clear: reserved spot)
const WALKWAY := Rect2(11.5, 2.95, 29.8, 2.1)   # out of the door and along the front path to the east plots
const CAFE := Rect2(26.7, 5.05, 11.3, 5.5)      # leaves room for the Queue Benches at x 26.4
const EAST_WING := Rect2(26.4, -3.6, 11.2, 5.6)
const EAST_WING_DOOR := Rect2(28.7, 1.9, 1.6, 1.15)
const HAWKER := Rect2(40.5, -2.5, 20.0, 12.5)      # the open-air food court, past the East Wing
const HAWKER_BUILD := Rect2(41.0, 1.0, 19.0, 8.6)   # (the stalls stand along the back)

const FLOORS := {
	"rooftop": {"name": "Rooftop", "rects": [Rect2(194.3, -2.7, 17.4, 12.2)], "entry": Vector3(195.2, 0, 3.0),
		"portal": STAIRS_MAIN, "center": Vector3(203.0, 0, 3.2), "build": Rect2(196.5, -2.4, 15.0, 11.6), "roof": false},
	"private_rooms": {"name": "Private Dining", "rects": [Rect2(300.0, 7.2, 15.2, 1.9), Rect2(302.3, -1.7, 5.4, 8.3),
		Rect2(309.3, -1.7, 5.4, 8.3), Rect2(304.2, 6.4, 1.6, 1.0), Rect2(311.2, 6.4, 1.6, 1.0)],
		"entry": Vector3(300.7, 0, 8.1), "portal": STAIRS_MAIN, "center": Vector3(308.0, 0, 3.6), "roof": true},
	"basement": {"name": "Wine Bar", "rects": [Rect2(403.8, -1.8, 14.4, 10.3)], "entry": Vector3(404.6, 0, 7.6),
		"portal": STAIRS_MAIN, "center": Vector3(411.0, 0, 3.4), "roof": true},
}
const LOUNGE_SPOTS := [Vector3(408.2, 0, 0.3), Vector3(409.6, 0, 0.3), Vector3(411.0, 0, 0.3), Vector3(412.4, 0, 0.3),
	Vector3(413.8, 0, 0.3), Vector3(406.5, 0, 4.2), Vector3(407.5, 0, 5.0), Vector3(415.5, 0, 4.6)]

var game
var grids := {}           # floor id -> NavGrid
var _nodes := {}          # zone id -> built nodes
var current := "main"     # floor the camera is on
var lounge_used := {}     # basement spot index -> guest


func setup(g) -> void:
	game = g
	for id in FLOORS:
		var r: Rect2 = FLOORS[id].rects[0]
		for q in FLOORS[id].rects:
			r = r.merge(q)
		var grid := NavGrid.new(Vector2(r.position.x - 1.0, r.position.y - 1.0),
			Vector2i(int(ceil((r.size.x + 2.0) / NavGrid.CELL)), int(ceil((r.size.y + 2.0) / NavGrid.CELL))))
		grid.only_rects = true
		grids[id] = grid


func owned(id: String) -> bool:
	return id in game.expansions


func any_floor() -> bool:
	return FLOORS.keys().any(func(id): return owned(id))


# ------------------------------------------------------------------ walking
## Which floor a point is on ("main" for the restaurant, its front and the east plot).
func zone_of(p: Vector3) -> String:
	if p.x < 150.0:
		return "main"
	for id in FLOORS:
		var c: Vector3 = FLOORS[id].center
		if absf(p.x - c.x) < 40.0:
			return id
	return "main"


func grid_for(p: Vector3) -> NavGrid:
	var z := zone_of(p)
	return game.nav if z == "main" else grids[z]


## Walking route, across floors if needed: to the stairs (or gate), a jump to the other floor,
## and on from its entrance. (Actor.tick_move jumps over the long gap.)
func route(from: Vector3, to: Vector3) -> Array:
	var za := zone_of(from)
	var zb := zone_of(to)
	if za == zb:
		return grid_for(from).path(from, to)
	var pts: Array = []
	var cur := from
	if za != "main":
		pts.append_array(grids[za].path(cur, FLOORS[za].entry))
		cur = FLOORS[za].portal
		pts.append(cur)
	if zb != "main":
		pts.append_array(game.nav.path(cur, FLOORS[zb].portal))
		pts.append(FLOORS[zb].entry)
		pts.append_array(grids[zb].path(FLOORS[zb].entry, to))
	else:
		pts.append_array(game.nav.path(cur, to))
	return pts


func roofed(p: Vector3) -> bool:
	if owned("east_wing") and EAST_WING.grow(0.4).has_point(Vector2(p.x, p.z)):
		return true
	var z := zone_of(p)
	return z != "main" and bool(FLOORS[z].roof)


## Walkable areas on the main grid besides the room and terrace.
func main_rects() -> Array:
	var out: Array = []
	if owned("sidewalk_cafe") or owned("east_wing") or owned("hawker"):
		out.append(WALKWAY)
		out.append(Rect2(11.4, 2.9, 1.2, 2.2))   # the door
	if owned("sidewalk_cafe"):
		out.append(CAFE)
	if owned("east_wing"):
		out.append(EAST_WING)
		out.append(EAST_WING_DOOR)
	if owned("hawker"):
		out.append(HAWKER)
	return out


func rebuild_navs(furniture: Array) -> void:
	game.nav.rects = main_rects()
	game.nav.rebuild(game.min_x, game.terrace_owned(), furniture)
	for id in grids:
		grids[id].rects = FLOORS[id].rects if owned(id) else []
		grids[id].rebuild(0.0, false, furniture)


# ------------------------------------------------------------------ building
## Where furniture can go outside the main room: the cafe, the East Wing, the rooftop and the
## hawker court (when owned).
func build_rects() -> Array:
	var out: Array = []
	if owned("sidewalk_cafe"):
		out.append(CAFE.grow(-0.25))
	if owned("east_wing"):
		out.append(EAST_WING.grow(-0.3))
	if owned("hawker"):
		out.append(HAWKER_BUILD)
	for id in FLOORS:
		if owned(id) and FLOORS[id].has("build"):
			out.append(FLOORS[id].build)
	return out


## Can furniture go in this rectangle (outside the main room)?
func build_ok(r: Rect2) -> bool:
	return build_rects().any(func(q): return q.encloses(r))


## Furniture in the private rooms is part of the rooms (can't be moved or sold).
func is_fixed(p: Vector3) -> bool:
	return zone_of(p) == "private_rooms"


## Where a layout check starts walking from, for furniture at p.
func reach_start(p: Vector3) -> Vector3:
	var z := zone_of(p)
	return game.ENTRY if z == "main" else FLOORS[z].entry


# ------------------------------------------------------------------ the floors button
func floor_ids() -> Array:
	var out: Array = ["main"]
	for id in FLOORS:
		if owned(id):
			out.append(id)
	return out


func floor_name(id: String) -> String:
	return tr("Restaurant") if id == "main" else tr(FLOORS[id].name)


func next_floor() -> void:
	var ids := floor_ids()
	show_floor(ids[(ids.find(current) + 1) % ids.size()])


func show_floor(id: String) -> void:
	current = id
	var cam = game.camera
	if id == "main":
		game._rebuild_camera_home()
	else:
		var c: Vector3 = FLOORS[id].center
		cam.home_focus = Vector3(c.x, 0, c.z)
		cam._target_focus = cam.home_focus
		cam._target_zoom = 0.8
	game.show_toast(floor_name(id), 1.2)


# ------------------------------------------------------------------ the buildings
func build_all() -> void:
	for id in ["sidewalk_cafe", "east_wing", "rooftop", "private_rooms", "basement", "hawker"]:
		if owned(id):
			build(id)


func build(id: String) -> void:
	for n in _nodes.get(id, []):
		if is_instance_valid(n):
			n.queue_free()
	var root := Node3D.new()
	game.add_child(root)
	_nodes[id] = [root]
	match id:
		"sidewalk_cafe":
			game.style_floor(root, CAFE)   # the dining floor carried outside
			_slab(root, Vector3(CAFE.get_center().x, -0.06, CAFE.end.y + 0.15), Vector3(CAFE.size.x, 0.08, 0.3), Color("8f8577"))   # kerb
			_fence_line(root, Vector3(CAFE.position.x, 0, CAFE.end.y), Vector3(CAFE.end.x, 0, CAFE.end.y))
			_fence_line(root, Vector3(CAFE.end.x, 0, CAFE.position.y), Vector3(CAFE.end.x, 0, CAFE.end.y))
			_sign(root, tr("Sidewalk Cafe"), Vector3(CAFE.position.x + 0.4, 2.2, CAFE.end.y - 0.3), Color("fff1c9"))
			_hide_props(CAFE.grow(1.0))
		"east_wing":
			var r := EAST_WING
			# built like the dining room: its floor and wall styles, tall walls behind and a low
			# wall along the front (with the door) so you can see in
			game.style_floor(root, r)
			game.style_wall(root, Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y))
			game.style_wall(root, Vector3(r.position.x, 0, r.end.y), Vector3(r.position.x, 0, r.position.y), 1.0, ["wall_window_open"])
			game.style_wall(root, Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), 1.0, ["", "wall_window_open"])
			game.style_wall(root, Vector3(r.position.x, 0, r.end.y), Vector3(EAST_WING_DOOR.position.x, 0, r.end.y), 0.3)
			game.style_wall(root, Vector3(EAST_WING_DOOR.end.x, 0, r.end.y), Vector3(r.end.x, 0, r.end.y), 0.3)
			_pillars(root, [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y)])
			for lx in [r.position.x + 2.8, r.end.x - 2.8]:
				_lamp(root, Vector3(lx, 3.4, r.get_center().y))
			_sign(root, tr("East Wing"), Vector3(EAST_WING_DOOR.get_center().x, 2.6, r.end.y + 0.2), Color("fff1c9"))
			_hide_props(r.grow(1.0))
		"rooftop":
			_floor_backdrop(root, FLOORS.rooftop, Color("9c8b78"), true)
			for r in FLOORS.rooftop.rects:
				_parapet(root, r)
			_stairs_hut(root, FLOORS.rooftop.entry)
			var lights := Node3D.new()
			root.add_child(lights)
			var r0: Rect2 = FLOORS.rooftop.rects[0]
			for i in 6:
				var x := r0.position.x + 1.5 + i * 3.0
				_bulb_string(root, Vector3(x, 2.8, r0.position.y + 0.3), Vector3(x, 2.8, r0.end.y - 0.3))
		"private_rooms":
			_floor_backdrop(root, FLOORS.private_rooms, Color("7a2e2e"), false)
			game.style_floor(root, _merged(FLOORS.private_rooms.rects))
			var A: Rect2 = FLOORS.private_rooms.rects[1]
			var B: Rect2 = FLOORS.private_rooms.rects[2]
			for r in [A, B]:
				game.style_wall(root, Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), 0.65)
				game.style_wall(root, Vector3(r.position.x, 0, r.end.y), Vector3(r.position.x, 0, r.position.y), 0.65, ["wall_window_open"])
				game.style_wall(root, Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), 0.65, ["", "wall_window_open"])
				var door_x: float = r.position.x + 1.9
				game.style_wall(root, Vector3(r.position.x, 0, r.end.y + 0.15), Vector3(door_x, 0, r.end.y + 0.15), 0.4)
				game.style_wall(root, Vector3(door_x + 1.6, 0, r.end.y + 0.15), Vector3(r.end.x, 0, r.end.y + 0.15), 0.4)
				var chand: Node3D = Art.model("oldstyle_chandelier")
				root.add_child(chand)
				chand.position = Vector3(r.get_center().x, 2.6, r.get_center().y)
				chand.scale = Vector3.ONE * 0.7
			_stairs_hut(root, FLOORS.private_rooms.entry)
			_sign(root, tr("Private Dining"), Vector3(307.5, 2.4, 9.4), Color("ffe6a8"))
		"basement":
			_floor_backdrop(root, FLOORS.basement, Color("5a4a3c"), false)
			var r: Rect2 = FLOORS.basement.rects[0]
			game.style_floor(root, r)
			game.style_wall(root, Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), 0.7)
			game.style_wall(root, Vector3(r.position.x, 0, r.end.y), Vector3(r.position.x, 0, r.position.y), 0.7)
			game.style_wall(root, Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), 0.7)
			_pillars(root, [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y)], 0.7)
			var bar: Node3D = Art.model("shared_bar_counter")
			root.add_child(bar)
			bar.position = Vector3(411.0, 0, -0.9)
			for i in 4:
				var barrel: Node3D = Art.model("italian_wine_barrel")
				root.add_child(barrel)
				barrel.position = Vector3(417.0, 0, 0.0 + i * 1.8)
			var rack: Node3D = Art.model("italian_wine_rack")
			root.add_child(rack)
			rack.position = Vector3(405.0, 0, -1.2)
			for p in [Vector3(406.5, 0, 3.0), Vector3(415.5, 0, 3.4)]:
				var chair: Node3D = Art.model("oldstyle_velvet_armchair")
				root.add_child(chair)
				chair.position = p
			for p in [Vector3(407.0, 2.4, 2.0), Vector3(411.0, 2.4, 2.0), Vector3(415.0, 2.4, 2.0)]:
				var l := OmniLight3D.new()
				l.light_color = Color("ffb36b")
				l.light_energy = 1.4
				l.omni_range = 5.5
				root.add_child(l)
				l.position = p
			_stairs_hut(root, FLOORS.basement.entry)
			_sign(root, tr("Wine Bar"), Vector3(411.0, 2.6, -1.5), Color("ffd9a0"))
		"hawker":
			var r := HAWKER
			var tiles := _slab(root, Vector3(r.get_center().x, 0.0, r.get_center().y), Vector3(r.size.x, 0.06, r.size.y), Color("bfae92"))
			tiles.material_override = _hawker_tiles()
			_fence_line(root, Vector3(r.position.x, 0, r.end.y), Vector3(r.end.x, 0, r.end.y))
			_fence_line(root, Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y))
			_fence_line(root, Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y))
			_fence_line(root, Vector3(r.position.x, 0, r.position.y), Vector3(r.position.x, 0, WALKWAY.position.y - 0.1))
			_fence_line(root, Vector3(r.position.x, 0, WALKWAY.end.y + 0.1), Vector3(r.position.x, 0, r.end.y))
			var names := ["Laksa", "Satay", "Kolo Mee"]
			var cols := [Color("d9433a"), Color("2f8f5b"), Color("e0a028")]
			for i in 3:
				_stall(root, Vector3(r.position.x + 4.5 + i * 5.5, 0, r.position.y + 1.2), tr(names[i]), cols[i])
			for i in 5:
				var x := r.position.x + 2.0 + i * 4.0
				_bulb_string(root, Vector3(x, 3.0, r.position.y + 0.5), Vector3(x, 3.0, r.end.y - 0.5))
			_sign(root, tr("Hawker Court"), Vector3(r.position.x + 0.3, 2.6, WALKWAY.get_center().y), Color("fff1c9"))
			_hide_props(r.grow(1.5))
	_update_stairs()


## The stairs by the door appear once there is somewhere to go.
var _stairs: Node3D


func _update_stairs() -> void:
	if not any_floor() or is_instance_valid(_stairs):
		return
	_stairs = Node3D.new()
	game.add_child(_stairs)
	_stairs.position = Vector3(9.6, 0, 2.45)
	var wood := Color("6b4428")
	for i in 5:
		_stairs.add_child(Outfits._part(Outfits._box(1.1, 0.18, 0.3), wood.lightened(0.05 * i), Vector3(0, 0.09 + 0.18 * i, -0.15 - 0.0 * i)))
	_sign(_stairs, tr("Stairs"), Vector3(0, 2.2, 0), Color("fff1c9"))


# ------------------------------------------------------------------ little builders
func _slab(root: Node3D, c: Vector3, size: Vector3, col: Color) -> MeshInstance3D:
	var m := Outfits._part(Outfits._box(size.x, size.y, size.z), col, c + Vector3(0, size.y * 0.5 - 0.02, 0))
	root.add_child(m)
	return m


func _wall(root: Node3D, a: Vector3, b: Vector3, col: Color) -> void:
	var d := b - a
	var len := maxf(absf(d.x), absf(d.z))
	if len < 0.05:
		return
	var size := Vector3(len + 0.2, 2.2, 0.2) if absf(d.x) > absf(d.z) else Vector3(0.2, 2.2, len + 0.2)
	root.add_child(Outfits._part(Outfits._box(size.x, size.y, size.z), col, (a + b) * 0.5 + Vector3(0, 1.1, 0)))


func _parapet(root: Node3D, r: Rect2) -> void:
	var col := Color("c9b9a3")
	for seg in [[Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y)],
			[Vector3(r.position.x, 0, r.end.y), Vector3(r.end.x, 0, r.end.y)],
			[Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y)],
			[Vector3(r.position.x, 0, r.position.y), Vector3(r.position.x, 0, r.end.y)]]:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var d := b - a
		var len := maxf(absf(d.x), absf(d.z))
		var size := Vector3(len + 0.3, 0.9, 0.3) if absf(d.x) > absf(d.z) else Vector3(0.3, 0.9, len + 0.3)
		root.add_child(Outfits._part(Outfits._box(size.x, size.y, size.z), col, (a + b) * 0.5 + Vector3(0, 0.45, 0)))


## The floor, plus what's around it: the street far below for open-air floors, darkness for
## indoor ones.
## Hawker-centre floor: big terracotta and cream tiles with grout lines (world-space, 1 m).
func _hawker_tiles() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	vec2 c = floor(p);
	float chk = mod(c.x + c.y, 2.0);
	vec3 col = mix(vec3(0.72, 0.42, 0.30), vec3(0.86, 0.80, 0.68), chk);
	float n = fract(sin(dot(c, vec2(12.99, 78.23))) * 43758.5);
	col *= 0.93 + 0.1 * n;
	vec2 f = fract(p);
	float g = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	col = mix(vec3(0.55, 0.52, 0.48), col, smoothstep(0.015, 0.03, g));
	ALBEDO = col;
	ROUGHNESS = 0.8;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


func _merged(rects: Array) -> Rect2:
	var r: Rect2 = rects[0]
	for q in rects:
		r = r.merge(q)
	return r


func _pillars(root: Node3D, at: Array, h := 1.0) -> void:
	for p in at:
		var pil: Node3D = game.make_model("pillar_B")
		root.add_child(pil)
		pil.position = p
		pil.scale = Vector3(0.9, 0.9 * h, 0.9)


func _lamp(root: Node3D, at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color("ffe2b8")
	l.light_energy = 0.8
	l.omni_range = 7.0
	root.add_child(l)
	l.position = at


func _floor_backdrop(root: Node3D, f: Dictionary, col: Color, open_air: bool) -> void:
	var r := _merged(f.rects)
	# indoors the rooms get the restaurant's own floor on top; this is just the edge around it
	_slab(root, Vector3(r.get_center().x, 0.0 if open_air else -0.32, r.get_center().y), Vector3(r.size.x + 0.6, 0.1, r.size.y + 0.6), col)
	var c := r.get_center()
	if open_air:
		# up on the roof: the street far below, and the neighbouring buildings around (whole
		# buildings standing on the street, so nothing floats)
		root.add_child(Outfits._part(Outfits._box(160, 0.1, 120), Color("6b7378"), Vector3(c.x, -14.0, c.y)))
		root.add_child(Outfits._part(Outfits._box(160, 0.12, 7.0), Color("3d4246"), Vector3(c.x, -13.9, r.end.y + 9.0)))   # road
		# the building you're standing on
		root.add_child(Outfits._part(Outfits._box(r.size.x + 0.4, 13.9, r.size.y + 0.4), Color("d6c4ad"), Vector3(c.x, -7.0, c.y)))
		var rng := RandomNumberGenerator.new()
		rng.seed = int(r.position.x)
		var spots := [Vector2(-22, -14), Vector2(-4, -17), Vector2(14, -16), Vector2(28, -6), Vector2(-28, -2), Vector2(26, 8),
			Vector2(-24, 10), Vector2(-12, 24), Vector2(6, 25), Vector2(22, 24)]
		for sp in spots:
			var w := rng.randf_range(7, 11)
			var d := rng.randf_range(7, 11)
			var top := rng.randf_range(-6.0, -1.0) if sp.y < 0 else rng.randf_range(-11.0, -6.0)   # lower in front, so they don't hide the roof
			var bcol := Color(0.62, 0.55, 0.5).lerp(Color("8a6f5a"), rng.randf())
			root.add_child(Outfits._part(Outfits._box(w, top + 14.0, d), bcol, Vector3(c.x + sp.x, -14.0 + (top + 14.0) * 0.5, c.y + sp.y)))
			root.add_child(Outfits._part(Outfits._box(w + 0.3, 0.3, d + 0.3), bcol.darkened(0.25), Vector3(c.x + sp.x, top, c.y + sp.y)))
	else:
		root.add_child(Outfits._part(Outfits._box(r.size.x + 10.0, 0.1, r.size.y + 10.0), Color("1b1714"), Vector3(c.x, -0.5, c.y)))
		var b := Outfits._part(Outfits._box(r.size.x + 3.0, 0.2, 0.6), Color("2a2420"), Vector3(c.x, 2.2, r.position.y - 0.4))
		root.add_child(b)


func _stairs_hut(root: Node3D, at: Vector3) -> void:
	var hut := Node3D.new()
	root.add_child(hut)
	hut.position = at + Vector3(-0.9, 0, 0)
	hut.add_child(Outfits._part(Outfits._box(1.0, 2.4, 1.6), Color("8a7766"), Vector3(0, 1.2, 0)))
	hut.add_child(Outfits._part(Outfits._box(0.05, 1.9, 0.9), Color("4a3226"), Vector3(0.52, 0.95, 0)))


func _fence_line(root: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var n := int(maxf(absf(d.x), absf(d.z)) / 2.0)
	for i in n:
		var f: Node3D = Art.model("shared_terrace_fence")
		root.add_child(f)
		f.position = a + d * ((i + 0.5) / n)
		f.rotation.y = 0.0 if absf(d.x) > absf(d.z) else PI / 2


func _bulb_string(root: Node3D, a: Vector3, b: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffe3a3")
	mat.emission_enabled = true
	mat.emission = Color("ffc860")
	mat.emission_energy_multiplier = 2.0
	var n := int(a.distance_to(b) / 0.9)
	for i in n + 1:
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		sm.material = mat
		bulb.mesh = sm
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bulb)
		bulb.position = a.lerp(b, float(i) / maxf(n, 1)) - Vector3(0, sin(PI * float(i) / maxf(n, 1)) * 0.25, 0)


func _stall(root: Node3D, at: Vector3, title: String, col: Color) -> void:
	var s := Node3D.new()
	root.add_child(s)
	s.position = at
	s.add_child(Outfits._part(Outfits._box(3.6, 1.0, 1.2), Color("8a5a35"), Vector3(0, 0.5, 0)))
	s.add_child(Outfits._part(Outfits._box(3.8, 0.08, 1.6), col, Vector3(0, 2.4, 0.15), Vector3(0.2, 0, 0)))
	for x in [-1.75, 1.75]:
		s.add_child(Outfits._part(Outfits._box(0.08, 2.4, 0.08), Color("4a3226"), Vector3(x, 1.2, 0.5)))
	_sign(s, title, Vector3(0, 2.75, 0.3), Color("fff6d8"))


func _sign(root: Node3D, text: String, at: Vector3, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 52
	l.pixel_size = 0.0065
	l.modulate = col
	l.outline_size = 10
	l.outline_modulate = Color(0.15, 0.08, 0.03)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(l)
	l.position = at


## Hides neighbourhood props (parked car, crates, bins) where a new area goes.
func _hide_props(r: Rect2) -> void:
	if game.neighborhood == null:
		return
	for n in game.neighborhood.get_children():
		if n is Node3D and r.has_point(Vector2(n.position.x, n.position.z)):
			n.visible = false
