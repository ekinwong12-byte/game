class_name RaceView
extends Control
## The race: LAUNCH -> LIVE RACE -> PHOTO FINISH -> RESULTS, on one landscape HUD.
## Physics runs at a fixed 1/120 s (KMSim); drawing interpolates between ticks.

signal open_garage
signal open_settings

var race: KMSim.Race
var p_car: Dictionary
var o_car: Dictionary
var sim_time := 0.0
var paused := false
var screen := ""
var rec: Array = []          # [t, player snapshot, opponent snapshot] per tick after launch
var alpha := 0.0
var done_timer := -1.0
var held_input := false

# audio
var voice_p: EngineVoice
var voice_o: EngineVoice
var amber_sent := [false, false, false]
var green_sent := false
var launch_sent := [false, false]
var gear_seen := [1, 1]
var last_throttle := [0.0, 0.0]

# replay
var replay_t := 0.0
var replay_playing := false
var replay_rate := 1.0
var replay_range := Vector2.ZERO
var crossings := [INF, INF]   # sim time each car crossed 1,000 m

# nodes
var title_lbl: Label
var head: PanelContainer
var standings: PanelContainer
var rows: Array = []          # each: {pos, name, who, build, spd, gap}
var status_head: Label
var header_build: Label
var rail: Control
var track: TrackView
var countdown: Label
var lc_chip: Label
var cross_lbl: Label
var cluster: Control
var rpm_dial: Dial
var spd_dial: Dial
var boost_dial: Dial
var egt_dial: Dial
var afr_dial: Dial
var iat_dial: Dial
var egt_lbl: Label
var afr_lbl: Label
var iat_lbl: Label
var gear_cap: Label
var gear_lbl: Label
var cue_lbl: Label
var action_btn: Button
var pause_btn: Button
var restart_btn: Button
var skip_btn: Button
var time_lbl: Label
var photo_bar: Control
var play_btn: Button
var scrub: HSlider
var rate_btn: Button
var replay_clock: Label
var results_panel: Control
var cards_box: VBoxContainer
var result_title: Label
var pause_veil: Label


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

	head = PanelContainer.new()
	add_child(head)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	head.add_child(hb)
	var brand := UI.label("KILOMETRE", 26, UI.AMBER)
	hb.add_child(brand)
	hb.add_child(UI.label("///", 24, UI.AMBER))
	title_lbl = UI.label("LAUNCH", 26)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(title_lbl)
	var g_btn := UI.button("GARAGE", 16)
	g_btn.pressed.connect(func(): open_garage.emit())
	hb.add_child(g_btn)
	var s_btn := UI.button("⚙", 18)
	s_btn.tooltip_text = "Settings"
	s_btn.pressed.connect(func(): open_settings.emit())
	hb.add_child(s_btn)

	standings = PanelContainer.new()
	add_child(standings)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	standings.add_child(sv)
	var hdr := _row_box(true)
	sv.add_child(hdr.box)
	status_head = hdr.gap
	header_build = hdr.build
	for i in 2:
		var r := _row_box(false)
		sv.add_child(r.box)
		rows.append(r)
	var rv := RailView.new()
	rv.view = self
	rail = rv
	rail.custom_minimum_size = Vector2(0, 22)
	sv.add_child(rail)

	track = TrackView.new()
	track.view = self
	track.clip_contents = true
	add_child(track)
	countdown = UI.label("", 96, UI.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	countdown.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	countdown.add_theme_constant_override("outline_size", 10)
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

	# ---- cluster
	cluster = PanelContainer.new()
	add_child(cluster)
	var cl := Control.new()
	cluster.add_child(cl)
	rpm_dial = Dial.new(); cl.add_child(rpm_dial)
	boost_dial = Dial.new(); cl.add_child(boost_dial)
	gear_cap = UI.label("GEAR", 14, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER); cl.add_child(gear_cap)
	gear_lbl = UI.label("N", 72, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	gear_lbl.add_theme_stylebox_override("normal", UI.box(Color("#070d1a"), UI.LINE, 8, 0))
	cl.add_child(gear_lbl)
	cue_lbl = UI.label("", 16, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	cue_lbl.add_theme_stylebox_override("normal", UI.box(UI.PANEL2, UI.LINE, 6, 6))
	cl.add_child(cue_lbl)
	spd_dial = Dial.new(); cl.add_child(spd_dial)
	var minis := [["EGT °C", "egt"], ["AFR :1", "afr"], ["IAT °C", "iat"]]
	var mds: Array = []
	var mls: Array = []
	for m in minis:
		var d := Dial.new()
		cl.add_child(d)
		mds.append(d)
		var lb := UI.label(m[0] + "\n—", 16, UI.AMBER)
		cl.add_child(lb)
		mls.append(lb)
	egt_dial = mds[0]
	afr_dial = mds[1]
	iat_dial = mds[2]
	egt_lbl = mls[0]
	afr_lbl = mls[1]
	iat_lbl = mls[2]
	action_btn = UI.button("HOLD TO STAGE", 24, true)
	action_btn.button_down.connect(_press)
	action_btn.button_up.connect(_release)
	cl.add_child(action_btn)
	pause_btn = UI.button("PAUSE", 15); pause_btn.pressed.connect(toggle_pause); cl.add_child(pause_btn)
	restart_btn = UI.button("RESTART", 15); restart_btn.pressed.connect(new_race); cl.add_child(restart_btn)
	skip_btn = UI.button("SKIP", 15); skip_btn.pressed.connect(_skip); cl.add_child(skip_btn)
	time_lbl = UI.label("", 14, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER); cl.add_child(time_lbl)

	# ---- photo finish controls
	photo_bar = PanelContainer.new()
	add_child(photo_bar)
	var pb := HBoxContainer.new()
	pb.add_theme_constant_override("separation", 12)
	photo_bar.add_child(pb)
	play_btn = UI.button("▶ PLAY", 18); play_btn.custom_minimum_size = Vector2(130, 56); play_btn.pressed.connect(_replay_toggle); pb.add_child(play_btn)
	var jb := UI.button("⏮ CROSSING", 16); jb.custom_minimum_size = Vector2(140, 56); jb.pressed.connect(_jump_crossing); pb.add_child(jb)
	scrub = HSlider.new(); scrub.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scrub.step = 0.0; scrub.custom_minimum_size = Vector2(0, 56)
	scrub.value_changed.connect(_on_scrub)
	pb.add_child(scrub)
	replay_clock = UI.label("0.000 s", 18, UI.TEXT); replay_clock.custom_minimum_size = Vector2(110, 0); pb.add_child(replay_clock)
	rate_btn = UI.button("0.5×", 18); rate_btn.custom_minimum_size = Vector2(80, 56); rate_btn.pressed.connect(_toggle_rate); pb.add_child(rate_btn)
	var rb := UI.button("RESULTS ▶", 20, true); rb.custom_minimum_size = Vector2(170, 56); rb.pressed.connect(show_results); pb.add_child(rb)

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
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	cards_box = VBoxContainer.new()
	cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_box.add_theme_constant_override("separation", 10)
	scroll.add_child(cards_box)
	var acts := VBoxContainer.new()
	acts.alignment = BoxContainer.ALIGNMENT_END
	acts.add_theme_constant_override("separation", 12)
	acts.custom_minimum_size = Vector2(220, 0)
	rh.add_child(acts)
	var rp := UI.button("↻ REPLAY", 18); rp.custom_minimum_size = Vector2(0, 56); rp.pressed.connect(show_photo); acts.add_child(rp)
	var ga := UI.button("GARAGE", 20); ga.custom_minimum_size = Vector2(0, 72); ga.pressed.connect(func(): open_garage.emit()); acts.add_child(ga)
	var rm := UI.button("REMATCH", 24, true); rm.custom_minimum_size = Vector2(0, 96); rm.pressed.connect(new_race); acts.add_child(rm)


func _row_box(header: bool) -> Dictionary:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0) if header else UI.PANEL2, Color(0, 0, 0, 0), 6, 4))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	box.add_child(h)
	var fs := 12 if header else 18
	var col := UI.MUTED if header else UI.TEXT
	var pos := UI.label("POS" if header else "", fs, col if header else Color("#141006"), HORIZONTAL_ALIGNMENT_CENTER)
	pos.custom_minimum_size = Vector2(52, 0)
	var nm := UI.label("CAR / DRIVER" if header else "", fs, col)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	var who := UI.label("", 12, UI.MUTED)
	var build := UI.label("BUILD" if header else "", 12 if header else 15, UI.MUTED)
	build.custom_minimum_size = Vector2(240, 0)
	var spd := UI.label("KM/H" if header else "0", fs, col if header else UI.AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	spd.custom_minimum_size = Vector2(70, 0)
	var gap := UI.label("GRID" if header else "", fs, col, HORIZONTAL_ALIGNMENT_RIGHT)
	gap.custom_minimum_size = Vector2(150, 0)
	for c in [pos, nm, who, build, spd, gap]:
		h.add_child(c)
	return {"box": box, "pos": pos, "name": nm, "who": who, "build": build, "spd": spd, "gap": gap}


func _layout() -> void:
	# fill the window even if the parent has not sized us yet
	var vp := get_viewport_rect().size
	if size.x < 10.0 or size.y < 10.0:
		size = vp
	var W := size.x
	var H := size.y
	var m := 10.0
	UI.place(head, m, m, W - 2 * m, 54)
	# the panel must be tall enough for header + two rows + the 1 km progress rail
	var st_h := maxf(120.0, standings.get_combined_minimum_size().y)
	UI.place(standings, m, 70, W - 2 * m, st_h)
	var narrow := W < 1000.0
	for r in rows:
		r.build.visible = not narrow     # collapse build details first on narrow screens
	header_build.visible = not narrow
	var scene_top := 70.0 + st_h + 6.0
	var cluster_h := clampf(H * 0.37, 230.0, 300.0)
	var scene_h := H - scene_top - cluster_h - 2 * m
	if screen == "results":
		UI.place(results_panel, m, scene_top, W - 2 * m, H - scene_top - m)
	UI.place(track, m, scene_top, W - 2 * m, scene_h)
	UI.place(cluster, m, H - cluster_h - m, W - 2 * m, cluster_h)
	UI.place(photo_bar, m, H - 86 - m, W - 2 * m, 86)
	if screen == "photo":
		UI.place(track, m, scene_top, W - 2 * m, H - scene_top - 96 - 2 * m)
	countdown.position = Vector2(0, 0); countdown.size = Vector2(track.size.x, track.size.y * 0.8)
	lc_chip.size = Vector2(minf(620, track.size.x - 20), 34); lc_chip.position = Vector2((track.size.x - lc_chip.size.x) / 2, track.size.y - 46)
	cross_lbl.size = Vector2(420, 36); cross_lbl.position = Vector2((track.size.x - 420) / 2, 10)
	pause_veil.position = Vector2.ZERO; pause_veil.size = track.size
	# cluster interior
	var cw := W - 2 * m - 16
	var ch := cluster_h - 16
	var dial := minf(ch, cw * 0.2)
	var x := 0.0
	UI.place(rpm_dial, x, (ch - dial) / 2, dial, dial); x += dial + 8
	var mid_w := dial * 0.62
	UI.place(boost_dial, x + (mid_w - dial * 0.5) / 2, 0, dial * 0.5, dial * 0.5)
	UI.place(gear_cap, x, dial * 0.5, mid_w, 18)
	UI.place(gear_lbl, x + mid_w * 0.15, dial * 0.5 + 18, mid_w * 0.7, ch - dial * 0.5 - 60)
	UI.place(cue_lbl, x - 10, ch - 36, mid_w + 20, 34); x += mid_w + 8
	UI.place(spd_dial, x, (ch - dial) / 2, dial, dial); x += dial + 12
	var mini_w := clampf(cw * 0.16, 150, 260)
	var mh := (ch - 12) / 3.0
	for i in 3:
		var d: Dial = [egt_dial, afr_dial, iat_dial][i]
		var lb: Label = [egt_lbl, afr_lbl, iat_lbl][i]
		UI.place(d, x, i * (mh + 6), mh, mh)
		UI.place(lb, x + mh + 8, i * (mh + 6), mini_w - mh - 8, mh)
	x += mini_w + 12
	var aw := cw - x
	UI.place(action_btn, x, ch * 0.18, aw, ch * 0.42)
	var bw := (aw - 16) / 3.0
	UI.place(pause_btn, x, ch * 0.66, bw, 44)
	UI.place(restart_btn, x + bw + 8, ch * 0.66, bw, 44)
	UI.place(skip_btn, x + 2 * (bw + 8), ch * 0.66, bw, 44)
	UI.place(time_lbl, x, ch * 0.66 + 50, aw, 22)


func set_screen(s: String) -> void:
	screen = s
	title_lbl.text = {"launch": "LAUNCH", "live": "LIVE RACE", "photo": "PHOTO FINISH", "results": "RESULTS"}[s]
	status_head.text = "GRID" if s == "launch" else "GAP"
	cluster.visible = s == "launch" or s == "live"
	photo_bar.visible = s == "photo"
	results_panel.visible = s == "results"
	track.visible = s != "results"
	standings.visible = true
	lc_chip.visible = s == "launch"
	countdown.visible = s == "launch" or s == "live"
	if s != "photo":
		cross_lbl.visible = false
	_layout()


# ================================================================ race lifecycle
func new_race() -> void:
	_stop_voices()
	p_car = KM.car(KM.settings.player)
	o_car = KM.car(KM.settings.opponent)
	race = KMSim.Race.new({
		"seed": randi(), "difficulty": KM.settings.difficulty, "autoShift": KM.settings.autoShift,
		"player": {"car": p_car, "build": KM.installed(p_car)},
		"opponent": {"car": o_car, "build": KM.installed(o_car)},
	})
	sim_time = 0.0
	paused = false
	pause_veil.visible = false
	rec.clear()
	done_timer = -1.0
	held_input = false
	amber_sent = [false, false, false]
	green_sent = false
	launch_sent = [false, false]
	gear_seen = [1, 1]
	crossings = [INF, INF]
	track.mount_cars(p_car, KM.installed(p_car).look, o_car, KM.installed(o_car).look)
	_build_dials(race.player.spec)
	for i in 2:
		var l: KMSim.Lane = race.lanes[i]
		var c: Dictionary = p_car if i == 0 else o_car
		rows[i].name.text = KM.car_name(c).to_upper()
		rows[i].who.text = "YOU" if i == 0 else "CPU · " + String(KMSim.DIFFICULTY[KM.settings.difficulty].name).to_upper()
		rows[i].build.text = KM.build_short(c, l.spec).to_upper()
	set_screen("launch")
	_start_voices()


func _build_dials(spec: Dictionary) -> void:
	var lim: float = spec.limit
	var rmax := ceilf(lim / 1000.0 + 0.3)
	rpm_dial.configure({"min": 0.0, "max": rmax, "major": 1.0, "minor": 0.5, "red": snappedf(lim / 1000.0 - 0.25, 0.5), "label": "RPM", "sub": "×1000"})
	var top: float = spec.gearSpeeds[5]
	var smax := clampf(ceilf(top / 40.0) * 40.0, 180.0, 360.0)
	spd_dial.configure({"min": 0.0, "max": smax, "major": 40.0, "minor": 10.0, "label": "KM/H"})
	var bmax := maxf(1.0, ceilf(float(spec.boost) * 2.0) / 2.0 + 0.5)
	boost_dial.configure({"min": -1.0, "max": bmax, "major": 0.5, "minor": 0.25, "label": "BOOST", "sub": "bar", "readout": false, "mini": true})
	egt_dial.configure({"min": 0.0, "max": 1000.0, "major": 250.0, "minor": 125.0, "red": 900.0, "mini": true})
	afr_dial.configure({"min": 10.0, "max": 18.0, "major": 2.0, "minor": 1.0, "red": 16.0, "mini": true})
	iat_dial.configure({"min": 0.0, "max": 100.0, "major": 25.0, "minor": 12.5, "red": 70.0, "mini": true})


func _skip() -> void:
	if race.phase == "pre" or race.phase == "done":
		return
	# finish the race instantly (the opponent's run is simulated, ours auto-shifts)
	if not race.player.launched:
		return
	race.player.auto_shift = true
	while race.phase != "done" and race.t() < 200.0:
		_tick()
	sim_time = race.t()


func toggle_pause() -> void:
	if screen != "launch" and screen != "live":
		return
	paused = not paused
	pause_veil.visible = paused
	pause_btn.text = "RESUME" if paused else "PAUSE"
	if paused and race.player.held and not race.player.launched:
		race.apply_input({"type": "cancel", "t": race.t()})
	held_input = false
	for v in [voice_p, voice_o]:
		if v:
			v.stream_paused = paused


# ================================================================ input
func _press() -> void:
	if paused or race == null or race.phase == "done" or (screen != "launch" and screen != "live"):
		return
	if held_input:
		return
	held_input = true
	race.input("down", race.t())


func _release() -> void:
	if not held_input:
		return
	held_input = false
	if race:
		race.input("up", race.t())


func _unhandled_input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var k := ev as InputEventKey
	if k != null and k.pressed and not k.echo:
		if k.keycode == KEY_P or k.keycode == KEY_ESCAPE:
			toggle_pause()
			get_viewport().set_input_as_handled()
			return
		if k.keycode == KEY_R:
			new_race()
			get_viewport().set_input_as_handled()
			return
		if screen == "photo" and (k.keycode == KEY_LEFT or k.keycode == KEY_RIGHT):
			replay_playing = false
			play_btn.text = "▶ PLAY"
			_replay_seek(replay_t + (KMSim.DT if k.keycode == KEY_RIGHT else -KMSim.DT))
			get_viewport().set_input_as_handled()
			return
	if ev.is_action_pressed("throttle", false):
		if screen == "photo":
			_replay_toggle()
		else:
			_press()
		get_viewport().set_input_as_handled()
	elif ev.is_action_released("throttle"):
		_release()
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
		return
	if screen == "results":
		return
	if not paused:
		sim_time += minf(delta, 0.1)
		var n := 0
		while (race.tick + 1) * KMSim.DT <= sim_time + 1e-9 and n < 60:
			_tick(); n += 1
		alpha = clampf((sim_time - race.t()) / KMSim.DT, 0.0, 1.0)
		if race.phase == "done":
			if done_timer < 0.0:
				done_timer = 1.2
			done_timer -= delta
			if done_timer <= 0.0:
				show_photo()
				return
	_feed_voices()
	_update_hud()
	track.queue_redraw()
	rail.queue_redraw()


func _tick() -> void:
	race.step()
	if race.player.launched or race.opponent.launched:
		rec.append([race.t(), race.player.snapshot(), race.opponent.snapshot()])
	for i in 2:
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


func _update_hud() -> void:
	var p := race.player
	var o := race.opponent
	var t := race.t()
	var tree := race.tree
	if screen == "launch" and (p.launched or race.phase == "racing"):
		set_screen("live")
	# countdown 3 · 2 · 1 · GO over the track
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
	countdown.text = cd
	countdown.add_theme_color_override("font_color", UI.GREEN if cd == "GO" else UI.AMBER)
	# launch-control chip
	var target := int(p.launch_target)
	if race.phase == "pre":
		lc_chip.text = "LAUNCH CONTROL · %s RPM · HOLD TO STAGE" % UI.fmt_int(target)
	elif not p.launched:
		lc_chip.text = "LAUNCH CONTROL : %s · %s RPM · %s" % ["READY" if p.held else "OFF", UI.fmt_int(target), "RELEASE ON GREEN" if p.held else "HOLD TO ARM"]
	# standings
	var order := [0, 1]
	var xs := [p.x, o.x]
	if p.finished and o.finished:
		order.sort_custom(func(a, b): return crossings[a] < crossings[b])
	else:
		order.sort_custom(func(a, b): return xs[a] > xs[b])
	for rank in 2:
		var i: int = order[rank]
		var r: Dictionary = rows[rank]
		var l: KMSim.Lane = race.lanes[i]
		var c: Dictionary = p_car if i == 0 else o_car
		r.pos.text = "P%d" % (rank + 1)
		r.pos.add_theme_stylebox_override("normal", UI.box(UI.AMBER if rank == 0 else UI.BLUE, Color(0, 0, 0, 0), 4, 2))
		r.name.text = KM.car_name(c).to_upper()
		r.who.text = "YOU" if i == 0 else "CPU · " + String(KMSim.DIFFICULTY[race.difficulty].name).to_upper()
		r.build.text = KM.build_short(c, l.spec).to_upper()
		r.spd.text = str(roundi(l.v * 3.6))
		r.box.add_theme_stylebox_override("panel", UI.box(Color("#2b2410") if i == 0 else UI.PANEL2, UI.AMBER if i == 0 else Color(0, 0, 0, 0), 6, 4))
		r.gap.text = _grid_status(l) if screen == "launch" else _gap_text(l, rank, race.lanes[order[0]])
	# gauges
	var ps := pose(0)
	var lim: float = p.spec.limit
	var sp := p.shift_point()
	var shift_now: bool = p.launched and not p.finished and p.gear < 6 and p.rpm >= sp - 150.0 and p.shift_t == 0.0
	rpm_dial.set_value(ps.rpm / 1000.0, UI.fmt_int(ps.rpm), p.cut)
	spd_dial.set_value(ps.v * 3.6, str(roundi(ps.v * 3.6)))
	boost_dial.set_value(ps.boost if p.spec.turbo else -0.6 * (1.0 - p.throttle))
	egt_dial.set_value(p.egt); egt_lbl.text = "EGT °C\n%d" % roundi(p.egt)
	afr_dial.set_value(p.afr); afr_lbl.text = "AFR :1\n%.1f" % p.afr
	iat_dial.set_value(p.iat); iat_lbl.text = "IAT °C\n%d" % roundi(p.iat)
	if not p.launched:
		gear_cap.text = "LAUNCH CTRL" if p.held else "GEAR"
		gear_lbl.text = "LC" if p.held else "N"
	else:
		gear_cap.text = "GEAR"
		gear_lbl.text = str(p.gear)
	gear_lbl.add_theme_color_override("font_color", UI.AMBER if (not p.launched and p.held) or shift_now else UI.TEXT)
	# cue + action button (colour always paired with text and a glyph)
	var cue := ""
	var act := ""
	if race.phase == "pre":
		cue = "◆ HOLD TO STAGE"; act = "HOLD TO STAGE"
	elif p.dns:
		cue = "✕ DID NOT START"; act = "—"
	elif not p.launched:
		if not p.held:
			cue = "◆ HOLD TO ARM"; act = "HOLD"
		elif t < tree.green:
			cue = "◆ READY · WAIT"; act = "RELEASE ON GREEN"
		else:
			cue = "▲ GREEN · GO"; act = "RELEASE TO LAUNCH"
	elif p.red:
		cue = "✕ RED LIGHT"; act = "SHIFT ▲ %d" % (p.gear + 1) if p.gear < 6 else "TOP GEAR"
	elif p.finished:
		cue = "■ FINISHED"; act = "FINISHED"
	elif shift_now:
		cue = "▲ SHIFT NOW"; act = "SHIFT ▲ %d" % (p.gear + 1)
	elif p.gear >= 6:
		cue = "● TOP GEAR"; act = "TOP GEAR"
	else:
		cue = "● ON THROTTLE"; act = "SHIFT ▲ %d" % (p.gear + 1)
	cue_lbl.text = cue
	cue_lbl.add_theme_stylebox_override("normal", UI.box(UI.AMBER if shift_now else UI.PANEL2, UI.LINE, 6, 6))
	cue_lbl.add_theme_color_override("font_color", Color("#141006") if shift_now else UI.TEXT)
	action_btn.text = act
	time_lbl.text = ("%.2f s" % p.run_t) if p.launched else ("TREE RUNNING" if not tree.is_empty() else "")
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


func _gap_text(l: KMSim.Lane, rank: int, leader: KMSim.Lane) -> String:
	if l.finished and l.splits.has("m1000"):
		return "%.3f s" % float(l.splits.m1000)
	if rank == 0:
		return "LEAD"
	return "+%.1f m" % (leader.x - l.x)


# ================================================================ audio
func _start_voices() -> void:
	voice_p = EngineVoice.new(); add_child(voice_p); voice_p.setup(p_car, 0.5, false)
	voice_o = EngineVoice.new(); add_child(voice_o); voice_o.setup(o_car, 0.2, true)


func _stop_voices() -> void:
	for v in [voice_p, voice_o]:
		if v:
			v.queue_free()
	voice_p = null
	voice_o = null


func _feed_voices() -> void:
	if voice_p == null:
		return
	var t := race.t()
	var tree := race.tree
	if not tree.is_empty():
		for i in 3:
			if not amber_sent[i] and t >= tree.amber[i]:
				amber_sent[i] = true; voice_p.event("amber")
		if not green_sent and t >= tree.green:
			green_sent = true; voice_p.event("green")
	var vs := [voice_p, voice_o]
	for i in 2:
		var l: KMSim.Lane = race.lanes[i]
		var v: EngineVoice = vs[i]
		if l.launched and not launch_sent[i]:
			launch_sent[i] = true; v.event("launch")
		if l.gear != gear_seen[i]:
			gear_seen[i] = l.gear; v.event("shift")
		v.feed({"rpm": l.rpm, "throttle": l.throttle, "boostBar": l.boost_now, "speedKmh": l.v * 3.6, "slip": clampf((l.vw - l.v) / 4.0, 0.0, 1.0), "gear": l.gear if l.launched else 0})
	if race.phase == "done":
		for v in vs:
			v.fade(0.25)


# ================================================================ photo finish
func show_photo() -> void:
	if rec.is_empty():
		show_results(); return
	set_screen("photo")
	var first: float = crossings.min()
	var last := first
	for c in crossings:
		if not is_inf(c): last = maxf(last, c)
	if is_inf(first):
		first = rec[rec.size() - 1][0]; last = first
	replay_range = Vector2(maxf(rec[0][0], first - 1.6), minf(rec[rec.size() - 1][0], last + 0.8))
	scrub.min_value = replay_range.x
	scrub.max_value = replay_range.y
	replay_rate = 0.5
	rate_btn.text = "0.5×"
	replay_playing = true
	play_btn.text = "❚❚ PAUSE"
	_replay_seek(replay_range.x)
	for v in [voice_p, voice_o]:
		if v: v.fade(0.0)


func _replay_toggle() -> void:
	replay_playing = not replay_playing
	if replay_playing and replay_t >= replay_range.y - 1e-6:
		replay_t = replay_range.x
	play_btn.text = "❚❚ PAUSE" if replay_playing else "▶ PLAY"


func _toggle_rate() -> void:
	replay_rate = 1.0 if replay_rate < 1.0 else 0.5
	rate_btn.text = "1×" if replay_rate >= 1.0 else "0.5×"


func _replay_seek(t: float) -> void:
	replay_t = clampf(t, replay_range.x, replay_range.y)
	scrub.set_value_no_signal(replay_t)
	replay_clock.text = "%.3f s" % maxf(0.0, replay_t - race.tree.get("green", 0.0))
	# crossing frame highlight
	var hit := -1
	for i in 2:
		if absf(replay_t - crossings[i]) <= KMSim.DT * 0.75:
			hit = i
	cross_lbl.visible = hit >= 0
	if hit >= 0:
		var c: Dictionary = p_car if hit == 0 else o_car
		cross_lbl.text = "▶ CROSSING · %s · %.3f s" % [String(c.model).to_upper(), float(race.lanes[hit].splits.m1000)]
	track.crossing = hit >= 0
	track.queue_redraw()


func _replay_process(delta: float) -> void:
	if replay_playing:
		var nt := replay_t + delta * replay_rate
		# never skip over a crossing frame: stop on it briefly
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
	var a: Dictionary = rec[lo][1 + i]
	var b: Dictionary = rec[hi][1 + i]
	var ta: float = rec[lo][0]
	var tb: float = rec[hi][0]
	var f := clampf((replay_t - ta) / maxf(1e-6, tb - ta), 0.0, 1.0)
	var out := {}
	for k in a.keys():
		out[k] = lerpf(a[k], b[k], f)
	return out


# ================================================================ results
func show_results() -> void:
	set_screen("results")
	replay_playing = false
	var res := race.results()
	var lanes: Array = res.lanes
	var order := [0, 1]
	order.sort_custom(func(a, b):
		var la: Dictionary = lanes[a]
		var lb: Dictionary = lanes[b]
		var fa: bool = la.red or la.dns
		var fb: bool = lb.red or lb.dns
		if fa != fb: return fb
		return la.crossing < lb.crossing)
	if res.winner == 0:
		result_title.text = "YOU WIN" + (" · BY %.3f s" % res.margin if res.margin >= 0.0 else "")
	elif res.winner == 1:
		result_title.text = "YOU LOSE" + (" · BY %.3f s" % res.margin if res.margin >= 0.0 else "")
	else:
		result_title.text = {"tie": "DEAD HEAT", "double-foul": "DOUBLE FOUL"}.get(res.outcome, "RESULT")
	for ch in cards_box.get_children():
		ch.queue_free()
	for rank in 2:
		var i: int = order[rank]
		cards_box.add_child(_card(rank, i, lanes[i], res))


func _card(rank: int, i: int, L: Dictionary, res: Dictionary) -> Control:
	var c: Dictionary = L.car
	var spec: Dictionary = race.lanes[i].spec
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.box(Color("#1a1708") if i == 0 else UI.PANEL2, UI.AMBER if i == 0 else UI.LINE, 10, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	card.add_child(h)
	var pos := UI.label("P%d" % (rank + 1), 40, Color("#141006"), HORIZONTAL_ALIGNMENT_CENTER)
	pos.custom_minimum_size = Vector2(86, 86)
	pos.add_theme_stylebox_override("normal", UI.box(UI.AMBER if rank == 0 else UI.BLUE, Color(0, 0, 0, 0), 8, 0))
	h.add_child(pos)
	var thumb := TextureRect.new()
	thumb.texture = load("res://art/full/%s.webp" % c.id)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.custom_minimum_size = Vector2(170, 80)
	h.add_child(thumb)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)
	mid.add_child(UI.label(KM.car_name(c).to_upper() + ("  · YOU" if i == 0 else "  · CPU"), 22))
	mid.add_child(UI.label(KM.build_short(c, spec).to_upper(), 14, UI.MUTED))
	var sp: Dictionary = L.splits
	var foul := "RED LIGHT" if L.red else ("DID NOT START" if L.dns else "")
	var tag := foul
	if tag == "":
		tag = "WIN · BY %.3f s" % res.margin if res.winner == i and res.margin >= 0.0 else ("TIE" if res.outcome == "tie" else ("+%.3f s" % res.margin if res.margin >= 0.0 else ""))
	mid.add_child(UI.label("RT %.3f · 60 FT %s · 800 M %s · %s" % [L.reaction, UI.fmt_t(sp.get("ft60", -1.0)), UI.fmt_t(sp.get("m800", -1.0)), tag], 14, UI.RED if foul != "" else UI.MUTED))
	for stat in [["400 M", UI.fmt_t(sp.get("m400", -1.0)) + " s"], ["1,000 M ET", UI.fmt_t(L.et) + " s"], ["TRAP", ("%d km/h" % roundi(L.finishSpeed)) if L.finishSpeed >= 0.0 else "—"]]:
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(120, 0)
		v.add_child(UI.label(stat[0], 12, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
		v.add_child(UI.label(stat[1], 30 if stat[0] == "1,000 M ET" else 22, UI.AMBER if stat[0] == "1,000 M ET" else UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT))
		h.add_child(v)
	return card


# ================================================================ drawing helpers (inner classes)
class RailView extends Control:
	var view: RaceView

	func _draw() -> void:
		if view.race == null:
			return
		# 1 km progress: amber = you, blue tick = opponent, chequered flag at 1,000 m
		var font := get_theme_default_font()
		var label := "%s / 1,000 M" % UI.fmt_int(minf(view.race.player.x, KMSim.FINISH))
		var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var w := size.x - lw - 24.0
		var y := size.y / 2.0
		draw_line(Vector2(0, y), Vector2(w, y), UI.LINE, 6.0)
		for k in range(1, 10):
			draw_line(Vector2(w * k / 10.0, y - 5), Vector2(w * k / 10.0, y + 5), UI.LINE, 1.0)
		var px: float = clampf(view.race.player.x / KMSim.FINISH, 0.0, 1.0) * w
		var ox: float = clampf(view.race.opponent.x / KMSim.FINISH, 0.0, 1.0) * w
		draw_line(Vector2(0, y), Vector2(px, y), UI.AMBER, 6.0)
		draw_rect(Rect2(ox - 2, 1, 4, size.y - 2), UI.BLUE)
		draw_rect(Rect2(px - 3, 0, 6, size.y), UI.AMBER)
		for q in 4:
			for r in 2:
				draw_rect(Rect2(w - 8 + q * 3, y - 6 + r * 6, 3, 6), Color.WHITE if (q + r) % 2 == 0 else Color.BLACK)
		draw_string(font, Vector2(size.x - lw, y + 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.MUTED)


class TrackView extends Control:
	var view: RaceView
	var p_spr: CarSprite
	var o_spr: CarSprite
	var crossing := false
	var _bld: Array = []

	func _init() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 60:
			_bld.append(Vector3(i * 70.0 + rng.randf() * 30.0, 20.0 + rng.randf() * 70.0, 30.0 + rng.randf() * 40.0))

	func mount_cars(pc: Dictionary, pl: Dictionary, oc: Dictionary, ol: Dictionary) -> void:
		for s in [p_spr, o_spr]:
			if s: s.queue_free()
		o_spr = CarSprite.new(); add_child(o_spr); o_spr.setup(oc, ol)
		p_spr = CarSprite.new(); add_child(p_spr); p_spr.setup(pc, pl)
		# labels drawn by RaceView stay above the cars
		for n in [view.countdown, view.lc_chip, view.cross_lbl, view.pause_veil]:
			move_child(n, get_child_count() - 1)

	func _draw() -> void:
		if view.race == null or p_spr == null:
			return
		var replay := view.screen == "photo"
		var ps: Dictionary = view.replay_pose(0) if replay else view.pose(0)
		var os: Dictionary = view.replay_pose(1) if replay else view.pose(1)
		var W := size.x
		var H := size.y
		var ppm := H / (3.4 if replay else 4.3)
		var cam: float
		if replay:
			cam = minf(1002.5, maxf(ps.x, os.x) - 1.5)
		else:
			cam = ps.x
		var anchor := W * (0.5 if replay else 0.62)
		var sx := func(xm: float) -> float: return anchor + (xm - cam) * ppm
		var horizon := H * 0.42
		var far_y := H * 0.66
		var near_y := H * 0.90
		# sky + city
		draw_rect(Rect2(0, 0, W, horizon), Color("#141a33"))
		draw_rect(Rect2(0, horizon * 0.55, W, horizon * 0.45), Color("#2a2747"))
		var par := fposmod(-cam * ppm * 0.08, 4200.0)
		for b in _bld:
			var bx := fposmod(b.x * 1.0 + par, 4200.0) - 200.0
			if bx < W + 50:
				draw_rect(Rect2(bx, horizon - b.y * H / 300.0, b.z, b.y * H / 300.0), Color("#1c2440"))
		draw_rect(Rect2(0, horizon - 6, W, 6), Color("#c9c4a8"))
		# asphalt and lanes
		draw_rect(Rect2(0, horizon, W, H - horizon), Color("#3a3d42"))
		draw_rect(Rect2(0, (far_y + near_y) / 2.0 - 2, W, 4), Color(1, 1, 1, 0.0))
		var dash := 6.0
		var m0 := floorf((cam - anchor / ppm) / dash) * dash
		var mid_y := (far_y + near_y) / 2.0 - H * 0.04
		var xm := m0
		while sx.call(xm) < W:
			draw_rect(Rect2(sx.call(xm), mid_y, 3.0 * ppm, 3), Color(1, 1, 1, 0.75))
			xm += dash
		draw_rect(Rect2(0, H - 14, W, 3), Color(1, 1, 1, 0.25))
		# distance boards every 100 m
		var font := get_theme_default_font()
		var d := ceilf((cam - anchor / ppm) / 100.0) * 100.0
		while sx.call(d) < W + 100:
			if d >= 100.0 and d < 1000.0:
				var bxx: float = sx.call(d)
				draw_rect(Rect2(bxx - 22, horizon - 44, 44, 26), Color("#0b1326"))
				draw_string(font, Vector2(bxx - 18, horizon - 25), str(int(d)), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
				draw_line(Vector2(bxx, horizon - 18), Vector2(bxx, horizon), Color("#0b1326"), 2)
			d += 100.0
		# start line + tree
		var s0: float = sx.call(0.0)
		if s0 > -20 and s0 < W + 20:
			draw_rect(Rect2(s0 - 2, horizon, 4, H - horizon), Color(1, 1, 1, 0.9))
			_tree(s0 + 1.6 * ppm, horizon - 10, ppm)
		# finish line: amber beam marked 1,000 m
		var f0: float = sx.call(KMSim.FINISH)
		if f0 > -40 and f0 < W + 40:
			var beam := UI.AMBER if not crossing else Color("#fff2b0")
			draw_rect(Rect2(f0 - 3, horizon - 70, 6, H - horizon + 70), beam)
			draw_rect(Rect2(f0 - 14, horizon - 90, 28, 22), Color("#0b1326"))
			draw_string(font, Vector2(f0 + 10, horizon - 74), "FINISH 1,000 M", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.AMBER)
		if crossing:
			draw_rect(Rect2(0, 0, W, H), UI.AMBER, false, 6.0)
		# cars
		o_spr.fit(ppm * 0.86)
		o_spr.position = Vector2(sx.call(os.x), far_y)
		o_spr.set_wheel_angle(os.wheel)
		o_spr.set_pitch(clampf(os.a / 9.81 * 0.025, -0.02, 0.035))
		p_spr.fit(ppm)
		p_spr.position = Vector2(sx.call(ps.x), near_y)
		p_spr.set_wheel_angle(ps.wheel)
		p_spr.set_pitch(clampf(ps.a / 9.81 * 0.025, -0.02, 0.035))
		# opponent off-screen marker
		var ox: float = sx.call(os.x)
		if not replay and (ox > W + 10 or ox < -150.0):
			var gap: float = os.x - ps.x
			var txt := "%s %+.1f m %s" % [String(view.o_car.model), gap, "▶" if gap > 0 else "◀"]
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var bxr := Rect2(W - tw - 30 if gap > 0 else 10, far_y - 60, tw + 20, 34)
			draw_rect(bxr, Color("#0b1326"))
			draw_rect(bxr, UI.BLUE, false, 2)
			draw_string(font, bxr.position + Vector2(10, 24), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#7fb6ff"))

	func _tree(x: float, base: float, ppm: float) -> void:
		var r := view.race
		var t := r.t()
		var s := ppm / 60.0
		var w := 46.0 * s
		var h := 170.0 * s
		draw_rect(Rect2(x - w / 2, base - h, w, h), Color("#14171c"))
		draw_rect(Rect2(x - 2 * s, base, 4 * s, 24 * s), Color("#14171c"))
		var staged := r.phase != "pre"
		for row in 7:
			for col in 2:
				var lit := Color("#2a2e35")
				var cy := base - h + 14 * s + row * 22 * s
				if row < 2 and staged:
					lit = Color.WHITE
				elif row >= 2 and row < 5 and not r.tree.is_empty() and t >= r.tree.amber[row - 2]:
					lit = UI.AMBER
				elif row == 5 and not r.tree.is_empty() and t >= r.tree.green:
					lit = UI.GREEN if not r.lanes[col].red else Color("#2a2e35")
				elif row == 6 and r.lanes[col].red:
					lit = UI.RED
				draw_circle(Vector2(x - 11 * s + col * 22 * s, cy), 8 * s, lit)
