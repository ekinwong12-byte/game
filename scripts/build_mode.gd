class_name BuildMode
extends Node
## Build mode: pick furniture from the catalogue and place it freely on a half-metre grid.
## The ghost preview turns green or red; wall items snap to the side walls. Click placed items
## to move, rotate or sell them. The game pauses while you build.

const GRID := 0.5

var game
var active := false
var panel: PanelContainer
var tab := "tables"
var tab_buttons := {}
var cards: HBoxContainer
var info: Label
var hint: Label
var btn_rotate: Button
var btn_move: Button
var btn_sell: Button
var ghost: Node3D
var ghost_id := ""
var ghost_rot := 0
var ghost_pos := Vector3.ZERO
var ghost_ok := false
var moving: Dictionary = {}      # placed record picked up for moving
var selected: Dictionary = {}
var _prev_speed := 1
var _last_cell := Vector2i(-999, -999)
var _ok_mat: StandardMaterial3D
var _bad_mat: StandardMaterial3D
var _thumbs := {}


func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ok_mat = _ghost_mat(Color(0.35, 0.95, 0.45, 0.55))
	_bad_mat = _ghost_mat(Color(1.0, 0.3, 0.25, 0.55))
	_build_ui()


func _ghost_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = false
	return m


# ===================================================================== UI
func _build_ui() -> void:
	panel = PanelContainer.new()
	var sb: StyleBoxFlat = game._style(Color(0.12, 0.08, 0.06, 0.95), 16, Color("e0a84a"))
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 12
	panel.offset_right = -12
	panel.offset_bottom = -10
	panel.visible = false
	game.hud.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	vb.add_child(top)
	# the style tabs swipe sideways so the action buttons always stay on screen
	var tab_scroll := ScrollContainer.new()
	tab_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	tab_scroll.custom_minimum_size = Vector2(120, 40)
	top.add_child(tab_scroll)
	TouchScroll.instance.register(tab_scroll)
	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 5)
	tab_scroll.add_child(tabs_row)
	for t in Catalog.TABS:
		var b: Button = game._button(t[1], Vector2(0, 38))
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(set_tab.bind(t[0]))
		tabs_row.add_child(b)
		tab_buttons[t[0]] = b
	btn_rotate = game._button("Rotate (R)", Vector2(0, 38))
	btn_rotate.pressed.connect(rotate)
	top.add_child(btn_rotate)
	btn_move = game._button("Move", Vector2(0, 38))
	btn_move.pressed.connect(move_selected)
	top.add_child(btn_move)
	btn_sell = game._button("Sell", Vector2(0, 38))
	btn_sell.pressed.connect(sell_selected)
	top.add_child(btn_sell)
	var done: Button = game._button("Done", Vector2(80, 38))
	done.add_theme_color_override("font_color", Color("7be07f"))
	done.pressed.connect(close)
	top.add_child(done)
	var row2 := HBoxContainer.new()
	vb.add_child(row2)
	info = game._label("", 13, Color("f3e6d3"))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(info)
	hint = game._label("", 13, Color("ffd34d"))
	row2.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 112)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	TouchScroll.instance.register(scroll)
	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 6)
	scroll.add_child(cards)


func set_tab(t: String) -> void:
	tab = t
	for k in tab_buttons:
		tab_buttons[k].add_theme_color_override("font_color", Color("ffd34d") if k == tab else Color("fff3df"))
	_fill_cards()


func _thumb(id: String) -> Texture2D:
	if not _thumbs.has(id):
		var p := "res://assets/thumbnails/%s.png" % id
		_thumbs[id] = load(p) if ResourceLoader.exists(p) else null
	return _thumbs[id]


func _fill_cards() -> void:
	for c in cards.get_children():
		cards.remove_child(c)
		c.queue_free()
	if tab == "surfaces":
		for kind in ["walls", "floors"]:
			var table: Dictionary = Catalog.WALLS if kind == "walls" else Catalog.FLOORS
			for style in table:
				cards.add_child(_surface_card(kind, style, table[style]))
		return
	for id in Catalog.items_in_tab(tab):
		cards.add_child(_item_card(id))


