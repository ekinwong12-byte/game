class_name KMPaint
extends RefCounted
## Paint recolour and car compositing: a port of sprite.js / tools/prepare_art.py recolour().
## Atlas layout (data/art/<id>.webp): [ body W | paint shade (R = shade, A = mask) W | rear wheel D | front wheel D ].

const DEFAULT_RIM := "#c8ccd0"
const BODY_LEN := {"h": 3.95, "s": 4.5, "c": 4.35, "f": 4.4, "m": 4.05, "r": 3.95, "v": 4.2, "w": 4.7, "u": 5.0}

static var _atlas_cache: Dictionary = {}


static func length_of(car: Dictionary) -> float:
	if float(car.kg) <= 820.0 and car.body != "u":
		return 3.4 + maxf(0.0, float(car.kg) - 650.0) / 1000.0
	return BODY_LEN.get(car.body, 4.3)


static func atlas(car: Dictionary) -> Image:
	if _atlas_cache.has(car.id):
		return _atlas_cache[car.id]
	var tex := load("res://art/%s.webp" % car.id) as Texture2D
	var img: Image = tex.get_image() if tex else Image.create(8, 8, false, Image.FORMAT_RGBA8)
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if _atlas_cache.size() > 40:
		_atlas_cache.clear()
	_atlas_cache[car.id] = img
	return img


# ---------------------------------------------------------------- colour maths (OpenCV 8-bit Lab)
static func _lin(c: float) -> float:
	c /= 255.0
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)


static func _gam(c: float) -> int:
	c = 12.92 * c if c <= 0.0031308 else 1.055 * pow(c, 1.0 / 2.4) - 0.055
	return clampi(roundi(c * 255.0), 0, 255)


