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
		"entry": Vector3(300.7, 0, 8.1), "portal": STAIRS_MAIN, "center": Vector3(308.0, 0, 3.6), "roof": true,
		"builds": [Rect2(302.65, -1.35, 4.7, 7.6), Rect2(309.65, -1.35, 4.7, 7.6)]},
	# the Seaside Cafe's Pier Restaurant: a deck out over the sea, reached along the pier
	"pier": {"name": "Pier Restaurant", "rects": [Rect2(592.0, -3.0, 18.0, 10.6), Rect2(599.8, 7.6, 2.4, 4.4)], "entry": Vector3(601.0, 0, 11.4),
		"portal": STAIRS_MAIN, "center": Vector3(601.0, 0, 3.2), "build": Rect2(592.5, -2.6, 17.0, 9.8), "roof": false},
	"basement": {"name": "Wine Bar", "rects": [Rect2(403.8, -1.8, 14.4, 10.3)], "entry": Vector3(404.6, 0, 7.6),
		"portal": STAIRS_MAIN, "center": Vector3(411.0, 0, 3.4), "roof": true},
}
## Wine Bar seats for a nightcap: bar stools along the counter, and armchairs in two lounges.
## pos = the seat, face = the way the guest looks, h = seat height, stand = where they walk to,
## glass = where their wine goes.
static func _lounge_spots() -> Array:
	var out := []
	for x in [408.6, 409.6, 410.6, 411.4, 412.4, 413.4]:
		out.append({"pos": Vector3(x, 0, 0.6), "face": PI, "h": 0.8, "stand": Vector3(x, 0, 1.2), "glass": Vector3(x, 1.1, -0.15)})
	for cx in [407.0, 415.0]:
		for a in [[Vector3(-1.3, 0, 0), PI / 2], [Vector3(1.3, 0, 0), -PI / 2], [Vector3(0, 0, -1.3), 0.0]]:
			var p: Vector3 = Vector3(cx, 0, 4.6) + a[0]
			var f := Vector3(sin(a[1]), 0, cos(a[1]))
			out.append({"pos": p, "face": a[1], "h": 0.55, "stand": p + f * 0.7, "glass": Vector3(cx, 0.45, 4.6) - f * 0.25, "chair": true})
	return out
static var LOUNGE_SPOTS := _lounge_spots()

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
		if owned(id) and FLOORS[id].has("builds"):
			out.append_array(FLOORS[id].builds)
	return out


## Can furniture go in this rectangle (outside the main room)?
func build_ok(r: Rect2) -> bool:
	return build_rects().any(func(q): return q.encloses(r))


## Nothing is fixed any more: the private rooms can be furnished in Build like anywhere else.
func is_fixed(_p: Vector3) -> bool:
	return false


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
	if id == "main":
		return tr("Restaurant")
	return game.exp_name(id) if game.seaside() else tr(FLOORS[id].name)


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
	for id in ["sidewalk_cafe", "east_wing", "rooftop", "private_rooms", "basement", "hawker", "pier"]:
		if owned(id):
			build(id)


func build(id: String) -> void:
	for n in _nodes.get(id, []):
		if is_instance_valid(n):
			n.queue_free()
	var root := Node3D.new()
	game.add_child(root)
	_nodes[id] = [root]
	game.style_area = id
	match id:
		"sidewalk_cafe":
			if game.seaside():
				SeaAreas.beach_deck(self, root, CAFE)   # the Seaside Cafe's Beach Deck
			else:
				_cafe(root)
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
			_sign(root, game.exp_name("east_wing"), Vector3(EAST_WING_DOOR.get_center().x, 2.6, r.end.y + 0.2), Color("fff1c9"))
			if game.seaside():
				SeaAreas.boathouse(self, root, r)   # oars, lifebuoys, a ship's wheel...
			_hide_props(r.grow(1.0))
		"rooftop":
			_floor_backdrop(root, FLOORS.rooftop, Color("9c8b78"), "sky")
			for r in FLOORS.rooftop.rects:
				game.style_floor(root, r)
				_parapet(root, r)
				_sky_lounge(root, r)
			_stairs_hut(root, FLOORS.rooftop.entry)
			var lights := Node3D.new()
			root.add_child(lights)
			var r0: Rect2 = FLOORS.rooftop.rects[0]
			for i in 6:
				var x := r0.position.x + 1.5 + i * 3.0
				_bulb_string(root, Vector3(x, 2.8, r0.position.y + 0.3), Vector3(x, 2.8, r0.end.y - 0.3))
		"private_rooms":
			_floor_backdrop(root, FLOORS.private_rooms, Color("7a2e2e"), "penthouse")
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
				for lz in [r.position.y + 2.2, r.end.y - 2.2]:   # warm, bright rooms
					_lamp(root, Vector3(r.get_center().x, 2.3, lz), 1.8, 7.5)
				for sx in [r.position.x + 0.35, r.end.x - 0.35]:   # wall sconces
					root.add_child(Outfits._part(SphereMesh.new(), Color("ffe2a8"), Vector3(sx, 1.9, r.get_center().y), Vector3.ZERO, Vector3.ONE * 0.18))
			_lamp(root, Vector3(304.0, 2.3, 8.2), 1.2, 6.0)   # the corridor
			_lamp(root, Vector3(311.5, 2.3, 8.2), 1.2, 6.0)
			_stairs_hut(root, FLOORS.private_rooms.entry)
			_sign(root, game.exp_name("private_rooms") if game.seaside() else tr("Private Dining"), Vector3(307.5, 2.4, 9.4), Color("ffe6a8"))
		"basement":
			_floor_backdrop(root, FLOORS.basement, Color("5a4a3c"), "cellar")
			var r: Rect2 = FLOORS.basement.rects[0]
			game.style_floor(root, r)
			game.style_wall(root, Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), 0.7)
			game.style_wall(root, Vector3(r.position.x, 0, r.end.y), Vector3(r.position.x, 0, r.position.y), 0.7)
			game.style_wall(root, Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), 0.7)
			_pillars(root, [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y)], 0.7)
			_wine_bar(root)
			_stairs_hut(root, FLOORS.basement.entry)
			_sign(root, game.exp_name("basement") if game.seaside() else tr("Wine Bar"), Vector3(411.0, 2.55, -1.3), Color("ffd9a0"))
		"pier":
			SeaAreas.pier(self, root, FLOORS.pier)
		"hawker":
			var r := HAWKER
			var tiles := _slab(root, Vector3(r.get_center().x, 0.0, r.get_center().y), Vector3(r.size.x, 0.06, r.size.y), Color("bfae92"))
			# (the Seaside Cafe's Boardwalk Food Hall stands on sun-bleached boards)
			tiles.material_override = FoodHall.tex("planks.png", Vector3(r.size.x / 2.5, r.size.y / 2.5, 1), false, Color(1.0, 0.93, 0.82)) \
				if game.seaside() else _hawker_tiles()
			_fence_line(root, Vector3(r.position.x, 0, r.end.y), Vector3(r.end.x, 0, r.end.y))
			_fence_line(root, Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y))
			_fence_line(root, Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y))
			_fence_line(root, Vector3(r.position.x, 0, r.position.y), Vector3(r.position.x, 0, WALKWAY.position.y - 0.1))
			_fence_line(root, Vector3(r.position.x, 0, WALKWAY.end.y + 0.1), Vector3(r.position.x, 0, r.end.y))
			var names := ["Laksa", "Satay", "Kolo Mee"]
			var dishes := ["sarawak_laksa", "satay", "kolo_mee"]
			var cols := [Color("c8321f"), Color("2f8a4a"), Color("e09a1c")]
			if game.seaside():
				FoodHall.build(game, root, r)   # six themed stalls (same strip along the back)
			else:
				for i in 3:
					_stall(root, Vector3(r.position.x + 4.5 + i * 5.5, 0, r.position.y + 1.3), tr(names[i]), cols[i], dishes[i])
			for i in 5:
				var x := r.position.x + 2.0 + i * 4.0
				if not game.seaside():   # (the food hall's stalls light it themselves)
					_bulb_string(root, Vector3(x, 3.0, r.position.y + 0.5), Vector3(x, 3.0, r.end.y - 0.5))
			_sign(root, game.exp_name("hawker"), Vector3(r.position.x + 0.3, 2.6, WALKWAY.get_center().y), Color("fff1c9"))
			_hide_props(r.grow(1.5))
	game.style_area = "main"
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
	# a low wall of the rooftop's wall style (Build > Walls & Floors > Rooftop)
	var a := Vector3(r.position.x, 0, r.position.y)
	var b := Vector3(r.end.x, 0, r.position.y)
	var c := Vector3(r.end.x, 0, r.end.y)
	var d := Vector3(r.position.x, 0, r.end.y)
	for seg in [[a, b], [b, c], [c, d], [d, a]]:
		game.style_wall(root, seg[0], seg[1], 0.25)
	_pillars(root, [a, b, c, d], 0.3)


