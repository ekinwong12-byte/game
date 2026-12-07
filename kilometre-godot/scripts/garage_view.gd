class_name GarageView
extends Control
## Tuning garage: one saved build per car (functional + cosmetic), live preview using the same
## CarSprite as the race, theoretical ET and shift table, and an engine audition.

signal go_race

var car: Dictionary
var draft: Dictionary
var drafts := {}
var _building := false
var _dirty_preview := false
var _preview_timer := 0.0

var list: ItemList
var search: LineEdit
var name_lbl: Label
var make_lbl: Label
var voice_lbl: Label
var status_lbl: Label
var money_lbl: Label
var cost_lbl: Label
var class_lbl: Label
var save_btn: Button
var stage: Control
var sprite: CarSprite
var stats_lbl: Label
var shift_lbl: Label
var err_lbl: Label
var f := {}                  # form controls by key
var gear_boxes: Array = []
var audition: EngineVoice
var audition_t := -1.0
var _ids: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 10; root.offset_top = 10; root.offset_right = -10; root.offset_bottom = -10
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	# ---- car list
	var lp := PanelContainer.new()
	lp.custom_minimum_size = Vector2(300, 0)
	root.add_child(lp)
	var lv := VBoxContainer.new()
	lp.add_child(lv)
	var top := HBoxContainer.new()
	lv.add_child(top)
	top.add_child(UI.label("KILOMETRE", 20, UI.AMBER))
	top.add_child(UI.label("/// GARAGE", 20))
	search = LineEdit.new()
	search.placeholder_text = "Search 95 cars…"
	search.text_changed.connect(func(_t): _fill_list())
	lv.add_child(search)
	list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.fixed_icon_size = Vector2i(96, 42)
	list.item_selected.connect(func(i): _select(KM.car(_ids[i])))
	lv.add_child(list)

	# ---- detail
	var dp := PanelContainer.new()
	dp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(dp)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	dp.add_child(dv)
	var hdr := HBoxContainer.new()
	dv.add_child(hdr)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(hv)
	make_lbl = UI.label("", 13, UI.MUTED); hv.add_child(make_lbl)
	name_lbl = UI.label("", 28); hv.add_child(name_lbl)
	voice_lbl = UI.label("", 13, UI.MUTED); hv.add_child(voice_lbl)
	class_lbl = UI.label("", 13, UI.GREEN); hv.add_child(class_lbl)
	var mv := VBoxContainer.new()
	hdr.add_child(mv)
	money_lbl = UI.label("", 22, UI.GREEN, HORIZONTAL_ALIGNMENT_RIGHT); mv.add_child(money_lbl)
	status_lbl = UI.label("", 14, UI.AMBER, HORIZONTAL_ALIGNMENT_RIGHT); mv.add_child(status_lbl)
	var rev := UI.button("▶ REV ENGINE", 15); rev.pressed.connect(_rev); hdr.add_child(rev)
	var race_btn := UI.button("RACE THIS CAR ▶", 18, true); race_btn.pressed.connect(_race); hdr.add_child(race_btn)

	stage = Control.new()
	stage.custom_minimum_size = Vector2(0, 190)
	stage.clip_contents = true
	stage.draw.connect(_draw_stage)
	stage.resized.connect(_place_sprite)
	dv.add_child(stage)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(tabs)
	var perf := _tab(tabs, "Performance")
	var look := _tab(tabs, "Look")

	_opt(perf, "intake", "Intake", ["Stock", "Street (+2%)", "Race (+4%)"])
	_opt(perf, "exhaust", "Exhaust", ["Stock", "Street (+2%)", "Race (+4%)"])
	_check(perf, "turbo", "Turbo kit (+18 kg)")
	_slider(perf, "boost", "Boost (bar)", 0.2, 1.6, 0.05)
	_opt(perf, "tyres", "Tyres", ["Street", "Semi-slick", "Drag radial"])
	_opt(perf, "weight", "Weight reduction", ["Stock", "Stage 1 (−5%)", "Stage 2 (−10%)"])
	_opt(perf, "trans", "Transmission", ["Street (300 ms)", "Sport (210 ms)", "Race (120 ms)"])
	_spin(perf, "fd", "Final drive", 3.0, 5.0, 0.05)
	var gr := HBoxContainer.new()
	gr.add_child(UI.label("Gears", 14, UI.MUTED))
	for i in 6:
		var sb := SpinBox.new()
		sb.min_value = 0.5; sb.max_value = 5.0; sb.step = 0.01
		sb.custom_minimum_size = Vector2(84, 0)
		sb.value_changed.connect(func(_v): _changed())
		gr.add_child(sb)
		gear_boxes.append(sb)
	perf.add_child(gr)
	_spin(perf, "launch", "Launch RPM", 2000, 6500, 100)
	err_lbl = UI.label("", 14, UI.RED); perf.add_child(err_lbl)
	stats_lbl = UI.label("", 15, UI.TEXT); perf.add_child(stats_lbl)
	shift_lbl = UI.label("", 14, UI.MUTED); perf.add_child(shift_lbl)

	_color(look, "paint", "Paint")
	var fp := UI.button("Factory paint", 14); fp.pressed.connect(_factory_paint); look.add_child(fp)
	_opt(look, "rim", "Rim design", ["Stock", "Six-spoke", "Classic", "Split", "Mesh", "Disc"])
	_color(look, "rimColor", "Wheel finish")
	_check(look, "wide", "Wide-body kit")
	_check(look, "wing", "Rear wing")
	_check(look, "low", "Low stance")
	_check(look, "stripe", "Side stripe")
	_color(look, "stripeColor", "Stripe colour")

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	dv.add_child(bar)
	save_btn = UI.button("SAVE BUILD", 18, true); save_btn.pressed.connect(_save); bar.add_child(save_btn)
	var reset := UI.button("RESET TO STOCK", 16); reset.pressed.connect(_reset); bar.add_child(reset)
	var preset := UI.button("QUICK BUILD", 16); preset.pressed.connect(_preset); bar.add_child(preset)
	f.preset_btn = preset
	cost_lbl = UI.label("", 15, UI.TEXT)
	cost_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar.add_child(cost_lbl)
	_fill_list()


