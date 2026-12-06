class_name UIPanels
extends Node
## Extra HUD panels: title screen, speed controls, settings, character cards,
## the Guestbook and the day-1 tutorial hints.

const SETTINGS_PATH := "user://settings.cfg"
const SPEEDS := [0.0, 1.0, 2.0, 3.0]
const HINTS := [
	{"when": "start", "text": "Welcome! Guests come in through the door on the right. Your chef cooks and your server brings the food."},
	{"when": "first_pay", "text": "Every guest pays and tips. Faster service means bigger tips and a better star rating."},
	{"when": "queue", "text": "A queue is forming outside! Open Build and add another table to seat more guests."},
	{"when": "decor_money", "text": "Build mode has Japanese, Old Style, Italian and French furniture. Decorations add ambience, and a strong style earns bonus tips and themed dishes."},
	{"when": "controls", "text": "Space pauses, 1/2/3 change speed. Scroll to zoom, right-drag or WASD to pan. Click anyone to meet them!",
		"touch": "Pinch to zoom, drag with one finger to look around, and tap anyone to meet them!"},
	{"when": "level", "text": "Guests, goals and new items give XP. Higher restaurant levels unlock more furniture, and Upgrades lets you knock through walls into bigger rooms."},
	{"when": "evening", "text": "At 23:00 you pay rent and wages, then see the day's results and tomorrow's weather. The game autosaves all the time."},
	{"when": "order", "text": "Seated guests wait for a server to take their order. One server gets busy fast, so hire a second one early."},
	{"when": "tickets", "text": "The tickets above the pass show every order. Chefs cook the most urgent first, and two of the same dish get cooked together."},
	{"when": "pantry", "text": "Every dish uses ingredients. The bars under your stats show the pantry; Restock refills it during the day, and it is refilled every night."},
	{"when": "messy", "text": "The kitchen gets messy as chefs cook, and idle chefs wipe up. A messy kitchen cooks slower and worse food: a Busser or Dishwasher (Upgrades) helps."},
	{"when": "stars", "text": "Dishes get 1-3 stars: experienced and specialist chefs cook better food, and guests tip more for it. Kitchen upgrades make each kind of dish faster."},
]

var game
var settings := ConfigFile.new()
var speed_index := 1
var speed_buttons: Array = []
var paused_label: Label
var title_layer: CanvasLayer
var settings_panel: PanelContainer
var master_slider: HSlider
var music_slider: HSlider
var sfx_slider: HSlider
var card: PanelContainer
var card_target: Node3D
var card_title: Label
var card_body: Label
var card_train: Button
var card_perks: VBoxContainer
var _perk_for: Node = null
var card_pic: TextureRect
var book: PanelContainer
var book_tab := "customers"
var book_grid: GridContainer
var book_count: Label
var book_tabs := {}
var name_edit: LineEdit
var hint_box: PanelContainer
var zoom_row: Control
var hint_label: Label
var hints_done := 0
var _hint_shown := false
var _hint_timer := 0.0
var _game_time := 0.0
var rotate_hint: Label
var quality_mode := 0
var ui_size_slider: HSlider
var _refit: Array = []


var transfer: SaveTransfer


func setup(g) -> void:
	game = g
	transfer = SaveTransfer.new()
	add_child(transfer)
	transfer.setup(g)
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings.load(SETTINGS_PATH)
	hints_done = int(settings.get_value("tutorial", "hints_done", 0))
	_build_speed_bar()
	game._set_details(bool(settings.get_value("hud", "details", false)), false)
	_build_settings()
	_build_card()
	_build_book()
	_build_hints()
	_build_touch_controls()
	_apply_audio_settings()
	game.perf.set_mode(quality_mode)


# ================================================================ speed
func _build_speed_bar() -> void:
	var row: HBoxContainer = game.speed_row
	var i := 0
	for label in ["", "1x", "2x", "3x"]:
		var b: Button = game._button(label, Vector2(42, 38))
		b.add_theme_font_size_override("font_size", 15)
		if label == "":
			b.icon = game.ui_icon("pause", false)
			b.expand_icon = true
			b.tooltip_text = tr("Pause")
		for st in ["normal", "hover", "pressed"]:
			var sb: StyleBoxFlat = game._flat(Color(0, 0, 0, 0), 19)
			sb.border_color = Color(0, 0, 0, 0)
			sb.set_content_margin_all(9)
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(set_speed.bind(i))
		row.add_child(b)
		speed_buttons.append(b)
		i += 1
	paused_label = game._label(tr("PAUSED"), 34, Color("fff3df"))
	# just above the shop bar, clear of the order tickets and toasts at the top
	paused_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	paused_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	paused_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	paused_label.offset_bottom = -104
	paused_label.add_theme_constant_override("outline_size", 10)
	paused_label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	paused_label.visible = false
	game.hud.add_child(paused_label)
	set_speed(1)


