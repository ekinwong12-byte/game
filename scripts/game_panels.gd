class_name GamePanels
extends Node
## Panels for growing the restaurant: the Menu (classic and themed dishes), Upgrades &
## Expansions, the Achievements book with reviews, and a photo mode that hides the HUD.

var game
var menu_panel: PanelContainer
var menu_list: VBoxContainer
var upgrades_panel: PanelContainer
var upgrades_list: VBoxContainer
var ach_panel: PanelContainer
var ach_body: VBoxContainer
var _photo := false
var _photo_hint: Label
var _refresh_timer := 0.0
var _buttons: Array = []   # [button, other conditions ok, cost]
var _sig := []

const STYLE_NAMES := {"bistro": "Bistro", "japanese": "Japanese", "oldstyle": "Old Style", "italian": "Italian", "french": "French", "sarawak": "Sarawak"}


func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	menu_panel = _scroll_panel(tr("MENU"), 560)
	menu_list = menu_panel.get_meta("list")
	upgrades_panel = _scroll_panel(tr("UPGRADES & EXPANSIONS"), 640)
	upgrades_list = upgrades_panel.get_meta("list")
	ach_panel = _scroll_panel(tr("ACHIEVEMENTS & REVIEWS"), 640)
	ach_body = ach_panel.get_meta("list")
	_photo_hint = game._label(tr("Photo mode: tap or press any key to return"), 16, Color("fff3df"))
	_photo_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_photo_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_photo_hint.offset_top = -40
	_photo_hint.add_theme_constant_override("outline_size", 8)
	_photo_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_photo_hint.visible = false
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)   # (owned by the panels, so a UI rebuild frees it)
	layer.add_child(_photo_hint)


func _scroll_panel(title: String, width: float) -> PanelContainer:
	var p: PanelContainer = game.ui._panel(title)
	var vb: VBoxContainer = p.get_child(0)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(width, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	TouchScroll.instance.register(scroll)
	p.set_meta("list", list)
	return p


func close_all() -> void:
	for p in [menu_panel, upgrades_panel, ach_panel]:
		Visuals.pop_out(p)


func _toggle(p: PanelContainer) -> void:
	var show := not p.visible
	game.ui.close_all()
	p.visible = show
	refresh()
	game.ui._center(p)


func toggle_menu() -> void:
	_toggle(menu_panel)


func toggle_upgrades() -> void:
	_toggle(upgrades_panel)


func toggle_achievements() -> void:
	_toggle(ach_panel)


func _clear(box: Container) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()   # deferred: the pressed button may still be emitting its signal


func _section(box: Container, text: String) -> void:
	box.add_child(game._label(text, 16, Color("e0a84a")))


## One row: a title and description on the left, a status or button on the right.
func _row(box: Container, title: String, desc: String, action: String, enabled: bool, cb: Callable, cost := 0, icon: Texture2D = null) -> void:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", game._style(Color(0.2, 0.15, 0.12, 0.9), 10))
	box.add_child(row)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	row.add_child(hb)
	if icon:
		var pic := TextureRect.new()
		pic.texture = icon
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# wide pictures (the expansion floor plans) get more width, up to 2:1
		var aspect := clampf(float(icon.get_width()) / maxf(icon.get_height(), 1.0), 1.0, 2.0)
		pic.custom_minimum_size = Vector2(72 * aspect, 72)
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(pic)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 0)
	hb.add_child(vb)
	vb.add_child(game._label(title, 16, Color("fff3df")))
	var d: Label = game._label(desc, 13, Color(0.86, 0.8, 0.72))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	vb.add_child(d)
	if cb.is_null():
		var st: Label = game._label(action, 15, Color("7be07f"))
		st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(st)
		return
	var b: Button = game._button(action, Vector2(130, 44))
	b.disabled = not enabled or game.money < cost
	_buttons.append([b, enabled, cost])
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func():
		cb.call()
		refresh())
	hb.add_child(b)


