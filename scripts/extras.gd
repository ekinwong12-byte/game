class_name Extras
extends Node
## The second batch of upgrades and the back-lot expansions:
## queue benches, backup generator, herb garden, loyalty cards, valet parking, seasonal
## decorations, dessert case, food truck, catering contracts, gift shop, staff break room, head
## waiter; the Car Park, Bakery and Kitchen Wing behind the restaurant, the second restaurant
## across the street and the Michelin star challenge.

const WING_X := [1.4, 3.6, 5.8, 8.0]     # Kitchen Wing stoves, in a room behind the kitchen
const WING_Z := -14.2
const HATCH_Z := -11.35                 # wing cooks pass plates through a hatch in the wall
const CAR_PARK := Rect2(13.0, -15.6, 18.0, 4.8)
## The Seaside Cafe's Beach Parking is on the east lawn, so the strip behind the cafe stays open
## as a promenade in front of the beach stalls.
const SEA_CAR_PARK := Rect2(41.5, -10.2, 18.0, 4.8)


func car_park() -> Rect2:
	return SEA_CAR_PARK if game.seaside() else CAR_PARK
const WING := Rect2(0.0, -16.0, 12.0, 6.0)   # its door is at the east end of the stove line

var game
var _nodes := {}             # id -> built nodes
var _people := {}            # id -> Actor (baker, valet, head waiter)
var _season_built := ""
var contract := {}           # today's catering offer / job
var _offer_panel: Control


func setup(g) -> void:
	game = g


func has(id: String) -> bool:
	return id in game.upgrades


func has_exp(id: String) -> bool:
	return id in game.expansions


# ------------------------------------------------------------------ numbers
func max_queue() -> int:
	return 3 + 2 * game.station_level("queue_benches")


## Where the i-th waiting party stands: along the front path, then down the path to the street
## (in two lines) when the benches let the queue grow longer.
func queue_spot(pi: int, mi: int) -> Vector3:
	if pi < 3:
		return game.DOOR_OUT + Vector3(1.4 + pi * 3.2 + (mi % 2) * 1.1, 0, -0.55 + (mi / 2) * 1.1)
	var k := pi - 3
	var x := 23.55 if k % 2 == 0 else 25.45
	return Vector3(x + (mi % 2) * 0.8 - 0.4, 0, 6.0 + (k / 2) * 2.3 + (mi / 2) * 0.9)


func spawn_mult() -> float:
	var m := 1.0
	if has("loyalty_cards"):
		m *= 0.93
	if has_exp("car_park"):
		m *= 0.92
	if michelin_won():
		m *= 0.85
	return m


func vip_bonus() -> float:
	return 0.05 if has("valet") else 0.0


func price_mult() -> float:
	return 1.1 if michelin_won() else 1.0


func groceries_mult() -> float:
	return 0.85 if has("herb_garden") else 1.0


func cook_mult(dish: String) -> float:
	return 0.7 if has_exp("bakery") and Kitchen.group_of(dish) == "sweets" else 1.0


## Returning guests (already in the Guestbook) tip a little more with loyalty cards.
func tip_mult(m) -> float:
	var t := 1.0
	if has("loyalty_cards") and game.guestbook.has(m.data.get("id", "")):
		t *= 1.08
	var z: String = game.zones.zone_of(m.global_position)
	if z == "rooftop" and game.hour() >= 18.0:
		t *= 1.15     # sunset on the rooftop
	if z == "pier":
		t *= 1.2      # dinner over the waves
	return t


func wages() -> int:
	return 35 if has("head_waiter") else 0


func staff_xp_bonus() -> bool:
	return has("break_room") and randf() < 0.3


func waiter_speed_mult() -> float:
	return 1.12 if has("head_waiter") else 1.0


func order_time_mult() -> float:
	return 0.7 if has("head_waiter") else 1.0


# ------------------------------------------------------------------ every frame
func tick(_delta: float) -> void:
	_tick_baker(_delta)
	if not contract.is_empty() and contract.get("accepted", false):
		_tick_contract()
	if has("michelin_challenge"):
		_tick_michelin()


# ------------------------------------------------------------------ after a meal
## Desserts to go and souvenirs: some parties buy something on the way out.
func after_meal(p) -> void:
	if p.tag == "takeaway":
		return
	var where: Vector3 = p.leader().global_position + Vector3(0, 2.9, 0)
	if has("dessert_case") and randf() < 0.35:
		var cake := randi_range(6, 10) * ceili(p.size() / 2.0) + (3 if has_exp("bakery") else 0)
		_earn(cake)
		game.popup_text(where, tr("+ cake $%d") % cake, Color("ffd3e8"), 0.55)
	elif has("gift_shop") and randf() < 0.2:
		_earn(8)
		game.popup_text(where, tr("+ souvenir $8"), Color("c9f2b4"), 0.55)


func _earn(amount: int) -> void:
	game.money += amount
	game.today.other = int(game.today.get("other", 0)) + amount


## At closing time: the food truck and the second restaurant send in the day's takings.
func end_of_day() -> Array:
	var lines: Array = []
	if has("food_truck"):
		var t := int((60 + 35 * game.rating + 4 * game.unlocked.size()) * price_mult())
		_earn(t)
		lines.append([tr("Food truck"), "$%d" % t])
	if not contract.is_empty() and contract.get("accepted", false) and contract.state == "open":
		_contract_failed()
	contract = {}
	return lines


