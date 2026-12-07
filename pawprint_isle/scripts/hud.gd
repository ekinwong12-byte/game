extends CanvasLayer
## All the on-screen UI, built in code: clock, acorns, prompts, toasts, dialogue, catch popups,
## the bag, the market, the journal, the character creator / wardrobe and the help card.

const INK := Color(0.37, 0.25, 0.2)
const SOFT_INK := Color(0.62, 0.47, 0.38)
const CREAM := Color(1.0, 0.985, 0.95)
const PEACH := Color(1.0, 0.8, 0.64)
const CORAL := Color(1.0, 0.56, 0.5)
const MINT := Color(0.55, 0.85, 0.7)

var root: Control
var theme: Theme
var clock_label: Label
var sky_icon: ItemIcon
var date_label: Label
var coin_label: Label
var prompt_panel: PanelContainer
var prompt_label: Label
var toast_box: VBoxContainer

# Dialogue
var dlg: PanelContainer
var dlg_name: Label
var dlg_name_panel: PanelContainer
var dlg_text: Label
var dlg_options: VBoxContainer
var dlg_lines: Array = []
var dlg_opts: Array = []
var dlg_cb: Callable
var dlg_sel := 0
var _dlg_opened_at := 0
var _voice := 1.0
var _blip_chars := 0

# Catch popup
var catch_panel: PanelContainer
var catch_icon: ItemIcon
var catch_title: Label
var catch_quip: Label
var _catch_at := 0

# Windows
var bag_win: PanelContainer
var bag_grid: GridContainer
var bag_info: Label
var bag_actions: HBoxContainer
var bag_title: Label
var bag_mode := "bag"
var bag_cb: Callable
var bag_sel := -1

var shop_win: PanelContainer
var shop_list: VBoxContainer

var journal_win: PanelContainer
var journal_box: VBoxContainer

var help_win: PanelContainer
var music_btn: Button
var sfx_btn: Button

var creator_win: PanelContainer
var creator_first := false
var creator_name: LineEdit
var creator_rows: VBoxContainer
var creator_preview_root: Node3D
var creator_model: Node3D
var creator_name_row: Control
var creator_title: Label

# Mobile
var touch_mode := false
var touch: TouchControls
var hint_label: Label
var fade_rect: ColorRect


func _ready() -> void:
	layer = 10
	_make_theme()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	add_child(root)
	_build_status()
	_build_dialogue()
	_build_catch()
	_build_bag()
	_build_shop()
	_build_journal()
	_build_help()
	_build_creator()
	_build_touch()
	Game.coins_changed.connect(_refresh_coins)
	Game.inventory_changed.connect(_on_inventory_changed)
	Game.toast.connect(show_toast)
	_refresh_coins()


func is_blocking() -> bool:
	if fade_rect == null:
		return false
	return dlg.visible or catch_panel.visible or bag_win.visible or shop_win.visible \
		or journal_win.visible or help_win.visible or creator_win.visible or fade_rect.visible


# ---------------------------------------------------------------------------------------------
# Theme helpers
# ---------------------------------------------------------------------------------------------

func _box(bg: Color, border: Color, radius := 22, pad := 14, border_w := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	sb.content_margin_left = pad + 4
	sb.content_margin_right = pad + 4
	sb.shadow_color = Color(0.35, 0.2, 0.12, 0.16)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	return sb


func _make_theme() -> void:
	theme = Theme.new()
	# Nunito (SIL Open Font License): soft and round, easy to read on small screens.
	var path := "res://assets/fonts/Nunito.ttf"
	if ResourceLoader.exists(path):
		var fv := FontVariation.new()
		fv.base_font = load(path)
		var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
		fv.variation_opentype = {tag: 760}
		theme.default_font = fv
	theme.default_font_size = 19
	theme.set_stylebox("panel", "PanelContainer", _box(CREAM, Color(0, 0, 0, 0), 28, 18))
	theme.set_color("font_color", "Label", INK)
	# Pill buttons with a little "pressable" lip underneath.
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var bg := PEACH
		match st:
			"hover":
				bg = Color(1.0, 0.86, 0.72)
			"pressed":
				bg = Color(0.98, 0.7, 0.55)
			"disabled":
				bg = Color(0.93, 0.9, 0.86)
		var sb := _box(bg, Color(0, 0, 0, 0), 40, 10)
		sb.content_margin_left = 20
		sb.content_margin_right = 20
		sb.shadow_size = 0
		sb.border_width_bottom = 0 if st == "pressed" else 4
		sb.border_color = bg.darkened(0.14)
		if st == "focus":
			sb.draw_center = false
			sb.border_width_bottom = 0
		theme.set_stylebox(st, "Button", sb)
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", INK)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color(0.6, 0.55, 0.5))
	var le := _box(Color(1.0, 0.95, 0.9), Color(0, 0, 0, 0), 20, 10)
	le.shadow_size = 0
	theme.set_stylebox("normal", "LineEdit", le)
	var lef := _box(Color.WHITE, CORAL, 20, 10, 3)
	lef.shadow_size = 0
	theme.set_stylebox("focus", "LineEdit", lef)
	theme.set_color("font_color", "LineEdit", INK)
	theme.set_color("font_color", "TooltipLabel", INK)
	theme.set_stylebox("panel", "TooltipPanel", _box(CREAM, Color(0, 0, 0, 0), 14, 8))
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(1.0, 0.75, 0.6)
	grab.set_corner_radius_all(6)
	grab.content_margin_left = 6
	grab.content_margin_right = 6
	theme.set_stylebox("grabber", "VScrollBar", grab)
	theme.set_stylebox("grabber_highlight", "VScrollBar", grab)
	theme.set_stylebox("grabber_pressed", "VScrollBar", grab)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.95, 0.9, 0.85)
	track.set_corner_radius_all(6)
	track.content_margin_left = 6
	track.content_margin_right = 6
	theme.set_stylebox("scroll", "VScrollBar", track)


