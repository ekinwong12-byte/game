class_name ChibiKit
extends RefCounted
## Mesh-building kit for the chibi characters. Every primitive (lathes, ellipsoids, shells,
## tori, boxes) is written into one mesh with smooth normals, a palette-texture UV and
## (for the body) skin weights. Colours go into a small palette texture so the exported GLB
## carries its own material.

const PAL_CELLS := 16          # palette is 16 x 16 cells
const CELL_PX := 4             # each cell is 4 x 4 pixels (no bleeding at low mip levels)

var weigher: Callable          # (pos: Vector3, mode) -> [PackedInt32Array(4), PackedFloat32Array(4)]
var skinned := true
var palette: Dictionary        # shared between kits of one character: Color -> cell index
var detail := 0.68             # scales every primitive's tessellation (keeps models light for mobile)
var _sets := {}                # "matte" / "gloss" -> {v, n, uv, b, w, i}


func _init(pal: Dictionary, weights: Callable = Callable()) -> void:
	palette = pal
	weigher = weights
	skinned = not weights.is_null()


func _arrays(gloss: bool) -> Dictionary:
	var k := "gloss" if gloss else "matte"
	if not _sets.has(k):
		_sets[k] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
			"b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array()}
	return _sets[k]


func _uv(col: Color) -> Vector2:
	var key := col.to_html(false)
	if not palette.has(key):
		palette[key] = {"i": palette.size(), "c": col}
	var i: int = palette[key].i
	var size := float(PAL_CELLS * CELL_PX)
	return Vector2((i % PAL_CELLS) * CELL_PX + CELL_PX * 0.5, (i / PAL_CELLS) * CELL_PX + CELL_PX * 0.5) / size


static func palette_image(pal: Dictionary) -> Image:
	var img := Image.create(PAL_CELLS * CELL_PX, PAL_CELLS * CELL_PX, false, Image.FORMAT_RGB8)
	img.fill(Color.MAGENTA)
	for k in pal:
		var i: int = pal[k].i
		img.fill_rect(Rect2i((i % PAL_CELLS) * CELL_PX, (i / PAL_CELLS) * CELL_PX, CELL_PX, CELL_PX), pal[k].c)
	return img


## A grid surface. P(u, v) gives positions for u, v in 0..1; `hint(p)` gives an inside point
## used to orient normals outward. wrap_u closes the surface around u.
func surface(nu: int, nv: int, wrap_u: bool, P: Callable, hint: Callable, col: Color, mode, gloss := false) -> void:
	nu = maxi(int(round(nu * detail)), 5 if wrap_u else 2)
	nv = maxi(int(round(nv * detail)), 2)
	var s := _arrays(gloss)
	var cols := nu if wrap_u else nu + 1
	var pts: Array = []
	for j in nv + 1:
		var row: Array = []
		for i in cols:
			row.append(P.call(float(i) / nu, float(j) / nv))
		pts.append(row)
	var base: int = s.v.size()
	var uv := _uv(col)
	for j in nv + 1:
		for i in cols:
			var p: Vector3 = pts[j][i]
			var iu0: int = (i - 1 + cols) % cols if wrap_u else maxi(i - 1, 0)
			var iu1: int = (i + 1) % cols if wrap_u else mini(i + 1, cols - 1)
			var du: Vector3 = pts[j][iu1] - pts[j][iu0]
			var dv: Vector3 = pts[mini(j + 1, nv)][i] - pts[maxi(j - 1, 0)][i]
			var nn := du.cross(dv)
			var out: Vector3 = p - hint.call(p)
			if nn.length_squared() < 1e-12:
				nn = out
			nn = nn.normalized()
			if nn.dot(out) < 0.0:
				nn = -nn
			s.v.append(p)
			s.n.append(nn)
			s.uv.append(uv)
			_add_weights(s, p, mode)
	var quads := cols if wrap_u else nu
	for j in nv:
		for i in quads:
			var a := base + j * cols + i
			var b := base + j * cols + (i + 1) % cols
			var c := base + (j + 1) * cols + i
			var d := base + (j + 1) * cols + (i + 1) % cols
			_tri(s, a, b, c)
			_tri(s, b, d, c)