func set_speed(i: int) -> void:
	# Build mode keeps the game paused, so no guest sits at a table that is still being placed
	if i != 0 and game.build and game.build.active:
		return
	speed_index = i
	var base: float = 1.5 if game.demo else 1.0
	Engine.time_scale = SPEEDS[i] * base
	for k in speed_buttons.size():
		var b: Button = speed_buttons[k]
		var on := k == i
		# the chosen speed is a filled orange chip
		var sb: StyleBoxFlat = game._flat(game.UI_ACCENT if on else Color(0, 0, 0, 0), 19)
		sb.border_color = Color(0, 0, 0, 0)
		sb.set_content_margin_all(9)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("disabled", sb)   # (greyed out in Build mode: same chip, dimmed)
		var fc: Color = Color("2a1d15") if on else game.UI_TEXT
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_disabled_color"]:
			b.add_theme_color_override(c, fc)
	if paused_label:
		paused_label.visible = i == 0
		paused_label.reset_size()
		paused_label.offset_left = -paused_label.size.x * 0.5
		paused_label.offset_right = paused_label.size.x * 0.5


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo) or title_layer:
		return
	if game.build and game.build.active:
		return
	match event.keycode:
		KEY_SPACE:
			set_speed(1 if speed_index == 0 else 0)
		KEY_1:
			set_speed(1)
		KEY_2:
			set_speed(2)
		KEY_3:
			set_speed(3)
		KEY_ESCAPE:
			_close_all()


func _close_all() -> void:
	close_all()


func close_all() -> void:
	for p in [settings_panel, book]:
		if p.visible:
			Visuals.pop_out(p)
	close_card()
	if game.panels:
		game.panels.close_all()


