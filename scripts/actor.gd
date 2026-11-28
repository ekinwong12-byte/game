class_name Actor
extends Node3D
## Shared base for customers and staff: gets its character from BistroCharacterFactory,
## walks along waypoint paths, animates and can carry an item.
## Walking and idling are driven by BistroCharacterFactory.animate_character() every frame;
## special poses (sitting, cooking, picking up) override it via set_pose().

signal arrived

const CARRY_OFFSET := Vector3(0, 1.35, 0.55)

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
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	speed = base_speed * float(stats.walk_speed_mult)


func display_name() -> String:
	return data.get("name", "")


func set_pose(anim_name: String, loop := true) -> void:
	pose = anim_name
	if anim == null or anim_name == "" or not anim.has_animation(anim_name):
		return
	anim.speed_scale = 1.0
	anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	if anim.current_animation != anim_name:
		anim.play(anim_name, 0.2)


func walk(points: Array) -> void:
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
			position += to / dist * step
	if pose == "":
		BistroCharacterFactory.animate_character(model, _anim_time, is_walking())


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
