class_name TouchControls
extends Control
## On-screen controls for phones and tablets.
##  - Floating joystick: touch anywhere on the left side and drag. Push to the edge to run.
##  - Big paw button (bottom right): interact / talk / catch / cast.
##  - Round Bag, Journal and Help buttons.
## Multi-touch: you can walk with one thumb and tap with the other.
## On a computer, F3 turns these on for testing and the mouse drives them.

signal action
signal open_bag
signal open_journal
signal open_help

const STICK_R := 70.0
const ACTION_R := 62.0
const SMALL_R := 34.0
const INK := Color(0.4, 0.27, 0.2)
const CORAL := Color(1.0, 0.56, 0.5)
const CREAM := Color(1.0, 0.985, 0.95)

var font: Font
var _stick_id := -99          # finger index holding the joystick, -99 = none, -2 = mouse
var _stick_origin := Vector2.ZERO
var _stick_vec := Vector2.ZERO
var _flash := {}              # button name -> msec when tapped (for a little squish)
var _last_touch_ms := -10000   # when we last saw a real touch (to ignore its fake mouse copy)


func _ready() -> void:
	# Must set offsets too: we're already in the tree, and plain set_anchors_preset() would keep
	# our old (zero) size, putting every button off-screen.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _buttons() -> Dictionary:
	var s := size
	return {
		"action": [Vector2(s.x - 118, s.y - 128), ACTION_R],
		"bag": [Vector2(s.x - 250, s.y - 66), SMALL_R],
		"journal": [Vector2(s.x - 228, s.y - 196), SMALL_R],
		"help": [Vector2(s.x - 112, s.y - 262), SMALL_R],
	}


func _stick_home() -> Vector2:
	return Vector2(150, size.y - 150)


func release_all() -> void:
	_stick_id = -99
	_stick_vec = Vector2.ZERO
	for a in ["move_left", "move_right", "move_up", "move_down", "run"]:
		Input.action_release(a)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	# Real touches and mouse clicks both work. Some setups (like the game view inside Godot's
	# Android editor) only send mouse events; others send a touch AND a copy as a mouse event,
	# so mouse events right after a touch are ignored.
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	var mouse := event is InputEventMouseButton or event is InputEventMouseMotion
	if not touch and not mouse:
		return
	if touch:
		_last_touch_ms = Time.get_ticks_msec()
	elif Time.get_ticks_msec() - _last_touch_ms < 800:
		return
	if mouse and _stick_id >= 0:
		return
	var idx := -2
	var pos := Vector2.ZERO
	var pressed := false
	var released := false
	if event is InputEventScreenTouch:
		idx = event.index
		pos = event.position
		pressed = event.pressed
		released = not event.pressed
	elif event is InputEventScreenDrag:
		idx = event.index
		pos = event.position
	elif event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		pos = event.position
		pressed = event.pressed
		released = not event.pressed
	elif event is InputEventMouseMotion:
		pos = event.position
	pos = get_global_transform_with_canvas().affine_inverse() * pos

	if pressed:
		var btns := _buttons()
		for nm in btns.keys():
			var b: Array = btns[nm]
			if pos.distance_to(b[0]) <= float(b[1]) + 10.0:
				_tap(nm)
				get_viewport().set_input_as_handled()
				return
		if pos.x < size.x * 0.5 and pos.y > size.y * 0.3 and _stick_id == -99:
			_stick_id = idx
			_stick_origin = pos
			_stick_vec = Vector2.ZERO
			get_viewport().set_input_as_handled()
			queue_redraw()
	elif released and idx == _stick_id:
		release_all()
		get_viewport().set_input_as_handled()
	elif idx == _stick_id and not pressed and not released:
		_stick_vec = (pos - _stick_origin).limit_length(STICK_R) / STICK_R
		_apply_stick()
		get_viewport().set_input_as_handled()
		queue_redraw()


func _apply_stick() -> void:
	var v := _stick_vec
	_set_action("move_left", maxf(0.0, -v.x))
	_set_action("move_right", maxf(0.0, v.x))
	_set_action("move_up", maxf(0.0, -v.y))
	_set_action("move_down", maxf(0.0, v.y))
	if v.length() > 0.93:
		Input.action_press("run")
	else:
		Input.action_release("run")


func _set_action(a: String, strength: float) -> void:
	if strength > 0.01:
		Input.action_press(a, strength)
	else:
		Input.action_release(a)


func _tap(nm: String) -> void:
	_flash[nm] = Time.get_ticks_msec()
	queue_redraw()
	match nm:
		"action":
			action.emit()
		"bag":
			open_bag.emit()
		"journal":
			open_journal.emit()
		"help":
			open_help.emit()


