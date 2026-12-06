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
var staff_panel: PanelContainer
var staff_list: VBoxContainer
var ach_body: VBoxContainer
var photo: PhotoStudio
var _refresh_timer := 0.0
var _buttons: Array = []   # [button, other conditions ok, cost]
var _sig := []

const STYLE_NAMES := {"bistro": "Bistro", "japanese": "Japanese", "oldstyle": "Old Style", "italian": "Italian", "french": "French", "sarawak": "Sarawak"}


func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	menu_panel = _scroll_panel(tr("MENU"), 660)
	menu_list = menu_panel.get_meta("list")
	_tabbed(menu_panel, "menu")
	upgrades_panel = _scroll_panel(tr("UPGRADES & EXPANSIONS"), 660)
	upgrades_list = upgrades_panel.get_meta("list")
	_tabbed(upgrades_panel, "upgrades")
	staff_panel = _scroll_panel(tr("STAFF"), 600)
	staff_list = staff_panel.get_meta("list")
	ach_panel = _scroll_panel(tr("ACHIEVEMENTS & REVIEWS"), 640)
	ach_body = ach_panel.get_meta("list")
	photo = PhotoStudio.new()
	add_child(photo)   # (owned by the panels, so a UI rebuild frees it)
	photo.setup(game)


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
	for p in [menu_panel, upgrades_panel, ach_panel, staff_panel]:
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


func toggle_staff() -> void:
	_toggle(staff_panel)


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
	if staff_panel.visible:
		_refresh_staff()


## Upgrade and expansion pictures (rendered by tools/make_upgrade_icons.gd).
func _upgrade_picture(id: String) -> Texture2D:
	if _no_pics:
		return null
	var sea := "res://assets/ui/upgrades/sea_%s.png" % id
	if game.seaside() and ResourceLoader.exists(sea):
		return load(sea)   # the Seaside Cafe's own picture for its beach version
	var p := "res://assets/ui/upgrades/%s.png" % id
	return load(p) if ResourceLoader.exists(p) else null


## Menu pictures: illustrated (assets/ui/dishes, from the menu board art) where there is one,
## else a rendered picture of the dish (tools/make_dish_icons.gd).
func _menu_picture(d: String) -> Texture2D:
	var p := "res://assets/ui/dishes/%s.png" % d
	return load(p) if ResourceLoader.exists(p) else null


# ===================================================== tabbed card panels (Menu, Upgrades)
# Each panel shows one tab at a time as a grid of small cards: what you can buy now first,
# then what unlocks later, with things you already own folded into a compact strip at the end.
# Tapping (or hovering) a card shows its full description in the strip under the grid.

const UP_TABS := [
	["beach", "Beach", ["Beach"]],
	["expand", "Expand", []],
	["dining", "Dining", ["Dining room"]],
	["service", "Service", ["Exterior & Service", "Service & income"]],
	["kitchen", "Kitchen", ["Kitchen", "Kitchen staff"]],
	["prestige", "Prestige", ["Prestige"]],
]
const MENU_TABS := [["on", "On the menu"], ["new", "New dishes"]]

var _tab := {"menu": "on", "upgrades": ""}
var _tab_bar := {}       # panel key -> HBoxContainer of tab buttons
var _info := {}          # panel key -> [name Label, description Label]
var _badges := {}        # "key/tab" -> [badge PanelContainer, badge Label, entries]


## The tab bar and the info strip around a panel's card grid.
func _tabbed(p: PanelContainer, key: String) -> void:
	var vb: VBoxContainer = p.get_child(0)
	var scroll: Control = vb.get_child(1)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	vb.add_child(bar)
	vb.move_child(bar, 1)
	_tab_bar[key] = bar
	var strip := PanelContainer.new()
	var sb: StyleBoxFlat = game._flat(Color(0.2, 0.15, 0.12, 0.9), 12)
	strip.add_theme_stylebox_override("panel", sb)
	strip.custom_minimum_size = Vector2(0, 62)
	vb.add_child(strip)
	var ib := VBoxContainer.new()
	ib.add_theme_constant_override("separation", 0)
	strip.add_child(ib)
	var n: Label = game._label("", 15, Color("ffd34d"))
	var d: Label = game._label(tr("Tap a card to see what it does."), 13, Color(0.86, 0.8, 0.72))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.custom_minimum_size = Vector2(scroll.custom_minimum_size.x - 30, 0)
	ib.add_child(n)
	ib.add_child(d)
	_info[key] = [n, d]