## The floor, plus what's around it: the street far below for open-air floors, darkness for
## indoor ones.
## The Wine Bar: a counter with stools and a bartender, a back-bar of bottles, wine racks and
## barrels, two armchair lounges on rugs, a grand piano and warm low lights.
func _wine_bar(root: Node3D) -> void:
	for x in [409.0, 411.0, 413.0]:
		_model(root, "shared_bar_counter", Vector3(x, 0, -0.4), 0.0)
	# back-bar shelves full of bottles
	var wood := Color("4a2c1c")
	root.add_child(Outfits._part(Outfits._box(6.2, 2.0, 0.35), wood, Vector3(411.0, 1.0, -1.42)))
	var bottle_cols := [Color("5a1020"), Color("2f4a22"), Color("7a1830"), Color("c9a85a"), Color("3a2a50")]
	for row in 3:
		root.add_child(Outfits._part(Outfits._box(6.0, 0.05, 0.3), wood.lightened(0.15), Vector3(411.0, 0.85 + row * 0.42, -1.3)))
		for k in 16:
			var b := Outfits._part(CylinderMesh.new(), bottle_cols[(k * 3 + row) % bottle_cols.size()], Vector3(408.2 + k * 0.37, 1.0 + row * 0.42, -1.3))
			(b.mesh as CylinderMesh).top_radius = 0.05
			(b.mesh as CylinderMesh).bottom_radius = 0.06
			(b.mesh as CylinderMesh).height = 0.28
			root.add_child(b)
	for x in [405.4, 416.6]:
		_model(root, "italian_wine_rack", Vector3(x, 0, -1.3), 0.0)
	for z in [0.6, 1.8]:
		_model(root, "italian_wine_barrel", Vector3(417.4, 0, z), 0.0)
		_model(root, "italian_wine_barrel", Vector3(404.6, 0, z), 0.0)
	_model(root, "italian_wine_barrel", Vector3(417.4, 0, 7.6), 0.0)
	for s in LOUNGE_SPOTS:
		if s.has("chair"):
			_model(root, "oldstyle_velvet_armchair", s.pos, s.face)
		else:
			_model(root, "shared_bar_stool", s.pos, 0.0)
	for cx in [407.0, 415.0]:
		var rug := _model(root, "oldstyle_persian_rug", Vector3(cx, 0.01, 4.9), 0.0)
		rug.scale = Vector3(1.05, 1.0, 1.0)
		root.add_child(Outfits._part(Outfits._box(0.9, 0.45, 0.9), wood, Vector3(cx, 0.225, 4.6)))     # low table
		root.add_child(Outfits._part(Outfits._box(0.08, 0.14, 0.08), Color("fff1c9"), Vector3(cx + 0.25, 0.52, 4.45)))   # candle
		var c := OmniLight3D.new()
		c.light_color = Color("ffb35c")
		c.light_energy = 0.9
		c.omni_range = 3.2
		root.add_child(c)
		c.position = Vector3(cx, 1.0, 4.6)
	_model(root, "oldstyle_grand_piano", Vector3(411.0, 0, 6.3), PI)
	# warm pendant lights over the bar and the lounges
	for p in [Vector3(409.0, 2.3, 0.2), Vector3(413.0, 2.3, 0.2), Vector3(407.0, 2.4, 4.6), Vector3(415.0, 2.4, 4.6), Vector3(411.0, 2.4, 5.0)]:
		root.add_child(Outfits._part(SphereMesh.new(), Color("ffcf8a"), p, Vector3.ZERO, Vector3.ONE * 0.28))
		root.add_child(Outfits._part(Outfits._box(0.02, 0.6, 0.02), Color("222222"), p + Vector3(0, 0.4, 0)))
		var l := OmniLight3D.new()
		l.light_color = Color("ffb36b")
		l.light_energy = 1.2
		l.omni_range = 5.0
		root.add_child(l)
		l.position = p + Vector3(0, -0.3, 0)
	if game.extras:
		game.extras._person("wine_bartender", "waitstaff", Vector3(411.0, 0, -1.0), 0.0)


func _model(root: Node3D, id: String, at: Vector3, yaw: float) -> Node3D:
	var m: Node3D = Art.model(id)
	root.add_child(m)
	m.position = at
	m.rotation.y = yaw
	return m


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
		game._style_wall_meshes(pil)


