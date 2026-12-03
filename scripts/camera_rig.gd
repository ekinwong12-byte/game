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
var pan_limit := PAN_LIMIT

var focus := HOME_FOCUS
var zoom := 1.0
var _target_focus := HOME_FOCUS
var _target_zoom := 1.0
var _dragging := false
var _touches := {}           # finger index -> screen position
var _pinch_dist := 0.0
var _pinch_mid := Vector2.ZERO
## How far (in pixels) the current touch has moved; taps that moved further are pans, not clicks.
var drag_distance := 0.0
var _last_us := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	fov = 34.0
	# the camera is always 13-70 m away, so a tight depth range gives phones (with less precise
	# depth buffers) enough precision to keep floors, rugs and shadows from fighting (flickering)
	near = 1.0
	far = 320.0
	_apply()


## Centre the default view on the (possibly expanded) restaurant.
func set_home(center_x: float, zoom_for_width := 1.0) -> void:
	home_focus = Vector3(center_x, 0, 1.6)
	_target_focus = home_focus
	_target_zoom = clampf(zoom_for_width, ZOOM_MIN, ZOOM_MAX)


func reset_view() -> void:
	_target_focus = home_focus
	_target_zoom = 1.0


## Zooms by a factor (<1 zooms in). With a screen point, the ground under that point stays put,
## so you zoom towards your fingers or the mouse cursor.
func zoom_by(factor: float, at := Vector2(-1, -1)) -> void:
	var old := _target_zoom
	_target_zoom = clampf(_target_zoom * factor, ZOOM_MIN, ZOOM_MAX)
	if at.x < 0.0 or is_equal_approx(old, _target_zoom):
		return
	var g = _ground_at(at)
	if g == null:
		return
	# the camera looks at `focus`; zooming scales the view around focus, so move focus towards
	# the point by the same proportion to keep that point under the finger/cursor
	var ratio := _target_zoom / old
	var p: Vector3 = g
	_target_focus = p + (_target_focus - p) * ratio
	_target_focus.y = 0.0
	_clamp()


func _ground_at(screen: Vector2):
	var o := project_ray_origin(screen)
	var d := project_ray_normal(screen)
	if absf(d.y) < 0.0001:
		return null
	var t := -o.y / d.y
	return o + d * t if t > 0.0 else null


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
				_pinch_mid = _finger_mid()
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
			# pinch: zoom by the change in finger spread, towards the point between the fingers,
			# and pan only by how far that midpoint moves (not by each finger's own movement)
			var d := _finger_spread()
			var mid := _finger_mid()
			if _pinch_dist > 10.0 and d > 10.0:
				zoom_by(_pinch_dist / d, mid)
			_pan_pixels(mid - _pinch_mid)
			_pinch_dist = d
			_pinch_mid = mid
			drag_distance += 100.0  # a pinch is never a tap


func _finger_mid() -> Vector2:
	var pts := _touches.values()
	return (pts[0] + pts[1]) * 0.5 if pts.size() >= 2 else Vector2.ZERO


func _finger_spread() -> float:
	var pts := _touches.values()
	return pts[0].distance_to(pts[1]) if pts.size() >= 2 else 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMagnifyGesture:
		zoom_by(1.0 / maxf(event.factor, 0.01))
	elif event is InputEventPanGesture:
		_pan_pixels(-event.delta * 12.0)
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			# trackpads send many tiny scroll events: scale by how much was actually scrolled
			# (factor), so a small swipe zooms a little instead of one full notch per event
			var amount: float = event.factor if event.factor > 0.0 else 1.0
			if OS.has_feature("web"):
				amount /= 3.0   # browsers report one wheel notch (deltaY 100) as a factor of ~3
			var step := pow(1.1, clampf(amount, 0.02, 3.0))
			zoom_by(1.0 / step if event.button_index == MOUSE_BUTTON_WHEEL_UP else step, event.position)
		elif event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_pan_pixels(event.relative)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R and keys_enabled:
		reset_view()


func _process(_delta: float) -> void:
	# real elapsed time, so the camera feels the same at any game speed, paused or at 30 fps
	var now := Time.get_ticks_usec()
	var real_delta := clampf((now - _last_us) / 1000000.0, 0.0, 0.1) if _last_us > 0 else 1.0 / 60.0
	_last_us = now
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
	_target_focus.x = clampf(_target_focus.x, home_focus.x - pan_limit.x, home_focus.x + pan_limit.x)
	_target_focus.z = clampf(_target_focus.z, home_focus.z - pan_limit.y, home_focus.z + pan_limit.y)


func _apply() -> void:
	position = focus + HOME_OFFSET * zoom
	look_at(focus)