func _show_info(key: String, title: String, desc: String) -> void:
	_info[key][0].text = title
	_info[key][1].text = desc


func _fill_tab_bar(key: String, tabs: Array, all: Dictionary) -> void:
	var bar: HBoxContainer = _tab_bar[key]
	_clear(bar)
	for t in tabs:
		var b: Button = game._button(tr(t[1]) + (t[3] if t.size() > 3 else ""), Vector2(0, 40))
		b.add_theme_font_size_override("font_size", 15)
		if t[0] == _tab[key]:
			var sel: StyleBoxFlat = game._flat(Color("5a3f22"), 12)
			sel.border_color = Color("e0a84a")
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, sel)
			b.add_theme_color_override("font_color", Color("ffd34d"))
		var tab_id: String = t[0]
		b.pressed.connect(func():
			_tab[key] = tab_id
			refresh())
		bar.add_child(b)
		# a green count of what you can buy right now
		var badge := PanelContainer.new()
		var bs: StyleBoxFlat = game._flat(Color("3f9a4a"), 9)
		bs.content_margin_left = 5
		bs.content_margin_right = 5
		bs.content_margin_top = 0
		bs.content_margin_bottom = 0
		badge.add_theme_stylebox_override("panel", bs)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bl: Label = game._label("", 11, Color.WHITE)
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(bl)
		b.add_child(badge)
		badge.anchor_left = 1.0
		badge.anchor_right = 1.0
		badge.anchor_top = 0.0
		badge.anchor_bottom = 0.0
		badge.offset_left = -16
		badge.offset_right = 6
		badge.offset_top = -8
		badge.offset_bottom = 8
		badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_badges["%s/%s" % [key, tab_id]] = [badge, bl, all.get(tab_id, [])]
	_update_badges()


func _update_badges() -> void:
	for k in _badges:
		var bd: Array = _badges[k]
		if not is_instance_valid(bd[0]):
			continue
		var n := 0
		for e in bd[2]:
			if e.state == "buy" and e.enabled and game.money >= e.cost and e.cost > 0:
				n += 1
		bd[1].text = str(n)
		bd[0].visible = n > 0


## An entry: {title, sub, desc, pic, action, enabled, cb, cost, state ("buy"/"locked"/"owned"), order}
func _entry(title: String, sub: String, desc: String, pic: Texture2D, action: String, enabled: bool, cb: Callable, cost: int, state: String, order := 0.0) -> Dictionary:
	return {"title": title, "sub": sub, "desc": desc, "pic": pic, "action": action, "enabled": enabled,
		"cb": cb, "cost": cost, "state": state, "order": order}


## The cards of one tab: buyable first (cheapest first), then locked, then the owned strip.
func _fill_cards(list: VBoxContainer, key: String, entries: Array, columns: int, card_w: float, top: Control = null, owned_head := "") -> void:
	_clear(list)
	if top:
		list.add_child(top)
	var live := entries.filter(func(e): return e.state != "owned")
	var owned := entries.filter(func(e): return e.state == "owned")
	live.sort_custom(func(a, b):
		var ra: int = 0 if a.state == "buy" and a.enabled else 1
		var rb: int = 0 if b.state == "buy" and b.enabled else 1
		if ra != rb:
			return ra < rb
		return a.order < b.order)
	if live.is_empty() and owned.size() > 0:
		list.add_child(game._label(tr("All done here!"), 15, Color("7be07f")))
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	list.add_child(grid)
	for e in live:
		grid.add_child(_card(key, e, card_w))
	if owned.size() > 0:
		_section(list, owned_head if owned_head != "" else tr("Owned (%d)") % owned.size())
		var og := GridContainer.new()
		og.columns = columns
		og.add_theme_constant_override("h_separation", 8)
		og.add_theme_constant_override("v_separation", 6)
		list.add_child(og)
		for e in owned:
			og.add_child(_chip(key, e, card_w))


