class_name CameraRig
extends Camera3D
## Zoom with the mouse wheel, pan with right/middle-drag or WASD/arrow keys, R resets.
## Works while the game is paused (speed 0) so you can look around.

const HOME_FOCUS := Vector3(0.6, 0, 1.6)
const HOME_OFFSET := Vector3(3.4, 26, 23.4)   # from the focus point to the camera
const ZOOM_MIN := 0.38
const ZOOM_MAX := 1.15
const PAN_LIMIT := Vector2(16, 12)

var focus := HOME_FOCUS
var zoom := 1.0
var _target_focus := HOME_FOCUS
var _target_zoom := 1.0
var _dragging := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	fov = 34.0
	_apply()


func reset_view() -> void:
	_target_focus = HOME_FOCUS
	_target_zoom = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_target_zoom = clampf(_target_zoom * 0.9, ZOOM_MIN, ZOOM_MAX)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_target_zoom = clampf(_target_zoom * 1.1, ZOOM_MIN, ZOOM_MAX)
		elif event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		var k := 0.045 * zoom
		_target_focus += Vector3(-event.relative.x * k, 0, -event.relative.y * k)
		_clamp()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R:
		reset_view()


func _process(delta: float) -> void:
	var real_delta := delta / maxf(Engine.time_scale, 0.001) if Engine.time_scale > 0.0 else 1.0 / 60.0
	real_delta = minf(real_delta, 0.1)
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.z -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.z += 1
	if move != Vector3.ZERO:
		_target_focus += move.normalized() * 14.0 * zoom * real_delta
		_clamp()
	var t := clampf(real_delta * 8.0, 0.0, 1.0)
	focus = focus.lerp(_target_focus, t)
	zoom = lerpf(zoom, _target_zoom, t)
	_apply()


func _clamp() -> void:
	_target_focus.x = clampf(_target_focus.x, HOME_FOCUS.x - PAN_LIMIT.x, HOME_FOCUS.x + PAN_LIMIT.x)
	_target_focus.z = clampf(_target_focus.z, HOME_FOCUS.z - PAN_LIMIT.y, HOME_FOCUS.z + PAN_LIMIT.y)


func _apply() -> void:
	position = focus + HOME_OFFSET * zoom
	look_at(focus)