func _lamp(root: Node3D, at: Vector3, energy := 0.8, reach := 7.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color("ffe2b8")
	l.light_energy = energy
	l.omni_range = reach
	root.add_child(l)
	l.position = at


func _floor_backdrop(root: Node3D, f: Dictionary, col: Color, kind: String) -> void:
	var open_air := kind == "sky"
	var r := _merged(f.rects)
	# indoors the rooms get the restaurant's own floor on top; this is just the edge around it
	var edge := _slab(root, Vector3(r.get_center().x, -0.32, r.get_center().y), Vector3(r.size.x + 0.6, 0.1, r.size.y + 0.6), col)
	edge.material_override = game.area_mat(game.style_area, "floors")   # the edge matches the area's floor
	var c := r.get_center()
	if kind in ["sky", "penthouse"] and game.seaside():
		SeaAreas.bay_view(self, root, r, -0.05 if open_air else -0.4)   # over the bay, not the city
		if kind == "penthouse":
			_glass_walls(root, r.grow(0.3), 2.7)
	elif kind in ["sky", "penthouse"]:
		_sky_city(root, r, f.name, -0.05 if open_air else -0.4)
		if kind == "penthouse":
			_glass_walls(root, r.grow(0.3), 2.7)
	elif kind == "cellar":
		_cellar_cutaway(root, r)
	else:
		root.add_child(Outfits._part(Outfits._box(r.size.x + 10.0, 0.1, r.size.y + 10.0), Color("1b1714"), Vector3(c.x, -0.5, c.y)))
		var b := Outfits._part(Outfits._box(r.size.x + 3.0, 0.2, 0.6), Color("2a2420"), Vector3(c.x, 2.2, r.position.y - 0.4))
		root.add_child(b)


# ------------------------------------------------------------------ the sky lounge
const _CLOUD_SEA := """shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// a slow sea of clouds far below the rooftop
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz * 0.045 + vec2(TIME * 0.012, TIME * 0.004);
	float v = n(p) * 0.5 + n(p * 2.1 + 3.7) * 0.25 + n(p * 4.3 - 1.3) * 0.125;
	float a = smoothstep(0.32, 0.7, v);
	ALBEDO = mix(vec3(0.82, 0.86, 0.93), vec3(1.0), smoothstep(0.5, 0.85, v));
	ROUGHNESS = 1.0;
	ALPHA = a * 0.92;
}
"""
const _TOWER := """shader_type spatial;
// glass-and-concrete towers with rows of windows; some windows stay lit into the night
uniform vec3 base_col : source_color = vec3(0.45, 0.48, 0.55);
uniform float seed = 1.0;
varying vec3 wp;
varying vec3 wn;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23)) + seed) * 43758.5); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = abs(NORMAL); }
void fragment() {
	vec2 q = wn.x > 0.5 ? wp.zy : wp.xy;
	if (wn.y > 0.5) { ALBEDO = base_col * 0.7; ROUGHNESS = 0.9; }
	else {
		vec2 cell = floor(q / vec2(1.2, 1.6));
		vec2 f = fract(q / vec2(1.2, 1.6));
		float win = step(0.18, f.x) * step(f.x, 0.82) * step(0.2, f.y) * step(f.y, 0.8);
		float lit = step(0.55, h(cell));
		ALBEDO = mix(base_col, vec3(0.16, 0.2, 0.28), win);
		METALLIC = win * 0.4;
		ROUGHNESS = mix(0.85, 0.15, win);
		EMISSION = vec3(1.0, 0.82, 0.5) * win * lit * 0.9;
	}
}
"""

var _clouds: Array = []        # drifting puffs around the rooftop
var _beacons: Array = []       # red aircraft lights on the towers
var _sky_t := 0.0
var _tower_shader: Shader


## Far below the roof: a sea of clouds, the street just showing through, and towers around with
## lit windows; puffy clouds drift past at eye level.
func _sky_city(root: Node3D, r: Rect2, key: String, top_y: float) -> void:
	var c := r.get_center()
	_clouds = _clouds.filter(func(cl): return cl.key != key and is_instance_valid(cl.node))
	_beacons = _beacons.filter(func(b): return is_instance_valid(b))
	root.add_child(Outfits._part(Outfits._box(300, 0.1, 260), Color("4f5a63"), Vector3(c.x, -60.0, c.y)))   # the street, far down
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 260)
	sea.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = _CLOUD_SEA
	sea.material_override = sm
	sea.position = Vector3(c.x, -9.0, c.y)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sea)
	# the tower you're standing on
	_tower(root, Vector3(c.x, 0, c.y), Vector2(r.size.x + 0.4, r.size.y + 0.4), top_y, Color("b9b2a8"), 0.0, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.position.x)
	var spots := [Vector2(-30, -26), Vector2(-8, -32), Vector2(16, -30), Vector2(36, -18), Vector2(-40, -6), Vector2(40, 6),
		Vector2(-36, 16), Vector2(-16, 34), Vector2(10, 36), Vector2(34, 30), Vector2(-52, -30), Vector2(54, -30)]
	var cols := [Color("6d7a8a"), Color("8a8f99"), Color("5c6b7d"), Color("9a8f86"), Color("4e5a6b")]
	for k in spots.size():
		var sp: Vector2 = spots[k]
		var behind := sp.y < 0
		# behind the roof they can rise above it; in front they stay low so the roof stays in view
		var top := rng.randf_range(2.0, 16.0) if behind else rng.randf_range(-12.0, -5.0)
		_tower(root, Vector3(c.x + sp.x, 0, c.y + sp.y), Vector2(rng.randf_range(7, 12), rng.randf_range(7, 12)), top,
			cols[k % cols.size()], float(k) * 1.7, behind and top > 6.0)
	# puffy clouds drifting past
	for k in 9:
		var cl := Node3D.new()
		root.add_child(cl)
		var ang := float(k) / 9.0 * TAU
		cl.position = Vector3(c.x + cos(ang) * rng.randf_range(16, 30), rng.randf_range(-5.0, 3.0), c.y + sin(ang) * rng.randf_range(14, 26))
		for b in rng.randi_range(4, 7):
			var puff := Outfits._part(SphereMesh.new(), Color(1, 1, 1), Vector3(rng.randf_range(-2.2, 2.2), rng.randf_range(-0.3, 0.6), rng.randf_range(-1.0, 1.0)),
				Vector3.ZERO, Vector3.ONE * rng.randf_range(1.6, 3.0))
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cl.add_child(puff)
		_clouds.append({"node": cl, "speed": rng.randf_range(0.25, 0.6), "x0": c.x, "key": key})


func _tower(root: Node3D, at: Vector3, size: Vector2, top: float, col: Color, seed: float, beacon: bool) -> void:
	var height := top + 60.0
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x, height, size.y)
	m.mesh = bm
	if _tower_shader == null:
		_tower_shader = Shader.new()
		_tower_shader.code = _TOWER
	var sm := ShaderMaterial.new()
	sm.shader = _tower_shader
	sm.set_shader_parameter("base_col", col)
	sm.set_shader_parameter("seed", seed)
	m.material_override = sm
	m.position = Vector3(at.x, -60.0 + height * 0.5, at.z)
	root.add_child(m)
	if top < -0.1 or beacon:
		root.add_child(Outfits._part(Outfits._box(size.x + 0.3, 0.35, size.y + 0.3), col.darkened(0.3), Vector3(at.x, top, at.z)))
	if beacon:
		root.add_child(Outfits._part(Outfits._box(0.15, 4.0, 0.15), Color("3a3a3a"), Vector3(at.x, top + 2.0, at.z)))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("ff2a2a")
		mat.emission_enabled = true
		mat.emission = Color("ff2a2a")
		mat.emission_energy_multiplier = 3.0
		var b := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.25
		sp.height = 0.5
		sp.material = mat
		b.mesh = sp
		b.position = Vector3(at.x, top + 4.1, at.z)
		root.add_child(b)
		_beacons.append(b)


