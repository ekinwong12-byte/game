class_name ReviewCard
extends PanelContainer
## A newspaper-style card that drops in at the top of the screen: the food critic's review, and
## the weekly challenge results. It doesn't pause the game; tap it (or wait) to dismiss.

const PAPERS := ["The Daily Plate", "Gourmet Gazette", "The Tasting Times", "Morning Menu"]

var _left := 9.0


static func open(game, masthead: String, headline: String, stars: float, rows: Array, footer: String, accent := Color("ffd34d")) -> ReviewCard:
	for old in game.hud.get_children():
		if old is ReviewCard:
			old.queue_free()
	var c := ReviewCard.new()
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	var sb: StyleBoxFlat = game._style(Color("fbf3e2"), 10, Color("3a2418"))
	sb.set_border_width_all(3)
	sb.set_content_margin_all(16)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 10
	c.add_theme_stylebox_override("panel", sb)
	c.custom_minimum_size = Vector2(430, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	c.add_child(vb)
	var ink := Color("2a1c12")
	var mast: Label = game._label(masthead.to_upper(), 13, Color("7a5a40"))
	mast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mast.remove_theme_constant_override("outline_size")
	vb.add_child(mast)
	var rule := ColorRect.new()
	rule.color = ink
	rule.custom_minimum_size = Vector2(0, 2)
	vb.add_child(rule)
	var head: Label = game._label(headline, 21, ink)
	head.remove_theme_constant_override("outline_size")
	head.autowrap_mode = TextServer.AUTOWRAP_WORD
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(head)
	if stars >= 0.0:
		var full := clampi(int(round(stars)), 0, 5)
		var st: Label = game._label("★".repeat(full) + "☆".repeat(5 - full) + "  %.1f" % stars, 30, Color("e0a020"))
		st.add_theme_color_override("font_outline_color", ink)
		st.add_theme_constant_override("outline_size", 5)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(st)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	vb.add_child(grid)
	for r in rows:
		var a: Label = game._label(str(r[0]), 15, ink)
		a.remove_theme_constant_override("outline_size")
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(a)
		var b: Label = game._label(str(r[1]), 15, Color(r[2]) if r.size() > 2 else ink)
		b.remove_theme_constant_override("outline_size")
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(b)
	if footer != "":
		var f: Label = game._label(footer, 16, accent.darkened(0.35))
		f.remove_theme_constant_override("outline_size")
		f.autowrap_mode = TextServer.AUTOWRAP_WORD
		f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(f)
	var hint: Label = game._label(c.tr("Tap to close"), 11, Color("9a7a60"))
	hint.remove_theme_constant_override("outline_size")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)
	game.hud.add_child(c)
	c.set_anchors_preset(Control.PRESET_CENTER_TOP)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.reset_size.call_deferred()
	c._place.call_deferred(game)
	return c


func _place(game) -> void:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var s := minf(1.0, (vs.x - 32.0) / maxf(size.x, 1.0))
	scale = Vector2.ONE * s
	pivot_offset = Vector2(size.x * 0.5, 0)
	position = Vector2((vs.x - size.x) * 0.5, 84.0)
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.25)
	position.y = 60.0
	tw.parallel().tween_property(self, "position:y", 84.0, 0.25)


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_close()


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		accept_event()
		_close()


func _close() -> void:
	set_process(false)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
