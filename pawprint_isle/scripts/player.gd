extends CharacterBody3D
## You! Walk (WASD / arrows / stick), run (Shift), interact (E / Space).
## Also handles fishing: face the water with nothing else nearby and press E to cast.

const WALK := 3.4
const RUN := 6.2
const REACH := 1.7

var model: Node3D
var facing := Vector3(0, 0, 1)
var moving := 0.0
var running := false
var target = null            # the interactable you'd use right now
var fish_state := ""               # "", "waiting", "bite"
var bobber: Node3D = null
var hooked = null            # the fish shadow going for your bait
var _bite_time := 0.0
var _wait_time := 0.0
var _t := 0.0
var _exclaim: Label3D
var _rod: Node3D
var _net: Node3D
var _step := 0.0


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_to_group("player")
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.1
	shape.shape = cap
	shape.position.y = 0.55
	add_child(shape)
	_build_model()
	_exclaim = Label3D.new()
	_exclaim.text = "!"
	_exclaim.font_size = 120
	_exclaim.outline_size = 24
	_exclaim.modulate = Color(1.0, 0.35, 0.3)
	_exclaim.outline_modulate = Color.WHITE
	_exclaim.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_exclaim.no_depth_test = true
	_exclaim.position = Vector3(0, 1.75, 0)
	_exclaim.visible = false
	add_child(_exclaim)


## (Re)builds your character from Game.look. Called again after the wardrobe.
func rebuild_model() -> void:
	if model != null:
		model.free()
	_build_model()


func _build_model() -> void:
	model = Models.build_critter(Game.look_spec())
	model.name = "Model"
	add_child(model)
	model.rotation.y = atan2(facing.x, facing.z)
	# Fishing rod, held in the right paw, hidden until you fish.
	var arm := model.get_node("ArmR") as Node3D
	_rod = Node3D.new()
	_rod.position = Vector3(0, -0.22, 0.05)
	_rod.rotation = Vector3(-1.1, 0, 0)
	Models.part(_rod, Models.cylinder(0.012, 0.022, 1.3, 5), Color(0.6, 0.42, 0.28), Vector3(0, 0.6, 0))
	_rod.visible = false
	arm.add_child(_rod)
	# Bug net
	_net = Node3D.new()
	Models.part(_net, Models.cylinder(0.015, 0.02, 0.9, 5), Color(0.75, 0.55, 0.35), Vector3(0, 0.45, 0))
	Models.part(_net, Models.cylinder(0.2, 0.08, 0.3, 10), Color(0.95, 0.95, 1.0, 0.6), Vector3(0, 1.0, 0))
	_net.position = Vector3(0, -0.22, 0.05)
	_net.visible = false
	arm.add_child(_net)


func _blocked() -> bool:
	return Game.hud != null and Game.hud.is_blocking()


func _physics_process(delta: float) -> void:
	_t += delta
	var input := Vector2.ZERO
	if not _blocked():
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if fish_state != "":
		if input.length() > 0.3:
			_end_fishing("")
		input = Vector2.ZERO
		_update_fishing(delta)

	var dir := Vector3(input.x, 0, input.y)
	running = Input.is_action_pressed("run") and dir.length() > 0.2 and not _blocked()
	var speed := RUN if running else WALK
	var want := dir * speed
	velocity.x = move_toward(velocity.x, want.x, 40.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 40.0 * delta)
	velocity.y = 0.0

	# Never walk into the sea: test each axis separately so you slide along the shore.
	if Game.island != null:
		var p := global_position
		if not Game.island.is_walkable(p.x + velocity.x * delta * 3.0, p.z):
			velocity.x = 0.0
		if not Game.island.is_walkable(p.x, p.z + velocity.z * delta * 3.0):
			velocity.z = 0.0
	move_and_slide()
	if Game.island != null:
		global_position.y = maxf(Game.island.height_at(global_position.x, global_position.z), Island.WATER_Y - 0.06)

	var flat := Vector2(velocity.x, velocity.z).length()
	moving = flat / WALK
	if dir.length() > 0.2:
		facing = facing.slerp(dir.normalized(), clampf(delta * 14.0, 0.0, 1.0)).normalized()
	model.rotation.y = atan2(facing.x, facing.z)
	Models.animate(model, _t, moving)
	_footsteps(delta)
	_find_target()


func _footsteps(delta: float) -> void:
	if moving < 0.2:
		_step = 0.12
		return
	_step -= delta * (1.0 + moving * 0.6)
	if _step > 0.0:
		return
	_step = 0.34
	var p := global_position
	var snd := "step_grass"
	if Game.island.in_interior(p.x, p.z):
		snd = "step_wood"
	elif Game.island.inland(p.x, p.z) < Island.BEACH or Game.island.path_distance(p.x, p.z) < 1.1:
		snd = "step_sand"
	Sound.play(snd, -10.0, 1.0, 0.12)


# ---------------------------------------------------------------------------------------------
# Interaction
# ---------------------------------------------------------------------------------------------

func front_spot(dist := 1.4) -> Vector3:
	return global_position + facing * dist