func _hook_info(c: Control, key: String, e: Dictionary) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var title: String = e.title
	var desc: String = e.desc
	c.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_show_info(key, title, desc))
	c.mouse_entered.connect(_show_info.bind(key, title, desc))


func _card(key: String, e: Dictionary, w: float) -> Control:
	var ready: bool = e.state == "buy" and e.enabled
	var card := PanelContainer.new()
	var bg := Color(0.22, 0.16, 0.12, 0.95) if ready else Color(0.16, 0.13, 0.11, 0.9)
	var sb: StyleBoxFlat = game._flat(bg, 12)
	sb.set_content_margin_all(8)
	if ready and game.money >= e.cost:
		sb.border_color = Color(0.48, 0.88, 0.5, 0.55)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(w, 0)
	_hook_info(card, key, e)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)
	if e.pic:
		var pic := TextureRect.new()
		pic.texture = e.pic
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(0, 62)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not ready and e.state != "on":
			pic.modulate = Color(1, 1, 1, 0.55)
		vb.add_child(pic)
	var lit: bool = ready or e.state == "on"
	var t: Label = game._label(e.title, 14, Color("fff3df") if lit else Color(0.8, 0.74, 0.66))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	t.max_lines_visible = 2
	t.custom_minimum_size = Vector2(w - 16, 0)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t)
	if e.sub != "":
		var s: Label = game._label(e.sub, 12, Color(0.78, 0.72, 0.64))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.autowrap_mode = TextServer.AUTOWRAP_WORD
		s.max_lines_visible = 2
		s.custom_minimum_size = Vector2(w - 16, 0)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(s)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(gap)
	if e.cb.is_null():
		var st: Label = game._label(e.action, 13, Color("7be07f") if e.state == "on" else Color(0.7, 0.64, 0.58))
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		st.custom_minimum_size = Vector2(0, 26)
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(st)
		return card
	var b: Button = game._button(e.action, Vector2(0, 36))
	b.add_theme_font_size_override("font_size", 14)
	if ready:
		b.add_theme_color_override("font_color", Color("ffd34d"))
	b.disabled = not e.enabled or game.money < e.cost
	_buttons.append([b, e.enabled, e.cost])
	var cb: Callable = e.cb
	var title: String = e.title
	var desc: String = e.desc
	b.pressed.connect(func():
		_show_info(key, title, desc)
		cb.call()
		refresh())
	vb.add_child(b)
	return card


## A small strip for something owned: picture, name and its status.
func _chip(key: String, e: Dictionary, w: float) -> Control:
	var chip := PanelContainer.new()
	var sb: StyleBoxFlat = game._flat(Color(0.15, 0.12, 0.1, 0.9), 10)
	sb.set_content_margin_all(4)
	chip.add_theme_stylebox_override("panel", sb)
	chip.custom_minimum_size = Vector2(w, 0)
	_hook_info(chip, key, e)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(hb)
	if e.pic:
		var pic := TextureRect.new()
		pic.texture = e.pic
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(38, 34)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(pic)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	var go: bool = not e.cb.is_null()
	var tw := w - (120.0 if go else 60.0)
	var t: Label = game._label(e.title, 13, Color("fff3df"))
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.custom_minimum_size = Vector2(tw, 0)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t)
	var s: Label = game._label(e.action if e.sub == "" or go else e.sub, 11, Color("7be07f"))
	if go:
		s.text = tr("Open")
	s.clip_text = true
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s.custom_minimum_size = Vector2(tw, 0)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(s)
	if go:
		# (the Second Restaurant's Go)
		var b: Button = game._button(e.action, Vector2(56, 32))
		var cb: Callable = e.cb
		b.pressed.connect(func(): cb.call())
		hb.add_child(b)
	return chip


