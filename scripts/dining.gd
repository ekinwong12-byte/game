class_name Dining
extends Node
## Dining-room and front-of-house upgrades (Upgrades > Dining room / Service & income):
## restaurant rank, comfy seating, air conditioning & heaters, restrooms, kids' corner, live music,
## card machine, QR menus, bar counter, takeaway window, delivery rider and the reservations book.
## Main asks this node for the numbers (prices, patience, tips) and calls tick() every frame.

const RANK_NAMES := ["Bistro", "Fine Bistro", "Fine Dining", "Grand Restaurant"]
const TAKEAWAY_COUNTER := Vector3(12.45, 0, 0.5)       # outside the right wall, beside the door
const TAKEAWAY_SPOTS := [Vector3(13.75, 0, 0.5), Vector3(13.85, 0, -0.4)]
const TAKEAWAY_HANDOFF := Vector3(11.0, 0, 0.5)         # where the waiter hands it through
const DELIVERY_HANDOFF := Vector3(10.7, 0, 5.2)         # inside the door
const RIDER_WAIT := Vector3(13.2, 0, 5.4)
const SCOOTER := Vector3(15.6, 0, 8.9)
const BAR_POS := Vector3(19.2, 0, 1.6)
const STAGE_POS := Vector3(21.6, 0, -0.9)
const MUSIC_FROM := 17.0                                # live music from 5 pm

var game
var bookings: Array = []          # {"hour", "n", "vip", "state": waiting/held/arrived/done, "table"}
var tickets: Array = []           # delivery orders waiting for the kitchen
var _phone_t := 30.0
var _bar_t := 0.0
var _music_t := 0.0
var rider: Actor
var _rider_away := 0.0
var musician: Actor
var _table_nodes: Array = []


func setup(g) -> void:
	game = g


func has(id: String) -> bool:
	return id in game.upgrades


func rank() -> int:
	return game.station_level("restaurant_rank")


func rank_name() -> String:
	return tr(RANK_NAMES[rank()])


# ------------------------------------------------------------------ numbers
## Menu prices: a higher-ranked restaurant charges more (+12% a rank).
func price_mult() -> float:
	return 1.0 + 0.12 * rank()


## How fast a guest loses patience here (1 = normal).
func drain_mult(c) -> float:
	var m := 1.0 + 0.06 * rank()                 # posh guests expect more
	if c.state in ["wants_order", "waiting_food", "ordering"]:
		m *= 1.0 - 0.1 * game.station_level("comfy_seating")
	if c.party and c.party.tag == "family":
		m *= 0.8                                 # the kids' corner keeps them busy
	if c.state == "queue" and has("bar_counter"):
		m *= 0.8
	if c.party and c.party.vip and has("valet"):
		m *= 0.84                                # parked for them: they arrive relaxed
	if c.seat and not c.seat.is_empty() and c.state in ["wants_order", "waiting_food", "ordering", "eating"]:
		var z: String = game.zones.zone_of(c.seat.pos)
		if z == "private_rooms":
			m *= 1.2                             # private dining: they expect it fast
		elif (z == "rooftop" or z == "pier" or Zones.CAFE.has_point(Vector2(c.seat.pos.x, c.seat.pos.z)) or Zones.HAWKER.has_point(Vector2(c.seat.pos.x, c.seat.pos.z))) and c._wet_weather():
			m *= 1.3                             # open-air tables in the rain
		if game.beach_biz and game.beach_biz.has("shade_umbrellas") and game.outdoor_table({"center": c.seat.pos}):
			m *= 0.75                            # shade umbrellas over the open-air tables
	return m


func vip_bonus() -> float:
	return 0.04 * rank()


func music_playing() -> bool:
	return has("stage") and game.hour() >= MUSIC_FROM and is_instance_valid(musician)


func ambience_bonus() -> int:
	return 4 if music_playing() else 0


func tip_mult() -> float:
	var m := 1.0
	if has("card_machine"):
		m *= 1.06     # tap to tip
	if music_playing():
		m *= 1.08
	return m


