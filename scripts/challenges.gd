class_name Challenges
extends Node
## Weekly challenges: every 7 days, three new goals (serve guests, sell a dish, earn tips, serve
## VIPs, cook perfect dishes, a day with no walkouts, quick service). Each pays money and a
## badge; finishing all three in a week pays a bonus. Shown in the Achievements book.

const KINDS := ["serve", "dish", "tips", "vip", "perfect", "clean_day", "fast"]

var game
var week := -1
var list: Array = []          # {"kind", "target", "dish", "progress", "done"}
var badges := 0
var _fast_seen := 0


func setup(g) -> void:
	game = g


func week_of(day: int) -> int:
	return int((day - 1) / 7)


func days_left() -> int:
	return 7 - (game.day - 1) % 7


func to_save() -> Dictionary:
	return {"week": week, "list": list, "badges": badges}


func load_from(d) -> void:
	if d is Dictionary:
		week = int(d.get("week", -1))
		badges = int(d.get("badges", 0))
		list.clear()
		for it in d.get("list", []):
			if it is Dictionary and it.get("kind", "") in KINDS:
				list.append(it)
	_fast_seen = int(game.stats.get("fast_parties", 0))
	check_week(false)


## A new week rolls three fresh challenges (scaled to the restaurant's level).
func check_week(announce := true) -> void:
	if week == week_of(game.day) and not list.is_empty():
		return
	week = week_of(game.day)
	list.clear()
	var kinds: Array = KINDS.duplicate()
	if game.level < 3:
		kinds.erase("vip")
	kinds.shuffle()
	var lv: int = game.level
	for k in kinds.slice(0, 3):
		var it := {"kind": k, "progress": 0, "done": false, "dish": ""}
		match k:
			"serve": it.target = 60 + 20 * lv
			"dish":
				var pool: Array = game.unlocked.filter(func(d): return game.dish_available(d))
				it.dish = pool.pick_random() if not pool.is_empty() else game.unlocked[0]
				it.target = 10 + 3 * lv
			"tips": it.target = int(snappedf(150 + 70 * lv, 10))
			"vip": it.target = 3 + lv / 2
			"perfect": it.target = 12 + 4 * lv
			"clean_day": it.target = 1
			"fast": it.target = 6 + 2 * lv
		list.append(it)
	if announce:
		game.event_banner(tr("New weekly challenges! See them in the Achievements book."))


func text(it: Dictionary) -> String:
	match it.kind:
		"serve": return tr("Serve %d guests") % it.target
		"dish": return tr("Sell %d × %s") % [it.target, tr(game.DISHES[it.dish].name) if game.DISHES.has(it.dish) else it.dish]
		"tips": return tr("Earn $%d in tips") % it.target
		"vip": return tr("Serve %d VIP parties") % it.target
		"perfect": return tr("Serve %d perfect 3-star dishes") % it.target
		"clean_day": return tr("Finish a day with no guests lost (at least 20 served)")
		"fast": return tr("Serve %d parties super fast") % it.target
	return ""


func reward() -> int:
	return 150 + 50 * game.level


func _add(kind: String, n: int, dish := "") -> void:
	for it in list:
		if it.done or it.kind != kind or (kind == "dish" and it.dish != dish):
			continue
		it.progress = mini(int(it.progress) + n, int(it.target))
		if it.progress >= it.target:
			_complete(it)


func _complete(it: Dictionary) -> void:
	it.done = true
	badges += 1
	var r := reward()
	game.money += r
	game.today.other = int(game.today.get("other", 0)) + r
	game.sfx("register")
	var all_done := list.all(func(x): return x.done)
	var bonus := r * 2 if all_done else 0
	game.money += bonus
	game.today.other = int(game.today.other) + bonus
	ReviewCard.open(game, tr("Weekly challenge"), tr("Challenge complete!"), -1.0,
		[[text(it), "✓", Color("2fa07a")], [tr("Reward"), "+$%d" % r, Color("2fa07a")]] +
		([[tr("All three this week: bonus"), "+$%d" % bonus, Color("2fa07a")]] if all_done else []),
		tr("Badges earned: %d") % badges, Color("2fa07a"))


## A party paid: count guests, dishes, tips, VIPs, perfect plates and fast service.
func on_party_paid(p, tips: int) -> void:
	var dishes := {}
	var perfect := 0
	for m in p.members:
		if not is_instance_valid(m):
			continue
		if m.dish != "":
			dishes[m.dish] = int(dishes.get(m.dish, 0)) + 1
		if int(m.quality) >= 3:
			perfect += 1
	_add("serve", p.size())
	for d in dishes:
		_add("dish", dishes[d], d)
	if tips > 0:
		_add("tips", tips)
	if p.vip:
		_add("vip", 1)
	if perfect > 0:
		_add("perfect", perfect)
	var fast := int(game.stats.get("fast_parties", 0))
	if fast > _fast_seen:
		_add("fast", fast - _fast_seen)
	_fast_seen = fast


func on_day_end() -> void:
	if int(game.today.get("lost", 0)) == 0 and int(game.today.get("served", 0)) >= 20:
		_add("clean_day", 1)
