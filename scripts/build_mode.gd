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
var btn_place: Button
var btn_undo: Button
var _history: Array = []     # undo steps, newest last
const UNDO_STEPS := 20
var _touch := false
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
var _style_area := ""        # the area Walls & Floors is styling


func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	_touch = DisplayServer.is_touchscreen_available() or game.is_mobile()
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
		var b: Button = game._button(tr(t[1]), Vector2(0, 38))
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(set_tab.bind(t[0]))
		tabs_row.add_child(b)
		tab_buttons[t[0]] = b
	var btn_clear: Button = game._button(tr("Clear guests"), Vector2(0, 38))
	btn_clear.tooltip_text = tr("Send every guest home so tables can be moved or sold")
	btn_clear.pressed.connect(func():
		if game.customers.is_empty():
			hint.text = tr("No guests to send home")
			return
		game.ui.confirm(game.hud, tr("Send all guests home?\nThey leave without paying, but your rating stays the same."),
			tr("Send home"), func():
				var n: int = game.clear_guests()
				game.sfx("build_sell")
				hint.text = tr("%d guests sent home. Tables are free to move.") % n))
	top.add_child(btn_clear)
	# the kitchen's back wall (stoves and cooking stations) is arranged in its own panel
	var btn_kitchen: Button = game._button(tr("Kitchen layout"), Vector2(0, 38))
	btn_kitchen.tooltip_text = tr("Move stoves and cooking stations along the kitchen wall")
	btn_kitchen.pressed.connect(func():
		cancel_ghost()
		game.kitchen_panels.show_layout())
	top.add_child(btn_kitchen)
	btn_undo = game._button(tr("Undo"), Vector2(0, 38))
	btn_undo.pressed.connect(undo)
	top.add_child(btn_undo)
	btn_rotate = game._button(tr("Rotate (R)"), Vector2(0, 38))
	btn_rotate.pressed.connect(rotate)
	top.add_child(btn_rotate)
	btn_move = game._button(tr("Move"), Vector2(0, 38))
	btn_move.pressed.connect(move_selected)
	top.add_child(btn_move)
	btn_sell = game._button(tr("Sell"), Vector2(0, 38))
	btn_sell.pressed.connect(sell_selected)
	top.add_child(btn_sell)
	btn_place = game._button(tr("Buy"), Vector2(0, 38))
	btn_place.add_theme_color_override("font_color", Color("ffd34d"))
	btn_place.pressed.connect(func():
		if ghost:
			_place())
	btn_place.visible = false
	top.add_child(btn_place)
	var done: Button = game._button(tr("Done"), Vector2(80, 38))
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
	scroll.custom_minimum_size = Vector2(0, 128)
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
		var it := Catalog.item(id)
		if it.has("sprite"):
			p = Art.SARAWAK_DECOR + it.sprite + ".png"   # the drawing itself is the card picture
		_thumbs[id] = load(p) if ResourceLoader.exists(p) else null
	return _thumbs[id]


func _fill_cards() -> void:
	for c in cards.get_children():
		cards.remove_child(c)
		c.queue_free()
	if tab == "surfaces":
		var areas: Array = game.style_areas()
		if not _style_area in areas:
			_style_area = game.style_area_at(game.camera.focus)
		if areas.size() > 1:
			cards.add_child(_area_picker(areas))
		for kind in ["walls", "floors"]:
			if kind == "walls" and _style_area in game.FLOOR_ONLY_AREAS:
				continue
			var table: Dictionary = Catalog.WALLS if kind == "walls" else Catalog.FLOORS
			for style in table:
				cards.add_child(_surface_card(kind, style, table[style]))
		return
	for id in Catalog.items_in_tab(tab):
		cards.add_child(_item_card(id))


## A card: a picture filling the top, the name and price underneath.
func _card(pic: Texture2D, text: String) -> Button:
	var b: Button = game._button("", Vector2(150, 122))
	b.add_theme_font_size_override("font_size", 12)
	b.text = text
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sbx: StyleBox = b.get_theme_stylebox(st).duplicate()
		sbx.content_margin_top = 78
		sbx.content_margin_bottom = 6
		b.add_theme_stylebox_override(st, sbx)
	if pic:
		var tr := TextureRect.new()
		tr.texture = pic
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.set_anchors_preset(Control.PRESET_TOP_WIDE)
		tr.offset_left = 6
		tr.offset_right = -6
		tr.offset_top = 5
		tr.offset_bottom = 77
		b.add_child(tr)
	return b


