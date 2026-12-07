extends Node
## Autoload "Game": the player's progress (pockets, acorns, journal, friendships, the island's
## changes), the real-time clock, input actions and saving.

signal inventory_changed
signal coins_changed
signal journal_changed
signal toast(text: String)

const SAVE_PATH := "user://pawprint_save.json"
const BAG_SLOTS := 20
const STACK := 10
## Real seconds before a shaken tree grows fruit again, and before a planted fruit becomes a tree.
const FRUIT_REGROW := 4 * 3600
const TREE_GROW := 3 * 3600

var player_name := ""
var coins := 1000
var bag: Array = []                 # [{id, n}]
var journal := {}                   # id -> times found
var friendship := {}                # villager id -> points
var rewards_given := {}             # "villager:threshold" -> true
var trees := {}                     # tree key -> unix time when fruit is back
var placed: Array = []              # [{id, x, z, r, k}] decor on the island
var home_placed: Array = []         # [{id, x, z, r, k}] furniture inside your house
var home_style := {"wall": 0, "floor": 0}
var home_init := false              # starter furniture placed?
var planted: Array = []             # [{kind, x, z, t, key}] flowers and trees you planted
var daily := {}                     # things done today: rocks tapped, gifts given, shells taken...
var day_key := ""
var time_offset := 0.0              # debug: hours skipped with F2
var intro_done := false
var music_on := true
var sfx_on := true
## Your character's look, chosen in the creator at the start and changed any time at the wardrobe.
## Colours are stored as html strings so the save file stays plain JSON.
var look := {
	"skin": "ffdcbd", "hair": "6b4430", "hair_style": "Short", "eyes": "211a1e",
	"shirt": "ffd166", "pants": "6680c7", "hat": "Leaf", "hat_color": "f2726b",
}

## Set by the world when it is built.
var world = null
var player = null
var island = null
var hud = null

var _autosave := 0.0


func _ready() -> void:
	_setup_input()
	load_game()
	check_day()


func _process(delta: float) -> void:
	_autosave += delta
	if _autosave > 30.0:
		_autosave = 0.0
		save_game()
	check_day()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


# ---------------------------------------------------------------------------------------------
# Clock (real time, like a real island)
# ---------------------------------------------------------------------------------------------

func now_unix() -> float:
	return Time.get_unix_time_from_system() + time_offset * 3600.0


func local_dict() -> Dictionary:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	return Time.get_datetime_dict_from_unix_time(int(now_unix()) + bias * 60)


## Local hour as a fraction, 0.0 - 24.0.
func hour() -> float:
	var d := local_dict()
	return float(d["hour"]) + float(d["minute"]) / 60.0 + float(d["second"]) / 3600.0


func part_of_day() -> String:
	var h := hour()
	if h >= 5.0 and h < 11.0:
		return "morning"
	if h >= 11.0 and h < 17.0:
		return "day"
	if h >= 17.0 and h < 20.0:
		return "evening"
	return "night"


func check_day() -> void:
	var d := local_dict()
	var key := "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]
	if key != day_key:
		day_key = key
		daily = {}


func did_today(what: String) -> bool:
	return daily.has(what)


func mark_today(what: String) -> void:
	daily[what] = true


# ---------------------------------------------------------------------------------------------
# Pockets
# ---------------------------------------------------------------------------------------------

func count(id: String) -> int:
	var n := 0
	for s in bag:
		if s["id"] == id:
			n += int(s["n"])
	return n


func has_room_for(id: String) -> bool:
	for s in bag:
		if s["id"] == id and int(s["n"]) < STACK:
			return true
	return bag.size() < BAG_SLOTS


## Adds one item. Returns false (and says so) when the pockets are full.
func add_item(id: String, quiet := false) -> bool:
	for s in bag:
		if s["id"] == id and int(s["n"]) < STACK:
			s["n"] = int(s["n"]) + 1
			_after_add(id)
			return true
	if bag.size() >= BAG_SLOTS:
		if not quiet:
			toast.emit("Your pockets are full!")
			Sound.play("error")
		return false
	bag.append({"id": id, "n": 1})
	_after_add(id)
	return true


func _after_add(id: String) -> void:
	var kind := str(Data.item(id)["kind"])
	if kind in ["bug", "fish", "shell", "fruit", "flower", "material"]:
		var first := not journal.has(id)
		journal[id] = int(journal.get(id, 0)) + 1
		if first:
			journal_changed.emit()
	inventory_changed.emit()


func remove_item(id: String, n := 1) -> bool:
	if count(id) < n:
		return false
	for i in range(bag.size() - 1, -1, -1):
		if n <= 0:
			break
		var s: Dictionary = bag[i]
		if s["id"] != id:
			continue
		var take: int = mini(n, int(s["n"]))
		s["n"] = int(s["n"]) - take
		n -= take
		if int(s["n"]) <= 0:
			bag.remove_at(i)
	inventory_changed.emit()
	return true