# ================================================================ title
func show_title(has_save: bool) -> void:
	title_layer = CanvasLayer.new()
	title_layer.layer = 10
	title_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	game.add_child(title_layer)
	Engine.time_scale = 0.0
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.05, 0.04, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_layer.add_child(center)
	center.modulate.a = 0.0
	(func(): Visuals.pop_in(center, Vector2.ONE, 0.5)).call_deferred()
	var panel := PanelContainer.new()
	var sb: StyleBoxFlat = game._style(Color(0.12, 0.08, 0.06, 0.95), 22, Color("e0a84a"))
	sb.set_content_margin_all(36)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	# the head chef (the game icon's art) beside the logo and buttons
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	var chef_tex: Texture2D = load("res://assets/ui/title_chef.png") if ResourceLoader.exists("res://assets/ui/title_chef.png") else null
	if chef_tex:
		var chef := TextureRect.new()
		chef.texture = chef_tex
		chef.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		chef.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chef.custom_minimum_size = Vector2(190, 300)
		chef.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(chef)
		# a gentle idle bob
		chef.pivot_offset = Vector2(95, 300)
		var bob := Visuals.ui_tween(chef).set_loops()
		bob.tween_property(chef, "scale", Vector2(1.0, 1.03), 1.1).set_trans(Tween.TRANS_SINE)
		bob.tween_property(chef, "scale", Vector2.ONE, 1.1).set_trans(Tween.TRANS_SINE)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(vb)
	# logo: big gold letters with a chocolate outline and a soft drop shadow
	var title: Label = game._label(tr("BISTRO TYCOON"), 58, Color("ffd34d"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color("5a2d1a"))
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 6)
	title.add_theme_constant_override("shadow_outline_size", 14)
	vb.add_child(title)
	var ribbon: Label = game._label("★  ★  ★", 18, Color("f5a62b"))
	ribbon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(ribbon)
	var sub: Label = game._label(tr("Grow one little bistro into a grand restaurant, decorated your way"), 18, Color("f3e6d3"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	vb.add_child(HSeparator.new())
	if has_save:
		var cont: Button = game._button(tr("Continue   (%s, level %d, day %d)") % [game.shown_name(), game.level, game.day], Vector2(380, 54))
		cont.add_theme_font_size_override("font_size", 20)
		cont.pressed.connect(_start_game)
		vb.add_child(cont)
	var new_b: Button = game._button(tr("New Game"), Vector2(380, 54))
	new_b.add_theme_font_size_override("font_size", 20)
	if has_save:
		new_b.pressed.connect(func(): confirm(title_layer, tr("Start a brand-new restaurant?\nYour restaurant, Guestbook and achievements will be erased."),
			tr("Start over"), game._new_game))
	else:
		new_b.pressed.connect(_start_game)
	vb.add_child(new_b)
	if not OS.has_feature("web"):
		var quit: Button = game._button(tr("Quit"), Vector2(380, 46))
		quit.pressed.connect(func():
			game._save_game()
			game.get_tree().quit())
		vb.add_child(quit)
	var tip: Label = game._label(tr("Art: KayKit by Kay Lousberg (CC0) and the Bistro Tycoon style pack   Music: original"), 12, Color(0.85, 0.8, 0.72, 0.7))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tip)


func _start_game() -> void:
	if title_layer:
		var layer := title_layer
		title_layer = null
		var tw := Visuals.ui_tween(layer).set_parallel()
		for c in layer.get_children():
			if c is Control:
				c.pivot_offset = c.size * 0.5
				tw.tween_property(c, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_SINE)
				if c is CenterContainer:
					tw.tween_property(c, "scale", Vector2(1.06, 1.06), 0.4).set_trans(Tween.TRANS_SINE)
		tw.chain().tween_callback(layer.queue_free)
	set_speed(1)
	game.sfx("click")


# ============================================================= settings
func _build_settings() -> void:
	settings_panel = _panel(tr("SETTINGS"))
	var outer: VBoxContainer = settings_panel.get_child(0)
	# two columns (landscape screens): language, sound, display | restaurant & save, help
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	outer.add_child(cols)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	cols.add_child(vb)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	cols.add_child(right)
	# choices are rows of buttons, not drop-down lists: drop-downs open a separate popup window,
	# which doesn't take taps reliably everywhere (e.g. a game running inside the Android editor)
	_section_head(vb, "language", tr("Language"))
	_choice_row(vb, "", ["English", "简体中文", "繁體中文"], Loc.index_of(Loc.language), _change_language)
	_section_head(vb, "sound", tr("Sound"))
	master_slider = _slider(vb, tr("Master volume"), float(settings.get_value("audio", "master", 1.0)))
	master_slider.value_changed.connect(_on_volume_changed)
	music_slider = _slider(vb, tr("Music volume"), float(settings.get_value("audio", "music", 0.8)))
	sfx_slider = _slider(vb, tr("Effects volume"), float(settings.get_value("audio", "sfx", 0.9)))
	music_slider.value_changed.connect(_on_volume_changed)
	sfx_slider.value_changed.connect(_on_volume_changed)
	_section_head(vb, "display", tr("Display"))
	quality_mode = clampi(int(settings.get_value("video", "graphics", 0)), 0, 3)   # Auto by default
	_choice_row(vb, tr("Graphics"), [tr("Auto"), tr("Low"), tr("Medium"), tr("High")], quality_mode, func(i):
		quality_mode = i
		game.perf.set_mode(i)
		_save_settings())
	var hint: Label = game._label(tr("Auto picks the best look for this device. Choose Low if your phone gets hot."), 13, Color(0.85, 0.8, 0.72))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(400, 0)
	vb.add_child(hint)
	game.set_fps_choice(int(settings.get_value("video", "fps", 0)))
	_choice_row(vb, tr("Frame rate"), [tr("Auto"), "30", "60"], game.fps_choice, func(i):
		game.set_fps_choice(i)
		settings.set_value("video", "fps", i)
		_save_settings())
	game.perf.set_resolution(int(settings.get_value("video", "resolution", 0)))
	_choice_row(vb, tr("Resolution"), [tr("Auto"), "720p", "900p", "1080p"], game.perf.res_choice, func(i):
		game.perf.set_resolution(i)
		settings.set_value("video", "resolution", i)
		_save_settings()
		game.show_toast(tr("3D picture: %s") % game.perf.resolution_text()))
	var fps_hint: Label = game._label(tr("60 fps and higher resolutions look smoother but use more battery and warm the phone. Menus always stay sharp."), 13, Color(0.85, 0.8, 0.72))
	fps_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fps_hint.custom_minimum_size = Vector2(400, 0)
	vb.add_child(fps_hint)
	ui_size_slider = _slider(vb, tr("UI size"), float(settings.get_value("video", "ui_size", 0.5)))
	ui_size_slider.drag_ended.connect(func(_changed):
		apply_ui_scale()
		_save_settings())
	vb = right
	_section_head(vb, "save", tr("Restaurant & save"))
	var name_row := HBoxContainer.new()
	var name_label: Label = game._label(tr("Name"), 15, game.UI_MUTED)
	name_label.custom_minimum_size = Vector2(120, 0)
	name_row.add_child(name_label)
	name_edit = LineEdit.new()
	name_edit.text = game.shown_name()
	name_edit.max_length = 28
	name_edit.custom_minimum_size = Vector2(240, 0)
	var field: StyleBoxFlat = game._flat(Color(0, 0, 0, 0.25), 10)
	name_edit.add_theme_stylebox_override("normal", field)
	var field_focus: StyleBoxFlat = field.duplicate()
	field_focus.border_color = game.UI_ACCENT
	name_edit.add_theme_stylebox_override("focus", field_focus)
	name_edit.text_submitted.connect(func(t):
		game.rename_restaurant(t)
		name_edit.release_focus())
	name_edit.focus_exited.connect(func(): game.rename_restaurant(name_edit.text))
	name_row.add_child(name_edit)
	vb.add_child(name_row)
	# moving the restaurant to another phone or computer
	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)

	for b in [[tr("Export save"), func(): transfer.export_save()], [tr("Import save"), func(): transfer.import_save()],
			[tr("Save code"), func(): transfer.show_code()]]:
		var btn: Button = game._button(b[0], Vector2(0, 38))
		btn.pressed.connect(b[1])
		save_row.add_child(btn)
	vb.add_child(save_row)
	var save_hint: Label = game._label(tr("Play on another phone or computer: export your save here and import it there, or copy the save code."), 13, Color(0.85, 0.8, 0.72))
	save_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_hint.custom_minimum_size = Vector2(400, 0)
	vb.add_child(save_hint)
	_section_head(vb, "guestbook", tr("Help"))
	# only the help that fits this device: touch gestures on phones/tablets, keys on computers
	var help: PackedStringArray = tr("Keys: Space pause, 1/2/3 speed, B build, M music, R reset camera, Esc close panels\nTouch: drag to pan, pinch to zoom, tap anyone to meet them").split("\n")
	var touch: bool = game.is_mobile() or DisplayServer.is_touchscreen_available()
	var keys: Label = game._label(help[1] if touch and help.size() > 1 else help[0], 13, Color(0.85, 0.8, 0.72))
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys.custom_minimum_size = Vector2(400, 0)
	vb.add_child(keys)
	var replay: Button = game._button(tr("Replay tutorial hints"))
	replay.pressed.connect(func():
		hints_done = 0
		settings.set_value("tutorial", "build_done", false)
		_save_settings()
		game.show_toast(tr("Tutorial hints will show again")))
	vb.add_child(replay)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(gap)
	var new_b: Button = game._button(tr("New Game (erase everything)"))
	# the one risky button: red, so it isn't pressed by mistake
	new_b.add_theme_color_override("font_color", Color("ff9b8a"))
	var danger: StyleBoxFlat = game._flat(Color(0.75, 0.22, 0.17, 0.16))
	danger.border_color = Color(0.9, 0.35, 0.28, 0.55)
	new_b.add_theme_stylebox_override("normal", danger)
	new_b.add_theme_stylebox_override("hover", danger)
	new_b.pressed.connect(func(): confirm(game.hud, tr("Start a brand-new restaurant?\nYour restaurant, Guestbook and achievements will be erased."),
		tr("Start over"), game._new_game))
	vb.add_child(new_b)