# ------------------------------------------------------------------ catering
## Each morning there may be a catering offer: cook N of a dish by a set hour for a fee.
func new_day() -> void:
	if is_instance_valid(_offer_panel):
		_offer_panel.queue_free()
	contract = {}
	if not has("catering") or game.unlocked.is_empty():
		return
	var dish: String = game.unlocked.pick_random()
	var n := randi_range(6, 12)
	var due := float(randi_range(14, 18))
	contract = {"dish": dish, "n": n, "due": due, "reward": int(game.DISHES[dish].price * n * 1.7),
		"done": 0, "state": "offered", "accepted": false, "tickets": []}


func show_offer() -> void:
	if contract.is_empty() or contract.state != "offered" or is_instance_valid(_offer_panel):
		return
	var panel := PanelContainer.new()
	var sb: StyleBoxFlat = game._style(Color(0.1, 0.08, 0.07, 0.96), 18, Color("e0a84a"))
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_top = 150
	game.hud.add_child(panel)
	_offer_panel = panel
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	var t: Label = game._label(tr("Catering order"), 18, game.UI_ACCENT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var body: Label = game._label(tr("%d x %s by %02d:00 for $%d") % [contract.n, tr(game.DISHES[contract.dish].name), int(contract.due), contract.reward], 16, game.UI_TEXT)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(body)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	var yes: Button = game._button(tr("Accept"), Vector2(130, 42))
	yes.pressed.connect(func():
		accept_contract()
		panel.queue_free())
	var no: Button = game._button(tr("Decline"), Vector2(130, 42))
	no.pressed.connect(func():
		contract = {}
		panel.queue_free())
	row.add_child(yes)
	row.add_child(no)
	Visuals.pop_in(panel)


func accept_contract() -> void:
	if contract.is_empty():
		return
	contract.accepted = true
	contract.state = "open"
	contract.start = game.hour()
	for i in contract.n:
		var t := Dining.Ticket.new()
		t.dining = game.dining
		t.dish = contract.dish
		t.drain = 0.0
		t.party.tag = "catering"
		t.seat = {"stand_waiter": Dining.DELIVERY_HANDOFF, "food_pos": Dining.DELIVERY_HANDOFF + Vector3(0, 1, 0)}
		game.dining.add_child(t)
		t.position = Dining.DELIVERY_HANDOFF
		contract.tickets.append(t)
		game.orders.append({"customer": t, "dish": t.dish})
	game.show_toast(tr("Catering accepted: the kitchen fits it in between guests"), 2.5)


func _tick_contract() -> void:
	if contract.state != "open":
		return
	var h: float = game.hour()
	var span := maxf(contract.due - contract.start, 0.5)
	for t in contract.tickets:
		if is_instance_valid(t) and t.state == "waiting_food":
			# urgency grows as the deadline nears (guests come first until then)
			t.patience = clampf((contract.due - h) / span, 0.0, 1.0) + 0.3
	if h >= contract.due:
		_contract_failed()


func catering_done(t) -> void:
	contract.done = int(contract.get("done", 0)) + 1
	game.popup_text(Dining.DELIVERY_HANDOFF + Vector3(0, 2.6, 0), tr("Catering %d/%d") % [contract.done, contract.n], Color("9be7ff"), 0.55)
	t.queue_free()
	if contract.done >= contract.n and contract.state == "open":
		contract.state = "done"
		_earn(contract.reward)
		game.add_xp(20)
		game.event_banner(tr("Catering delivered on time! +$%d") % contract.reward, "coin")


func _contract_failed() -> void:
	contract.state = "failed"
	for t in contract.tickets:
		if is_instance_valid(t):
			t.state = "done"
			t.queue_free()
	game.add_buzz(-0.05)
	game.event_banner(tr("The catering order wasn't ready in time. The client is unhappy."))


# ------------------------------------------------------------------ Michelin challenge
## Three secret inspectors over the next ten days. Each wants quick service (over half their
## patience left) and a three-star dish. Pass all three: a Michelin star for good.
func michelin_won() -> bool:
	return bool(game.stats.get("michelin", false))


func start_michelin() -> void:
	var days: Array = []
	while days.size() < 3:
		var d: int = game.day + randi_range(1, 10)
		if not d in days:
			days.append(d)
	days.sort()
	game.stats["michelin_visits"] = days.map(func(d): return {"day": d, "hour": randf_range(11.0, 20.0), "result": ""})
	game.event_banner(tr("The Michelin guide has been invited. Three secret inspectors will visit in the next ten days!"))


func _tick_michelin() -> void:
	if michelin_won():
		return
	var visits: Array = game.stats.get("michelin_visits", [])
	for v in visits:
		if v.result == "" and int(v.day) == game.day and game.hour() >= float(v.hour):
			v.result = "visiting"
			var p = game.spawn_party(1, false)
			p.tag = "inspector"
	# a day that went by without the visit (closed, loaded later): it happens tomorrow
	for v in visits:
		if v.result == "" and int(v.day) < game.day:
			v.day = game.day


func inspector_judged(p, passed: bool) -> void:
	var visits: Array = game.stats.get("michelin_visits", [])
	for v in visits:
		if v.result == "visiting":
			v.result = "pass" if passed else "fail"
			break
	if visits.any(func(v): return v.result == "fail"):
		game.stats.erase("michelin_visits")
		game.upgrades.erase("michelin_challenge")
		game.event_banner(tr("A Michelin inspector was not impressed. You can invite them again from Upgrades."))
	elif not visits.is_empty() and visits.all(func(v): return v.result == "pass"):
		game.stats["michelin"] = true
		game.stats.erase("michelin_visits")
		game.add_buzz(0.3)
		game.add_xp(200)
		game.event_banner(tr("You've earned a MICHELIN STAR! Prices +10%, and guests come from far and wide."), "jingle_judges")
		build("michelin_star")


func michelin_progress() -> String:
	var visits: Array = game.stats.get("michelin_visits", [])
	if visits.is_empty():
		return ""
	return tr("Michelin inspectors: %d of 3 impressed") % visits.filter(func(v): return v.result == "pass").size()


# ------------------------------------------------------------------ Kitchen Wing
func wing_slots() -> int:
	return WING_X.size() if has_exp("kitchen_wing") else 0


# ------------------------------------------------------------------ buildings and props
## Expansions (upgrades are built by Main._build_upgrade).
func build_all() -> void:
	for id in ["car_park", "bakery", "kitchen_wing", "franchise"]:
		if has_exp(id):
			build(id)
	if michelin_won():
		build("michelin_star")


func build(id: String) -> void:
	for n in _nodes.get(id, []):
		if is_instance_valid(n):
			n.queue_free()
	var root := Node3D.new()
	game.add_child(root)
	_nodes[id] = [root]
	game.style_area = id
	match id:
		"queue_benches":
			var lv: int = game.station_level("queue_benches")
			var spots := [Vector3(16.4, 0, 5.4), Vector3(19.6, 0, 5.4)]
			if lv >= 2:
				spots.append_array([Vector3(22.6, 0, 6.8), Vector3(22.6, 0, 9.0)])
			if lv >= 3:
				spots.append_array([Vector3(26.4, 0, 6.8), Vector3(26.4, 0, 9.0)])
			for p in spots:
				_bench(root, p, absf(p.x - 22.6) < 0.1 or absf(p.x - 26.4) < 0.1)
		"generator":   # outside the kitchen's east wall
			var g := _box(root, Vector3(0.9, 1.1, 1.4), Color("e0b030"), Vector3(12.85, 0.55, -8.0))
			_box(root, Vector3(0.15, 0.7, 0.15), Color("444444"), Vector3(12.85, 1.45, -7.6))
			_sign(root, tr("Generator"), g.position + Vector3(0, 1.3, 0), Color("fff1c9"))
		"herb_garden":
			for i in 3:
				var bed := Vector3(-16.5 + i * 2.2, 0, -18.2)   # behind the Bakery
				_box(root, Vector3(1.8, 0.45, 1.0), Color("7a4f2e"), bed + Vector3(0, 0.22, 0))
				for k in 6:
					var leaf := MeshInstance3D.new()
					var sm := SphereMesh.new()
					sm.radius = 0.16
					sm.height = 0.3
					var mat := StandardMaterial3D.new()
					mat.albedo_color = Color("4f9a45").lightened(randf() * 0.2)
					sm.material = mat
					leaf.mesh = sm
					root.add_child(leaf)
					leaf.position = bed + Vector3(-0.65 + (k % 3) * 0.65, 0.55, -0.2 + (k / 3) * 0.4)
			_sign(root, tr(game.up_info("herb_garden").name), Vector3(-14.3, 1.6, -12.6), Color("e6ffd9"))
		"valet":
			_box(root, Vector3(0.7, 1.1, 0.5), Color("2d3a33"), Vector3(22.3, 0.55, 10.2))
			_sign(root, tr("Shuttle") if game.seaside() else tr("Valet"), Vector3(22.3, 1.7, 10.2), Color("fff1c9"))
			_person(id, "waitstaff", Vector3(22.3, 0, 9.4), 0.0)
		"seasonal_decor":
			_build_season(root)
		"dessert_case":
			var case_n: Node3D = Art.model("french_macaron_case")
			root.add_child(case_n)
			case_n.position = Vector3(12.7, 0, -1.6)
			case_n.rotation.y = PI / 2
			_sign(root, tr("Cakes"), Vector3(12.9, 2.0, -1.6), Color("ffd3e8"))
		"food_truck":
			_food_truck(root)
		"gift_shop":
			if game.seaside():
				# the Seaside Cafe's front yard is the path down to the Beach Deck: its gift shop
				# is a little thatched kiosk on the quiet lawn behind the front path instead
				var kiosk := FoodHall.node(root, Vector3(16.4, 0, -0.9))
				BeachStalls.gift(kiosk)
				FoodHall.bake(kiosk)
				_sign(root, tr(game.up_info("gift_shop").name), Vector3(16.4, 3.5, -0.4), Color("fff1c9"))
			else:
				var shelf: Node3D = Decor._furniture(game, "shelf_B_small_decorated", Vector3.ZERO, PI, 1.0)
				shelf.reparent(root, false)
				shelf.position = Vector3(21.9, 0, 6.9)
				_sign(root, tr("Gift Shop"), Vector3(21.9, 2.2, 6.9), Color("fff1c9"))
		"break_room":
			var couch: Node3D = Decor._furniture(game, "couch_pillows", Vector3.ZERO, 0.0, 1.0)
			couch.reparent(root, false)
			couch.position = Vector3(-19.5, 0, -13.2)
			var tb: Node3D = Decor._furniture(game, "table_low", Vector3.ZERO, 0.0, 0.7)
			tb.reparent(root, false)
			tb.position = Vector3(-19.5, 0, -11.8)
			_sign(root, tr("Staff Room"), Vector3(-19.5, 2.0, -13.0), Color("fff1c9"))
		"head_waiter":
			_person(id, "waitstaff", Vector3(10.6, 0, 5.95), -PI / 2)
		"car_park":
			var r := car_park()
			_box(root, Vector3(r.size.x, 0.04, r.size.y), Color("55585c"), Vector3(r.get_center().x, 0.02, r.get_center().y))
			for i in 7:
				_box(root, Vector3(0.1, 0.05, 2.2), Color("f2f2f2"), Vector3(r.position.x + 1.0 + i * 2.6, 0.05, r.position.y + 1.3))
			if game.neighborhood:
				for i in 4:
					var car: Node3D = game.neighborhood._city(Neighborhood.CAR_MODELS[i % Neighborhood.CAR_MODELS.size()],
						Vector3(r.position.x + 2.3 + i * 5.2, 0.25, r.position.y + 1.3), PI / 2)
					car.reparent(root)
			_sign(root, game.exp_name("car_park"), Vector3(r.position.x + 0.8, 2.0, r.end.y), Color("e9f4ff"))
			_hide_props(r)
		"bakery":
			var b := bakery_rect()
			_room(root, b)
			var oven: Node3D = game.make_model("oven")
			root.add_child(oven)
			oven.position = Vector3(b.position.x + 1.4, 0, b.position.y + 0.8)
			var shelf: Node3D = Art.model("italian_pasta_shelf")
			root.add_child(shelf)
			shelf.position = Vector3(b.end.x - 1.5, 0, b.position.y + 0.7)
			for i in 2:   # a floury work counter and a cake display by the door
				var c: Node3D = game.make_model("kitchencounter_straight_A_decorated" if i == 0 else "kitchencounter_straight_A")
				root.add_child(c)
				c.position = Vector3(b.position.x + 0.75, 0, b.position.y + 3.0 + i * 2.0)
				c.rotation.y = -PI / 2
			_box(root, Vector3(1.6, 0.9, 0.7), Color("8a5a35"), Vector3(b.end.x - 1.4, 0.45, b.end.y - 1.5))
			_box(root, Vector3(1.5, 0.35, 0.6), Color(0.85, 0.95, 1.0, 1.0), Vector3(b.end.x - 1.4, 1.08, b.end.y - 1.5))
			for k in 3:
				_box(root, Vector3(0.3, 0.18, 0.3), [Color("f4c6d6"), Color("6b3a22"), Color("fff1c9")][k], Vector3(b.end.x - 1.9 + k * 0.5, 1.0, b.end.y - 1.5))
			_lamp(root, Vector3(b.get_center().x, 3.2, b.get_center().y))
			_sign(root, game.exp_name("bakery") if game.seaside() else tr("Bakery"), Vector3(b.get_center().x, 3.4, b.position.y + 0.3), Color("ffe6c4"))
			_person(id, "chefs", Vector3(b.position.x + 1.4, 0, b.position.y + 2.0), PI)
			_baker_t = randf_range(6.0, 12.0)
			_hide_props(b.grow(0.6))
		"kitchen_wing":
			_room(root, WING)
			_sign(root, game.exp_name("kitchen_wing"), Vector3(WING.get_center().x, 3.4, WING.position.y + 0.3), Color("fff1c9"))
			for x in WING_X:
				var stove: Node3D = game.make_model("stove_multi")                              # a stove per wing cook
				root.add_child(stove)
				stove.position = Vector3(x, 0, WING_Z)
			for x in hatch_xs():   # pass-through counters behind the serving hatches
				_box(root, Vector3(3.4, 0.9, 0.6), Color("b9bec6"), Vector3(x, 0.45, -10.8))
				_box(root, Vector3(3.4, 0.06, 0.7), Color("e6e8ec"), Vector3(x, 0.93, -10.8))
			# the wash-up moves in here, out of the kitchen doorway's way
			var sink: Node3D = game.make_model("kitchencounter_sink")
			root.add_child(sink)
			sink.position = Vector3(10.4, 0, WING.position.y + 1.25)
			var fridge: Node3D = game.make_model("fridge_A")
			root.add_child(fridge)
			fridge.position = Vector3(WING.end.x - 0.7, 0, -12.4)
			fridge.rotation.y = -PI / 2
			for lx in [WING.position.x + 2.5, WING.end.x - 2.5]:
				_lamp(root, Vector3(lx, 3.2, WING.get_center().y))
			_hide_props(WING.grow(0.6))
		"franchise":
			_sign(root, tr("%s 2") % game.shown_name(), Vector3(-2.0, 4.6, 25.3), Color("ffd34d"))
			_box(root, Vector3(5.0, 0.15, 1.2), Color("d9433a"), Vector3(-2.0, 3.6, 25.2))
		"michelin_star":
			_sign(root, "★ Michelin ★", Vector3(13.2, 4.5, 4.0), Color("ff4f4f"))


## A room out back, built like the kitchen: tiled floor and walls in the restaurant's wall style.
## Its front is the kitchen's own back wall, which gets a doorway (see back_wall_piece).
func _room(root: Node3D, r: Rect2) -> void:
	game.style_floor(root, r, true)
	game.style_wall(root, Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y))
	game.style_wall(root, Vector3(r.position.x, 0, r.end.y), Vector3(r.position.x, 0, r.position.y), 1.0, ["wall_window_open"])
	game.style_wall(root, Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), 1.0, ["", "wall_window_open"])
	for p in [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y)]:
		var pil: Node3D = game.make_model("pillar_B")
		root.add_child(pil)
		pil.position = p
		pil.scale = Vector3.ONE * 0.9
		game._style_wall_meshes(pil)


