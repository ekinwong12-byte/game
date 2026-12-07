extends Node
## Autoload "KM": roster, sprite manifest, saved builds and settings (user://kilometre_save.json).

const SAVE_PATH := "user://kilometre_save.json"

var cars: Array = []
var by_id: Dictionary = {}
var manifest: Dictionary = {}
var builds: Dictionary = {}
var settings: Dictionary = {
	"player": "proton-saga-iswara-aeroback", "opponent": "nissan-skyline-gt-r-r34",
	"difficulty": "medium", "autoShift": false, "volume": 0.8, "muted": false,
}

## ---------------------------------------------------------------- career
## Stage 0 is a free race (any car, random bots, no prize). Stages 1-10 have a class cap on the
## stock power of every car on the grid, bots that get faster and more modified, and prize money.
## Winning a stage unlocks the next one. Money buys performance and cosmetic parts in the garage.
const STAGES := [
	{"name": "Free Race", "cap": 0, "lo": 0, "hi": 9999, "diff": "", "mods": 0, "prize": 0},
	{"name": "Kampung Night", "cap": 90, "lo": 55, "hi": 90, "diff": "easy", "mods": 0, "prize": 1200},
	{"name": "Pasar Sprint", "cap": 110, "lo": 80, "hi": 110, "diff": "easy", "mods": 1, "prize": 1800},
	{"name": "Federal Highway", "cap": 140, "lo": 100, "hi": 140, "diff": "medium", "mods": 1, "prize": 2600},
	{"name": "Port Klang Run", "cap": 160, "lo": 125, "hi": 160, "diff": "medium", "mods": 2, "prize": 3500},
	{"name": "Genting Highlands", "cap": 210, "lo": 150, "hi": 210, "diff": "medium", "mods": 2, "prize": 4800},
	{"name": "Sepang Strip", "cap": 250, "lo": 195, "hi": 250, "diff": "hard", "mods": 2, "prize": 6500},
	{"name": "Midnight Club", "cap": 290, "lo": 225, "hi": 290, "diff": "hard", "mods": 3, "prize": 8500},
	{"name": "Touge Kings", "cap": 340, "lo": 260, "hi": 340, "diff": "hard", "mods": 3, "prize": 11000},
	{"name": "Turbo Wars", "cap": 0, "lo": 270, "hi": 9999, "diff": "hard", "mods": 4, "prize": 15000},
	{"name": "Kilometre King", "cap": 0, "lo": 290, "hi": 9999, "diff": "hard", "mods": 5, "prize": 25000},
]
const PLACE_PAY := [1.0, 0.5, 0.25, 0.1]
const START_MONEY := 3000
const BOTS := 3

var career := {"money": START_MONEY, "unlocked": 1, "stage": 1, "best": {}, "owned": {}}


func _ready() -> void:
	cars = _read_json("res://data/cars.json")
	for c in cars:
		by_id[c.id] = c
	manifest = _read_json("res://data/manifest.json")
	_load_save()
	if not by_id.has(settings.player):
		settings.player = cars[0].id
	if not by_id.has(settings.opponent):
		settings.opponent = cars[1].id


func _read_json(path: String):
	if path.begins_with("res://"):
		# imported as a JSON resource, so it also loads from an exported .pck
		var res := load(path) as JSON
		if res == null:
			push_error("KILOMETRE: missing " + path)
			return {}
		return res.data
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("KILOMETRE: missing " + path)
		return {}
	return JSON.parse_string(f.get_as_text())


func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data = _read_json(SAVE_PATH)
	if typeof(data) != TYPE_DICTIONARY:
		return
	if typeof(data.get("builds")) == TYPE_DICTIONARY:
		for id in data.builds.keys():
			if by_id.has(id):
				builds[id] = KMSim.normalize_build(by_id[id], data.builds[id])
	if typeof(data.get("career")) == TYPE_DICTIONARY:
		var cr: Dictionary = data.career
		career.money = int(cr.get("money", START_MONEY))
		career.unlocked = clampi(int(cr.get("unlocked", 1)), 1, STAGES.size() - 1)
		career.stage = clampi(int(cr.get("stage", 1)), 0, career.unlocked)
		if typeof(cr.get("best")) == TYPE_DICTIONARY:
			career.best = cr.best
		if typeof(cr.get("owned")) == TYPE_DICTIONARY:
			career.owned = cr.owned
	else:
		# a save from before the career: parts already fitted stay free
		for id in builds.keys():
			_own(by_id[id], builds[id])
	if typeof(data.get("settings")) == TYPE_DICTIONARY:
		for k in settings.keys():
			if data.settings.has(k) and typeof(data.settings[k]) == typeof(settings[k]):
				settings[k] = data.settings[k]