## A thin line between groups of settings.
## A section title with its icon (Settings).
func _section_head(parent: Container, icon: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if parent.get_child_count() > 0:
		var space := Control.new()
		space.custom_minimum_size = Vector2(0, 6)
		parent.add_child(space)
	var tex := TextureRect.new()
	tex.texture = game.ui_icon(icon)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.custom_minimum_size = Vector2(20, 20)
	if not game.ui_icon_coloured(icon):
		tex.modulate = game.UI_ACCENT
	row.add_child(tex)
	row.add_child(game._label(text.to_upper(), 13, game.UI_ACCENT))
	parent.add_child(row)


func _divider(parent: Container) -> void:
	var line := ColorRect.new()
	line.color = Color(0.88, 0.66, 0.29, 0.25)
	line.custom_minimum_size = Vector2(0, 1)
	parent.add_child(line)


## A label and a row of buttons, one per option; the chosen one is highlighted. Wraps onto more
## lines on narrow screens.
func _choice_row(parent: Container, text: String, options: Array, selected: int, on_pick: Callable) -> HFlowContainer:
	var row := HBoxContainer.new()
	if text != "":
		var l: Label = game._label(text, 15, game.UI_MUTED)
		l.custom_minimum_size = Vector2(120, 0)
		row.add_child(l)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	row.add_child(flow)
	var group := ButtonGroup.new()
	for i in options.size():
		var b: Button = game._button(str(options[i]), Vector2(0, 36))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == selected
		b.add_theme_font_size_override("font_size", 15)
		var on: StyleBoxFlat = game._flat(game.UI_ACCENT, 18)
		on.border_color = Color(0, 0, 0, 0)
		for st in "normal hover".split(" "):
			var off: StyleBoxFlat = game._flat(Color("2e2622"), 18)
			b.add_theme_stylebox_override(st, off)
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_stylebox_override("hover_pressed", on)
		b.add_theme_color_override("font_pressed_color", Color("2a1d15"))
		b.add_theme_color_override("font_hover_pressed_color", Color("2a1d15"))
		b.pressed.connect(func(): on_pick.call(i))
		flow.add_child(b)
	parent.add_child(row)
	return flow


## A yes/no question drawn inside the HUD (not a separate popup window, which some devices don't
## let you tap). Dims everything behind it; "Cancel" or tapping outside closes it.
## The Restaurants button: go to the other restaurant (each keeps its own money, staff and building).
func restaurants_dialog() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.process_mode = Node.PROCESS_MODE_ALWAYS
	game.hud.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(center)
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = game._style(Color(0.12, 0.08, 0.06, 0.98), 18, Color("e0a84a"))
	sb.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(560, 0)
	center.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)
	vb.add_child(game._label(tr("Restaurants"), 24, Color("ffd34d")))
	var here_name: String = game.shown_name()
	var there_name: String = game.other_restaurant_name()
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	vb.add_child(cards)
	var there_money_l: Label
	for i in 2:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", game._style(Color(0.22, 0.16, 0.12) if i == 0 else Color(0.17, 0.13, 0.1), 12,
			Color("e0a84a") if i == 0 else Color(0.4, 0.32, 0.25)))
		cards.add_child(card)
		var cv := VBoxContainer.new()
		card.add_child(cv)
		cv.add_child(game._label(tr("You are here") if i == 0 else (tr("Main restaurant") if game.slot == 1 else tr("Second restaurant")), 13, Color(0.86, 0.8, 0.72)))
		cv.add_child(game._label(here_name if i == 0 else there_name, 19, Color("fff3df")))
		var ml: Label = game._label("$%d" % (game.money if i == 0 else game.other_restaurant_money()), 18, Color("7be07f"))
		cv.add_child(ml)
		if i == 1:
			there_money_l = ml
	var fresh: bool = game.slot == 0 and not FileAccess.file_exists("user://bistro_save_2.json")
	var note: Label = game._label(tr("It starts from scratch: day 1, level 1 and starting money. This restaurant is saved and kept just as it is.") if fresh \
		else tr("Each restaurant keeps its own money, staff, menu and building. This one is saved and waits for you."), 13, Color(0.86, 0.8, 0.72))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(500, 0)
	vb.add_child(note)
	# send money: it arrives when the other restaurant is next opened
	vb.add_child(game._label(tr("Send money to %s") % there_name, 16, Color("fff3df")))
	var amounts := HBoxContainer.new()
	amounts.add_theme_constant_override("separation", 8)
	vb.add_child(amounts)
	var here_money_l: Label = cards.get_child(0).get_child(0).get_child(2)
	var buttons: Array = []
	var refresh := func():
		here_money_l.text = "$%d" % game.money
		there_money_l.text = "$%d" % game.other_restaurant_money()
		for b in buttons:
			b[0].disabled = game.money < b[1].call() or b[1].call() <= 0
	for a in [[tr("$%d") % 1000, func(): return 1000], [tr("$%d") % 10000, func(): return 10000], [tr("$%d") % 100000, func(): return 100000],
			[tr("Half"), func(): return int(game.money / 2)]]:
		var b: Button = game._button(a[0], Vector2(118, 44))
		b.pressed.connect(func():
			game.send_money(a[1].call())
			refresh.call())
		amounts.add_child(b)
		buttons.append([b, a[1]])
	refresh.call()
	var arrive: Label = game._label(tr("The money arrives when you next open %s.") % there_name, 12, Color(0.86, 0.8, 0.72, 0.8))
	vb.add_child(arrive)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	var no: Button = game._button(tr("Close"), Vector2(150, 48))
	no.add_theme_stylebox_override("normal", game._style(Color("c0392b"), 12, Color("ff9b8a")))
	no.pressed.connect(dim.queue_free)
	row.add_child(no)
	var go: Button = game._button(tr("Go to %s") % there_name, Vector2(260, 48))
	go.add_theme_stylebox_override("normal", game._style(Color("5d9b25"), 12, Color("b8e986")))
	go.pressed.connect(func():
		dim.queue_free()
		game.switch_restaurant())
	row.add_child(go)
	Visuals.pop_in(p)
	dim.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			if not p.get_global_rect().has_point(e.position):
				dim.queue_free())


