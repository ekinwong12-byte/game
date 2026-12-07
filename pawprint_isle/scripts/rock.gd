extends StaticBody3D
## A rock. Tap it once a day and something pops out: pebbles, clay, and sometimes a gem.

var key := ""
var reach := 1.9
var _rng := RandomNumberGenerator.new()
var _model: Node3D


func _ready() -> void:
	add_to_group("interactable")
	_rng.seed = hash(key)
	_model = Models.build_rock(_rng)
	add_child(_model)
	var shape := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.65
	shape.shape = sp
	shape.position.y = 0.3
	add_child(shape)


func get_prompt() -> String:
	return "Tap the rock" if not Game.did_today("rock_" + key) else "Look at the rock"


func interact(_player) -> void:
	if Game.did_today("rock_" + key):
		Sound.play("tap", -8.0, 0.8)
		Game.toast.emit("It's just a rock. Come back tomorrow!")
		return
	Game.mark_today("rock_" + key)
	Sound.play("tap", -2.0)
	var tw := create_tween()
	tw.tween_property(_model, "scale", Vector3(1.12, 0.88, 1.12), 0.06)
	tw.tween_property(_model, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_ELASTIC)
	var r := randf()
	var drops := ["pebble", "pebble"]
	if r < 0.08:
		drops = ["amethyst"]
	elif r < 0.4:
		drops = ["clay", "pebble"]
	for i in range(drops.size()):
		var a := randf() * TAU
		var to := global_position + Vector3(cos(a), 0, sin(a)) * 1.1
		if Game.island != null:
			to.y = Game.island.height_at(to.x, to.z)
			if not Game.island.is_walkable(to.x, to.z):
				to = global_position + Vector3(0, 0, 1.1)
		Game.world.spawn_pickup(drops[i], to, global_position + Vector3(0, 0.8, 0))