func _item_card(id: String) -> Button:
	var it := Catalog.item(id)
	var locked: bool = game.level < it.level
	var b := _card(_thumb(id), "")
	var extra := ""
	if it.kind == "table":
		extra = tr("  %d seats") % it.seats
	b.text = "%s\n%s" % [tr(it.name), (tr("Level %d") % it.level) if locked else ("$%d  +%d%s" % [it.cost, it.beauty, extra])]
	b.disabled = locked
	b.tooltip_text = "%s (%s, %s)" % [it.name, Catalog.STYLES[it.style].name, it.kind]
	b.pressed.connect(start_ghost.bind(id, 0))
	return b


## Which area the wall and floor cards style: each area keeps its own finish.
func _area_picker(areas: Array) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var title := Label.new()
	title.text = tr("Style which area?")
	title.add_theme_font_size_override("font_size", 13)
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	box.add_child(grid)
	for a in areas:
		var b: Button = game._button(game.area_label(a), Vector2(128, 24))
		b.add_theme_font_size_override("font_size", 12)
		if a == _style_area:
			b.add_theme_color_override("font_color", Color("ffd34d"))
		b.pressed.connect(func():
			_style_area = a
			game.focus_style_area(a)
			_fill_cards())
		grid.add_child(b)
	return box


func _surface_card(kind: String, style: String, s: Dictionary) -> Button:
	var owned: bool = style in game.owned_surfaces[kind]
	var current: bool = game.area_style(_style_area, kind) == style
	var locked: bool = game.level < s.level
	# rendered preview of the finish in a room corner (tools/make_thumbnails.gd)
	var b := _card(_thumb("surface_%s_%s" % [kind, style]), "")
	var status := tr("In use") if current else (tr("Apply (owned)") if owned else ((tr("Level %d") % s.level) if locked else "$%d" % s.cost))
	b.text = (tr("%s: %s") + "\n%s") % [tr("Walls") if kind == "walls" else tr("Floor"), tr(s.name), status]
	b.disabled = current or locked
	b.pressed.connect(func():
		game.apply_surface(kind, style, _style_area)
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
	_lock_speed(true)
	Visuals.pop_out(game.shop_bar)
	panel.visible = true
	set_tab(tab)
	_update_info()
	game._refresh_layout()   # the placement checks build on the current walk grid
	(func(): Visuals.slide_up(panel)).call_deferred()
	_build_grid()
	if not bool(game.ui.settings.get_value("tutorial", "build_done", false)) and not game.demo:
		_show_tutorial.call_deferred()


func close() -> void:
	if not active:
		return
	if ghost and ghost_ok and not _auto_ghost and (_touch or not moving.is_empty()):
		_place()   # pressing Done with an item that fits builds it rather than throwing it away
	cancel_ghost()
	_select({})
	active = false
	if _tutorial:
		_close_tutorial()
	_history.clear()
	_free_grid()
	Visuals.pop_out(panel)
	game.shop_bar.visible = true
	Visuals.pop_in(game.shop_bar, game.shop_bar.scale)
	_lock_speed(false)
	game.ui.set_speed(maxi(_prev_speed, 1))
	game._save_game()


## The speed buttons are greyed out while building: the game stays paused until Done.
func _lock_speed(on: bool) -> void:
	for b in game.ui.speed_buttons:
		b.disabled = on
		b.modulate.a = 0.45 if on else 1.0


# ===================================================================== ghost
func start_ghost(id: String, rot := 0) -> void:
	cancel_ghost(false)
	_auto_ghost = false
	_select({})
	ghost_id = id
	ghost_rot = rot
	ghost = Art.build(id, [])
	for n in ghost.find_children("*", "", true, false):
		if n is Light3D or n is CPUParticles3D:
			n.visible = false
	game.add_child(ghost)
	_last_cell = Vector2i(-999, -999)
	# show it straight away on the nearest free spot to the middle of the view
	var vp: Vector2 = game.get_viewport().get_visible_rect().size
	var centre := _ground_point(Vector2(vp.x * 0.5, (vp.y - panel.size.y) * 0.5))
	if not moving.is_empty():
		centre = moving.pos
	else:
		ghost_rot = _last_rot.get(id, rot)
		if _last_pos != null and _on_screen(_last_pos):
			centre = _last_pos    # start beside the last thing built (while it's in view)
	_set_ghost(_find_spot(centre))
	_update_buttons()


func _on_screen(p: Vector3) -> bool:
	var cam: Camera3D = game.camera
	if cam.is_position_behind(p):
		return false
	var sp := cam.unproject_position(p)
	var vp: Vector2 = game.get_viewport().get_visible_rect().size
	return Rect2(Vector2.ZERO, Vector2(vp.x, vp.y - panel.size.y)).has_point(sp)


## Snaps to the half-metre grid, stepping back inward if rounding pushed it over an edge.
func _snap_inside(p: Vector3, fp: Vector2) -> Vector3:
	var area := _area_for(p)
	var lo := _clamp_in(area, Vector3(-INF, 0, -INF), fp)
	var hi := _clamp_in(area, Vector3(INF, 0, INF), fp)
	var x := _snap(p.x, fp.x)
	var z := _snap(p.z, fp.y)
	while x > hi.x + 0.001:
		x -= GRID
	while x < lo.x - 0.001:
		x += GRID
	while z > hi.z + 0.001:
		z -= GRID
	while z < lo.z - 0.001:
		z += GRID
	return Vector3(x, 0, z)


var _spot_found := true
var _last_rot := {}              # item id -> the way the last one was turned
var _last_pos = null             # where the last item went, so the next starts beside it
var _auto_ghost := false         # the preview is the automatic "next one" (Done won't buy it)
const SEARCH_BUDGET_MS := 250   # a full room can never freeze the game while searching


## The nearest spot where the current ghost item fits: first in growing rings around `near`,
## then anywhere in the build areas (nearest first), so a full room just sends it next door.
## Overlaps are tested cheaply first; the slower walk-path test only runs on spots that pass,
## within a time budget, so even a packed restaurant can't freeze the game.
func _find_spot(near: Vector3, max_r := 24) -> Vector3:
	var fp := Catalog.footprint(ghost_id, ghost_rot)
	var it := Catalog.item(ghost_id)
	near = _clamp_to_room(near, fp)
	var t0 := Time.get_ticks_msec()
	var occ := _occupied_rects()
	var tried := {}
	var cands: Array = []
	for r in range(0, max_r + 1):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) == r:
					cands.append(_snap_inside(_clamp_to_room(near + Vector3(dx * GRID, 0, dz * GRID), fp), fp))
	var far: Array = []
	if it.kind != "wall" and max_r >= 24:
		for area in game.build_areas():
			var x: float = area.position.x + fp.x * 0.5
			while x <= area.end.x - fp.x * 0.5 + 0.001:
				var z: float = area.position.y + fp.y * 0.5
				while z <= area.end.y - fp.y * 0.5 + 0.001:
					far.append(_snap_inside(Vector3(x, 0, z), fp))
					z += GRID
				x += GRID
		far.sort_custom(func(a, b): return a.distance_squared_to(near) < b.distance_squared_to(near))
	cands.append_array(far)
	for c in cands:
		var key := Vector2i(roundi(c.x * 4), roundi(c.z * 4))
		if tried.has(key):
			continue
		tried[key] = true
		var wp := _wall_pos(c)
		if it.kind != "wall" and _hits(occ, c, fp):
			continue
		if not game.check_placement(ghost_id, wp, ghost_rot, moving, true).ok:
			continue
		if game.check_placement(ghost_id, wp, ghost_rot, moving).ok:
			_spot_found = true
			return c
		if Time.get_ticks_msec() - t0 > SEARCH_BUDGET_MS:
			break
	_spot_found = false
	return near


