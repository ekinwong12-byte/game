class_name BeachBiz
extends Node
## The Seaside Cafe's own upgrades, out on the beach behind the cafe:
##   Ice-Cream Cart   - sells cones to beachgoers all day (best in a heatwave)
##   Beach Bar        - a thatched bar on the sand selling drinks, busiest at sunset
##   Surfboard Rental - a surf hut and surfers in the waves; pays out at closing, best when windy
##   Sunset Happy Hour - 17:30-19:30: a sunset rush with more guests and better tips
##   Lifeguard on Duty - a lifeguard by the tower: 10% more guests on beach days
##   Sandcastle Contest - sandcastles and bunting on the sand: 15% more guests when it's sunny
##   VIP Cabanas      - three cabanas rented by the day; VIPs come 50% more often
##   Shade Umbrellas  - (no props here) open-air guests lose patience slower: see Dining.drain_mult
## Income goes into the day's "Other income" (and the summary lists the beach takings).

const IDS := ["ice_cream_cart", "beach_bar", "surf_rental", "sunset_happy_hour", "lifeguard", "sandcastle_contest", "vip_cabanas"]
const SUNSET_FROM := 17.5
const SUNSET_TO := 19.5
## How busy the beach is in each weather (beachgoers buying ice cream and drinks)
const BEACH_CROWD := {"Heatwave": 2.0, "Sunny": 1.0, "Cloudy": 0.6, "Windy": 0.5, "Fog": 0.35, "Rain": 0.0, "Storm": 0.0, "Snow": 0.0}
## Surfers: the wind makes the waves
const SURF := {"Windy": 2.0, "Sunny": 1.0, "Heatwave": 1.0, "Cloudy": 0.8, "Fog": 0.4, "Rain": 0.3, "Storm": 0.0, "Snow": 0.0}

var game
var _t_cart := 8.0
var _t_bar := 6.0
var _sunset_said := -1
var _surfers: Array = []     # {"node", "phase", "x0"}
var _t := 0.0
var _stall_people := {}       # "stall_<id>_vendor/guest" -> the stall's vendor and beachgoer
var _t_people := 0.0
var _t_surf := 10.0
var _shoppers: Array = []     # beachgoers at the stalls: {"a", "id", "state", "t", "slot", "pay", "beach"}
var _t_truck := 12.0
var _t_visit := 3.0
var _visitors: Array = []     # beach visitors: {"a", "state", "spot", "t", "shopped", ...}
var _towel_cache := {}
var today_beach := 0         # ice cream and beach bar takings today (for the summary)


func setup(g) -> void:
	game = g


func _beach() -> Node3D:
	return game.neighborhood.beach if game.neighborhood and game.neighborhood.beach else null


func has(id: String) -> bool:
	return game.seaside() and id in game.upgrades


func crowd() -> float:
	if game.weather == null:
		return 1.0
	return float(BEACH_CROWD.get(game.weather.weather, 1.0))


func is_sunset() -> bool:
	var h: float = game.hour()
	return has("sunset_happy_hour") and h >= SUNSET_FROM and h < SUNSET_TO and not game.outdoor_closed()


## Arrival rate (a gap multiplier: smaller = more guests): the sunset rush brings 40% more, the
## lifeguard 10% more on a beach day, the sandcastle contest 15% more when the sun is out.
func spawn_mult() -> float:
	var m := 1.0 / 1.4 if is_sunset() else 1.0
	if has("lifeguard") and crowd() >= 0.6:
		m /= 1.1
	if has("sandcastle_contest") and game.weather and game.weather.weather in ["Sunny", "Heatwave"]:
		m /= 1.15
	return m


## VIP Cabanas: VIP parties come 50% more often.
func vip_mult() -> float:
	return 1.5 if has("vip_cabanas") else 1.0


func tip_mult() -> float:
	return 1.15 if is_sunset() else 1.0


func new_day() -> void:
	today_beach = 0
	_sunset_said = -1


func _earn(amount: int, where: Vector3, text: String, col: Color) -> void:
	if amount <= 0:
		return
	game.extras._earn(amount)
	today_beach += amount
	game.popup_text(where, text % amount, col, 0.55)


func _process(delta: float) -> void:
	if game == null or not game.seaside() or game.summary.visible:
		return
	_t += delta
	_animate_surfers()
	_tick_shoppers(delta)
	_tick_visitors(delta)
	_t_people -= delta
	if _t_people <= 0.0:
		_t_people = 1.0
		_update_stall_people()
	var h: float = game.hour()
	if is_sunset() and _sunset_said != game.day:
		_sunset_said = game.day
		game.event_banner(tr("Sunset rush! Happy hour on the terrace: more guests and better tips until 19:30."))
	if h < 9.0 or h > 21.5:
		return
	var c := crowd()
	if c <= 0.0:
		return
	# a beachgoer heads for a stall each time it makes a sale (the takings arrive when they buy)
	if has("ice_cream_cart"):
		_t_cart -= delta * c
		if _t_cart <= 0.0:
			_t_cart = randf_range(14.0, 22.0)
			_new_shopper("ice_cream_cart", randi_range(4, 7))
	if has("beach_bar") and h >= 11.0:
		_t_bar -= delta * c * (2.0 if h >= SUNSET_FROM and h < SUNSET_TO else 1.0)
		if _t_bar <= 0.0:
			_t_bar = randf_range(12.0, 18.0)
			_new_shopper("beach_bar", randi_range(6, 10))
	if has("food_truck"):
		_t_truck -= delta * c
		if _t_truck <= 0.0:
			_t_truck = randf_range(16.0, 26.0)
			_new_shopper("food_truck", randi_range(6, 9))
	_spawn_visitors(delta, h, c)
	if has("surf_rental") and h < 19.0:
		# surfers come for a board (the rentals are paid at closing); more on windy days
		_t_surf -= delta * c * float(SURF.get(game.weather.weather, 1.0))
		if _t_surf <= 0.0:
			_t_surf = randf_range(24.0, 36.0)
			_new_shopper("surf_rental", 0)


