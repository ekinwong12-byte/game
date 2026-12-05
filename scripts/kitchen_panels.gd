class_name KitchenPanels
extends Node
## Two kitchen panels:
## - Hire: three candidates to choose from (different specialties, experience and wages)
## - Kitchen layout: tap two things on the kitchen's back wall (stoves, cooking stations) to swap them

var game
var _layout_panel: PanelContainer
var _pick := ""
var _hire_panel: PanelContainer     # the open Hire window (only one at a time)
var _hire_role := ""


func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS


# ------------------------------------------------------------------ hiring
const LEVEL_CHANCE := [0.5, 0.35, 0.15]   # how experienced a candidate is (level 1 / 2 / 3)


func _candidate_level() -> int:
	var r := randf()
	if r < LEVEL_CHANCE[0]:
		return 1
	return 2 if r < LEVEL_CHANCE[0] + LEVEL_CHANCE[1] else 3


func show_candidates(role: String, base_cost: int) -> void:
	# tapping Hire again doesn't stack another window: the same one stays (or the other role's
	# window is swapped for this one)
	if is_instance_valid(_hire_panel) and not _hire_panel.is_queued_for_deletion():
		if _hire_role == role and _hire_panel.visible:
			return
		_hire_panel.queue_free()
	_hire_role = role
	var chef := role == "chef"
	var pool: Array = game.factory.entries("chefs" if chef else "waitstaff")
	var taken: Array = game._staff_ids(game.chefs + game.waiters + game.helpers)
	pool = pool.filter(func(e): return not e.get("id", "") in taken)
	pool.shuffle()
	var p: PanelContainer = game.ui._panel(tr("HIRE A CHEF") if chef else tr("HIRE A SERVER"))
	_hire_panel = p
	var vb: VBoxContainer = p.get_child(0)
	var hint: Label = game._label(tr("Pick one: more experienced staff cook or walk faster but cost more and earn more."), 14, game.UI_MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(560, 0)
	vb.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	for i in mini(3, pool.size()):
		var e: Dictionary = pool[i]
		var lv := _candidate_level()
		var price := int(base_cost * (1.0 + 0.6 * (lv - 1)))
		var wage := int((20.0 if chef else 15.0) * (1.0 + 0.25 * (lv - 1)))
		row.add_child(_candidate_card(p, role, e, lv, price, wage))
	p.visibility_changed.connect(func():
		if not p.visible:
			p.queue_free())
	p.visible = true
	game.ui._center(p)


func _candidate_card(panel: PanelContainer, role: String, e: Dictionary, lv: int, price: int, wage: int) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", game._flat(Color(1, 1, 1, 0.05), 16))
	card.custom_minimum_size = Vector2(185, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)
	var pic := TextureRect.new()
	pic.texture = game.ui.portrait(str(e.get("id", "")))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(0, 96)
	vb.add_child(pic)
	var name_l: Label = game._label(tr(e.get("name", "")), 15, game.UI_TEXT)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.custom_minimum_size = Vector2(165, 0)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_l)
	var stars := "★".repeat(lv) + "☆".repeat(3 - lv)
	var lvl_l: Label = game._label("%s  %s" % [tr("Level %d") % lv, stars], 14, Color("ffc93c"))
	lvl_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(lvl_l)
	var spec := ""
	if role == "chef":
		var k := Kitchen.specialty(e)
		if k != "":
			spec = tr("Specialty: %s") % tr(Kitchen.KINDS[k])
		elif str(e.get("subcategory", "")) == "head_chef":
			spec = tr("Head chef: cooks everything 10% faster")
	else:
		var ws := Staff.waiter_specialty(e)
		if ws != "":
			spec = tr(Staff.SPEC_NAMES[ws])
	var spec_l: Label = game._label(spec if spec != "" else tr("All-rounder"), 13, game.UI_MUTED)
	spec_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	spec_l.custom_minimum_size = Vector2(165, 36)
	spec_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(spec_l)
	var wage_l: Label = game._label(tr("Wage $%d/day") % wage, 13, game.UI_MUTED)
	wage_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(wage_l)
	var b: Button = game._button(tr("Hire  $%d") % price, Vector2(0, 42))
	b.disabled = game.money < price
	b.pressed.connect(func():
		if game.money < price:
			return
		var ok: bool = game.hire_chef(str(e.id)) if role == "chef" else game.hire_waiter(str(e.id))
		if not ok:
			return
		game.money -= price
		var who = game.chefs.back() if role == "chef" else game.waiters.back()
		who.set_progress(Staff.LEVEL_XP[lv - 1])
		game.show_toast((tr("Hired chef: ") if role == "chef" else tr("Hired server: ")) + who.display_name())
		game.sfx("coin")
		game._refresh_hud()
		game._save_game()
		panel.visible = false)
	vb.add_child(b)
	return card


# ------------------------------------------------------------------ kitchen layout
func layout_open() -> bool:
	return _layout_panel != null and is_instance_valid(_layout_panel) and _layout_panel.visible


func show_layout() -> void:
	if _layout_panel and is_instance_valid(_layout_panel):
		_layout_panel.queue_free()
	var p: PanelContainer = game.ui._panel(tr("KITCHEN LAYOUT"))
	_layout_panel = p
	_pick = ""
	_fill_layout()
	p.visibility_changed.connect(func():
		if not p.visible:
			p.queue_free())
	p.visible = true
	game.ui._center(p)


func _fill_layout() -> void:
	var vb: VBoxContainer = _layout_panel.get_child(0)
	while vb.get_child_count() > 1:
		var c := vb.get_child(vb.get_child_count() - 1)
		vb.remove_child(c)
		c.queue_free()
	var hint: Label = game._label(tr("The kitchen's back wall, left to right. Tap two things to swap their places."), 14, game.UI_MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(560, 0)
	vb.add_child(hint)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	vb.add_child(row)
	var n := 0
	for it in game.kitchen_wall_items():
		var title: String
		var icon: Texture2D
		if it.kind == "stove":
			n += 1
			var cooks: Array = game.chefs.filter(func(c): return "s%d" % c.stove_index == it.key)
			title = tr("Stove") + "\n" + (", ".join(cooks.map(func(c): return c.display_name().get_slice(" ", 0))) if not cooks.is_empty() else "-")
			icon = game.ui_icon("cook")
		else:
			title = tr(game.up_info(it.kind).name) + "\n" + tr("Level %d") % game.station_level(it.kind)
			icon = game.panels._upgrade_picture(it.kind)
		var b: Button = game._button(title, Vector2(120, 104))
		b.icon = icon
		if it.kind == "stove":
			game.untint_icon(b, "cook")
		b.expand_icon = false
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 40)
		b.add_theme_font_size_override("font_size", 13)
		if _pick == it.key:
			var sel: StyleBoxFlat = game._flat(Color(0.96, 0.65, 0.17, 0.25), 12)
			sel.border_color = game.UI_ACCENT
			sel.set_border_width_all(2)
			b.add_theme_stylebox_override("normal", sel)
			b.add_theme_stylebox_override("hover", sel)
		var key: String = it.key
		b.pressed.connect(func(): _tap(key))
		row.add_child(b)
	game.ui._center(_layout_panel)


func _tap(key: String) -> void:
	if _pick == "":
		_pick = key
	elif _pick == key:
		_pick = ""
	else:
		game.swap_kitchen(_pick, key)
		_pick = ""
	_fill_layout()
