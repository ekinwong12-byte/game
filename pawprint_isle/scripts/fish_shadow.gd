extends Node3D
## A fish shadow swimming in the sea or the pond. Cast your bobber close to it and it'll come
## to nibble... wait for the real bite, then reel in!

var species := ""
var where := "sea"
var home := Vector3.ZERO
var state := "free"         # free / approach / nibble / flee
var _t := 0.0
var _target := Vector3.ZERO
var _bait := Vector3.ZERO
var _player = null
var _nibbles := 0
var _next := 0.0
var _mesh: MeshInstance3D


func _ready() -> void:
	add_to_group("fish")
	var size := float(Data.item(species).get("size", 2))
	_mesh = MeshInstance3D.new()
	_mesh.mesh = Models.sphere(0.5, 12)
	_mesh.material_override = Models.mat(Color(0.05, 0.12, 0.2, 0.45))
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := 0.25 + size * 0.16
	_mesh.scale = Vector3(s * 0.6, 0.02, s * 1.3)
	add_child(_mesh)
	global_position = Vector3(home.x, Island.WATER_Y - 0.08, home.z)
	_pick_target()


func _pick_target() -> void:
	for i in range(10):
		var a := randf() * TAU
		var p := home + Vector3(cos(a), 0, sin(a)) * randf_range(0.5, 3.5)
		if Game.island != null and Game.island.height_at(p.x, p.z) < Island.WATER_Y - 0.25:
			_target = p
			return
	_target = home


func _swim_to(p: Vector3, speed: float, delta: float) -> bool:
	var d := p - global_position
	d.y = 0
	if d.length() < 0.06:
		return true
	var step := minf(d.length(), speed * delta)
	global_position += d.normalized() * step
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), clampf(delta * 6.0, 0.0, 1.0))
	return false


func _process(delta: float) -> void:
	_t += delta
	global_position.y = Island.WATER_Y - 0.08
	match state:
		"free":
			if _swim_to(_target, 0.6, delta):
				_pick_target()
		"approach":
			var stop := _bait - Vector3(sin(rotation.y), 0, cos(rotation.y)) * 0.35
			if _swim_to(stop, 0.9, delta):
				state = "nibble"
				_nibbles = randi_range(1, 4)
				_next = randf_range(0.7, 1.6)
		"nibble":
			_next -= delta
			if _next <= 0.0:
				if _nibbles > 0:
					_nibbles -= 1
					_next = randf_range(0.8, 1.8)
					if _player != null and is_instance_valid(_player):
						_player.on_nibble()
					var tw := create_tween()
					tw.tween_property(self, "global_position", global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) * 0.12, 0.08)
					tw.tween_property(self, "global_position", global_position, 0.15)
				else:
					state = "bite"
					if _player != null and is_instance_valid(_player):
						_player.on_bite()
		"flee":
			var away := Vector3(-sin(rotation.y), 0, -cos(rotation.y))
			global_position += away * delta * 3.0
			_mesh.transparency = minf(1.0, _mesh.transparency + delta)
			if _mesh.transparency >= 1.0:
				queue_free()


func go_for_bait(p: Vector3, player) -> void:
	_bait = p
	_player = player
	state = "approach"


func release() -> void:
	if state == "flee":
		return
	state = "free"
	_player = null


func flee() -> void:
	state = "flee"
	_player = null
