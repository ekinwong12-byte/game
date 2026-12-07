class_name RaceView
extends Control
## The race: LAUNCH -> LIVE RACE -> PHOTO FINISH / REPLAY -> RESULTS, on one landscape HUD.
## Four cars: you (nearest lane) and three random CPU cars picked for the current stage.
## Physics runs at a fixed 1/120 s (KMSim); drawing interpolates between ticks.

signal open_garage
signal open_settings

const LANE_COLORS := [Color("#ffb81c"), Color("#3f8cff"), Color("#2ed3c6"), Color("#ff5fa2")]

var race: KMSim.Race
var cars: Array = []          # car per lane, lane 0 = you
var stage_i := 1
var allowed := true
var sim_time := 0.0
var paused := false
var screen := ""
var rec: Array = []           # [t, [snapshot per lane]] per tick after the first launch
var alpha := 0.0
var done_timer := -1.0
var gas_held := false
var awarded := false
var award_info := {}
var _fading := false

# audio
var voices: Array = []
var amber_sent := [false, false, false]
var green_sent := false
var launch_sent: Array = []
var gear_seen: Array = []

# replay
var replay_mode := "photo"    # "photo": the last metres in slow motion; "full": launch to finish
var replay_t := 0.0
var replay_playing := false
var replay_rate := 1.0
var replay_range := Vector2.ZERO
var cam_lane := -1            # replay camera: lane index, or -1 = follow the leader
var crossings: Array = []     # sim time each car crossed 1,000 m (INF until it does)

# nodes
var title_lbl: Label
var stage_lbl: Label
var money_lbl: Label
var time_lbl: Label
var head: PanelContainer
var standings: PanelContainer
var rows: Array = []
var rail: Control
var track: TrackView
var countdown: Label
var lc_chip: Label
var cross_lbl: Label
var pause_veil: Label
var notice: PanelContainer
var notice_lbl: Label
var notice_btn: Button
var cluster: PanelContainer
var rpm_dial: Dial
var spd_dial: Dial
var boost_dial: Dial
var gear_cap: Label
var gear_lbl: Label
var sensor_lbl: Label
var cue_lbl: Label
var gas_pad: PadButton
var up_pad: PadButton
var down_pad: PadButton
var pause_btn: Button
var restart_btn: Button
var skip_btn: Button
var photo_bar: PanelContainer
var play_btn: Button
var scrub: HSlider
var rate_btn: Button
var cam_btn: Button
var replay_clock: Label
var results_panel: PanelContainer
var cards_box: VBoxContainer
var result_title: Label
var earn_lbl: Label
var next_btn: Button
var stage_panel: PanelContainer
var stage_list: VBoxContainer
var stage_money: Label
var veil: ColorRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()