func _refresh_menu() -> void:
	var pts: Dictionary = game.style_points()
	var all := {"on": [], "new": []}
	var dishes: Array = []
	if game.seaside():
		dishes.append_array(Catalog.SEASIDE_DISHES.keys())
	dishes.append_array(game.BASE_DISHES.keys())
	for d in Catalog.THEMED_DISHES:
		if Catalog.THEMED_DISHES[d].style != "sarawak":
			dishes.append(d)
	for d in Catalog.THEMED_DISHES:
		if Catalog.THEMED_DISHES[d].style == "sarawak":
			dishes.append(d)
	var i := 0
	for d in dishes:
		if not game.dish_available(d):
			continue
		i += 1
		all["on" if d in game.unlocked else "new"].append(_dish_entry(d, pts, i))
	var tabs: Array = MENU_TABS.duplicate(true)
	tabs[0].append_array([[], "  %d" % all.on.size()])
	_fill_tab_bar("menu", tabs, all)
	if _tab.menu == "on":
		_fill_cards(menu_list, "menu", all.on, 4, 152)
	else:
		_fill_cards(menu_list, "menu", all.new, 3, 206)
		if all.new.is_empty():
			menu_list.add_child(game._label(tr("Every dish is on the menu!"), 15, Color("7be07f")))


func _dish_entry(d: String, pts: Dictionary, order: int) -> Dictionary:
	var info: Dictionary = game.DISHES[d]
	var st: String = info.get("style", "")
	var sub := tr("$%d  ·  %.1fs") % [info.price, game.cook_time(d)]
	var desc := tr("sells for $%d, cooks in %.1fs") % [info.price, game.cook_time(d)]
	if st != "":
		desc += tr("   %s style %d/%d") % [tr(STYLE_NAMES[st]), mini(pts[st], int(info.needs)), int(info.needs)]
	var pic: Texture2D = Art.dish_texture(info.icon) if info.has("icon") else _menu_picture(d)
	if d in game.unlocked:
		# recipe mastery: cooked 150 times -> +20% price and a star better
		var status: String
		if game.is_mastered(d):
			status = tr("Mastered")
			desc += "   " + tr("Mastered: +20% price, +1 star")
		else:
			status = tr("Mastery %d/%d") % [int(game.dish_cooked.get(d, 0)), game.MASTERY]
			desc += "   " + status
		if d == game.special_dish:
			status = tr("Special +30%")
			desc += tr("   (today's special, +30%)")
		return _entry(tr(info.name), sub, desc, pic, status, true, Callable(), 0, "on", order)
	var style_ok: bool = st == "" or pts[st] >= int(info.needs)
	if not style_ok:
		sub = tr("%s style %d/%d") % [tr(STYLE_NAMES[st]), mini(pts[st], int(info.needs)), int(info.needs)]
		desc += "   " + tr("Decorate in this style in Build to unlock it.")
		return _entry(tr(info.name), sub, desc, pic, tr("Needs style"), false, game.buy_dish.bind(d), int(info.unlock), "locked", 100000 + order)
	return _entry(tr(info.name), sub, desc, pic, tr("Add  $%d") % info.unlock, true, game.buy_dish.bind(d), int(info.unlock), "buy", info.unlock)


func _refresh_upgrades() -> void:
	var tabs: Array = []
	for t in UP_TABS:
		if t[0] == "beach" and not game.seaside():
			continue
		tabs.append(t)
	if _tab.upgrades == "" or not tabs.any(func(t): return t[0] == _tab.upgrades):
		_tab.upgrades = tabs[0][0]
	var all := {}
	for t in tabs:
		all[t[0]] = _expansion_entries() if t[0] == "expand" else _upgrade_entries(t[2])
	_fill_tab_bar("upgrades", tabs, all)
	var top: Control = null
	if _tab.upgrades == "kitchen":
		var lay: Button = game._button(tr("Kitchen layout: move stoves and stations"), Vector2(0, 40))
		lay.pressed.connect(func(): game.kitchen_panels.show_layout())
		top = lay
	_fill_cards(upgrades_list, "upgrades", all[_tab.upgrades], 3, 206, top)