func add_coins(n: int) -> void:
	coins = maxi(0, coins + n)
	coins_changed.emit()
	if n != 0:
		Sound.play("coin")


func sell(id: String, n := 1) -> int:
	n = mini(n, count(id))
	if n <= 0:
		return 0
	remove_item(id, n)
	var earned := int(Data.item(id)["price"]) * n
	add_coins(earned)
	return earned


# ---------------------------------------------------------------------------------------------
# Friends
# ---------------------------------------------------------------------------------------------

func friend_points(vid: String) -> int:
	return int(friendship.get(vid, 0))


func add_friendship(vid: String, n: int) -> void:
	friendship[vid] = clampi(friend_points(vid) + n, 0, 100)


## Hearts 0-5 from friendship points.
func hearts(vid: String) -> int:
	return int(friend_points(vid) / 20.0 + 0.0001)


# ---------------------------------------------------------------------------------------------
# Save / load
# ---------------------------------------------------------------------------------------------

## The look as a spec for Models.build_critter().
func look_spec() -> Dictionary:
	var spec := {"species": "human"}
	for k in look.keys():
		var v = look[k]
		if k in ["hair_style", "hat"]:
			spec[k] = str(v)
		else:
			spec[k] = Color.html(str(v))
	return spec


func save_game() -> void:
	if player_name == "":
		return
	var data := {
		"version": 1, "player_name": player_name, "coins": coins, "bag": bag, "journal": journal,
		"friendship": friendship, "rewards_given": rewards_given, "trees": trees, "placed": placed,
		"planted": planted, "daily": daily, "day_key": day_key, "time_offset": time_offset,
		"intro_done": intro_done, "look": look,
		"music_on": music_on, "sfx_on": sfx_on,
		"home_placed": home_placed, "home_style": home_style, "home_init": home_init,
	}
	if player != null and is_instance_valid(player):
		var p: Vector3 = player.global_position
		data["player_pos"] = [p.x, p.z]
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))


var saved_player_pos = null


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	player_name = str(d.get("player_name", ""))
	coins = int(d.get("coins", 1000))
	bag = []
	for s in d.get("bag", []):
		if typeof(s) == TYPE_DICTIONARY and Data.ITEMS.has(str(s.get("id", ""))):
			bag.append({"id": str(s["id"]), "n": int(s.get("n", 1))})
	journal = d.get("journal", {})
	friendship = d.get("friendship", {})
	rewards_given = d.get("rewards_given", {})
	trees = d.get("trees", {})
	placed = d.get("placed", [])
	planted = d.get("planted", [])
	daily = d.get("daily", {})
	day_key = str(d.get("day_key", ""))
	time_offset = float(d.get("time_offset", 0.0))
	intro_done = bool(d.get("intro_done", false))
	music_on = bool(d.get("music_on", true))
	sfx_on = bool(d.get("sfx_on", true))
	home_placed = d.get("home_placed", [])
	home_init = bool(d.get("home_init", false))
	var hs = d.get("home_style", null)
	if typeof(hs) == TYPE_DICTIONARY:
		home_style = {"wall": int(hs.get("wall", 0)), "floor": int(hs.get("floor", 0))}
	var lk = d.get("look", null)
	if typeof(lk) == TYPE_DICTIONARY:
		for k in lk.keys():
			if look.has(k):
				look[k] = str(lk[k])
	var pp = d.get("player_pos", null)
	if typeof(pp) == TYPE_ARRAY and pp.size() == 2:
		saved_player_pos = Vector2(float(pp[0]), float(pp[1]))


# ---------------------------------------------------------------------------------------------
# Input map (built in code so project.godot stays small)
# ---------------------------------------------------------------------------------------------

func _setup_input() -> void:
	_bind("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_bind("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_bind("move_up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_bind("move_down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_bind("run", [KEY_SHIFT], [JOY_BUTTON_B], [])
	_bind("interact", [KEY_E, KEY_SPACE, KEY_ENTER], [JOY_BUTTON_A], [])
	_bind("bag", [KEY_I, KEY_TAB], [JOY_BUTTON_Y], [])
	_bind("journal", [KEY_J], [JOY_BUTTON_X], [])
	_bind("help", [KEY_H, KEY_F1], [JOY_BUTTON_BACK], [])
	_bind("cancel", [KEY_ESCAPE, KEY_Q], [JOY_BUTTON_START], [])
	_bind("skip_hour", [KEY_F2], [], [])
	_bind("zoom_in", [KEY_EQUAL], [JOY_BUTTON_RIGHT_SHOULDER], [])
	_bind("zoom_out", [KEY_MINUS], [JOY_BUTTON_LEFT_SHOULDER], [])


func _bind(action: String, keys: Array, buttons: Array, axes: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = b
		InputMap.action_add_event(action, jb)
	for a in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = a[0]
		jm.axis_value = a[1]
		InputMap.action_add_event(action, jm)
