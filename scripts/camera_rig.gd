class_name CameraRig
extends Camera3D
## Zoom with the mouse wheel, pan with right/middle-drag or WASD/arrow keys, R resets.
## On touch screens: drag with one finger to pan, pinch with two to zoom.
## Trackpad pinch/pan gestures work too. Works while the game is paused.

const HOME_FOCUS := Vector3(0.6, 0, 1.6)
var home_focus := HOME_FOCUS
var keys_enabled := true   # build mode uses R for rotate
const HOME_OFFSET := Vector3(3.4, 26, 23.4)   # from the focus point to the camera
const ZOOM_MIN := 0.38
const ZOOM_MAX := 1.9
const PAN_LIMIT := Vector2(22, 12)

var focus := HOME_FOCUS
var zoom := 1.0
var _target_focus := HOME_FOCUS
var _target_zoom := 1.0
var _dragging := false
var _touches := {}           # finger index -> screen position
var _pinch_dist := 0.0
## How far (in pixels) the current touch has moved; taps that moved further are pans, not clicks.
var drag_distance := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	fov = 34.0
	_apply()


## Centre the default view on the (possibly expanded) restaurant.
func set_home(center_x: float, zoom_for_width := 1.0) -> void:
	home_focus = Vector3(center_x, 0, 1.6)
	_target_focus = home_focus
	_target_zoom = clampf(zoom_for_width, ZOOM_MIN, ZOOM_MAX)


func reset_view() -> void:
	_target_focus = home_focus
	_target_zoom = 1.0


func zoom_by(factor: float) -> void:
	_target_zoom = clampf(_target_zoom * factor, ZOOM_MIN, ZOOM_MAX)


func _pan_pixels(rel: Vector2) -> void:
	var k := 0.045 * zoom * (720.0 / maxf(get_viewport().get_visible_rect().size.y, 1.0))
	_target_focus += Vector3(-rel.x * k, 0, -rel.y * k)
	_clamp()


func _input(event: InputEvent) -> void:
	# touch gestures are read before the GUI so a drag that starts on the HUD still pans
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			if _touches.size() == 1:
				drag_distance = 0.0
			if _touches.size() == 2:
				_pinch_dist = _finger_spread()
		else:
			_touches.erase(event.index)
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		drag_distance += event.relative.length()
		if TouchScroll.owns_touch():
			return
		if _touches.size() == 1:
			_pan_pixels(event.relative)
		elif _touches.size() >= 2:
			var d := _finger_spread()
			if _pinch_dist > 10.0 and d > 10.0:
				zoom_by(_pinch_dist / d)
			_pinch_dist = d
			_pan_pixels(event.relative * 0.5)
			drag_distance += 100.0  # a pinch is never a tap


func _finger_spread() -> float:
	var pts := _touches.values()
	return pts[0].distance_to(pts[1]) if pts.size() >= 2 else 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMagnifyGesture:
		zoom_by(1.0 / maxf(event.factor, 0.01))
	elif event is InputEventPanGesture:
		_pan_pixels(-event.delta * 12.0)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_target_zoom = clampf(_target_zoom * 0.9, ZOOM_MIN, ZOOM_MAX)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_target_zoom = clampf(_target_zoom * 1.1, ZOOM_MIN, ZOOM_MAX)
		elif event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_pan_pixels(event.relative)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R and keys_enabled:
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
	_target_focus.x = clampf(_target_focus.x, home_focus.x - PAN_LIMIT.x, home_focus.x + PAN_LIMIT.x)
	_target_focus.z = clampf(_target_focus.z, home_focus.z - PAN_LIMIT.y, home_focus.z + PAN_LIMIT.y)


func _apply() -> void:
	position = focus + HOME_OFFSET * zoom
	look_at(focus)
