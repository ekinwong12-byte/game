class_name KMSim
extends RefCounted
## KILOMETRE drag-race simulation — a line-for-line port of sim.js (fixed 1/120 s step, SI units).
## Cars, builds and specs are Dictionaries so they serialise straight to JSON for save files.

const DT := 1.0 / 120.0
const R := 0.31
const LIMIT := 7800.0
const IDLE := 900.0
const BOG_FLOOR := 1100.0
const G := 9.81
const RHO := 1.2
const CRR := 0.013
const RPM2W := PI / 30.0
const CLUTCH_TIME := 0.30
const CLUTCH_CAP := 1.6
const KINETIC := 0.8
const TRACK_PREP := 1.3
const TURBO_GAIN := 0.55
const REV_RATE := 3000.0
const FINISH := 1000.0
const SPLITS := [["ft60", 18.288], ["m400", 400.0], ["m800", 800.0], ["m1000", 1000.0]]

const CURVE_RPM := [800.0, 1500.0, 2500.0, 3500.0, 4500.0, 5500.0, 6500.0, 7200.0, 7800.0]
const CURVE_T := [0.50, 0.62, 0.76, 0.88, 0.97, 1.00, 0.95, 0.88, 0.80]

const INTAKE := [{"name": "Stock", "mul": 1.0}, {"name": "Street", "mul": 1.02}, {"name": "Race", "mul": 1.04}]
const EXHAUST := [{"name": "Stock", "mul": 1.0}, {"name": "Street", "mul": 1.02}, {"name": "Race", "mul": 1.04}]
const TYRES := {"street": {"name": "Street", "mu": 0.95}, "semi": {"name": "Semi-slick", "mu": 1.15}, "drag": {"name": "Drag radial", "mu": 1.4}}
const WEIGHT := [{"name": "Stock", "cut": 0.0}, {"name": "Stage 1", "cut": 0.05}, {"name": "Stage 2", "cut": 0.10}]
const TRANS := {"street": {"name": "Street", "shift": 0.300}, "sport": {"name": "Sport", "shift": 0.210}, "race": {"name": "Race", "shift": 0.120}}
const RIMS := ["stock", "six-spoke", "classic", "split", "mesh", "disc"]
const STOCK_GEARS := [3.10, 2.05, 1.45, 1.10, 0.90, 0.76]
const CDA := {"h": 0.66, "s": 0.68, "c": 0.62, "f": 0.60, "m": 0.58, "r": 0.64, "v": 0.95, "w": 0.72, "u": 0.92}
const EFF := {"FWD": 0.88, "RWD": 0.86, "AWD": 0.80}
const DIFFICULTY := {
	"easy": {"name": "Easy", "react": [0.30, 0.06, 0.19], "shiftSd": 450.0, "shiftBias": -300.0, "launchSd": 700.0},
	"medium": {"name": "Medium", "react": [0.21, 0.04, 0.13], "shiftSd": 220.0, "shiftBias": -90.0, "launchSd": 350.0},
	"hard": {"name": "Hard", "react": [0.145, 0.022, 0.10], "shiftSd": 80.0, "shiftBias": 0.0, "launchSd": 120.0},
}
const PRESETS := {
	"perodua-myvi-se": {"label": "Street Myvi", "patch": {"intake": 1, "exhaust": 1, "tyres": "semi", "fd": 4.55, "launch": 4300, "look": {"paint": "#e8e4d8", "rim": "split", "rimColor": "#2b2f33", "low": true, "stripe": true}}},
	"proton-satria-gti": {"label": "Turbo Satria", "patch": {"turbo": true, "boost": 1.0, "tyres": "drag", "intake": 1, "exhaust": 1, "launch": 4500, "look": {"paint": "#fa773e", "rim": "mesh", "kit": "wide", "wing": true}}},
	"nissan-skyline-gt-r-r34": {"label": "Long-legged R34", "patch": {"trans": "sport", "fd": 3.55, "gears": [3.05, 1.98, 1.42, 1.10, 0.90, 0.76], "launch": 4500, "look": {"kit": "wide", "rim": "six-spoke", "rimColor": "#d9b64a"}}},
}


