class_name Motor
extends RefCounted
## Deterministic mono powertrain synth: a sample-for-sample port of audio/engine.js (the supplied
## drag-motor voice). One instance per car, fed rpm / throttle / boostBar / speedKmh / slip.

const PROFILES := {
	"triple": [3, 0.93, 800], "four": [4, 1.0, 850], "boxer": [4, 0.86, 800],
	"five": [5, 1.02, 850], "six": [6, 1.14, 800], "v6": [6, 0.90, 780], "rotary": [2, 1.43, 950],
}


class Resonance:
	var b: float
	var a: float
	var c: float
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0

	func _init(rate: float, hz: float, q: float) -> void:
		var w := TAU * hz / rate
		var alpha := sin(w) / (2.0 * q)
		b = alpha / (1.0 + alpha)
		a = 2.0 * cos(w) / (1.0 + alpha)
		c = (1.0 - alpha) / (1.0 + alpha)

	func run(x: float) -> float:
		var y := b * (x - x2) + a * y1 - c * y2
		x2 = x1; x1 = x; y2 = y1; y1 = y
		return y


var rate: float
var voice: Dictionary
var family: String
var count: int
var tone: float
var tail: Resonance
var collector: Resonance
var intake: Resonance
var response: float
var spool_rate: float
var unequal: bool
var bass: float
var step_cam: bool
var prev_input := 0.0
var ac := 0.0
var phase := 0.0
var spool_phase := 0.0
var whine := 0.0
var lcg := 73561
var rpm := 850.0
var load_s := 0.0
var boost := 0.0
var road := 0.0
var noise_low := 0.0
var pipe_a := 0.0
var pipe_b := 0.0
var release := 0.0
var shift := 0.0
var launch := 0.0
var beep := 0.0
var beep_hz := 600.0
var time := 0.0
var inputs := {"rpm": 850.0, "throttle": 0.0, "boostBar": 0.0, "speedKmh": 0.0, "slip": 0.0}


func _init(sample_rate: float, profile_id: String, v: Dictionary) -> void:
	rate = sample_rate
	voice = v
	family = v.get("family", "four")
	var p: Array = PROFILES.get(family, PROFILES.four)
	count = p[0]
	tone = p[1]
	rpm = p[2]
	inputs.rpm = rpm
	var ex: float = v.get("exhaustHz", 150.0)
	var ih: float = v.get("intakeHz", 900.0)
	tail = Resonance.new(rate, ex, 1.8)
	collector = Resonance.new(rate, ex * 2.67, 1.15)
	intake = Resonance.new(rate, ih, 2.1)
	response = 35.0 + float(v.redline) / 420.0 - float(v.litres) * 4.0
	spool_rate = 10.0 - float(v.litres)
	var re := RegEx.new()
	re.compile("gc8|legacy")
	unequal = family == "boxer" and re.search(profile_id) != null
	bass = 0.75 + 0.16 * float(v.litres)
	re.compile("honda-.*(type-r|s2000|sir|nsx|euro-r)|mivec|fto|altezza")
	step_cam = re.search(profile_id) != null


func update(state: Dictionary) -> void:
	var prev_t: float = inputs.throttle
	var prev_b: float = inputs.boostBar
	for k in state.keys():
		inputs[k] = state[k]
	if prev_t - float(inputs.throttle) > 0.42 and prev_b > 0.18:
		event("lift", minf(1.0, prev_b))


func event(kind: String, strength: float = 1.0) -> void:
	match kind:
		"lift":
			release = maxf(release, strength)
		"shift":
			shift = 0.12
			if boost > 0.18:
				release = minf(0.95, boost)
		"launch":
			launch = 0.16
		"amber", "green":
			beep = 0.12
			beep_hz = 1040.0 if kind == "green" else 590.0