## Footprints of placed items on the ghost's layer (floor items, rugs or ceiling).
func _occupied_rects() -> Array:
	var kind: String = Catalog.item(ghost_id).kind
	var layer := "rug" if kind == "rug" else ("ceiling" if kind == "ceiling" else "solid")
	var out: Array = []
	for r in game.placed:
		if r == moving:
			continue
		var rk: String = Catalog.item(r.id).kind
		var rl := "rug" if rk == "rug" else ("ceiling" if rk == "ceiling" else ("solid" if game._blocks_walking(r.id) else "none"))
		if rl != layer:
			continue
		var f: Dictionary = game._footprint(r.id, r.pos, r.rot, r.yaw)
		out.append(Rect2(f.pos.x - f.size.x * 0.5, f.pos.z - f.size.y * 0.5, f.size.x, f.size.y))
	return out


func _hits(occ: Array, c: Vector3, fp: Vector2) -> bool:
	var rect := Rect2(c.x - fp.x * 0.5, c.z - fp.y * 0.5, fp.x, fp.y).grow(-0.01)
	for o in occ:
		if rect.intersects(o):
			return true
	return false


func _wall_pos(p: Vector3) -> Vector3:
	var it := Catalog.item(ghost_id)
	return game.wall_snap(p, it.size).pos if it.kind == "wall" else p


