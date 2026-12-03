class_name Customer
extends Actor
## One guest in a Party: walks in, queues, sits, orders, waits, eats and leaves
## with the group. If any member runs out of patience the whole party storms out.

var party: Party
var index := 0            # position within the party (= seat index at the table)
var state := "enter"      # enter, queue, to_seat, ordering (reading the menu), wants_order (waiting for a
                          # waiter to take it), waiting_food, eating, done, leave
var seat: Dictionary = {}
var dish := ""
var patience := 1.0
var _warned := false    # shown the "running out of patience" bubble already
var quality := 2        # stars of the dish served (1-3, from the chef)
var extra := 0          # $ of drinks or dessert the waiter sold with the meal
var flair := false      # cooked by a chef with the Flair perk: worth 15% more
var served_by: Node3D   # the waiter who brought the food (gets credit for the tip)
var _wait_order := 0.0  # how long this guest has been waiting for a waiter
var _timer := 0.0
var _food: Node3D
var _icon: Node3D
var _bob := 0.0
var from_x := 34.0        # where on the sidewalk this guest came from (and will leave to)
var takeaway := false     # ordering at the takeaway window (Dining.try_takeaway)
var _lounge := -1         # Basement Wine Bar spot while having a nightcap
var _glass: Node3D


func begin(g, p: Party, i: int, entry: Dictionary) -> void:
	game = g
	party = p
	index = i
	base_speed = randf_range(2.5, 2.9)
	setup_character(entry)
	arrived.connect(_on_arrived)
	walk(game.arrival_path(i, from_x))


func _process(delta: float) -> void:
	tick_move(delta)
	_update_umbrella(delta)
	# catalog patience_mult < 1 means a shorter fuse; VIPs are extra demanding on top
	var drain: float = game.patience_mult() / maxf(float(stats.patience_mult), 0.1) * (1.25 if party.vip else 1.0) \
		* game.dining.drain_mult(self)
	match state:
		"queue":
			patience -= delta / 42.0 * drain * game.queue_mult() / game.patience_mult()
			if patience < 0.3 and not _warned:
				_warned = true
				react("dizzy")
			if patience <= 0.0:
				game.party_storm_out(party)
		"ordering":
			_timer -= delta
			if _timer <= 0.0:
				state = "wants_order"   # menu read: a waiter comes to take the order
				_wait_order = 0.0
		"wants_order" when _at_hawker():
			# the hawker court is self-service: they order at a stall, which cooks and brings it
			dish = game.pick_dish()
			state = "waiting_food"
			_show_icon()
			_timer = randf_range(7.0, 11.0)
		"waiting_food" when _at_hawker():
			patience -= delta / 50.0 * drain
			_timer -= delta
			if _timer <= 0.0:
				quality = 2
				serve(game.make_plate(dish))
		"wants_order":
			# the menu is in their hands, so they wait calmly (never walk out at this point)
			patience = maxf(patience - delta / 60.0 * drain, minf(patience, 0.2))
			_wait_order += delta
			# no waiter free for a while (or the one coming is held up): order at the counter
			# (with QR menus they order from their phones much sooner)
			var qr: bool = "qr_menus" in game.upgrades
			if (_wait_order > (2.0 if qr else 6.0) and not party.order_claimed) or _wait_order > (8.0 if qr else 15.0):
				if qr and not party.order_claimed:
					game.popup_text(global_position + Vector3(0, 2.3, 0), tr("QR order"), Color("9be7ff"), 0.5)
				game.take_party_order(party, null)
		"waiting_food":
			patience -= delta / 50.0 * drain
			if patience < 0.25 and not _warned:
				_warned = true
				react("alert")
			if patience <= 0.0:
				game.party_storm_out(party)
		"eating":
			_timer -= delta
			if _timer <= 0.0:
				_finish_meal()
		"lounging":
			_timer -= delta
			if _timer <= 0.0:
				game.extras._earn(10)
				game.popup_text(global_position + Vector3(0, 2.4, 0), tr("+ nightcap $10"), Color("e8b4ff"), 0.55)
				_end_lounge()
				leave(false)
	if _icon:
		_bob += delta
		_icon.position.y = 2.5 + sin(_bob * 3.0) * 0.08
		_icon.rotation.y += delta * 1.5


