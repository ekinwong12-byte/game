class_name RestaurantTravel
extends CanvasLayer
## The screen shown while switching restaurants: it fades in over the old restaurant, stays up
## while the other restaurant loads (it lives on the scene tree's root, so it survives the
## reload), then fades away to reveal the new one. A little van drives along a road under the
## restaurant's name.

const COVER := 0.5
const HOLD := 0.55
const REVEAL := 0.75

var _bg: ColorRect
var _van: Control
var _road_w := 360.0
var _t := 0.0


static func go(tree: SceneTree, to_name: String, to_second: bool) -> void:
	var t := RestaurantTravel.new()
	t.layer = 120
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(t)
	t._build(to_name, to_second)
	t._run(tree)


func _build(to_name: String, to_second: bool) -> void:
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.color = Color("1d1410")
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vb)
	var pic_path := "res://assets/ui/upgrades/franchise.png"
	if ResourceLoader.exists(pic_path):
		var pic := TextureRect.new()
		pic.texture = load(pic_path)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(110, 110)
		vb.add_child(pic)
	var sub := _label(tr("Heading to your second restaurant") if to_second else tr("Heading back to your main restaurant"), 18, Color("e8d8c0"))
	vb.add_child(sub)
	var name_l := _label(to_name, 40, Color("ffd34d"))
	name_l.add_theme_color_override("font_outline_color", Color("5a2d1a"))
	name_l.add_theme_constant_override("outline_size", 10)
	vb.add_child(name_l)
	# the road and the van
	var road := Control.new()
	road.custom_minimum_size = Vector2(_road_w, 44)
	road.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(road)
	var tar := ColorRect.new()
	tar.color = Color("3a302a")
	tar.position = Vector2(0, 30)
	tar.size = Vector2(_road_w, 10)
	road.add_child(tar)
	for i in 9:
		var dash := ColorRect.new()
		dash.color = Color("f2d27a")
		dash.position = Vector2(12 + i * 40, 34)
		dash.size = Vector2(18, 2)
		road.add_child(dash)
	_van = Control.new()
	_van.size = Vector2(56, 30)
	road.add_child(_van)
	for part in [[Vector2(0, 8), Vector2(40, 18), Color("d9433a")], [Vector2(0, 0), Vector2(36, 10), Color("f4e6cc")],
			[Vector2(38, 10), Vector2(14, 16), Color("f4e6cc")], [Vector2(42, 12), Vector2(7, 6), Color("9fd8ff")]]:
		var r := ColorRect.new()
		r.position = part[0]
		r.size = part[1]
		r.color = part[2]
		_van.add_child(r)
	for wx in [8.0, 38.0]:
		var w := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("1e1e20")
		sb.set_corner_radius_all(6)
		w.add_theme_stylebox_override("panel", sb)
		w.position = Vector2(wx, 22)
		w.size = Vector2(12, 12)
		_van.add_child(w)


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_van):
		var k := fmod(_t / (COVER + HOLD + REVEAL + 0.4), 1.0)
		_van.position = Vector2(-20 + k * (_road_w - 16), 4 + sin(_t * 18.0) * 1.2)


func _run(tree: SceneTree) -> void:
	_bg.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_bg, "modulate:a", 1.0, COVER).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	Engine.set_meta("travelling", true)
	tree.reload_current_scene()
	# let the other restaurant build itself behind the cover, then reveal it
	await tree.process_frame
	await tree.process_frame
	await tree.create_timer(HOLD, true, false, true).timeout
	var tw2 := create_tween()
	tw2.tween_property(_bg, "modulate:a", 0.0, REVEAL).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw2.finished
	queue_free()
