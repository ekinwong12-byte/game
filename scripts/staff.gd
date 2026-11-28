class_name Staff
extends Actor
## Chefs cook orders at their stove and put plates on the pass.
## Waiters carry plates from the pass to guests and clear dirty tables.

var role := "chef"        # chef or waiter
var state := "idle"       # chef: idle, cooking, to_pass, returning
                          # waiter: idle, returning, to_pickup, delivering, to_clean, cleaning
var home := Vector3.ZERO
var stove_x := 0.0
var order: Dictionary = {}
var task: Dictionary = {}
var cook_total := 1.0
var cook_left := 0.0
var _pan: Node3D
var _timer := 0.0


func begin(g: Node3D, scene: PackedScene, r: String, home_pos: Vector3) -> void:
	game = g
	role = r
	home = home_pos
	speed = 4.2 if role == "waiter" else 3.6
	setup_model(scene, 0.85, role == "waiter")
	position = home
	arrived.connect(_on_arrived)
	if role == "chef":
		rotation.y = PI  # face the stove
		_add_chef_hat()


func _add_chef_hat() -> void:
	var hat := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.32
	cyl.bottom_radius = 0.26
	cyl.height = 0.45
	hat.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.97, 0.97, 0.95)
	hat.material_override = mat
	var head := model.find_child("*Head*", true, false)
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel and skel.find_bone("head") >= 0:
		var att := BoneAttachment3D.new()
		skel.add_child(att)
		att.bone_name = "head"
		att.add_child(hat)
		hat.position = Vector3(0, 1.12, 0)
	elif head:
		head.add_child(hat)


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
			if not o.is_empty():
				order = o
				state = "cooking"
				cook_total = game.cook_time(o.dish)
				cook_left = cook_total
				rotation.y = PI
				play("Interact")
				_pan = game.make_model("pan_A" if game.has_model("pan_A") else "food_ingredient_burger_cooked")
				game.add_child(_pan)
				_pan.global_position = Vector3(stove_x, 1.22, game.STOVE_Z + 0.2)
		"cooking":
			cook_left -= delta
			if cook_left <= 0.0:
				if _pan:
					_pan.queue_free()
					_pan = null
				var slot: int = game.reserve_pass_slot()
				if slot < 0:
					cook_left = 0.0  # wait for space on the pass
					play("Idle")
					return
				order.slot = slot
				carry(game.make_plate(order.dish))
				state = "to_pass"
				walk([Vector3(game.PASS_SLOTS[slot], 0, game.PASS_Z - 1.45)])


func _on_arrived() -> void:
	if role == "chef":
		match state:
			"to_pass":
				var plate := drop()
				game.put_on_pass(plate, order)
				order = {}
				state = "returning"
				walk([home])
			"returning":
				state = "idle"
				rotation.y = PI
	else:
		match state:
			"to_pickup":
				var plate: Node3D = game.take_from_pass(task.item)
				carry(plate)
				var c = task.item.customer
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
				else:
					plate.queue_free()
				task = {}
				_go_home()
			"to_clean":
				face_toward(task.seat.pos)
				state = "cleaning"
				_timer = 0.7
				play("PickUp", false)
			"returning":
				state = "idle"
				rotation.y = 0.0


# -------------------------------------------------------------- waiter
func _waiter_tick(delta: float) -> void:
	if state == "cleaning":
		_timer -= delta
		if _timer <= 0.0:
			game.clean_seat(task.seat)
			task = {}
			_go_home()
		return
	if state != "idle" and state != "returning":
		return
	var item: Dictionary = game.claim_pass_item()
	if not item.is_empty():
		task = {"item": item}
		state = "to_pickup"
		walk(game.route(position, Vector3(game.PASS_SLOTS[item.slot], 0, game.PASS_Z + 1.35)))
		return
	var s: Dictionary = game.claim_dirty_seat()
	if not s.is_empty():
		task = {"seat": s}
		state = "to_clean"
		walk(game.route(position, s.stand_waiter))


func _go_home() -> void:
	state = "returning"
	walk(game.route(position, home))