func _expansion_entries() -> Array:
	var out: Array = []
	for i in Catalog.EXPANSIONS.size():
		var e: Dictionary = game.exp_info(Catalog.EXPANSIONS[i])
		var free: bool = e.get("free", false)
		if e.get("seaside", false) and not game.seaside():
			continue   # (the Pier is the Seaside Cafe's)
		if e.id == "franchise" and game.slot == 1:
			continue   # (this is the second restaurant)
		var pic := _upgrade_picture(e.id)
		if e.id == "franchise" and e.id in game.expansions:
			out.append(_entry(tr(e.name), "", tr(e.desc), pic, tr("Go"), true, func():
				close_all()
				game.ui.restaurants_dialog(), 0, "owned", i))
			continue
		if e.id in game.expansions:
			out.append(_entry(tr(e.name), "", tr(e.desc), pic, tr("Open"), false, Callable(), 0, "owned", i))
			continue
		var ok: bool = game.expansion_available(i)
		var label: String
		if game.level < e.level:
			label = tr("Level %d") % e.level
		elif not ok:
			label = tr("Locked")
		else:
			label = "$%d" % e.cost
		var rent := int(e.cost * 0.01) if free else 200
		var sub: String = "" if e.id == "franchise" else tr("+$%d/day rent") % rent
		if game.level >= e.level and not ok:
			# say what it is waiting for: an upgrade, or the room before it
			if e.has("needs_upgrade"):
				sub = tr("Needs %s") % tr(game.up_info(e.needs_upgrade).name)
			elif i > 0:
				sub = tr("Needs %s") % game.exp_name(Catalog.EXPANSIONS[i - 1].id if e.id != "terrace" else "grand_hall")
		var desc: String = tr(e.desc) + ("" if e.id == "franchise" else tr("   (+$%d/day rent)") % rent)
		out.append(_entry(tr(e.name), sub, desc, pic, label, ok, game.buy_expansion.bind(i), int(e.cost), "buy" if ok else "locked", e.level * 100000 + e.cost))
	return out


func _upgrade_entries(cats: Array) -> Array:
	var out: Array = []
	for id in Catalog.UPGRADES:
		var u: Dictionary = game.up_info(id)
		if not u.cat in cats:
			continue
		if u.get("seaside", false) and not game.seaside():
			continue
		var pic := _upgrade_picture(id)
		if (id in Kitchen.STATIONS or u.has("level_desc")) and id in game.upgrades:
			# cooking stations and some dining upgrades have levels 1-3
			var lv: int = game.station_level(id)
			var lv_name: String = game.dining.rank_name() if id == "restaurant_rank" else tr("Level %d") % lv
			var desc: String
			if id in Kitchen.STATIONS:
				desc = tr(u.desc) + "   " + tr("level 2: 30% faster, level 3: 40% faster and one star better")
			else:
				desc = tr(u.level_desc[lv - 1])
				if lv < game.STATION_MAX:
					desc += "   " + tr("Next: ") + tr(u.level_desc[lv])
			if lv >= game.STATION_MAX:
				out.append(_entry(tr(u.name), "%s  ·  %s" % [lv_name, tr("Max")], desc, pic, tr("Max"), false, Callable(), 0, "owned"))
				continue
			var need: int = game.next_level_needs(id)
			var lab: String = (tr("Level %d") % need) if game.level < need else tr("Level %d  $%d") % [lv + 1, game.next_level_cost(id)]
			var ok: bool = game.level >= need
			out.append(_entry(tr(u.name), lv_name, desc, pic, lab, ok, game.buy_upgrade.bind(id), game.next_level_cost(id), "buy" if ok else "locked", need * 100000 + game.next_level_cost(id)))
			continue
		if id in game.upgrades:
			out.append(_entry(tr(u.name), "", tr(u.desc), pic, tr("Owned"), false, Callable(), 0, "owned"))
			continue
		var label: String = (tr("Level %d") % u.level) if game.level < u.level else "$%d" % u.cost
		var desc2: String = tr(u.desc)
		if game.level >= u.level and not game.upgrade_unlocked(id):
			var why: String = tr("Needs %s") % (game.exp_name(u.needs_exp) if u.has("needs_exp") else tr(game.up_info(u.needs_up).name) if u.has("needs_up") else tr("Grand Restaurant"))
			out.append(_entry(tr(u.name), why, desc2 + "   (" + why + ")", pic, tr("Locked"), false, game.buy_upgrade.bind(id), int(u.cost), "locked", u.level * 100000 + u.cost))
			continue
		var ok2: bool = game.level >= u.level
		out.append(_entry(tr(u.name), "", desc2, pic, label, ok2, game.buy_upgrade.bind(id), int(u.cost), "buy" if ok2 else "locked", u.level * 100000 + u.cost))
	return out


