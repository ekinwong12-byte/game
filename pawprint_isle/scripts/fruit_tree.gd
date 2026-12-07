extends StaticBody3D
## A tree. Shake it (E) and any fruit drops to the ground. Fruit grows back after a few hours.
## Planted trees start as a sapling and grow into a full fruit tree.

var key := ""
var kind := "round"        # round / palm / cedar
var fruit := ""            # item id hanging on it, or "" for none
var planted_at := -1.0     # unix time for planted trees; -1 for wild ones
var reach := 1.9

var _rng := RandomNumberGenerator.new()
var _crown: Node3D
var _spots: Array = []
var _fruit_nodes: Array = []
var _stage := -1
var _check := 0.0
var _shaking := false


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("tree")
	_rng.seed = hash(key)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.32
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	add_child(shape)
	_refresh()


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 5.0
		_refresh()


func _grow_stage() -> int:
	if planted_at < 0.0:
		return 2
	var age: float = Game.now_unix() - planted_at
	if age < Game.TREE_GROW * 0.34:
		return 0
	if age < Game.TREE_GROW:
		return 1
	return 2


func _refresh() -> void:
	var stage := _grow_stage()
	if stage != _stage:
		_stage = stage
		for c in get_children():
			if c is Node3D and not (c is CollisionShape3D):
				c.queue_free()
		_fruit_nodes.clear()
		if stage == 0:
			_build_sprout(0.45)
		elif stage == 1:
			_build_sprout(1.0)
		else:
			var built := Models.build_tree(kind, _rng)
			add_child(built["node"])
			_crown = built["crown"]
			_spots = built["spots"]
		for c in get_children():
			if c is CollisionShape3D:
				c.disabled = stage < 2
	if _stage == 2 and fruit != "" and _fruit_nodes.is_empty() and _has_fruit():
		for s in _spots:
			var f := Models.build_fruit(fruit)
			f.position = s
			_crown.add_child(f)
			_fruit_nodes.append(f)


func _build_sprout(size: float) -> void:
	var n := Node3D.new()
	Models.blob_shadow(n, 0.3 * size)
	Models.part(n, Models.cylinder(0.03 * size, 0.05 * size, 0.6 * size, 6), Models.TRUNK, Vector3(0, 0.3 * size, 0))
	for i in range(3):
		var a := TAU * i / 3.0
		Models.part(n, Models.sphere(0.14 * size), Color(0.45, 0.78, 0.35), Vector3(cos(a) * 0.12 * size, 0.62 * size, sin(a) * 0.12 * size),
			Vector3(1.3, 0.5, 1.0), Vector3(0, -a, 0.3))
	add_child(n)


func _has_fruit() -> bool:
	return Game.now_unix() >= float(Game.trees.get(key, 0.0))


func get_prompt() -> String:
	if _shaking:
		return ""
	if _stage == 0:
		return "Look at the little sprout"
	if _stage == 1:
		return "Look at the young tree"
	return "Shake the tree"


func interact(_player) -> void:
	if _stage < 2:
		var left := maxf(0.0, (planted_at + Game.TREE_GROW) - Game.now_unix())
		Game.toast.emit("It's growing! About %d min until it's a full tree." % ceili(left / 60.0))
		return
	_shake()


func _shake() -> void:
	_shaking = true
	Sound.play("rustle", -3.0)
	var tw := create_tween()
	for i in range(4):
		tw.tween_property(_crown, "rotation:z", 0.08 if i % 2 == 0 else -0.08, 0.07)
	tw.tween_property(_crown, "rotation:z", 0.0, 0.07)
	tw.tween_callback(func(): _shaking = false)
	if not _fruit_nodes.is_empty():
		for f in _fruit_nodes:
			var drop_at: Vector3 = global_position + Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(0.6, 1.4)).rotated(Vector3.UP, _rng.randf() * TAU)
			if Game.island != null and not Game.island.is_walkable(drop_at.x, drop_at.z):
				drop_at = global_position + Vector3(0, 0, 1.0)
			Game.world.spawn_pickup(fruit, drop_at, f.global_position)
			f.queue_free()
		_fruit_nodes.clear()
		Game.trees[key] = Game.now_unix() + Game.FRUIT_REGROW
	elif not Game.did_today("branch_" + key) and _rng.randf() < 0.35:
		Game.mark_today("branch_" + key)
		Game.world.spawn_pickup("branch", global_position + Vector3(0.8, 0, 0.9), global_position + Vector3(0, 2.5, 0))
	else:
		Game.toast.emit("Rustle rustle...")
