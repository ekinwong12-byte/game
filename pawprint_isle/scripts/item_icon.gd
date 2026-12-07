class_name ItemIcon
extends Control
## Draws a little icon for an item (no image files needed). Set item_id, or "acorn" for money.

var item_id := "":
	set(v):
		item_id = v
		queue_redraw()
var unknown := false:
	set(v):
		unknown = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(40, 40)


func _draw() -> void:
	if item_id == "":
		return
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.4
	var dark := Color(0.3, 0.22, 0.18)
	if item_id == "acorn":
		draw_circle(c + Vector2(0, r * 0.15), r * 0.75, Color(0.8, 0.52, 0.28))
		draw_circle(c - Vector2(0, r * 0.25), r * 0.72, Color(0.5, 0.33, 0.2))
		draw_rect(Rect2(c.x - r * 0.08, c.y - r * 1.15, r * 0.16, r * 0.35), Color(0.45, 0.3, 0.18))
		return
	if item_id == "sun":
		for i in range(8):
			var a := TAU * i / 8.0
			draw_line(c + Vector2(cos(a), sin(a)) * r * 0.75, c + Vector2(cos(a), sin(a)) * r * 1.05, Color(1.0, 0.72, 0.3), 3.0, true)
		draw_circle(c, r * 0.58, Color(1.0, 0.8, 0.35))
		draw_circle(c + Vector2(-r * 0.18, -r * 0.18), r * 0.15, Color(1, 1, 1, 0.5))
		return
	if item_id == "moon":
		draw_circle(c, r * 0.75, Color(1.0, 0.92, 0.6))
		draw_circle(c + Vector2(r * 0.38, -r * 0.25), r * 0.62, Color(1.0, 0.985, 0.95))
		draw_circle(c + Vector2(r * 0.7, r * 0.55), r * 0.08, Color(1.0, 0.85, 0.4))
		return
	var it := Data.item(item_id)
	var col: Color = it["color"]
	if unknown:
		col = Color(0.55, 0.5, 0.48, 0.55)
		dark = Color(0.45, 0.4, 0.38, 0.55)
	match str(it["kind"]):
		"fruit":
			draw_circle(c + Vector2(0, r * 0.1), r * 0.8, col)
			draw_circle(c + Vector2(-r * 0.25, -r * 0.15), r * 0.2, Color(1, 1, 1, 0.35))
			draw_line(c - Vector2(0, r * 0.6), c - Vector2(-r * 0.1, r * 1.0), Color(0.45, 0.3, 0.2), 3.0)
			draw_circle(c - Vector2(-r * 0.35, r * 0.85), r * 0.2, Color(0.4, 0.75, 0.35) if not unknown else col)
		"bug":
			draw_circle(c + Vector2(-r * 0.5, -r * 0.2), r * 0.5, col)
			draw_circle(c + Vector2(r * 0.5, -r * 0.2), r * 0.5, col)
			draw_circle(c + Vector2(-r * 0.4, r * 0.4), r * 0.35, col.darkened(0.1))
			draw_circle(c + Vector2(r * 0.4, r * 0.4), r * 0.35, col.darkened(0.1))
			draw_rect(Rect2(c.x - r * 0.12, c.y - r * 0.7, r * 0.24, r * 1.4), dark)
		"fish":
			var pts := PackedVector2Array()
			for i in range(20):
				var a := TAU * i / 20.0
				pts.append(c + Vector2(cos(a) * r * 0.8 - r * 0.1, sin(a) * r * 0.45))
			draw_colored_polygon(pts, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.6, 0), c + Vector2(r * 1.05, -r * 0.45), c + Vector2(r * 1.05, r * 0.45)]), col.darkened(0.15))
			draw_circle(c + Vector2(-r * 0.5, -r * 0.08), r * 0.1, dark)
		"shell":
			var fan := PackedVector2Array([c + Vector2(0, r * 0.7)])
			for i in range(9):
				var a2 := PI + PI * i / 8.0
				fan.append(c + Vector2(cos(a2) * r * 0.9, sin(a2) * r * 0.9 + r * 0.25))
			draw_colored_polygon(fan, col)
			for i in range(1, 8, 2):
				var a3 := PI + PI * i / 8.0
				draw_line(c + Vector2(0, r * 0.7), c + Vector2(cos(a3) * r * 0.85, sin(a3) * r * 0.85 + r * 0.25), col.darkened(0.2), 2.0)
		"flower", "seed":
			if str(it["kind"]) == "seed":
				draw_rect(Rect2(c.x - r * 0.7, c.y - r * 0.4, r * 1.4, r * 1.3), Color(0.9, 0.8, 0.6) if not unknown else col)
			for i in range(5):
				var a4 := TAU * i / 5.0
				draw_circle(c + Vector2(cos(a4), sin(a4)) * r * 0.45 - Vector2(0, r * 0.15), r * 0.32, col)
			draw_circle(c - Vector2(0, r * 0.15), r * 0.22, Color(1.0, 0.82, 0.25) if not unknown else col)
		"decor":
			draw_rect(Rect2(c.x - r * 0.8, c.y - r * 0.55, r * 1.6, r * 1.3), col)
			draw_rect(Rect2(c.x - r * 0.15, c.y - r * 0.55, r * 0.3, r * 1.3), Color(1, 0.95, 0.6))
			draw_rect(Rect2(c.x - r * 0.8, c.y - r * 0.05, r * 1.6, r * 0.25), Color(1, 0.95, 0.6))
			draw_circle(c - Vector2(r * 0.2, r * 0.7), r * 0.2, Color(1, 0.95, 0.6))
			draw_circle(c - Vector2(-r * 0.2, r * 0.7), r * 0.2, Color(1, 0.95, 0.6))
		_:
			draw_circle(c, r * 0.75, col)
			draw_circle(c + Vector2(-r * 0.25, -r * 0.25), r * 0.2, Color(1, 1, 1, 0.3))
	if unknown:
		draw_string(get_theme_default_font(), c + Vector2(-r * 0.3, r * 0.4), "?", HORIZONTAL_ALIGNMENT_CENTER, -1, int(r * 1.3), Color(1, 1, 1, 0.9))