func confirm(layer: Node, question: String, ok_text: String, on_ok: Callable) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(center)
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = game._style(Color(0.12, 0.08, 0.06, 0.98), 18, Color("e0a84a"))
	sb.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", sb)
	center.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	p.add_child(vb)
	var q: Label = game._label(question, 18, Color("fff1da"))
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(q)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	var no: Button = game._button(tr("Cancel"), Vector2(150, 48))
	no.add_theme_stylebox_override("normal", game._style(Color("c0392b"), 12, Color("ff9b8a")))
	no.pressed.connect(dim.queue_free)
	row.add_child(no)
	var yes: Button = game._button(ok_text, Vector2(150, 48))
	yes.add_theme_stylebox_override("normal", game._style(Color("5d9b25"), 12, Color("b8e986")))
	yes.pressed.connect(func():
		dim.queue_free()
		on_ok.call())
	row.add_child(yes)
	dim.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			if not p.get_global_rect().has_point(e.position):
				dim.queue_free())


## Switching language rebuilds the interface in place (the game itself keeps running).
func _change_language(i: int) -> void:
	var code: String = Loc.LANGUAGES[i][0]
	if code == Loc.language:
		return
	Loc.set_language(code)
	settings.set_value("general", "language", code)
	_save_settings()
	game._save_game()
	# rebuild only the interface in the new language: the restaurant, guests, staff and the
	# day carry on exactly where they were (deferred: this runs inside a button of the old UI)
	game.rebuild_ui.call_deferred()


func toggle_settings() -> void:
	var show := not settings_panel.visible
	_close_all()
	settings_panel.visible = show
	_center(settings_panel)


func _on_volume_changed(_v: float) -> void:
	_apply_audio_settings()
	_save_settings()


