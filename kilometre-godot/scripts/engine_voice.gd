class_name EngineVoice
extends AudioStreamPlayer
## Streams one car's Motor through an AudioStreamGenerator. The far-lane opponent is quieter,
## low-passed (2.6 kHz) and panned, like the browser version.

const RATE := 22050.0

var motor: Motor
var level := 0.5
var far := false
var _pb: AudioStreamGeneratorPlayback
var _lp := 0.0
var _lp_k := 1.0
var _fade := 1.0
var _fade_to := 1.0


func setup(car: Dictionary, lvl: float, is_far: bool, rate: float = RATE) -> void:
	motor = Motor.new(rate, car.engineProfile, car.voice)
	level = lvl
	far = is_far
	_lp_k = 1.0 - exp(-TAU * 2600.0 / rate) if far else 1.0
	bus = _engine_bus()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = rate
	gen.buffer_length = 0.12
	stream = gen
	play()
	_pb = get_stream_playback() as AudioStreamGeneratorPlayback


func feed(state: Dictionary) -> void:
	if motor:
		motor.update(state)


func event(kind: String) -> void:
	if motor:
		motor.event(kind)


func fade(to: float) -> void:
	_fade_to = to


func _process(_delta: float) -> void:
	if _pb == null or motor == null:
		return
	var master: float = 0.0 if KM.settings.muted else float(KM.settings.volume)
	var gain := level * master * master
	var pan_l := 0.8 if far else 1.0
	var pan_r := 1.0 if far else 1.0
	var n := _pb.get_frames_available()
	for i in n:
		_fade += (_fade_to - _fade) * 0.0005
		var s := motor.sample()
		_lp += _lp_k * (s - _lp)
		var o := _lp * gain * _fade
		_pb.push_frame(Vector2(o * pan_l, o * pan_r))


## One shared "Engine" bus: a short outdoor reverb (pit wall and grandstand), a compressor to glue the
## layers like a real recording, and a hard limiter so two cars at full noise never clip.
static func _engine_bus() -> StringName:
	var bus_name := &"Engine"
	if AudioServer.get_bus_index(bus_name) >= 0:
		return bus_name
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, &"Master")
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.42
	rev.damping = 0.55
	rev.spread = 0.8
	rev.hipass = 0.15
	rev.wet = 0.14
	rev.dry = 1.0
	rev.predelay_msec = 35.0
	AudioServer.add_bus_effect(idx, rev)
	var comp := AudioEffectCompressor.new()
	comp.threshold = -14.0
	comp.ratio = 3.5
	comp.attack_us = 2000.0
	comp.release_ms = 120.0
	comp.gain = 3.0
	AudioServer.add_bus_effect(idx, comp)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(idx, lim)
	return bus_name

