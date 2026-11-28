class_name MusicDirector
extends Node
## Background music: seamless loops that crossfade by time of day (morning cafe, lo-fi
## afternoon, bossa-nova evening, late-night jazz) plus a title-screen waltz.
## Tracks are synthesized by tools/make_music.py and tools/make_audio.py.

const TRACKS := {
	"title": "res://audio/music_title.ogg",
	"morning": "res://audio/music_morning.ogg",
	"afternoon": "res://audio/chill_bistro.ogg",
	"evening": "res://audio/music_evening.ogg",
	"night": "res://audio/music_night.ogg",
}
const FADE := 4.0
const LEVEL := -9.0

var game
var current := ""
var paused := false
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _check := 0.0


func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -80.0
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)


func track_for_hour(h: float) -> String:
	if h < 11.0:
		return "morning"
	if h < 17.0:
		return "afternoon"
	if h < 20.0:
		return "evening"
	return "night"


## Crossfades to a track (no-op if it's already playing).
func play(track: String, fade := FADE) -> void:
	if track == current or not TRACKS.has(track):
		return
	current = track
	var stream: AudioStreamOggVorbis = load(TRACKS[track])
	stream.loop = true
	var old := _players[_active]
	_active = 1 - _active
	var nxt := _players[_active]
	nxt.stream = stream
	nxt.volume_db = -40.0
	nxt.play()
	nxt.stream_paused = paused
	var tw := Visuals.ui_tween(self).set_parallel()
	tw.tween_property(nxt, "volume_db", LEVEL, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(old.stop)


func set_paused(on: bool) -> void:
	paused = on
	for p in _players:
		p.stream_paused = on


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or game == null:
		return
	_check = 1.0
	if game.ui and game.ui.title_layer:
		play("title", 1.5)
	else:
		play(track_for_hour(game.hour()))