## Keeps the item's footprint inside the area it's over (the dining room, the terrace, the
## Sidewalk Cafe, East Wing, Rooftop or Hawker Court), so an item dropped near an edge slides in
## rather than turning red.
func _clamp_to_room(p: Vector3, fp: Vector2) -> Vector3:
	return _clamp_in(_area_for(p), p, fp)


## The build area under (or nearest to) a ground point.
func _area_for(p: Vector3) -> Rect2:
	var best: Rect2
	var best_d := INF
	for r in game.build_areas():
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.z, r.position.y, r.end.y))
		var d := q.distance_to(Vector2(p.x, p.z))
		if d < best_d:
			best_d = d
			best = r
	return best


func _clamp_in(r: Rect2, p: Vector3, fp: Vector2) -> Vector3:
	var x0: float = r.position.x + fp.x * 0.5
	var x1: float = r.end.x - fp.x * 0.5
	var z0: float = r.position.y + fp.y * 0.5
	var z1: float = r.end.y - fp.y * 0.5
	return Vector3(clampf(p.x, x0, maxf(x0, x1)), 0, clampf(p.z, z0, maxf(z0, z1)))


func cancel_ghost(put_back := true) -> void:
	if ghost:
		ghost.queue_free()
		ghost = null
	if put_back and not moving.is_empty():
		game.put_back(moving)
	moving = {}
	ghost_id = ""
	hint.text = ""
	_grid_footprint(Rect2(), true)


func rotate() -> void:
	if ghost:
		_auto_ghost = false
		game.sfx("build_rotate")
		ghost_rot = (ghost_rot + 1) % 4
		_last_cell = Vector2i(-999, -999)
		_set_ghost(_find_spot(ghost_pos))
	elif not selected.is_empty():
		var old_rot: int = selected.rot
		if not game.rotate_item(selected):
			hint.text = tr("Guests are using that table. Press Clear guests to free it.") if game._table_busy(selected) else tr("No room to rotate it there")
		else:
			_remember({"type": "rotate", "rec": selected, "rot": old_rot})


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
	_auto_ghost = false
	var p := _clamp_to_room(_ground_point(screen), Catalog.footprint(ghost_id, ghost_rot))
	_set_ghost(p, force)


## Moves the ghost to a ground point (snapped to the grid) and colours it green or red.
func _set_ghost(p: Vector3, force := true) -> void:
	var it := Catalog.item(ghost_id)
	var fp := Catalog.footprint(ghost_id, ghost_rot)
	var pos := _snap_inside(p, fp)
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
	if res.ok:
		hint.text = tr("Drag it where you like, then tap it or press Buy") if _touch and moving.is_empty() else ""
	elif not _spot_found:
		hint.text = tr("No free space for this. Try rotating it (R), moving furniture or expanding.")
		_spot_found = true
	else:
		hint.text = res.reason
	var m := _ok_mat if res.ok else _bad_mat
	_grid_footprint(_footprint_rect(pos, yaw), res.ok)
	if btn_place and btn_place.visible:
		btn_place.disabled = not res.ok
	for mi in ghost.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ====================================================================== grid
var _grids: Array = []
var _grid_mat: ShaderMaterial