func _refresh_achievements() -> void:
	_clear(ach_body)
	var lvl: Label = game._label(tr("%s   Restaurant level %d   (%d / %d XP)") % [game.shown_name(), game.level, game.xp, game.xp_needed(game.level)], 17, Color("8fc7ff"))
	ach_body.add_child(lvl)
	# this week's challenges
	var ch = game.challenges
	_section(ach_body, tr("Weekly challenges  (%d days left, badges: %d)") % [ch.days_left(), ch.badges])
	for it in ch.list:
		var prog := tr("Done") if it.done else "%d / %d" % [int(it.progress), int(it.target)]
		_row(ach_body, ("✓  " if it.done else "") + ch.text(it), tr("Reward: $%d") % ch.reward(), prog, false, Callable())
	ach_body.add_child(game._label(tr("Finish all three this week for a bonus of $%d.") % (ch.reward() * 2), 13, Color(0.86, 0.8, 0.72)))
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


# ===================================================================== staff
## Every role in one place: who does what, how many you have, and what the restaurant needs now.
func _refresh_staff() -> void:
	_clear(staff_list)
	var dirty: int = game.tables.filter(func(t): return not t.dirty.is_empty()).size()
	var waiting: int = 0
	for p in game.queue:
		waiting += p.size()
	var now: Label = game._label(tr("Right now: %d tables to clear · %d guests waiting · lost today %d") % [dirty, waiting, game.today.lost], 14, Color("fff3df"))
	now.autowrap_mode = TextServer.AUTOWRAP_WORD
	staff_list.add_child(now)
	var tip := _staff_advice(dirty, waiting)
	if tip != "":
		var t: Label = game._label(tip, 14, Color("ffd34d"))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD
		staff_list.add_child(t)
	var defs := {}
	for d in game._shop_defs():
		defs[d.id] = d
	var c: Dictionary = defs.chef
	_row(staff_list, tr("Chefs  %d / %d") % [game.chefs.size(), game.chef_capacity()],
		tr("Cook the orders, one stove each. $20 a day."),
		tr("Max") if c.max else tr("Hire $%d") % c.cost, not c.max, func(): game.buy("chef"), c.cost, _staff_pic("chef"))
	var w: Dictionary = defs.waiter
	_row(staff_list, tr("Waiters  %d / %d") % [game.waiters.size(), game.waiter_homes().size()],
		tr("Take orders and carry plates to the tables. They only clear tables when nobody else can. $15 a day."),
		tr("Max") if w.max else tr("Hire $%d") % w.cost, not w.max, func(): game.buy("waiter"), w.cost, _staff_pic("waiter"))
	var cl_max: bool = game.bussers.size() >= game.cleaner_cap()
	var cl_lock: bool = game.level < 2
	_row(staff_list, tr("Cleaners  %d / %d") % [game.bussers.size(), game.cleaner_cap()],
		tr("Only clear dirty tables, so new guests sit down sooner (and scrub the kitchen when it's quiet). More tables, more cleaners. $%d a day.") % game.CLEANER_WAGE,
		tr("Level %d") % 2 if cl_lock else (tr("Max") if cl_max else tr("Hire $%d") % game.cleaner_cost()), not (cl_max or cl_lock),
		func(): _hire_role("cleaner"), game.cleaner_cost(), _staff_pic("clean"))
	var ca_lock: bool = game.level < 3
	if game.has_cashier():
		_row(staff_list, tr("Cashier  1 / 1"), tr("At the register by the door: bills are paid at once, the queue waits longer and guests tip a little more. $%d a day.") % game.CASHIER_WAGE,
			tr("Hired"), false, Callable(), 0, _staff_pic("cash"))
	else:
		_row(staff_list, tr("Cashier  0 / 1"), tr("At the register by the door: bills are paid at once, the queue waits longer and guests tip a little more. $%d a day.") % game.CASHIER_WAGE,
			tr("Level %d") % 3 if ca_lock else tr("Hire $%d") % game.cashier_cost(), not ca_lock,
			func(): _hire_role("cashier"), game.cashier_cost(), _staff_pic("cash"))
	if not game.runners.is_empty():
		_row(staff_list, tr("Food runners  %d") % game.runners.size(), tr("Carry plates from the pass to the tables (more in Upgrades > Kitchen)."),
			tr("Hired"), false, Callable(), 0, _staff_pic("serve"))