func _label(text: String, size := 19, col := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _button(text: String, cb: Callable, size := 19) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(Sound.play.bind("click", -6.0))
	b.pressed.connect(cb)
	return b


func _window(title: String, min_size: Vector2) -> Array:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_size
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.visible = false
	root.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var t := _label(title, 30, CORAL.darkened(0.15))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	return [p, v, t]


func _center(p: Control) -> void:
	# Re-centre after the content changed size.
	p.reset_size()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)


# ---------------------------------------------------------------------------------------------
# Status: clock, acorns, prompt, toasts
# ---------------------------------------------------------------------------------------------

func _build_status() -> void:
	var clock := PanelContainer.new()
	clock.add_theme_stylebox_override("panel", _box(Color(CREAM, 0.94), Color(0, 0, 0, 0), 30, 10))
	clock.position = Vector2(18, 16)
	root.add_child(clock)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 10)
	clock.add_child(crow)
	sky_icon = ItemIcon.new()
	sky_icon.item_id = "sun"
	sky_icon.custom_minimum_size = Vector2(42, 42)
	crow.add_child(sky_icon)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", -6)
	crow.add_child(cv)
	clock_label = _label("12:00", 28)
	date_label = _label("Monday", 15, SOFT_INK)
	cv.add_child(clock_label)
	cv.add_child(date_label)

	var coins := PanelContainer.new()
	coins.add_theme_stylebox_override("panel", _box(Color(CREAM, 0.94), Color(0, 0, 0, 0), 30, 10))
	coins.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	coins.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	coins.offset_left = -220
	coins.offset_right = -16
	coins.offset_top = 16
	coins.offset_bottom = 16
	root.add_child(coins)
	var ch := HBoxContainer.new()
	coins.add_child(ch)
	var acorn := ItemIcon.new()
	acorn.item_id = "acorn"
	acorn.custom_minimum_size = Vector2(34, 34)
	ch.add_child(acorn)
	coin_label = _label("0", 26)
	coin_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ch.add_child(coin_label)

	var hint := _label("I  Bag     J  Journal     H  Help", 16, Color(1, 1, 1, 0.92))
	hint_label = hint
	hint.add_theme_color_override("font_outline_color", Color(0.3, 0.2, 0.15, 0.8))
	hint.add_theme_constant_override("outline_size", 6)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_top = -40
	hint.offset_bottom = -12
	hint.offset_left = 18
	hint.offset_right = 400
	root.add_child(hint)

	prompt_panel = PanelContainer.new()
	prompt_panel.add_theme_stylebox_override("panel", _box(Color(CREAM, 0.96), CORAL, 30, 12, 3))
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	prompt_panel.gui_input.connect(_on_prompt_click)
	prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt_panel.offset_top = -40
	prompt_panel.offset_bottom = -40
	root.add_child(prompt_panel)
	prompt_label = _label("", 21)
	prompt_panel.add_child(prompt_label)
	prompt_panel.visible = false

	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_box.offset_top = 20
	toast_box.offset_bottom = 20
	toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)