func _slider(parent: Container, text: String, value: float) -> HSlider:
	var row := HBoxContainer.new()
	var l: Label = game._label(text, 15, game.UI_MUTED)
	l.custom_minimum_size = Vector2(120, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(220, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# a slim rounded track that fills orange, with a round white handle
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.1)
	track.set_corner_radius_all(4)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var filled := track.duplicate()
	filled.bg_color = game.UI_ACCENT
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", filled)
	s.add_theme_stylebox_override("grabber_area_highlight", filled)
	var knob := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	for y in 22:
		for x in 22:
			var dd := Vector2(x - 10.5, y - 10.5).length()
			knob.set_pixel(x, y, Color(1, 1, 1, clampf(10.5 - dd, 0.0, 1.0)))
	var knob_tex := ImageTexture.create_from_image(knob)
	s.add_theme_icon_override("grabber", knob_tex)
	s.add_theme_icon_override("grabber_highlight", knob_tex)
	s.add_theme_icon_override("tick", ImageTexture.new())
	row.add_child(s)
	parent.add_child(row)
	return s


## UI size slider 0..1 maps to 75%..125% of the normal layout (0.5 = 100%).
func apply_ui_scale() -> void:
	var v: float = ui_size_slider.value if ui_size_slider else 0.5
	game.get_window().content_scale_factor = lerpf(0.75, 1.25, v)
	for p in [settings_panel, book, card]:
		if p and p.visible:
			_center(p)
	if game.panels:
		for p in [game.panels.menu_panel, game.panels.upgrades_panel, game.panels.ach_panel, game.panels.staff_panel]:
			if p.visible:
				_center(p)
	game._fit_hud.call_deferred()


func _apply_audio_settings() -> void:
	AudioManager.set_volume("Master", master_slider.value)
	AudioManager.set_volume("Music", music_slider.value)
	AudioManager.set_volume("SFX", sfx_slider.value)   # ambience is routed through SFX


func _save_settings() -> void:
	settings.set_value("audio", "master", master_slider.value)
	settings.set_value("audio", "music", music_slider.value)
	settings.set_value("audio", "sfx", sfx_slider.value)
	settings.set_value("video", "graphics", quality_mode)
	settings.set_value("video", "ui_size", ui_size_slider.value)
	settings.set_value("tutorial", "hints_done", hints_done)
	settings.set_value("general", "language", Loc.language)
	if not game.demo:
		settings.save(SETTINGS_PATH)


# ======================================================= character card
func _build_card() -> void:
	card = PanelContainer.new()
	var sb: StyleBoxFlat = game._style(Color(0.13, 0.09, 0.07, 0.94), 14, Color("e0a84a"))
	sb.set_content_margin_all(14)
	card.add_theme_stylebox_override("panel", sb)
	card.position = Vector2(16, 285)
	card.custom_minimum_size = Vector2(280, 0)
	card.visible = false
	game.hud.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	card_pic = TextureRect.new()
	card_pic.custom_minimum_size = Vector2(64, 64)
	card_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(card_pic)
	card_title = game._label("", 20, Color("ffd34d"))
	card_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_title.autowrap_mode = TextServer.AUTOWRAP_WORD
	head.add_child(card_title)
	var x: Button = game._button("x")
	x.pressed.connect(close_card)
	head.add_child(x)
	card_body = game._label("", 14, Color("f3e6d3"))
	vb.add_child(card_body)
	card_train = game._button("", Vector2(0, 40))
	card_train.pressed.connect(func():
		if is_instance_valid(card_target):
			game.train_staff(card_target))
	vb.add_child(card_train)
	# a chef at level 3 or 5 picks a perk here
	card_perks = VBoxContainer.new()
	card_perks.add_theme_constant_override("separation", 6)
	card_perks.visible = false
	vb.add_child(card_perks)


func open_card(who: Node3D) -> void:
	card_target = who
	card_pic.texture = portrait(str(who.data.get("id", ""))) if "data" in who else null
	card.visible = true
	update_card()
	game.sfx("click")


## Perk buttons for a chef who reached level 3 or 5 and hasn't picked yet (rebuilt only when the
## chef changes, so taps aren't lost to the card refreshing).
func _update_perks(s) -> void:
	var pending: bool = s.perk_pending()
	card_perks.visible = pending
	if not pending:
		_perk_for = null
		return
	if _perk_for == s and card_perks.get_child_count() > 0:
		return
	_perk_for = s
	for c in card_perks.get_children():
		c.queue_free()
	card_perks.add_child(game._label(tr("Pick a perk:"), 14, game.UI_ACCENT))
	for pk in Staff.PERKS:
		if pk in s.perks:
			continue
		var b: Button = game._button(tr(Staff.PERKS[pk]), Vector2(0, 38))
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(func():
			s.add_perk(pk)
			_perk_for = null
			game.show_toast(tr("%s: %s") % [s.display_name(), tr(Staff.PERKS[pk])])
			game._save_game()
			update_card())
		card_perks.add_child(b)


func close_card() -> void:
	card.visible = false
	card_target = null


func update_card() -> void:
	if not card.visible:
		return
	if not is_instance_valid(card_target) or (card_target is Customer and card_target.state == "leave"):
		close_card()
		return
	var a: Actor = card_target
	var d: Dictionary = a.data
	var st: Dictionary = a.stats
	card_title.text = tr(d.get("name", "Guest"))
	var lines: Array = []
	if a is Staff:
		var s: Staff = a
		lines.append(tr("%s  -  Level %d%s") % [s.role_title(), s.level, tr("  (max)") if s.level >= s.max_level() else ""])
		if s.level < s.max_level():
			lines.append(tr("XP %d  (%d to next level)") % [s.xp, s.xp_to_next()])
		if s.role == "helper":
			lines.append(tr(game.up_info(s.helper_kind).desc))
		if s.role == "chef":
			lines.append(tr("Cooks %d%% faster from experience") % int(round((1.0 - s.cook_mult()) * 100)))
			for pk in s.perks:
				lines.append("★ " + tr(Staff.PERKS[pk]))
			lines.append(tr("Today: %d dishes") % s.day_stats.cooked)
			var spec := Kitchen.specialty(s.data)
			if spec != "":
				lines.append(tr("Specialty: %s (cooks them 30%% faster)") % tr(Kitchen.KINDS[spec]))
			elif str(s.data.get("subcategory", "")) == "head_chef":
				lines.append(tr("Head chef: cooks everything 10% faster"))
		else:
			lines.append(tr("Walks %d%% faster from experience") % int(round(6 * (s.level - 1))))
			if s.role == "waiter":
				var wspec := Staff.waiter_specialty(s.data)
				if wspec != "":
					lines.append(tr(Staff.SPEC_NAMES[wspec]))
				lines.append(tr("Tips today $%d") % s.tips_today)
		lines.append(tr("Speed x%.2f") % float(st.walk_speed_mult))
		if s.role != "helper":
			var en := tr("Energy %d%%") % int(round(s.energy * 100))
			if s.state == "on_break":
				en += "   " + tr("(on a coffee break)")
			elif s.energy < 0.5:
				en += "   " + (tr("(tired: working slower; the Staff Break Room lets them rest)") if not "break_room" in game.upgrades else tr("(tired: working slower)"))
			lines.append(en)
		var cost: int = game.train_cost(s)
		card_train.visible = s.role != "helper"
		card_train.text = tr("Train to level %d   ($%d)") % [s.level + 1, cost] if s.level < s.max_level() else tr("Fully trained")
		card_train.disabled = s.level >= s.max_level() or game.money < cost
		_update_perks(s)
	else:
		card_perks.visible = false
		var c: Customer = a
		card_train.visible = false
		lines.append(tr("%s  -  %s") % [tr("VIP") if c.party.vip else tr("Guest"), tr(String(d.get("subcategory", "")).capitalize())])
		lines.append(tr("Party of %d") % c.party.size())
		var doing := {"enter": tr("Arriving"), "queue": tr("Waiting for a table"), "to_seat": tr("Heading to a table"),
			"ordering": tr("Reading the menu"), "wants_order": tr("Ready to order"), "waiting_food": tr("Waiting for %s") % (tr(game.DISHES[c.dish].name) if c.dish != "" else tr("food")),
			"eating": tr("Enjoying %s") % (tr(game.DISHES[c.dish].name) if c.dish != "" else tr("the meal")), "done": tr("Finishing up")}
		lines.append(doing.get(c.state, ""))
		if c.state in ["queue", "waiting_food"]:
			lines.append(tr("Patience %d%%") % int(clampf(c.patience, 0, 1) * 100))
		lines.append(tr("Tips x%.1f   Patience x%.2f   Speed x%.2f") % [float(st.tip_multiplier), float(st.patience_mult), float(st.walk_speed_mult)])
		lines.append(tr("In your Guestbook") if game.guestbook.has(d.get("id", "")) else tr("New face: not in your Guestbook yet!"))
	card_body.text = "\n".join(lines)
	_place_card()


## The character card goes on the right, under the goal panel, so it never covers the stats
## panel, the top buttons or the shop bar (it moves up / shrinks its gap on short screens).
func _place_card() -> void:
	card.reset_size()
	var vs: Vector2 = game.get_viewport().get_visible_rect().size
	var top: float = game._hud_rect(game.goal_panel).end.y + 4.0
	var bottom: float = game._hud_rect(game.shop_bar).position.y - 8.0 if game.shop_bar else vs.y - 110.0
	if zoom_row and zoom_row.visible:
		bottom = minf(bottom, game._hud_rect(zoom_row).position.y - 4.0)
	var y := top
	if y + card.size.y > bottom:
		y = maxf(game._hud_rect(game.corner_row).end.y + 4.0, bottom - card.size.y)
	card.position = Vector2(vs.x - card.size.x - 16.0, y)


# ============================================================ guestbook
func _build_book() -> void:
	book = _panel(tr("GUESTBOOK"))
	var vb: VBoxContainer = book.get_child(0)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	vb.add_child(tabs)
	for t in [["customers", "Guests"], ["vips", "VIPs"], ["chefs", "Chefs hired"], ["waitstaff", "Servers hired"]]:
		var b: Button = game._button(tr(t[1]))
		b.pressed.connect(func():
			book_tab = t[0]
			refresh_book())
		tabs.add_child(b)
		book_tabs[t[0]] = b
	book_count = game._label("", 15, Color("f3e6d3"))
	book_count.autowrap_mode = TextServer.AUTOWRAP_WORD
	book_count.custom_minimum_size = Vector2(740, 0)
	vb.add_child(book_count)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760, 330)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	TouchScroll.instance.register(scroll)
	book_grid = GridContainer.new()
	book_grid.columns = 4
	book_grid.add_theme_constant_override("h_separation", 6)
	book_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(book_grid)


