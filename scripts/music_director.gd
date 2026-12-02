class_name MusicDirector
extends Node
## Picks the background music by time of day and asks the AudioManager autoload to play it:
## seamless loops that crossfade (morning cafe, lo-fi
## afternoon, bossa-nova evening, late-night jazz) plus a title-screen waltz.
## Tracks are synthesized by tools/make_music.py and tools/make_audio.py.

const TRACKS := {
	"title": "res://audio/music_title.ogg",
	"morning": "res://audio/music_morning.ogg",
	"afternoon": "res://audio/chill_bistro.ogg",
	"evening": "res://audio/music_evening.ogg",
	"night": "res://audio/music_night.ogg",
	"festival": "res://audio/music_festival.ogg",   # while a festival rush is on (tools/make_event_audio.py)
}
const FADE := 4.0
const LEVEL := -9.0

var game
var _check := 0.0
var paused: bool:
	get:
		return AudioManager.music_paused
var current: String:
	get:
		return AudioManager.current_music


func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS


func track_for_hour(h: float) -> String:
	if h < 11.0:
		return "morning"
	if h < 17.0:
		return "afternoon"
	if h < 20.0:
		return "evening"
	return "night"


## Crossfades to a track (no-op if it's already playing, even across scene reloads).
func play(track: String, fade := FADE) -> void:
	if TRACKS.has(track):
		AudioManager.play_music(TRACKS[track], fade)


func set_paused(on: bool) -> void:
	AudioManager.set_music_paused(on)


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or game == null:
		return
	_check = 1.0
	if game.ui and game.ui.title_layer:
		play("title", 1.5)
	elif game.event_tip_mult > 1.0:
		play("festival", 2.0)
	else:
		play(track_for_hour(game.hour()))