func _on_prompt_click(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_do_action()


## The paw button / tapping the prompt: interact in the world.
func _do_action() -> void:
	if dlg.visible:
		_advance_dialogue()
	elif not is_blocking() and Game.player != null:
		Game.player.try_interact()


func _process(_delta: float) -> void:
	var d: Dictionary = Game.local_dict()
	var h := int(d["hour"])
	sky_icon.item_id = "sun" if h >= 6 and h < 19 else "moon"
	var show_touch := touch_mode and not is_blocking()
	if touch.visible and not show_touch:
		touch.release_all()
	touch.visible = show_touch
	hint_label.visible = not touch_mode
	var ampm := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	clock_label.text = "%d:%02d %s" % [h12, int(d["minute"]), ampm]
	var days := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	date_label.text = "%s, %s %d" % [days[int(d["weekday"])], months[int(d["month"]) - 1], int(d["day"])]
	var text := ""
	if Game.player != null and not is_blocking():
		text = Game.player.prompt_text()
	prompt_panel.visible = text != ""
	if text != "":
		var key := "" if touch_mode else "E   "
		prompt_label.text = (key if not text.begins_with("!!") and not text.begins_with("Wait") else "") + text
	if dlg.visible:
		_tick_dialogue()


func _refresh_coins() -> void:
	coin_label.text = _fmt(Game.coins)


func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return out


func show_toast(text: String) -> void:
	var p := PanelContainer.new()
	var tsb := _box(Color(CREAM, 0.97), MINT, 30, 10, 0)
	tsb.border_width_left = 8
	p.add_theme_stylebox_override("panel", tsb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label(text, 19)
	p.add_child(l)
	toast_box.add_child(p)
	Sound.play("chime", -12.0)
	while toast_box.get_child_count() > 4:
		toast_box.get_child(0).free()
	var tw := p.create_tween()
	p.modulate.a = 0.0
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


# ---------------------------------------------------------------------------------------------
# Dialogue
# ---------------------------------------------------------------------------------------------

func _build_dialogue() -> void:
	dlg = PanelContainer.new()
	dlg.add_theme_stylebox_override("panel", _box(CREAM, Color(0, 0, 0, 0), 36, 22))
	dlg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dlg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dlg.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dlg.custom_minimum_size = Vector2(760, 150)
	dlg.offset_top = -24
	dlg.offset_bottom = -24
	dlg.visible = false
	root.add_child(dlg)
	var v := VBoxContainer.new()
	dlg.add_child(v)
	dlg_name_panel = PanelContainer.new()
	dlg_name_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(dlg_name_panel)
	dlg_name = _label("", 20, Color.WHITE)
	dlg_name_panel.add_child(dlg_name)
	dlg_text = _label("", 23)
	dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_text.custom_minimum_size = Vector2(700, 60)
	v.add_child(dlg_text)
	dlg_options = VBoxContainer.new()
	dlg_options.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(dlg_options)
	dlg.gui_input.connect(_on_dlg_click)


func _on_dlg_click(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_advance_dialogue()


## Shows lines one by one; then options (if any). cb(index) is called at the end (-1 with no options).
func show_dialogue(speaker: String, color: Color, lines: Array, options: Array, cb: Callable) -> void:
	dlg_lines = lines.duplicate()
	dlg_opts = options
	dlg_cb = cb
	dlg_sel = 0
	dlg_name_panel.visible = speaker != ""
	dlg_name.text = speaker
	var tag := _box(color.darkened(0.12), Color(0, 0, 0, 0), 30, 6)
	tag.shadow_size = 0
	dlg_name_panel.add_theme_stylebox_override("panel", tag)
	dlg.visible = true
	_dlg_opened_at = Time.get_ticks_msec()
	_voice = 0.9 + float(abs(hash(speaker)) % 60) / 100.0 if speaker != "" else 1.0
	_next_line()


func _next_line() -> void:
	for c in dlg_options.get_children():
		c.queue_free()
	dlg_text.text = str(dlg_lines.pop_front())
	dlg_text.visible_ratio = 0.0
	_blip_chars = 0


func _tick_dialogue() -> void:
	if dlg_text.visible_ratio < 1.0:
		var n := maxi(1, dlg_text.text.length())
		dlg_text.visible_ratio = minf(1.0, dlg_text.visible_ratio + get_process_delta_time() * 40.0 / n)
		var shown := int(dlg_text.visible_ratio * n)
		if shown - _blip_chars >= 3:
			_blip_chars = shown
			Sound.blip(_voice * randf_range(0.95, 1.1))
		if dlg_text.visible_ratio >= 1.0:
			_show_options_if_last()


func _show_options_if_last() -> void:
	if not dlg_lines.is_empty() or dlg_opts.is_empty() or dlg_options.get_child_count() > 0:
		return
	for i in range(dlg_opts.size()):
		var b := _button(str(dlg_opts[i]), _choose.bind(i), 20)
		b.custom_minimum_size = Vector2(240, 54 if touch_mode else 0)
		dlg_options.add_child(b)
	_highlight_option()


func _highlight_option() -> void:
	var kids := dlg_options.get_children()
	for i in range(kids.size()):
		var b := kids[i] as Button
		b.text = ("> " if i == dlg_sel else "   ") + str(dlg_opts[i])


func _advance_dialogue() -> void:
	if Time.get_ticks_msec() - _dlg_opened_at < 150:
		return
	if dlg_text.visible_ratio < 1.0:
		dlg_text.visible_ratio = 1.0
		_show_options_if_last()
		return
	if not dlg_lines.is_empty():
		_next_line()
		return
	if not dlg_opts.is_empty():
		_choose(dlg_sel)
		return
	dlg.visible = false
	if dlg_cb.is_valid():
		dlg_cb.call(-1)


func _choose(i: int) -> void:
	if dlg_options.get_child_count() == 0:
		return
	dlg.visible = false
	for c in dlg_options.get_children():
		c.queue_free()
	if dlg_cb.is_valid():
		dlg_cb.call(i)


# ---------------------------------------------------------------------------------------------
# Catch popup ("You caught a Ladybug!")
# ---------------------------------------------------------------------------------------------

func _build_catch() -> void:
	catch_panel = PanelContainer.new()
	catch_panel.add_theme_stylebox_override("panel", _box(CREAM, Color(1.0, 0.8, 0.45), 40, 26, 4))
	catch_panel.custom_minimum_size = Vector2(460, 0)
	catch_panel.visible = false
	root.add_child(catch_panel)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	catch_panel.add_child(v)
	catch_icon = ItemIcon.new()
	catch_icon.custom_minimum_size = Vector2(110, 110)
	catch_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(catch_icon)
	catch_title = _label("", 27)
	catch_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(catch_title)
	catch_quip = _label("", 19, Color(0.6, 0.45, 0.35))
	catch_quip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	catch_quip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(catch_quip)
	var hint := _label("Tap or press E", 15, SOFT_INK)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	catch_panel.gui_input.connect(_on_catch_click)


func _on_catch_click(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_close_catch()


func show_catch(id: String, title := "") -> void:
	catch_icon.item_id = id
	var it := Data.item(id)
	if title == "":
		var verb := "caught" if str(it["kind"]) in ["bug", "fish"] else "got"
		title = "You %s a %s!" % [verb, it["name"]]
	catch_title.text = title
	var first: bool = int(Game.journal.get(id, 0)) <= 1 and str(it["kind"]) in ["bug", "fish"]
	catch_quip.text = str(it.get("quip", "")) + ("\n(New in your journal!)" if first else "")
	catch_panel.visible = true
	Sound.play("fanfare" if str(it["kind"]) in ["bug", "fish"] else "catch", -2.0, 1.0, 0.0)
	_center(catch_panel)
	catch_panel.pivot_offset = catch_panel.size * 0.5
	catch_panel.scale = Vector2(0.6, 0.6)
	var tw := catch_panel.create_tween()
	tw.tween_property(catch_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_catch_at = Time.get_ticks_msec()


func _close_catch() -> void:
	if Time.get_ticks_msec() - _catch_at < 350:
		return
	catch_panel.visible = false


# ---------------------------------------------------------------------------------------------
# Bag (also used to sell and to pick a gift)
# ---------------------------------------------------------------------------------------------

func _build_bag() -> void:
	var w := _window("Your Pockets", Vector2(520, 0))
	bag_win = w[0]
	bag_title = w[2]
	var v: VBoxContainer = w[1]
	bag_grid = GridContainer.new()
	bag_grid.columns = 5
	bag_grid.add_theme_constant_override("h_separation", 8)
	bag_grid.add_theme_constant_override("v_separation", 8)
	bag_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(bag_grid)
	bag_info = _label("", 18)
	bag_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bag_info.custom_minimum_size = Vector2(480, 50)
	bag_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(bag_info)
	bag_actions = HBoxContainer.new()
	bag_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	bag_actions.add_theme_constant_override("separation", 10)
	v.add_child(bag_actions)


## mode: "bag" (place / plant / drop), "sell" (at the market), "gift" (cb(item_id) or cb("") on close).
func open_bag(mode := "bag", cb := Callable()) -> void:
	bag_mode = mode
	bag_cb = cb
	bag_sel = -1
	bag_title.text = {"bag": "Your Pockets", "sell": "Sell to Hazel", "gift": "Choose a Gift"}[mode]
	shop_win.visible = false
	bag_win.visible = true
	Sound.play("open", -6.0)
	_refresh_bag()


func _on_inventory_changed() -> void:
	if bag_win.visible:
		_refresh_bag()


func _refresh_bag() -> void:
	for c in bag_grid.get_children():
		c.queue_free()
	if bag_sel >= Game.bag.size():
		bag_sel = -1
	for i in range(Game.BAG_SLOTS):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(84, 84)
		var cell := _box(Color(1.0, 0.93, 0.85), Color(0, 0, 0, 0), 22, 6)
		cell.shadow_size = 0
		if i == bag_sel:
			cell = _box(Color(1.0, 0.85, 0.75), CORAL, 22, 6, 4)
			cell.shadow_size = 0
		for st in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(st, cell)
		bag_grid.add_child(b)
		if i < Game.bag.size():
			var s: Dictionary = Game.bag[i]
			var ic := ItemIcon.new()
			ic.item_id = str(s["id"])
			ic.set_anchors_preset(Control.PRESET_FULL_RECT)
			ic.offset_left = 10
			ic.offset_top = 8
			ic.offset_right = -10
			ic.offset_bottom = -12
			b.add_child(ic)
			if int(s["n"]) > 1:
				var n := _label("x%d" % int(s["n"]), 15)
				n.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
				n.offset_left = -36
				n.offset_top = -24
				n.offset_right = -6
				n.offset_bottom = -2
				n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				b.add_child(n)
			b.tooltip_text = Data.item_name(str(s["id"]))
			b.pressed.connect(_select_slot.bind(i))
		else:
			b.disabled = true
	_refresh_bag_actions()
	_center(bag_win)


func _select_slot(i: int) -> void:
	Sound.play("click", -6.0)
	bag_sel = i
	_refresh_bag()


func _refresh_bag_actions() -> void:
	for c in bag_actions.get_children():
		c.queue_free()
	var id := ""
	if bag_sel >= 0 and bag_sel < Game.bag.size():
		id = str(Game.bag[bag_sel]["id"])
	if id == "":
		bag_info.text = {"bag": "Tap an item to see what you can do with it.",
			"sell": "Tap an item to sell it. Hazel pays fair prices!",
			"gift": "Which item would you like to give?"}[bag_mode]
	else:
		var it := Data.item(id)
		bag_info.text = "%s  -  sells for %s acorns" % [it["name"], _fmt(int(it["price"]))]
	match bag_mode:
		"bag":
			if id != "":
				var kind := str(Data.item(id)["kind"])
				if kind == "decor":
					bag_actions.add_child(_button("Place it here", _bag_do.bind("place", id)))
				elif kind in ["fruit", "seed", "flower"]:
					bag_actions.add_child(_button("Plant it here", _bag_do.bind("plant", id)))
				bag_actions.add_child(_button("Drop", _bag_do.bind("drop", id)))
		"sell":
			if id != "":
				bag_actions.add_child(_button("Sell 1", func(): _sell(id, 1)))
				if Game.count(id) > 1:
					bag_actions.add_child(_button("Sell all %d" % Game.count(id), func(): _sell(id, Game.count(id))))
			bag_actions.add_child(_button("Sell all critters & finds", _sell_finds))
		"gift":
			if id != "":
				bag_actions.add_child(_button("Give the " + Data.item_name(id), _give.bind(id)))
	bag_actions.add_child(_button("Close", close_bag))


func _bag_do(what: String, id: String) -> void:
	bag_win.visible = false
	if Game.world != null:
		Game.world.use_from_bag(what, id)


func _sell(id: String, n: int) -> void:
	var earned: int = Game.sell(id, n)
	if earned > 0:
		show_toast("Sold for %s acorns!" % _fmt(earned))


func _sell_finds() -> void:
	var total := 0
	for s in Game.bag.duplicate():
		var id := str(s["id"])
		if str(Data.item(id)["kind"]) in ["bug", "fish", "shell", "fruit", "material"]:
			total += Game.sell(id, int(s["n"]))
	show_toast("Sold everything for %s acorns!" % _fmt(total) if total > 0 else "Nothing to sell right now.")


func _give(id: String) -> void:
	bag_win.visible = false
	var cb := bag_cb
	bag_cb = Callable()
	if cb.is_valid():
		cb.call(id)


func close_bag() -> void:
	bag_win.visible = false
	if bag_mode == "gift" and bag_cb.is_valid():
		var cb := bag_cb
		bag_cb = Callable()
		cb.call("")


# ---------------------------------------------------------------------------------------------
# Acorn Market
# ---------------------------------------------------------------------------------------------

func _build_shop() -> void:
	var w := _window("Acorn Market", Vector2(560, 0))
	shop_win = w[0]
	var v: VBoxContainer = w[1]
	var hi := _label("Hazel: \"Welcome, welcome! Have a look around, dear.\"", 17, Color(0.6, 0.45, 0.35))
	hi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hi)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(540, 380)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	shop_list = VBoxContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(shop_list)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	row.add_child(_button("Sell items", func(): open_bag("sell")))
	row.add_child(_button("Close", func(): shop_win.visible = false))


func open_shop() -> void:
	for c in shop_list.get_children():
		c.queue_free()
	for id in Data.SHOP_STOCK:
		var it := Data.item(id)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 10)
		var ic := ItemIcon.new()
		ic.item_id = id
		ic.custom_minimum_size = Vector2(44, 44)
		r.add_child(ic)
		var nm := _label(str(it["name"]), 19)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.tooltip_text = str(it.get("quip", ""))
		nm.mouse_filter = Control.MOUSE_FILTER_PASS
		r.add_child(nm)
		r.add_child(_label(_fmt(int(it.get("buy", 0))), 19, Color(0.55, 0.38, 0.2)))
		var b := _button("Buy", _buy.bind(id))
		b.disabled = Game.coins < int(it.get("buy", 0))
		r.add_child(b)
		shop_list.add_child(r)
	if not shop_win.visible:
		Sound.play("open", -6.0)
	shop_win.visible = true
	_center(shop_win)


func _buy(id: String) -> void:
	var cost := int(Data.item(id).get("buy", 0))
	if Game.coins < cost:
		show_toast("Not enough acorns...")
		return
	if not Game.add_item(id):
		return
	Game.add_coins(-cost)
	show_toast("Bought a %s! Find it in your pockets." % Data.item_name(id))
	open_shop()


# ---------------------------------------------------------------------------------------------
# Journal
# ---------------------------------------------------------------------------------------------

func _build_journal() -> void:
	var w := _window("Island Journal", Vector2(640, 0))
	journal_win = w[0]
	var v: VBoxContainer = w[1]
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(620, 440)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	journal_box = VBoxContainer.new()
	journal_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(journal_box)
	var close := _button("Close", func(): journal_win.visible = false)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(close)


func open_journal() -> void:
	for c in journal_box.get_children():
		c.queue_free()
	var sections := [["Bugs", ["bug"]], ["Fish", ["fish"]], ["Beach & Nature Finds", ["shell", "fruit", "flower", "material"]]]
	for sec in sections:
		var ids := []
		for k in sec[1]:
			ids.append_array(Data.ids_of_kind(k))
		var found := 0
		for id in ids:
			if Game.journal.has(id):
				found += 1
		journal_box.add_child(_label("%s   %d / %d" % [sec[0], found, ids.size()], 22))
		var g := GridContainer.new()
		g.columns = 8
		journal_box.add_child(g)
		for id in ids:
			var cell := PanelContainer.new()
			var jc := _box(Color(1.0, 0.93, 0.85), Color(0, 0, 0, 0), 18, 4)
			jc.shadow_size = 0
			cell.add_theme_stylebox_override("panel", jc)
			var ic := ItemIcon.new()
			ic.item_id = id
			ic.custom_minimum_size = Vector2(60, 60)
			ic.unknown = not Game.journal.has(id)
			cell.add_child(ic)
			var it := Data.item(id)
			if Game.journal.has(id):
				var tip := "%s\nSells for %s" % [it["name"], _fmt(int(it["price"]))]
				if it.has("hours"):
					tip += "\nActive %d:00 - %d:00" % [int(it["hours"][0]), int(it["hours"][1])]
				if it.has("where"):
					tip += "\nFound in the %s" % it["where"]
				cell.tooltip_text = tip
			else:
				cell.tooltip_text = "Not found yet!"
			g.add_child(cell)
	journal_win.visible = true
	Sound.play("open", -6.0)
	_center(journal_win)


# ---------------------------------------------------------------------------------------------
# Help
# ---------------------------------------------------------------------------------------------

func _build_help() -> void:
	var w := _window("How to Play", Vector2(560, 0))
	help_win = w[0]
	var v: VBoxContainer = w[1]
	var t := _label("""On a phone: drag on the left to walk (push far to run),
tap the big paw to interact, and use the round buttons.

Move: WASD / arrow keys / left stick
Run: hold Shift  (running scares bugs!)
Interact: E or Space - shake trees, talk, pick things up
Fishing: face the water and press E, wait for the real bite, then E!
Bugs: walk up slowly and press E to swing your net
Pockets: I or Tab - plant fruit, place furniture, drop things
Journal: J - every bug, fish and find you've collected
Zoom: mouse wheel or + / -     F3: touch controls on/off

The island runs on your real clock: some bugs and fish only
come out at night! Fruit grows back after a few hours.
Sell your finds to Hazel at the Acorn Market, buy decor,
and make friends with your neighbours. Change your look
at the Wardrobe next to your house.""", 18)
	v.add_child(t)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	music_btn = _button("Music: On", _toggle_music)
	sfx_btn = _button("Sounds: On", _toggle_sfx)
	row.add_child(music_btn)
	row.add_child(sfx_btn)
	var close := _button("Got it!", func(): help_win.visible = false)
	row.add_child(close)


func _refresh_sound_buttons() -> void:
	music_btn.text = "Music: " + ("On" if Game.music_on else "Off")
	sfx_btn.text = "Sounds: " + ("On" if Game.sfx_on else "Off")


func _toggle_music() -> void:
	Game.music_on = not Game.music_on
	_refresh_sound_buttons()
	Game.save_game()


func _toggle_sfx() -> void:
	Game.sfx_on = not Game.sfx_on
	_refresh_sound_buttons()
	Game.save_game()


func open_help() -> void:
	_refresh_sound_buttons()
	Sound.play("open", -6.0)
	help_win.visible = true
	_center(help_win)


# ---------------------------------------------------------------------------------------------
# Character creator (first start) / wardrobe (any time)
# ---------------------------------------------------------------------------------------------

const SKINS := ["ffe7d1", "ffdcbd", "f1c29a", "d9a074", "a86e4a", "7a4a30"]
const HAIR_COLORS := ["2b211e", "6b4430", "b5763f", "f2cc72", "f2f0ea", "ff9ab8", "7bb6ff", "9b6ad6", "e0504a", "5fbf7a"]
const EYE_COLORS := ["211a1e", "5a3a28", "3a6fd0", "3e9a5a", "8a4fc4", "c24f6a"]
const CLOTH_COLORS := ["ffd166", "f2726b", "ff9ab8", "8ecbff", "6680c7", "7fd18b", "b896f0", "f5f0e6", "5b4636", "333a4a"]


func _build_creator() -> void:
	creator_win = PanelContainer.new()
	creator_win.set_anchors_preset(Control.PRESET_CENTER)
	creator_win.visible = false
	root.add_child(creator_win)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	creator_win.add_child(outer)
	creator_title = _label("Make Your Islander", 30)
	creator_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(creator_title)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	outer.add_child(h)

	# 3D preview of your character, slowly turning.
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(260, 360)
	svc.stretch = true
	h.add_child(svc)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_2X
	svc.add_child(sv)
	creator_preview_root = Node3D.new()
	sv.add_child(creator_preview_root)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.85, 2.6)
	cam.fov = 35
	creator_preview_root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 0.95, 2.6), Vector3(0, 0.7, 0))
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.6, 0.5, 0)
	creator_preview_root.add_child(light)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(1.0, 0.93, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.82, 0.8)
	env.ambient_light_energy = 0.7
	we.environment = env
	creator_preview_root.add_child(we)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	h.add_child(right)
	var nr := HBoxContainer.new()
	creator_name_row = nr
	right.add_child(nr)
	nr.add_child(_label("Name", 19))
	creator_name = LineEdit.new()
	creator_name.max_length = 12
	creator_name.placeholder_text = "Your name"
	creator_name.custom_minimum_size = Vector2(240, 0)
	nr.add_child(creator_name)
	creator_rows = VBoxContainer.new()
	creator_rows.add_theme_constant_override("separation", 4)
	right.add_child(creator_rows)

	var done := _button("Looks great!", _creator_done, 22)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	outer.add_child(done)


