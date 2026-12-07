extends Node3D
## A bug wandering the island. Walk up slowly and press E to swing your net.
## Running nearby scares it away!

var species := ""
var anchor := Vector3.ZERO     # where it hangs around (a flower, a tree trunk, a patch of grass)
var reach := 1.8
var _move := "fly"
var _t := 0.0
var _speed := 1.0
var _fleeing := false
var _model: Node3D
var _wings: Array = []
var _glow: OmniLight3D
var _crawl_to := Vector3.ZERO
var _life := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("bug")
	_move = str(Data.item(species).get("move", "fly"))
	_t = randf() * 100.0
	_speed = randf_range(0.7, 1.2)
	_life = randf_range(150.0, 260.0)
	_model = _build_model()
	_model.scale = Vector3.ONE * 1.6
	add_child(_model)
	_crawl_to = anchor
	global_position = anchor
	if species == "firefly":
		_glow = OmniLight3D.new()
		_glow.light_color = Color(0.85, 1.0, 0.4)
		_glow.light_energy = 0.8
		_glow.omni_range = 1.5
		add_child(_glow)


func _process(delta: float) -> void:
	_t += delta
	_life -= delta
	for w in _wings:
		var wing := w as Node3D
		var side := 1.0 if wing.position.x > 0.0 else -1.0
		wing.rotation.z = side * (0.3 + absf(sin(_t * 22.0)) * 0.9)
	if _fleeing:
		global_position += Vector3(0.6, 2.2, -0.4) * delta * 3.0
		return
	match _move:
		"fly", "pond":
			var r := 1.6 if _move == "fly" else 2.2
			var pos := anchor + Vector3(sin(_t * 0.7 * _speed) * r, 1.0 + sin(_t * 1.9) * 0.35, cos(_t * 0.5 * _speed) * r)
			var ground := 0.0
			if Game.island != null:
				ground = maxf(Game.island.height_at(pos.x, pos.z), Island.WATER_Y)
			pos.y += ground
			var d := pos - global_position
			global_position = pos
			if d.length() > 0.001:
				rotation.y = atan2(d.x, d.z)
			# Drift around the island slowly.
			anchor += Vector3(sin(_t * 0.1), 0, cos(_t * 0.13)) * delta * 0.4
		"flower":
			global_position = anchor + Vector3(0, 0.42 + absf(sin(_t * 0.8)) * 0.03, 0)
			rotation.y = sin(_t * 0.3) * 2.0
		"tree":
			global_position = anchor
		"beach":
			var d2 := _crawl_to - global_position
			d2.y = 0
			if d2.length() < 0.1:
				var a := randf() * TAU
				_crawl_to = anchor + Vector3(cos(a), 0, sin(a)) * randf_range(0.5, 2.0)
				if Game.island != null and not Game.island.is_beach(_crawl_to.x, _crawl_to.z):
					_crawl_to = anchor
			else:
				global_position += d2.normalized() * delta * 0.5
				rotation.y = atan2(d2.x, d2.z) + PI / 2
			if Game.island != null:
				global_position.y = Game.island.height_at(global_position.x, global_position.z)
	if _glow != null:
		_glow.light_energy = 0.4 + absf(sin(_t * 2.5)) * 0.9
	if _life <= 0.0 and _far_from_player(12.0):
		queue_free()
		return
	# Spooked by running?
	if Game.player != null and Game.player.running:
		var pd: float = Game.player.global_position.distance_to(global_position)
		if pd < 3.2:
			flee()


func _far_from_player(dist: float) -> bool:
	return Game.player == null or Game.player.global_position.distance_to(global_position) > dist


func get_prompt() -> String:
	if _fleeing:
		return ""
	return "Catch the " + Data.item_name(species)


func interact(player) -> void:
	player.swing_net()
	var chance := 0.92
	var price := int(Data.item(species)["price"])
	if price >= 800:
		chance = 0.7
	elif price >= 250:
		chance = 0.82
	if randf() > chance:
		flee()
		Sound.play("error", -8.0)
		Game.toast.emit("Whoosh! It got away...")
		return
	if not Game.add_item(species):
		return
	player.celebrate()
	Game.hud.show_catch(species)
	queue_free()


func flee() -> void:
	if _fleeing:
		return
	_fleeing = true
	remove_from_group("interactable")
	if _move == "beach":
		# Crabs dig into the sand instead of flying.
		var tw := create_tween()
		tw.tween_property(self, "global_position:y", global_position.y - 0.4, 0.4)
		tw.tween_callback(queue_free)
		_move = "gone"
		_fleeing = false
		set_process(false)
		return
	get_tree().create_timer(2.0).timeout.connect(queue_free)