func _on_arrived() -> void:
	match state:
		"enter":
			if index == 0:
				game.party_at_door(party)
		"queue":
			face_toward(global_position + Vector3(-1, 0, 0))
		"to_seat":
			_sit()
		"to_takeaway":
			rotation.y = -PI / 2
			state = "wants_order"
			order_now()
		"to_lounge":
			# take the stool or armchair; the bartender pours a glass
			state = "lounging"
			_timer = randf_range(14.0, 24.0)
			var s: Dictionary = Zones.LOUNGE_SPOTS[_lounge] if _lounge >= 0 else {}
			if s.is_empty():
				return
			_sit_at(s.pos, s.face, s.h, 0.05, false)
			_glass = Node3D.new()
			game.add_child(_glass)
			_glass.position = s.glass
			_glass.add_child(Outfits._part(Outfits._box(0.03, 0.1, 0.03), Color("e8eef2"), Vector3(0, 0.05, 0)))
			_glass.add_child(Outfits._part(Outfits._box(0.1, 0.1, 0.1), Color("7a1426"), Vector3(0, 0.15, 0)))
			if randf() < 0.4:
				react("heart")
		"leave":
			game.customer_gone(self)
			queue_free()


func join_queue(spot: Vector3) -> void:
	if state in ["leave"]:
		return
	state = "queue"
	walk([spot])


func go_to_seat(s: Dictionary) -> void:
	seat = s
	state = "to_seat"
	var outside_seat: bool = s.approach.x > 12.0
	var start: Vector3 = game.ENTRY if position.x > 11.0 and not outside_seat else position
	var pts: Array = []
	if position.x > 11.0 and not outside_seat:
		pts.append(game.ENTRY + Vector3(0, 0, 0.4 * (index - 1.5)))
	pts.append_array(game.route(start, seat.approach))
	pts.append(seat.pos)
	walk(pts)


## Where the sitting animations put the hips, relative to the character's origin
## (back = behind it, up = above it), measured on the shared rig at scale 1.
const SIT_CHAIR_HIPS := Vector2(-0.40, 0.48)
const SIT_FLOOR_HIPS := Vector2(0.12, 0.08)


func _sit() -> void:
	_sit_at(seat.pos, seat.facing, float(seat.get("seat_h", 0.5)), float(seat.get("seat_c", 0.05)), seat.get("floor", false))
	state = "ordering"
	_timer = randf_range(0.3, 0.6)   # a quick look at the menu; they keep reading while the waiter comes
	if randf() < 0.35:
		react("question")   # reading the menu


## Called when the order is taken (by a waiter, or at the counter): picks the dish and sends it
## to the kitchen.
func order_now() -> void:
	if state != "wants_order":
		return
	dish = game.pick_dish()
	state = "waiting_food"
	_show_icon()
	game.place_order(self)


func _show_icon() -> void:
	_icon = game.dish_model(dish)
	_icon.scale = Vector3.ONE * 0.5
	add_child(_icon)
	_icon.position = Vector3(0, 2.5, 0)


func _clear_icon() -> void:
	if _icon:
		_icon.queue_free()
		_icon = null


## Seated in the Hawker Court (self-service: the stalls cook and serve).
func _at_hawker() -> bool:
	return not seat.is_empty() and Zones.HAWKER.has_point(Vector2(seat.pos.x, seat.pos.z))


## Called by a waiter who brings the dish.
func serve(food: Node3D) -> void:
	_clear_icon()
	_food = food
	game.add_child(food)
	food.global_position = seat.food_pos
	food.rotation = Vector3.ZERO
	state = "eating"
	_timer = randf_range(4.5, 6.5) if not takeaway else 0.8
	game.sfx("plate")
	if patience > 0.7:
		react("heart")
	elif patience < 0.4:
		react("meh")
	elif randf() < 0.5:
		react("served")


## Removed straight away (Clear guests / closing time): takes its plate and order bubble along.
func vanish() -> void:
	_clear_icon()
	if _food and is_instance_valid(_food):
		_food.queue_free()
	_food = null
	state = "leave"
	queue_free()


func _finish_meal() -> void:
	if _food:
		_food.queue_free()
		_food = null
	state = "done"
	game.member_finished(self)


func leave(angry: bool) -> void:
	if state == "leave":
		return
	_clear_icon()
	if _food:
		_food.queue_free()
		_food = null
	state = "leave"
	if angry:
		speed = 3.3 * float(stats.walk_speed_mult)
		react("storm")
	_end_lounge()
	if game.zones.zone_of(position) != "main" or (not seat.is_empty() and seat.approach.x > 12.0):
		# upstairs, downstairs, the hawker court or next door: back round to the front door
		var pts: Array = []
		if not seat.is_empty() and position.distance_to(seat.pos) < 1.5:
			pts.append(seat.approach)
		pts.append_array(game.route(pts[0] if not pts.is_empty() else position, game.DOOR_OUT))
		walk(pts + game.exit_path(self))
	elif takeaway and position.x > 11.0 and position.z < 2.0:   # round the tree by the takeaway window
		walk([Vector3(15.0, 0, 1.6)] + game.exit_path(self))
	elif position.x < 11.0:  # inside the restaurant: step out of the seat, then around the furniture
		var pts: Array = []
		if not seat.is_empty():
			pts.append(seat.approach)
		pts.append_array(game.route(seat.approach if not seat.is_empty() else position, game.ENTRY))
		walk(pts + game.exit_path(self))
	elif position.z > 9.0:  # still on the sidewalk: just carry on
		walk([Vector3(from_x, 0, position.z)])
	else:
		walk(game.exit_path(self))