func _tri(s: Dictionary, a: int, b: int, c: int) -> void:
	var pa: Vector3 = s.v[a]
	var fn: Vector3 = (s.v[b] - pa).cross(s.v[c] - pa)
	if fn.length_squared() < 1e-14:
		return
	var avg: Vector3 = s.n[a] + s.n[b] + s.n[c]
	# Godot treats clockwise triangles as front faces
	if fn.dot(avg) > 0.0:
		s.i.append_array([a, c, b])
	else:
		s.i.append_array([a, b, c])


func _add_weights(s: Dictionary, p: Vector3, mode) -> void:
	if not skinned:
		return
	var bw: Array = weigher.call(p, mode)
	s.b.append_array(bw[0])
	s.w.append_array(bw[1])


# ------------------------------------------------------------------ primitives
## Surface of revolution. profile: Array of Vector2(h, r) along the frame's Y axis; the cross
## section is an ellipse r x r*depth. phi0..phi1 limits the sweep (0 = facing +Z).
func lathe(profile: Array, frame: Transform3D, col: Color, mode, depth := 1.0, segs := 18, phi0 := -PI, phi1 := PI, gloss := false) -> void:
	var full := is_equal_approx(phi1 - phi0, TAU)
	var n := profile.size() - 1
	var P := func(u: float, v: float) -> Vector3:
		var k := v * n
		var k0 := mini(int(k), n - 1)
		var t := k - k0
		var pr: Vector2 = profile[k0].lerp(profile[k0 + 1], t)
		var phi := lerpf(phi0, phi1, u)
		return frame * Vector3(sin(phi) * pr.y, pr.x, cos(phi) * pr.y * depth)
	var H := func(p: Vector3) -> Vector3:
		var local := frame.affine_inverse() * p
		return frame * Vector3(0, local.y, 0)
	surface(segs, n * 2 if n < 6 else n, full, P, H, col, mode, gloss)


func ellipsoid(center: Vector3, radii: Vector3, col: Color, mode, basis := Basis.IDENTITY, segs := 16, rings := 10, gloss := false) -> void:
	var frame := Transform3D(basis * Basis.from_scale(radii), center)
	var P := func(u: float, v: float) -> Vector3:
		var th := v * PI
		var phi := u * TAU
		return frame * Vector3(sin(th) * sin(phi), cos(th), sin(th) * cos(phi))
	surface(segs, rings, true, P, func(_p): return center, col, mode, gloss)


func sphere(center: Vector3, r: float, col: Color, mode, gloss := false) -> void:
	ellipsoid(center, Vector3.ONE * r, col, mode, Basis.IDENTITY, 12, 8, gloss)


## A shell over an ellipsoid with a cut-off that depends on direction: polar angle (from the
## top) runs from th_min to front/side/back cut angles. Used for hair caps, hoods, hats.
func shell(center: Vector3, radii: Vector3, col: Color, mode, front_deg: float, side_deg: float, back_deg: float, th_min_deg := 0.0, basis := Basis.IDENTITY, segs := 24, rings := 9, gloss := false) -> void:
	var frame := Transform3D(basis * Basis.from_scale(radii), center)
	var P := func(u: float, v: float) -> Vector3:
		var phi := u * TAU
		var c := cos(phi)
		var cut := lerpf(side_deg, front_deg, c) if c >= 0.0 else lerpf(side_deg, back_deg, -c)
		var th := deg_to_rad(lerpf(th_min_deg, cut, v))
		return frame * Vector3(sin(th) * sin(phi), cos(th), sin(th) * cos(phi))
	surface(segs, rings, true, P, func(_p): return center, col, mode, gloss)