func bill_wait() -> float:
	return 0.4 if has("card_machine") else 2.2


## Air conditioning and heaters: the weather doesn't wear guests down inside, and bad weather
## keeps away only half as many.
func weather_patience(w: float) -> float:
	return maxf(w, 1.0) if has("climate") else w


func weather_guests(w: float) -> float:
	return lerpf(w, 1.0, 0.5) if has("climate") and w < 1.0 else w


func wages() -> int:
	return (25 if has("delivery") else 0) + (30 if has("stage") else 0)


# ------------------------------------------------------------------ every frame
func tick(delta: float) -> void:
	if has("delivery"):
		_tick_delivery(delta)
	if has("reservations"):
		_tick_bookings()
	if has("bar_counter"):
		_bar_t -= delta
		if _bar_t <= 0.0:
			_bar_t = 9.0
			_serve_bar()
	if is_instance_valid(musician):
		musician.tick_move(delta)
		if music_playing():
			_music_t -= delta
			if _music_t <= 0.0:
				_music_t = randf_range(5.0, 8.0)
				musician.react("music")
	if is_instance_valid(rider):
		rider.tick_move(delta)
		if _rider_away > 0.0:
			_rider_away -= delta
			if _rider_away <= 0.0:
				_rider_back()


## Closing time: phone orders and bookings are dropped.
func clear() -> void:
	for t in tickets:
		if is_instance_valid(t):
			t.queue_free()
	tickets.clear()
	for b in bookings:
		_release(b)
	bookings.clear()


# ------------------------------------------------------------------ bar counter
## Guests waiting in the queue buy a drink at the bar now and then (+$4, and some patience back).
func _serve_bar() -> void:
	for p in game.queue:
		for m in p.members:
			if not is_instance_valid(m) or m.state != "queue" or m.get_meta("drinks", 0) >= 2 or randf() > 0.5:
				continue
			m.set_meta("drinks", m.get_meta("drinks", 0) + 1)
			m.patience = minf(m.patience + 0.12, 1.0)
			game.money += 4
			game.today.bar = int(game.today.get("bar", 0)) + 4
			game.today.revenue += 4
			game.popup_text(m.global_position + Vector3(0, 2.3, 0), tr("+ drink $4"), Color("c9f2b4"), 0.55)
			return


# ------------------------------------------------------------------ takeaway window
## A guest who finds the restaurant full can take their food away instead of queueing.
func try_takeaway(p) -> bool:
	if not has("takeaway") or p.vip or p.tag != "" or p.size() > 2:
		return false
	var busy := 0
	for c in game.customers:
		if is_instance_valid(c) and c.takeaway and c.state != "leave":
			busy += 1
	if busy + p.size() > TAKEAWAY_SPOTS.size():
		return false
	p.state = "seated"
	p.tag = "takeaway"
	for i in p.members.size():
		var m = p.members[i]
		var spot: Vector3 = TAKEAWAY_SPOTS[(busy + i) % TAKEAWAY_SPOTS.size()]
		m.takeaway = true
		m.seat = {"pos": spot, "facing": -PI / 2, "food_pos": TAKEAWAY_COUNTER + Vector3(0, 1.0, 0.25 * i),
			"stand_waiter": TAKEAWAY_HANDOFF, "approach": spot, "table": null}
		m.state = "to_takeaway"
		m.walk([Vector3(15.0, 0, 1.6), spot])
	game.popup_text(p.leader().global_position + Vector3(0, 2.4, 0), tr("Takeaway!"), Color("c9f2b4"), 0.7)
	return true


# ------------------------------------------------------------------ delivery
class Ticket extends Node3D:
	## A phone order: the kitchen cooks it like any other, a waiter takes it to the door and the
	## rider rides off with it. Duck-types the parts of Customer that the kitchen and waiters use.
	var dining
	var state := "waiting_food"
	var patience := 1.0
	var party := Party.new()
	var dish := ""
	var seat := {}
	var quality := 2
	var flair := false
	var served_by: Node3D
	var extra := 0
	var drain := 1.0 / 95.0     # catering jobs don't time out like this (see Extras)

	func _process(delta: float) -> void:
		if state != "waiting_food":
			return
		patience -= delta * drain
		if patience <= 0.0:
			state = "done"
			dining.ticket_expired(self)

	func serve(food: Node3D) -> void:
		state = "done"
		if food:
			food.queue_free()
		dining.ticket_done(self)