## The rooftop itself: glass railing on the parapet, palms in planters at the corners, a bar
## cart, festoon lights (built by the caller) and a glowing sign.
func _sky_lounge(root: Node3D, r: Rect2) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.9, 1.0, 0.25)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.3
	glass.roughness = 0.05
	for seg in [[Vector3(r.position.x, 0, r.end.y), Vector3(r.end.x, 0, r.end.y)],
			[Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y)],
			[Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y)]]:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var d := b - a
		var len := maxf(absf(d.x), absf(d.z))
		var size := Vector3(len, 0.7, 0.06) if absf(d.x) > absf(d.z) else Vector3(0.06, 0.7, len)
		var g := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		g.mesh = bm
		g.material_override = glass
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.position = (a + b) * 0.5 + Vector3(0, 1.35, 0)
		root.add_child(g)
		root.add_child(Outfits._part(Outfits._box(size.x + 0.04 if size.x > 1 else 0.1, 0.05, size.z + 0.04 if size.z > 1 else 0.1), Color("d9d9d9"), (a + b) * 0.5 + Vector3(0, 1.72, 0), Vector3.ZERO, Vector3.ONE, true))
	for p in [Vector3(r.end.x - 0.6, 0, r.position.y + 0.3), Vector3(r.end.x - 0.6, 0, r.end.y - 0.4), Vector3(r.position.x + 0.6, 0, r.end.y - 0.4)]:
		var palm: Node3D = Art.model("italian_olive_tree")
		root.add_child(palm)
		palm.position = p
		palm.scale = Vector3.ONE * 0.8
	_sign(root, game.exp_name("rooftop") if game.seaside() else tr("Rooftop"), Vector3(r.get_center().x, 2.9, r.position.y - 0.1), Color("7fe7ff"))


var _bobbers: Array = []   # boats moored at the Pier: {"node", "y0", "phase"}


func _process(delta: float) -> void:
	if not _bobbers.is_empty() and current == "pier":
		var t := Time.get_ticks_msec() / 1000.0
		_bobbers = _bobbers.filter(func(b): return is_instance_valid(b.node))
		for b in _bobbers:
			b.node.position.y = b.y0 + sin(t * 1.3 + b.phase) * 0.06
			b.node.rotation.z = sin(t * 1.1 + b.phase) * 0.04
	if _clouds.is_empty() or not current in ["rooftop", "private_rooms"]:
		return
	_sky_t += delta
	var key: String = FLOORS[current].name
	for cl in _clouds:
		var n: Node3D = cl.node
		if not is_instance_valid(n) or cl.key != key:
			continue
		n.position.x += cl.speed * delta
		if n.position.x > cl.x0 + 34.0:
			n.position.x = cl.x0 - 34.0
	var on := fmod(_sky_t, 1.6) < 0.5
	for b in _beacons:
		if is_instance_valid(b):
			b.visible = on


## Floor-to-ceiling glass round an upper floor, with slim frames: the city shows through.
func _glass_walls(root: Node3D, r: Rect2, h: float) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.85, 1.0, 0.16)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.4
	glass.roughness = 0.05
	var a := Vector3(r.position.x, 0, r.position.y)
	var b := Vector3(r.end.x, 0, r.position.y)
	var c := Vector3(r.end.x, 0, r.end.y)
	var d := Vector3(r.position.x, 0, r.end.y)
	for seg in [[a, b, h], [b, c, h], [d, a, h], [c, d, 1.1]]:   # low at the front so you can see in
		var p: Vector3 = seg[0]
		var q: Vector3 = seg[1]
		var hh: float = seg[2]
		var len := p.distance_to(q)
		var along_x := absf(q.x - p.x) > absf(q.z - p.z)
		var pane := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(len, hh, 0.05) if along_x else Vector3(0.05, hh, len)
		pane.mesh = bm
		pane.material_override = glass
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.position = (p + q) * 0.5 + Vector3(0, hh * 0.5, 0)
		root.add_child(pane)
		var n := int(len / 2.0)
		for k in n + 1:
			var m := p.lerp(q, float(k) / maxf(n, 1))
			root.add_child(Outfits._part(Outfits._box(0.08, hh, 0.08), Color("2b2f36"), m + Vector3(0, hh * 0.5, 0), Vector3.ZERO, Vector3.ONE, true))
		root.add_child(Outfits._part(Outfits._box(bm.size.x + 0.04, 0.08, bm.size.z + 0.04), Color("2b2f36"), (p + q) * 0.5 + Vector3(0, hh, 0), Vector3.ZERO, Vector3.ONE, true))