func toggle_book() -> void:
	var show := not book.visible
	_close_all()
	book.visible = show
	if show:
		refresh_book()
	_center(book)


var _portraits := {}


## The character's Guestbook portrait (tools/make_portraits.gd).
func portrait(id: String) -> Texture2D:
	if not _portraits.has(id):
		var p := "res://assets/portraits/%s.png" % id
		_portraits[id] = load(p) if ResourceLoader.exists(p) else null
	return _portraits[id]


func refresh_book() -> void:
	for c in book_grid.get_children():
		book_grid.remove_child(c)
		c.queue_free()   # deferred: the pressed button may still be emitting its signal
	for k in book_tabs:
		book_tabs[k].add_theme_color_override("font_color", Color("ffd34d") if k == book_tab else Color("fff3df"))
	var list: Array = game.factory.entries(book_tab)
	var known: Dictionary = game.guestbook if book_tab in ["customers", "vips"] else game.staff_hired
	var found := 0
	for e in list:
		var seen: bool = known.has(e.id)
		if seen:
			found += 1
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(182, 56)
		var col := Color(e.palette.get("top", "#888888")) if seen else Color(0.25, 0.22, 0.2)
		cell.add_theme_stylebox_override("panel", game._style(Color(0.2, 0.15, 0.12, 0.9) if seen else Color(0.14, 0.11, 0.09, 0.9), 8,
			col.lightened(0.1)))
		var row := HBoxContainer.new()
		cell.add_child(row)
		# a portrait of the character; people you haven't met yet are a silhouette
		var pic := TextureRect.new()
		pic.texture = portrait(e.id)
		pic.custom_minimum_size = Vector2(44, 44)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not seen:
			pic.modulate = Color(0.0, 0.0, 0.0, 0.55)
		row.add_child(pic)
		var name_l: Label = game._label(tr(e.name) if seen else "? ? ?", 13, Color("fff3df") if seen else Color(0.55, 0.5, 0.45))
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD
		name_l.custom_minimum_size = Vector2(124, 0)
		name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(name_l)
		book_grid.add_child(cell)
	var reward := ""
	if book_tab == "customers":
		reward = tr("   Complete it for a $1,000 reward.")
	elif book_tab == "vips":
		reward = tr("   Complete it for a $1,500 reward.")
	else:
		reward = tr("   Hire more staff to meet them all.")
	book_count.text = tr("%d of %d discovered.%s  Every 10 new guests also pays $100.") % [found, list.size(), reward] if book_tab in ["customers", "vips"] \
		else tr("%d of %d hired.%s") % [found, list.size(), reward]


