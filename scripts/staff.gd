class_name Staff
extends Actor
## Chefs cook orders at their stove and put plates on the pass.
## Waiters carry plates from the pass to guests and clear tables after a party leaves.

var role := "chef"        # chef or waiter
var state := "idle"       # chef: idle, cooking, to_pass, returning
                          # waiter: idle, returning, to_pickup, delivering, to_clean, cleaning
var home := Vector3.ZERO
var stove_x := 0.0
var steam: CPUParticles3D
var order: Dictionary = {}
var task: Dictionary = {}
var cook_total := 1.0
var cook_left := 0.0
var _pan: Node3D               # the pot / pan / cutting board on the stove while cooking
var _timer := 0.0
var fire: Node3D               # a pan fire on this chef's stove (tap it to put it out)
var _fire_left := 0.0
var _uses_steam := true
var xp := 0
var level := 1

const LEVEL_XP := [0, 10, 25, 50, 100]   # total XP needed for levels 1-5
const MAX_LEVEL := 5


func begin(g, r: String, home_pos: Vector3, entry: Dictionary) -> void:
	game = g
	role = r
	home = home_pos
	base_speed = 4.2 if role == "waiter" else 3.6
	setup_character(entry)
	_apply_level()
	position = home
	arrived.connect(_on_arrived)
	rotation.y = PI if role == "chef" else 0.0


func is_cooking() -> bool:
	return role == "chef" and state == "cooking"


func _process(delta: float) -> void:
	tick_move(delta)
	if role == "chef":
		_chef_tick(delta)
	else:
		_waiter_tick(delta)


# ---------------------------------------------------------------- chef
func _chef_tick(delta: float) -> void:
	match state:
		"idle":
			var o: Dictionary = game.take_order()
			if o.is_empty():
				return
			order = o
			state = "cooking"
			# specialists (sushi master, pizza maker, grill master...) cook their kind of dish faster
			cook_total = game.cook_time(o.dish) * cook_mult() * Kitchen.speed_for(data, o.dish)
			cook_left = cook_total
			rotation.y = PI
			set_pose("Interact")
			# what's cooking shows on the stove: a pot for noodles and curries, a pan for the grill,
			# a cutting board for sushi and salads, a baking tray, a bowl for cold desserts
			var tool: Array = Kitchen.tool_for(o.dish)
			_uses_steam = tool[1]
			_pan = game.make_model(tool[0])
			game.add_child(_pan)
			_pan.global_position = Vector3(stove_x - 0.45, 1.22, game.STOVE_Z + 0.25)
			if steam:
				steam.emitting = _uses_steam
		"cooking":
			# the guest has gone (walked out, or sent home): stop and take the next order
			if not game._order_alive(order):
				_stop_cooking()
				return
			if fire:
				_fire_left -= delta
				if _fire_left <= 0.0:
					# nobody put it out: it burns out and the dish is ruined
					put_out_fire(false)
				return
			if game.power_out:
				if steam:
					steam.emitting = false
				return
			if steam and _uses_steam and not steam.emitting and cook_left > 0.0:
				steam.emitting = true
			# mishap: now and then a pan catches fire (less often for experienced chefs)
			if _uses_steam and cook_left > 0.5 and randf() < delta * game.fire_rate() * (1.0 - 0.15 * (level - 1)):
				_start_fire()
				return
			cook_left -= delta
			if cook_left > 0.0:
				return
			var slot: int = game.reserve_pass_slot(stove_x)
			if slot < 0:
				cook_left = 0.0  # wait for space on the pass
				set_pose("Idle")
				return
			if _pan:
				_pan.queue_free()
				_pan = null
			if steam:
				steam.emitting = false
			order.slot = slot
			carry(game.make_plate(order.dish))
			state = "to_pass"
			walk([Vector3(game.pass_x[slot], 0, game.PASS_Z - 1.45)])


func _stop_cooking() -> void:
	if _pan:
		_pan.queue_free()
		_pan = null
	if steam:
		steam.emitting = false
	if fire:
		fire.queue_free()
		fire = null
	order = {}
	state = "idle"
	set_pose("Idle")