func _find_target() -> void:
	target = null
	if fish_state != "" or _blocked():
		return
	var best := 999.0
	var me := Vector2(global_position.x, global_position.z)
	var fwd := Vector2(facing.x, facing.z)
	for n in get_tree().get_nodes_in_group("interactable"):
		if not n.has_method("get_prompt") or n.get_prompt() == "":
			continue
		var p: Vector3 = n.global_position
		var d := Vector2(p.x, p.z) - me
		var reach := REACH
		if "reach" in n:
			reach = float(n.reach)
		var dist := d.length()
		if dist > reach:
			continue
		var score := dist - (d.normalized().dot(fwd) * 0.6 if dist > 0.01 else 0.0)
		if score < best:
			best = score
			target = n


## What the prompt at the bottom of the screen should say.
func prompt_text() -> String:
	if fish_state == "waiting":
		return "Wait for a bite...  [E] Reel in"
	if fish_state == "bite":
		return "!!  [E] REEL IN NOW!"
	if target != null and is_instance_valid(target):
		return target.get_prompt()
	if _can_fish():
		return "Cast your line"
	return ""


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or event.is_echo():
		return
	if _blocked():
		return
	get_viewport().set_input_as_handled()
	try_interact()


## E / Space / the paw button.
func try_interact() -> void:
	if fish_state != "":
		_reel()
		return
	if target != null and is_instance_valid(target):
		_face(target.global_position)
		target.interact(self)
	elif _can_fish():
		_cast()


func _face(p: Vector3) -> void:
	var d := p - global_position
	d.y = 0
	if d.length() > 0.05:
		facing = d.normalized()
		model.rotation.y = atan2(facing.x, facing.z)


func swing_net() -> void:
	Sound.play("swoosh", -4.0)
	_net.visible = true
	var arm := model.get_node("ArmR") as Node3D
	var tw := create_tween()
	tw.tween_property(arm, "rotation:x", -2.4, 0.08)
	tw.tween_property(arm, "rotation:x", -0.6, 0.18)
	tw.tween_interval(0.3)
	tw.tween_callback(func(): _net.visible = false)


func celebrate() -> void:
	Models.cheer(model)


# ---------------------------------------------------------------------------------------------
# Fishing
# ---------------------------------------------------------------------------------------------

func _can_fish() -> bool:
	if Game.island == null:
		return false
	var a := front_spot(2.3)
	return Game.island.is_water(a.x, a.z) and Game.island.is_walkable(global_position.x, global_position.z)


func _cast() -> void:
	var spot := front_spot(2.3)
	spot.y = Island.WATER_Y
	fish_state = "waiting"
	_wait_time = 0.0
	_rod.visible = true
	Sound.play("cast", -4.0)
	get_tree().create_timer(0.4).timeout.connect(Sound.play.bind("plop", -8.0))
	bobber = Models.build_bobber()
	get_parent().add_child(bobber)
	bobber.global_position = global_position + Vector3(0, 1.2, 0)
	var tw := create_tween()
	tw.tween_property(bobber, "global_position", spot + Vector3(0, 0.6, 0), 0.25)
	tw.tween_property(bobber, "global_position", spot, 0.15)
	hooked = null
	if Game.world != null:
		hooked = Game.world.nearest_fish(spot, 5.5)
	if hooked != null:
		hooked.go_for_bait(spot, self)


func _update_fishing(delta: float) -> void:
	_wait_time += delta
	if fish_state == "waiting":
		if hooked == null or not is_instance_valid(hooked):
			hooked = null
			if _wait_time > 5.0:
				_end_fishing("Nothing's biting... Try casting near a fish shadow!")
	elif fish_state == "bite":
		_bite_time -= delta
		if bobber != null:
			bobber.global_position.y = Island.WATER_Y - 0.15
		if _bite_time <= 0.0:
			if hooked != null and is_instance_valid(hooked):
				hooked.flee()
			_end_fishing("It got away...")


## Called by the fish shadow when it nibbles the bait.
func on_nibble() -> void:
	if bobber == null:
		return
	Sound.play("plip", -6.0)
	var tw := create_tween()
	var y := Island.WATER_Y
	tw.tween_property(bobber, "global_position:y", y - 0.06, 0.07)
	tw.tween_property(bobber, "global_position:y", y, 0.12)


## Called by the fish shadow when it really bites: you have a moment to reel in.
func on_bite() -> void:
	fish_state = "bite"
	_bite_time = 0.75
	Sound.play("splash", -2.0)
	_exclaim.visible = true


func _reel() -> void:
	if fish_state == "bite" and hooked != null and is_instance_valid(hooked):
		var id: String = hooked.species
		hooked.queue_free()
		hooked = null
		_end_fishing("")
		if Game.add_item(id):
			celebrate()
			Game.hud.show_catch(id)
		return
	if hooked != null and is_instance_valid(hooked) and hooked.state != "approach":
		hooked.flee()
		_end_fishing("Too soon! It swam away.")
		return
	if hooked != null and is_instance_valid(hooked):
		hooked.flee()
	_end_fishing("")


func _end_fishing(msg: String) -> void:
	fish_state = ""
	_exclaim.visible = false
	_rod.visible = false
	if bobber != null and is_instance_valid(bobber):
		bobber.queue_free()
	bobber = null
	if hooked != null and is_instance_valid(hooked) and hooked.state != "free":
		hooked.release()
	hooked = null
	if msg != "":
		Game.toast.emit(msg)
