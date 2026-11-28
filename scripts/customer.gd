class_name Customer
extends Actor
## A guest: walks in, waits for a seat, orders, waits for food, eats, pays and
## leaves. Patience drains while queuing and while waiting for food.

var state := "enter"   # enter, queue, to_seat, ordering, waiting_food, eating, leave
var seat: Dictionary = {}
var dish := ""
var patience := 1.0
var angry := false
var queue_index := -1
var _timer := 0.0
var _food: Node3D
var _icon: Node3D
var _bob := 0.0


func begin(g: Node3D, scene: PackedScene) -> void:
	game = g
	speed = randf_range(2.4, 2.9)
	setup_model(scene)
	arrived.connect(_on_arrived)
	walk([game.DOOR_OUT])


func _process(delta: float) -> void:
	tick_move(delta)
	match state:
		"queue":
			patience -= delta / 28.0 * game.patience_mult()
			if patience <= 0.0:
				storm_out()
		"ordering":
			_timer -= delta
			if _timer <= 0.0:
				dish = game.pick_dish()
				state = "waiting_food"
				_show_icon()
				game.place_order(self)
		"waiting_food":
			patience -= delta / 40.0 * game.patience_mult()
			if patience <= 0.0:
				storm_out()
		"eating":
			_timer -= delta
			if _timer <= 0.0:
				_finish_meal()
	if _icon:
		_bob += delta
		_icon.position.y = 2.55 + sin(_bob * 3.0) * 0.08
		_icon.rotation.y += delta * 1.5


func _on_arrived() -> void:
	match state:
		"enter":
			game.customer_at_door(self)
		"queue":
			face_toward(global_position + Vector3(-1, 0, 0))
		"to_seat":
			_sit()
		"leave":
			game.customers.erase(self)
			queue_free()


func join_queue(index: int) -> void:
	state = "queue"
	queue_index = index
	walk([game.queue_point(index)])


func go_to_seat(s: Dictionary) -> void:
	seat = s
	state = "to_seat"
	queue_index = -1
	var pts: Array = []
	if position.x > 11.0:
		pts.append(game.ENTRY)
	pts.append_array(game.route(game.ENTRY if position.x > 11.0 else position, seat.pos))
	walk(pts)


func _sit() -> void:
	position = seat.pos
	rotation.y = seat.facing
	play("Sit_Chair_Idle")
	state = "ordering"
	_timer = randf_range(0.8, 1.6)


func _show_icon() -> void:
	_icon = game.make_model(game.DISHES[dish].model)
	_icon.scale = Vector3.ONE * 0.55
	add_child(_icon)
	_icon.position = Vector3(0, 2.55, 0)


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
	_timer = randf_range(4.5, 6.0)
	game.popup_text(global_position + Vector3(0, 2.6, 0), "Yum!", Color("ffffff"), 0.8)


func _finish_meal() -> void:
	if _food:
		_food.queue_free()
		_food = null
	game.customer_paid(self)
	game.leave_dirty_plate(seat)
	_leave()


func storm_out() -> void:
	if state in ["leave"]:
		return
	angry = true
	_clear_icon()
	game.customer_angry(self)
	_leave()


func _leave() -> void:
	var was_seated := state in ["ordering", "waiting_food", "eating"]
	var was_queued := state == "queue"
	state = "leave"
	speed = 3.2 if angry else speed
	if was_seated:
		game.free_seat(seat)
		walk(game.route(seat.stand_customer, game.ENTRY) + [game.DOOR_OUT, game.SPAWN])
	elif was_queued:
		game.leave_queue(self)
		walk([game.SPAWN])
	else:
		walk([game.SPAWN])


func is_waiting_for(d: String) -> bool:
	return state == "waiting_food" and dish == d