func _lamp(root: Node3D, at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color("ffe2b8")
	l.light_energy = 0.8
	l.omni_range = 6.0
	root.add_child(l)
	l.position = at


## Centres of the kitchen back-wall pieces that open onto a back room.
func _openings(r: Rect2) -> Array:
	var out := []
	var x: float = game.min_x + 2.0
	while x < 12.0:
		if x >= r.position.x + 1.9 and x <= r.end.x - 1.9:
			out.append(x)
		x += 4.0
	return out


## The Bakery sits behind the west end of the kitchen, so its door misses the stove line.
func bakery_rect() -> Rect2:
	return Rect2(game.min_x, -16.0, 8.0, 6.0)


## The doorways in the kitchen's back wall: at the ends of the stove line, where nothing stands.
func wing_door_x() -> float:
	var o := _openings(WING)
	return o[-1] if not o.is_empty() else 10.0


func bakery_door_x() -> float:
	return bakery_rect().position.x + 2.0


## Where the Kitchen Wing passes plates through to the kitchen (the hatches beside its door).
func hatch_xs() -> Array:
	var o := _openings(WING)
	return o.slice(0, o.size() - 1)


## A wing cook's walk from their stove through the door to the pass at x (and back, reversed).
func wing_route(pass_x: float) -> Array:
	var d := wing_door_x() - 0.2
	return [Vector3(d, 0, -11.6), Vector3(d, 0, -9.3), Vector3(d, 0, -6.4), Vector3(pass_x, 0, game.PASS_Z - 1.45)]


func wing_route_home(home: Vector3) -> Array:
	var d := wing_door_x() - 0.2
	return [Vector3(d, 0, -6.4), Vector3(d, 0, -9.3), Vector3(d, 0, -11.6), home]


## Which piece the kitchen's back wall has at x: a doorway (and serving hatches) where the
## Kitchen Wing and the Bakery join on, a plain wall elsewhere.
func back_wall_piece(x: float) -> String:
	if has_exp("kitchen_wing") and x in _openings(WING):
		return "wall_doorway" if is_equal_approx(x, wing_door_x()) else "wall_orderwindow"
	if has_exp("bakery") and x in _openings(bakery_rect()):
		return "wall_doorway" if is_equal_approx(x, bakery_door_x()) else "wall_window_open"
	return "wall"


## Now and then the baker carries a tray of cakes through the door into the kitchen.
var _baker_t := 0.0
var _baker_state := ""


func _tick_baker(delta: float) -> void:
	var a: Actor = _people.get("bakery")
	if not is_instance_valid(a):
		return
	a.tick_move(delta)
	if a.is_walking():
		return
	var b := bakery_rect()
	var home := Vector3(b.position.x + 1.4, 0, b.position.y + 2.0)
	var d := bakery_door_x()
	match _baker_state:
		"":
			_baker_t -= delta
			if _baker_t <= 0.0 and game.hour() < 22.0:
				var tray := Node3D.new()
				tray.add_child(Outfits._part(Outfits._box(0.5, 0.04, 0.35), Color("c9ccd1"), Vector3.ZERO))
				for k in 3:
					tray.add_child(Outfits._part(Outfits._box(0.13, 0.1, 0.13), [Color("f4c6d6"), Color("6b3a22"), Color("fff1c9")][k], Vector3(-0.15 + k * 0.15, 0.07, 0)))
				a.carry(tray)
				a.walk([Vector3(d, 0, -11.6), Vector3(d, 0, -9.3), Vector3(d, 0, -7.6)])
				_baker_state = "out"
		"out":
			var t := a.drop()
			if t:
				t.queue_free()
			a.walk([Vector3(d, 0, -9.3), Vector3(d, 0, -11.6), home])
			_baker_state = "back"
		"back":
			a.rotation.y = PI
			a.set_pose("Interact")
			_baker_state = ""
			_baker_t = randf_range(25.0, 40.0)


## A retro food truck parked on the street, serving hatch toward the pavement (+z): cream top,
## red body, rounded roof with an AC unit and a glowing sign, striped awning over the hatch with
## food on the counter and a cook inside, painted burger and drink on the side, chrome trim,
## headlights and a warm glow under it; a menu board beside it.
func _food_truck(root: Node3D) -> void:
	var t := Node3D.new()
	root.add_child(t)
	t.position = Vector3(31.5, 0, 13.1)
	if game.seaside():
		# the Beach Food Truck parks on the seafront past the Beach Parking instead of on the
		# street in front of the Beach Deck
		t.position = BeachBiz.TRUCK_POS
	var red := Sarawak._col(Color("c8322c"), true, 0.4)
	var cream := Sarawak._col(Color("f4e6cc"), true, 0.45)
	var chrome := Sarawak._col(Color("d8dde2"), true, 0.15)
	var tyre := Sarawak._col(Color("1e1e20"))
	var glass := Sarawak._col(Color("2c3a48"), true, 0.1)
	var L := 4.8
	var W := 2.0
	Sarawak._mesh(t, Sarawak._box(L, 0.9, W), red, Vector3(0, 0.85, 0))            # lower body
	# the box, built round an open serving hatch (x -1.8..0.7) so the cook can be seen inside
	Sarawak._mesh(t, Sarawak._box(L - 0.6, 1.05, 1.15), cream, Vector3(-0.3, 1.82, -0.4))
	Sarawak._mesh(t, Sarawak._box(0.6, 1.05, 0.8), cream, Vector3(-2.1, 1.82, 0.58))
	Sarawak._mesh(t, Sarawak._box(1.1, 1.05, 0.8), cream, Vector3(1.25, 1.82, 0.58))
	Sarawak._mesh(t, Sarawak._box(2.5, 0.12, 0.8), cream, Vector3(-0.55, 2.29, 0.58))
	Sarawak._mesh(t, Sarawak._box(2.5, 0.9, 0.02), Sarawak._col(Color("4a3a30")), Vector3(-0.55, 1.8, 0.18))   # inside
	for k in 3:   # a shelf of jars and a hot plate inside
		Sarawak._mesh(t, Sarawak._cyl(0.08, 0.08, 0.18, 8), Sarawak._col([Color("e8b84a"), Color("c8322c"), Color("7cc25a")][k]), Vector3(-1.5 + k * 0.25, 2.05, 0.26))
	Sarawak._mesh(t, Sarawak._box(0.7, 0.05, 0.3), Sarawak._col(Color("2a2a2c")), Vector3(0.2, 1.5, 0.35))
	Sarawak._mesh(t, Sarawak._box(L, 0.08, W + 0.02), Sarawak._col(Color("f4e6cc")), Vector3(0, 1.32, 0))   # trim line
	var roof := Sarawak._mesh(t, Sarawak._cyl(W * 0.5, W * 0.5, L - 0.6, 20), cream, Vector3(-0.3, 2.34, 0), Vector3(0, 0, PI / 2))
	roof.scale = Vector3(1, 1, 1)
	roof.scale.x = 0.3   # (a flattened half-round roof)
	Sarawak._mesh(t, Sarawak._box(L - 0.56, 0.1, W + 0.02), red, Vector3(-0.3, 2.38, 0))   # red trim round the top
	Sarawak._mesh(t, Sarawak._box(L - 0.8, 0.06, 0.06), chrome, Vector3(-0.3, 2.62, W * 0.5 - 0.25))   # roof rails
	Sarawak._mesh(t, Sarawak._box(L - 0.8, 0.06, 0.06), chrome, Vector3(-0.3, 2.62, -W * 0.5 + 0.25))
	# the cab with a sloped windscreen at +x
	Sarawak._mesh(t, Sarawak._box(0.9, 0.85, W - 0.04), cream, Vector3(L * 0.5 - 0.45, 1.72, 0))
	Sarawak._mesh(t, Sarawak._box(0.05, 0.62, W - 0.3), glass, Vector3(L * 0.5 + 0.02, 1.75, 0), Vector3(0, 0, 0.25))
	Sarawak._mesh(t, Sarawak._box(0.7, 0.5, 0.03), glass, Vector3(L * 0.5 - 0.5, 1.78, W * 0.5 + 0.01))
	for hz in [-0.65, 0.65]:
		Sarawak._mesh(t, Sarawak._cyl(0.12, 0.12, 0.05, 12), Zones._glow_mat(Color("fff6d8"), 1.5), Vector3(L * 0.5 + 0.02, 0.95, hz), Vector3(0, 0, PI / 2))
	for bx in [-L * 0.5 - 0.04, L * 0.5 + 0.04]:
		Sarawak._mesh(t, Sarawak._box(0.1, 0.14, W + 0.1), chrome, Vector3(bx, 0.5, 0))
	for wx in [-1.5, 1.45]:
		for wz in [-W * 0.5, W * 0.5]:
			Sarawak._mesh(t, Sarawak._cyl(0.38, 0.38, 0.26, 16), tyre, Vector3(wx, 0.38, wz), Vector3(PI / 2, 0, 0))
			Sarawak._mesh(t, Sarawak._cyl(0.2, 0.2, 0.28, 12), chrome, Vector3(wx, 0.38, wz), Vector3(PI / 2, 0, 0))
	# the serving hatch: dark interior, counter with food and drinks, striped awning, cook
	var hx := -0.55
	Sarawak._mesh(t, Sarawak._box(2.7, 0.06, 0.45), Sarawak._col(Color("6a4024")), Vector3(hx, 1.36, W * 0.5 + 0.2))
	var foods := [Color("d9902e"), Color("e8b84a"), Color("c8322c"), Color("ffb020"), Color("f2d06a"), Color("ff8a3a")]
	for k in 6:
		var fx := hx - 1.1 + k * 0.44
		if k % 2 == 0:   # a burger: bun, patty, cheese, bun
			Sarawak._mesh(t, Sarawak._cyl(0.11, 0.11, 0.05, 10), Sarawak._col(Color("d9902e")), Vector3(fx, 1.42, W * 0.5 + 0.22))
			Sarawak._mesh(t, Sarawak._cyl(0.115, 0.115, 0.035, 10), Sarawak._col(Color("5a2e18")), Vector3(fx, 1.46, W * 0.5 + 0.22))
			Sarawak._mesh(t, Sarawak._box(0.2, 0.015, 0.2), Sarawak._col(Color("ffc93a")), Vector3(fx, 1.485, W * 0.5 + 0.22), Vector3(0, 0.6, 0))
			Sarawak._mesh(t, Sarawak._ball(0.11, 10), Sarawak._col(Color("e0a040")), Vector3(fx, 1.5, W * 0.5 + 0.22), Vector3.ZERO, Vector3(1, 0.5, 1))
		else:   # a drink cup with a straw
			Sarawak._mesh(t, Sarawak._cyl(0.07, 0.055, 0.22, 10), Sarawak._col(foods[k], true, 0.2), Vector3(fx, 1.5, W * 0.5 + 0.22))
			Sarawak._mesh(t, Sarawak._box(0.02, 0.18, 0.02), Sarawak._col(Color("ffffff")), Vector3(fx + 0.02, 1.66, W * 0.5 + 0.22), Vector3(0, 0, 0.2))
	Sarawak._mesh(t, Sarawak._cyl(0.035, 0.035, 0.18, 8), Sarawak._col(Color("d02020")), Vector3(hx + 1.15, 1.48, W * 0.5 + 0.05))   # ketchup
	Sarawak._mesh(t, Sarawak._cyl(0.035, 0.035, 0.18, 8), Sarawak._col(Color("f0c020")), Vector3(hx + 1.25, 1.48, W * 0.5 + 0.05))   # mustard
	for k in 9:
		Sarawak._mesh(t, Sarawak._box(2.8 / 9.0, 0.04, 0.55), Sarawak._col(Color("d43a30") if k % 2 == 0 else Color("fff4e6"), false),
			Vector3(hx - 1.4 + (k + 0.5) * 2.8 / 9.0, 2.33, W * 0.5 + 0.26), Vector3(0.45, 0, 0))
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color("ffe3a0")
	lamp.emission_enabled = true
	lamp.emission = Color("ffc060")
	lamp.emission_energy_multiplier = 2.2
	for k in 3:
		Sarawak._mesh(t, Sarawak._ball(0.06, 8), lamp, Vector3(hx - 0.9 + k * 0.9, 2.16, W * 0.5 + 0.1))
	_person("food_truck_cook", "chefs", t.position + t.basis * Vector3(hx, 0.25, 0.5), t.rotation.y)
	_people["food_truck_cook"].scale = Vector3.ONE * 0.8   # (fits under the roof, hat and all)
	# painted burger and drink on the side, under the hatch
	var bz := W * 0.5 + 0.015
	Sarawak._mesh(t, Sarawak._cyl(0.2, 0.2, 0.02, 14), Sarawak._col(Color("fff4e6")), Vector3(hx - 0.5, 0.95, bz), Vector3(PI / 2, 0, 0), Vector3(1, 1, 0.55))
	Sarawak._mesh(t, Sarawak._box(0.38, 0.05, 0.02), Sarawak._col(Color("fff4e6")), Vector3(hx - 0.5, 0.8, bz))
	Sarawak._mesh(t, Sarawak._box(0.34, 0.05, 0.02), Sarawak._col(Color("fff4e6")), Vector3(hx - 0.5, 0.72, bz))
	Sarawak._mesh(t, Sarawak._box(0.2, 0.32, 0.02), Sarawak._col(Color("fff4e6")), Vector3(hx + 0.4, 0.8, bz))
	Sarawak._mesh(t, Sarawak._box(0.03, 0.18, 0.02), Sarawak._col(Color("fff4e6")), Vector3(hx + 0.45, 1.03, bz), Vector3(0, 0, -0.3))
	# roof: AC unit and the glowing sign with a burger
	Sarawak._mesh(t, Sarawak._box(0.9, 0.3, 0.8), Sarawak._col(Color("e8e8e6")), Vector3(-1.7, 2.62, -0.2))
	for k in 5:
		Sarawak._mesh(t, Sarawak._box(0.8, 0.02, 0.03), Sarawak._col(Color("9aa0a6")), Vector3(-1.7, 2.66 + 0.0 * k, -0.55 + k * 0.14))
	var board := Node3D.new()
	t.add_child(board)
	board.position = Vector3(0.1, 2.95, 0.35)
	board.rotation.x = -0.25
	Sarawak._mesh(board, Sarawak._box(2.6, 0.62, 0.1), Sarawak._col(Color("5a2418")), Vector3.ZERO)
	Sarawak._mesh(board, Sarawak._box(2.7, 0.7, 0.06), Zones._glow_mat(Color("ffb040"), 1.4), Vector3(0, 0, -0.03))
	Sarawak._mesh(board, Sarawak._cyl(0.36, 0.36, 0.1, 18), Sarawak._col(Color("5a2418")), Vector3(0, 0.42, 0), Vector3(PI / 2, 0, 0))
	Sarawak._mesh(board, Sarawak._cyl(0.2, 0.2, 0.04, 14), Zones._glow_mat(Color("ffc860"), 1.6), Vector3(0, 0.44, 0.06), Vector3(PI / 2, 0, 0), Vector3(1, 1, 0.6))
	Sarawak._mesh(board, Sarawak._box(0.38, 0.04, 0.04), Zones._glow_mat(Color("ffc860"), 1.6), Vector3(0, 0.33, 0.06))
	var neon := Label3D.new()
	neon.text = tr("Food Truck")
	neon.font_size = 58
	neon.pixel_size = 0.0075
	neon.modulate = Color("ffe2a0")
	neon.outline_size = 10
	neon.outline_modulate = Color("c85a10")
	neon.position = Vector3(0, -0.02, 0.07)
	board.add_child(neon)
	# warm underglow
	Sarawak._mesh(t, Sarawak._box(L - 0.4, 0.02, W - 0.2), Zones._glow_mat(Color("ffa040"), 1.2), Vector3(0, 0.03, 0))
	# a menu board on the pavement beside the truck
	var mb := Node3D.new()
	root.add_child(mb)
	mb.position = t.position + Vector3(L * 0.5 + 0.9, 0, 1.4)
	mb.rotation.y = -0.4
	Sarawak._mesh(mb, Sarawak._box(0.75, 1.2, 0.06), Sarawak._col(Color("5a3420")), Vector3(0, 0.62, 0), Vector3(-0.15, 0, 0))
	Sarawak._mesh(mb, Sarawak._box(0.62, 1.02, 0.02), Sarawak._col(Color("25282a")), Vector3(0, 0.64, 0.05), Vector3(-0.15, 0, 0))
	var m := Label3D.new()
	m.text = tr("Menu").to_upper() + "\n~ ~ ~ $\n~ ~ ~ $\n~ ~ ~ $"
	m.font_size = 28
	m.pixel_size = 0.0065
	m.modulate = Color("f4f1e8")
	m.position = Vector3(0, 0.68, 0.07)
	m.rotation.x = -0.15
	mb.add_child(m)


func _box(root: Node3D, size: Vector3, col: Color, at: Vector3) -> MeshInstance3D:
	var m := Outfits._part(Outfits._box(size.x, size.y, size.z), col, at)
	root.add_child(m)
	return m


func _bench(root: Node3D, at: Vector3, along_z: bool) -> void:
	var b := Node3D.new()
	root.add_child(b)
	b.position = at
	b.rotation.y = PI / 2 if along_z else 0.0
	b.add_child(Outfits._part(Outfits._box(1.8, 0.08, 0.5), Color("8a5a35"), Vector3(0, 0.45, 0)))
	b.add_child(Outfits._part(Outfits._box(1.8, 0.4, 0.06), Color("8a5a35"), Vector3(0, 0.7, -0.24)))
	for x in [-0.75, 0.75]:
		b.add_child(Outfits._part(Outfits._box(0.08, 0.45, 0.45), Color("3a3a3a"), Vector3(x, 0.22, 0)))


func _sign(root: Node3D, text: String, at: Vector3, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = 0.0065
	l.modulate = col
	l.outline_size = 10
	l.outline_modulate = Color(0.15, 0.08, 0.03)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(l)
	l.position = at


func _person(id: String, pool: String, at: Vector3, yaw: float) -> void:
	if is_instance_valid(_people.get(id)):
		_people[id].position = at
		return
	var a := Actor.new()
	a.game = game
	add_child(a)
	a.position = at
	a.setup_character(game.factory.pick_entry(pool, false, game._staff_ids(game.chefs + game.waiters + game.helpers)))
	a.rotation.y = yaw
	a.set_pose("Interact" if pool == "chefs" else "Idle")
	_people[id] = a


func _hide_props(r: Rect2) -> void:
	if game.neighborhood == null:
		return
	for n in game.neighborhood.get_children():
		if n is Node3D and r.has_point(Vector2(n.position.x, n.position.z)):
			n.visible = false


## Decorations for the season: Christmas in winter, Chinese New Year lanterns in spring, Gawai
## bunting in summer, Mid-Autumn lanterns in autumn.
func _build_season(root: Node3D) -> void:
	var season: String = game.weather.season() if game.weather else "Spring"
	_season_built = season
	var cols: Array = {"Winter": [Color("d9433a"), Color("2f8f5b"), Color("ffd34d")], "Spring": [Color("d9261c"), Color("ffcf3a")],
		"Summer": [Color("d9433a"), Color("1f1f1f"), Color("ffd34d"), Color("f4f1ea")], "Autumn": [Color("ff9a2e"), Color("ffd34d"), Color("e05a3a")]}[season]
	for i in 9:
		var z := -1.4 + i * 1.3
		var col: Color = cols[i % cols.size()]
		if season == "Summer":
			root.add_child(Outfits._part(Outfits._box(0.05, 0.4, 0.4), col, Vector3(12.25, 3.3, z), Vector3(0, 0, 0)))
		else:
			var lantern := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.22
			sm.height = 0.36
			var mat := StandardMaterial3D.new()
			mat.albedo_color = col
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_energy_multiplier = 0.8
			sm.material = mat
			lantern.mesh = sm
			root.add_child(lantern)
			lantern.position = Vector3(12.35, 3.2, z)
	if season == "Winter":
		var tree := Node3D.new()
		root.add_child(tree)
		tree.position = Vector3(13.9, 0, 9.4)
		tree.add_child(Outfits._part(Outfits._cyl(0.12, 0.15, 0.5), Color("6b4428"), Vector3(0, 0.25, 0)))
		for k in 3:
			tree.add_child(Outfits._part(Outfits._cyl(0.05, 0.9 - k * 0.25, 0.9), Color("2f7a45"), Vector3(0, 0.8 + k * 0.6, 0)))
		tree.add_child(Outfits._part(Outfits._sphere(0.14), Color("ffd34d"), Vector3(0, 2.6, 0)))
	_sign(root, tr({"Winter": "Merry Christmas", "Spring": "Happy New Year", "Summer": "Selamat Gawai", "Autumn": "Mid-Autumn Festival"}[season]),
		Vector3(13.4, 3.9, 4.0), Color("fff1c9"))


func check_season() -> void:
	if has("seasonal_decor") and game.weather and game.weather.season() != _season_built:
		build("seasonal_decor")