## first: the very first start (asks for your name too).
func open_creator(first: bool) -> void:
	creator_first = first
	creator_name_row.visible = first
	creator_title.text = "Make Your Islander" if first else "Wardrobe"
	creator_name.text = Game.player_name
	_rebuild_creator_rows()
	_refresh_preview()
	creator_win.visible = true
	_center(creator_win)
	if first:
		creator_name.grab_focus()


func _rebuild_creator_rows() -> void:
	for c in creator_rows.get_children():
		c.queue_free()
	_cycle_row("Hair style", "hair_style", Models.HAIR_STYLES)
	_swatch_row("Hair colour", "hair", HAIR_COLORS)
	_swatch_row("Skin", "skin", SKINS)
	_swatch_row("Eyes", "eyes", EYE_COLORS)
	_swatch_row("Shirt", "shirt", CLOTH_COLORS)
	_swatch_row("Pants", "pants", CLOTH_COLORS)
	_cycle_row("Hat", "hat", Models.HATS)
	_swatch_row("Hat colour", "hat_color", CLOTH_COLORS)


func _cycle_row(title: String, key: String, options: Array) -> void:
	var r := HBoxContainer.new()
	var tl := _label(title, 17)
	tl.custom_minimum_size = Vector2(110, 0)
	r.add_child(tl)
	var val := _label(str(Game.look[key]), 19)
	val.custom_minimum_size = Vector2(150, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_child(_button("<", func(): _cycle(key, options, -1, val)))
	r.add_child(val)
	r.add_child(_button(">", func(): _cycle(key, options, 1, val)))
	creator_rows.add_child(r)


func _cycle(key: String, options: Array, step: int, val: Label) -> void:
	var i := options.find(str(Game.look[key]))
	i = posmod(i + step, options.size())
	Game.look[key] = options[i]
	val.text = str(options[i])
	_refresh_preview()


func _swatch_row(title: String, key: String, colors: Array) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 4)
	var l := _label(title, 17)
	l.custom_minimum_size = Vector2(110, 0)
	r.add_child(l)
	for hex in colors:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(28, 28)
		var selected := str(Game.look[key]).to_lower() == str(hex)
		var sb := _box(Color.html(hex), Color(0.95, 0.45, 0.4) if selected else Color(0.75, 0.62, 0.5), 14, 0, 4 if selected else 2)
		sb.shadow_size = 0
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(_pick_swatch.bind(key, hex))
		r.add_child(b)
	creator_rows.add_child(r)