func _tick_delivery(delta: float) -> void:
	var h: float = game.hour()
	if h < 11.0 or h > 21.5 or game.power_out:
		return
	_phone_t -= delta
	if _phone_t > 0.0:
		return
	_phone_t = randf_range(26.0, 40.0) * lerpf(1.6, 0.8, clampf((game.rating - 2.0) / 3.0, 0.0, 1.0))
	if tickets.size() >= 3:
		return
	var t := Ticket.new()
	t.dining = self
	t.dish = game.pick_dish()
	t.party.tag = "delivery"
	t.seat = {"stand_waiter": DELIVERY_HANDOFF, "food_pos": DELIVERY_HANDOFF + Vector3(0, 1, 0)}
	add_child(t)
	t.position = DELIVERY_HANDOFF
	tickets.append(t)
	game.orders.append({"customer": t, "dish": t.dish})
	game.popup_text(DELIVERY_HANDOFF + Vector3(0, 2.6, 0), tr("Phone order: %s") % tr(game.DISHES[t.dish].name), Color("9be7ff"), 0.6)


func ticket_done(t: Ticket) -> void:
	if t.party.tag == "catering":
		game.extras.catering_done(t)
		return
	tickets.erase(t)
	var price := int(game.DISHES[t.dish].price * price_mult() * (1.2 if game.is_mastered(t.dish) else 1.0)) + 4
	game.money += price
	game.today.revenue += price
	game.today.delivery = int(game.today.get("delivery", 0)) + 1
	game.served_total += 1
	game.add_xp(2)
	game.popup_text(RIDER_WAIT + Vector3(0, 2.6, 0), tr("Delivery +$%d") % price, Color("ffd34d"), 0.65)
	game.sfx("coin")
	_rider_go()
	t.queue_free()


func ticket_expired(t: Ticket) -> void:
	tickets.erase(t)
	game.add_buzz(-0.02)
	game.popup_text(DELIVERY_HANDOFF + Vector3(0, 2.6, 0), tr("Delivery cancelled"), Color("ffb3a8"), 0.6)
	t.queue_free()


func _rider_go() -> void:
	if not is_instance_valid(rider) or _rider_away > 0.0:
		return
	_rider_away = 9.0
	var bag := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.45, 0.4, 0.4)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("e2553f")
	bm.material = mat
	bag.mesh = bm
	rider.carry(bag)
	rider.walk([SCOOTER + Vector3(-0.6, 0, -0.6)])


func _rider_back() -> void:
	var bag := rider.drop()
	if bag:
		bag.queue_free()
	rider.walk([RIDER_WAIT])


# ------------------------------------------------------------------ reservations
## The reservations book: each morning two or three parties book a table for a set hour. A table
## is held for them a little before; seated on arrival they pay 20% more, but if they have to wait
## and walk out, the review is twice as harsh.
func new_day() -> void:
	clear()
	if not has("reservations"):
		return
	var hours := [12.0 + randf() * 1.5, 19.0 + randf() * 1.5]
	if randf() < 0.5:
		hours.append(15.0 + randf() * 1.5)
	hours.sort()
	var parts: Array = []
	for h in hours:
		if h < game.hour() + 0.5:
			continue    # (bought or loaded later in the day)
		var b := {"hour": snappedf(h, 0.25), "n": randi_range(2, 4), "vip": randf() < 0.3, "state": "waiting", "table": {}}
		bookings.append(b)
		parts.append("%s %s" % [_clock(b.hour), tr("VIP party of %d") % b.n if b.vip else tr("party of %d") % b.n])
	if not parts.is_empty():
		game._pending_booking_note = tr("Bookings today: ") + ", ".join(parts)