func refresh() -> void:
	_buttons.clear()
	_sig = _signature()
	if menu_panel.visible:
		_refresh_menu()
	if upgrades_panel.visible:
		_refresh_upgrades()
	if ach_panel.visible:
		_refresh_achievements()


func _refresh_menu() -> void:
	_clear(menu_list)
	var pts: Dictionary = game.style_points()
	if game.seaside():
		_section(menu_list, tr("Seaside dishes"))
		for d in Catalog.SEASIDE_DISHES:
			_dish_row(d, pts)
	_section(menu_list, tr("Classic dishes"))
	for d in game.BASE_DISHES:
		_dish_row(d, pts)
	_section(menu_list, tr("Themed dishes  (decorate in the style to unlock)"))
	for d in Catalog.THEMED_DISHES:
		if Catalog.THEMED_DISHES[d].style != "sarawak":
			_dish_row(d, pts)
	_section(menu_list, tr("Sarawak dishes  (decorate in Sarawak style to unlock more)"))
	for d in Catalog.THEMED_DISHES:
		if Catalog.THEMED_DISHES[d].style == "sarawak":
			_dish_row(d, pts)


## Upgrade and expansion pictures (rendered by tools/make_upgrade_icons.gd).
func _upgrade_picture(id: String) -> Texture2D:
	var p := "res://assets/ui/upgrades/%s.png" % id
	return load(p) if ResourceLoader.exists(p) else null


## Menu pictures: illustrated (assets/ui/dishes, from the menu board art) where there is one,
## else a rendered picture of the dish (tools/make_dish_icons.gd).
func _menu_picture(d: String) -> Texture2D:
	var p := "res://assets/ui/dishes/%s.png" % d
	return load(p) if ResourceLoader.exists(p) else null


func _dish_row(d: String, pts: Dictionary) -> void:
	var info: Dictionary = game.DISHES[d]
	var st: String = info.get("style", "")
	var desc := tr("sells for $%d, cooks in %.1fs") % [info.price, game.cook_time(d)]
	if st != "":
		desc += tr("   %s style %d/%d") % [tr(STYLE_NAMES[st]), mini(pts[st], int(info.needs)), int(info.needs)]
	if d == game.special_dish:
		desc += tr("   (today's special, +30%)")
	if d in game.unlocked:
		# recipe mastery: cooked 150 times -> +20% price and a star better
		if game.is_mastered(d):
			desc += "   " + tr("Mastered: +20% price, +1 star")
		else:
			desc += "   " + tr("Mastery %d/%d") % [int(game.dish_cooked.get(d, 0)), game.MASTERY]
	var pic: Texture2D = Art.dish_texture(info.icon) if info.has("icon") else _menu_picture(d)
	if d in game.unlocked:
		_row(menu_list, tr(info.name), desc, tr("On the menu"), false, Callable(), 0, pic)
		return
	var style_ok: bool = st == "" or pts[st] >= int(info.needs)
	var label := (tr("Add  $%d") % info.unlock) if style_ok else tr("Needs style")
	_row(menu_list, tr(info.name), desc, label, style_ok, game.buy_dish.bind(d), int(info.unlock), pic)