func _process(_delta: float) -> void:
	if not _flash.is_empty():
		queue_redraw()
		for k in _flash.keys():
			if Time.get_ticks_msec() - int(_flash[k]) > 200:
				_flash.erase(k)


# ---------------------------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------------------------

func _squish(nm: String) -> float:
	if not _flash.has(nm):
		return 1.0
	var t := (Time.get_ticks_msec() - int(_flash[nm])) / 200.0
	return 0.88 + 0.12 * clampf(t, 0.0, 1.0)


func _draw() -> void:
	# Joystick: a soft ring where your thumb lands, or a faint hint where it usually sits.
	var active := _stick_id != -99
	var c := _stick_origin if active else _stick_home()
	draw_circle(c + Vector2(0, 4), STICK_R + 6, Color(0.35, 0.2, 0.15, 0.12))
	draw_circle(c, STICK_R + 6, Color(CREAM, 0.45 if active else 0.35))
	draw_arc(c, STICK_R + 6, 0, TAU, 48, Color(CORAL, 0.8 if active else 0.55), 4.0, true)
	if not active:
		_text(c + Vector2(0, STICK_R + 34), "Move", 16, Color.WHITE)
	var knob := c + _stick_vec * STICK_R
	draw_circle(knob + Vector2(0, 4), 32, Color(0.3, 0.2, 0.15, 0.18))
	draw_circle(knob, 32, Color(CREAM, 0.95 if active else 0.6))
	draw_circle(knob, 14, Color(CORAL, 0.9 if active else 0.5))
	if active and _stick_vec.length() > 0.93:
		_text(c + Vector2(0, -STICK_R - 22), "Running!", 18, Color.WHITE)

	var btns := _buttons()
	for nm in btns.keys():
		var b: Array = btns[nm]
		var p: Vector2 = b[0]
		var r: float = float(b[1]) * _squish(nm)
		var fill := CORAL if nm == "action" else CREAM
		draw_circle(p + Vector2(0, 5), r, Color(0.35, 0.2, 0.15, 0.22))
		draw_circle(p, r, fill)
		draw_arc(p, r - 1, 0, TAU, 48, Color(1, 1, 1, 0.6), 2.0, true)
		match nm:
			"action":
				_paw(p, r * 0.55, Color.WHITE)
				_text(p + Vector2(0, r + 20), "Action", 16, Color.WHITE)
			"bag":
				_bag_icon(p, r * 0.5)
				_text(p + Vector2(0, r + 16), "Bag", 15, Color.WHITE)
			"journal":
				_book_icon(p, r * 0.5)
				_text(p + Vector2(0, r + 16), "Journal", 15, Color.WHITE)
			"help":
				_text(p + Vector2(0, 9), "?", 30, CORAL)


func _text(center: Vector2, s: String, sz: int, col: Color) -> void:
	if font == null:
		font = get_theme_default_font()
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string_outline(font, center - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 6, Color(0.35, 0.22, 0.15, 0.7))
	draw_string(font, center - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _paw(c: Vector2, r: float, col: Color) -> void:
	_ellipse(c + Vector2(0, r * 0.35), Vector2(r * 0.62, r * 0.5), col)
	for i in range(4):
		var a := deg_to_rad(-150.0 + i * 40.0)
		draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.78 + Vector2(0, r * 0.2), r * 0.22, col)


func _ellipse(c: Vector2, rad: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(24):
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rad.x, sin(a) * rad.y))
	draw_colored_polygon(pts, col)


func _bag_icon(c: Vector2, r: float) -> void:
	draw_arc(c + Vector2(0, -r * 0.35), r * 0.45, PI, TAU, 16, INK, 3.0, true)
	var box := Rect2(c + Vector2(-r * 0.85, -r * 0.4), Vector2(r * 1.7, r * 1.3))
	draw_rect(box, Color(1.0, 0.75, 0.45))
	draw_rect(Rect2(c + Vector2(-r * 0.85, -r * 0.05), Vector2(r * 1.7, r * 0.18)), Color(0.85, 0.55, 0.3))


func _book_icon(c: Vector2, r: float) -> void:
	draw_rect(Rect2(c + Vector2(-r * 0.9, -r * 0.7), Vector2(r * 0.85, r * 1.4)), Color(0.55, 0.78, 1.0))
	draw_rect(Rect2(c + Vector2(r * 0.05, -r * 0.7), Vector2(r * 0.85, r * 1.4)), Color(0.5, 0.85, 0.65))
	draw_line(c + Vector2(0, -r * 0.7), c + Vector2(0, r * 0.7), INK, 2.0)