func torus(center: Vector3, R: float, r: float, col: Color, mode, basis := Basis.IDENTITY, arc0 := 0.0, arc1 := TAU, segs := 20, sides := 8, gloss := false) -> void:
	var full := is_equal_approx(arc1 - arc0, TAU)
	var frame := Transform3D(basis, center)
	var P := func(u: float, v: float) -> Vector3:
		var a := lerpf(arc0, arc1, u)
		var b := v * TAU
		var ring := Vector3(cos(a), 0, sin(a))
		return frame * (ring * (R + r * cos(b)) + Vector3(0, r * sin(b), 0))
	var H := func(p: Vector3) -> Vector3:
		var l := frame.affine_inverse() * p
		var d := Vector3(l.x, 0, l.z)
		return frame * (d.normalized() * R if d.length() > 0.0001 else Vector3.ZERO)
	surface(segs, sides, full, P, H, col, mode, gloss)


## A cylinder/cone between two points (rounded ends optional).
func tube(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, mode, segs := 12, caps := true, depth := 1.0, gloss := false) -> void:
	var axis := b - a
	var L := axis.length()
	if L < 0.0001:
		return
	var y := axis / L
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	var frame := Transform3D(Basis(x, y, z), a)
	var prof: Array = [Vector2(0, ra), Vector2(L, rb)]
	if caps:
		prof = [Vector2(0, 0), Vector2(0, ra * 0.7), Vector2(0, ra), Vector2(L, rb), Vector2(L, rb * 0.7), Vector2(L, 0)]
	lathe(prof, frame, col, mode, depth, segs, -PI, PI, gloss)


func box(center: Vector3, size: Vector3, col: Color, mode, basis := Basis.IDENTITY, gloss := false) -> void:
	var s := _arrays(gloss)
	var uv := _uv(col)
	var h := size * 0.5
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var base: int = s.v.size()
		var c0 := nrm * h
		for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			var p: Vector3 = center + basis * (c0 + u * h * k[0] + v * h * k[1])
			s.v.append(p)
			s.n.append((basis * nrm).normalized())
			s.uv.append(uv)
			_add_weights(s, p, mode)
		_tri(s, base, base + 1, base + 2)
		_tri(s, base, base + 2, base + 3)


## A flat star prism (5 points) facing +Z in `basis`.
func star(center: Vector3, r: float, thick: float, col: Color, mode, basis := Basis.IDENTITY, gloss := false) -> void:
	var s := _arrays(gloss)
	var uv := _uv(col)
	for side in [1.0, -1.0]:
		var nrm: Vector3 = basis * Vector3(0, 0, side)
		var base: int = s.v.size()
		var cp: Vector3 = center + basis * Vector3(0, 0, side * thick * 0.5)
		s.v.append(cp)
		s.n.append(nrm)
		s.uv.append(uv)
		_add_weights(s, cp, mode)
		for k in 10:
			var a := PI / 2 + k * PI / 5
			var rr := r if k % 2 == 0 else r * 0.45
			var p: Vector3 = center + basis * Vector3(cos(a) * rr, sin(a) * rr, side * thick * 0.5)
			s.v.append(p)
			s.n.append(nrm)
			s.uv.append(uv)
			_add_weights(s, p, mode)
		for k in 10:
			_tri(s, base, base + 1 + k, base + 1 + (k + 1) % 10)


# --------------------------------------------------------------------- output
func commit(mats: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for k in ["matte", "gloss"]:
		if not _sets.has(k):
			continue
		var s: Dictionary = _sets[k]
		if s.i.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s.v
		arr[Mesh.ARRAY_NORMAL] = s.n
		arr[Mesh.ARRAY_TEX_UV] = s.uv
		arr[Mesh.ARRAY_INDEX] = s.i
		if skinned:
			arr[Mesh.ARRAY_BONES] = s.b
			arr[Mesh.ARRAY_WEIGHTS] = s.w
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[k])
		mesh.surface_set_name(mesh.get_surface_count() - 1, k)
	return mesh


func vertex_count() -> int:
	var n := 0
	for k in _sets:
		n += _sets[k].v.size()
	return n
