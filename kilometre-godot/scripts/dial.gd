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
var glow := false           # amber ring + readout, used as the shift light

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


func set_value(v: float, t: String = "", is_hot: bool = false, is_glow: bool = false) -> void:
	if is_equal_approx(v, value) and t == text and is_hot == hot and is_glow == glow:
		return
	value = v; text = t; hot = is_hot; glow = is_glow
	queue_redraw()


func _ang(v: float) -> float:
	return deg_to_rad(A0 + SW * (clampf(v, min_v, max_v) - min_v) / (max_v - min_v))


func _draw() -> void:
	# High-contrast face: black bezel, white dial, bold numerals, thick red needle, big digital readout.
	var s := minf(size.x, size.y) / 200.0
	var c := size / 2.0
	var font := get_theme_default_font()
	var ring := Color("#ffb81c") if glow else (Color("#ff3b30") if hot else Color("#3a4660"))
	draw_circle(c, 99 * s, ring)
	draw_circle(c, 94 * s, Color("#05080f"))
	draw_circle(c, 90 * s, Color("#ffe3db") if hot else Color("#fbfcfd"))
	if red_v < max_v:
		draw_arc(c, 82 * s, _ang(red_v), _ang(max_v), 40, Color("#e3121b"), (12 if mini else 10) * s, true)
	var n := roundi((max_v - min_v) / minor)
	for i in n + 1:
		var v := min_v + i * minor
		var q := (v - min_v) / major
		var is_major := absf(q - roundf(q)) < 1e-6
		var is_red := v >= red_v - 1e-9
		var a := _ang(v)
		var r0 := (64.0 if mini else 70.0) if is_major else 78.0
		var col := Color("#c40f17") if is_red else Color("#0a0c10")
		draw_line(c + Vector2.from_angle(a) * r0 * s, c + Vector2.from_angle(a) * 87 * s, col, ((6.0 if mini else 5.0) if is_major else 2.0) * s, true)
		if is_major and not mini:
			var t: String = fmt.call(v) if fmt.is_valid() else str(roundi(v))
			var fs := int(26 * s)
			var p := c + Vector2.from_angle(a) * 52 * s
			var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var tc := Color("#c40f17") if is_red else Color("#05070a")
			draw_string_outline(font, p + Vector2(-w / 2.0, fs * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(2 * s), tc)
			draw_string(font, p + Vector2(-w / 2.0, fs * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)
	if label != "":
		var fs2 := int((22 if mini else 17) * s)
		var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		var ly := (40.0 if mini else -26.0) * s
		draw_string(font, c + Vector2(-lw / 2.0, ly), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color("#2a2f38"))
		if sub != "" and not mini:
			var fs3 := int(12 * s)
			var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3).x
			draw_string(font, c + Vector2(-sw / 2.0, -10 * s), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3, Color("#5a606a"))
	if readout and not mini:
		var rect := Rect2(c + Vector2(-56, 30) * s, Vector2(112, 42) * s)
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#05080f")
		box.set_corner_radius_all(int(6 * s))
		draw_style_box(box, rect)
		var fs4 := int(34 * s)
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs4).x
		var tp := c + Vector2(-tw / 2.0, 63 * s)
		var rc := Color("#ffb81c") if glow else Color.WHITE
		draw_string_outline(font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs4, int(2 * s), rc)
		draw_string(font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs4, rc)
	# needle with a dark edge so it reads against the red arc too
	var na := _ang(value)
	var L := (74.0 if mini else 84.0) * s
	var back := (14.0 if mini else 18.0) * s
	var hw := (6.0 if mini else 5.0) * s
	var dir := Vector2.from_angle(na)
	var nrm := dir.orthogonal()
	var pts := PackedVector2Array([c - dir * back + nrm * hw, c + dir * L + nrm * 1.4 * s, c + dir * L - nrm * 1.4 * s, c - dir * back - nrm * hw])
	draw_colored_polygon(pts, Color("#ff2a1a"))
	pts.append(pts[0])
	draw_polyline(pts, Color("#5a0000"), 1.2 * s, true)
	draw_circle(c, (14 if mini else 13) * s, Color("#141a24"))
	draw_circle(c, (5 if mini else 4) * s, Color("#ff2a1a"))
