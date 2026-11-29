class_name Customer
extends Actor
## One guest in a Party: walks in, queues, sits, orders, waits, eats and leaves
## with the group. If any member runs out of patience the whole party storms out.

var party: Party
var index := 0            # position within the party (= seat index at the table)
var state := "enter"      # enter, queue, to_seat, ordering, waiting_food, eating, done, leave
var seat: Dictionary = {}
var dish := ""
var patience := 1.0
var _warned := false    # shown the "running out of patience" bubble already
var _timer := 0.0
var _food: Node3D
var _icon: Node3D
var _bob := 0.0
var from_x := 34.0        # where on the sidewalk this guest came from (and will leave to)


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
	# catalog patience_mult < 1 means a shorter fuse; VIPs are extra demanding on top
	var drain: float = game.patience_mult() / maxf(float(stats.patience_mult), 0.1) * (1.25 if party.vip else 1.0)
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
				dish = game.pick_dish()
				state = "waiting_food"
				_show_icon()
				game.place_order(self)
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
	var start: Vector3 = game.ENTRY if position.x > 11.0 else position
	var pts: Array = []
	if position.x > 11.0:
		pts.append(game.ENTRY + Vector3(0, 0, 0.4 * (index - 1.5)))
	pts.append_array(game.route(start, seat.approach))
	pts.append(seat.pos)
	walk(pts)


## Where the sitting animations put the hips, relative to the character's origin
## (back = behind it, up = above it), measured on the shared rig at scale 1.
const SIT_CHAIR_HIPS := Vector2(-0.40, 0.48)
const SIT_FLOOR_HIPS := Vector2(0.12, 0.08)


func _sit() -> void:
	rotation.y = seat.facing
	var floor_seat: bool = seat.get("floor", false)
	set_pose("Sit_Floor_Idle" if floor_seat else "Sit_Chair_Idle")
	# place the character so their hips land on the middle of this seat
	var k: float = model.scale.x if model else 1.0
	var hips: Vector2 = SIT_FLOOR_HIPS if floor_seat else SIT_CHAIR_HIPS
	var fwd := Vector3(sin(seat.facing), 0, cos(seat.facing))   # towards the table
	var target: Vector3 = seat.pos + fwd * float(seat.get("seat_c", 0.05))
	position = target - fwd * hips.x * k
	position.y = float(seat.get("seat_h", 0.5)) + 0.04 - hips.y * k
	state = "ordering"
	_timer = randf_range(0.8, 1.8)
	if randf() < 0.35:
		react("question")   # reading the menu


func _show_icon() -> void:
	_icon = game.dish_model(dish)
	_icon.scale = Vector3.ONE * 0.5
	add_child(_icon)
	_icon.position = Vector3(0, 2.5, 0)


func _clear_icon() -> void:
	if _icon:
		_icon.queue_free()
		_icon = null


## Called by a waiter who brings the dish.
func serve(food: Node3D) -> void:
	_clear_icon()
	_food = food
	game.add_child(food)
	food.global_position = seat.food_pos
	food.rotation = Vector3.ZERO
	state = "eating"
	_timer = randf_range(4.5, 6.5)
	game.sfx("plate")
	if patience > 0.7:
		react("heart")
	elif patience < 0.4:
		react("meh")
	elif randf() < 0.5:
		react("served")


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
	if position.x < 11.0:  # inside the restaurant: step out of the seat, then around the furniture
		var pts: Array = []
		if not seat.is_empty():
			pts.append(seat.approach)
		pts.append_array(game.route(seat.approach if not seat.is_empty() else position, game.ENTRY))
		walk(pts + game.exit_path(self))
	elif position.z > 9.0:  # still on the sidewalk: just carry on
		walk([Vector3(from_x, 0, position.z)])
	else:
		walk(game.exit_path(self))
