class_name Actor
extends Node3D
## Shared base for customers and staff: loads a KayKit character, walks along
## waypoint paths, plays animations and can carry an item in front of itself.

signal arrived

const KEEP_PARTS := ["Arm", "Body", "Head", "Leg", "Cape", "Hat", "Helmet"]
const CARRY_OFFSET := Vector3(0, 1.35, 0.55)

var game  # main.gd
var speed := 3.0
var model: Node3D
var anim: AnimationPlayer
var path: Array[Vector3] = []
var carried: Node3D
var _anim_name := ""


func setup_model(scene: PackedScene, model_scale := 0.85, show_hat := true) -> void:
	model = scene.instantiate()
	model.scale = Vector3.ONE * model_scale
	add_child(model)
	_strip_props(model, show_hat)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	play("Idle")


## Hide weapons, shields, books and mugs: keep only body parts and outfits.
func _strip_props(node: Node, show_hat: bool) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var keep := false
			for part in KEEP_PARTS:
				if part in String(child.name):
					keep = true
			if not show_hat and ("Hat" in String(child.name) or "Helmet" in String(child.name)):
				keep = false
			child.visible = keep
		_strip_props(child, show_hat)


func play(anim_name: String, loop := true, blend := 0.2) -> void:
	if anim == null or _anim_name == anim_name or not anim.has_animation(anim_name):
		return
	anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	anim.play(anim_name, blend)
	_anim_name = anim_name


func walk(points: Array) -> void:
	path.clear()
	for p in points:
		path.append(Vector3(p.x, 0.0, p.z))
	if path.is_empty():
		arrived.emit()
		return
	play("Walking_A")


func is_walking() -> bool:
	return not path.is_empty()


func face_toward(target: Vector3) -> void:
	var d := target - global_position
	if Vector2(d.x, d.z).length() > 0.01:
		rotation.y = atan2(d.x, d.z)


func tick_move(delta: float) -> void:
	if path.is_empty():
		return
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
			play("Idle")
			arrived.emit()
	else:
		position += to / dist * step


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
