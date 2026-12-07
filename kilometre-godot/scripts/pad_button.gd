class_name PadButton
extends Control
## A big touch control (GAS pedal, SHIFT ▲, SHIFT ▼). Each pad tracks its own finger, so the pedal can be
## held with one thumb while the other taps the shift buttons (normal Buttons only see one emulated mouse).

signal down
signal up

enum Look { PEDAL, AMBER, PLAIN }

var look: int = Look.PLAIN
var text := ""
var sub := ""
var held := false
var enabled := true
var lit := false            # amber glow, e.g. on the SHIFT NOW cue
var _finger := -2           # -2 none, -1 mouse, >= 0 touch index


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_text(t: String, s: String = "") -> void:
	if t != text or s != sub:
		text = t; sub = s
		queue_redraw()


func set_lit(v: bool) -> void:
	if v != lit:
		lit = v
		queue_redraw()


## Release without sending "up" (pause, screen change).
func reset() -> void:
	_finger = -2
	if held:
		held = false
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		reset()


func _press(f: int) -> void:
	if not enabled:
		return
	_finger = f
	held = true
	queue_redraw()
	down.emit()


func _release() -> void:
	_finger = -2
	if held:
		held = false
		queue_redraw()
		up.emit()


func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var st := ev as InputEventScreenTouch
	if st != null:
		if st.pressed and _finger == -2 and get_global_rect().has_point(st.position):
			_press(st.index)
			get_viewport().set_input_as_handled()
		elif not st.pressed and _finger == st.index:
			_release()
		return
	var mb := ev as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.device != InputEvent.DEVICE_ID_EMULATION:
		if mb.pressed and _finger == -2 and get_global_rect().has_point(mb.position):
			_press(-1)
			get_viewport().set_input_as_handled()
		elif not mb.pressed and _finger == -1:
			_release()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var font := get_theme_default_font()
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(3)
	var fg := UI.TEXT
	match look:
		Look.AMBER:
			sb.bg_color = Color("#e09a00") if held else UI.AMBER
			sb.border_color = Color("#fff0b8") if lit else Color("#ffd36b")
			fg = Color("#141006")
		Look.PEDAL:
			sb.bg_color = Color("#2c3036") if not held else Color("#1d2024")
			sb.border_color = UI.GREEN if held else Color("#5a616c")
		_:
			sb.bg_color = Color("#263f6b") if held else UI.PANEL2
			sb.border_color = UI.AMBER if lit else Color("#3a5486")
	if not enabled:
		sb.bg_color = sb.bg_color.darkened(0.45)
		fg = fg.darkened(0.5) if look == Look.AMBER else Color("#56627a")
	if lit and look == Look.AMBER:
		var glow := StyleBoxFlat.new()
		glow.bg_color = Color(1, 0.75, 0.1, 0.35)
		glow.set_corner_radius_all(20)
		draw_style_box(glow, r.grow(6))
	# pressed pads sink a few pixels
	var inner := r.grow(-3) if held else r
	draw_style_box(sb, inner)
	if look == Look.PEDAL:
		# rubber ribs across the pedal
		var n := 7
		var top := inner.position.y + inner.size.y * 0.16
		var bot := inner.position.y + inner.size.y * 0.74
		for i in n:
			var y := top + (bot - top) * i / float(n - 1)
			var rib := Rect2(inner.position.x + inner.size.x * 0.16, y - 4, inner.size.x * 0.68, 8)
			draw_rect(rib, Color("#0f1113"))
			draw_rect(Rect2(rib.position, Vector2(rib.size.x, 2)), Color("#4a5059"))
		fg = UI.GREEN if held else UI.TEXT
	var fs := int(clampf(minf(size.x * 0.2, size.y * 0.28), 16, 34))
	var lines := text.split("\n")
	var total := lines.size() * fs * 1.15 + (fs * 0.6 if sub != "" else 0.0)
	var y0 := inner.position.y + (inner.size.y - total) / 2.0 + fs * 0.9
	if look == Look.PEDAL:
		y0 = inner.position.y + inner.size.y * 0.9
	for ln in lines:
		var w := font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := Vector2(inner.position.x + (inner.size.x - w) / 2.0, y0)
		draw_string_outline(font, p, ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, fg)
		draw_string(font, p, ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fg)
		y0 += fs * 1.15
	if sub != "":
		var fs2 := int(fs * 0.5)
		var w2 := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		draw_string(font, Vector2(inner.position.x + (inner.size.x - w2) / 2.0, y0 - fs * 0.3), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, fg)
