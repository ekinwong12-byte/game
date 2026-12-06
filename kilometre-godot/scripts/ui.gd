class_name UI
extends RefCounted
## Shared styling: dark navy panels, white numerals, amber highlights.

const BG := Color("#060c18")
const PANEL := Color("#0d182c")
const PANEL2 := Color("#13223d")
const LINE := Color("#24365a")
const TEXT := Color("#ffffff")
const MUTED := Color("#9fb0cc")
const AMBER := Color("#ffb81c")
const BLUE := Color("#3f8cff")
const GREEN := Color("#37d67a")
const RED := Color("#ff4b4b")


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	var panel := box(PANEL, LINE)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var c := PANEL2
		if st == "hover": c = Color("#1b2f52")
		if st == "pressed": c = Color("#263f6b")
		if st == "disabled": c = Color("#0b1426")
		var sb := box(c, AMBER if st == "focus" else LINE, 6)
		if st == "focus":
			sb.draw_center = false
		t.set_stylebox(st, "Button", sb)
		t.set_stylebox(st, "OptionButton", sb)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color("#56627a"))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_stylebox("panel", "PopupMenu", box(PANEL, LINE))
	t.set_stylebox("normal", "LineEdit", box(Color("#0a1222"), LINE))
	t.set_stylebox("panel", "ItemList", box(Color("#0a1222"), LINE))
	t.set_color("font_color", "ItemList", TEXT)
	t.set_stylebox("selected", "ItemList", box(Color("#2b2410"), AMBER))
	t.set_stylebox("selected_focus", "ItemList", box(Color("#2b2410"), AMBER))
	return t


static func box(bg: Color, border: Color, radius: int = 8, pad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


static func label(text: String, size: int = 16, color: Color = TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func button(text: String, size: int = 16, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	if primary:
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, box(AMBER if st != "pressed" else Color("#e09a00"), Color("#ffd36b"), 10))
		b.add_theme_color_override("font_color", Color("#141006"))
		b.add_theme_color_override("font_hover_color", Color("#141006"))
		b.add_theme_color_override("font_pressed_color", Color("#141006"))
	return b


static func place(c: Control, x: float, y: float, w: float, h: float) -> Control:
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)
	return c


static func fmt_int(v: float) -> String:
	var s := str(absi(roundi(v)))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


static func fmt_t(t: float) -> String:
	return "—" if t < 0.0 or is_inf(t) else "%.3f" % t