## At closing: the surf hut hands over the day's rentals.
func end_of_day() -> Array:
	var lines: Array = []
	if has("surf_rental") and game.weather:
		var t := int((70 + 18 * game.rating) * float(SURF.get(game.weather.weather, 1.0)))
		if t > 0:
			game.extras._earn(t)
		lines.append([tr("Surfboard rental"), "$%d" % t])
	if has("ice_cream_cart") or has("beach_bar"):
		lines.append([tr("Ice cream & beach bar"), "$%d" % today_beach])
	if has("vip_cabanas"):
		# three cabanas rented for the day; nobody rents one in the rain
		var c := int(round(3.0 * 55.0 * minf(crowd(), 1.5)))
		if c > 0:
			game.extras._earn(c)
		lines.append([tr("Cabana rentals"), "$%d" % c])
	return lines


# ------------------------------------------------------------------ the props on the sand
const CART_POS := Vector3(38.6, 0, -17.6)   # past the Surf Stall: the restaurant and its kitchens stand in front of the old spot
const BAR_POS := Vector3(20.0, 0, -18.6)
const TRUCK_POS := Vector3(48.6, 0, -14.4)   # the Beach Food Truck on the seafront (world position)
const SURF_POS := Vector3(29.0, 0, -18.3)   # east of the Beach Stall: the Seafood Prep Kitchen stands in front of x 0..12
const STALL_SCALE := 1.2     # the stalls are modelled at 1:1 and shown a little larger, to suit the characters


func build(id: String) -> Array:
	var b := _beach()
	if b == null:
		return []
	match id:
		"ice_cream_cart":
			return _cart(b)
		"beach_bar":
			return _bar(b)
		"surf_rental":
			return _surf_hut(b) + _make_surfers(b)
		"sunset_happy_hour":
			return _torches(b)
		"lifeguard":
			return _lifeguard(b)
		"sandcastle_contest":
			return [_contest(b)]
		"vip_cabanas":
			return [_cabanas(b)]
	return []