func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"builds": builds, "settings": settings, "career": career}))


func car(id: String) -> Dictionary:
	return by_id.get(id, cars[0])


func car_name(c: Dictionary) -> String:
	return "%s %s" % [c.make, c.model]


func installed(c: Dictionary) -> Dictionary:
	return KMSim.normalize_build(c, builds.get(c.id, KMSim.stock_build(c)))


func save_build(c: Dictionary, b: Dictionary) -> void:
	builds[c.id] = KMSim.normalize_build(c, b)
	save()


func reset_build(c: Dictionary) -> void:
	builds.erase(c.id)
	save()


func is_tuned(c: Dictionary) -> bool:
	return builds.has(c.id) and JSON.stringify(builds[c.id]) != JSON.stringify(KMSim.normalize_build(c, KMSim.stock_build(c)))


func meta(c: Dictionary) -> Dictionary:
	return manifest.get(c.id, {})


## Short build summary, e.g. "Stage 2 · 1.8 T 210 hp".
func build_short(c: Dictionary, spec: Dictionary) -> String:
	var b: Dictionary = spec.build
	var stage := int(b.intake) + int(b.exhaust) + int(b.weight) + (1 if b.tyres != "street" else 0) + (1 if b.trans != "street" else 0) + (2 if spec.turboKit else 0)
	var label := "Stock" if stage == 0 else ("Stage %d" % mini(3, (stage + 1) / 2))
	return "%s %.1f %s %d hp" % [label, c.voice.litres, "T" if spec.turbo else "NA", roundi(spec.hp)]


# ---------------------------------------------------------------- stages
func stage_info(i: int) -> Dictionary:
	return STAGES[clampi(i, 0, STAGES.size() - 1)]


func stage_title(i: int) -> String:
	return "FREE RACE" if i == 0 else "STAGE %d · %s" % [i, String(stage_info(i).name).to_upper()]


func stage_class(i: int) -> String:
	var cap := int(stage_info(i).cap)
	return "ANY CAR" if cap == 0 else "STOCK ≤ %d HP" % cap


func car_allowed(c: Dictionary, i: int) -> bool:
	var cap := int(stage_info(i).cap)
	return cap == 0 or int(c.hp) <= cap


func prize(i: int, place: int) -> int:
	if place < 1 or place > PLACE_PAY.size():
		return 0
	return int(roundf(float(stage_info(i).prize) * PLACE_PAY[place - 1] / 50.0) * 50.0)


## Three random cars for a stage's grid (never the player's car), with stage-level parts.
func pick_bots(i: int, player_id: String, rng: RandomNumberGenerator) -> Array:
	var st := stage_info(i)
	var pool: Array = cars.filter(func(c): return c.id != player_id and int(c.hp) >= int(st.lo) and int(c.hp) <= int(st.hi))
	if pool.size() < BOTS:
		pool = cars.filter(func(c): return c.id != player_id)
	var out := []
	for k in BOTS:
		var c: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		var diff: String = st.diff
		var mods := int(st.mods)
		if i == 0:
			diff = settings.difficulty
			mods = rng.randi_range(0, 3)
		out.append({"car": c, "build": bot_build(c, mods, rng), "difficulty": diff})
	return out


func bot_build(c: Dictionary, mods: int, rng: RandomNumberGenerator) -> Dictionary:
	var b := KMSim.stock_build(c)
	if mods >= 1:
		b.intake = 1; b.exhaust = 1; b.tyres = "semi"
	if mods >= 2:
		b.intake = 2; b.exhaust = 2; b.trans = "sport"; b.weight = 1
	if mods >= 3:
		b.tyres = "drag"; b.weight = 2
		if b.turbo:
			b.boost = float(b.boost) + 0.2
	if mods >= 4:
		b.trans = "race"
		b.turbo = true
		b.boost = maxf(float(b.boost), 1.0)
	if mods >= 5:
		b.boost = float(b.boost) + 0.2
	# a little variety so the grid never looks cloned
	b.launch = int(clampf(float(b.launch) + rng.randi_range(-3, 5) * 100.0, 2500.0, 6000.0))
	var look: Dictionary = b.look
	if mods >= 2 and rng.randf() < 0.6:
		look.rim = KMSim.RIMS[rng.randi_range(1, KMSim.RIMS.size() - 1)]
		look.wing = rng.randf() < 0.5
		look.low = rng.randf() < 0.6
	return KMSim.normalize_build(c, b)