## The Wine Bar is underground: the room sits in a cut-away of the earth (soil layers, stones,
## old pipes), with the street above: grass, a pavement, lamp posts and bushes.
func _cellar_cutaway(root: Node3D, r: Rect2) -> void:
	var soil := ShaderMaterial.new()
	soil.shader = Shader.new()
	soil.shader.code = """shader_type spatial;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float y = wp.y + 0.35 * sin(wp.x * 0.6 + wp.z * 0.4);
	vec3 col = y > 2.2 ? vec3(0.36, 0.25, 0.16) : (y > 0.6 ? vec3(0.45, 0.31, 0.2) : (y > -1.2 ? vec3(0.52, 0.39, 0.26) : vec3(0.38, 0.33, 0.3)));
	vec2 cell = floor(vec2(wp.x + wp.z, wp.y) * 2.2);
	float st = step(0.93, h(cell));
	col = mix(col, vec3(0.62, 0.6, 0.56), st);
	col *= 0.9 + 0.12 * h(floor(vec2(wp.x + wp.z, wp.y) * 9.0));
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
"""
	var top := 2.9
	var m := 16.0
	var g := r.grow(0.35)
	# earth round the back and sides, up to street level; in front only to the floor, so you see in
	var blocks := [
		[Vector3(r.get_center().x, 0, g.position.y - m * 0.5), Vector3(g.size.x + 2 * m, 0, m), top],
		[Vector3(g.position.x - m * 0.5, 0, r.get_center().y + 1.5), Vector3(m, 0, g.size.y + 3.0), top],
		[Vector3(g.end.x + m * 0.5, 0, r.get_center().y + 1.5), Vector3(m, 0, g.size.y + 3.0), top],
	]
	for bk in blocks:
		var at: Vector3 = bk[0]
		var size: Vector3 = bk[1]
		var t: float = bk[2]
		var e := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(size.x, t + 4.0, size.z)
		e.mesh = bm
		e.material_override = soil
		e.position = Vector3(at.x, t - (t + 4.0) * 0.5, at.z)
		root.add_child(e)
		root.add_child(Outfits._part(Outfits._box(size.x, 0.12, size.z), Color("6fa356"), Vector3(at.x, t + 0.06, at.z)))   # grass
	var front := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(g.size.x + 2 * m, 4.0, 3.0)
	front.mesh = fm
	front.material_override = soil
	front.position = Vector3(r.get_center().x, -2.36, g.end.y + 1.5)
	root.add_child(front)
	# the pavement and street furniture up top
	root.add_child(Outfits._part(Outfits._box(g.size.x + 2 * m, 0.14, 2.2), Color("b9b2a6"), Vector3(r.get_center().x, top + 0.07, g.position.y - 1.4)))
	for k in 4:
		var lx: float = g.position.x + 1.5 + k * (g.size.x - 3.0) / 3.0
		var post := Vector3(lx, top, g.position.y - 0.9)
		root.add_child(Outfits._part(Outfits._box(0.12, 2.6, 0.12), Color("2d2d2d"), post + Vector3(0, 1.3, 0), Vector3.ZERO, Vector3.ONE, true))
		var bulb := Outfits._part(SphereMesh.new(), Color("ffe6a8"), post + Vector3(0, 2.7, 0), Vector3.ZERO, Vector3.ONE * 0.32)
		var bm2 := StandardMaterial3D.new()
		bm2.albedo_color = Color("ffe6a8")
		bm2.emission_enabled = true
		bm2.emission = Color("ffc860")
		bm2.emission_energy_multiplier = 2.0
		bulb.material_override = bm2
		root.add_child(bulb)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 10:
		var side := k % 2 == 0
		var bx := (g.position.x - rng.randf_range(1.0, m - 1.0)) if side else (g.end.x + rng.randf_range(1.0, m - 1.0))
		var bush := Outfits._part(SphereMesh.new(), Color("3f7f3a").lightened(rng.randf() * 0.2), Vector3(bx, top + 0.35, rng.randf_range(g.position.y - 3.0, g.end.y)),
			Vector3.ZERO, Vector3.ONE * rng.randf_range(0.7, 1.2))
		root.add_child(bush)
	# old pipes and a few rocks in the cut face
	for k in 3:
		var py := 0.6 + k * 0.7
		var pipe := Outfits._part(CylinderMesh.new(), Color("6b5a4a") if k != 1 else Color("8a8f96"), Vector3(r.get_center().x, py, g.position.y - 0.05),
			Vector3(0, 0, PI / 2), Vector3(0.18, g.size.x + 2 * m, 0.18), true)
		root.add_child(pipe)
	for k in 8:
		var rx := rng.randf_range(g.position.x - m, g.end.x + m)
		root.add_child(Outfits._part(SphereMesh.new(), Color("8a8580"), Vector3(rx, rng.randf_range(-1.5, -0.4), g.end.y + 0.02),
			Vector3.ZERO, Vector3(rng.randf_range(0.4, 0.8), rng.randf_range(0.3, 0.5), 0.3)))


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