static func _f(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0


static func _fi(t: float) -> float:
	var c := t * t * t
	return c if c > 0.008856 else (t - 16.0 / 116.0) / 7.787


static func rgb2lab(r8: float, g8: float, b8: float) -> Vector3:
	var r := _lin(r8)
	var g := _lin(g8)
	var b := _lin(b8)
	var X := (0.412453 * r + 0.357580 * g + 0.180423 * b) / 0.950456
	var Y := 0.212671 * r + 0.715160 * g + 0.072169 * b
	var Z := (0.019334 * r + 0.119193 * g + 0.950227 * b) / 1.088754
	var L := 116.0 * pow(Y, 1.0 / 3.0) - 16.0 if Y > 0.008856 else 903.3 * Y
	return Vector3(L * 255.0 / 100.0, 500.0 * (_f(X) - _f(Y)) + 128.0, 200.0 * (_f(Y) - _f(Z)) + 128.0)


static func lab2rgb(L: float, a: float, b: float) -> Array:
	L = L * 100.0 / 255.0
	a -= 128.0
	b -= 128.0
	var fy := (L + 16.0) / 116.0
	var X := _fi(fy + a / 500.0) * 0.950456
	var Y := _fi(fy)
	var Z := _fi(fy - b / 200.0) * 1.088754
	return [_gam(3.240479 * X - 1.537150 * Y - 0.498535 * Z), _gam(-0.969256 * X + 1.875992 * Y + 0.041556 * Z), _gam(0.055648 * X - 0.204043 * Y + 1.057311 * Z)]


## 256-entry RGB lookup: shade byte (128 = panel median lightness) -> new paint colour, keeping reflections.
static func paint_lut(hex: String, Lm: float) -> PackedByteArray:
	var c := Color.html(hex)
	var t := rgb2lab(c.r8, c.g8, c.b8)
	var lo := minf(3.0, t.x / maxf(Lm, 1.0))   # black base paint: cap the stretch so light colours stay smooth
	var hi := (255.0 - t.x) / maxf(255.0 - Lm, 1.0)
	var lut := PackedByteArray()
	lut.resize(256 * 3)
	for s in 256:
		var off := float(s - 128)
		var Ln := clampf(t.x + (off * lo if off < 0.0 else off * hi), 0.0, 255.0)
		var sat := clampf(1.0 - maxf(0.0, Ln - 200.0) / 70.0, 0.15, 1.0)
		var rgb := lab2rgb(Ln, 128.0 + (t.y - 128.0) * sat, 128.0 + (t.z - 128.0) * sat)
		lut[s * 3] = rgb[0]
		lut[s * 3 + 1] = rgb[1]
		lut[s * 3 + 2] = rgb[2]
	return lut


# ---------------------------------------------------------------- compositing
## Body with the build's paint and stripe applied. Same maths as sprite.js build().
static func compose_body(car: Dictionary, look: Dictionary) -> Image:
	var M: Dictionary = KM.meta(car)
	var src_atlas := atlas(car)
	var W := int(M.w)
	var H := int(M.h)
	var body := src_atlas.get_region(Rect2i(0, 0, W, H))
	body.convert(Image.FORMAT_RGBA8)
	var paint = look.get("paint")
	var want_paint: bool = paint != null and String(paint).to_lower() != String(M.paint).to_lower()
	var stripe: bool = look.get("stripe", false)
	if not want_paint and not stripe:
		return body
	var shade := src_atlas.get_region(Rect2i(W, 0, W, H))
	shade.convert(Image.FORMAT_RGBA8)
	var src := shade.get_data()
	var dst := body.get_data()
	var lut := paint_lut(paint if want_paint else M.paint, float(M.paintL))
	var slut := paint_lut(look.get("stripeColor", "#f2f2ea"), float(M.paintL)) if stripe else PackedByteArray()
	var w0: Array = M.wheels[0]
	var w1: Array = M.wheels[1]
	var wheel_top := minf(w0[1] - w0[2], w1[1] - w1[2])
	var s_mid: float = M.belt + (wheel_top - M.belt) * 0.5
	var s_half := maxf(2.0, H * 0.03)
	for y in H:
		var in_stripe := stripe and absf(y - s_mid) < s_half + 0.5
		var edge := minf(1.0, s_half + 0.5 - absf(y - s_mid)) if in_stripe else 0.0
		for x in W:
			var i := (y * W + x) * 4
			var a := src[i + 3]
			if a == 0:
				continue
			var s := src[i] * 3
			var r := float(lut[s]) if want_paint else -1.0
			var g := float(lut[s + 1])
			var b := float(lut[s + 2])
			var la := float(a) / 255.0 if want_paint else 0.0
			if in_stripe:
				if want_paint:
					r = r * (1.0 - edge) + slut[s] * edge
					g = g * (1.0 - edge) + slut[s + 1] * edge
					b = b * (1.0 - edge) + slut[s + 2] * edge
				else:
					r = slut[s]; g = slut[s + 1]; b = slut[s + 2]
					la = float(a) / 255.0 * edge
			if r < 0.0:
				continue
			# source-over the paint layer on the photographed body
			dst[i] = int(r * la + dst[i] * (1.0 - la))
			dst[i + 1] = int(g * la + dst[i + 1] * (1.0 - la))
			dst[i + 2] = int(b * la + dst[i + 2] * (1.0 - la))
	return Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, dst)


## Photographed tyre + rim. A stock rim with a non-default finish is tinted keeping its shading;
## other rim designs are drawn on top by CarSprite.
static func wheel_image(car: Dictionary, idx: int, look: Dictionary) -> Image:
	var M: Dictionary = KM.meta(car)
	var W := int(M.w)
	var D := int(M.wheelSize)
	var img := atlas(car).get_region(Rect2i(W * 2 + D * idx, 0, D, D))
	img.convert(Image.FORMAT_RGBA8)
	var finish := String(look.get("rimColor", DEFAULT_RIM)).to_lower()
	if look.get("rim", "stock") == "stock" and finish != DEFAULT_RIM:
		var px := img.get_data()
		var R: float = M.wheels[idx][2]
		var rr := R * 0.7
		var c := D / 2.0
		var lut := paint_lut(finish, 150.0)
		for y in D:
			for x in D:
				var dist := Vector2(x + 0.5 - c, y + 0.5 - c).length()
				if dist > rr:
					continue
				var i := (y * D + x) * 4
				var L := rgb2lab(px[i], px[i + 1], px[i + 2]).x
				var s := clampi(roundi(128.0 + (L - 150.0)), 0, 255)
				var k := minf(1.0, (rr - dist) / 1.5)
				for ch in 3:
					px[i + ch] = int(px[i + ch] * (1.0 - k) + lut[s * 3 + ch] * k)
		img = Image.create_from_data(D, D, false, Image.FORMAT_RGBA8, px)
	return img


static func shade_color(hex: String, k: float) -> Color:
	var c := Color.html(hex)
	return c.lerp(Color.WHITE, k) if k >= 0.0 else c.lerp(Color.BLACK, -k)