func _clock(h: float) -> String:
	return "%02d:%02d" % [int(h), int(round((h - int(h)) * 60.0)) % 60]


func _tick_bookings() -> void:
	var h: float = game.hour()
	for b in bookings:
		if b.state == "waiting" and h >= b.hour - 0.4:
			var t: Dictionary = game._free_table(b.n)
			if not t.is_empty():
				t.booked = true
				b.table = t
				b.state = "held"
				_mark(t, true)
		if b.state in ["waiting", "held"] and h >= b.hour:
			b.state = "arrived"
			var p = game.spawn_party(b.n, b.vip)
			p.tag = "booking"
			p.set_meta("booking", b)


## The table held for this booked party (or {}).
func held_table(p) -> Dictionary:
	if not p.has_meta("booking"):
		return {}
	var b: Dictionary = p.get_meta("booking")
	var t: Dictionary = b.table
	_release(b)
	b.state = "done"
	if t.is_empty() or not t in game.tables or t.party != null or not t.dirty.is_empty():
		return {}
	return t


func _release(b: Dictionary) -> void:
	var t: Dictionary = b.get("table", {})
	if not t.is_empty():
		t.erase("booked")
		_mark(t, false)
	b.table = {}


## A little "Reserved" card on a held table.
func _mark(t: Dictionary, on: bool) -> void:
	if t.has("reserved_card") and is_instance_valid(t.reserved_card):
		t.reserved_card.queue_free()
	t.erase("reserved_card")
	if not on:
		return
	var l := Label3D.new()
	l.text = tr("Reserved")
	l.font_size = 40
	l.pixel_size = 0.006
	l.modulate = Color("fff1c9")
	l.outline_size = 8
	l.outline_modulate = Color("5a2d10")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	game.add_child(l)
	l.position = t.center + Vector3(0, float(t.get("top_y", 1.0)) + 0.35, 0)
	t.reserved_card = l


# ------------------------------------------------------------------ props
func build(id: String) -> Array:
	match id:
		"restrooms":
			var root := Node3D.new()
			game.add_child(root)
			root.position = Vector3(11.8, 0, -1.15)
			root.rotation.y = -PI / 2
			var door: Node3D = game.make_model("door_A")
			root.add_child(door)
			var sign := Label3D.new()
			sign.text = "WC"
			sign.font_size = 72
			sign.pixel_size = 0.006
			sign.modulate = Color("e9f4ff")
			sign.outline_size = 10
			sign.outline_modulate = Color("21405e")
			sign.position = Vector3(0, 2.55, 0.15)
			root.add_child(sign)
			return [root]
		"climate":
			var out: Array = []
			for p in [Vector3(17.4, 0, 2.0), Vector3(22.6, 0, 2.0)]:
				out.append(game._upgrade_model("shared_patio_heater", p, 0.0))
			return out
		"kids_corner":
			var root := Node3D.new()
			game.add_child(root)
			root.position = Vector3(18.2, 0, 8.7)
			for spec in [["rug_rectangle_stripes_A", Vector3.ZERO, 0.0, 1.0], ["pillow_A", Vector3(-0.5, 0.05, 0.2), 0.4, 1.0],
					["pillow_B", Vector3(0.45, 0.05, -0.2), -0.3, 1.0], ["book_set", Vector3(0.1, 0.05, 0.35), 0.8, 0.8],
					["table_low", Vector3(0.9, 0, 0.4), 0.0, 0.55]]:
				var n: Node3D = Decor._furniture(game, spec[0], Vector3.ZERO, spec[2], spec[3])
				n.reparent(root, false)
				n.position = spec[1]
			var ball := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.16
			sm.height = 0.32
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color("ff5a5a")
			sm.material = bmat
			ball.mesh = sm
			root.add_child(ball)
			ball.position = Vector3(-0.9, 0.16, -0.3)
			return [root]
		"stage":
			var root := Node3D.new()
			game.add_child(root)
			root.position = STAGE_POS
			var deck := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(3.2, 0.22, 2.2)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("7a4a2a")
			bm.material = mat
			deck.mesh = bm
			deck.position = Vector3(0, 0.11, 0)
			root.add_child(deck)
			var piano: Node3D = Art.model("oldstyle_grand_piano")
			root.add_child(piano)
			piano.position = Vector3(0.3, 0.22, -0.1)
			piano.rotation.y = PI
			_spawn_musician()
			return [root]
		"bar_counter":
			var out: Array = [game._upgrade_model("shared_bar_counter", BAR_POS, 0.0)]
			for dx in [-1.0, 0.0, 1.0]:
				out.append(game._upgrade_model("shared_bar_stool", BAR_POS + Vector3(dx, 0, 0.9), 0.0))
			return out
		"takeaway":
			var root := Node3D.new()
			game.add_child(root)
			root.position = TAKEAWAY_COUNTER
			var counter: Node3D = game.make_model("kitchencounter_straight_A")
			root.add_child(counter)
			counter.rotation.y = -PI / 2
			counter.scale = Vector3(0.8, 0.95, 0.6)
			var sign := Label3D.new()
			sign.text = tr("TAKEAWAY")
			sign.font_size = 56
			sign.pixel_size = 0.006
			sign.modulate = Color("fff1c9")
			sign.outline_size = 10
			sign.outline_modulate = Color("8a2a14")
			sign.position = Vector3(0.3, 2.2, 0)
			sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			root.add_child(sign)
			return [root]
		"delivery":
			var scooter: Node3D = Art.model("italian_vespa")
			game.add_child(scooter)
			scooter.position = SCOOTER
			scooter.rotation.y = PI / 2
			_spawn_rider()
			return [scooter]
	return []