## A soft half-metre grid over every buildable floor area, shown while building.
func _build_grid() -> void:
	_free_grid()
	if _grid_mat == null:
		_grid_mat = ShaderMaterial.new()
		_grid_mat.shader = load("res://shaders/build_grid.gdshader")
	var areas: Array = game.build_areas()
	for r in areas:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = r.size
		mi.mesh = pm
		mi.material_override = _grid_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		game.add_child(mi)
		mi.position = Vector3(r.get_center().x, 0.035, r.get_center().y)
		_grids.append(mi)
	_grid_footprint(Rect2(), true)


func _free_grid() -> void:
	for g in _grids:
		if is_instance_valid(g):
			g.queue_free()
	_grids.clear()


func _footprint_rect(pos: Vector3, yaw: float) -> Rect2:
	var it := Catalog.item(ghost_id)
	if it.kind == "wall":
		var d := Vector3(sin(yaw), 0, cos(yaw))
		var c: Vector3 = pos + d * float(it.size.y) * 0.5
		var sz: Vector2 = Vector2(absf(d.x) * it.size.y + absf(d.z) * it.size.x, absf(d.z) * it.size.y + absf(d.x) * it.size.x)
		return Rect2(c.x - sz.x * 0.5, c.z - sz.y * 0.5, sz.x, sz.y)
	var fp := Catalog.footprint(ghost_id, ghost_rot)
	return Rect2(pos.x - fp.x * 0.5, pos.z - fp.y * 0.5, fp.x, fp.y)


func _grid_footprint(r: Rect2, ok: bool) -> void:
	if _grid_mat == null:
		return
	_grid_mat.set_shader_parameter("fp_min", r.position)
	_grid_mat.set_shader_parameter("fp_max", r.end)
	_grid_mat.set_shader_parameter("fp_color", Color(0.3, 0.95, 0.45, 0.3) if ok else Color(1.0, 0.3, 0.25, 0.32))


# ================================================================== picking
## The placed item under a screen point, judged by what you see: each item's on-screen
## outline (its 3D bounds projected to the screen) plus a finger-sized margin. Smaller items
## win over bigger ones underneath them, and rugs only win when nothing else is there.
func pick_item(screen: Vector2) -> Dictionary:
	var cam: Camera3D = game.camera
	var pad := 18.0 * (1.8 if _touch else 1.0)
	var best: Dictionary = {}
	var best_score := INF
	for r in game.placed:
		var n: Node3D = r.get("node")
		if not is_instance_valid(n):
			continue
		var box := _screen_box(n, cam)
		if box.size == Vector2.ZERO or not box.grow(pad).has_point(screen):
			continue
		var score := box.get_area()
		if Catalog.item(r.id).kind == "rug":
			score = score * 20.0 + 1e6
		if not box.has_point(screen):
			score += 2e5   # only inside the finger margin
		if score < best_score:
			best_score = score
			best = r
	if best.is_empty():
		return game.item_at(_ground_point(screen))
	return best


func _screen_box(n: Node3D, cam: Camera3D) -> Rect2:
	var aabb: AABB
	if n.has_meta("pick_aabb"):
		aabb = n.get_meta("pick_aabb")
	else:
		var first := true
		var inv := n.global_transform.affine_inverse()
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			if not mi.visible or mi.mesh == null or mi.mesh is PlaneMesh:
				continue   # skip contact shadows and other flat helpers
			var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
			aabb = b if first else aabb.merge(b)
			first = false
		if first:
			return Rect2()
		n.set_meta("pick_aabb", aabb)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in 8:
		var w: Vector3 = n.global_transform * aabb.get_endpoint(i)
		if cam.is_position_behind(w):
			continue
		var sp := cam.unproject_position(w)
		lo = lo.min(sp)
		hi = hi.max(sp)
	if lo.x == INF:
		return Rect2()
	return Rect2(lo, hi - lo)


# ===================================================================== dragging
## Swipe to move: drag the item being placed, or drag a selected item to move it.
var _drag_on := false        # a drag gesture that belongs to build mode
var _drag_item: Dictionary = {}
var _drag_start := Vector2.ZERO
var _drag_dist := 0.0
var _drag_moving_existing := false
var _drag_end_frame := -100   # when a drag ended: the finger's emulated mouse release right after is not a tap


