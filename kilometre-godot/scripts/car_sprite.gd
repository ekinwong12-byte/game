class_name CarSprite
extends Node2D
## A customised car built from its sprite atlas: recoloured body, two spinning wheels (stock or a drawn
## rim design), wide-kit flares and wing. Origin = nose at the tyre floor, so position.y is the track line.

var car: Dictionary
var look: Dictionary
var M: Dictionary
var length_m := 4.2
var low_offset := 0.0
var pitch := 0.0
var _body: Sprite2D
var _wheels: Array[Node2D] = []
var _over: Node2D


func setup(c: Dictionary, lk: Dictionary) -> void:
	car = c
	look = lk
	M = KM.meta(c)
	length_m = KMPaint.length_of(c)
	for ch in get_children():
		ch.queue_free()
	_wheels.clear()
	var W: float = M.w
	var floor_y: float = M.floor
	_body = Sprite2D.new()
	_body.centered = false
	_body.texture = ImageTexture.create_from_image(KMPaint.compose_body(c, lk))
	_body.position = Vector2(-W, -floor_y)
	low_offset = float(M.wheels[0][2]) * 0.14 if lk.get("low", false) else 0.0
	_body.position.y += low_offset
	add_child(_body)
	for i in 2:
		var wd: Array = M.wheels[i]
		var holder := Node2D.new()
		holder.position = Vector2(float(wd[0]) - W, float(wd[1]) - floor_y)
		var spr := Sprite2D.new()
		spr.texture = ImageTexture.create_from_image(KMPaint.wheel_image(c, i, lk))
		holder.add_child(spr)
		if lk.get("rim", "stock") != "stock":
			var rim := RimDraw.new()
			rim.radius = float(wd[2])
			rim.design = lk.rim
			rim.finish = lk.get("rimColor", KMPaint.DEFAULT_RIM)
			holder.add_child(rim)
		add_child(holder)
		_wheels.append(holder)
	var kd := KitDraw.new()
	kd.sprite = self
	kd.position = _body.position
	_over = kd
	add_child(_over)


## Scale the sprite so the car is length_m long at ppm pixels per metre.
func fit(ppm: float) -> void:
	var s: float = length_m * ppm / float(M.w)
	scale = Vector2(s, s)


func set_wheel_angle(a: float) -> void:
	for w in _wheels:
		w.rotation = a


func set_pitch(p: float) -> void:
	# squat under launch: body and kit tilt about the rear wheel, wheels stay planted
	pitch = p
	var pivot := Vector2(float(M.wheels[0][0]) - float(M.w), float(M.wheels[0][1]) - float(M.floor))
	for n in [_body, _over]:
		n.rotation = -p
		var base := Vector2(-float(M.w), -float(M.floor) + low_offset)
		n.position = pivot + (base - pivot).rotated(-p)


class RimDraw extends Node2D:
	var radius := 20.0
	var design := "six-spoke"
	var finish := "#c8ccd0"

	func _draw() -> void:
		var rr := radius * 0.69
		var face := Color.html(finish)
		var dark := KMPaint.shade_color(finish, -0.6)
		draw_circle(Vector2.ZERO, rr, Color("#121416"))
		draw_arc(Vector2.ZERO, rr * 0.955, 0.0, TAU, 48, KMPaint.shade_color(finish, 0.2), rr * 0.09, true)
		match design:
			"six-spoke":
				_spokes(6, 0.11, 0.2, 0.2, rr, face, dark)
			"classic":
				_spokes(5, 0.13, 0.26, 0.2, rr, face, dark)
			"split":
				for k in [-0.07, 0.07]:
					_spokes(5, 0.05, 0.08, 0.22, rr, face, dark, k)
			"mesh":
				for i in 16:
					var a := i * PI / 8.0
					for sgn in [-1.0, 1.0]:
						var pts := PackedVector2Array()
						for j in 9:
							var t := j / 8.0
							var p := Vector2(0, -rr * 0.2).lerp(Vector2(sgn * rr * 0.35, -rr * 0.55), t).lerp(Vector2(sgn * rr * 0.35, -rr * 0.55).lerp(Vector2(0, -rr * 0.9), t), t)
							pts.append(p.rotated(a))
						draw_polyline(pts, face, rr * 0.06, true)
			"disc":
				draw_circle(Vector2.ZERO, rr * 0.9, face)
				for i in 6:
					draw_circle(Vector2.RIGHT.rotated(i * PI / 3.0) * rr * 0.6, rr * 0.09, Color(0, 0, 0, 0.55))
		draw_circle(Vector2.ZERO, rr * 0.24, face)
		draw_arc(Vector2.ZERO, rr * 0.24, 0.0, TAU, 24, dark, maxf(0.6, rr * 0.02), true)
		for i in 5:
			draw_circle(Vector2.RIGHT.rotated(i * 1.2566) * rr * 0.15, rr * 0.025, KMPaint.shade_color(finish, -0.65))
		draw_circle(Vector2.ZERO, rr * 0.07, KMPaint.shade_color(finish, 0.5))

	func _spokes(n: int, w0: float, w1: float, r0: float, rr: float, face: Color, dark: Color, off: float = 0.0) -> void:
		for i in n:
			var a := off + i * TAU / n
			var pts := PackedVector2Array([Vector2(-w0 * rr, -r0 * rr), Vector2(-w1 * rr, -rr * 0.9), Vector2(w1 * rr, -rr * 0.9), Vector2(w0 * rr, -r0 * rr)])
			for k in pts.size():
				pts[k] = pts[k].rotated(a)
			draw_colored_polygon(pts, face)
			pts.append(pts[0])
			draw_polyline(pts, dark, maxf(0.6, rr * 0.02), true)


