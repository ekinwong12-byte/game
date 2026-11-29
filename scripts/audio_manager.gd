extends Node
## AudioManager (autoload): the one place that plays music and sound, so audio survives scene
## reloads (New Game, bankruptcy) without duplicated or overlapping music.
##
## Buses (default_bus_layout.tres): Master > Music, Master > SFX > Ambience.
##
## Web builds:
## - Browsers keep audio locked until the player first clicks, taps or presses a key. Music and
##   ambient loops requested before that are remembered and started on the first interaction.
## - Every sound is a pre-rendered WAV in res://audio (made from tools/make_audio.py and
##   tools/make_music.py, compressed with QOA on import). On the web, Godot plays WAVs with
##   Sample playback: the browser itself plays them, so sound never stutters when the frame rate
##   drops (battery saver, busy scenes). OGG can't be played as a sample: it would fall back to
##   Stream playback, which Godot only refills once per frame and which goes silent at low fps.
## - Nothing is generated at runtime, so no AudioStreamGenerator is needed.

const MUSIC_LEVEL := -9.0
const BUSES := ["Master", "Music", "SFX", "Ambience"]

var unlocked := false
var music_paused := false
var current_music := ""

var _music: Array[AudioStreamPlayer] = []
var _active := 0
var _music_tween: Tween
var _sfx := {}           # name -> {"players": [AudioStreamPlayer], "next": int}
var _loops := {}         # name -> AudioStreamPlayer
var _streams := {}       # path -> AudioStream


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	# outside the browser there is nothing to unlock
	unlocked = not OS.has_feature("web")
	_web_test_hook()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Music%d" % i
		p.bus = "Music"
		p.volume_db = -80.0
		add_child(p)
		_music.append(p)


## The bus layout normally provides these; create any that are missing (older projects).
func _ensure_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, "SFX" if b == "Ambience" else "Master")


# ===================================================================== unlock
func _input(event: InputEvent) -> void:
	if unlocked:
		return
	var gesture: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventKey and event.pressed)
	if gesture:
		_unlock()


func _unlock() -> void:
	unlocked = true
	print("[audio] unlocked by the first interaction; music: ", current_music)
	# start (or restart) what should already be playing
	if current_music != "":
		var p := _music[_active]
		if not p.playing:
			p.play()
		p.stream_paused = music_paused
		_fade_to(p, MUSIC_LEVEL, 1.2)
	for n in _loops:
		var lp: AudioStreamPlayer = _loops[n]
		if lp.get_meta("looping", false) and not lp.playing:
			lp.play()


## Loads a sound, preferring the WAV version of an .ogg path (see the note at the top).
func _load(path: String) -> AudioStream:
	if not _streams.has(path):
		var wav := path.get_basename() + ".wav"
		_streams[path] = load(wav if ResourceLoader.exists(wav) else path)
	return _streams[path]


static func _set_loop(stream: AudioStream, on: bool) -> void:
	if stream is AudioStreamOggVorbis:
		stream.loop = on
	elif stream is AudioStreamWAV:
		var w: AudioStreamWAV = stream
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD if on else AudioStreamWAV.LOOP_DISABLED
		w.loop_begin = 0
		w.loop_end = int(round(w.get_length() * w.mix_rate)) if on else 0