# ------------------------------------------------------------------ umbrella
## In rain, storms and snow, guests outside hold an open umbrella (drawn art from the umbrella
## sheets, assets/ui/umbrellas). The designs follow the restaurant's main style (Sarawak motifs,
## the Italian, Japanese, French or vintage/British designs), mixed with everyday ones. It folds
## away as they step inside, stays up at open-air tables, and opens again when they leave.
## Handheld umbrella models (assets/models3d/umbrellas) by the restaurant's main style.
const UMBRELLA_THEME := {"sarawak": "sarawak", "italian": "italian", "japanese": "japanese", "french": "french",
	"oldstyle": "old_style", "bistro": "bistro"}
const UMBRELLA_EVERYDAY := ["normal", "rainbow"]
var _umbrella: Node3D
var _umb_open := 0.0


## After paying, down to the Basement Wine Bar for a drink (Main._pay_party). False if it's full.
func nightcap() -> bool:
	var used: Dictionary = game.zones.lounge_used
	for k in used.keys():
		if not is_instance_valid(used[k]):
			used.erase(k)
	for i in Zones.LOUNGE_SPOTS.size():
		if not used.has(i):
			used[i] = self
			_lounge = i
			_clear_icon()
			if _food:
				_food.queue_free()
				_food = null
			set_pose("")
			state = "to_lounge"
			var from: Vector3 = seat.approach if not seat.is_empty() else position
			var pts: Array = [from] if not seat.is_empty() else []
			pts.append_array(game.route(from, Zones.LOUNGE_SPOTS[i].stand))
			seat = {}
			walk(pts)
			return true
	return false


## Sits down on the seat at pos, looking along facing, hips landing on the middle of it.
func _sit_at(pos: Vector3, facing: float, h: float, c: float, floor_seat: bool) -> void:
	rotation.y = facing
	set_pose("Sit_Floor_Idle" if floor_seat else "Sit_Chair_Idle")
	var k: float = model.scale.x if model else 1.0
	var hips: Vector2 = SIT_FLOOR_HIPS if floor_seat else SIT_CHAIR_HIPS
	var fwd := Vector3(sin(facing), 0, cos(facing))   # towards the table
	position = pos + fwd * c - fwd * hips.x * k
	position.y = h + 0.04 - hips.y * k


func _end_lounge() -> void:
	if is_instance_valid(_glass):
		_glass.queue_free()
	_glass = null
	if _lounge >= 0 and game.zones.lounge_used.get(_lounge) == self:
		game.zones.lounge_used.erase(_lounge)
	_lounge = -1


func _wet_weather() -> bool:
	return game.weather != null and game.weather.weather in ["Rain", "Storm", "Snow"]


func _under_roof() -> bool:
	var p := position
	if game.zones.roofed(p):
		return true
	if game.zones.zone_of(p) != "main" or p.x > 11.6:
		return false
	if seat.get("outdoor", false) or p.x < game.min_x - 0.3:
		return false   # the garden terrace and beyond are open-air
	return p.x < 11.2 and p.z > -12.5 and p.z < 10.4


func _update_umbrella(delta: float) -> void:
	var want := _wet_weather() and not _under_roof()
	if want and _umbrella == null:
		_umbrella = _make_umbrella()
		add_child(_umbrella)
		_umb_open = 0.0
	if _umbrella == null:
		return
	_umb_open = move_toward(_umb_open, 1.0 if want else 0.0, delta * 3.0)
	if _umb_open <= 0.0 and not want:
		_umbrella.queue_free()
		_umbrella = null
		return
	var k: float = model.scale.x if model else 1.0
	# held in the hand with the canopy over the head; bobs a little while walking. Folding
	# narrows the canopy and lowers it, like closing the ribs.
	var bob := sin(_anim_time * 9.0) * 0.03 if is_walking() else 0.0
	var o := ease(_umb_open, -2.0)
	_umbrella.position = Vector3(-0.2 * k, (1.35 - 0.3 * (1.0 - o)) * k + bob, 0.1 * k)
	_umbrella.rotation = Vector3(-0.1, 0, 0.1)
	_umbrella.scale = Vector3(0.25 + 0.75 * o, 1.0, 0.25 + 0.75 * o) * 1.5 * k


func _make_umbrella() -> Node3D:
	var style: String = game.dominant_style() if game.has_method("dominant_style") else "bistro"
	var theme: String = UMBRELLA_THEME.get(style, "bistro") if randf() < 0.7 else UMBRELLA_EVERYDAY.pick_random()
	return Art.pack_model("umbrellas/%s_handheld" % theme)