class KitDraw extends Node2D:
	var sprite: CarSprite

	func _draw() -> void:
		var lk: Dictionary = sprite.look
		var M: Dictionary = sprite.M
		var W: float = M.w
		var H: float = M.h
		var paint: String = lk.paint if lk.get("paint") != null else M.paint
		var pc := Color.html(paint)
		if lk.get("kit", "stock") == "wide":
			for wd in M.wheels:
				var c := Vector2(wd[0], wd[1])
				var r: float = wd[2]
				var pts := PackedVector2Array()
				for j in 25:
					pts.append(c + Vector2.from_angle(PI * (1.02 + 0.96 * j / 24.0)) * r * 1.24)
				for j in 25:
					pts.append(c + Vector2.from_angle(PI * (1.98 - 0.96 * j / 24.0)) * r * 1.05)
				draw_colored_polygon(pts, pc)
				draw_polyline(pts, KMPaint.shade_color(paint, -0.6), maxf(1.0, r * 0.04), true)
				var sk := KMPaint.shade_color(paint, -0.35)
				draw_rect(Rect2(c.x - r * 1.24, c.y - r * 0.06, r * 0.2, r * 0.32), sk)
				draw_rect(Rect2(c.x + r * 1.04, c.y - r * 0.06, r * 0.2, r * 0.32), sk)
			var rw: Array = M.wheels[0]
			var fw: Array = M.wheels[1]
			var rr: float = rw[2]
			draw_rect(Rect2(rw[0] + rr * 1.2, rw[1] + rr * 0.08, fw[0] - rw[0] - rr * 2.4, rr * 0.24), KMPaint.shade_color(paint, -0.4))
		if lk.get("wing", false):
			var x: float = M.deck[0]
			var y: float = M.deck[1]
			var span := W * 0.17
			var hgt := H * 0.16
			var th := maxf(3.0, H * 0.04)
			var post := Color("#1a1e21")
			draw_rect(Rect2(x + span * 0.18, y - hgt, maxf(2.0, W * 0.008), hgt + 2.0), post)
			draw_rect(Rect2(x + span * 0.62, y - hgt, maxf(2.0, W * 0.008), hgt + 2.0), post)
			var foil := PackedVector2Array()
			for j in 9:
				var t := j / 8.0
				var top := Vector2(x - span * 0.12, y - hgt - th * 0.2).lerp(Vector2(x + span * 0.4, y - hgt - th * 1.4), t).lerp(Vector2(x + span * 0.4, y - hgt - th * 1.4).lerp(Vector2(x + span * 0.95, y - hgt - th * 0.5), t), t)
				foil.append(top)
			for j in 9:
				var t := j / 8.0
				var bot := Vector2(x + span * 0.95, y - hgt + th * 0.5).lerp(Vector2(x + span * 0.4, y - hgt), t).lerp(Vector2(x + span * 0.4, y - hgt).lerp(Vector2(x - span * 0.12, y - hgt + th * 0.6), t), t)
				foil.append(bot)
			draw_colored_polygon(foil, Color("#23282c"))
			draw_polyline(foil.slice(0, 9), Color("#5a6268"), 1.5, true)
			draw_rect(Rect2(x - span * 0.14, y - hgt - th * 0.9, maxf(2.0, W * 0.01), th * 1.8), KMPaint.shade_color(paint, -0.2))
