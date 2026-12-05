class_name EventDirector
extends Node
## Random daily events from day 2 on: a food critic, a health inspection, a celebrity
## with fans, a power cut and a tour bus. One or two happen at random times each day.

const KINDS := ["critic", "inspector", "celebrity", "power_cut", "bus_tour", "festival", "wedding", "judges"]
const WEIGHTS := [3.0, 2.0, 2.0, 1.5, 2.0, 2.5, 2.0, 1.5]
## Late-game events (restaurant level 10+): a festival rush, a wedding party, a panel of judges.
const LATE := ["festival", "wedding", "judges"]
const FESTIVALS := ["Gawai Dayak", "Hari Raya", "Chinese New Year", "Deepavali", "Christmas"]

var game
var _planned: Array = []        # [{"at": day_clock seconds, "kind": String}]
var _planned_day := -1
var _timers: Array = []         # [{"left": seconds, "call": Callable}]
var _flicker := 0.0


func _process(delta: float) -> void:
	if game == null or game.demo_title_hold():
		return
	if _planned_day != game.day:
		_plan_day()
	for e in _planned.duplicate():
		if game.day_clock >= e.at:
			_planned.erase(e)
			start(e.kind)
	for t in _timers.duplicate():
		t.left -= delta
		if t.left <= 0.0:
			_timers.erase(t)
			t.call.call()
	# (the power cut's dimming is part of main.gd's lighting update: dimming here every frame
	#  compounded between lighting updates and made the room strobe)


func _plan_day() -> void:
	_planned_day = game.day
	_planned.clear()
	if game.day < 2:
		return
	var count := 1 if randf() < 0.55 else 2
	var slots := [randf_range(0.1, 0.4), randf_range(0.5, 0.82)]
	for i in count:
		var at: float = slots[i] * game.DAY_LENGTH
		if at > game.day_clock:
			_planned.append({"at": at, "kind": _pick_kind()})


func _pick_kind() -> String:
	var late: bool = game.level >= 10
	var total := 0.0
	for i in KINDS.size():
		if late or not KINDS[i] in LATE:
			total += WEIGHTS[i] * (1.5 if late and KINDS[i] in LATE else 1.0)
	var r := randf() * total
	for i in KINDS.size():
		if not late and KINDS[i] in LATE:
			continue
		r -= WEIGHTS[i] * (1.5 if late and KINDS[i] in LATE else 1.0)
		if r <= 0.0:
			return KINDS[i]
	return KINDS[0]


func _after(seconds: float, call: Callable) -> void:
	_timers.append({"left": seconds, "call": call})


## Starts an event right away (also handy for testing).
func start(kind: String) -> void:
	match kind:
		"critic":
			var critics: Array = game.factory.entries("vips").filter(func(e): return e.get("subcategory", "") == "critic")
			var entry: Dictionary = critics.pick_random() if not critics.is_empty() else game.factory.pick_entry("vips")
			var p: Party = game.spawn_party(1, true, [entry])
			p.tag = "critic"
			# a notepad tag over their head, so you can spot (and hurry) them
			var tag := Label3D.new()
			tag.text = tr("Food critic")
			tag.font_size = 54
			tag.outline_size = 14
			tag.modulate = Color("ffd34d")
			tag.outline_modulate = Color("3a2418")
			tag.pixel_size = 0.006
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.no_depth_test = true
			p.leader().add_child(tag)
			tag.position = Vector3(0, 2.75, 0)
			game.event_banner(tr("A food critic is coming: %s! Serve them fast for a rave review.") % tr(entry.get("name", "Critic")))
		"inspector":
			game.event_banner(tr("Health inspection in 30 seconds! Keep every table clean."))
			_after(30.0, _inspect)
		"celebrity":
			var stars: Array = game.factory.entries("vips").filter(func(e): return e.get("subcategory", "") == "celebrity")
			var entry: Dictionary = stars.pick_random() if not stars.is_empty() else game.factory.pick_entry("vips")
			game.spawn_party(1, true, [entry])
			game.event_spawn_mult = 0.45
			game.event_banner(tr("%s is in town! Fans are flocking in.") % tr(entry.get("name", "A celebrity")))
			_after(60.0, func(): game.event_spawn_mult = 1.0)
		"power_cut":
			game.power_out = true
			game.event_banner(tr("Power cut! The stoves are off for a moment."))
			_after(15.0, func():
				game.power_out = false
				game.show_toast(tr("Power's back on!")))
		"bus_tour":
			game.event_banner(tr("A tour bus just pulled up!"))
			for i in 3:
				_after(i * 2.5, func(): game.spawn_party(4, false))
		"festival":
			game.event_banner(tr("%s festival! Big crowds and generous tips for a while.") % tr(FESTIVALS.pick_random()), "jingle_festival")
			game.event_spawn_mult = 0.5
			game.event_tip_mult = 1.5
			_after(75.0, func():
				game.event_spawn_mult = 1.0
				game.event_tip_mult = 1.0
				game.show_toast(tr("The festival crowd is winding down.")))
		"wedding":
			game.event_banner(tr("A wedding party is on its way! Every guest brings a $60 gift."), "jingle_wedding")
			var seats := 1
			for t in game.tables:
				seats = maxi(seats, t.seats.size())
			var n := mini(4, seats)   # parties that fit the biggest table
			for i in 3:
				_after(i * 3.0, func():
					var p: Party = game.spawn_party(n, true)
					p.tag = "wedding")
		"judges":
			game.event_banner(tr("Restaurant awards: three judges are coming to taste!"), "jingle_judges")
			for i in 3:
				_after(i * 4.0, func(): start("critic"))


func _inspect() -> void:
	var dirty := 0
	for t in game.tables:
		if not t.dirty.is_empty():
			dirty += 1
	if game.kitchen_dirt > 0.5:
		var kfine := 80
		game.money -= kfine
		game.add_buzz(-0.1)
		game.event_banner(tr("Inspection: the kitchen is messy. Fined $%d.") % kfine)
		game.sfx("angry")
		return
	if dirty == 0:
		game.money += 120
		game.add_buzz(0.15)
		game.event_banner(tr("Inspection passed: spotless! +$120"))
		game.sfx("register")
	else:
		var fine: int = 40 * dirty
		game.money -= fine
		game.add_buzz(-0.1)
		game.event_banner(tr("Inspection: dirty tables %d. Fined $%d.") % [dirty, fine])
		game.sfx("angry")