func _input(event: InputEvent) -> void:
	if not active or game.kitchen_panels.layout_open():
		return
	var press := false
	var release := false
	var pos := Vector2.ZERO
	var rel := Vector2.ZERO
	if event is InputEventScreenTouch and event.index == 0:
		press = event.pressed
		release = not event.pressed
		pos = event.position
	elif event is InputEventScreenDrag and event.index == 0:
		pos = event.position
		rel = event.relative
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		press = event.pressed
		release = not event.pressed
		pos = event.position
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _drag_on:
		pos = event.position
		rel = event.relative
	else:
		return
	if press:
		_drag_on = false
		_drag_item = {}
		_drag_dist = 0.0
		_drag_start = pos
		if panel.get_global_rect().has_point(pos):
			return
		var g := _ground_point(pos)
		if ghost and _footprint_rect(ghost_pos, ghost.rotation.y).grow(0.6).has_point(Vector2(g.x, g.z)):
			_drag_on = true
		elif ghost == null and not selected.is_empty() and pick_item(pos) == selected:
			_drag_on = true
			_drag_item = selected
		TouchScroll.capture = _drag_on
	elif release:
		if _drag_on and _drag_dist > 10.0:
			get_viewport().set_input_as_handled()
			_drag_end_frame = Engine.get_process_frames()
			if ghost:
				# dragging only moves the preview (to the nearest spot that fits); buying is a
				# separate tap. Furniture you already own is put down where you let go.
				_nudge()
				if ghost_ok and _drag_moving_existing:
					_place()
				_update_buttons()
		_drag_on = false
		_drag_moving_existing = false
		TouchScroll.capture = false
	elif _drag_on and rel != Vector2.ZERO:
		_drag_dist += rel.length()
		if _drag_dist < 10.0:
			return
		if ghost == null and not _drag_item.is_empty():
			move_selected()
			_drag_moving_existing = ghost != null
			_drag_item = {}
		if ghost:
			_update_ghost(pos)
		get_viewport().set_input_as_handled()


## The tapped spot doesn't quite fit: hop to the nearest spot (within ~2 m) that does.
func _nudge() -> void:
	if ghost_ok or ghost == null:
		return
	var spot := _find_spot(ghost_pos, 8)
	if _spot_found:
		_set_ghost(spot)
	_spot_found = true


func _place() -> void:
	if not ghost_ok:
		game.sfx("build_deny")
		return
	var was_moving := not moving.is_empty()
	var old: Dictionary = {}
	if was_moving:
		old = {"type": "move", "rec": moving, "pos": moving.get("undo_pos", moving.pos), "rot": moving.get("undo_rot", moving.rot)}
	var rec: Dictionary = game.place_item(ghost_id, ghost_pos, ghost_rot, moving)
	_remember(old if was_moving else {"type": "buy", "rec": rec, "cost": Catalog.item(ghost_id).cost})
	moving = {}
	_update_info()
	_fill_cards()
	if not was_moving:
		_last_rot[ghost_id] = ghost_rot
		_last_pos = ghost_pos
	if was_moving or game.money < Catalog.item(ghost_id).cost:
		cancel_ghost(false)
	else:
		# keep building the same item: the next one waits on the nearest free spot, turned the
		# same way, so a row of tables is just Buy, Buy, Buy
		var built_name: String = tr(Catalog.item(ghost_id).name)
		_last_cell = Vector2i(-999, -999)
		_set_ghost(_find_spot(ghost_pos))
		_auto_ghost = true
		if ghost_ok:
			hint.text = tr("%s built! Buy again for the next one, or tap Cancel") % built_name if _touch \
				else tr("%s built! Click to place the next one, or right-click to stop") % built_name
	_update_buttons()


# ================================================================= selection
func _select(rec: Dictionary) -> void:
	if not selected.is_empty() and is_instance_valid(selected.get("node")):
		selected.node.scale = Vector3.ONE
	selected = rec
	if not rec.is_empty():
		game.sfx("build_select")
		var tw: Tween = Visuals.ui_tween(game).set_loops(2)
		tw.tween_property(rec.node, "scale", Vector3.ONE * 1.06, 0.12)
		tw.tween_property(rec.node, "scale", Vector3.ONE, 0.12)
		hint.text = tr("%s  - Move, Rotate or Sell (refund $%d)") % [tr(Catalog.item(rec.id).name), game.sell_value(rec)]
	_update_buttons()