func _m(parent: Node3D, mesh: Mesh, col: Color, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := Sarawak._mesh(parent, mesh, Sarawak._col(col), pos, rot, scl)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _root(parent: Node3D, pos: Vector3, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = pos
	n.rotation.y = yaw
	return n


func _sign(root: Node3D, text: String, pos: Vector3, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.outline_size = 14
	l.modulate = col
	l.outline_modulate = Color("3a2418")
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(l)
	l.position = pos


## The three stalls from the beach stall concept art (scripts/beach_stalls.gd): the Ice Cream
## Stall (Ice-Cream Cart), the Beach Stall (Beach Bar) and the Surf Stall (Surfboard Rental).
## Each has a vendor behind the counter and a beachgoer at the counter while it is open.
func _cart(b: Node3D) -> Array:
	return _stall(b, "ice_cream_cart", CART_POS)


func _bar(b: Node3D) -> Array:
	return _stall(b, "beach_bar", BAR_POS)


func _surf_hut(b: Node3D) -> Array:
	return _stall(b, "surf_rental", SURF_POS)


func _stall(b: Node3D, id: String, pos: Vector3) -> Array:
	var r := _root(b, pos)
	match id:
		"ice_cream_cart": BeachStalls.ice_cream(r)
		"beach_bar": BeachStalls.beach(r)
		"surf_rental": BeachStalls.surf(r)
	FoodHall.bake(r)
	r.scale = Vector3.ONE * STALL_SCALE
	# a warm light under the roof at night
	var light := OmniLight3D.new()
	light.light_color = Color("ffb46a")
	light.omni_range = 4.5
	light.light_energy = 0.0
	r.add_child(light)
	light.position = Vector3(0, 2.2, 0.6)
	game._glows.append({"light": light, "max": 1.2})
	var out: Array = [r]
	for who in [["vendor", "waitstaff", Vector3(0.2, 0.16, -0.45), 0.0]]:
		var key := "stall_%s_%s" % [id, who[0]]
		var at: Vector3 = who[2]
		game.extras._person(key, who[1], r.global_position + at * STALL_SCALE, who[3])
		var a = game.extras._people.get(key)
		if is_instance_valid(a):
			game.extras._people.erase(key)   # (owned by the upgrade, rebuilt with it)
			out.append(a)
			_stall_people[key] = a
	_update_stall_people()
	return out


## Vendors work from 9:00 to 22:00.
func _update_stall_people() -> void:
	if game == null or game.weather == null:
		return
	var h: float = game.hour()
	for key in _stall_people:
		var a = _stall_people[key]
		if not is_instance_valid(a):
			continue
		a.visible = h >= 9.0 and h <= 21.5


## Surfers riding the waves offshore (they bob along a little wave each).
func _make_surfers(b: Node3D) -> Array:
	_surfers.clear()
	var out: Array = []
	for i in 3:
		var s := _root(b, Vector3(-2.0 + i * 9.0, 0.12, -35.0 - i * 2.5), randf_range(-0.4, 0.4))
		_m(s, Sarawak._ball(1.0, 10), SeasideScenery.STRIPES[(i + 1) % 5], Vector3(0, 0.04, 0), Vector3.ZERO, Vector3(0.32, 0.06, 1.2))
		var body := _root(s, Vector3(0, 0.08, 0))
		_m(body, Sarawak._cyl(0.1, 0.12, 0.55, 8), [Color("2a2a2e"), Color("e8453c"), Color("3a88d0")][i], Vector3(0, 0.55, 0))
		_m(body, Sarawak._ball(0.13, 8), Color("e8b48a"), Vector3(0, 0.95, 0))
		for side in [-1.0, 1.0]:
			_m(body, Sarawak._cyl(0.035, 0.035, 0.5, 6), Color("e8b48a"), Vector3(side * 0.28, 0.65, 0), Vector3(0, 0, side * 1.2))
			_m(body, Sarawak._cyl(0.045, 0.045, 0.32, 6), Color("2a2a2e"), Vector3(side * 0.1, 0.16, side * 0.12))
		var foam := _m(s, Sarawak._box(1.8, 0.04, 0.6), Color("f4fbff"), Vector3(0, 0.0, -0.75))
		foam.transparency = 0.3
		_surfers.append({"node": s, "phase": randf() * TAU, "x0": s.position.x, "body": body})
		out.append(s)
	return out


func _animate_surfers() -> void:
	var wind: float = 1.6 if game.weather and game.weather.weather == "Windy" else 1.0
	for s in _surfers:
		var n: Node3D = s.node
		if not is_instance_valid(n):
			continue
		n.visible = game.weather == null or float(SURF.get(game.weather.weather, 1.0)) > 0.2
		var a: float = _t * 0.35 * wind + s.phase
		n.position.x = s.x0 + sin(a) * 6.0
		n.position.y = 0.12 + abs(sin(_t * 1.3 * wind + s.phase)) * 0.25 * wind
		n.rotation.z = sin(_t * 1.1 + s.phase) * 0.12 * wind
		s.body.rotation.z = sin(_t * 1.7 + s.phase) * 0.18


## Sunset Happy Hour: tiki torches along the promenade that light up in the evening.
func _torches(b: Node3D) -> Array:
	var out: Array = []
	# (spaced to keep clear of the cart, the surf hut and the bar)
	for x in [-12.0, -8.5, -1.5, 3.5, 11.0, 16.0, 24.0]:
		var r := _root(b, Vector3(x, 0, -16.9))
		_m(r, Sarawak._cyl(0.05, 0.07, 1.9, 6), Color("8a5a35"), Vector3(0, 0.95, 0))
		_m(r, Sarawak._cyl(0.14, 0.09, 0.3, 8), Color("c29a48"), Vector3(0, 1.95, 0))
		var flame := MeshInstance3D.new()
		flame.mesh = Sarawak._ball(0.13, 8)
		flame.material_override = Zones._glow_mat(Color("ffb040"), 2.5)
		r.add_child(flame)
		flame.position = Vector3(0, 2.2, 0)
		flame.scale = Vector3(1, 1.6, 1)
		var light := OmniLight3D.new()
		light.light_color = Color("ff9a40")
		light.omni_range = 3.5
		light.light_energy = 0.0
		r.add_child(light)
		light.position = Vector3(0, 2.3, 0)
		game._glows.append({"light": light, "max": 0.9})
		out.append(r)
	return out


## The lifeguard: standing by the tower with a rescue float, and a red-and-yellow flag.
func _lifeguard(b: Node3D) -> Array:
	var r := _root(b, Vector3(6.0, 0, -22.4))
	_m(r, Sarawak._cyl(0.03, 0.03, 2.6, 5), Color("f4f4f4"), Vector3(0.9, 1.3, -0.3))
	_m(r, Sarawak._box(0.03, 0.5, 0.8), Color("e8453c"), Vector3(0.9, 2.35, 0.1))
	_m(r, Sarawak._box(0.032, 0.25, 0.8), Color("ffcf3a"), Vector3(0.9, 2.22, 0.1))
	_m(r, Sarawak._box(0.5, 0.18, 0.95), Color("e8453c"), Vector3(-0.7, 0.09, 0.2))   # rescue board on the sand
	game.extras._person("lifeguard", "waitstaff", b.global_position + Vector3(6.0, 0, -22.0), 0.3)
	var out: Array = [r]
	if is_instance_valid(game.extras._people.get("lifeguard")):
		out.append(game.extras._people["lifeguard"])
		game.extras._people.erase("lifeguard")   # (rebuilt with the upgrade, not by Extras)
	return out


## The sandcastle contest: a row of castles, buckets and spades, and bunting over a judges' table.
func _contest(b: Node3D) -> Node3D:
	var r := _root(b, Vector3(26.0, 0, -24.6))
	var sand := Color("e6c98e")
	for k in 3:
		var c := _root(r, Vector3(-2.6 + k * 2.4, 0, -0.4 + (k % 2) * 0.5), 0.3 * k)
		_m(c, Sarawak._box(1.0, 0.35, 1.0), sand, Vector3(0, 0.17, 0))
		for t in 2 + k:
			var a := t * TAU / (2 + k)
			_m(c, Sarawak._cyl(0.16, 0.2, 0.5 + 0.1 * k, 8), sand, Vector3(cos(a) * 0.38, 0.55, sin(a) * 0.38))
		_m(c, Sarawak._cyl(0.25, 0.32, 0.8, 8), sand.darkened(0.05), Vector3(0, 0.7, 0))
		_m(c, Sarawak._cyl(0.01, 0.01, 0.5, 4), Color("8a5a35"), Vector3(0, 1.3, 0))
		_m(c, Sarawak._box(0.02, 0.14, 0.22), [Color("e8453c"), Color("3a88d0"), Color("2fa07a")][k], Vector3(0, 1.45, 0.11))
		_m(c, Sarawak._cyl(0.17, 0.12, 0.28, 8), [Color("ffcf3a"), Color("ff8ac0"), Color("7fd0e8")][k], Vector3(0.8, 0.14, 0.5))
	# judges' table with a trophy
	_m(r, Sarawak._box(1.6, 0.06, 0.7), Color("fbf6ea"), Vector3(3.6, 0.8, 0.6))
	for x in [-0.7, 0.7]:
		_m(r, Sarawak._box(0.06, 0.8, 0.6), Color("c8a060"), Vector3(3.6 + x, 0.4, 0.6))
	_m(r, Sarawak._cyl(0.12, 0.06, 0.25, 10), Color("f2c040"), Vector3(3.6, 1.0, 0.6))
	_m(r, Sarawak._cyl(0.05, 0.12, 0.08, 10), Color("f2c040"), Vector3(3.6, 0.86, 0.6))
	for x in [-4.0, 4.6]:
		_m(r, Sarawak._cyl(0.05, 0.05, 2.6, 5), Color("8a5a35"), Vector3(x, 1.3, -1.0))
	Sarawak.bunting(r, Vector3(-4.0, 2.5, -1.0), Vector3(4.6, 2.5, -1.0))
	_sign(r, tr("Sandcastle Contest"), Vector3(0.3, 3.2, -1.0), Color("ffe6a8"))
	return r


## Three VIP cabanas: white posts, a peaked canvas roof, airy curtains and a daybed with cushions.
func _cabanas(b: Node3D) -> Node3D:
	var r := _root(b, Vector3.ZERO)
	var curtain := StandardMaterial3D.new()
	curtain.albedo_color = Color(1, 1, 1, 0.55)
	curtain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	curtain.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cols := [Color("2fa0a0"), Color("e8a23c"), Color("3a88d0")]
	var xs := [-15.4, -11.8, 26.0]
	for k in 3:
		var c := _root(r, Vector3(xs[k], 0, -20.4 if k < 2 else -20.9))
		_m(c, Sarawak._box(2.5, 0.12, 2.3), Color("c8a070"), Vector3(0, 0.06, 0))
		for x in [-1.1, 1.1]:
			for z in [-1.0, 1.0]:
				_m(c, Sarawak._cyl(0.06, 0.07, 2.4, 6), Color("fbf6ea"), Vector3(x, 1.2, z))
		_m(c, Sarawak._prism(2.5, 2.6, 0.7), Color("fbf6ea"), Vector3(0, 2.4, 0), Vector3(0, PI / 2, 0))
		_m(c, Sarawak._box(2.62, 0.12, 0.12), cols[k], Vector3(0, 3.1, 0))
		for x in [-1.25, 1.25]:
			_m(c, Sarawak._box(0.05, 0.25, 2.5), cols[k], Vector3(x, 2.33, 0))   # valance
		for side in [-1.0, 1.0]:   # curtains tied back at the sides, a sheer one at the back
			Sarawak._mesh(c, Sarawak._box(0.03, 2.2, 0.6), curtain, Vector3(side * 1.12, 1.25, 0.7))
		Sarawak._mesh(c, Sarawak._box(2.2, 2.2, 0.03), curtain, Vector3(0, 1.25, -1.02))
		_m(c, Sarawak._box(1.9, 0.35, 1.4), Color("fbf6ea"), Vector3(0, 0.3, -0.1))
		_m(c, Sarawak._box(1.92, 0.12, 1.42), cols[k], Vector3(0, 0.53, -0.1))
		for x in [-0.55, 0.0, 0.55]:
			_m(c, Sarawak._box(0.42, 0.3, 0.14), cols[k].lightened(0.35) if x != 0.0 else Color("fff1c9"), Vector3(x, 0.72, -0.68), Vector3(-0.3, 0, 0))
		_m(c, Sarawak._cyl(0.2, 0.2, 0.5, 10), Color("c8a070"), Vector3(0.0, 0.25, 1.0))   # side table with drinks
		_m(c, Sarawak._cyl(0.06, 0.04, 0.16, 8), Color("ff9a5a"), Vector3(-0.07, 0.58, 1.0))
		_m(c, Sarawak._cyl(0.06, 0.04, 0.16, 8), Color("ffcf3a"), Vector3(0.08, 0.58, 1.04))
	_sign(r, tr("VIP Cabanas"), Vector3(-13.6, 3.6, -20.4), Color("ffe6a8"))
	return r


# ------------------------------------------------------------------ beachgoers at the stalls
## Each stall serves from a spot at the front of its counter, with a short line behind it.
const SERVICE := {"ice_cream_cart": Vector3(-0.4, 0, 1.95), "beach_bar": Vector3(-0.35, 0, 2.05), "surf_rental": Vector3(-0.45, 0, 1.95),
	"food_truck": Vector3(-0.55, 0, 1.9)}
const QUEUE_LEN := 3
const SHOPPERS_MAX := 12
const STALL_HALF := {"ice_cream_cart": 3.0, "beach_bar": 3.9, "surf_rental": 3.4, "food_truck": 2.8}


func _stall_pos(id: String) -> Vector3:
	if id == "food_truck":
		return TRUCK_POS
	var b := _beach()
	var local: Vector3 = {"ice_cream_cart": CART_POS, "beach_bar": BAR_POS, "surf_rental": SURF_POS}[id]
	return b.global_transform * local if b else local


func _slot_pos(id: String, k: int) -> Vector3:
	return _stall_pos(id) + SERVICE[id] + Vector3(0.15 * (k % 2), 0, 0.8 * k)


func _line(id: String) -> Array:
	return _shoppers.filter(func(s): return s.id == id and s.state != "leaving")


## A beachgoer walks over (from the sand, round the side of the stall, or along the promenade),
## joins the line, buys and strolls off with an ice cream, a coconut or a surfboard. If the
## line is full the sale still happens (somebody quick), so the stall earns the same.
func _stall_open(id: String) -> bool:
	if id == "food_truck":
		return has("food_truck") and is_instance_valid(game.extras._people.get("food_truck_cook"))
	return is_instance_valid(_stall_people.get("stall_%s_vendor" % id))


## (visitor: a beach visitor who walks up to the line; they are handed back afterwards)
func _new_shopper(id: String, pay: int, visitor: Actor = null, beach_side := false) -> void:
	var line := _line(id)
	var built := _stall_open(id)
	if not built or line.size() >= QUEUE_LEN or (visitor == null and _shoppers.size() >= SHOPPERS_MAX) or game.factory == null:
		if visitor == null:
			_pay(id, pay)
		return
	var p := _stall_pos(id)
	var side := -1.0 if randf() < 0.5 else 1.0
	var from_beach := randf() < 0.5 if visitor == null else beach_side
	var start: Vector3
	var route: Array = []
	if from_beach:
		start = Vector3(p.x + randf_range(-9.0, 9.0), 0, p.z - randf_range(3.5, 6.5))
		route = [Vector3(p.x + side * STALL_HALF[id], 0, p.z - 0.5), Vector3(p.x + side * (STALL_HALF[id] - 0.6), 0, p.z + 3.3)]
	else:
		start = Vector3(p.x + side * randf_range(11.0, 17.0), 0, p.z + randf_range(3.6, 4.4))
	var slot := line.size()
	route.append(_slot_pos(id, slot))
	var a := visitor
	if a == null:
		a = Actor.new()
		a.game = game
		game.extras.add_child(a)
		a.position = start
		a.setup_character(game.factory.pick_entry("customers", true))
		a.speed = randf_range(1.5, 1.9)
	else:
		if not from_beach:
			route = [Vector3(p.x + side * 1.5, 0, p.z + 3.6), _slot_pos(id, slot)]
		a.set_pose("Idle")
	a.walk(route)
	_shoppers.append({"a": a, "id": id, "state": "to_queue", "t": 0.0, "slot": slot, "pay": pay, "beach": from_beach, "side": side,
		"visitor": visitor != null})


func _tick_shoppers(delta: float) -> void:
	for s in _shoppers.duplicate():
		var a = s.a
		if not is_instance_valid(a):
			_shoppers.erase(s)
			continue
		a.tick_move(delta)
		var id: String = s.id
		match s.state:
			"to_queue", "waiting":
				var k := _line(id).find(s)
				if k != s.slot:   # the line moved up (someone still on the way finishes their route first)
					s.slot = k
					if s.state == "waiting":
						a.walk([_slot_pos(id, k)])
				if a.is_walking():
					continue
				if a.position.distance_to(_slot_pos(id, k)) > 0.6:
					a.walk([_slot_pos(id, k)])
					continue
				s.state = "waiting"
				a.face_toward(_stall_pos(id) + Vector3(SERVICE[id].x, 0, 0))
				if k == 0:
					s.state = "buying"
					s.t = randf_range(2.5, 4.0)
			"buying":
				s.t -= delta
				if s.t <= 0.0:
					_pay(id, s.pay)
					a.carry(_treat(id))
					if id == "surf_rental":
						a.carried.position = Vector3(0.42, 0.15, 0.0)
					if randf() < 0.5:
						a.react("heart")
					s.state = "leaving"
					if s.get("visitor", false):
						# a beach visitor takes their treat down to the sand and has some fun
						_shoppers.erase(s)
						_visitor_bought(a, id)
						continue
					a.walk(_exit_route(s))
			"leaving":
				if not a.is_walking():
					_shoppers.erase(s)
					a.queue_free()


## Surfers carry their board down to the water; everyone else wanders back onto the sand or
## off along the promenade.
func _exit_route(s: Dictionary) -> Array:
	var id: String = s.id
	var p := _stall_pos(id)
	var side: float = -s.side if randf() < 0.5 else s.side
	if id == "surf_rental" or s.beach:
		var to_sand := Vector3(p.x + side * STALL_HALF[id], 0, p.z - 0.5)
		var end := Vector3(p.x + side * randf_range(3.0, 9.0), 0, p.z - (randf_range(7.5, 9.0) if id == "surf_rental" else randf_range(3.5, 6.0)))
		return [Vector3(p.x + side * (STALL_HALF[id] - 0.6), 0, p.z + 3.0), to_sand, end]
	return [Vector3(p.x + side * 2.0, 0, p.z + 3.9), Vector3(p.x + side * randf_range(12.0, 17.0), 0, p.z + 4.0)]


func _pay(id: String, amount: int) -> void:
	var at := _stall_pos(id) + Vector3(0, 4.9, 1.0)
	match id:
		"ice_cream_cart": _earn(amount, at, tr("+ ice cream $%d"), Color("ffd3e8"))
		"beach_bar": _earn(amount, at, tr("+ drinks $%d"), Color("c9f2ff"))
		"food_truck":
			# (the truck's sales; its daily round-town takings still arrive at closing)
			if amount > 0:
				game.extras._earn(amount)
				game.popup_text(TRUCK_POS + Vector3(0, 3.6, 1.0), tr("+ snack $%d") % amount, Color("ffe0a8"), 0.55)


## What they walk away with: a cone, a coconut with a straw, or a surfboard under the arm.
func _treat(id: String) -> Node3D:
	var n := Node3D.new()
	match id:
		"ice_cream_cart":
			FoodHall.cyl(n, 0.07, 0.015, 0.2, Color("e0a050"), Vector3(0, -0.08, 0), 8, Vector3(PI, 0, 0))
			FoodHall.ball(n, 0.08, [Color("ffa6c8"), Color("fff0a8"), Color("b8e8b0"), Color("8a5a35")].pick_random(), Vector3(0, 0.05, 0), Vector3.ONE, 8)
		"beach_bar":
			BeachStalls.coconut(n, Vector3.ZERO)
		"surf_rental":
			var c: Color = [Color("3a9ad0"), Color("ffa23a"), Color("6fd0d0"), Color("ff8ab8")].pick_random()
			BeachStalls.surfboard(n, Vector3(0, -0.2, 0), c, Color("fbf6ea"), 0.15, 1.7)
		"food_truck":   # a burger in a paper wrap and a cup with a straw
			FoodHall.ball(n, 0.09, Color("e0a040"), Vector3(-0.06, 0.02, 0), Vector3(1, 0.55, 1), 8)
			FoodHall.cyl(n, 0.095, 0.095, 0.03, Color("5a2e18"), Vector3(-0.06, -0.02, 0), 8)
			FoodHall.cyl(n, 0.045, 0.035, 0.14, Color("e8453c"), Vector3(0.1, 0.0, 0), 8)
			FoodHall.cyl(n, 0.008, 0.008, 0.1, Color("ffffff"), Vector3(0.11, 0.1, 0), 4)
	return n



# ------------------------------------------------------------------ beach visitors
# Not everybody comes for the cafe: beachgoers walk down from the street past the Boathouse,
# buy something at a stall or the food truck, and have fun on the sand (sunbathing on a towel,
# paddling at the water's edge, beach volleyball, building sandcastles) before heading home.
# states: to_stall (walking up) -> shopping (in a stall's line: BeachBiz._shoppers moves them)
#         -> to_spot (two legs: "hop" 0 = round the stall, 1 = along the back row) -> fun -> leaving
const STREET_IN := Vector3(39.2, 0, 13.0)       # on the pavement, between the Beach Deck and the Food Hall
const LAWN_IN := Vector3(39.2, 0, -12.0)        # past the Boathouse, onto the back lawn
const SAND_GATE := Vector3(43.6, 0, -12.6)      # the way down to the sand, between the Ice Cream Stall and the truck
const BACK_ROW := -22.2                          # visitors cross the beach behind the stalls
const VISITORS_MAX := 18
const STALL_IDS := ["ice_cream_cart", "beach_bar", "surf_rental", "food_truck"]


func _open_stalls() -> Array:
	return STALL_IDS.filter(func(id): return has(id) and _stall_open(id))


func _new_visitor() -> Actor:
	var a := Actor.new()
	a.game = game
	game.extras.add_child(a)
	a.position = STREET_IN + Vector3(randf_range(-0.3, 0.3), 0, 0)
	a.setup_character(game.factory.pick_entry("customers", true))
	a.speed = randf_range(1.6, 2.0)
	return a


func _spawn_visitors(delta: float, h: float, c: float) -> void:
	if h < 9.0 or h > 18.5 or game.factory == null:
		return
	_t_visit -= delta * c
	if _t_visit > 0.0:
		return
	_t_visit = randf_range(5.0, 9.0)
	if _visitors.size() >= VISITORS_MAX:
		return
	var a := _new_visitor()
	var v := {"a": a, "state": "to_stall", "spot": {}, "t": 0.0, "shopped": false, "hop": 0, "from_sand": false}
	_visitors.append(v)
	var stalls := _open_stalls()
	if stalls.size() > 0 and randf() < 0.6:
		v.stall = stalls.pick_random()   # shop first, straight off the lawn
		a.walk([LAWN_IN])
	else:
		_go_to_spot(v, [LAWN_IN, SAND_GATE])


## Walks a visitor to a fresh fun spot: via the given points, then along the back row.
func _go_to_spot(v: Dictionary, via: Array) -> void:
	v.spot = _pick_spot()
	v.state = "to_spot"
	v.hop = 1
	var a: Actor = v.a
	var pts: Array = via.duplicate()
	var last: Vector3 = pts.back() if pts.size() > 0 else a.position
	pts.append(Vector3(last.x, 0, BACK_ROW))
	pts.append(Vector3(v.spot.pos.x, 0, BACK_ROW - 0.4))
	pts.append(v.spot.pos)
	a.set_pose("Idle")
	a.walk(pts)


## Called by the stall line when a visitor has bought: round the side of the stall, then down
## to the sand (the food truck's customers go down through the gate).
func _visitor_bought(a: Actor, id: String) -> void:
	for v in _visitors:
		if v.a != a:
			continue
		v.shopped = true
		if id == "food_truck":
			_go_to_spot(v, [SAND_GATE])
			return
		var p := _stall_pos(id)
		var side := -1.0 if randf() < 0.5 else 1.0
		var x: float = p.x + side * (STALL_HALF[id] + 0.4)
		_go_to_spot(v, [Vector3(x, 0, p.z + 3.0), Vector3(x, 0, p.z - 0.5)])
		return
	a.walk(_exit_route({"id": id, "side": 1.0, "beach": true}))   # (not a visitor after all)


## Somewhere fun on the sand, clear of the stalls, the tower, the pier and other visitors.
func _pick_spot() -> Dictionary:
	var acts := ["sunbathe", "sunbathe", "paddle", "paddle", "volley", "castle"]
	for tries in 12:
		var act: String = acts.pick_random()
		var pos: Vector3
		match act:
			"sunbathe": pos = Vector3(randf_range(-30.0, 60.0), 0, randf_range(-21.6, -25.6))
			"paddle": pos = Vector3(randf_range(-30.0, 60.0), 0, randf_range(-28.6, -29.6))
			"volley":
				var n := _visitors.filter(func(v): return v.spot.get("act", "") == "volley").size()
				if n >= 4:
					continue
				pos = SeasideScenery.VOLLEY_EAST + Vector3([-1.6, 1.6][n % 2], 0, [-1.8, 1.8][(n / 2) % 2])
			"castle":
				pos = Vector3(randf_range(-28.0, 58.0), 0, randf_range(-25.0, -26.5))
		if act != "volley" and not _spot_free(pos):
			continue
		return {"act": act, "pos": pos}
	return {"act": "paddle", "pos": Vector3(randf_range(10.0, 50.0), 0, -29.0)}


func _spot_free(pos: Vector3) -> bool:
	if absf(pos.x - 4.0) < 3.0 and pos.z > -26.5:
		return false   # the lifeguard tower
	if absf(pos.x + 8.0) < 3.0:
		return false   # the pier
	if absf(pos.x - 26.0) < 4.0 and absf(pos.z + 24.6) < 2.0:
		return false   # the sandcastle contest
	var vc: Vector3 = SeasideScenery.VOLLEY_EAST
	if absf(pos.x - vc.x) < 4.5 and absf(pos.z - vc.z) < 3.5:
		return false   # the volleyball court
	for v in _visitors:
		if v.spot.has("pos") and v.spot.pos.distance_to(pos) < 2.4:
			return false
	return true


func _tick_visitors(delta: float) -> void:
	var h: float = game.hour()
	for v in _visitors.duplicate():
		var a = v.a
		if not is_instance_valid(a):
			_drop_visitor(v)
			continue
		if v.state == "shopping":
			if not _shoppers.any(func(s): return s.a == a):
				_go_to_spot(v, [a.position])   # (lost their place: off to the sand)
			continue   # (the stall line moves them)
		a.tick_move(delta)
		match v.state:
			"to_stall":
				if a.is_walking():
					continue
				v.state = "shopping"
				_new_shopper(v.stall, _stall_price(v.stall), a, v.from_sand)
				if not _shoppers.any(func(s): return s.a == a):
					# the line was full: straight down to the sand instead
					_go_to_spot(v, [SAND_GATE] if not v.from_sand else [])
			"to_spot":
				if not a.is_walking():
					_start_fun(v)
			"fun":
				v.t -= delta
				if v.spot.act == "volley":
					v.tb = v.get("tb", 0.0) - delta
					if v.tb <= 0.0:
						v.tb = randf_range(1.2, 2.4)
						a.set_pose("Interact" if randf() < 0.6 else "Idle")
				if v.t <= 0.0 or h > 20.0 or crowd() <= 0.0:
					_end_fun(v)
			"leaving":
				if not a.is_walking():
					_drop_visitor(v)
					a.queue_free()


func _stall_price(id: String) -> int:
	match id:
		"ice_cream_cart": return randi_range(4, 7)
		"beach_bar": return randi_range(6, 10)
		"food_truck": return randi_range(6, 9)
	return 0


func _start_fun(v: Dictionary) -> void:
	var a: Actor = v.a
	v.state = "fun"
	v.t = randf_range(40.0, 80.0)
	match v.spot.act:
		"sunbathe":
			var towel := Node3D.new()
			var cols := [Color("e8453c"), Color("3a88d0"), Color("ffcf3a"), Color("2fa07a"), Color("ff8ab8")]
			FoodHall.box(towel, Vector3(0.95, 0.03, 1.9), cols.pick_random(), Vector3(0, 0.03, 0.2))
			FoodHall.box(towel, Vector3(0.95, 0.032, 0.12), Color("fbf6ea"), Vector3(0, 0.035, -0.5))
			game.extras.add_child(towel)
			towel.position = a.position
			v.towel = towel
			a.face_toward(a.position + Vector3(0, 0, -1))
			a.set_pose("Sit_Floor_Idle")
		"paddle":
			a.face_toward(a.position + Vector3(randf_range(-0.5, 0.5), 0, -1))
			a.set_pose("Idle")
		"volley":
			a.face_toward(SeasideScenery.VOLLEY_EAST)
			a.set_pose("Idle")
		"castle":
			a.face_toward(a.position + Vector3(0, 0, -1))
			a.set_pose("Sit_Floor_Idle")
			var c := Node3D.new()
			var sand := Color("e6c98e")
			FoodHall.box(c, Vector3(0.7, 0.25, 0.7), sand, Vector3(0, 0.12, -0.75))
			FoodHall.cyl(c, 0.14, 0.18, 0.4, sand, Vector3(-0.2, 0.42, -0.75), 8)
			FoodHall.cyl(c, 0.1, 0.13, 0.3, sand, Vector3(0.22, 0.38, -0.7), 8)
			FoodHall.cyl(c, 0.12, 0.09, 0.18, [Color("e8453c"), Color("3a88d0"), Color("ffcf3a")].pick_random(), Vector3(0.55, 0.09, -0.3), 8)
			game.extras.add_child(c)
			c.position = a.position
			v.castle = c
	if randf() < 0.4:
		a.react("heart")


func _end_fun(v: Dictionary) -> void:
	var a: Actor = v.a
	_drop_props(v)
	a.set_pose("Idle")
	if is_instance_valid(a.carried):
		a.carried.queue_free()   # (the treat is finished)
		a.carried = null
	# half of those who haven't bought anything come back up for something; the rest go home
	var stalls := _open_stalls()
	if not v.shopped and stalls.size() > 0 and randf() < 0.5 and game.hour() < 19.5:
		var id: String = stalls.pick_random()
		v.stall = id
		v.state = "to_stall"
		v.from_sand = id != "food_truck"
		var pts := [Vector3(a.position.x, 0, BACK_ROW)]
		if id == "food_truck":
			pts.append_array([Vector3(SAND_GATE.x, 0, BACK_ROW), SAND_GATE])
		else:
			pts.append(Vector3(_stall_pos(id).x, 0, BACK_ROW))
		a.walk(pts)
		return
	v.state = "leaving"
	if randf() < 0.5:
		var dir := -1.0 if a.position.x < 15.0 else 1.0   # off along the beach
		a.walk([Vector3(a.position.x, 0, BACK_ROW - 1.0), Vector3(dir * 80.0, 0, BACK_ROW - 1.0)])
	else:   # back up to the street
		a.walk([Vector3(a.position.x, 0, BACK_ROW), Vector3(SAND_GATE.x, 0, BACK_ROW), SAND_GATE, LAWN_IN, STREET_IN,
			STREET_IN + Vector3(36.0, 0, 0.4)])


func _drop_props(v: Dictionary) -> void:
	for k in ["towel", "castle"]:
		if is_instance_valid(v.get(k)):
			v[k].queue_free()
		v.erase(k)


func _drop_visitor(v: Dictionary) -> void:
	_drop_props(v)
	_visitors.erase(v)