func _item_card(id: String) -> Button:
	var it := Catalog.item(id)
	var locked: bool = game.level < it.level
	var b: Button = game._button("", Vector2(150, 108))
	b.add_theme_font_size_override("font_size", 12)
	b.icon = _thumb(id)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	var extra := ""
	if it.kind == "table":
		extra = "  %d seats" % it.seats
	b.text = "%s\n%s" % [it.name, ("Level %d" % it.level) if locked else ("$%d  +%d%s" % [it.cost, it.beauty, extra])]
	b.disabled = locked
	b.tooltip_text = "%s (%s, %s)" % [it.name, Catalog.STYLES[it.style].name, it.kind]
	b.pressed.connect(start_ghost.bind(id, 0))
	return b


func _surface_card(kind: String, style: String, s: Dictionary) -> Button:
	var owned: bool = style in game.owned_surfaces[kind]
	var current: bool = (game.wall_style if kind == "walls" else game.floor_style) == style
	var locked: bool = game.level < s.level
	var b: Button = game._button("", Vector2(150, 108))
	b.add_theme_font_size_override("font_size", 12)
	var tex := "res://assets/styles/textures/tex_%s_%s.png" % ["wall" if kind == "walls" else "floor", style]
	if ResourceLoader.exists(tex):
		b.icon = load(tex)
		b.expand_icon = true
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	var status := "In use" if current else ("Apply (owned)" if owned else (("Level %d" % s.level) if locked else "$%d" % s.cost))
	b.text = "%s: %s\n%s" % ["Walls" if kind == "walls" else "Floor", s.name, status]
	b.disabled = current or locked
	b.pressed.connect(func():
		game.apply_surface(kind, style)
		_fill_cards())
	return b


# ================================================================== open/close
func open() -> void:
	if active:
		return
	active = true
	game.ui.close_all()
	_prev_speed = game.ui.speed_index
	game.ui.set_speed(0)
	game.shop_bar.visible = false
	panel.visible = true
	set_tab(tab)
	_update_info()


func close() -> void:
	if not active:
		return
	cancel_ghost()
	_select({})
	active = false
	panel.visible = false
	game.shop_bar.visible = true
	game.ui.set_speed(maxi(_prev_speed, 1))
	game._save_game()


# ===================================================================== ghost
func start_ghost(id: String, rot := 0) -> void:
	cancel_ghost(false)
	_select({})
	ghost_id = id
	ghost_rot = rot
	ghost = Art.build(id, [])
	for n in ghost.find_children("*", "", true, false):
		if n is Light3D or n is CPUParticles3D:
			n.visible = false
	game.add_child(ghost)
	_last_cell = Vector2i(-999, -999)
	_update_ghost(game.get_viewport().get_mouse_position(), true)


func cancel_ghost(put_back := true) -> void:
	if ghost:
		ghost.queue_free()
		ghost = null
	if put_back and not moving.is_empty():
		game.put_back(moving)
	moving = {}
	ghost_id = ""
	hint.text = ""


func rotate() -> void:
	if ghost:
		ghost_rot = (ghost_rot + 1) % 4
		_last_cell = Vector2i(-999, -999)
		_update_ghost(game.get_viewport().get_mouse_position(), true)
	elif not selected.is_empty():
		if not game.rotate_item(selected):
			hint.text = "No room to rotate it there"


func _ground_point(screen: Vector2) -> Vector3:
	var cam: Camera3D = game.camera
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	if absf(d.y) < 0.0001:
		return Vector3.ZERO
	return o + d * (-o.y / d.y)


func _snap(v: float, size: float) -> float:
	var half := size * 0.5
	return round((v - half) / GRID) * GRID + half