# ======================================================== touch screens
func _build_touch_controls() -> void:
	rotate_hint = game._label(tr("Turn your phone sideways for the best view"), 26, Color("fff3df"))
	rotate_hint.set_anchors_preset(Control.PRESET_CENTER)
	rotate_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	rotate_hint.grow_vertical = Control.GROW_DIRECTION_BOTH
	rotate_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotate_hint.add_theme_stylebox_override("normal", game._style(Color(0.13, 0.09, 0.07, 0.9), 16, Color("e0a84a")))
	rotate_hint.visible = false
	var top_layer := CanvasLayer.new()
	top_layer.layer = 20
	add_child(top_layer)   # (owned by this panel set, so a UI rebuild frees it)
	top_layer.add_child(rotate_hint)
	if not (DisplayServer.is_touchscreen_available() or game.is_mobile()):
		return
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_right = -16
	row.offset_bottom = -104
	row.add_theme_constant_override("separation", 8)
	game.hud.add_child(row)
	zoom_row = row
	for b in [["-", func(): game.camera.zoom_by(1.25)], ["+", func(): game.camera.zoom_by(0.8)], [tr("Center"), func(): game.camera.reset_view()]]:
		var btn: Button = game._button(b[0], Vector2(60, 52))
		btn.add_theme_font_size_override("font_size", 22)
		btn.pressed.connect(b[1])
		row.add_child(btn)


func _update_rotate_hint() -> void:
	var size: Vector2 = game.get_viewport().get_visible_rect().size
	var portrait: bool = size.y > size.x * 1.05
	if rotate_hint.visible != portrait:
		rotate_hint.visible = portrait
		rotate_hint.reset_size()
		rotate_hint.offset_left = -rotate_hint.size.x * 0.5
		rotate_hint.offset_right = rotate_hint.size.x * 0.5


# ================================================================ hints
func _build_hints() -> void:
	hint_box = PanelContainer.new()
	hint_box.add_theme_stylebox_override("panel", game._style(Color(0.16, 0.24, 0.2, 0.94), 14, Color("7be07f")))
	hint_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint_box.offset_left = 16
	hint_box.offset_bottom = -104
	hint_box.custom_minimum_size = Vector2(380, 0)
	hint_box.visible = false
	game.hud.add_child(hint_box)
	var vb := VBoxContainer.new()
	hint_box.add_child(vb)
	vb.add_child(game._label(tr("TIP"), 13, Color("7be07f")))
	hint_label = game._label("", 15, Color("f3fff0"))
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint_label.custom_minimum_size = Vector2(360, 0)
	vb.add_child(hint_label)
	var ok: Button = game._button(tr("Got it"))
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	ok.pressed.connect(_dismiss_hint)
	vb.add_child(ok)


func _hint_ready(when: String) -> bool:
	match when:
		"start": return true
		"first_pay": return game.served_total > 0
		"queue": return not game.queue.is_empty()
		"decor_money": return game.money >= 80 and game.placed.size() <= game.tables.size()
		"level": return game.level >= 2
		"controls": return _game_time > 70.0
		"evening": return game.day_clock > game.DAY_LENGTH * 0.75
		"order": return game.customers.any(func(c): return c.state == "wants_order")
		"tickets": return game.orders.size() >= 2
		"pantry": return Kitchen.GROUPS.keys().any(func(g): return game.stock.get(g, 0) < game.group_cap(g) * 0.6)
		"messy": return game.kitchen_dirt > 0.3
		"stars": return game.level >= 3
	return false


func _dismiss_hint() -> void:
	hint_box.visible = false
	_hint_shown = false
	hints_done += 1
	_save_settings()


func _process(delta: float) -> void:
	_update_rotate_hint()
	if title_layer or game.demo:
		return
	_game_time += delta * Engine.time_scale
	update_card()
	if hints_done >= HINTS.size():
		return
	if _hint_shown:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			_dismiss_hint()
		return
	if _hint_ready(HINTS[hints_done].when):
		var h: Dictionary = HINTS[hints_done]
		var touch: bool = DisplayServer.is_touchscreen_available() or game.is_mobile()
		hint_label.text = tr(h.get("touch", h.text)) if touch else tr(h.text)
		hint_box.visible = true
		hint_box.reset_size()
		hint_box.offset_top = -104 - hint_box.size.y
		hint_box.offset_bottom = -104
		_hint_shown = true
		_hint_timer = 18.0


# =============================================================== helpers
func _panel(title_text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = game._style(Color(0.12, 0.08, 0.06, 0.96), 18, Color("e0a84a"))
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.visible = false
	game.hud.add_child(p)
	TouchScroll.instance.register_blocker(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var t: Label = game._label(title_text, 24, Color("ffd34d"))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close: Button = game._button(tr("Close"))
	close.pressed.connect(func(): Visuals.pop_out(p))
	head.add_child(close)
	return p


## Centres a panel on screen, shrinking it if it is bigger than the screen, and brings it to
## the front. Runs again next frame, once the panel's contents have been laid out.
func _center(p: Control, again := true) -> void:
	# the deferred second pass can arrive after the scene was reloaded (language switch)
	if not is_instance_valid(p) or not p.is_inside_tree() or not p.visible:
		return
	p.reset_size()
	var vp: Vector2 = game.get_viewport().get_visible_rect().size
	var k := minf(1.0, minf((vp.x - 24.0) / maxf(p.size.x, 1.0), (vp.y - 24.0) / maxf(p.size.y, 1.0)))
	p.scale = Vector2.ONE * k
	p.pivot_offset = p.size * 0.5
	p.offset_left = -p.size.x * 0.5
	p.offset_right = p.size.x * 0.5
	p.offset_top = -p.size.y * 0.5
	p.offset_bottom = p.size.y * 0.5
	p.move_to_front()
	if again:
		p.modulate.a = 0.0   # revealed once laid out, so it never flashes in the wrong place
		_center.bind(p, false).call_deferred()
	else:
		Visuals.pop_in(p, p.scale)
