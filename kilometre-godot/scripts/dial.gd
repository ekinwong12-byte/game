class_name Dial
extends Control
## White-faced analog gauge with red redline arc and needle, plus a digital readout (port of analog() in app.js).

var min_v := 0.0
var max_v := 8.0
var major := 1.0
var minor := 0.5
var red_v := INF
var label := ""
var sub := ""
var readout := true
var mini := false
var fmt: Callable = Callable()
var value := 0.0
var text := ""
var hot := false

const A0 := 135.0
const SW := 270.0


func configure(o: Dictionary) -> void:
	min_v = o.get("min", 0.0)
	max_v = o.get("max", 8.0)
	major = o.get("major", 1.0)
	minor = o.get("minor", major / 2.0)
	red_v = o.get("red", INF)
	label = o.get("label", "")
	sub = o.get("sub", "")
	readout = o.get("readout", true)
	mini = o.get("mini", false)
	fmt = o.get("fmt", Callable())
	queue_redraw()


func set_value(v: float, t: String = "", is_hot: bool = false) -> void:
	if is_equal_approx(v, value) and t == text and is_hot == hot:
		return
	value = v; text = t; hot = is_hot
	queue_redraw()


func _ang(v: float) -> float:
	return deg_to_rad(A0 + SW * (clampf(v, min_v, max_v) - min_v) / (max_v - min_v))


func _draw() -> void:
	var s := minf(size.x, size.y) / 200.0
	var c := size / 2.0
	var font := get_theme_default_font()
	draw_circle(c, 98 * s, Color("#2a3a58"))
	draw_circle(c, 91 * s, Color("#070d1a"))
	draw_circle(c, 88 * s, Color("#ffd9cf") if hot else Color("#f1f3f6"))
	if red_v < max_v:
		draw_arc(c, 80 * s, _ang(red_v), _ang(max_v), 32, Color("#d6161d"), (9 if mini else 7) * s, true)
	var n := roundi((max_v - min_v) / minor)
	for i in n + 1:
		var v := min_v + i * minor
		var q := (v - min_v) / major
		var is_major := absf(q - roundf(q)) < 1e-6
		var is_red := v >= red_v - 1e-9
		var a := _ang(v)
		var r0 := (66.0 if mini else 69.0) if is_major else 76.0
		var col := Color("#d6161d") if is_red else Color("#14171b")
		draw_line(c + Vector2.from_angle(a) * r0 * s, c + Vector2.from_angle(a) * 83 * s, col, ((5.0 if mini else 3.2) if is_major else 1.4) * s, true)
		if is_major and not mini:
			var t: String = fmt.call(v) if fmt.is_valid() else str(roundi(v))
			var fs := int(19 * s)
			var p := c + Vector2.from_angle(a) * 55 * s
			var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, p + Vector2(-w / 2.0, fs * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#c8141b") if is_red else Color("#111111"))
	if label != "" and not mini:
		var fs2 := int(18 * s)
		var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		draw_string(font, c + Vector2(-lw / 2.0, -22 * s), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color("#111111"))
		if sub != "":
			var fs3 := int(11 * s)
			var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3).x
			draw_string(font, c + Vector2(-sw / 2.0, -6 * s), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3, Color("#454a52"))
	if readout and not mini:
		var rect := Rect2(c + Vector2(-50, 34) * s, Vector2(100, 34) * s)
		draw_rect(rect, Color("#0b1326"))
		draw_rect(rect, Color("#2c3b5a"), false, 1.0)
		var fs4 := int(25 * s)
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs4).x
		draw_string(font, c + Vector2(-tw / 2.0, 60 * s), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs4, Color.WHITE)
	# needle
	var na := _ang(value)
	var L := (70.0 if mini else 80.0) * s
	var back := (12.0 if mini else 16.0) * s
	var hw := (5.0 if mini else 3.6) * s
	var dir := Vector2.from_angle(na)
	var nrm := dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([c - dir * back + nrm * hw, c + dir * L + nrm * 1.1 * s, c + dir * L - nrm * 1.1 * s, c - dir * back - nrm * hw]), Color("#e0141c"))
	draw_circle(c, (13 if mini else 10) * s, Color("#141a24"))