func _update_ghost(screen: Vector2, force := false) -> void:
	if ghost == null:
		return
	var p := _ground_point(screen)
	var it := Catalog.item(ghost_id)
	var fp := Catalog.footprint(ghost_id, ghost_rot)
	var pos := Vector3(_snap(p.x, fp.x), 0, _snap(p.z, fp.y))
	var yaw := ghost_rot * PI / 2.0
	if it.kind == "wall":
		var snapped: Dictionary = game.wall_snap(p, it.size)
		pos = snapped.pos
		yaw = snapped.yaw
	var cell := Vector2i(int(pos.x * 4), int(pos.z * 4))
	if cell == _last_cell and not force:
		return
	_last_cell = cell
	ghost_pos = pos
	ghost.position = pos
	ghost.rotation.y = yaw
	var res: Dictionary = game.check_placement(ghost_id, pos, ghost_rot, moving)
	ghost_ok = res.ok
	hint.text = "" if res.ok else res.reason
	var m := _ok_mat if res.ok else _bad_mat
	for mi in ghost.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _place() -> void:
	if not ghost_ok:
		game.sfx("angry")
		return
	var was_moving := not moving.is_empty()
	game.place_item(ghost_id, ghost_pos, ghost_rot, moving)
	moving = {}
	_update_info()
	_fill_cards()
	if was_moving or game.money < Catalog.item(ghost_id).cost:
		cancel_ghost(false)
	else:
		_last_cell = Vector2i(-999, -999)
		_update_ghost(game.get_viewport().get_mouse_position(), true)  # keep placing the same item


# ================================================================= selection
func _select(rec: Dictionary) -> void:
	if not selected.is_empty() and is_instance_valid(selected.get("node")):
		selected.node.scale = Vector3.ONE
	selected = rec
	if not rec.is_empty():
		var tw: Tween = game.create_tween().set_loops(2)
		tw.tween_property(rec.node, "scale", Vector3.ONE * 1.06, 0.12)
		tw.tween_property(rec.node, "scale", Vector3.ONE, 0.12)
		hint.text = "%s  - Move, Rotate or Sell (refund $%d)" % [Catalog.item(rec.id).name, game.sell_value(rec)]
	_update_buttons()


func _update_buttons() -> void:
	var has := not selected.is_empty()
	btn_move.disabled = not has
	btn_sell.disabled = not has
	btn_rotate.disabled = not (has or ghost != null)


func move_selected() -> void:
	if selected.is_empty():
		return
	var rec := selected
	_select({})
	if not game.pick_up(rec):
		hint.text = "Guests are using that table"
		return
	var rot: int = rec.rot
	start_ghost(rec.id, rot)
	moving = rec


func sell_selected() -> void:
	if selected.is_empty():
		return
	var rec := selected
	_select({})
	if not game.sell_item(rec):
		hint.text = "Guests are using that table"
	_update_info()
	_fill_cards()


func _update_info() -> void:
	var pts: Dictionary = game.style_points()
	var parts: Array = []
	for s in ["bistro", "japanese", "oldstyle", "italian", "french"]:
		parts.append("%s %d" % [Catalog.STYLES[s].name, pts.get(s, 0)])
	info.text = "Style points:  %s      Ambience %d      $%d" % ["   ".join(parts), game.ambience(), game.money]
	_update_buttons()


# ===================================================================== input
func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion:
		_update_ghost(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and ghost:
		cancel_ghost()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if game.camera.drag_distance > 14.0:
			game.camera.drag_distance = 0.0
			return
		if ghost:
			_update_ghost(event.position, true)
			_place()
		else:
			_select(game.item_at(_ground_point(event.position)))
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				rotate()
			KEY_DELETE, KEY_BACKSPACE:
				sell_selected()
			KEY_ESCAPE:
				if ghost:
					cancel_ghost()
				else:
					close()
		get_viewport().set_input_as_handled()