# =================================================================== tutorial
var _tutorial: PanelContainer


## A three-step "how to build" card shown the first time Build is opened.
func _show_tutorial() -> void:
	if _tutorial:
		_tutorial.queue_free()
	_tutorial = PanelContainer.new()
	_tutorial.add_theme_stylebox_override("panel", game._style(Color(0.16, 0.24, 0.2, 0.96), 16, Color("7be07f")))
	game.hud.add_child(_tutorial)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_tutorial.add_child(vb)
	vb.add_child(game._label(tr("HOW TO BUILD"), 15, Color("7be07f")))
	var steps: Array = [
		[tr("Pick a card below: tables first, then decorations in any style."), tr("Pick a card below: tables first, then decorations in any style.")],
		[tr("Drag the preview where you want it. Green fits, red doesn't."), tr("Move the mouse to aim. Green fits, red doesn't. R rotates.")],
		[tr("Tap the preview or press Buy. Made a mistake? Press Undo."), tr("Click to buy. Made a mistake? Press Undo (Ctrl+Z).")],
	]
	for i in steps.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		vb.add_child(row)
		var num: Label = game._label(str(i + 1), 20, Color("1b2a22"))
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		num.custom_minimum_size = Vector2(32, 32)
		var circle := StyleBoxFlat.new()
		circle.bg_color = Color("7be07f")
		circle.set_corner_radius_all(16)
		num.add_theme_stylebox_override("normal", circle)
		row.add_child(num)
		var txt: Label = game._label(steps[i][0] if _touch else steps[i][1], 16, Color("f3fff0"))
		txt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(txt)
	var ok: Button = game._button(tr("Got it"), Vector2(120, 40))
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	ok.pressed.connect(_close_tutorial)
	vb.add_child(ok)
	# above the build panel, centred
	_tutorial.reset_size()
	var vp: Vector2 = game.get_viewport().get_visible_rect().size
	var panel_top: float = vp.y - 10.0 - panel.get_combined_minimum_size().y
	_tutorial.position = Vector2((vp.x - _tutorial.size.x) * 0.5, maxf(70.0, panel_top - _tutorial.size.y - 14.0))
	Visuals.pop_in(_tutorial, Vector2.ONE, 0.3)


func _close_tutorial() -> void:
	if _tutorial:
		Visuals.pop_out(_tutorial, _tutorial.queue_free)
		_tutorial = null
	game.ui.settings.set_value("tutorial", "build_done", true)
	game.ui._save_settings()


# ======================================================================= undo
func _remember(step: Dictionary) -> void:
	_history.append(step)
	if _history.size() > UNDO_STEPS:
		_history.pop_front()
	_update_buttons()


## Undoes the last buy, move, rotate or sell made in this build session.
func undo() -> void:
	if ghost:
		cancel_ghost()   # a preview or an item being moved goes back first
		_update_buttons()
		return
	_select({})
	if _history.is_empty():
		return
	var step: Dictionary = _history.pop_back()
	var ok := true
	var what := ""
	match step.type:
		"buy":
			var rec: Dictionary = step.rec
			what = tr("bought ") + tr(Catalog.item(rec.id).name)
			if not rec in game.placed or not game.pick_up(rec):
				ok = false
			else:
				game.money += int(step.cost)   # full refund
				game.stats.placed = maxi(0, int(game.stats.placed) - 1)
		"move":
			var rec: Dictionary = step.rec
			what = tr("moved ") + tr(Catalog.item(rec.id).name)
			if not rec in game.placed or not game.check_placement(rec.id, step.pos, step.rot, rec).ok or not game.pick_up(rec):
				ok = false
			else:
				game.place_item(rec.id, step.pos, step.rot, rec)
		"rotate":
			var rec: Dictionary = step.rec
			what = tr("rotated ") + tr(Catalog.item(rec.id).name)
			if not rec in game.placed or not game.check_placement(rec.id, rec.pos, step.rot, rec).ok:
				ok = false
			else:
				rec.rot = step.rot
				rec.yaw = step.rot * PI / 2.0
				rec.node.rotation.y = rec.yaw
				game._refresh_layout()
		"sell":
			# put the very same item back (so older undo steps for it still work) and take
			# the refund back
			var rec: Dictionary = step.rec
			what = tr("sold ") + tr(Catalog.item(step.id).name)
			if rec in game.placed or not game.check_placement(step.id, step.pos, step.rot, rec).ok:
				ok = false
			else:
				game.place_item(step.id, step.pos, step.rot, rec)
				game.money -= int(step.refund)
	if ok:
		game.sfx("build_undo")
		hint.text = tr("Undone: ") + what
	else:
		game.sfx("build_deny")
		hint.text = tr("Can't undo (%s): something is in the way or in use") % what
	_update_info()
	_fill_cards()
	game._save_game()