# ================================================================ UI construction
func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# ---- header: title, stage, money, race buttons
	head = PanelContainer.new()
	add_child(head)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	head.add_child(hb)
	hb.add_child(UI.label("KILOMETRE ///", 24, UI.AMBER))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(tv)
	title_lbl = UI.label("LAUNCH", 22)
	tv.add_child(title_lbl)
	stage_lbl = UI.label("", 12, UI.MUTED)
	stage_lbl.clip_text = true          # the header must still fit 1280 px with all its buttons
	stage_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(stage_lbl)
	money_lbl = UI.label("", 20, UI.GREEN)
	hb.add_child(money_lbl)
	time_lbl = UI.label("", 16, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	time_lbl.custom_minimum_size = Vector2(84, 0)
	hb.add_child(time_lbl)
	var st_btn := UI.button("STAGES", 15)
	st_btn.pressed.connect(open_stages)
	hb.add_child(st_btn)
	pause_btn = UI.button("PAUSE", 15); pause_btn.pressed.connect(toggle_pause); hb.add_child(pause_btn)
	restart_btn = UI.button("RESTART", 15); restart_btn.pressed.connect(func(): _fade(new_race)); hb.add_child(restart_btn)
	skip_btn = UI.button("SKIP", 15); skip_btn.pressed.connect(_skip); hb.add_child(skip_btn)
	var g_btn := UI.button("GARAGE", 15)
	g_btn.pressed.connect(func(): open_garage.emit())
	hb.add_child(g_btn)
	var s_btn := UI.button("⚙", 17)
	s_btn.tooltip_text = "Settings"
	s_btn.pressed.connect(func(): open_settings.emit())
	hb.add_child(s_btn)

	# ---- track (with its overlays)
	track = TrackView.new()
	track.view = self
	track.clip_contents = true
	add_child(track)
	countdown = UI.label("", 96, UI.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	countdown.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	countdown.add_theme_constant_override("outline_size", 10)
	countdown.pivot_offset = Vector2(200, 60)
	track.add_child(countdown)
	lc_chip = UI.label("", 16, UI.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	lc_chip.add_theme_stylebox_override("normal", UI.box(Color(0.03, 0.05, 0.1, 0.85), UI.AMBER, 6, 6))
	track.add_child(lc_chip)
	cross_lbl = UI.label("", 18, Color("#141006"), HORIZONTAL_ALIGNMENT_CENTER)
	cross_lbl.add_theme_stylebox_override("normal", UI.box(UI.AMBER, Color("#ffd36b"), 6, 6))
	cross_lbl.visible = false
	track.add_child(cross_lbl)
	pause_veil = UI.label("PAUSED · P to resume", 34, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	pause_veil.add_theme_stylebox_override("normal", UI.box(Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), 0))
	pause_veil.visible = false
	track.add_child(pause_veil)
	notice = PanelContainer.new()
	notice.add_theme_stylebox_override("panel", UI.box(Color(0.02, 0.04, 0.09, 0.94), UI.RED, 10, 14))
	notice.visible = false
	track.add_child(notice)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 10)
	notice.add_child(nv)
	notice_lbl = UI.label("", 18, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	notice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nv.add_child(notice_lbl)
	var nb := HBoxContainer.new()
	nb.alignment = BoxContainer.ALIGNMENT_CENTER
	nb.add_theme_constant_override("separation", 10)
	nv.add_child(nb)
	notice_btn = UI.button("", 17, true)
	notice_btn.pressed.connect(_use_suggested_car)
	nb.add_child(notice_btn)
	var pick := UI.button("PICK IN GARAGE", 16); pick.pressed.connect(func(): open_garage.emit()); nb.add_child(pick)
	var stg := UI.button("STAGES", 16); stg.pressed.connect(open_stages); nb.add_child(stg)

	# ---- standings overlay (top of the track): four rows in two columns + the 1 km rail
	standings = PanelContainer.new()
	standings.add_theme_stylebox_override("panel", UI.box(Color(0.03, 0.06, 0.12, 0.82), UI.LINE, 8, 6))
	standings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(standings)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	standings.add_child(sv)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	sv.add_child(grid)
	for i in KM.BOTS + 1:
		var r := _row_box()
		r.box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(r.box)
		rows.append(r)
	var rv := RailView.new()
	rv.view = self
	rail = rv
	rail.custom_minimum_size = Vector2(0, 22)
	sv.add_child(rail)

	# ---- cluster: big gauges, gear, and the GAS / SHIFT pads
	cluster = PanelContainer.new()
	add_child(cluster)
	var cl := Control.new()
	cluster.add_child(cl)
	rpm_dial = Dial.new(); cl.add_child(rpm_dial)
	spd_dial = Dial.new(); cl.add_child(spd_dial)
	boost_dial = Dial.new(); cl.add_child(boost_dial)
	gear_cap = UI.label("GEAR", 14, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER); cl.add_child(gear_cap)
	gear_lbl = UI.label("N", 80, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	gear_lbl.add_theme_stylebox_override("normal", UI.box(Color("#05080f"), UI.LINE, 10, 0))
	cl.add_child(gear_lbl)
	sensor_lbl = UI.label("", 14, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER); cl.add_child(sensor_lbl)
	cue_lbl = UI.label("", 16, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	cue_lbl.add_theme_stylebox_override("normal", UI.box(UI.PANEL2, UI.LINE, 6, 6))
	cl.add_child(cue_lbl)
	down_pad = PadButton.new(); down_pad.look = PadButton.Look.PLAIN; cl.add_child(down_pad)
	down_pad.down.connect(_downshift)
	up_pad = PadButton.new(); up_pad.look = PadButton.Look.AMBER; cl.add_child(up_pad)
	up_pad.down.connect(_upshift)
	gas_pad = PadButton.new(); gas_pad.look = PadButton.Look.PEDAL; gas_pad.set_text("GAS"); cl.add_child(gas_pad)
	gas_pad.down.connect(func(): _gas(true))
	gas_pad.up.connect(func(): _gas(false))

	# ---- replay controls
	photo_bar = PanelContainer.new()
	add_child(photo_bar)
	var pb := HBoxContainer.new()
	pb.add_theme_constant_override("separation", 10)
	photo_bar.add_child(pb)
	play_btn = UI.button("▶ PLAY", 18); play_btn.custom_minimum_size = Vector2(120, 56); play_btn.pressed.connect(_replay_toggle); pb.add_child(play_btn)
	var jb := UI.button("⏭ FINISH", 16); jb.custom_minimum_size = Vector2(110, 56); jb.pressed.connect(_jump_crossing); pb.add_child(jb)
	scrub = HSlider.new(); scrub.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scrub.step = 0.0; scrub.custom_minimum_size = Vector2(0, 56)
	scrub.value_changed.connect(_on_scrub)
	pb.add_child(scrub)
	replay_clock = UI.label("0.000 s", 18, UI.TEXT); replay_clock.custom_minimum_size = Vector2(100, 0); pb.add_child(replay_clock)
	rate_btn = UI.button("0.5×", 18); rate_btn.custom_minimum_size = Vector2(70, 56); rate_btn.pressed.connect(_toggle_rate); pb.add_child(rate_btn)
	cam_btn = UI.button("CAM: LEADER", 15); cam_btn.custom_minimum_size = Vector2(170, 56); cam_btn.pressed.connect(_cycle_cam); pb.add_child(cam_btn)
	var rb := UI.button("RESULTS ▶", 20, true); rb.custom_minimum_size = Vector2(150, 56); rb.pressed.connect(func(): _fade(show_results)); pb.add_child(rb)

	# ---- results
	results_panel = PanelContainer.new()
	add_child(results_panel)
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 16)
	results_panel.add_child(rh)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.add_child(left)
	result_title = UI.label("", 28, UI.AMBER)
	left.add_child(result_title)
	earn_lbl = UI.label("", 18, UI.GREEN)
	left.add_child(earn_lbl)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	cards_box = VBoxContainer.new()
	cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_box.add_theme_constant_override("separation", 8)
	scroll.add_child(cards_box)
	var acts := VBoxContainer.new()
	acts.alignment = BoxContainer.ALIGNMENT_END
	acts.add_theme_constant_override("separation", 10)
	acts.custom_minimum_size = Vector2(230, 0)
	rh.add_child(acts)
	var fr := UI.button("▶ FULL REPLAY", 18); fr.custom_minimum_size = Vector2(0, 52); fr.pressed.connect(func(): _fade(show_full_replay)); acts.add_child(fr)
	var rp := UI.button("PHOTO FINISH", 16); rp.custom_minimum_size = Vector2(0, 48); rp.pressed.connect(func(): _fade(show_photo)); acts.add_child(rp)
	var ga := UI.button("GARAGE · UPGRADES", 18); ga.custom_minimum_size = Vector2(0, 60); ga.pressed.connect(func(): open_garage.emit()); acts.add_child(ga)
	var rm := UI.button("RACE AGAIN", 20); rm.custom_minimum_size = Vector2(0, 60); rm.pressed.connect(func(): _fade(new_race)); acts.add_child(rm)
	next_btn = UI.button("NEXT STAGE ▶", 24, true); next_btn.custom_minimum_size = Vector2(0, 84); next_btn.pressed.connect(_next_stage); acts.add_child(next_btn)

	# ---- stage select
	stage_panel = PanelContainer.new()
	stage_panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, UI.AMBER, 12, 16))
	stage_panel.visible = false
	add_child(stage_panel)
	var spv := VBoxContainer.new()
	spv.add_theme_constant_override("separation", 8)
	stage_panel.add_child(spv)
	var sph := HBoxContainer.new()
	spv.add_child(sph)
	var spt := UI.label("SELECT STAGE", 26, UI.AMBER)
	spt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sph.add_child(spt)
	stage_money = UI.label("", 20, UI.GREEN)
	sph.add_child(stage_money)
	spv.add_child(UI.label("Win a stage to unlock the next. Prize: 100% for 1st, 50% 2nd, 25% 3rd, 10% 4th. Spend it on parts in the garage.", 13, UI.MUTED))
	var sps := ScrollContainer.new()
	sps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sps.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	spv.add_child(sps)
	stage_list = VBoxContainer.new()
	stage_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_list.add_theme_constant_override("separation", 6)
	sps.add_child(stage_list)
	var close := UI.button("CLOSE", 16)
	close.pressed.connect(func(): stage_panel.visible = false)
	spv.add_child(close)

	# ---- fade veil for smooth screen changes (always on top, never blocks input)
	veil = ColorRect.new()
	veil.color = Color(UI.BG, 0.0)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)


func _row_box() -> Dictionary:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UI.box(UI.PANEL2, Color(0, 0, 0, 0), 6, 3))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	box.add_child(h)
	var pos := UI.label("", 16, Color("#141006"), HORIZONTAL_ALIGNMENT_CENTER)
	pos.custom_minimum_size = Vector2(40, 0)
	var nm := UI.label("", 16, UI.TEXT)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	var who := UI.label("", 12, UI.MUTED)
	var spd := UI.label("0", 16, UI.AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	spd.custom_minimum_size = Vector2(44, 0)
	var gap := UI.label("", 16, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	gap.custom_minimum_size = Vector2(100, 0)
	for c in [pos, nm, who, spd, gap]:
		h.add_child(c)
	return {"box": box, "pos": pos, "name": nm, "who": who, "spd": spd, "gap": gap}


func _layout() -> void:
	# fill the window even if the parent has not sized us yet
	var vp := get_viewport_rect().size
	if size.x < 10.0 or size.y < 10.0:
		size = vp
	var W := size.x
	var H := size.y
	var m := 10.0
	UI.place(head, m, m, W - 2 * m, 54)
	var top := 70.0
	var cluster_h := clampf(H * 0.36, 240.0, 320.0)
	UI.place(results_panel, m, top, W - 2 * m, H - top - m)
	if screen == "photo":
		UI.place(track, m, top, W - 2 * m, H - top - 96 - 2 * m)
	else:
		UI.place(track, m, top, W - 2 * m, H - top - cluster_h - 2 * m)
	var st_h := standings.get_combined_minimum_size().y
	UI.place(standings, m + 8, top + 8, W - 2 * m - 16, st_h)
	UI.place(cluster, m, H - cluster_h - m, W - 2 * m, cluster_h)
	UI.place(photo_bar, m, H - 86 - m, W - 2 * m, 86)
	var sp_w := minf(820.0, W - 40.0)
	UI.place(stage_panel, (W - sp_w) / 2.0, 40, sp_w, H - 80)
	veil.position = Vector2.ZERO
	veil.size = Vector2(W, H)
	# track overlays
	var tw := track.size.x
	var th := track.size.y
	countdown.size = Vector2(400, 120)
	countdown.position = Vector2((tw - 400) / 2.0, th * 0.42 - 60)
	lc_chip.size = Vector2(minf(720, tw - 20), 34)
	lc_chip.position = Vector2((tw - lc_chip.size.x) / 2, th - 46)
	cross_lbl.size = Vector2(460, 36); cross_lbl.position = Vector2((tw - 460) / 2, st_h + 16)
	pause_veil.position = Vector2.ZERO; pause_veil.size = track.size
	var nw := minf(760.0, tw - 40.0)
	notice.size = Vector2(nw, 0)
	notice.size = Vector2(nw, notice.get_combined_minimum_size().y)
	notice.position = Vector2((tw - nw) / 2.0, maxf(st_h + 16.0, (th - notice.size.y) / 2.0))
	# cluster interior
	var cw := W - 2 * m - 16
	var ch := cluster_h - 16
	var dial := minf(ch, cw * 0.21)
	var x := 0.0
	UI.place(rpm_dial, x, (ch - dial) / 2, dial, dial); x += dial + 10
	UI.place(spd_dial, x, (ch - dial) / 2, dial, dial); x += dial + 14
	var mid_w := clampf(cw * 0.18, 200.0, 280.0)
	var half := mid_w * 0.5
	UI.place(gear_cap, x, 0, half, 18)
	UI.place(gear_lbl, x, 20, half - 6, ch - 20 - 34 - 30 - 8)
	var bd := minf(half, ch * 0.55)
	UI.place(boost_dial, x + half + (half - bd) / 2.0, 4, bd, bd)
	UI.place(sensor_lbl, x, ch - 34 - 30, mid_w, 26)
	UI.place(cue_lbl, x, ch - 34, mid_w, 34)
	x += mid_w + 14
	var aw := cw - x
	var gas_w := clampf(aw * 0.28, 110.0, 180.0)
	var down_w := clampf(aw * 0.25, 100.0, 160.0)
	var up_w := aw - gas_w - down_w - 20
	UI.place(down_pad, x, ch * 0.32, down_w, ch * 0.68)
	UI.place(up_pad, x + down_w + 10, 0, up_w, ch)
	UI.place(gas_pad, x + down_w + up_w + 20, 0, gas_w, ch)


## Fade to the background colour, run `work`, fade back in.
func _fade(work: Callable) -> void:
	if _fading:
		work.call()
		return
	_fading = true
	var tw := create_tween()
	tw.tween_property(veil, "color:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(work)
	tw.tween_property(veil, "color:a", 0.0, 0.32).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): _fading = false)


func set_screen(s: String) -> void:
	screen = s
	var titles := {"launch": "LAUNCH", "live": "LIVE RACE", "photo": "PHOTO FINISH" if replay_mode == "photo" else "REPLAY", "results": "RESULTS"}
	title_lbl.text = titles[s]
	cluster.visible = s == "launch" or s == "live"
	photo_bar.visible = s == "photo"
	results_panel.visible = s == "results"
	track.visible = s != "results"
	standings.visible = s != "results"
	lc_chip.visible = s == "launch"
	countdown.visible = s == "launch" or s == "live"
	notice.visible = s == "launch" and not allowed
	if s != "photo":
		cross_lbl.visible = false
	if s != "launch" and s != "live":
		_release_pads()
	_layout()


# ================================================================ race lifecycle
func new_race() -> void:
	_stop_voices()
	stage_panel.visible = false
	stage_i = int(KM.career.stage)
	var p_car: Dictionary = KM.car(KM.settings.player)
	allowed = KM.car_allowed(p_car, stage_i)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var bots: Array = KM.pick_bots(stage_i, p_car.id, rng)
	cars = [p_car]
	var looks := [KM.installed(p_car).look]
	for b in bots:
		cars.append(b.car)
		looks.append((b.build as Dictionary).look)
	race = KMSim.Race.new({
		"seed": rng.randi(), "difficulty": KM.settings.difficulty, "autoShift": KM.settings.autoShift,
		"player": {"car": p_car, "build": KM.installed(p_car)},
		"bots": bots,
	})
	var n := cars.size()
	sim_time = 0.0
	paused = false
	pause_veil.visible = false
	pause_btn.text = "PAUSE"
	rec.clear()
	done_timer = -1.0
	gas_held = false
	awarded = false
	award_info = {}
	amber_sent = [false, false, false]
	green_sent = false
	launch_sent = []
	gear_seen = []
	crossings = []
	for i in n:
		launch_sent.append(false)
		gear_seen.append(1)
		crossings.append(INF)
	replay_mode = "photo"
	track.mount_cars(cars, looks)
	_build_dials(race.player.spec)
	stage_lbl.text = "%s · %s%s" % [KM.stage_title(stage_i), KM.stage_class(stage_i), ("" if stage_i == 0 else " · 1ST PRIZE " + KM.money(KM.prize(stage_i, 1)))]
	money_lbl.text = KM.money(int(KM.career.money))
	if not allowed:
		var sug := _suggested_car()
		notice_lbl.text = "Your %s has %d hp stock. %s is for cars with %s.\nPick a car that fits the class, or choose another stage." % [KM.car_name(p_car), int(p_car.hp), KM.stage_title(stage_i), KM.stage_class(stage_i).to_lower()]
		notice_btn.text = "RACE WITH %s" % String(sug.model).to_upper() if not sug.is_empty() else ""
		notice_btn.visible = not sug.is_empty()
	set_screen("launch")
	_update_hud()
	track.queue_redraw()
	if allowed:
		_start_voices()


## A car that fits the stage class: your most-tuned eligible car, else the strongest eligible one.
func _suggested_car() -> Dictionary:
	var best := {}
	var best_score := -1.0
	for c in KM.cars:
		if not KM.car_allowed(c, stage_i):
			continue
		var score := float(c.hp) + (1000.0 if KM.is_tuned(c) else 0.0)
		if score > best_score:
			best_score = score
			best = c
	return best


func _use_suggested_car() -> void:
	var c := _suggested_car()
	if c.is_empty():
		return
	KM.settings.player = c.id
	KM.save()
	_fade(new_race)


func _next_stage() -> void:
	var nxt := stage_i + 1
	if nxt <= int(KM.career.unlocked) and nxt < KM.STAGES.size():
		KM.career.stage = nxt
		KM.save()
	_fade(new_race)


func open_stages() -> void:
	if screen == "live" and not paused:
		toggle_pause()
	for ch in stage_list.get_children():
		ch.queue_free()
	stage_money.text = KM.money(int(KM.career.money))
	for i in KM.STAGES.size():
		var locked := i > int(KM.career.unlocked)
		var best := int(KM.career.best.get(str(i), 0))
		var info: String = KM.stage_title(i)
		var detail: String = KM.stage_class(i)
		if i > 0:
			detail += " · 1st " + KM.money(KM.prize(i, 1)) + " · CPU " + String(KM.stage_info(i).diff).to_upper()
		else:
			detail += " · no prize money"
		if best > 0:
			detail += " · BEST P%d" % best
		var b := UI.button(("🔒 " if locked else ("▶ " if i == stage_i else "")) + info + "\n" + detail, 15, i == stage_i and not locked)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 54)
		b.disabled = locked
		var idx := i
		b.pressed.connect(func():
			KM.career.stage = idx
			KM.save()
			stage_panel.visible = false
			_fade(new_race))
		stage_list.add_child(b)
	stage_panel.visible = true
	stage_panel.modulate.a = 0.0
	create_tween().tween_property(stage_panel, "modulate:a", 1.0, 0.2)