func sample() -> float:
	var dt := 1.0 / rate
	time += dt
	lcg = (lcg * 1664525 + 1013904223) & 0xFFFFFFFF
	var noise := float(lcg) / 2147483648.0 - 1.0
	noise_low += 0.14 * (noise - noise_low)
	rpm += (clampf(inputs.rpm, 0.0, 13000.0) - rpm) * minf(1.0, dt * response)
	load_s += (clampf(inputs.throttle, 0.0, 1.0) - load_s) * minf(1.0, dt * 40.0)
	boost += (clampf(inputs.boostBar, 0.0, 3.0) - boost) * minf(1.0, dt * spool_rate)
	road += (maxf(0.0, inputs.speedKmh) / 260.0 - road) * minf(1.0, dt * 10.0)
	var wobble := 0.005 * sin(TAU * 5.7 * time) * (1.0 - load_s)
	var rev := rpm / 60.0
	phase = fmod(phase + rev * dt * (1.0 + wobble) / 2.0, 1.0)
	var cut := 0.30 if shift > 0.055 else 1.0
	var ld := load_s * cut
	var pulse := 0.0
	var cycles := 2.0 if family == "rotary" else 1.0
	var ih: float = voice.get("intakeHz", 900.0)
	for j in count:
		var skew := 0.0
		if unequal:
			skew = (j % 2) * 0.047
		elif family == "v6":
			skew = (j % 2) * 0.019
		var p := fmod(phase * cycles - float(j) / count - skew + 2.0, 1.0) * count
		pulse += (1.0 + 0.035 * sin(8.0 * j)) * exp(-p * (4.4 + ld * 1.8)) * sin(p * (8.1 + ih * 0.0018))
	var valve_lift := 1.0
	if step_cam:
		valve_lift = 1.0 + 0.65 * clampf((rpm / float(voice.redline) - 0.65) * 8.0, 0.0, 1.0)
	var inp := pulse * (0.52 + 0.79 * ld) + noise_low * 0.055 * ld
	pipe_a += minf(0.91, dt * (1450.0 + rev * 6.0) * tone) * (inp - pipe_a)
	pipe_b += minf(0.90, dt * 870.0 * tone) * (pipe_a - pipe_b)
	spool_phase = fmod(spool_phase + (850.0 + boost * (2600.0 + ih) + rpm * 0.06) * dt, 1.0)
	whine = fmod(whine + (90.0 + rev * 4.6) * dt, 1.0)
	var turbo := minf(1.0, boost) * (0.044 * sin(TAU * spool_phase) + 0.05 * noise_low)
	var dump := release * (noise - noise_low) * (0.20 + 0.06 * sin(time * (68.0 + float(voice.get("exhaustHz", 150.0)) * 0.2)))
	release *= exp(-dt * 9.0)
	var shift_hit := noise_low * 0.40 if shift > 0.095 else 0.0
	shift = maxf(0.0, shift - dt)
	launch = maxf(0.0, launch - dt)
	var slip := minf(1.0, maxf(0.0, inputs.slip) + launch * 2.0)
	var tyre := slip * (0.08 * sin(TAU * (1260.0 * time + 0.52 * sin(time * 71.0))) + 0.2 * noise_low)
	var bp := 0.0
	if beep > 0.0:
		bp = 0.14 * minf(1.0, minf(beep * 80.0, (0.12 - beep) * 100.0)) * sin(TAU * beep_hz * time)
	beep = maxf(0.0, beep - dt)
	var exhaust := tail.run(inp) * bass + collector.run(inp) * (0.35 + 0.28 * ld)
	var intk := intake.run(pulse + 0.33 * noise_low) * ld * valve_lift
	var mix := pipe_a * 0.68 + pipe_b * 0.35 + exhaust * 0.85 + intk * 0.58
	ac = 0.997 * ac + mix - prev_input
	prev_input = mix
	return tanh(1.65 * (ac + turbo + dump + shift_hit + tyre + bp + road * (0.14 * noise_low + 0.025 * sin(TAU * whine)))) * 0.86