# ====================================================================== music
## Crossfades to a music track. Asking for the track that is already playing does nothing,
## so scenes can call this freely without restarting or doubling the music.
func play_music(path: String, fade := 4.0) -> void:
	if path == current_music:
		return
	current_music = path
	var stream := _load(path)
	_set_loop(stream, true)
	var old := _music[_active]
	_active = 1 - _active
	var nxt := _music[_active]
	nxt.stop()
	nxt.stream = stream
	nxt.volume_db = -40.0
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if unlocked:
		nxt.play()
		nxt.stream_paused = music_paused
		_music_tween.tween_property(nxt, "volume_db", MUSIC_LEVEL, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old.playing:
		_music_tween.tween_property(old, "volume_db", -60.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_music_tween.chain().tween_callback(old.stop)
	if not unlocked and not old.playing:
		_music_tween.kill()   # nothing to fade yet: the track starts on the first interaction


func _fade_to(p: AudioStreamPlayer, db: float, t: float) -> void:
	var tw := create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(p, "volume_db", db, t)


func set_music_paused(on: bool) -> void:
	music_paused = on
	for p in _music:
		p.stream_paused = on


func stop_music() -> void:
	current_music = ""
	for p in _music:
		p.stop()


# ==================================================================== effects
## Registers a one-shot effect. `voices` players are pooled so quick repeats overlap
## instead of cutting each other off.
func register_sfx(sound: String, path: String, volume_db := 0.0, voices := 4, bus := "SFX") -> void:
	if _sfx.has(sound):
		return
	var players: Array = []
	for i in voices:
		var p := AudioStreamPlayer.new()
		p.volume_db = volume_db
		p.bus = bus
		# add to the tree BEFORE assigning the stream: on the web, a stream only gets registered
		# with the browser as a sample when it's set on a player that is already in the tree
		add_child(p)
		p.stream = _load(path)
		players.append(p)
	_sfx[sound] = {"players": players, "next": 0}


func play_sfx(sound: String, pitch_jitter := 0.06) -> void:
	if not unlocked or not _sfx.has(sound):
		return
	var s: Dictionary = _sfx[sound]
	var p: AudioStreamPlayer = s.players[s.next]
	s.next = (s.next + 1) % s.players.size()
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.play()


# ===================================================================== loops
## A named, persistent sound (ambience, the kitchen sizzle, thunder). Asking again for the same
## name returns the existing player, so reloading a scene never stacks a second copy.
## Callers fade it with volume_db.
func loop(sound: String, path: String, bus := "Ambience", looping := true, volume_db := -80.0) -> AudioStreamPlayer:
	if _loops.has(sound) and is_instance_valid(_loops[sound]):
		return _loops[sound]
	var stream := _load(path)
	_set_loop(stream, looping)
	var p := AudioStreamPlayer.new()
	p.name = "Loop_" + sound
	p.bus = bus
	p.volume_db = volume_db
	p.set_meta("looping", looping)
	add_child(p)
	p.stream = stream   # after add_child: see register_sfx
	if looping and unlocked:
		p.play()
	_loops[sound] = p
	return p


## Plays a non-looping named sound (e.g. thunder) if audio is unlocked.
func play_loop_once(sound: String) -> void:
	if unlocked and _loops.has(sound):
		_loops[sound].play()


# ==================================================================== volumes
## 0..1 linear volume for a bus (Master, Music, SFX).
func set_volume(bus: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(idx, linear <= 0.001)


func get_volume(bus: String) -> float:
	var idx := AudioServer.get_bus_index(bus)
	return db_to_linear(AudioServer.get_bus_volume_db(idx)) if idx != -1 else 1.0


# ============================================================== web test hook
var _js_cb


## Only when the page URL contains ?audiotest: lets an automated browser test trigger sounds
## (window.bistroAudio("sfx:coin"), "music:<path>", "state") and read back what is playing.
func _web_test_hook() -> void:
	if not OS.has_feature("web"):
		return
	var search = JavaScriptBridge.eval("window.location.search", true)
	if typeof(search) != TYPE_STRING or not "audiotest" in search:
		return
	_js_cb = JavaScriptBridge.create_callback(_on_js)
	JavaScriptBridge.get_interface("window").bistroAudio = _js_cb


func _on_js(args: Array) -> void:
	var cmd: String = str(args[0]) if args.size() > 0 else ""
	if cmd.begins_with("sfx:"):
		play_sfx(cmd.substr(4), 0.0)
	elif cmd.begins_with("music:"):
		play_music(cmd.substr(6), 0.5)
	elif cmd.begins_with("sfxbus:"):
		var pr := cmd.substr(7).split(":")
		for pl in _sfx[pr[0]].players:
			pl.bus = pr[1]
		play_sfx(pr[0], 0.0)
	elif cmd == "cam":
		var cam = get_viewport().get_camera_3d()
		if cam and "zoom" in cam:
			print("[cam] zoom=%.3f target=%.3f focus=%s fps=%d" % [cam.zoom, cam._target_zoom, cam.focus.snapped(Vector3.ONE * 0.01), Engine.get_frames_per_second()])
		return
	elif cmd.begins_with("vol:"):
		var parts := cmd.substr(4).split("=")
		set_volume(parts[0], float(parts[1]))
	var playing: Array = []
	for p in _music:
		if p.playing:
			playing.append("%s@%.0fdB" % [p.stream.resource_path.get_file(), p.volume_db])
	var buses: Array = []
	for i in AudioServer.bus_count:
		buses.append("%s %.1fdB%s" % [AudioServer.get_bus_name(i), AudioServer.get_bus_volume_db(i), " muted" if AudioServer.is_bus_mute(i) else ""])
	var loops: Array = []
	for n in _loops:
		var lp: AudioStreamPlayer = _loops[n]
		loops.append("%s %s %.0fdB" % [n, "on" if lp.playing else "off", lp.volume_db])
	print("[audio] state unlocked=%s time_scale=%.1f music=%s buses=%s loops=%s" % [unlocked, Engine.time_scale, playing, buses, loops])