## Pay out a finished race. Returns {"earned", "unlocked"} (unlocked = the stage number opened, or 0).
func award(i: int, place: int, fouled: bool) -> Dictionary:
	var earned := 0 if fouled or i == 0 else prize(i, place)
	career.money = int(career.money) + earned
	var opened := 0
	if i > 0 and not fouled:
		var key := str(i)
		var prev := int(career.best.get(key, 99))
		career.best[key] = mini(prev, place)
		if place == 1 and i == int(career.unlocked) and i < STAGES.size() - 1:
			career.unlocked = i + 1
			opened = i + 1
	save()
	return {"earned": earned, "unlocked": opened}


# ---------------------------------------------------------------- parts shop
const PRICE := {
	"intake1": 1200, "intake2": 2800, "exhaust1": 1200, "exhaust2": 2800,
	"weight1": 2500, "weight2": 5500, "turbo": 8000, "boost": 500,
	"tyres:semi": 2000, "tyres:drag": 5000, "trans:sport": 3000, "trans:race": 7500,
	"paint": 600, "rim": 1500, "rimc": 300, "wide": 4500, "wing": 1200, "low": 900, "stripe": 500,
}


## Every part a build needs, as {key: price}. Gearing, final drive and launch RPM are free tuning.
func parts_of(c: Dictionary, raw) -> Dictionary:
	var b := KMSim.normalize_build(c, raw)
	var st := KMSim.stock_build(c)
	var p := {}
	for lvl in range(1, int(b.intake) + 1):
		p["intake%d" % lvl] = PRICE["intake%d" % lvl]
	for lvl in range(1, int(b.exhaust) + 1):
		p["exhaust%d" % lvl] = PRICE["exhaust%d" % lvl]
	for lvl in range(1, int(b.weight) + 1):
		p["weight%d" % lvl] = PRICE["weight%d" % lvl]
	if b.turbo and not st.turbo:
		p["turbo"] = PRICE.turbo
	if b.turbo:
		var steps := roundi((float(b.boost) - float(st.boost)) / 0.1)
		for k in range(1, steps + 1):
			p["boost%d" % k] = PRICE.boost
	if b.tyres != "street":
		p["tyres:" + String(b.tyres)] = PRICE["tyres:" + String(b.tyres)]
	if b.trans != "street":
		p["trans:" + String(b.trans)] = PRICE["trans:" + String(b.trans)]
	var lk: Dictionary = b.look
	if lk.paint != null:
		p["paint:" + String(lk.paint)] = PRICE.paint
	if lk.rim != "stock":
		p["rim:" + String(lk.rim)] = PRICE.rim
	if lk.rimColor != "#c8ccd0":
		p["rimc:" + String(lk.rimColor)] = PRICE.rimc
	for k in ["wing", "low", "stripe"]:
		if lk[k]:
			p[k] = PRICE[k]
	if lk.kit == "wide":
		p["wide"] = PRICE.wide
	return p


## What fitting this build would cost on top of the parts already bought for this car.
func build_cost(c: Dictionary, raw) -> int:
	var owned: Array = career.owned.get(c.id, [])
	var total := 0
	var p := parts_of(c, raw)
	for k in p.keys():
		if not owned.has(k):
			total += int(p[k])
	return total


func _own(c: Dictionary, raw) -> void:
	var owned: Array = career.owned.get(c.id, [])
	for k in parts_of(c, raw).keys():
		if not owned.has(k):
			owned.append(k)
	career.owned[c.id] = owned


## Pay for and fit a build. Returns false (and changes nothing) if the money is short.
func buy_build(c: Dictionary, raw) -> bool:
	var cost := build_cost(c, raw)
	if cost > int(career.money):
		return false
	career.money = int(career.money) - cost
	_own(c, raw)
	save_build(c, raw)
	return true


static func money(v: int) -> String:
	return "RM " + UI.fmt_int(v)