func _update_buttons() -> void:
	var has := not selected.is_empty()
	btn_move.disabled = not has
	btn_sell.disabled = not has
	btn_rotate.disabled = not (has or ghost != null)
	if btn_undo:
		btn_undo.disabled = _history.is_empty() and ghost == null
		btn_undo.text = tr("Cancel") if ghost != null and moving.is_empty() else tr("Undo")
	if btn_place:
		btn_place.visible = ghost != null and _touch
		if ghost != null:
			btn_place.text = tr("Put here") if not moving.is_empty() else tr("Buy $%d") % Catalog.item(ghost_id).cost
			btn_place.disabled = not ghost_ok


func move_selected() -> void:
	if selected.is_empty():
		return
	var rec := selected
	_select({})
	if not game.pick_up(rec):
		hint.text = tr("Guests are using that table. Press Clear guests to free it.")
		return
	var rot: int = rec.rot
	rec["undo_pos"] = rec.pos   # where it came from, for Undo
	rec["undo_rot"] = rec.rot
	start_ghost(rec.id, rot)
	moving = rec


func sell_selected() -> void:
	if selected.is_empty():
		return
	var rec := selected
	_select({})
	var step := {"type": "sell", "rec": rec, "id": rec.id, "pos": rec.pos, "rot": rec.rot, "refund": game.sell_value(rec)}
	if not game.sell_item(rec):
		hint.text = tr("Guests are using that table. Press Clear guests to free it.")
	else:
		_remember(step)
	_update_info()
	_fill_cards()


func _update_info() -> void:
	var pts: Dictionary = game.style_points()
	var parts: Array = []
	for s in Catalog.STYLE_IDS:
		parts.append("%s %d" % [tr(Catalog.STYLES[s].name), pts.get(s, 0)])
	info.text = tr("Style points:  %s      Ambience %d      $%d") % ["   ".join(parts), game.ambience(), game.money]
	_update_buttons()


# ===================================================================== input
func _unhandled_input(event: InputEvent) -> void:
	if not active or game.kitchen_panels.layout_open():
		return
	if event is InputEventScreenTouch:
		_touch = true
	if event is InputEventMouseMotion and event.button_mask == 0:
		_touch = false   # a real mouse is hovering
	if event is InputEventMouseMotion and not _touch:
		_update_ghost(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and ghost:
		cancel_ghost()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if game.camera.drag_distance > 14.0:
			game.camera.drag_distance = 0.0
			return
		if (_drag_on and _drag_dist > 10.0) or Engine.get_process_frames() - _drag_end_frame <= 2:
			# the end of a drag, not a tap: dragging only moves the preview (buying is its own tap)
			get_viewport().set_input_as_handled()
			return
		if ghost:
			if _touch:
				# preview first: tapping the preview (or Buy) buys it; tapping elsewhere moves it
				if _screen_box(ghost, game.camera).grow(24.0).has_point(event.position) and ghost_ok:
					_place()
				else:
					_update_ghost(event.position, true)
					_nudge()
				_update_buttons()
			else:
				_update_ghost(event.position, true)
				if ghost_ok:
					_place()
				else:
					_nudge()
		else:
			_select(pick_item(event.position))
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Z:
				if event.ctrl_pressed or event.meta_pressed:
					undo()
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