func _build_dials(spec: Dictionary) -> void:
	var lim: float = spec.limit
	var rmax := ceilf(lim / 1000.0 + 0.3)
	rpm_dial.configure({"min": 0.0, "max": rmax, "major": 1.0, "minor": 0.5, "red": snappedf(lim / 1000.0 - 0.25, 0.5), "label": "RPM", "sub": "×1000"})
	var top: float = spec.gearSpeeds[5]
	var smax := clampf(ceilf(top / 40.0) * 40.0, 180.0, 360.0)
	spd_dial.configure({"min": 0.0, "max": smax, "major": 40.0 if smax <= 280.0 else 60.0, "minor": 20.0, "label": "KM/H"})
	var bmax := maxf(1.0, ceilf(float(spec.boost) * 2.0) / 2.0 + 0.5)
	boost_dial.configure({"min": -1.0, "max": bmax, "major": 0.5, "minor": 0.25, "label": "BOOST", "readout": false, "mini": true})


func _skip() -> void:
	if race == null or race.phase == "pre" or race.phase == "done" or not race.player.launched:
		return
	# finish the race instantly: everybody's run is simulated, yours auto-shifts on full throttle
	race.player.auto_shift = true
	race.player.gas = true
	while race.phase != "done" and race.t() < 200.0:
		_tick()
	sim_time = race.t()


