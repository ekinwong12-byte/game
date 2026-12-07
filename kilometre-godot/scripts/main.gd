extends Control
## Root: switches between the race HUD and the garage, and hosts the settings panel.

var race_view: RaceView
var garage_view: GarageView
var settings_panel: PanelContainer
var p_opt: OptionButton
var fade_rect: ColorRect
var _fading := false
var d_opt: OptionButton
var auto_chk: CheckBox
var mute_chk: CheckBox
var vol: HSlider


func _ready() -> void:
	theme = UI.theme()
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	race_view = RaceView.new()
	add_child(race_view)
	garage_view = GarageView.new()
	garage_view.visible = false
	add_child(garage_view)
	race_view.open_garage.connect(show_garage)
	race_view.open_settings.connect(_open_settings)
	garage_view.go_race.connect(show_race)
	_build_settings()
	# full-screen fade between the garage and the race, above everything
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	fade_rect = ColorRect.new()
	fade_rect.color = Color(UI.BG, 0.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(fade_rect)
	race_view.new_race()
	fade_rect.color.a = 1.0
	create_tween().tween_property(fade_rect, "color:a", 0.0, 0.6)


## Fade out, swap screens, fade in.
func _transition(work: Callable) -> void:
	if _fading:
		return
	_fading = true
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(work)
	tw.tween_interval(0.05)
	tw.tween_property(fade_rect, "color:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fading = false)


func show_garage() -> void:
	if race_view.screen == "live" and not race_view.paused:
		race_view.toggle_pause()
	_transition(func():
		race_view._stop_voices()
		race_view.visible = false
		garage_view.visible = true
		garage_view.open())


func show_race() -> void:
	_transition(func():
		garage_view.visible = false
		race_view.visible = true
		race_view.new_race())


func _build_settings() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.visible = false
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.custom_minimum_size = Vector2(560, 0)
	add_child(settings_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	settings_panel.add_child(v)
	v.add_child(UI.label("RACE SETTINGS", 24, UI.AMBER))
	p_opt = _car_opt(v, "Your car")
	v.add_child(UI.label("Three CPU cars are picked at random for every race. Stages set their class and skill.", 13, UI.MUTED))
	d_opt = OptionButton.new()
	for k in ["easy", "medium", "hard"]:
		d_opt.add_item(KMSim.DIFFICULTY[k].name)
	_row(v, "Free-race CPU skill", d_opt)
	auto_chk = CheckBox.new(); auto_chk.text = "Auto-shift up (you still launch and hold the gas)"; v.add_child(auto_chk)
	mute_chk = CheckBox.new(); mute_chk.text = "Mute engine sound"; v.add_child(mute_chk)
	vol = HSlider.new(); vol.min_value = 0; vol.max_value = 100; vol.step = 1; vol.custom_minimum_size = Vector2(260, 24)
	_row(v, "Volume", vol)
	var fs := UI.button("Fullscreen landscape", 16)
	fs.pressed.connect(func():
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN))
	v.add_child(fs)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 10)
	v.add_child(bar)
	var cancel := UI.button("CANCEL", 16); cancel.pressed.connect(func(): settings_panel.visible = false); bar.add_child(cancel)
	var ok := UI.button("APPLY · NEW RACE", 18, true); ok.pressed.connect(_apply_settings); bar.add_child(ok)


func _car_opt(parent: Control, label: String) -> OptionButton:
	var o := OptionButton.new()
	for c in KM.cars:
		o.add_item(KM.car_name(c))
	o.fit_to_longest_item = false
	o.custom_minimum_size = Vector2(320, 0)
	_row(parent, label, o)
	return o


func _row(parent: Control, label: String, c: Control) -> void:
	var h := HBoxContainer.new()
	var l := UI.label(label, 14, UI.MUTED)
	l.custom_minimum_size = Vector2(160, 0)
	h.add_child(l)
	h.add_child(c)
	parent.add_child(h)


func _open_settings() -> void:
	var ids := KM.cars.map(func(c): return c.id)
	p_opt.selected = ids.find(KM.settings.player)
	d_opt.selected = ["easy", "medium", "hard"].find(KM.settings.difficulty)
	auto_chk.button_pressed = KM.settings.autoShift
	mute_chk.button_pressed = KM.settings.muted
	vol.value = roundi(float(KM.settings.volume) * 100.0)
	if race_view.screen == "live" and not race_view.paused:
		race_view.toggle_pause()
	settings_panel.visible = true
	settings_panel.position = (size - settings_panel.get_combined_minimum_size()) / 2.0


func _apply_settings() -> void:
	KM.settings.player = KM.cars[maxi(0, p_opt.selected)].id
	KM.settings.difficulty = ["easy", "medium", "hard"][maxi(0, d_opt.selected)]
	KM.settings.autoShift = auto_chk.button_pressed
	KM.settings.muted = mute_chk.button_pressed
	KM.settings.volume = vol.value / 100.0
	KM.save()
	settings_panel.visible = false
	race_view.new_race()