static func _glow_mat(c: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


## The Sidewalk Cafe: a wooden deck (unless a floor style was chosen for it) with a step edge,
## wooden railings whose posts carry glowing lanterns, flower planters with trailing vines,
## string lights between tall corner posts, a hanging round sign with a coffee cup, a chalkboard
## menu and potted palms.
func _cafe(root: Node3D) -> void:
	var r := CAFE
	var wood := Sarawak._col(Color("7a4a26"))
	var dark := Sarawak._col(Color("4a2a16"))
	if game.area_styles.get("sidewalk_cafe", {}).has("floors"):
		game.style_floor(root, r)
	else:
		var deck := Sarawak._mesh(root, Sarawak._box(r.size.x, 0.2, r.size.y), Sarawak._tex_mat("planks.png", Vector3(6, 3, 1)),
			Vector3(r.get_center().x, -0.1, r.get_center().y))
		deck.material_override = Sarawak._tex_mat("planks.png", Vector3(6, 3, 1))
	# the step down to the pavement
	Sarawak._mesh(root, Sarawak._box(r.size.x + 0.2, 0.12, 0.35), dark, Vector3(r.get_center().x, -0.06, r.end.y + 0.15))
	Sarawak._mesh(root, Sarawak._box(0.35, 0.12, r.size.y), dark, Vector3(r.end.x + 0.15, -0.06, r.get_center().y))
	var lantern := _glow_mat(Color("ffd890"), 1.8)
	var posts: Array = []
	# railing along the front and the right side: posts every ~1.9 m with lantern caps, two rails
	for side in [[Vector3(r.position.x, 0, r.end.y), Vector3(r.end.x, 0, r.end.y)], [Vector3(r.end.x, 0, r.position.y + 0.6), Vector3(r.end.x, 0, r.end.y)]]:
		var a: Vector3 = side[0]
		var b: Vector3 = side[1]
		var n := int(a.distance_to(b) / 1.9)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			posts.append(p)
			Sarawak._mesh(root, Sarawak._box(0.16, 1.05, 0.16), wood, p + Vector3(0, 0.52, 0))
			Sarawak._mesh(root, Sarawak._box(0.24, 0.05, 0.24), dark, p + Vector3(0, 1.07, 0))
			Sarawak._mesh(root, Sarawak._box(0.16, 0.2, 0.16), lantern, p + Vector3(0, 1.2, 0))
			Sarawak._mesh(root, Sarawak._cyl(0.02, 0.14, 0.1, 4), dark, p + Vector3(0, 1.35, 0), Vector3(0, PI / 4, 0))
		var along_x := absf(b.x - a.x) > absf(b.z - a.z)
		var len := a.distance_to(b)
		for ry in [0.45, 0.85]:
			Sarawak._mesh(root, Sarawak._box(len if along_x else 0.07, 0.07, 0.07 if along_x else len), wood, (a + b) * 0.5 + Vector3(0, ry, 0))
		for k in int(len / 0.25):   # balusters
			var p := a.lerp(b, (k + 0.5) / int(len / 0.25))
			Sarawak._mesh(root, Sarawak._box(0.04, 0.4, 0.04), wood, p + Vector3(0, 0.65, 0))
	# flower planters with trailing vines, against the front railing (outside it)
	var flower_cols := [Color("f06aa0"), Color("ff9ac8"), Color("e84a7a"), Color("fff0f6")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for px in [r.position.x + 1.6, r.position.x + 5.4, r.end.x - 2.0]:
		var pl := Node3D.new()
		root.add_child(pl)
		pl.position = Vector3(px, 0, r.end.y + 0.45)
		Sarawak._mesh(pl, Sarawak._box(1.5, 0.5, 0.5), wood, Vector3(0, 0.25, 0))
		Sarawak._mesh(pl, Sarawak._box(1.56, 0.06, 0.56), dark, Vector3(0, 0.5, 0))
		for k in 9:
			Sarawak._mesh(pl, Sarawak._ball(0.17, 8), Sarawak._col(Color("3f8a3a")), Vector3(-0.6 + k * 0.15, 0.6, rng.randf_range(-0.12, 0.12)))
			Sarawak._mesh(pl, Sarawak._ball(0.07, 6), Sarawak._col(flower_cols[k % 4]), Vector3(-0.6 + k * 0.15, 0.74, rng.randf_range(-0.15, 0.15)))
		for k in 4:   # vines hanging over the front
			Sarawak._mesh(pl, Sarawak._box(0.05, rng.randf_range(0.3, 0.5), 0.05), Sarawak._col(Color("4a9a3a")), Vector3(-0.6 + k * 0.4, 0.3, 0.27))
	# tall corner posts with string lights zig-zagging over the deck
	var corners := [Vector3(r.position.x + 0.2, 0, r.end.y - 0.2), Vector3(r.end.x - 0.2, 0, r.end.y - 0.2),
		Vector3(r.end.x - 0.2, 0, r.position.y + 0.6), Vector3(r.position.x + 0.2, 0, r.position.y + 0.6), Vector3(r.get_center().x, 0, r.end.y - 0.2), Vector3(r.get_center().x, 0, r.position.y + 0.6)]
	for c in corners:
		Sarawak._mesh(root, Sarawak._box(0.14, 2.9, 0.14), dark, c + Vector3(0, 1.45, 0))
	var top := Vector3(0, 2.8, 0)
	for pair in [[0, 5], [5, 4], [4, 2], [2, 1], [3, 4], [0, 3]]:
		_bulb_string(root, corners[pair[0]] + top, corners[pair[1]] + top)
	# the hanging sign: a round wooden board with a coffee cup, on an arm from the front-left post
	var arm_at: Vector3 = corners[0] + Vector3(0, 2.5, 0)
	Sarawak._mesh(root, Sarawak._box(1.1, 0.07, 0.07), dark, arm_at + Vector3(-0.5, 0, 0))
	var sign_n := Node3D.new()
	root.add_child(sign_n)
	sign_n.position = arm_at + Vector3(-0.75, -0.75, 0.05)
	sign_n.rotation.x = -0.35
	Sarawak._mesh(sign_n, Sarawak._cyl(0.72, 0.72, 0.08, 24), Sarawak._col(Color("5a3420")), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	Sarawak._mesh(sign_n, Sarawak._cyl(0.78, 0.78, 0.06, 24), Sarawak._col(Color("e8c070")), Vector3(0, 0, -0.02), Vector3(PI / 2, 0, 0))
	var cream := Sarawak._col(Color("fff1dc"))
	Sarawak._mesh(sign_n, Sarawak._box(0.32, 0.22, 0.04), cream, Vector3(0, 0.34, 0.06))   # the cup
	Sarawak._mesh(sign_n, Sarawak._box(0.44, 0.03, 0.04), cream, Vector3(0, 0.21, 0.06))
	Sarawak._mesh(sign_n, Sarawak._cyl(0.07, 0.07, 0.04, 10), cream, Vector3(0.2, 0.36, 0.06), Vector3(PI / 2, 0, 0))
	for k in 2:
		Sarawak._mesh(sign_n, Sarawak._box(0.03, 0.14, 0.04), cream, Vector3(-0.06 + k * 0.12, 0.55, 0.06), Vector3(0, 0, 0.3 - k * 0.6))
	var name_l := Label3D.new()
	name_l.text = tr("Sidewalk Cafe").replace(" ", "\n")
	name_l.font_size = 40
	name_l.pixel_size = 0.0068
	name_l.line_spacing = -8
	name_l.modulate = Color("fff1dc")
	name_l.outline_size = 8
	name_l.outline_modulate = Color("3a1e10")
	name_l.position = Vector3(0, -0.15, 0.07)
	sign_n.add_child(name_l)
	for sx in [-0.4, 0.4]:
		Sarawak._mesh(root, Sarawak._box(0.02, 0.2, 0.02), dark, arm_at + Vector3(-0.75 + sx, -0.1, 0.05))
	# a chalkboard A-frame by the front-right corner
	var cb := Node3D.new()
	root.add_child(cb)
	cb.position = Vector3(r.end.x - 1.0, 0, r.end.y - 0.6)
	cb.rotation.y = -0.3
	Sarawak._mesh(cb, Sarawak._box(0.8, 1.15, 0.06), Sarawak._col(Color("6a4024")), Vector3(0, 0.6, 0), Vector3(-0.15, 0, 0))
	Sarawak._mesh(cb, Sarawak._box(0.66, 0.98, 0.02), Sarawak._col(Color("25282a")), Vector3(0, 0.62, 0.05), Vector3(-0.15, 0, 0))
	var chalk := Label3D.new()
	chalk.text = tr("Menu") + "\n~ ~ ~\n~ ~ ~\n~ ~"
	chalk.font_size = 30
	chalk.pixel_size = 0.0065
	chalk.modulate = Color("f4f1e8")
	chalk.position = Vector3(0, 0.66, 0.07)
	chalk.rotation.x = -0.15
	cb.add_child(chalk)
	# potted palms at the back corners
	for c in [corners[2], corners[3]]:
		var pot := Node3D.new()
		root.add_child(pot)
		pot.position = c + Vector3(0.45 if c.x < r.get_center().x else -0.45, 0, 0.3)
		Sarawak._mesh(pot, Sarawak._cyl(0.32, 0.24, 0.55, 12), Sarawak._col(Color("f4f1ea")), Vector3(0, 0.27, 0))
		Sarawak.banana(pot, Vector3(0, 0.45, 0))
		pot.scale = Vector3.ONE * 0.55


## A Sarawak hawker stall, facing the court (+z): a carved-motif counter laid with its food, a
## painted sign with the dish, a striped awning, an attap roof with crossed gable horns and a
## hornbill on the ridge, lanterns on the posts, banners and hibiscus pots at the sides.
func _stall(root: Node3D, at: Vector3, title: String, col: Color, dish := "") -> void:
	var s := Node3D.new()
	root.add_child(s)
	s.position = at
	var dark := Sarawak._col(Color("4a2c18"))
	var wood := Sarawak._col(Color("8a5530"))
	var bamboo := Sarawak._col(Color("c8a050"), true, 0.6)
	var w := 4.4
	# raised plank floor and back wall
	Sarawak._mesh(s, Sarawak._box(w + 0.3, 0.14, 2.3), Sarawak._tex_mat("planks.png", Vector3(3, 2, 1)), Vector3(0, 0.07, -0.25))
	Sarawak._mesh(s, Sarawak._box(w, 2.5, 0.12), Sarawak._tex_mat("planks.png", Vector3(3, 2, 1)), Vector3(0, 1.25, -1.3))
	Sarawak._mesh(s, Sarawak._box(w - 0.6, 0.06, 0.4), wood, Vector3(0, 1.55, -1.12))   # back shelf
	for k in 6:   # bowls and plates stacked on the shelf
		Sarawak._mesh(s, Sarawak._cyl(0.13, 0.09, 0.1 + 0.04 * (k % 3), 10), Sarawak._col(Color("f3efe6")), Vector3(-1.5 + k * 0.6, 1.63, -1.12))
	# counter: carved Orang Ulu motif panel in front, belian wood top
	Sarawak._mesh(s, Sarawak._box(w - 0.4, 0.95, 0.9), wood, Vector3(0, 0.6, 0.05))
	Sarawak._mesh(s, Sarawak._box(w - 0.5, 0.7, 0.02), Sarawak._tex_mat("motif_h.png", Vector3(3, 1, 1)), Vector3(0, 0.6, 0.51))
	Sarawak._mesh(s, Sarawak._box(w - 0.2, 0.08, 1.05), dark, Vector3(0, 1.11, 0.05))
	_stall_food(s, dish, col)
	# posts with lanterns
	for x in [-w * 0.5, w * 0.5]:
		Sarawak._mesh(s, Sarawak._cyl(0.09, 0.1, 2.9, 8), bamboo, Vector3(x, 1.45, 0.55))
		Sarawak._mesh(s, Sarawak._cyl(0.09, 0.1, 2.9, 8), bamboo, Vector3(x, 1.45, -1.25))
		var lan := Sarawak._mesh(s, Sarawak._box(0.26, 0.34, 0.26), Sarawak._col(Color("ffd890")), Vector3(x, 2.3, 0.75))
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color("ffe3a0")
		glow.emission_enabled = true
		glow.emission = Color("ffb84a")
		glow.emission_energy_multiplier = 1.6
		lan.material_override = glow
		Sarawak._mesh(s, Sarawak._box(0.32, 0.05, 0.32), dark, Vector3(x, 2.5, 0.75))
		Sarawak._mesh(s, Sarawak._box(0.32, 0.05, 0.32), dark, Vector3(x, 2.11, 0.75))
	# the sign: a painted board in the stall's colour, the dish in a round frame, the name
	var board := Sarawak._mesh(s, Sarawak._box(w - 0.3, 0.72, 0.08), Sarawak._col(col), Vector3(0, 3.15, 0.62), Vector3(-0.45, 0, 0))
	Sarawak._mesh(board, Sarawak._box(w - 0.15, 0.08, 0.1), Sarawak._col(Color("f4d27a")), Vector3(0, 0.38, 0))
	Sarawak._mesh(board, Sarawak._box(w - 0.15, 0.08, 0.1), Sarawak._col(Color("f4d27a")), Vector3(0, -0.38, 0))
	Sarawak._mesh(board, Sarawak._cyl(0.4, 0.4, 0.06, 20), Sarawak._col(Color("fff3d6")), Vector3(-1.45, 0, 0.05), Vector3(PI / 2, 0, 0))
	if dish != "" and ResourceLoader.exists("res://assets/sarawak/food/%s.png" % dish):
		var pic := Sprite3D.new()
		pic.texture = load("res://assets/sarawak/food/%s.png" % dish)
		pic.pixel_size = 0.66 / maxf(pic.texture.get_width(), 1.0)
		pic.position = Vector3(-1.45, 0, 0.1)
		pic.shaded = false
		board.add_child(pic)
	elif dish == "satay":   # no picture: three skewers on the plate
		for k in 3:
			var sk := Sarawak._mesh(board, Sarawak._box(0.05, 0.62, 0.03), Sarawak._col(Color("d9b98a")), Vector3(-1.45 + (k - 1) * 0.16, 0, 0.1), Vector3(0, 0, 0.5))
			for j in 4:
				Sarawak._mesh(sk, Sarawak._box(0.12, 0.09, 0.06), Sarawak._col(Color("9a4a1c")), Vector3(0, 0.15 - j * 0.1, 0.01))
	var name_l := Label3D.new()
	name_l.text = title
	name_l.font_size = 64
	name_l.pixel_size = 0.0075
	name_l.modulate = Color("fffaf0")
	name_l.outline_size = 14
	name_l.outline_modulate = Color(0.22, 0.1, 0.04)
	name_l.position = Vector3(0.35, 0, 0.07)
	board.add_child(name_l)
	# striped awning under the sign
	var n_str := 11
	for k in n_str:
		var sx := -w * 0.5 + (k + 0.5) * w / n_str
		Sarawak._mesh(s, Sarawak._box(w / n_str, 0.05, 0.32), Sarawak._col(col if k % 2 == 0 else Color("fff3d6"), false),
			Vector3(sx, 2.55, 0.62), Vector3(0.6, 0, 0))
		Sarawak._mesh(s, Sarawak._cyl(0.0, w / n_str * 0.5, 0.14, 3), Sarawak._col(col if k % 2 == 0 else Color("fff3d6"), false),
			Vector3(sx, 2.36, 0.78), Vector3(PI, 0, 0))
	# attap roof (a gable facing the court) with the crossed horns of a longhouse roof
	var roof := Node3D.new()
	s.add_child(roof)
	roof.position = Vector3(0, 2.95, -0.55)
	roof.rotation.y = PI / 2
	Sarawak._mesh(roof, Sarawak._prism(2.3, w + 0.5, 1.1), Sarawak._tex_mat("attap.png", Vector3(2, 2, 1), false), Vector3.ZERO)
	Sarawak._mesh(roof, Sarawak._box(2.4, 0.12, 0.12), dark, Vector3(0, 1.1, 0))   # ridge
	for end_z in [0.6, -1.7]:
		for side in [-1.0, 1.0]:
			Sarawak._mesh(s, Sarawak._box(0.1, 1.5, 0.1), dark, Vector3(0, 4.05, end_z), Vector3(0, 0, side * 1.1))
	Sarawak._mesh(s, Sarawak._box(w + 0.5, 0.12, 0.14), dark, Vector3(0, 2.95, 0.6))   # eaves beam
	Sarawak.hornbill(s, Vector3(0, 4.05, -0.55), 0.75, 0.0)
	# banners and flowers at the sides
	for side in [-1.0, 1.0]:
		Sarawak._mesh(s, Sarawak._box(0.5, 1.4, 0.03), Sarawak._tex_mat("motif.png", Vector3(1, 1, 1), false), Vector3(side * (w * 0.5 + 0.05), 1.55, 0.58))
		var pot := Node3D.new()
		s.add_child(pot)
		pot.position = Vector3(side * (w * 0.5 + 0.35), 0, 1.0)
		Sarawak._mesh(pot, Sarawak._cyl(0.3, 0.22, 0.42, 10), Sarawak._col(Color("a0582e")), Vector3(0, 0.21, 0))
		Sarawak.hibiscus(pot, Vector3(0, 0.25, 0))
		pot.scale = Vector3.ONE * 0.6


## What a stall shows on its counter: laksa pots and bowls, a smoking satay grill, kolo mee
## noodles and char siu; and a hawker cook behind it.
func _stall_food(s: Node3D, dish: String, col: Color) -> void:
	var white := Sarawak._col(Color("f6f2ea"))
	var steel := Sarawak._col(Color("b8bcc2"), true, 0.3)
	var top := 1.15
	# a sloped display ledge out front, tilted toward the street so the food can be seen
	var shelf := Node3D.new()
	s.add_child(shelf)
	shelf.position = Vector3(0, top + 0.02, 0.62)
	shelf.rotation.x = 0.3
	Sarawak._mesh(shelf, Sarawak._box(3.8, 0.06, 0.62), Sarawak._col(Color("3a2414")), Vector3(0, -0.03, 0))
	Sarawak._mesh(shelf, Sarawak._box(3.8, 0.1, 0.05), Sarawak._col(Color("f4d27a")), Vector3(0, 0.02, 0.3))
	var xs := [-1.35, -0.45, 0.45, 1.35]
	match dish:
		"sarawak_laksa":
			for k in 4:   # big bowls of laksa: orange soup, noodles, prawns, egg, coriander
				var b := Node3D.new()
				shelf.add_child(b)
				b.position = Vector3(xs[k], 0, 0)
				Sarawak._mesh(b, Sarawak._cyl(0.26, 0.17, 0.16, 16), white, Vector3(0, 0.08, 0))
				Sarawak._mesh(b, Sarawak._cyl(0.23, 0.23, 0.02, 16), Sarawak._col(Color("e0601e")), Vector3(0, 0.15, 0))
				Sarawak._mesh(b, Sarawak._cyl(0.12, 0.12, 0.03, 10), Sarawak._col(Color("f2e2a8")), Vector3(-0.04, 0.16, 0.03))
				for pr in 3:
					var a := pr * TAU / 3.0 + k
					Sarawak._mesh(b, Sarawak._ball(0.055, 8), Sarawak._col(Color("ff8a6a")), Vector3(cos(a) * 0.13, 0.17, sin(a) * 0.13), Vector3.ZERO, Vector3(1.5, 0.7, 0.9))
				Sarawak._mesh(b, Sarawak._ball(0.06, 8), Sarawak._col(Color("fff8e8")), Vector3(0.08, 0.17, -0.06), Vector3.ZERO, Vector3(1, 0.5, 1))
				Sarawak._mesh(b, Sarawak._ball(0.035, 6), Sarawak._col(Color("f4c020")), Vector3(0.08, 0.19, -0.06))
				Sarawak._mesh(b, Sarawak._ball(0.04, 6), Sarawak._col(Color("3f9a3a")), Vector3(-0.1, 0.17, -0.1), Vector3.ZERO, Vector3(1.4, 0.4, 1))
			Sarawak._mesh(s, Sarawak._cyl(0.36, 0.32, 0.5, 14), steel, Vector3(1.3, top + 0.25, -0.15))   # the soup pot
			Sarawak._mesh(s, Sarawak._cyl(0.33, 0.33, 0.02, 14), Sarawak._col(Color("c8501e")), Vector3(1.3, top + 0.49, -0.15))
			_steam(s, Vector3(1.3, top + 0.55, -0.15), 0.25)
		"satay":
			# the charcoal grill along the ledge, loaded with skewers, glowing and smoking
			Sarawak._mesh(shelf, Sarawak._box(2.6, 0.16, 0.5), Sarawak._col(Color("2a2420")), Vector3(-0.4, 0.08, 0))
			var coal := StandardMaterial3D.new()
			coal.albedo_color = Color("ff7a2a")
			coal.emission_enabled = true
			coal.emission = Color("ff5a10")
			coal.emission_energy_multiplier = 1.4
			Sarawak._mesh(shelf, Sarawak._box(2.5, 0.02, 0.42), coal, Vector3(-0.4, 0.165, 0))
			for k in 14:
				var sk := Sarawak._mesh(shelf, Sarawak._box(0.03, 0.03, 0.62), Sarawak._col(Color("d9b98a")), Vector3(-1.55 + k * 0.165, 0.2, 0.02))
				for j in 4:
					Sarawak._mesh(sk, Sarawak._box(0.09, 0.08, 0.09), Sarawak._col(Color("8a3c14") if j % 2 == 0 else Color("a5501e")), Vector3(0, 0.02, -0.2 + j * 0.11))
			for k in 2:   # bowls of peanut sauce with cucumber and onion
				var b := Node3D.new()
				shelf.add_child(b)
				b.position = Vector3(1.25 + k * 0.0, 0, -0.15 + k * 0.3)
				Sarawak._mesh(b, Sarawak._cyl(0.18, 0.12, 0.1, 12), white, Vector3(0, 0.05, 0))
				Sarawak._mesh(b, Sarawak._cyl(0.16, 0.16, 0.02, 12), Sarawak._col(Color("b8662a")), Vector3(0, 0.1, 0))
			Sarawak._mesh(shelf, Sarawak._box(0.12, 0.06, 0.12), Sarawak._col(Color("7cc25a")), Vector3(1.6, 0.05, 0.1))
			_steam(s, Vector3(-0.4, top + 0.45, 0.62), 0.9)
		_:
			for k in 4:   # plates of kolo mee: springy noodles, red char siu slices, minced pork, greens
				var b := Node3D.new()
				shelf.add_child(b)
				b.position = Vector3(xs[k], 0, 0)
				Sarawak._mesh(b, Sarawak._cyl(0.27, 0.22, 0.06, 16), white, Vector3(0, 0.03, 0))
				Sarawak._mesh(b, Sarawak._ball(0.19, 12), Sarawak._col(Color("f2d27a")), Vector3(0, 0.08, 0), Vector3.ZERO, Vector3(1, 0.4, 1))
				for c in 3:
					Sarawak._mesh(b, Sarawak._box(0.14, 0.025, 0.06), Sarawak._col(Color("c8323a")), Vector3(-0.05 + c * 0.06, 0.15, -0.06 + c * 0.04), Vector3(0, 0.5 * c, 0))
				Sarawak._mesh(b, Sarawak._ball(0.05, 8), Sarawak._col(Color("8a5a3a")), Vector3(0.1, 0.13, 0.08), Vector3.ZERO, Vector3(1.4, 0.6, 1))
				Sarawak._mesh(b, Sarawak._box(0.16, 0.02, 0.06), Sarawak._col(Color("3f9a3a")), Vector3(-0.1, 0.14, 0.1), Vector3(0, 0.8, 0))
			Sarawak._mesh(s, Sarawak._box(0.7, 0.14, 0.4), Sarawak._col(Color("b8402a")), Vector3(1.1, top + 0.07, -0.2))   # a slab of char siu
			for h in 3:   # char siu hanging in the window
				Sarawak._mesh(s, Sarawak._box(0.1, 0.45, 0.08), Sarawak._col(Color("a8322a")), Vector3(-1.2 + h * 0.25, 1.8, -0.4))
	for k in 3:   # bowls stacked at the end of the counter
		Sarawak._mesh(s, Sarawak._cyl(0.15, 0.1, 0.08, 10), white, Vector3(-1.75, top + 0.04 + k * 0.07, -0.25))
	game.extras._person("hawker_" + dish, "chefs", s.global_position + Vector3(0, 0, -0.75), 0.0)


func _steam(s: Node3D, at: Vector3, width: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 1.4
	p.mesh = Sarawak._ball(0.07, 6)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.95, 0.95, 0.95, 0.4)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.material_override = sm
	p.direction = Vector3.UP
	p.spread = 15
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.6
	p.gravity = Vector3.ZERO
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(width, 0.02, 0.12)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.position = at
	s.add_child(p)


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