func _refresh_upgrades() -> void:
	_clear(upgrades_list)
	_section(upgrades_list, tr("Expand the restaurant"))
	var areas_head := false
	for i in Catalog.EXPANSIONS.size():
		var e: Dictionary = Catalog.EXPANSIONS[i]
		var free: bool = e.get("free", false)
		if free and not areas_head:
			areas_head = true
			_section(upgrades_list, tr("New areas & buildings"))
		if e.id == "franchise" and game.slot == 1:
			continue   # (this is the second restaurant)
		if e.id == "franchise" and e.id in game.expansions:
			_row(upgrades_list, tr(e.name), tr(e.desc), tr("Go"), true, func():
				close_all()
				game.ui.restaurants_dialog(), 0, _upgrade_picture(e.id))
			continue
		if e.id in game.expansions:
			_row(upgrades_list, tr(e.name), tr(e.desc), tr("Open"), false, Callable(), 0, _upgrade_picture(e.id))
			continue
		var ok: bool = game.expansion_available(i)
		var label: String
		if game.level < e.level:
			label = tr("Level %d") % e.level
		elif not ok:
			label = (tr("Needs %s") % tr(Catalog.UPGRADES[e.needs_upgrade].name)) if e.has("needs_upgrade") else tr("Locked")
		else:
			label = "$%d" % e.cost
		var rent_note: String = tr("   (+$%d/day rent)") % (int(e.cost * 0.01) if free else 200)
		if e.id == "franchise":
			rent_note = ""
		_row(upgrades_list, tr(e.name), tr(e.desc) + rent_note, label, ok, game.buy_expansion.bind(i), int(e.cost), _upgrade_picture(e.id))
	for cat in ["Exterior & Service", "Dining room", "Service & income", "Kitchen", "Kitchen staff", "Prestige"]:
		_section(upgrades_list, tr(cat))
		if cat == "Kitchen":
			var lay: Button = game._button(tr("Kitchen layout: move stoves and stations"), Vector2(0, 40))
			lay.pressed.connect(func(): game.kitchen_panels.show_layout())
			upgrades_list.add_child(lay)
		for id in Catalog.UPGRADES:
			var u: Dictionary = Catalog.UPGRADES[id]
			if u.cat != cat:
				continue
			if id in Kitchen.STATIONS and id in game.upgrades:
				# cooking stations have levels 1-3
				var lv: int = game.station_level(id)
				var title := "%s   %s" % [tr(u.name), tr("Level %d") % lv]
				var info := tr("level 2: 30% faster, level 3: 40% faster and one star better")
				if lv >= game.STATION_MAX:
					_row(upgrades_list, title, tr(u.desc).replace("20%", "40%") + "   " + tr("+1 star"), tr("Max"), false, Callable(), 0, _upgrade_picture(id))
				else:
					var need: int = game.next_level_needs(id)
					var lab: String = (tr("Level %d") % need) if game.level < need else tr("Level %d  $%d") % [lv + 1, game.next_level_cost(id)]
					_row(upgrades_list, title, info, lab, game.level >= need, game.buy_upgrade.bind(id), game.next_level_cost(id), _upgrade_picture(id))
				continue
			if u.has("level_desc") and id in game.upgrades:
				# dining room upgrades with levels: rank and comfy seating
				var lv2: int = game.station_level(id)
				var title2 := "%s   %s" % [tr(u.name), game.dining.rank_name() if id == "restaurant_rank" else tr("Level %d") % lv2]
				if lv2 >= game.STATION_MAX:
					_row(upgrades_list, title2, tr(u.level_desc[lv2 - 1]), tr("Max"), false, Callable(), 0, _upgrade_picture(id))
				else:
					var need2: int = game.next_level_needs(id)
					var lab2: String = (tr("Level %d") % need2) if game.level < need2 else tr("Level %d  $%d") % [lv2 + 1, game.next_level_cost(id)]
					_row(upgrades_list, title2, tr("Next: ") + tr(u.level_desc[lv2]), lab2, game.level >= need2, game.buy_upgrade.bind(id), game.next_level_cost(id), _upgrade_picture(id))
				continue
			if id in game.upgrades:
				_row(upgrades_list, tr(u.name), tr(u.desc), tr("Owned"), false, Callable(), 0, _upgrade_picture(id))
				continue
			var label: String = (tr("Level %d") % u.level) if game.level < u.level else "$%d" % u.cost
			var unlocked_ok: bool = game.upgrade_unlocked(id)
			if game.level >= u.level and not unlocked_ok:
				label = tr("Needs %s") % (tr("Car Park") if u.has("needs_exp") else tr(Catalog.UPGRADES[u.needs_up].name) if u.has("needs_up") else tr("Grand Restaurant"))
			_row(upgrades_list, tr(u.name), tr(u.desc), label, game.level >= u.level and unlocked_ok, game.buy_upgrade.bind(id), int(u.cost), _upgrade_picture(id))