func open() -> void:
	_fill_list()
	_select(KM.car(KM.settings.player))


func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	tabs.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	return v


func _row(parent: Control, label: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := UI.label(label, 14, UI.MUTED)
	l.custom_minimum_size = Vector2(170, 0)
	h.add_child(l)
	parent.add_child(h)
	return h


func _opt(parent: Control, key: String, label: String, items: Array) -> void:
	var o := OptionButton.new()
	for it in items:
		o.add_item(it)
	o.item_selected.connect(func(_i): _changed())
	_row(parent, label).add_child(o)
	f[key] = o


func _check(parent: Control, key: String, label: String) -> void:
	var c := CheckBox.new()
	c.text = label
	c.toggled.connect(func(_b): _changed())
	parent.add_child(c)
	f[key] = c


func _slider(parent: Control, key: String, label: String, lo: float, hi: float, st: float) -> void:
	var h := _row(parent, label)
	var s := HSlider.new()
	s.min_value = lo; s.max_value = hi; s.step = st
	s.custom_minimum_size = Vector2(260, 24)
	var v := UI.label("", 14)
	s.value_changed.connect(func(x):
		v.text = "%.2f bar" % x
		_changed())
	h.add_child(s)
	h.add_child(v)
	f[key] = s


func _spin(parent: Control, key: String, label: String, lo: float, hi: float, st: float) -> void:
	var s := SpinBox.new()
	s.min_value = lo; s.max_value = hi; s.step = st
	s.value_changed.connect(func(_v): _changed())
	_row(parent, label).add_child(s)
	f[key] = s


func _color(parent: Control, key: String, label: String) -> void:
	var c := ColorPickerButton.new()
	c.custom_minimum_size = Vector2(90, 30)
	c.edit_alpha = false
	c.color_changed.connect(func(_c): _changed(key == "paint"))
	_row(parent, label).add_child(c)
	f[key] = c


func _fill_list() -> void:
	list.clear()
	_ids.clear()
	var term := search.text.strip_edges().to_lower()
	for c in KM.cars:
		var hay := ("%s %s %s %s" % [c.make, c.model, c.origin, c.drive]).to_lower()
		if term != "" and not hay.contains(term):
			continue
		var tex := load("res://art/full/%s.webp" % c.id) as Texture2D
		var ok := KM.car_allowed(c, int(KM.career.stage))
		var idx := list.add_item("%s %s%s\n%d hp · %d kg · %s%s" % [c.make, c.model, " •" if KM.is_tuned(c) else "", int(c.hp), int(c.kg), c.drive, "" if ok else " · over class"], tex)
		if not ok:
			list.set_item_custom_fg_color(idx, Color("#7d879a"))
		_ids.append(c.id)
		if not car.is_empty() and c.id == car.id:
			list.select(idx)


func _select(c: Dictionary) -> void:
	if not car.is_empty():
		drafts[car.id] = draft
	car = c
	draft = (drafts[c.id] as Dictionary).duplicate(true) if drafts.has(c.id) else KM.installed(c).duplicate(true)
	_write_form()
	_render(true)
	var i := _ids.find(c.id)
	if i >= 0:
		list.select(i)
		list.ensure_current_is_visible()


func _write_form() -> void:
	_building = true
	var b := draft
	f.intake.selected = int(b.intake)
	f.exhaust.selected = int(b.exhaust)
	f.turbo.button_pressed = b.turbo
	f.turbo.disabled = KMSim.factory_boost(car) > 0.0
	f.turbo.text = "Factory turbo" if f.turbo.disabled else "Turbo kit (+18 kg)"
	f.boost.value = b.boost
	f.tyres.selected = ["street", "semi", "drag"].find(b.tyres)
	f.weight.selected = int(b.weight)
	f.trans.selected = ["street", "sport", "race"].find(b.trans)
	f.fd.value = b.fd
	for i in 6:
		gear_boxes[i].value = b.gears[i]
	f.launch.value = b.launch
	var lk: Dictionary = b.look
	var M := KM.meta(car)
	f.paint.color = Color.html(lk.paint if lk.paint != null else M.paint)
	f.rim.selected = KMSim.RIMS.find(lk.rim)
	f.rimColor.color = Color.html(lk.rimColor)
	f.wide.button_pressed = lk.kit == "wide"
	f.wing.button_pressed = lk.wing
	f.low.button_pressed = lk.low
	f.stripe.button_pressed = lk.stripe
	f.stripeColor.color = Color.html(lk.stripeColor)
	f.preset_btn.disabled = not KMSim.PRESETS.has(car.id)
	_building = false


func _read_form(paint_touched: bool) -> void:
	var b := draft
	b.intake = f.intake.selected
	b.exhaust = f.exhaust.selected
	b.turbo = f.turbo.button_pressed
	b.boost = f.boost.value
	b.tyres = ["street", "semi", "drag"][maxi(0, f.tyres.selected)]
	b.weight = f.weight.selected
	b.trans = ["street", "sport", "race"][maxi(0, f.trans.selected)]
	b.fd = f.fd.value
	var gs := []
	for sb in gear_boxes:
		gs.append(sb.value)
	b.gears = gs
	b.launch = f.launch.value
	var lk: Dictionary = b.look
	if paint_touched:
		lk.paint = "#" + f.paint.color.to_html(false)
	lk.rim = KMSim.RIMS[maxi(0, f.rim.selected)]
	lk.rimColor = "#" + f.rimColor.color.to_html(false)
	lk.kit = "wide" if f.wide.button_pressed else "stock"
	lk.wing = f.wing.button_pressed
	lk.low = f.low.button_pressed
	lk.stripe = f.stripe.button_pressed
	lk.stripeColor = "#" + f.stripeColor.color.to_html(false)


func _changed(paint_touched: bool = false) -> void:
	if _building or car.is_empty():
		return
	_read_form(paint_touched)
	_render(false)


func _render(now: bool) -> void:
	var c := car
	make_lbl.text = "%s / %s · %s" % [c.origin, c.make, c.drive]
	name_lbl.text = c.model
	var fam: String = {"triple": "inline-3", "four": "inline-4", "boxer": "flat-4", "five": "inline-5", "six": "inline-6", "v6": "V6", "rotary": "twin-rotor rotary"}.get(c.voice.family, c.voice.family)
	voice_lbl.text = "Voice: %.1f L %s%s · redline %s rpm" % [c.voice.litres, fam, " turbo" if float(c.voice.boostBar) > 0.0 else "", UI.fmt_int(c.voice.redline)]
	status_lbl.text = "SAVED BUILD" if KM.is_tuned(c) else "STOCK"
	money_lbl.text = KM.money(int(KM.career.money))
	var st := int(KM.career.stage)
	class_lbl.text = ("✓ Eligible for " if KM.car_allowed(c, st) else "✕ Over the class of ") + KM.stage_title(st).to_lower().capitalize() + " (" + KM.stage_class(st).to_lower() + ")"
	class_lbl.add_theme_color_override("font_color", UI.GREEN if KM.car_allowed(c, st) else UI.RED)
	var cost := KM.build_cost(c, draft)
	var money := int(KM.career.money)
	if cost == 0:
		cost_lbl.text = "No new parts to buy · tuning is free"
		cost_lbl.add_theme_color_override("font_color", UI.MUTED)
		save_btn.text = "SAVE BUILD"
	elif cost <= money:
		cost_lbl.text = "New parts %s · balance after %s" % [KM.money(cost), KM.money(money - cost)]
		cost_lbl.add_theme_color_override("font_color", UI.TEXT)
		save_btn.text = "BUY %s & FIT" % KM.money(cost)
	else:
		cost_lbl.text = "New parts %s · you need %s more · win races to earn it" % [KM.money(cost), KM.money(cost - money)]
		cost_lbl.add_theme_color_override("font_color", UI.RED)
		save_btn.text = "NOT ENOUGH MONEY"
	save_btn.disabled = cost > money
	var gerr := KMSim.validate_gears(draft.gears)
	err_lbl.text = gerr
	if gerr == "":
		var run := KMSim.solo_run(c, draft)
		var spec: Dictionary = run.spec
		var sp: Dictionary = run.splits
		stats_lbl.text = "%d hp · %d kg · ideal run: 400 m %s s · 1,000 m %s s · trap %d km/h · wheelspin %.2f s" % [roundi(spec.hp), roundi(spec.mass), UI.fmt_t(sp.get("m400", -1.0)), UI.fmt_t(sp.get("m1000", -1.0)), roundi(run.finishSpeed), run.spin]
		var parts := []
		for i in 5:
			parts.append("%d→%d: %s rpm · %d km/h" % [i + 1, i + 2, UI.fmt_int(spec.shiftPoints[i]), roundi(spec.shiftSpeeds[i])])
		shift_lbl.text = "Shift points (limit %s rpm)\n%s" % [UI.fmt_int(spec.limit), "\n".join(parts)]
	else:
		stats_lbl.text = ""
		shift_lbl.text = ""
	_dirty_preview = true
	_preview_timer = 0.0 if now else 0.15


func _process(delta: float) -> void:
	if _dirty_preview:
		_preview_timer -= delta
		if _preview_timer <= 0.0:
			_dirty_preview = false
			_rebuild_sprite()
	if audition and audition_t >= 0.0:
		audition_t += delta
		var lim := float(car.voice.redline)
		var r := 900.0
		var thr := 0.0
		if audition_t < 0.4:
			r = 900.0
		elif audition_t < 1.6:
			r = lerpf(900.0, lim * 0.97, (audition_t - 0.4) / 1.2); thr = 1.0
		else:
			r = lerpf(lim * 0.97, 900.0, minf(1.0, (audition_t - 1.6) / 1.0))
		var bst := 0.0
		if draft.turbo and thr > 0.0:
			bst = float(draft.boost) * KMSim.boost_blend(r)
		audition.feed({"rpm": r, "throttle": thr, "boostBar": bst, "speedKmh": 0.0, "slip": 0.0})
		if audition_t > 3.2:
			audition.queue_free()
			audition = null
			audition_t = -1.0


func _rebuild_sprite() -> void:
	if sprite:
		sprite.queue_free()
	sprite = CarSprite.new()
	stage.add_child(sprite)
	sprite.setup(car, KMSim.normalize_build(car, draft).look)
	_place_sprite()


func _place_sprite() -> void:
	if sprite == null:
		return
	var W := stage.size.x
	var H := stage.size.y
	var ppm := minf(W * 0.8 / sprite.length_m, H * 0.75 / (float(sprite.M.h) / float(sprite.M.w) * sprite.length_m))
	sprite.fit(ppm)
	sprite.position = Vector2(W / 2.0 + sprite.length_m * ppm / 2.0, H - 18)
	stage.queue_redraw()


func _draw_stage() -> void:
	var W := stage.size.x
	var H := stage.size.y
	stage.draw_rect(Rect2(0, 0, W, H), Color("#142340"))
	for i in 12:
		stage.draw_line(Vector2(W * i / 12.0, 0), Vector2(W * i / 12.0, H), Color(1, 1, 1, 0.03))
	stage.draw_rect(Rect2(0, H - 18, W, 18), Color("#0b1326"))


func _factory_paint() -> void:
	draft.look.paint = null
	_write_form()
	_render(false)


func _save() -> void:
	var gerr := KMSim.validate_gears(draft.gears)
	if gerr != "":
		err_lbl.text = gerr
		return
	if not KM.buy_build(car, draft):
		err_lbl.text = "Not enough money for these parts yet."
		return
	draft = KM.installed(car).duplicate(true)
	drafts.erase(car.id)
	_render(false)
	_fill_list()
	# a short flash on the balance so the purchase is felt
	money_lbl.modulate = Color(1.6, 1.6, 1.6)
	create_tween().tween_property(money_lbl, "modulate", Color.WHITE, 0.5)


func _reset() -> void:
	KM.reset_build(car)
	drafts.erase(car.id)
	draft = KM.installed(car).duplicate(true)
	_write_form()
	_render(false)
	_fill_list()


func _preset() -> void:
	var p = KMSim.preset_build(car)
	if p == null:
		return
	draft = (p as Dictionary).duplicate(true)
	_write_form()
	_render(false)


func _race() -> void:
	if KMSim.validate_gears(draft.gears) == "" and JSON.stringify(KMSim.normalize_build(car, draft)) != JSON.stringify(KM.installed(car)):
		# fit the draft if it is paid for or affordable; otherwise race the build already fitted
		if KM.buy_build(car, draft):
			drafts.erase(car.id)
	KM.settings.player = car.id
	KM.save()
	go_race.emit()


func _rev() -> void:
	if audition:
		audition.queue_free()
	audition = EngineVoice.new()
	add_child(audition)
	audition.setup(car, 0.5, false)
	audition_t = 0.0