func _extra(pool: String, pos: Vector3) -> Actor:
	var a := Actor.new()
	a.game = game
	add_child(a)
	a.position = pos
	a.setup_character(game.factory.pick_entry(pool, false, game._staff_ids(game.chefs + game.waiters + game.helpers)))
	return a


func _spawn_rider() -> void:
	if is_instance_valid(rider):
		return
	rider = _extra("waitstaff", RIDER_WAIT)
	rider.rotation.y = -PI / 2


func _spawn_musician() -> void:
	if is_instance_valid(musician):
		return
	musician = _extra("customers", STAGE_POS + Vector3(-0.9, 0.22, 0.2))
	musician.rotation.y = PI / 2
	musician.set_pose("Interact")


## Small things on every table: a QR menu stand, and candles once the restaurant has a rank.
func rebuild_table_extras() -> void:
	for n in _table_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_table_nodes.clear()
	var qr := has("qr_menus")
	var candles := rank() >= 1
	if not qr and not candles:
		return
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("f4f1ea")
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("222222")
	var flame := StandardMaterial3D.new()
	flame.albedo_color = Color("ffcf6a")
	flame.emission_enabled = true
	flame.emission = Color("ffae3a")
	flame.emission_energy_multiplier = 2.5
	for t in game.tables:
		if t.rec.id == "shared_parasol_table":
			continue
		var root := Node3D.new()
		game.add_child(root)
		root.position = t.center + Vector3(0, float(t.get("top_y", 1.0)), 0)
		root.scale = Vector3.ONE * 1.6
		if qr:
			var card := _box(Vector3(0.14, 0.18, 0.02), white)
			card.position = Vector3(0.2, 0.09, 0.15)
			card.rotation.x = -0.25
			root.add_child(card)
			var code := _box(Vector3(0.09, 0.09, 0.005), dark)
			code.position = Vector3(0, 0.02, 0.012)
			card.add_child(code)
		if candles:
			var c := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.035
			cm.bottom_radius = 0.035
			cm.height = 0.16
			cm.material = white
			c.mesh = cm
			c.position = Vector3(-0.17, 0.08, -0.14)
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(c)
			var f := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = 0.025
			fm.height = 0.06
			fm.material = flame
			f.mesh = fm
			f.position = Vector3(-0.17, 0.19, -0.14)
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(f)
		_table_nodes.append(root)


func _box(size: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	m.mesh = bm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m