func toggle_pause() -> void:
	if screen != "launch" and screen != "live":
		return
	paused = not paused
	pause_veil.visible = paused
	pause_btn.text = "RESUME" if paused else "PAUSE"
	if paused:
		race.apply_input({"type": "cancel", "t": race.t()})
		_release_pads()
	for v in voices:
		v.stream_paused = paused


func _release_pads() -> void:
	gas_held = false
	for p in [gas_pad, up_pad, down_pad]:
		if p:
			p.reset()


# ================================================================ input
func _can_drive() -> bool:
	return race != null and allowed and not paused and race.phase != "done" and (screen == "launch" or screen == "live")


func _gas(on: bool) -> void:
	if on:
		if not _can_drive() or gas_held:
			return
		gas_held = true
		race.input("gas", race.t())
	else:
		if not gas_held:
			return
		gas_held = false
		if race:
			race.input("lift", race.t())


func _upshift() -> void:
	if _can_drive():
		race.input("upshift", race.t())


func _downshift() -> void:
	if _can_drive():
		race.input("downshift", race.t())


func _unhandled_input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var k := ev as InputEventKey
	if k != null and k.pressed and not k.echo:
		if k.keycode == KEY_P or k.keycode == KEY_ESCAPE:
			if stage_panel.visible:
				stage_panel.visible = false
			else:
				toggle_pause()
			get_viewport().set_input_as_handled()
			return
		if k.keycode == KEY_R:
			_fade(new_race)
			get_viewport().set_input_as_handled()
			return
		if screen == "photo" and (k.keycode == KEY_LEFT or k.keycode == KEY_RIGHT):
			replay_playing = false
			play_btn.text = "▶ PLAY"
			_replay_seek(replay_t + (KMSim.DT if k.keycode == KEY_RIGHT else -KMSim.DT))
			get_viewport().set_input_as_handled()
			return
	if ev.is_action_pressed("shift_up", false):
		if screen == "photo":
			_replay_toggle()
		else:
			_upshift()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("shift_down", false):
		_downshift()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("gas", false):
		_gas(true)
		get_viewport().set_input_as_handled()
	elif ev.is_action_released("gas"):
		_gas(false)
		get_viewport().set_input_as_handled()


func _jump_crossing() -> void:
	replay_playing = false
	play_btn.text = "▶ PLAY"
	_replay_seek(crossings.min() - 0.02)


func _on_scrub(v: float) -> void:
	if not replay_playing:
		_replay_seek(v)


# ================================================================ frame loop
func _process(delta: float) -> void:
	if race == null:
		return
	if screen == "photo":
		_replay_process(delta)
		rail.queue_redraw()
		return
	if screen == "results":
		return
	if not paused and allowed:
		sim_time += minf(delta, 0.1)
		var n := 0
		while (race.tick + 1) * KMSim.DT <= sim_time + 1e-9 and n < 60:
			_tick(); n += 1
		alpha = clampf((sim_time - race.t()) / KMSim.DT, 0.0, 1.0)
		if race.phase == "done":
			# stay on the track while the player's car brakes and drops down the gears (watch the
			# gear readout count down), then a short hold; capped so a slow stop never stalls the flow
			if done_timer < 0.0:
				done_timer = 9.0
			done_timer -= delta
			var pl: KMSim.Lane = race.player
			if (pl.dns or pl.gear <= 1 or pl.v < 2.0) and done_timer > 1.2:
				done_timer = 1.2
			if done_timer <= 0.0 and not _fading:
				done_timer = 999.0
				_fade(show_photo)
	_feed_voices()
	_update_hud()
	track.queue_redraw()
	rail.queue_redraw()


func _tick() -> void:
	race.step()
	var any := false
	for l in race.lanes:
		if l.launched:
			any = true
	if any:
		rec.append([race.t(), race.snapshots()])
	for i in race.lanes.size():
		var l: KMSim.Lane = race.lanes[i]
		if l.splits.has("m1000") and is_inf(crossings[i]):
			crossings[i] = l.launch_t + float(l.splits.m1000)


func pose(i: int) -> Dictionary:
	# interpolated snapshot for drawing
	var l: KMSim.Lane = race.lanes[i]
	var a: Dictionary = race.prev[i]
	var b: Dictionary = l.snapshot()
	var out := {}
	for k in b.keys():
		out[k] = lerpf(a[k], b[k], alpha)
	return out


## Lane indices in race order: finishers by crossing time, then the rest by distance.
func race_order() -> Array:
	var order := range(race.lanes.size())
	order.sort_custom(func(a, b):
		var ca: float = crossings[a]
		var cb: float = crossings[b]
		if ca != cb:
			return ca < cb
		var xa: float = race.lanes[a].x
		var xb: float = race.lanes[b].x
		if xa != xb:
			return xa > xb
		return a < b)
	return order


func lane_name(i: int) -> String:
	return "YOU" if i == 0 else String(cars[i].model)