func _pick_swatch(key: String, hex: String) -> void:
	Game.look[key] = hex
	_rebuild_creator_rows()
	_refresh_preview()


func _refresh_preview() -> void:
	var rot := 0.4
	if creator_model != null:
		rot = creator_model.rotation.y
		creator_model.queue_free()
	creator_model = Models.build_critter(Game.look_spec())
	creator_model.rotation.y = rot
	creator_preview_root.add_child(creator_model)


func _creator_done() -> void:
	if creator_first:
		var n := creator_name.text.strip_edges()
		if n == "":
			show_toast("Please type your name first!")
			return
		Game.player_name = n
	creator_win.visible = false
	creator_name.release_focus()
	if Game.player != null:
		Game.player.rebuild_model()
		Game.player.celebrate()
	Game.save_game()
	if creator_first and Game.world != null:
		Game.world.start_intro()


# ---------------------------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not touch_mode:
		set_touch_mode(true)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		set_touch_mode(not touch_mode)
		get_viewport().set_input_as_handled()
		return
	if creator_win.visible:
		if creator_model != null and event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			creator_model.rotation.y += event.relative.x * 0.01
		if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER and creator_name.has_focus():
			_creator_done()
			get_viewport().set_input_as_handled()
		return
	if catch_panel.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("cancel"):
			_close_catch()
			get_viewport().set_input_as_handled()
		return
	if dlg.visible:
		if event.is_action_pressed("interact"):
			_advance_dialogue()
			get_viewport().set_input_as_handled()
		elif dlg_options.get_child_count() > 0:
			if event.is_action_pressed("move_up"):
				dlg_sel = posmod(dlg_sel - 1, dlg_opts.size())
				_highlight_option()
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("move_down"):
				dlg_sel = posmod(dlg_sel + 1, dlg_opts.size())
				_highlight_option()
				get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("cancel"):
		if bag_win.visible:
			close_bag()
		elif shop_win.visible:
			shop_win.visible = false
		elif journal_win.visible:
			journal_win.visible = false
		elif help_win.visible:
			help_win.visible = false
		else:
			open_help()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("bag"):
		if bag_win.visible:
			close_bag()
		elif not is_blocking():
			open_bag("bag")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("journal"):
		if journal_win.visible:
			journal_win.visible = false
		elif not is_blocking():
			open_journal()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("help"):
		if help_win.visible:
			help_win.visible = false
		elif not is_blocking():
			open_help()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("skip_hour"):
		Game.time_offset += 1.0
		show_toast("Time skip: +1 hour (debug)")
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------------------------
# Mobile touch controls and the door fade
# ---------------------------------------------------------------------------------------------

func _build_touch() -> void:
	touch = TouchControls.new()
	root.add_child(touch)
	root.move_child(touch, 0)
	touch.action.connect(_do_action)
	touch.open_bag.connect(func(): open_bag("bag"))
	touch.open_journal.connect(open_journal)
	touch.open_help.connect(open_help)
	set_touch_mode(DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"))
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.12, 0.08, 0.07, 0.0)
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	fade_rect.visible = false
	root.add_child(fade_rect)


func set_touch_mode(on: bool) -> void:
	touch_mode = on
	if touch != null:
		touch.release_all()
		touch.queue_redraw()


## Fades to dark, runs cb (e.g. move you through a door), then fades back in.
func fade_through(cb: Callable) -> void:
	if fade_rect.visible:
		return
	Sound.play("door", -3.0)
	fade_rect.visible = true
	var tw := fade_rect.create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.25)
	tw.tween_callback(cb)
	tw.tween_interval(0.12)
	tw.tween_property(fade_rect, "color:a", 0.0, 0.3)
	tw.tween_callback(func(): fade_rect.visible = false)
