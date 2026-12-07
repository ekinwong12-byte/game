extends Node
## Autoload "Sound": sound effects and background music.
##   Sound.play("pickup")                 a sound effect (a little random pitch keeps it lively)
##   Sound.blip(1.3)                      a talking blip for dialogue at a given pitch
## Music follows the clock: "Sunny Paws" by day, "Starry Pond" at night, "Cozy Corner" at home.
## All audio is synthesized by tools/make_audio.py.

const DIR := "res://assets/audio/"
const MUSIC_DB := -9.0
const FADE := 2.0

var _streams := {}
var _pool: Array = []
var _next := 0
var _music_a := AudioStreamPlayer.new()
var _music_b := AudioStreamPlayer.new()
var _current := ""
var _check := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(10):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	for m in [_music_a, _music_b]:
		m.volume_db = -80.0
		add_child(m)


func _stream(name_: String) -> AudioStream:
	if _streams.has(name_):
		return _streams[name_]
	var path := DIR + name_ + ".ogg"
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = name_.begins_with("music")
	_streams[name_] = s
	return s


func play(name_: String, vol_db := 0.0, pitch := 1.0, wobble := 0.06) -> void:
	if not Game.sfx_on:
		return
	var s := _stream(name_)
	if s == null:
		return
	var p: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = pitch * randf_range(1.0 - wobble, 1.0 + wobble)
	p.play()


func blip(pitch: float) -> void:
	play("blip", -6.0, pitch, 0.12)


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 1.0
		_update_music()
	var target_a := MUSIC_DB if Game.music_on and _music_a.has_meta("on") else -80.0
	var target_b := MUSIC_DB if Game.music_on and _music_b.has_meta("on") else -80.0
	_music_a.volume_db = move_toward(_music_a.volume_db, target_a, delta * 80.0 / FADE)
	_music_b.volume_db = move_toward(_music_b.volume_db, target_b, delta * 80.0 / FADE)
	for m in [_music_a, _music_b]:
		if m.volume_db <= -79.0 and not m.has_meta("on") and m.playing:
			m.stop()


func _wanted_track() -> String:
	if Game.world != null and Game.world.has_method("is_inside") and Game.world.is_inside():
		return "music_home"
	var h: float = Game.hour()
	if h >= 19.5 or h < 5.5:
		return "music_night"
	return "music_day"


func _update_music() -> void:
	var want := _wanted_track()
	if want == _current:
		return
	_current = want
	var s := _stream(want)
	if s == null:
		return
	# Crossfade: the quiet player takes the new song, the loud one fades out.
	var incoming := _music_b if _music_a.has_meta("on") else _music_a
	var outgoing := _music_a if incoming == _music_b else _music_b
	if outgoing.has_meta("on"):
		outgoing.remove_meta("on")
	incoming.set_meta("on", true)
	incoming.stream = s
	incoming.volume_db = -40.0
	incoming.play()