func _update_hud() -> void:
	var p := race.player
	var t := race.t()
	var tree := race.tree
	if screen == "launch" and (p.launched or race.phase == "racing"):
		set_screen("live")
	money_lbl.text = KM.money(int(KM.career.money))
	# countdown 3 · 2 · 1 · GO over the track, each number pops in
	var cd := ""
	if not tree.is_empty():
		if t < tree.green:
			var lit := 0
			for i in 3:
				if t >= tree.amber[i]:
					lit = i + 1
			cd = ["", "3", "2", "1"][lit]
		elif t < tree.green + 0.7:
			cd = "GO"
	if cd != countdown.text:
		countdown.text = cd
		if cd != "":
			countdown.scale = Vector2(1.5, 1.5)
			countdown.modulate.a = 0.3
			var tw := create_tween().set_parallel()
			tw.tween_property(countdown, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(countdown, "modulate:a", 1.0, 0.15)
	countdown.add_theme_color_override("font_color", UI.GREEN if cd == "GO" else UI.AMBER)
	# launch-control chip
	var target := int(p.launch_target)
	if race.phase == "pre":
		lc_chip.text = "HOLD GAS TO STAGE  ·  pedal / W / ↑"
	elif not p.launched:
		lc_chip.text = "LAUNCH CONTROL %s RPM · %s" % [UI.fmt_int(target), "REVS SET · LAUNCH ON GREEN (SHIFT ▲ / SPACE)" if p.held else "HOLD GAS TO BUILD REVS"]
	# standings
	var order := race_order()
	for rank in order.size():
		var i: int = order[rank]
		var r: Dictionary = rows[rank]
		var l: KMSim.Lane = race.lanes[i]
		var c: Dictionary = cars[i]
		r.pos.text = "P%d" % (rank + 1)
		r.pos.add_theme_stylebox_override("normal", UI.box(LANE_COLORS[i % LANE_COLORS.size()], Color(0, 0, 0, 0), 4, 2))
		r.name.text = KM.car_name(c).to_upper()
		r.who.text = "YOU" if i == 0 else "CPU · " + String(KMSim.DIFFICULTY[l.ai.difficulty].name).to_upper()
		r.spd.text = str(roundi(l.v * 3.6))
		r.box.add_theme_stylebox_override("panel", UI.box(Color("#2b2410") if i == 0 else UI.PANEL2, UI.AMBER if i == 0 else Color(0, 0, 0, 0), 6, 3))
		r.gap.text = _grid_status(l) if screen == "launch" else _gap_text(i, rank, order[0])
	# gauges
	var ps := pose(0)
	var sp := p.shift_point()
	var shift_now: bool = p.launched and not p.finished and p.gear < 6 and p.rpm >= sp - 150.0 and p.shift_t == 0.0
	rpm_dial.set_value(ps.rpm / 1000.0, UI.fmt_int(ps.rpm), p.cut, shift_now)
	spd_dial.set_value(ps.v * 3.6, str(roundi(ps.v * 3.6)))
	boost_dial.set_value(ps.boost if p.spec.turbo else -0.6 * (1.0 - p.throttle))
	sensor_lbl.text = "EGT %d°C · AFR %.1f · IAT %d°C" % [roundi(p.egt), p.afr, roundi(p.iat)]
	if not p.launched:
		gear_cap.text = "LAUNCH CTRL" if p.held else "GEAR"
		gear_lbl.text = "LC" if p.held else "N"
	else:
		gear_cap.text = "GEAR"
		gear_lbl.text = str(p.gear)
	gear_lbl.add_theme_color_override("font_color", UI.AMBER if (not p.launched and p.held) or shift_now else UI.TEXT)
	# cue + pads (colour always paired with text and a glyph)
	var cue := ""
	var up_t := "SHIFT ▲"
	var up_sub := ""
	var up_on := true
	var up_lit := false
	var down_on := false
	if not allowed:
		cue = "✕ CAR OVER CLASS"; up_on = false
	elif race.phase == "pre":
		cue = "◆ HOLD GAS TO STAGE"; up_t = "STAGE"
	elif p.dns:
		cue = "✕ DID NOT START"; up_on = false
	elif not p.launched:
		up_t = "LAUNCH"
		if t < tree.green:
			cue = "◆ REVS SET · WAIT FOR GREEN" if p.held else "◆ HOLD GAS · BUILD REVS"
			up_sub = "ON GREEN"
		else:
			cue = "▲ GREEN · LAUNCH!"; up_lit = true
	elif p.finished:
		cue = "■ FINISHED"; up_on = false; up_t = "FINISHED"
	else:
		down_on = p.gear > 1
		if p.gear < 6:
			up_sub = "GEAR %d" % (p.gear + 1)
		else:
			up_t = "TOP GEAR"; up_on = false
		if p.red:
			cue = "✕ RED LIGHT"
		elif not p.gas:
			cue = "○ OFF THROTTLE · HOLD GAS"
		elif shift_now:
			cue = "▲ SHIFT NOW"; up_lit = true
		elif p.gear >= 6:
			cue = "● TOP GEAR"
		else:
			cue = "● ON THROTTLE"
	cue_lbl.text = cue
	var hot := up_lit
	cue_lbl.add_theme_stylebox_override("normal", UI.box(UI.AMBER if hot else UI.PANEL2, UI.LINE, 6, 6))
	cue_lbl.add_theme_color_override("font_color", Color("#141006") if hot else UI.TEXT)
	up_pad.enabled = up_on
	up_pad.set_lit(up_lit)
	up_pad.set_text(up_t, up_sub)
	down_pad.enabled = down_on
	down_pad.set_text("SHIFT ▼", ("GEAR %d" % (p.gear - 1)) if down_on else "DOWN")
	gas_pad.enabled = allowed
	time_lbl.text = ("%.2f s" % p.run_t) if p.launched else ("TREE" if not tree.is_empty() else "")
	skip_btn.disabled = not p.launched or p.finished


func _grid_status(l: KMSim.Lane) -> String:
	if l.red:
		return "✕ RED"
	if l.launched:
		return "▲ GO"
	if race.phase == "pre":
		return "PRE-STAGE"
	if not race.tree.is_empty() and race.t() < race.tree.amber[0]:
		return "STAGING"
	return "STAGED"


func _gap_text(i: int, rank: int, leader_i: int) -> String:
	var l: KMSim.Lane = race.lanes[i]
	if l.red:
		return "✕ RED"
	if l.dns:
		return "DNS"
	if l.finished and l.splits.has("m1000"):
		return "%.3f s" % float(l.splits.m1000)
	if rank == 0:
		return "LEAD"
	return "−%.1f m" % (race.lanes[leader_i].x - l.x)


# ================================================================ audio
func _start_voices() -> void:
	voices = []
	for i in cars.size():
		var v := EngineVoice.new()
		add_child(v)
		# the CPU cars run at half the sample rate: they are low-passed anyway, and it keeps four synths cheap
		v.setup(cars[i], 0.5 if i == 0 else 0.12, i > 0, 22050.0 if i == 0 else 11025.0)
		voices.append(v)


func _stop_voices() -> void:
	for v in voices:
		if is_instance_valid(v):
			v.queue_free()
	voices = []


func _feed_voices() -> void:
	if voices.is_empty():
		return
	var t := race.t()
	var tree := race.tree
	var me: EngineVoice = voices[0]
	if not tree.is_empty():
		for i in 3:
			if not amber_sent[i] and t >= tree.amber[i]:
				amber_sent[i] = true; me.event("amber")
		if not green_sent and t >= tree.green:
			green_sent = true; me.event("green")
	for i in voices.size():
		var l: KMSim.Lane = race.lanes[i]
		var v: EngineVoice = voices[i]
		if l.launched and not launch_sent[i]:
			launch_sent[i] = true; v.event("launch")
		if l.gear != gear_seen[i]:
			gear_seen[i] = l.gear; v.event("shift")
		# CPU cars get quieter the further they are from you
		if i > 0:
			v.level = 0.12 * clampf(1.0 - absf(l.x - race.player.x) / 120.0, 0.15, 1.0)
		v.feed({"rpm": l.rpm, "throttle": l.throttle, "boostBar": l.boost_now, "speedKmh": l.v * 3.6, "slip": clampf((l.vw - l.v) / 4.0, 0.0, 1.0), "gear": l.gear if l.launched else 0})
	if race.phase == "done":
		for v in voices:
			v.fade(0.25)


# ================================================================ replay (photo finish + full race)
func show_photo() -> void:
	if rec.is_empty():
		show_results(); return
	replay_mode = "photo"
	cam_lane = -1
	var first: float = crossings.min()
	var last := first
	for c in crossings:
		if not is_inf(c): last = maxf(last, c)
	if is_inf(first):
		first = rec[rec.size() - 1][0]; last = first
	# the leaders' last metres; the camera holds on the finish line
	replay_range = Vector2(maxf(rec[0][0], first - 1.6), minf(rec[rec.size() - 1][0], minf(last, first + 1.2) + 0.6))
	_start_replay(0.5)


func show_full_replay() -> void:
	if rec.is_empty():
		return
	replay_mode = "full"
	cam_lane = 0
	replay_range = Vector2(maxf(0.0, rec[0][0] - 0.5), rec[rec.size() - 1][0])
	_start_replay(1.0)


func _start_replay(rate: float) -> void:
	set_screen("photo")
	scrub.min_value = replay_range.x
	scrub.max_value = replay_range.y
	replay_rate = rate
	rate_btn.text = _rate_text()
	cam_btn.text = _cam_text()
	replay_playing = true
	play_btn.text = "❚❚ PAUSE"
	_replay_seek(replay_range.x)
	for v in voices:
		v.fade(0.0)


func _rate_text() -> String:
	return {0.25: "¼×", 0.5: "½×", 1.0: "1×", 2.0: "2×"}.get(replay_rate, "1×")


func _cam_text() -> String:
	return "CAM: LEADER" if cam_lane < 0 else "CAM: " + lane_name(cam_lane).to_upper()


func _cycle_cam() -> void:
	cam_lane += 1
	if cam_lane >= cars.size():
		cam_lane = -1
	cam_btn.text = _cam_text()
	track.queue_redraw()


func _replay_toggle() -> void:
	replay_playing = not replay_playing
	if replay_playing and replay_t >= replay_range.y - 1e-6:
		replay_t = replay_range.x
	play_btn.text = "❚❚ PAUSE" if replay_playing else "▶ PLAY"


func _toggle_rate() -> void:
	var steps := [0.25, 0.5, 1.0, 2.0]
	replay_rate = steps[(steps.find(replay_rate) + 1) % steps.size()]
	rate_btn.text = _rate_text()


func _replay_seek(t: float) -> void:
	replay_t = clampf(t, replay_range.x, replay_range.y)
	scrub.set_value_no_signal(replay_t)
	replay_clock.text = "%.3f s" % maxf(0.0, replay_t - race.tree.get("green", 0.0))
	# crossing frame highlight
	var hit := -1
	for i in crossings.size():
		if hit < 0 and absf(replay_t - crossings[i]) <= KMSim.DT * 0.75:
			hit = i
	cross_lbl.visible = hit >= 0
	if hit >= 0:
		cross_lbl.text = "▶ CROSSING · %s · %.3f s" % [KM.car_name(cars[hit]).to_upper(), float(race.lanes[hit].splits.m1000)]
	track.crossing = hit >= 0
	track.queue_redraw()


func _replay_process(delta: float) -> void:
	if replay_playing:
		var nt := replay_t + delta * replay_rate
		# never skip over a crossing frame in the photo finish: stop on it briefly
		if replay_mode == "photo":
			for c in crossings:
				if replay_t < c and nt >= c:
					nt = c
		_replay_seek(nt)
		if replay_t >= replay_range.y - 1e-6:
			replay_playing = false
			play_btn.text = "▶ PLAY"


func replay_pose(i: int) -> Dictionary:
	# binary search the recorded ticks, interpolate
	var lo := 0
	var hi := rec.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if rec[mid][0] <= replay_t: lo = mid
		else: hi = mid
	var a: Dictionary = rec[lo][1][i]
	var b: Dictionary = rec[hi][1][i]
	var ta: float = rec[lo][0]
	var tb: float = rec[hi][0]
	var f := clampf((replay_t - ta) / maxf(1e-6, tb - ta), 0.0, 1.0)
	var out := {}
	for k in a.keys():
		out[k] = lerpf(a[k], b[k], f)
	return out


## Position of lane i for drawing, live or replay.
func lane_pose(i: int) -> Dictionary:
	return replay_pose(i) if screen == "photo" else pose(i)


# ================================================================ results
func show_results() -> void:
	set_screen("results")
	replay_playing = false
	var res := race.results()
	var lanes: Array = res.lanes
	var me: Dictionary = lanes[0]
	var fouled: bool = me.red or me.dns
	var place := int(me.place)
	if not awarded:
		awarded = true
		award_info = KM.award(stage_i, place, fouled)
	var n := lanes.size()
	if me.red:
		result_title.text = "RED LIGHT · DISQUALIFIED"
	elif me.dns:
		result_title.text = "DID NOT START"
	elif res.winner == 0:
		result_title.text = ("STAGE CLEARED · " if stage_i > 0 else "") + "YOU WIN" + (" BY %.3f s" % res.margin if res.margin >= 0.0 else "")
	else:
		result_title.text = "P%d OF %d" % [place, n]
	var earned := int(award_info.get("earned", 0))
	var msg := ""
	if stage_i == 0:
		msg = "FREE RACE · no prize money"
	else:
		msg = "+%s PRIZE · BALANCE %s" % [KM.money(earned), KM.money(int(KM.career.money))]
	if int(award_info.get("unlocked", 0)) > 0:
		msg += "  ·  🔓 %s UNLOCKED" % KM.stage_title(int(award_info.unlocked))
	earn_lbl.text = msg
	money_lbl.text = KM.money(int(KM.career.money))
	var nxt := stage_i + 1
	next_btn.visible = stage_i > 0 and nxt < KM.STAGES.size() and nxt <= int(KM.career.unlocked)
	for ch in cards_box.get_children():
		ch.queue_free()
	var win_cross := INF
	if res.winner >= 0:
		win_cross = float(lanes[res.winner].crossing)
	var order: Array = res.order
	for rank in order.size():
		var i: int = order[rank]
		var card := _card(rank, i, lanes[i], res, win_cross)
		cards_box.add_child(card)
		# cards slide in one after another
		card.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.12 + rank * 0.12)
		tw.tween_property(card, "modulate:a", 1.0, 0.3)
	# count the prize up
	if earned > 0:
		var tw2 := create_tween()
		tw2.tween_method(func(v: float): money_lbl.text = KM.money(roundi(v)), float(int(KM.career.money) - earned), float(KM.career.money), 1.0).set_delay(0.4)


