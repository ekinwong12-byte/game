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
	if has("ice_cream_cart"):
		_t_cart -= delta * c
		if _t_cart <= 0.0:
			_t_cart = randf_range(14.0, 22.0)
			_earn(randi_range(4, 7), CART_POS + Vector3(0, 4.9, 1.0), tr("+ ice cream $%d"), Color("ffd3e8"))
	if has("beach_bar") and h >= 11.0:
		_t_bar -= delta * c * (2.0 if h >= SUNSET_FROM and h < SUNSET_TO else 1.0)
		if _t_bar <= 0.0:
			_t_bar = randf_range(12.0, 18.0)
			_earn(randi_range(6, 10), BAR_POS + Vector3(0, 4.9, 1.0), tr("+ drinks $%d"), Color("c9f2ff"))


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
const CART_POS := Vector3(-5.2, 0, -17.4)
const BAR_POS := Vector3(20.0, 0, -18.6)
const SURF_POS := Vector3(7.0, 0, -18.0)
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
	return _stall(b, "ice_cream_cart", CART_POS, Vector3(-1.2, 0.16, 1.45))


func _bar(b: Node3D) -> Array:
	return _stall(b, "beach_bar", BAR_POS, Vector3(-0.25, 0.0, 1.75))


func _surf_hut(b: Node3D) -> Array:
	return _stall(b, "surf_rental", SURF_POS, Vector3(-1.1, 0.0, 1.7))


func _stall(b: Node3D, id: String, pos: Vector3, guest_at: Vector3) -> Array:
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
	for who in [["vendor", "waitstaff", Vector3(0.2, 0.16, -0.45), 0.0], ["guest", "customers", guest_at, PI]]:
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


## Vendors work from 9:00 to 22:00; a beachgoer waits at each counter while the stall is selling
## (not in the rain, and the Beach Stall opens at 11:00).
func _update_stall_people() -> void:
	if game == null or game.weather == null:
		return
	var h: float = game.hour()
	var c := crowd()
	for key in _stall_people:
		var a = _stall_people[key]
		if not is_instance_valid(a):
			continue
		var open := h >= 9.0 and h <= 21.5
		if key.ends_with("_guest"):
			open = open and c > 0.0 and (h >= 11.0 or not key.begins_with("stall_beach_bar"))
		a.visible = open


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
