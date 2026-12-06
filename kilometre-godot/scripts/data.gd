extends Node
## Autoload "KM": roster, sprite manifest, saved builds and settings (user://kilometre_save.json).

const SAVE_PATH := "user://kilometre_save.json"

var cars: Array = []
var by_id: Dictionary = {}
var manifest: Dictionary = {}
var builds: Dictionary = {}
var settings: Dictionary = {
	"player": "proton-satria-gti", "opponent": "nissan-skyline-gt-r-r34",
	"difficulty": "medium", "autoShift": false, "volume": 0.8, "muted": false,
}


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
	if typeof(data.get("settings")) == TYPE_DICTIONARY:
		for k in settings.keys():
			if data.settings.has(k) and typeof(data.settings[k]) == typeof(settings[k]):
				settings[k] = data.settings[k]


func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"builds": builds, "settings": settings}))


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