static func curve(rpm: float) -> float:
	if rpm <= CURVE_RPM[0]:
		return CURVE_T[0]
	for i in range(1, CURVE_RPM.size()):
		if rpm <= CURVE_RPM[i]:
			var f: float = (rpm - CURVE_RPM[i - 1]) / (CURVE_RPM[i] - CURVE_RPM[i - 1])
			return CURVE_T[i - 1] + f * (CURVE_T[i] - CURVE_T[i - 1])
	return CURVE_T[CURVE_T.size() - 1]


static func car_limit(car: Dictionary) -> float:
	var red: float = float(car.get("voice", {}).get("redline", LIMIT))
	return clampf(red, 5800.0, 9500.0)


static func factory_boost(car: Dictionary) -> float:
	var b: float = float(car.get("voice", {}).get("boostBar", 0.0))
	return round(clampf(b, 0.2, 1.6) * 20.0) / 20.0 if b > 0.0 else 0.0


static func boost_blend(rpm: float) -> float:
	var t := clampf((rpm - 3200.0) / 1300.0, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func round2(v: float) -> float:
	return round(v * 100.0) / 100.0


static func snap(v: float, step: float, lo: float, hi: float) -> float:
	return clampf(round(v / step) * step, lo, hi)


static func stock_final_drive(car: Dictionary) -> float:
	var hp: float = car.hp
	return 4.15 if hp < 90 else (4.05 if hp < 160 else (3.90 if hp < 240 else 3.70))


static func stock_look() -> Dictionary:
	return {"paint": null, "rimColor": "#c8ccd0", "rim": "stock", "kit": "stock", "wing": false, "low": false, "stripe": false, "stripeColor": "#f2f2ea"}


static func stock_build(car: Dictionary) -> Dictionary:
	var fb := factory_boost(car)
	return {"intake": 0, "exhaust": 0, "turbo": fb > 0.0, "boost": round2(snap(fb, 0.05, 0.2, 1.6)) if fb > 0.0 else 0.8,
		"tyres": "street", "weight": 0, "trans": "street", "fd": stock_final_drive(car), "gears": STOCK_GEARS.duplicate(),
		"launch": 4000, "look": stock_look()}


static func preset_build(car: Dictionary):
	if not PRESETS.has(car.id):
		return null
	var p: Dictionary = PRESETS[car.id].patch
	var b := stock_build(car)
	for k in p.keys():
		if k != "look":
			b[k] = p[k]
	var look := stock_look()
	for k in p.get("look", {}).keys():
		look[k] = p.look[k]
	b.look = look
	if p.has("gears"):
		b.gears = (p.gears as Array).duplicate()
	return normalize_build(car, b)


static func _hex(v, d):
	if typeof(v) == TYPE_STRING and (v as String).length() == 7 and (v as String).begins_with("#") and (v as String).substr(1).is_valid_hex_number():
		return (v as String).to_lower()
	return d


static func _num(v, d: float) -> float:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return float(v)
	return d


static func normalize_build(car: Dictionary, raw) -> Dictionary:
	var s := stock_build(car)
	var b: Dictionary = raw if typeof(raw) == TYPE_DICTIONARY else {}
	var look: Dictionary = s.look.duplicate()
	for k in (b.get("look", {}) as Dictionary).keys():
		look[k] = b.look[k]
	var gears: Array = s.gears
	if typeof(b.get("gears")) == TYPE_ARRAY and (b.gears as Array).size() == 6:
		var ok := true
		for g in b.gears:
			if not (typeof(g) == TYPE_FLOAT or typeof(g) == TYPE_INT) or float(g) <= 0.0:
				ok = false
		if ok:
			gears = []
			for g in b.gears:
				gears.append(round2(float(g)))
	var intake := int(_num(b.get("intake"), 0))
	var exhaust := int(_num(b.get("exhaust"), 0))
	var weight := int(_num(b.get("weight"), 0))
	return {
		"intake": intake if intake in [0, 1, 2] else 0,
		"exhaust": exhaust if exhaust in [0, 1, 2] else 0,
		"turbo": true if factory_boost(car) > 0.0 else bool(b.get("turbo", false)),
		"boost": round2(snap(_num(b.get("boost"), s.boost), 0.05, 0.2, 1.6)),
		"tyres": b.tyres if TYRES.has(b.get("tyres", "")) else "street",
		"weight": weight if weight in [0, 1, 2] else 0,
		"trans": b.trans if TRANS.has(b.get("trans", "")) else "street",
		"fd": round2(snap(_num(b.get("fd"), s.fd), 0.05, 3.0, 5.0)),
		"gears": gears,
		"launch": int(snap(_num(b.get("launch"), s.launch), 100.0, 2000.0, 6500.0)),
		"look": {
			"paint": _hex(look.get("paint"), null), "rimColor": _hex(look.get("rimColor"), "#c8ccd0"),
			"rim": look.rim if look.get("rim", "") in RIMS else "stock", "kit": "wide" if look.get("kit", "") == "wide" else "stock",
			"wing": bool(look.get("wing", false)), "low": bool(look.get("low", false)), "stripe": bool(look.get("stripe", false)),
			"stripeColor": _hex(look.get("stripeColor"), "#f2f2ea"),
		},
	}


## Returns "" when ratios are valid, else a human explanation.
static func validate_gears(gears: Array) -> String:
	for i in 6:
		var g := float(gears[i])
		if g < 0.5 or g > 5.0:
			return "Gear %d needs a ratio between 0.50 and 5.00." % (i + 1)
	for i in range(1, 6):
		if float(gears[i]) >= float(gears[i - 1]):
			return "Gear %d (%.2f) overlaps gear %d (%.2f). Each gear must be taller than the one before it." % [i + 1, gears[i], i, gears[i - 1]]
	return ""


static func engine_torque(spec: Dictionary, rpm: float, boost_now: float) -> float:
	return curve(rpm * LIMIT / spec.limit) * spec.tScale * spec.torqueMul * (1.0 + TURBO_GAIN * boost_now)


static func compute_spec(car: Dictionary, raw) -> Dictionary:
	var b := normalize_build(car, raw)
	var fb := factory_boost(car)
	var kit: bool = b.turbo and fb == 0.0
	var mass: float = float(car.kg) * (1.0 - WEIGHT[b.weight].cut) + (18.0 if kit else 0.0)
	var drive: String = car.drive
	var body: String = car.body
	var spec := {
		"car": car, "build": b, "mass": mass, "limit": car_limit(car), "factoryBoost": fb, "turboKit": kit,
		"tScale": 1.0, "torqueMul": INTAKE[b.intake].mul * EXHAUST[b.exhaust].mul,
		"turbo": b.turbo, "boost": b.boost if b.turbo else 0.0,
		"mu": TYRES[b.tyres].mu, "shiftTime": TRANS[b.trans].shift,
		"fd": b.fd, "gears": (b.gears as Array).duplicate(), "launch": float(b.launch),
		"cdA": CDA.get(body, 0.68), "drive": drive, "eff": EFF.get(drive, 0.86),
		"frontFrac": 0.61 if drive == "FWD" else (0.42 if body == "m" else (0.5 if body == "r" else 0.53)),
		"hL": 0.24 if body == "v" or body == "u" else 0.18,
		"Ie": 0.10 + float(car.hp) * 0.00035,
		"mw": (4.0 if drive == "AWD" else 2.0) * 1.1 / (R * R),
	}
	# scale the curve so the stock engine (factory boost included) makes its rated hp
	var ref := {"limit": spec.limit, "tScale": 1.0, "torqueMul": 1.0}
	var m := 0.0
	var r := 800.0
	while r <= spec.limit:
		m = maxf(m, engine_torque(ref, r, fb * boost_blend(r)) * r * RPM2W)
		r += 5.0
	spec.tScale = float(car.hp) * 745.7 / m
	var t_pk := 0.0
	var p_pk := 0.0
	r = 1000.0
	while r <= spec.limit:
		var t := engine_torque(spec, r, spec.boost * boost_blend(r))
		t_pk = maxf(t_pk, t)
		p_pk = maxf(p_pk, t * r * RPM2W)
		r += 10.0
	spec.tPeak = t_pk
	spec.power = p_pk
	spec.hp = p_pk / 745.7
	var sps := []
	for g in 5:
		var ratio: float = spec.gears[g + 1] / spec.gears[g]
		var sp: float = spec.limit - 150.0
		var rr := 3500.0
		while rr <= spec.limit - 150.0:
			var f_now: float = engine_torque(spec, rr, spec.boost * boost_blend(rr)) * spec.gears[g]
			var r2 := rr * ratio
			var f_next: float = engine_torque(spec, r2, spec.boost * boost_blend(r2)) * spec.gears[g + 1]
			if f_next >= f_now:
				sp = rr
				break
			rr += 25.0
		sps.append(sp)
	spec.shiftPoints = sps
	var gs := []
	for g in spec.gears:
		gs.append(spec.limit / (g * spec.fd) * RPM2W * R * 3.6)
	spec.gearSpeeds = gs
	var ss := []
	for i in 5:
		ss.append(sps[i] / (spec.gears[i] * spec.fd) * RPM2W * R * 3.6)
	spec.shiftSpeeds = ss
	return spec


static func gauss(rng: RandomNumberGenerator) -> float:
	return rng.randfn(0.0, 1.0)


## ---------------------------------------------------------------- one lane
class Lane:
	var spec: Dictionary
	var ai = null
	var auto_shift := false
	var launch_target := 4000.0
	var x := 0.0
	var v := 0.0
	var vw := 0.0
	var a := 0.0
	var rpm := IDLE
	var gear := 1
	var held := false
	var launched := false
	var launch_t := -1.0
	var run_t := 0.0
	var clutch := 0.0
	var locked := false
	var slipping := false
	var shift_t := 0.0
	var shift_from := 0.0
	var cut := false
	var boost_now := 0.0
	var throttle := 0.0
	var gas := true            # pedal: bots and the garage run keep it floored; the player's follows the GAS pedal
	var wheel_angle := 0.0
	var finished := false
	var dns := false
	var red := false
	var reaction := 0.0
	var has_reaction := false
	var splits := {}
	var split_v := {}
	var finish_speed := -1.0
	var egt := 380.0
	var iat := 33.0
	var afr := 14.7
	var shifts := 0
	var limiter_ticks := 0
	var spin_ticks := 0
	var coast_t := 0.0          # after the finish: time until the next automatic downshift

	func _init(s: Dictionary, opts: Dictionary = {}) -> void:
		spec = s
		ai = opts.get("ai", null)
		auto_shift = bool(opts.get("autoShift", false))
		launch_target = minf(spec.limit - 400.0, float(opts.get("launchTarget", spec.launch)))

	func launch(t: float) -> void:
		launched = true; launch_t = t; held = false; clutch = 0.0; locked = false; gear = 1; run_t = 0.0

	func shift() -> bool:
		if not launched or finished or gear >= 6 or shift_t > 0.0:
			return false
		gear += 1; shift_t = spec.shiftTime; shift_from = rpm; shifts += 1
		return true

	## Down one gear. Refused if it would over-rev the engine (a "money shift").
	func downshift() -> bool:
		if not launched or finished or gear <= 1 or shift_t > 0.0:
			return false
		var after: float = (v / R) * spec.gears[gear - 2] * spec.fd / RPM2W
		if after > spec.limit + 250.0:
			return false
		gear -= 1; shift_t = spec.shiftTime; shift_from = rpm; shifts += 1
		return true

	func ground_rpm_next() -> float:
		return (v / R) * spec.gears[gear] * spec.fd / RPM2W if gear < 6 else 0.0

	func spinning() -> bool:
		return slipping and vw - v > 1.5

	func shift_point() -> float:
		return spec.shiftPoints[gear - 1] if gear < 6 else -1.0

	func step(dt: float) -> void:
		var s := spec
		var m: float = s.mass
		if not launched:
			v = 0.0; vw = 0.0; a = 0.0
			if held:
				if rpm < launch_target + 60.0:
					rpm = minf(launch_target + 60.0, rpm + REV_RATE * dt)
				if rpm >= launch_target + 60.0:
					rpm -= 200.0
				throttle = 0.5
			else:
				rpm = maxf(IDLE, rpm - 4000.0 * dt); throttle = 0.0
			_update_boost(dt); _update_sensors(dt)
			return
		run_t += dt
		var gr: float = s.gears[gear - 1] * s.fd
		if rpm >= s.limit:
			cut = true
		elif rpm < s.limit - 200.0:
			cut = false
		throttle = 0.0 if (finished or cut or shift_t > 0.0 or not gas) else 1.0
		_update_boost(dt)
		var te: float = KMSim.engine_torque(s, rpm, boost_now) if throttle > 0.0 else -(6.0 + rpm * 0.004)
		var v0 := v
		var fres: float = (CRR * m * G if v0 > 0.01 else 0.0) + 0.5 * RHO * s.cdA * v0 * v0
		var transfer: float = m * a * s.hL
		var n: float
		if s.drive == "AWD":
			n = m * G
		elif s.drive == "FWD":
			n = m * G * s.frontFrac - transfer
		else:
			n = m * G * (1.0 - s.frontFrac) + transfer
		n = maxf(0.2 * m * G, n)
		var fgrip: float = s.mu * TRACK_PREP * n
		var acc := 0.0
		var aw := 0.0
		if finished:
			acc = -minf(7.0 + fres / m, v0 / dt); aw = acc; slipping = false
			# past the line the driver brakes and the gearbox drops a gear as soon as the next one down
			# fits under ~72% of the redline, down to 1st, with a throttle blip on every downshift
			var road_rpm := (v0 / R) * gr / RPM2W
			coast_t -= dt
			var lower_rpm := road_rpm * s.gears[maxi(gear - 2, 0)] / s.gears[gear - 1]
			if gear > 1 and coast_t <= 0.0 and v0 > 2.0 and (lower_rpm < 0.72 * s.limit or road_rpm < 2000.0):
				gear -= 1; shifts += 1; coast_t = 0.38
				gr = s.gears[gear - 1] * s.fd
				road_rpm = (v0 / R) * gr / RPM2W
			var want := maxf(IDLE, road_rpm) if v0 > 3.0 else IDLE
			rpm += (want - rpm) * minf(1.0, dt * 9.0)
		elif shift_t > 0.0:
			acc = -fres / m; aw = acc; slipping = false; vw = v0
			var target := maxf(BOG_FLOOR, (v0 / R) * gr / RPM2W)
			var p: float = 1.0 - maxf(0.0, shift_t - dt) / s.shiftTime
			rpm = shift_from + (target - shift_from) * p
		elif not locked:
			clutch = minf(1.0, clutch + dt / CLUTCH_TIME)
			var w_e := rpm * RPM2W
			var w_in := (vw / R) * gr
			var tc: float = clutch * CLUTCH_CAP * s.tPeak if w_e > w_in else 0.0
			if rpm <= BOG_FLOOR:
				tc = minf(tc, maxf(0.0, te))
			var res := _tyre(tc * gr * s.eff / R, s.mw, fres, fgrip, m, v0)
			acc = res.x; aw = res.y
			rpm = maxf(BOG_FLOOR, rpm + (te - tc) / s.Ie * dt / RPM2W)
		else:
			var res2 := _tyre(te * gr * s.eff / R, s.Ie * gr * gr / (R * R) + s.mw, fres, fgrip, m, v0)
			acc = res2.x; aw = res2.y
		var v_new := maxf(0.0, v0 + acc * dt)
		var vw_new := vw + aw * dt
		if slipping and vw_new <= v_new:
			slipping = false
		if not slipping:
			vw_new = v_new
		var x_prev := x
		var t_prev := run_t - dt
		x += (v0 + v_new) / 2.0 * dt
		a = (v_new - v0) / dt; v = v_new; vw = vw_new
		wheel_angle += vw_new / R * dt
		if shift_t > 0.0:
			shift_t = maxf(0.0, shift_t - dt)
			if shift_t == 0.0:
				locked = true; clutch = 1.0
		if locked and not finished and shift_t == 0.0:
			rpm = maxf(BOG_FLOOR * 0.8, (vw_new / R) * gr / RPM2W)
		elif not locked and not finished and (vw_new / R) * gr >= rpm * RPM2W:
			locked = true; rpm = (vw_new / R) * gr / RPM2W
		if cut:
			limiter_ticks += 1
		if slipping and vw_new - v_new > 0.5:
			spin_ticks += 1
		if not finished:
			for sp in SPLITS:
				var k: String = sp[0]
				var d: float = sp[1]
				if not splits.has(k) and x_prev < d and x >= d:
					var f := (d - x_prev) / (x - x_prev)
					splits[k] = t_prev + f * dt
					split_v[k] = (v0 + f * (v_new - v0)) * 3.6
			if splits.has("m1000"):
				finished = true; finish_speed = split_v.m1000
		_update_sensors(dt)

	# returns Vector2(car accel, wheel accel)
	func _tyre(fd: float, mr: float, fres: float, fgrip: float, m: float, v0: float) -> Vector2:
		var ft := (fd * m + mr * fres) / (m + mr)
		if not slipping and ft > fgrip:
			slipping = true
		if slipping:
			ft = fgrip * (KINETIC + (1.0 - KINETIC) * exp(-(vw - v0) / maxf(3.0, v0) / 0.25))
			return Vector2((ft - fres) / m, (fd - ft) / mr)
		var acc := (ft - fres) / m
		return Vector2(acc, acc)

	func _update_boost(dt: float) -> void:
		var target := 0.0
		if spec.turbo:
			target = spec.boost * KMSim.boost_blend(rpm) * (minf(1.0, throttle * 1.6) if throttle > 0.0 else 0.0)
		boost_now += (target - boost_now) * minf(1.0, dt / 0.15)

	func _update_sensors(dt: float) -> void:
		var ld := throttle
		var r: float = rpm / spec.limit
		var egt_t: float = 380.0 + 470.0 * ld * (0.35 + 0.65 * minf(1.0, r)) + 60.0 * boost_now
		var iat_t: float = 32.0 + (22.0 * boost_now if spec.turbo else 4.0 * ld * r)
		var afr_t: float = (15.8 if launched else 14.7) if ld == 0.0 else 13.4 - 1.6 * ld * r - 0.9 * boost_now
		egt += (egt_t - egt) * minf(1.0, dt / 0.8)
		iat += (iat_t - iat) * minf(1.0, dt / 2.5)
		afr += (afr_t - afr) * minf(1.0, dt / 0.12)

	func snapshot() -> Dictionary:
		return {"x": x, "v": v, "vw": vw, "rpm": rpm, "wheel": wheel_angle, "a": a, "boost": boost_now}


## ---------------------------------------------------------------- a race: the player (lane 0) and CPU bots
class Race:
	var rng := RandomNumberGenerator.new()
	var difficulty := "medium"
	var lanes: Array = []
	var player: Lane
	var bots: Array = []
	var tick := 0
	var phase := "pre"
	var inputs: Array = []
	var tree := {}
	var events: Array = []
	var prev: Array = []

	func _init(cfg: Dictionary) -> void:
		rng.seed = int(cfg.get("seed", 1))
		difficulty = cfg.get("difficulty", "medium")
		var ps := KMSim.compute_spec(cfg.player.car, cfg.player.build)
		player = Lane.new(ps, {"autoShift": cfg.get("autoShift", false)})
		player.gas = false
		lanes = [player]
		for b in cfg.get("bots", []):
			var bs := KMSim.compute_spec(b.car, b.build)
			var ai := _make_ai(bs, String(b.get("difficulty", difficulty)))
			var l := Lane.new(bs, {"ai": ai, "launchTarget": ai.launchTarget})
			bots.append(l)
			lanes.append(l)
		prev = snapshots()

	func snapshots() -> Array:
		var out := []
		for l in lanes:
			out.append(l.snapshot())
		return out

	func _make_ai(spec: Dictionary, diff: String) -> Dictionary:
		var d: Dictionary = DIFFICULTY.get(diff, DIFFICULTY.medium)
		var reaction := maxf(d.react[2], d.react[0] + KMSim.gauss(rng) * d.react[1])
		var shift_at := []
		for sp in spec.shiftPoints:
			shift_at.append(clampf(sp + d.shiftBias + KMSim.gauss(rng) * d.shiftSd, 3500.0, spec.limit - 20.0))
		var lt := roundf(clampf(spec.launch + KMSim.gauss(rng) * d.launchSd, 2000.0, 6800.0))
		return {"reaction": reaction, "shiftAt": shift_at, "launchTarget": lt, "difficulty": diff}

	func t() -> float:
		return tick * DT

	func input(kind: String, sim_t: float = -1.0) -> void:
		inputs.append({"type": kind, "t": t() if sim_t < 0.0 else sim_t})

	func stage() -> void:
		var delay := roundi((1.2 + rng.randf()) / DT)
		var gap := roundi(0.4 / DT)
		var a0 := tick + delay
		tree = {"stage": t(), "amber": [a0 * DT, (a0 + gap) * DT, (a0 + 2 * gap) * DT], "green": (a0 + 3 * gap) * DT}
		phase = "staged"
		for b in bots:
			b.held = true
		events.append({"t": t(), "type": "stage"})

	## Player controls. gas / lift: the GAS pedal (before the start it holds launch-control revs).
	## upshift: drops the clutch to launch (before green = red light), then shifts up. downshift: one gear down.
	func apply_input(ev: Dictionary) -> void:
		var p := player
		match String(ev.type):
			"gas":
				p.gas = true
				if phase == "pre":
					stage()
				if not p.launched and not p.dns:
					p.held = true
			"lift", "cancel":
				p.gas = false
				if not p.launched:
					p.held = false
			"upshift":
				if phase == "pre":
					stage(); return
				if p.dns or p.finished:
					return
				if not p.launched:
					launch_lane(p); return
				if p.shift():
					events.append({"t": t(), "type": "shift", "lane": 0, "gear": p.gear})
			"downshift":
				if p.downshift():
					events.append({"t": t(), "type": "shift", "lane": 0, "gear": p.gear})

	func launch_lane(l: Lane) -> void:
		var revs := l.rpm
		l.launch(t())
		l.rpm = revs
		l.reaction = t() - tree.green
		l.has_reaction = true
		if l.reaction < 0.0:
			l.red = true
			events.append({"t": t(), "type": "red", "lane": lanes.find(l)})
		if phase == "staged":
			phase = "racing"

	func step() -> void:
		var t_end := t() + DT
		while inputs.size() > 0 and inputs[0].t < t_end:
			apply_input(inputs.pop_front())
		if not tree.is_empty():
			for o in bots:
				if not o.launched and t() >= tree.green + o.ai.reaction - 1e-9:
					launch_lane(o)
			if not player.launched and not player.dns and t() > tree.green + 15.0:
				player.dns = true; player.held = false
		for l in lanes:
			if l.launched and not l.finished and l.shift_t == 0.0 and l.locked and l.gear < 6:
				var at := -1.0
				if l.ai != null:
					at = l.ai.shiftAt[l.gear - 1]
				elif l.auto_shift:
					at = l.shift_point()
				if at > 0.0 and l.rpm >= at and (not l.spinning() or l.ground_rpm_next() > 0.55 * l.spec.limit):
					l.shift()
		prev = snapshots()
		for l in lanes:
			l.step(DT)
		tick += 1
		if phase == "racing" and all_done():
			phase = "done"
			events.append({"t": t(), "type": "done"})

	func all_done() -> bool:
		for l in lanes:
			if not (l.finished or l.dns):
				return false
		return true

	## Advance until simulated time reaches sim_t. Returns interpolation alpha for drawing.
	func advance_to(sim_t: float, max_ticks: int = 600) -> float:
		var n := 0
		while (tick + 1) * DT <= sim_t + 1e-9 and n < max_ticks:
			step(); n += 1
		return clampf((sim_t - t()) / DT, 0.0, 1.0)

	func fast_forward(limit: float = 120.0) -> void:
		var end := t() + limit
		while phase != "done" and t() < end:
			step()

	## Finishing order: clean runs by crossing time, then fouls. winner is a lane index (-1 if all fouled);
	## margin is the winner's lead over second place in seconds (-1 when it cannot be measured).
	func results() -> Dictionary:
		var out := []
		for i in lanes.size():
			var l: Lane = lanes[i]
			var et: float = l.splits.get("m1000", -1.0)
			out.append({"lane": i, "car": l.spec.car, "red": l.red, "dns": l.dns, "reaction": l.reaction,
				"splits": l.splits.duplicate(), "finishSpeed": l.finish_speed, "et": et,
				"crossing": l.reaction + et if et >= 0.0 else INF})
		var order := range(out.size())
		order.sort_custom(func(a, b):
			var la: Dictionary = out[a]
			var lb: Dictionary = out[b]
			var fa: bool = la.red or la.dns
			var fb: bool = lb.red or lb.dns
			if fa != fb:
				return fb
			if la.crossing != lb.crossing:
				return la.crossing < lb.crossing
			return a < b)
		var first: Dictionary = out[order[0]]
		var outcome := "win"
		var winner := -1
		var margin := -1.0
		if first.red or first.dns:
			outcome = "all-foul"
		else:
			winner = order[0]
			if order.size() > 1:
				var second: Dictionary = out[order[1]]
				if not (second.red or second.dns) and second.crossing != INF:
					margin = second.crossing - first.crossing
					if margin < 0.0005:
						outcome = "tie"
		for rank in order.size():
			out[order[rank]]["place"] = rank + 1
		return {"outcome": outcome, "winner": winner, "lanes": out, "margin": margin, "order": order}


## Theoretical run for the garage: launch at the build's target with zero reaction and ideal shifts.
static func solo_run(car: Dictionary, build) -> Dictionary:
	var spec := compute_spec(car, build)
	var l := Lane.new(spec, {"autoShift": true})
	l.held = true; l.rpm = spec.launch; l.launch(0.0)
	var i := 0
	while i < 120 * 120 and not l.finished:
		if l.shift_t == 0.0 and l.locked and l.gear < 6 and l.rpm >= l.shift_point() and (not l.spinning() or l.ground_rpm_next() > 0.55 * spec.limit):
			l.shift()
		l.step(DT)
		i += 1
	return {"splits": l.splits, "finishSpeed": l.finish_speed, "spin": l.spin_ticks * DT, "spec": spec}