func _card(rank: int, i: int, L: Dictionary, res: Dictionary, win_cross: float) -> Control:
	var c: Dictionary = L.car
	var spec: Dictionary = race.lanes[i].spec
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.box(Color("#1a1708") if i == 0 else UI.PANEL2, UI.AMBER if i == 0 else UI.LINE, 10, 8))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	card.add_child(h)
	var pos := UI.label("P%d" % (rank + 1), 34, Color("#141006"), HORIZONTAL_ALIGNMENT_CENTER)
	pos.custom_minimum_size = Vector2(70, 70)
	pos.add_theme_stylebox_override("normal", UI.box(LANE_COLORS[i % LANE_COLORS.size()], Color(0, 0, 0, 0), 8, 0))
	h.add_child(pos)
	var thumb := TextureRect.new()
	thumb.texture = load("res://art/full/%s.webp" % c.id)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.custom_minimum_size = Vector2(150, 66)
	h.add_child(thumb)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)
	mid.add_child(UI.label(KM.car_name(c).to_upper() + ("  · YOU" if i == 0 else "  · CPU"), 20))
	mid.add_child(UI.label(KM.build_short(c, spec).to_upper(), 13, UI.MUTED))
	var sp: Dictionary = L.splits
	var foul := "RED LIGHT" if L.red else ("DID NOT START" if L.dns else "")
	var tag := foul
	if tag == "":
		if i == res.winner:
			tag = "WIN · BY %.3f s" % res.margin if res.margin >= 0.0 else "WIN"
		elif not is_inf(win_cross) and not is_inf(float(L.crossing)):
			tag = "+%.3f s" % (float(L.crossing) - win_cross)
	if i == 0 and stage_i > 0:
		tag += "  ·  +" + KM.money(int(award_info.get("earned", 0)))
	mid.add_child(UI.label("RT %.3f · 60 FT %s · 400 M %s · %s" % [L.reaction, UI.fmt_t(sp.get("ft60", -1.0)), UI.fmt_t(sp.get("m400", -1.0)), tag], 13, UI.RED if foul != "" else UI.MUTED))
	for stat in [["1,000 M ET", UI.fmt_t(L.et) + " s"], ["TRAP", ("%d km/h" % roundi(L.finishSpeed)) if L.finishSpeed >= 0.0 else "—"]]:
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(120, 0)
		v.add_child(UI.label(stat[0], 12, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
		v.add_child(UI.label(stat[1], 26 if stat[0] == "1,000 M ET" else 20, UI.AMBER if stat[0] == "1,000 M ET" else UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT))
		h.add_child(v)
	return card


# ================================================================ drawing helpers (inner classes)
class RailView extends Control:
	var view: RaceView

	func _draw() -> void:
		if view.race == null:
			return
		# 1 km progress: amber bar = you, a coloured marker per CPU car, chequered flag at 1,000 m
		var font := get_theme_default_font()
		var n := view.race.lanes.size()
		var xs := []
		for i in n:
			xs.append(float(view.lane_pose(i).x))
		var label := "%s / 1,000 M" % UI.fmt_int(minf(xs[0], KMSim.FINISH))
		var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var w := size.x - lw - 24.0
		var y := size.y / 2.0
		draw_line(Vector2(0, y), Vector2(w, y), UI.LINE, 6.0)
		for k in range(1, 10):
			draw_line(Vector2(w * k / 10.0, y - 5), Vector2(w * k / 10.0, y + 5), UI.LINE, 1.0)
		var px: float = clampf(xs[0] / KMSim.FINISH, 0.0, 1.0) * w
		draw_line(Vector2(0, y), Vector2(px, y), UI.AMBER, 6.0)
		for i in range(n - 1, 0, -1):
			var ox: float = clampf(xs[i] / KMSim.FINISH, 0.0, 1.0) * w
			draw_rect(Rect2(ox - 2, 1, 5, size.y - 2), RaceView.LANE_COLORS[i % RaceView.LANE_COLORS.size()])
		draw_rect(Rect2(px - 3, 0, 7, size.y), UI.AMBER)
		for q in 4:
			for r in 2:
				draw_rect(Rect2(w - 8 + q * 3, y - 6 + r * 6, 3, 6), Color.WHITE if (q + r) % 2 == 0 else Color.BLACK)
		draw_string(font, Vector2(size.x - lw, y + 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.MUTED)


## Side-on drag strip in simple perspective: four lanes, nearer lanes lower and larger.
## Each lane has a depth scale; x positions are scaled about the camera anchor so far cars move slower.
class TrackView extends Control:
	var view: RaceView
	var sprs: Array = []          # CarSprite per lane
	var crossing := false
	var _clouds: Array = []
	var _hills: Array = []
	var _trees: Array = []

	const LANE_GAP := 0.105       # of track height
	const LANE_SHRINK := 0.1      # scale lost per lane further away

	func _init() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 14:
			_clouds.append(Vector3(i * 330.0 + rng.randf() * 160.0, rng.randf(), 0.6 + rng.randf() * 0.8))
		for i in 12:
			_hills.append(Vector2(i * 420.0 + rng.randf() * 120.0, 0.5 + rng.randf() * 0.5))
		for i in 70:
			_trees.append(Vector3(i * 70.0 + rng.randf() * 40.0, 0.6 + rng.randf() * 0.6, rng.randf()))

	func mount_cars(cs: Array, looks: Array) -> void:
		for s in sprs:
			if is_instance_valid(s):
				s.queue_free()
		sprs = []
		for i in cs.size():
			sprs.append(null)
		# farthest lane first so nearer cars draw over it
		for i in range(cs.size() - 1, -1, -1):
			var s := CarSprite.new()
			add_child(s)
			s.setup(cs[i], looks[i])
			s.modulate = Color(1, 1, 1).darkened(0.05 * i)
			sprs[i] = s
		# labels drawn by RaceView stay above the cars
		for n in [view.countdown, view.lc_chip, view.cross_lbl, view.pause_veil, view.notice]:
			move_child(n, get_child_count() - 1)

	func _draw() -> void:
		if view.race == null or sprs.is_empty():
			return
		var replay := view.screen == "photo"
		var n := sprs.size()
		var poses := []
		for i in n:
			poses.append(view.lane_pose(i))
		var W := size.x
		var H := size.y
		var ppm := H / (4.4 if replay else 5.0)
		var cam: float = poses[0].x
		if replay:
			var lead := 0.0
			for p in poses:
				lead = maxf(lead, p.x)
			if view.cam_lane >= 0:
				cam = poses[view.cam_lane].x
			elif view.replay_mode == "photo":
				cam = minf(1002.5, lead - 1.5)
			else:
				cam = lead - 1.5
		var anchor := W * (0.5 if replay else 0.58)
		var horizon := H * 0.36
		var near_y := H * 0.95
		var gap := H * LANE_GAP
		# depth scale at a screen y (1 at the near lane, smaller towards the horizon)
		var sc_at := func(y: float) -> float: return 1.0 - (near_y - y) / gap * LANE_SHRINK
		var sx := func(xm: float, sc: float) -> float: return anchor + (xm - cam) * ppm * sc
		var far_edge := near_y - (n - 1) * gap - gap * 0.75
		var font := get_theme_default_font()

		# ---- sky, clouds, hills, tree line, grandstands (parallax)
		var sky_top := Color("#4f86c6")
		var sky_low := Color("#b9d3ec")
		var bands := 12
		for b in bands:
			var y0 := horizon * b / bands
			draw_rect(Rect2(0, y0, W, horizon / bands + 1), sky_top.lerp(sky_low, float(b) / (bands - 1)))
		var cpar := -cam * ppm * 0.02
		for c in _clouds:
			var cx := fposmod(c.x + cpar, 4600.0) - 300.0
			if cx < W + 200:
				var cy: float = horizon * (0.15 + c.y * 0.45)
				var cs: float = c.z * H * 0.05
				for k in 4:
					draw_circle(Vector2(cx + k * cs * 0.9, cy + (k % 2) * cs * 0.25), cs * (0.8 + 0.25 * (k % 3)), Color(1, 1, 1, 0.75))
		var hpar := -cam * ppm * 0.05
		for hl in _hills:
			var hx := fposmod(hl.x + hpar, 5000.0) - 400.0
			if hx < W + 400:
				var hh: float = hl.y * horizon * 0.35
				draw_colored_polygon(PackedVector2Array([Vector2(hx - 260, horizon), Vector2(hx, horizon - hh), Vector2(hx + 260, horizon)]), Color("#6f8fa8"))
		var tpar := -cam * ppm * 0.16
		for tr in _trees:
			var tx := fposmod(tr.x + tpar, 4900.0) - 100.0
			if tx < W + 60:
				var tr_r: float = tr.y * H * 0.035
				draw_circle(Vector2(tx, horizon - tr_r * 0.8), tr_r, Color("#2f6b3a").lerp(Color("#4d8a45"), tr.z))
		# grandstands every 150 m, on the far side of the strip
		var gs_sc: float = sc_at.call(far_edge)
		var gx := floorf((cam - anchor / (ppm * gs_sc)) / 150.0) * 150.0 - 150.0
		while sx.call(gx, gs_sc) < W + 50:
			var gxs: float = sx.call(gx, gs_sc)
			var gw := 60.0 * ppm * gs_sc / 10.0
			var gh := horizon * 0.42
			draw_rect(Rect2(gxs, horizon - gh, gw, gh), Color("#8d939b"))
			draw_rect(Rect2(gxs - 6, horizon - gh - 8, gw + 12, 10), Color("#4a4f57"))
			for row in 6:
				draw_rect(Rect2(gxs + 6, horizon - gh + 8 + row * gh / 7.0, gw - 12, gh / 14.0), Color("#c7ccd2"))
			gx += 150.0
		# fence + grass verge
		draw_rect(Rect2(0, horizon - 4, W, far_edge - horizon + 4), Color("#5f8f4a"))
		draw_rect(Rect2(0, horizon - 4, W, 4), Color("#d7dbe0"))

		# ---- asphalt with a slightly different shade per lane
		draw_rect(Rect2(0, far_edge, W, H - far_edge), Color("#36393e"))
		for k in n:
			var gy := near_y - k * gap
			if k % 2 == 1:
				draw_rect(Rect2(0, gy - gap * 0.75, W, gap), Color("#3b3e44"))
		draw_rect(Rect2(0, far_edge - 2, W, 3), Color(1, 1, 1, 0.8))
		# dashed lane dividers in perspective
		for k in range(0, n - 1):
			var dy := near_y - k * gap - gap * 0.72
			var dsc: float = sc_at.call(dy)
			var dash := 6.0
			var xm := floorf((cam - anchor / (ppm * dsc)) / dash) * dash
			while sx.call(xm, dsc) < W:
				draw_rect(Rect2(sx.call(xm, dsc), dy, 3.0 * ppm * dsc, maxf(2.0, 3.0 * dsc)), Color(1, 1, 1, 0.7))
				xm += dash
		draw_rect(Rect2(0, H - 6, W, 3), Color(1, 1, 1, 0.35))
		# distance boards every 100 m along the far edge
		var bsc: float = sc_at.call(far_edge)
		var d := ceilf((cam - anchor / (ppm * bsc)) / 100.0) * 100.0
		while sx.call(d, bsc) < W + 100:
			if d >= 100.0 and d < 1000.0:
				var bxx: float = sx.call(d, bsc)
				draw_rect(Rect2(bxx - 22, far_edge - 46, 44, 26), Color("#0b1326"))
				draw_string(font, Vector2(bxx - 18, far_edge - 27), str(int(d)), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
				draw_line(Vector2(bxx, far_edge - 20), Vector2(bxx, far_edge), Color("#0b1326"), 2)
			d += 100.0
		# start line + tree, finish line (slanted quads follow the perspective)
		_line_quad(0.0, far_edge, near_y + gap * 0.3, sx, sc_at, Color(1, 1, 1, 0.9), 4.0)
		var t_sc: float = sc_at.call(far_edge)
		var ts: float = sx.call(-1.5, t_sc)
		if ts > -60 and ts < W + 60:
			_tree(ts, far_edge - 4, ppm * t_sc, n)
		var beam := UI.AMBER if not crossing else Color("#fff2b0")
		_line_quad(KMSim.FINISH, far_edge - H * 0.2, H, sx, sc_at, beam, 7.0)
		var f_top: float = sx.call(KMSim.FINISH, bsc)
		if f_top > -200 and f_top < W + 40:
			draw_rect(Rect2(f_top - 6, far_edge - H * 0.2 - 26, 150, 26), Color("#0b1326"))
			draw_string(font, Vector2(f_top, far_edge - H * 0.2 - 7), "FINISH 1,000 M", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.AMBER)
		if crossing:
			draw_rect(Rect2(0, 0, W, H), UI.AMBER, false, 6.0)

		# ---- cars
		for k in n:
			var p: Dictionary = poses[k]
			var gy := near_y - k * gap
			var sc := 1.0 - LANE_SHRINK * k
			var s: CarSprite = sprs[k]
			s.fit(ppm * sc)
			s.position = Vector2(sx.call(p.x, sc), gy)
			s.set_wheel_angle(p.wheel)
			s.set_pitch(clampf(p.a / 9.81 * 0.025, -0.02, 0.035))
		# off-screen markers for CPU cars
		if not replay:
			for k in range(1, n):
				var p: Dictionary = poses[k]
				var sc := 1.0 - LANE_SHRINK * k
				var xk: float = sx.call(p.x, sc)
				var len_px: float = (sprs[k] as CarSprite).length_m * ppm * sc
				if xk > W + 10 or xk < -len_px:
					var gapm: float = p.x - poses[0].x
					var txt := "%s %s%.1f m %s" % [view.lane_name(k), "+" if gapm > 0 else "−", absf(gapm), "▶" if gapm > 0 else "◀"]
					var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
					var gy := near_y - k * gap
					var bxr := Rect2(W - tw - 30 if gapm > 0 else 10, gy - ppm * sc * 0.9 - 16, tw + 20, 30)
					var col: Color = RaceView.LANE_COLORS[k % RaceView.LANE_COLORS.size()]
					draw_rect(bxr, Color("#0b1326"))
					draw_rect(bxr, col, false, 2)
					draw_string(font, bxr.position + Vector2(10, 21), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col.lightened(0.3))

	func _line_quad(xm: float, y_top: float, y_bot: float, sx: Callable, sc_at: Callable, col: Color, wpx: float) -> void:
		var st: float = sc_at.call(y_top)
		var sb: float = sc_at.call(y_bot)
		var xt: float = sx.call(xm, st)
		var xb: float = sx.call(xm, sb)
		if maxf(xt, xb) < -20 or minf(xt, xb) > size.x + 20:
			return
		draw_colored_polygon(PackedVector2Array([Vector2(xt - wpx * st / 2, y_top), Vector2(xt + wpx * st / 2, y_top), Vector2(xb + wpx * sb / 2, y_bot), Vector2(xb - wpx * sb / 2, y_bot)]), col)

	func _tree(x: float, base: float, ppm: float, lanes: int) -> void:
		var r := view.race
		var t := r.t()
		var s := ppm / 60.0
		var col_w := 22.0 * s
		var w := col_w * lanes + 10 * s
		var h := 170.0 * s
		draw_rect(Rect2(x - w / 2, base - h, w, h), Color("#14171c"))
		draw_rect(Rect2(x - 2 * s, base, 4 * s, 24 * s), Color("#14171c"))
		var staged := r.phase != "pre"
		for row in 7:
			for col in lanes:
				var lit := Color("#2a2e35")
				var cy := base - h + 14 * s + row * 22 * s
				var lane: KMSim.Lane = r.lanes[col]
				if row < 2 and staged:
					lit = Color.WHITE
				elif row >= 2 and row < 5 and not r.tree.is_empty() and t >= r.tree.amber[row - 2]:
					lit = UI.AMBER
				elif row == 5 and not r.tree.is_empty() and t >= r.tree.green:
					lit = UI.GREEN if not lane.red else Color("#2a2e35")
				elif row == 6 and lane.red:
					lit = UI.RED
				draw_circle(Vector2(x - w / 2 + 5 * s + col_w * (col + 0.5), cy), 8 * s, lit)