func _staff_advice(dirty: int, waiting: int) -> String:
	if dirty >= 3 and game.bussers.size() < game.cleaner_cap() and game.level >= 2:
		return tr("Tip: dirty tables are piling up. Hire a Cleaner.")
	if waiting > 0 and game.waiters.size() < game.waiter_homes().size() and game.today.lost > game.today.served / 3:
		return tr("Tip: guests are leaving. Hire another Waiter.")
	if game.chefs.size() < game.chef_capacity() and game.today.lost > game.today.served / 3:
		return tr("Tip: orders are slow. Hire another Chef.")
	if game.tables.size() > 4 * (game.waiters.size() + game.bussers.size()) + 4:
		return tr("Tip: lots of tables for your team. More staff means fewer lost guests.")
	return ""


func _staff_pic(name: String) -> Texture2D:
	var path := "res://assets/ui/icons_r2/%s.png" % name
	return load(path) if ResourceLoader.exists(path) else game.ui_icon(name)


func _hire_role(id: String) -> void:
	var cost: int = game.cleaner_cost() if id == "cleaner" else game.cashier_cost()
	if game.money < cost:
		return
	var ok: bool = game.hire_cleaner() if id == "cleaner" else game.hire_cashier()
	if not ok:
		return
	game.money -= cost
	game.sfx("coin")
	game.show_toast(tr("Hired cleaner: %s") % game.bussers.back().display_name() if id == "cleaner"
		else tr("Hired cashier: %s") % game.cashiers.back().display_name())
	game._save_game()
	game._refresh_hud()


func photo_mode() -> void:
	photo.enter()


func _signature() -> Array:
	return [game.level, game.unlocked.size(), game.upgrades.size(), game.expansions.size(), game.achievements.size(),
		game.chefs.size(), game.waiters.size(), game.bussers.size(), game.cashiers.size(), game.tables.size(),
		game.special_dish, game.style_points().hash(), game.day, game.challenges.list.map(func(x): return x.progress)]


## The Upgrades button in the dock shows how many upgrades and rooms you can afford right now.
var _dock_timer := 0.0
var _dock_badge: Label
var _no_pics := false


func _update_dock_badge() -> void:
	var b: Button = game.shop_buttons.get("upgrades")
	if b == null or not is_instance_valid(b):
		return
	if _dock_badge == null or not is_instance_valid(_dock_badge) or _dock_badge.get_parent().get_parent() != b:
		var badge := PanelContainer.new()
		var bs: StyleBoxFlat = game._flat(Color("3f9a4a"), 10)
		bs.content_margin_left = 6
		bs.content_margin_right = 6
		bs.content_margin_top = 0
		bs.content_margin_bottom = 0
		badge.add_theme_stylebox_override("panel", bs)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dock_badge = game._label("", 12, Color.WHITE)
		_dock_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(_dock_badge)
		b.add_child(badge)
		badge.anchor_left = 1.0
		badge.anchor_right = 1.0
		badge.offset_left = -26
		badge.offset_right = -4
		badge.offset_top = 4
		badge.offset_bottom = 22
		badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_no_pics = true
	var entries: Array = _expansion_entries()
	for t in UP_TABS:
		if t[0] != "expand" and (t[0] != "beach" or game.seaside()):
			entries.append_array(_upgrade_entries(t[2]))
	_no_pics = false
	var n := 0
	for e in entries:
		if e.state == "buy" and e.enabled and e.cost > 0 and game.money >= e.cost:
			n += 1
	_dock_badge.text = str(n)
	_dock_badge.get_parent().visible = n > 0


func _process(delta: float) -> void:
	_dock_timer -= delta
	if _dock_timer <= 0.0 and game.get("shop_buttons") != null:
		_dock_timer = 1.0
		_update_dock_badge()
	_refresh_timer -= delta
	if _refresh_timer > 0.0 or not (menu_panel.visible or upgrades_panel.visible or ach_panel.visible or staff_panel.visible):
		return
	_refresh_timer = 0.3
	if _signature() != _sig:
		refresh()
		return
	for e in _buttons:
		if is_instance_valid(e[0]):
			e[0].disabled = not e[1] or game.money < e[2]
	_update_badges()