func _refresh_achievements() -> void:
	_clear(ach_body)
	var lvl: Label = game._label(tr("%s   Restaurant level %d   (%d / %d XP)") % [game.shown_name(), game.level, game.xp, game.xp_needed(game.level)], 17, Color("8fc7ff"))
	ach_body.add_child(lvl)
	_section(ach_body, tr("Reviews"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	ach_body.add_child(grid)
	var rv: Dictionary = game.reviews()
	var stars := func(v: float) -> String:
		return "★".repeat(int(round(v))) + "☆".repeat(5 - int(round(v))) + "   %.1f" % v
	for k in rv:
		grid.add_child(game._label("%s  (%d%%)" % [tr(k), int(round(game.REVIEW_WEIGHTS[k] * 100))], 16, Color("f3e6d3")))
		grid.add_child(game._label(stars.call(rv[k]), 16, Color("ffc93c")))
	# the star rating is these four mixed by weight (it moves a little with every guest)
	if absf(game.buzz) >= 0.05:
		grid.add_child(game._label(tr("News & events"), 16, Color("f3e6d3")))
		grid.add_child(game._label("%+.1f" % game.buzz, 16, Color("7be07f") if game.buzz > 0 else Color("ff8a7a")))
	grid.add_child(game._label(tr("Overall"), 17, Color("ffd34d")))
	grid.add_child(game._label(stars.call(game.rating), 17, Color("ffd34d")))
	_section(ach_body, tr("Style points  (6+ = +5% tips, 12+ = +10%)"))
	var pts: Dictionary = game.style_points()
	var sp := ""
	for s in pts:
		sp += "%s %d     " % [tr(STYLE_NAMES[s]), pts[s]]
	ach_body.add_child(game._label(sp, 15, Color("fff3df")))
	_section(ach_body, tr("Achievements  (%d of %d)") % [game.achievements.size(), Catalog.ACHIEVEMENTS.size()])
	for a in Catalog.ACHIEVEMENTS:
		var done: bool = game.achievements.has(a.id)
		_row(ach_body, ("✓  " if done else "") + tr(a.name), tr(a.desc), tr("Done") if done else "+$%d" % a.money, false, Callable())


func photo_mode() -> void:
	game.ui.close_all()
	_photo = true
	game.hud.visible = false
	_photo_hint.visible = true
	_photo_hint.reset_size()
	_photo_hint.offset_left = -_photo_hint.size.x * 0.5
	_photo_hint.offset_right = _photo_hint.size.x * 0.5
	var tw := Visuals.ui_tween(self)
	_photo_hint.modulate.a = 1.0
	tw.tween_interval(2.5)
	tw.tween_property(_photo_hint, "modulate:a", 0.0, 0.8)


func _input(event: InputEvent) -> void:
	if not _photo:
		return
	var tap: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or \
		(event is InputEventKey and event.pressed) or (event is InputEventScreenTouch and event.pressed and event.double_tap)
	if tap:
		_photo = false
		game.hud.visible = true
		_photo_hint.visible = false
		get_viewport().set_input_as_handled()


func _signature() -> Array:
	return [game.level, game.unlocked.size(), game.upgrades.size(), game.expansions.size(), game.achievements.size(),
		game.special_dish, game.style_points().hash(), game.day]


func _process(delta: float) -> void:
	_refresh_timer -= delta
	if _refresh_timer > 0.0 or not (menu_panel.visible or upgrades_panel.visible or ach_panel.visible):
		return
	_refresh_timer = 0.3
	if _signature() != _sig:
		refresh()
		return
	for e in _buttons:
		if is_instance_valid(e[0]):
			e[0].disabled = not e[1] or game.money < e[2]