# ---------------------------------------------------------------------------------------------
# Models
# ---------------------------------------------------------------------------------------------

func _wing(parent: Node3D, side: float, col: Color, size: Vector3, z := 0.0) -> void:
	var w := Node3D.new()
	w.position = Vector3(0.015 * side, 0.02, z)
	parent.add_child(w)
	Models.part(w, Models.sphere(0.5, 10), col, Vector3(size.x * 0.5 * side, 0, 0), size)
	_wings.append(w)


func _build_model() -> Node3D:
	var n := Node3D.new()
	var col: Color = Data.item(species)["color"]
	var dark := Color(0.15, 0.12, 0.1)
	match species:
		"white_butterfly", "swallowtail", "blue_morpho", "moth":
			Models.part(n, Models.capsule(0.015, 0.09), dark, Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0))
			for s in [-1.0, 1.0]:
				_wing(n, s, col, Vector3(0.11, 0.01, 0.09), 0.02)
				_wing(n, s, col.darkened(0.12), Vector3(0.08, 0.01, 0.06), -0.03)
		"honeybee":
			Models.part(n, Models.sphere(0.04), col, Vector3.ZERO, Vector3(1, 1, 1.3))
			Models.part(n, Models.box(Vector3(0.082, 0.02, 0.012)), dark, Vector3(0, 0.03, 0.0))
			Models.part(n, Models.sphere(0.022), dark, Vector3(0, 0.005, 0.05))
			for s in [-1.0, 1.0]:
				_wing(n, s, Color(1, 1, 1, 0.6), Vector3(0.06, 0.005, 0.04))
		"ladybug":
			Models.part(n, Models.sphere(0.04), col, Vector3(0, 0.015, 0), Vector3(1, 0.6, 1.2))
			Models.part(n, Models.sphere(0.02), dark, Vector3(0, 0.01, 0.045))
			for p in [Vector3(0.018, 0.035, 0.01), Vector3(-0.018, 0.035, 0.01), Vector3(0.0, 0.04, -0.02)]:
				Models.part(n, Models.sphere(0.009), dark, p)
		"dragonfly":
			Models.part(n, Models.capsule(0.012, 0.16), Color(0.25, 0.6, 0.55), Vector3(0, 0, -0.03), Vector3.ONE, Vector3(PI / 2, 0, 0))
			Models.part(n, Models.sphere(0.02), Color(0.2, 0.4, 0.4), Vector3(0, 0, 0.05))
			for s in [-1.0, 1.0]:
				_wing(n, s, Color(0.85, 0.95, 1.0, 0.55), Vector3(0.12, 0.005, 0.025), 0.02)
				_wing(n, s, Color(0.85, 0.95, 1.0, 0.55), Vector3(0.11, 0.005, 0.025), -0.01)
		"firefly":
			Models.part(n, Models.capsule(0.012, 0.05), dark, Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0))
			Models.part(n, Models.sphere(0.018), col, Vector3(0, 0, -0.025), Vector3.ONE, Vector3.ZERO, "", 3.0)
			for s in [-1.0, 1.0]:
				_wing(n, s, Color(0.5, 0.45, 0.35, 0.8), Vector3(0.04, 0.005, 0.025))
		"cicada", "stag_beetle":
			Models.part(n, Models.sphere(0.045), col, Vector3.ZERO, Vector3(0.8, 0.5, 1.4))
			Models.part(n, Models.sphere(0.03), col.darkened(0.2), Vector3(0, 0, 0.065))
			if species == "stag_beetle":
				for s in [-1.0, 1.0]:
					Models.part(n, Models.capsule(0.008, 0.06), col.darkened(0.3), Vector3(0.015 * s, 0, 0.1), Vector3.ONE, Vector3(PI / 2, 0.4 * -s, 0))
		"hermit_crab":
			Models.part(n, Models.sphere(0.035), col, Vector3(0, 0.03, 0), Vector3(1.3, 0.7, 1))
			Models.part(n, Models.cylinder(0.0, 0.045, 0.08, 8), Color(0.95, 0.85, 0.7), Vector3(-0.03, 0.06, 0), Vector3.ONE, Vector3(0, 0, 1.2))
			for s in [-1.0, 1.0]:
				Models.part(n, Models.sphere(0.012), dark, Vector3(0.015 * s, 0.065, 0.03))
				Models.part(n, Models.sphere(0.016), col, Vector3(0.03 * s, 0.02, 0.04))
		_:
			Models.part(n, Models.sphere(0.04), col, Vector3.ZERO)
	return n
