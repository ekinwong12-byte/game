extends Camera3D
## A cozy, tilted follow camera. Mouse wheel or +/- to zoom.

var target: Node3D
var zoom := 1.0
var _focus := Vector3.ZERO
const OFFSET := Vector3(0, 9.0, 9.5)


func _ready() -> void:
	fov = 42.0
	near = 0.3
	far = 300.0
	current = true
	if target != null:
		_focus = target.global_position


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom - 0.08, 0.55, 1.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom + 0.08, 0.55, 1.5)


## Jump straight to the target (after walking through a door).
func snap() -> void:
	if target != null:
		_focus = target.global_position + Vector3(0, 0.6, 0)
		global_position = _focus + OFFSET * zoom
		look_at(_focus, Vector3.UP)


func _process(delta: float) -> void:
	if Input.is_action_pressed("zoom_in"):
		zoom = clampf(zoom - delta, 0.55, 1.5)
	if Input.is_action_pressed("zoom_out"):
		zoom = clampf(zoom + delta, 0.55, 1.5)
	if target == null:
		return
	var want := target.global_position + Vector3(0, 0.6, 0)
	_focus = _focus.lerp(want, clampf(delta * 5.0, 0.0, 1.0))
	global_position = _focus + OFFSET * zoom
	look_at(_focus, Vector3.UP)
