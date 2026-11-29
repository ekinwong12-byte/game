class_name Actor
extends Node3D
## Shared base for customers and staff: gets its character from BistroCharacterFactory,
## walks along waypoint paths, animates and can carry an item.
## Walking and idling are driven by BistroCharacterFactory.animate_character() every frame;
## special poses (sitting, cooking, picking up) override it via set_pose().

signal arrived

const CARRY_OFFSET := Vector3(0, 1.35, 0.55)
const PERSONAL_SPACE := 0.8

var game  # main.gd
var data: Dictionary = {}      # catalog entry (id, name, palette, gameplay_stats, ...)
var stats: Dictionary = {}     # gameplay_stats with defaults filled in
var base_speed := 3.0
var speed := 3.0
var model: Node3D
var anim: AnimationPlayer
var path: Array[Vector3] = []
var carried: Node3D
var pose := ""                 # "" = let the factory animate walking/idle
var _anim_time := 0.0


func setup_character(entry: Dictionary) -> void:
	data = entry
	stats = BistroCharacterFactory.stats_of(entry)
	model = game.factory.instantiate_entry(entry)
	add_child(model)
	if game.visuals:
		game.visuals.contact_shadow(self, Vector2(0.95, 0.95) * model.scale.x * 1.1)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	speed = base_speed * float(stats.walk_speed_mult)


func display_name() -> String:
	return tr(data.get("name", ""))


func set_pose(anim_name: String, loop := true) -> void:
	pose = anim_name
	if anim == null or anim_name == "" or not anim.has_animation(anim_name):
		return
	anim.speed_scale = 1.0
	anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	if anim.current_animation != anim_name:
		anim.play(anim_name, 0.2)


func walk(points: Array) -> void:
	position.y = 0.0   # standing up from a seat
	path.clear()
	for p in points:
		path.append(Vector3(p.x, 0.0, p.z))
	pose = ""
	if path.is_empty():
		arrived.emit()


func is_walking() -> bool:
	return not path.is_empty()


func face_toward(target: Vector3) -> void:
	var d := target - global_position
	if Vector2(d.x, d.z).length() > 0.01:
		rotation.y = atan2(d.x, d.z)


func tick_move(delta: float) -> void:
	_anim_time += delta
	if not path.is_empty():
		var target := path[0]
		var to := target - position
		to.y = 0.0
		var dist := to.length()
		var step := speed * delta
		if dist > 0.001:
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), clampf(12.0 * delta, 0.0, 1.0))
		if dist <= step:
			position = Vector3(target.x, 0.0, target.z)
			path.pop_front()
			if path.is_empty():
				arrived.emit()
		else:
			var dir := to / dist
			position += dir * step
			if dist > 0.6:
				var side_step: Vector3 = _sidestep(dir) * delta
				if side_step != Vector3.ZERO and not game.is_blocked(position + side_step.normalized() * 0.3):
					position += side_step
	if pose == "":
		BistroCharacterFactory.animate_character(model, _anim_time, is_walking())
	_step_animation(delta)


var _anim_acc := randf() * 0.07   # staggered, so characters don't all update on the same frame


## On low-end devices animations are advanced a few times a second instead of every frame,
## which saves a lot of CPU with dozens of characters on screen.
func _step_animation(delta: float) -> void:
	if anim == null:
		return
	var hz: int = game.anim_hz
	if hz <= 0:
		if anim.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		return
	if anim.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_anim_acc += delta
	if _anim_acc >= 1.0 / hz:
		anim.advance(_anim_acc)
		_anim_acc = 0.0


## Steer sideways around anyone in our way so characters don't walk through each other.
## Only the sideways part is applied, so nobody gets pushed backwards or stuck.
func _sidestep(dir: Vector3) -> Vector3:
	var push := Vector3.ZERO
	for other in game.all_actors():
		if other == self or not is_instance_valid(other):
			continue
		var d: Vector3 = position - other.position
		d.y = 0.0
		var len := d.length()
		if len < PERSONAL_SPACE and len > 0.001:
			push += d / len * (PERSONAL_SPACE - len)
		elif len <= 0.001:
			push += Vector3(dir.z, 0, -dir.x) * 0.2
	if push == Vector3.ZERO:
		return push
	var side := Vector3(-dir.z, 0, dir.x)
	return side * side.dot(push) * 6.0


## Pops a small icon above the head: heart, star, storm or levelup.
static var _active_reactions := 0
const MAX_REACTIONS := 6


## Pops a small icon above the head. At most a few are on screen at once (and one per
## character); they run in real time so they never freeze in the air while the game is paused.
func react(kind: String) -> void:
	if _active_reactions >= MAX_REACTIONS or has_meta("reacting"):
		return
	_active_reactions += 1
	set_meta("reacting", true)
	var icon := Node3D.new()
	icon.tree_exiting.connect(func(): _active_reactions -= 1)   # also when the guest leaves early
	add_child(icon)
	icon.position = Vector3(0, 2.3, 0)
	match kind:
		"heart":
			var red := Color("ff4d6d")
			icon.add_child(Outfits._part(Outfits._sphere(0.16), red, Vector3(-0.11, 0.08, 0)))
			icon.add_child(Outfits._part(Outfits._sphere(0.16), red, Vector3(0.11, 0.08, 0)))
			icon.add_child(Outfits._part(Outfits._box(0.26, 0.26, 0.2), red, Vector3(0, -0.06, 0), Vector3(0, 0, PI / 4)))
		"star":
			var gold := Color("ffd23f")
			for i in 5:
				icon.add_child(Outfits._part(Outfits._box(0.09, 0.38, 0.09), gold, Vector3.ZERO, Vector3(0, 0, i * TAU / 5.0)))
			icon.add_child(Outfits._part(Outfits._sphere(0.12), gold, Vector3.ZERO))
		"storm":
			var grey := Color("6b7280")
			for p in [Vector3(-0.16, 0, 0), Vector3(0.16, 0, 0), Vector3(0, 0.1, 0)]:
				icon.add_child(Outfits._part(Outfits._sphere(0.17), grey, p))
			icon.add_child(Outfits._part(Outfits._box(0.07, 0.3, 0.07), Color("ffd23f"), Vector3(0.02, -0.25, 0), Vector3(0, 0, 0.4)))
		"levelup":
			var c := Color("7be07f")
			icon.add_child(Outfits._part(Outfits._box(0.12, 0.3, 0.12), c, Vector3(0, -0.06, 0)))
			icon.add_child(Outfits._part(Outfits._box(0.28, 0.08, 0.12), c, Vector3(-0.09, 0.12, 0), Vector3(0, 0, -PI / 4)))
			icon.add_child(Outfits._part(Outfits._box(0.28, 0.08, 0.12), c, Vector3(0.09, 0.12, 0), Vector3(0, 0, PI / 4)))
	icon.scale = Vector3.ONE * 0.1
	var tw := Visuals.ui_tween(icon)
	tw.tween_property(icon, "scale", Vector3.ONE * 0.85, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(icon, "position:y", 2.8, 1.0)
	tw.parallel().tween_property(icon, "rotation:y", TAU, 1.0)
	tw.tween_property(icon, "scale", Vector3.ONE * 0.01, 0.18)
	tw.tween_callback(func():
		remove_meta("reacting")
		icon.queue_free())


func carry(item: Node3D) -> void:
	carried = item
	if item.get_parent():
		item.get_parent().remove_child(item)
	add_child(item)
	item.position = CARRY_OFFSET
	item.rotation = Vector3.ZERO


func drop() -> Node3D:
	var item := carried
	carried = null
	if item and item.get_parent() == self:
		remove_child(item)
	return item