func _start_fire() -> void:
	fire = game.make_fire(Vector3(stove_x - 0.45, 1.3, game.STOVE_Z + 0.25))
	_fire_left = 9.0
	if steam:
		steam.emitting = false
	set_pose("Idle")
	react("alert")
	game.on_pan_fire(self)


## Out goes the fire: tapped in time the chef carries on; left to burn out, the dish is ruined
## and has to be cooked again.
func put_out_fire(tapped: bool) -> void:
	if fire == null:
		return
	fire.queue_free()
	fire = null
	set_pose("Interact")
	if not tapped:
		cook_left = cook_total
		game.on_dish_burnt(self)


func _on_arrived() -> void:
	if role == "chef":
		match state:
			"to_pass":
				game.put_on_pass(drop(), order)
				order = {}
				add_xp(1)
				state = "returning"
				walk([home])
			"returning":
				state = "idle"
				rotation.y = PI
		return
	match state:
		"to_pickup":
			carry(game.take_from_pass(task.item))
			var c = task.item.customer
			# mishap: a slippery plate (less often for experienced waiters); the dish is made again
			if is_instance_valid(c) and c.state == "waiting_food" and randf() < game.drop_chance() * (1.0 - 0.15 * (level - 1)):
				game.plate_dropped(self, drop(), {"customer": c, "dish": c.dish})
				task = {}
				_go_home()
				return
			if is_instance_valid(c) and c.state == "waiting_food":
				state = "delivering"
				walk(game.route(position, c.seat.stand_waiter))
			else:
				drop().queue_free()
				_go_home()
		"delivering":
			var c = task.item.customer
			var plate := drop()
			if is_instance_valid(c) and c.state == "waiting_food":
				face_toward(c.global_position)
				c.serve(plate)
				add_xp(1)
			else:
				plate.queue_free()
			task = {}
			_go_home()
		"to_clean":
			face_toward(task.table.center)
			state = "cleaning"
			_timer = game.clean_time()
			set_pose("PickUp", false)
		"returning":
			state = "idle"
			rotation.y = 0.0


# -------------------------------------------------------------- waiter
func _waiter_tick(delta: float) -> void:
	if state == "cleaning":
		_timer -= delta
		if _timer <= 0.0:
			game.clean_table(task.table)
			add_xp(1)
			task = {}
			_go_home()
		return
	if state != "idle" and state != "returning":
		return
	var item: Dictionary = game.claim_pass_item()
	if not item.is_empty():
		task = {"item": item}
		state = "to_pickup"
		walk(game.route(position, Vector3(game.pass_x[item.slot], 0, game.PASS_Z + 1.3)))
		return
	var t: Dictionary = game.claim_dirty_table()
	if not t.is_empty():
		task = {"table": t}
		state = "to_clean"
		walk(game.route(position, t.clean_stand))


# ---------------------------------------------------------- levels
func role_title() -> String:
	return tr("Chef") if role == "chef" else tr("Server")


func cook_mult() -> float:
	return 1.0 - 0.08 * (level - 1)


func xp_to_next() -> int:
	return LEVEL_XP[level] - xp if level < MAX_LEVEL else 0


func add_xp(amount: int) -> void:
	xp += amount
	var leveled := false
	while level < MAX_LEVEL and xp >= LEVEL_XP[level]:
		level += 1
		leveled = true
	if leveled:
		_apply_level()
		react("levelup")
		game.staff_leveled(self)


func set_progress(saved_xp: int) -> void:
	xp = saved_xp
	while level < MAX_LEVEL and xp >= LEVEL_XP[level]:
		level += 1
	_apply_level()


## Waiters walk faster with each level; chefs cook faster (see cook_mult).
func _apply_level() -> void:
	var lvl_speed := 1.0 + (0.06 * (level - 1) if role == "waiter" else 0.0)
	speed = base_speed * float(stats.walk_speed_mult) * lvl_speed


func _go_home() -> void:
	state = "returning"
	walk(game.route(position, home))
