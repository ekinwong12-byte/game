class_name Staff
extends Actor
## Chefs cook orders at their stove and put plates on the pass.
## Waiters take orders at the tables, carry plates (two at a time when they can) from the pass to
## guests and clear tables after a party leaves; when there is nothing to do they tidy up in their
## part of the dining room. A busser only clears tables and helps keep the kitchen clean.

var role := "chef"        # chef, waiter, runner (food runner: only carries plates) or busser
var state := "idle"       # chef: idle, cooking, to_pass, returning, wiping
                          # waiter: idle, returning, to_order, taking_order, to_pickup, delivering,
                          #         to_clean, cleaning, to_tidy, tidying
                          # busser: idle, returning, to_clean, cleaning, to_scrub, scrubbing
var home := Vector3.ZERO
var stove_x := 0.0
var steam: CPUParticles3D
var order: Dictionary = {}
var batch: Array = []           # chef: the orders being cooked together (1 or 2 of the same dish)
var task: Dictionary = {}
var cook_total := 1.0
var cook_left := 0.0
var _pan: Node3D                # the pot / pan / cutting board on the stove while cooking
var _timer := 0.0
var _idle_t := 0.0
var fire: Node3D                # a pan fire on this chef's stove (tap it to put it out)
var _fire_left := 0.0
var _uses_steam := true
var _chop_t := 0.0
var _extra: Array = []          # waiter / runner: more plates in the other hand and on the arm
var tips_today := 0             # waiter: tips from the guests they served today
var xp := 0
var level := 1
var stove_index := 0            # chef: which stove (Kitchen layout can move it)
var second := false             # chef: the second cook at the stove (Kitchen Extension)
var wing := false               # chef: cooks in the Kitchen Wing, passing plates through the hatch
var stove_z := -8.7
var day_stats := {"cooked": 0, "stars": 0, "fires": 0, "burnt": 0}   # chef: today, for the summary
var perks: Array = []           # chef: perks picked at levels 3 and 5
var helper_kind := ""
var tidy_at := Vector3(1e6, 0, 1e6)   # waiter: the table spot being tidied (so two don't pick the same)           # helper: kitchen_porter, prep_cook or sous_chef
var _anim_t := 0.0
var _knife: Node3D

## Chef perks, one to pick at level 3 and another at level 5.
const PERKS := {"fast": "Quick hands: cooks 12% faster", "careful": "Careful: never starts a pan fire",
	"flair": "Flair: guests pay 15% more for their dishes"}

const LEVEL_XP := [0, 10, 25, 50, 100, 170, 260, 380]   # total XP needed for levels 1-8
const MAX_LEVEL := 5           # without the Staff Academy (Prestige upgrade): up to 8
const EXTRA_PLATES := [Vector3(0.35, 1.25, 0.4), Vector3(-0.35, 1.25, 0.4)]
## Serving Trolley: plate spots on its top shelf (2 x 2) and one on the bottom shelf.
const TROLLEY_PLATES := [Vector3(-0.17, 0.9, 0.7), Vector3(0.17, 0.9, 0.7), Vector3(-0.17, 0.9, 1.04),
	Vector3(0.17, 0.9, 1.04), Vector3(0, 0.47, 0.87)]
var _trolley: Node3D

## Energy: staff tire while they work and slow down once below half (down to 75% speed when
## worn out). With the Staff Break Room a tired worker slips off for a short coffee break and
## comes back fresh; otherwise they only recover overnight (and a little while standing idle).
var energy := 1.0
var _walk_speed := 4.0
var _break_left := 0.0
var _body_scale := Vector3.ONE
const TIRED := 0.3
const DRAIN := 0.005       # per second of work: a flat-out worker tires in about 2.5 hours of game time
const REST := 0.0008       # per second idle
const BREAK_TIME := 14.0

## Waitstaff specialties (from the character's role):
const SPEC_NAMES := {"runner": "Runner: walks 25% faster", "host": "Host: the queue waits 20% longer",
	"vip": "VIP server: +25% tips from VIPs", "sommelier": "Sommelier: sells wine with meals",
	"barista": "Barista: sells coffee with meals"}


static func waiter_specialty(entry: Dictionary) -> String:
	var id := str(entry.get("id", ""))
	match str(entry.get("subcategory", "")):
		"runner": return "runner"
		"host", "hostess": return "host"
		"vip_server": return "vip"
		"sommelier": return "sommelier"
	return "barista" if "barista" in id else ""


func begin(g, r: String, home_pos: Vector3, entry: Dictionary) -> void:
	game = g
	role = r
	home = home_pos
	base_speed = 3.6 if role in ["chef", "helper"] else 4.2
	setup_character(entry)
	_apply_level()
	position = home
	arrived.connect(_on_arrived)
	rotation.y = PI if role in ["chef", "runner"] else 0.0
	if role == "helper":
		rotation.y = PI if helper_kind == "kitchen_porter" else 0.0
		set_pose("Use_Item" if helper_kind == "prep_cook" else "Interact")


## A chef can pick a perk at level 3 and another at level 5.
func perk_pending() -> bool:
	return role == "chef" and ((level >= 3 and perks.size() < 1) or (level >= 5 and perks.size() < 2))


func add_perk(p: String) -> void:
	if perk_pending() and p in PERKS and not p in perks:
		perks.append(p)


func is_cooking() -> bool:
	return role == "chef" and state == "cooking"


func specialty() -> String:
	return Kitchen.specialty(data) if role == "chef" else waiter_specialty(data)


func _process(delta: float) -> void:
	tick_move(delta)
	if role != "helper":
		_tick_energy(delta)
		if state == "on_break":
			return
	# the trolley goes back to its corner once the trip is over
	if _trolley and _trolley.visible and not state in ["delivering", "returning"]:
		_trolley.visible = false
	match role:
		"chef": _chef_tick(delta)
		"waiter": _waiter_tick(delta)
		"runner": _runner_tick(delta)
		"busser": _busser_tick(delta)
		"cashier": _cashier_tick(delta)
		"helper": _helper_tick(delta)


# ---------------------------------------------------------------- chef
func _chef_tick(delta: float) -> void:
	match state:
		"idle", "wiping":
			var o: Dictionary = game.take_order(self)
			if o.is_empty():
				if _maybe_break():
					return
				_chef_idle(delta)
				return
			_start_cooking(o)
		"cooking":
			_cook(delta)


## Nothing to cook: now and then wipe down the station (cleans the kitchen) or stir the pot.
func _chef_idle(delta: float) -> void:
	_idle_t += delta
	if state == "wiping":
		_timer -= delta
		game.clean_kitchen(delta * 0.008)
		if _timer <= 0.0:
			state = "idle"
			set_pose("Idle")
			_idle_t = 0.0
		return
	if _idle_t > randf_range(2.5, 5.0):
		_idle_t = 0.0
		state = "wiping"
		_timer = randf_range(1.5, 2.5)
		set_pose("Interact")


func _start_cooking(o: Dictionary) -> void:
	batch = [o]
	# batch cooking: a second order for the same dish goes in the same pot
	var mate: Dictionary = game.take_batch_mate(o)
	if not mate.is_empty():
		batch.append(mate)
	order = o
	state = "cooking"
	_idle_t = 0.0
	# specialists cook their kind of dish faster; a batch takes a little longer than one
	cook_total = game.cook_time(o.dish) * cook_mult() * Kitchen.speed_for(data, o.dish) * (1.3 if batch.size() > 1 else 1.0)
	cook_left = cook_total
	rotation.y = PI
	set_pose("Interact")
	# what's cooking shows on the stove: a pot for noodles and curries, a pan for the grill,
	# a cutting board for sushi and salads, a baking tray, a bowl for cold desserts
	var tool: Array = Kitchen.tool_for(o.dish)
	_uses_steam = tool[1]
	_pan = game.make_model(tool[0])
	game.add_child(_pan)
	_pan.global_position = Vector3(stove_x - 0.45, 1.22, stove_z + 0.25)
	_anim_t = 0.0
	# the chef's move matches the tool: tossing a pan, stirring a pot, chopping on the board
	set_pose("Use_Item" if tool[0].begins_with("pan") or tool[0] == "cuttingboard" else "Interact")
	if tool[0] == "cuttingboard":
		_knife = game.make_model("knife")
		_pan.add_child(_knife)
		_knife.position = Vector3(0.15, 0.15, 0.0)
		_knife.rotation = Vector3(0, 0, -PI / 2)
	if steam:
		steam.emitting = _uses_steam
	_chop_t = 0.0


func _cook(delta: float) -> void:
	# guests who left: drop their orders; stop if nobody is waiting for this batch any more
	batch = batch.filter(game._order_alive)
	if batch.is_empty():
		_stop_cooking()
		return
	order = batch[0]
	if fire:
		_fire_left -= delta
		if "sprinkler" in game.upgrades and _fire_left < 7.0:
			game.on_sprinkler(fire.global_position)
			put_out_fire(true)     # the sprinkler puts it out after a moment
		elif _fire_left <= 0.0:
			put_out_fire(false)   # nobody put it out: it burns out and the dish is ruined
		return
	if game.power_out:
		if steam:
			steam.emitting = false
		return
	_animate_tool(delta)
	if steam and _uses_steam and not steam.emitting and cook_left > 0.0:
		steam.emitting = true
	if Kitchen.kind(order.dish) == "raw":
		_chop_t -= delta
		if _chop_t <= 0.0:
			_chop_t = 1.6
			game.sfx_near("chop", global_position)
	# mishap: now and then a pan catches fire (less often for experienced chefs)
	if _uses_steam and cook_left > 0.5 and not "careful" in perks and randf() < delta * game.fire_rate() * (1.0 - 0.15 * (level - 1)):
		_start_fire()
		return
	cook_left -= delta * energy_mult()
	if cook_left > 0.0:
		return
	# done: every plate in the batch needs a spot on the pass
	var slots: Array = []
	for o in batch:
		var s: int = game.reserve_pass_slot(game.extras.wing_door_x() if wing else stove_x)
		if s < 0:
			break
		slots.append(s)
	if slots.size() < batch.size():
		for s in slots:
			game.pass_used[s] = false
		cook_left = 0.0           # wait for space on the pass ("Pass full!" shows meanwhile)
		set_pose("Idle")
		return
	if _pan:
		_pan.queue_free()
		_pan = null
	if steam:
		steam.emitting = false
	var q: int = game.dish_quality(self, order.dish)
	for i in batch.size():
		batch[i].slot = slots[i]
		batch[i].quality = q
		batch[i].flair = "flair" in perks
	game.on_dishes_cooked(self, order.dish, batch.size(), q)
	if _knife:
		_knife.queue_free()
		_knife = null
	game.add_dirt(0.016 * batch.size())
	carry(game.make_plate(order.dish))
	state = "to_pass"
	if wing:
		walk(game.extras.wing_route(game.pass_x[slots[0]]))   # out through the wing's doorway
	else:
		walk([Vector3(game.pass_x[slots[0]], 0, game.PASS_Z - 1.45)])


## Little motions on the stove: a pan is tossed now and then, a pot gently bubbles and turns,
## the knife chops on the cutting board.
func _animate_tool(delta: float) -> void:
	if _pan == null:
		return
	_anim_t += delta
	var base_y := 1.22
	var tool: String = Kitchen.tool_for(order.dish)[0]
	if tool.begins_with("pan"):
		var ph := fmod(_anim_t, 1.6)
		if ph < 0.45:
			var k := sin(ph / 0.45 * PI)
			_pan.position.y = base_y + 0.12 * k
			_pan.rotation.z = -0.35 * k
		else:
			_pan.position.y = base_y
			_pan.rotation.z = 0.0
	elif tool.begins_with("pot"):
		_pan.rotation.y += delta * 0.8
		_pan.position.y = base_y + 0.015 * sin(_anim_t * 9.0)
	elif _knife:
		_knife.position.y = 0.15 + 0.1 * absf(sin(_anim_t * 7.0))
		_knife.position.x = 0.15 + 0.08 * sin(_anim_t * 1.3)


func _stop_cooking() -> void:
	if _knife:
		_knife.queue_free()
		_knife = null
	if _pan:
		_pan.queue_free()
		_pan = null
	if steam:
		steam.emitting = false
	if fire:
		fire.queue_free()
		fire = null
	order = {}
	batch = []
	state = "idle"
	set_pose("Idle")


func _start_fire() -> void:
	fire = game.make_fire(Vector3(stove_x - 0.45, 1.3, stove_z + 0.25))
	_fire_left = 9.0
	day_stats.fires += 1
	if steam:
		steam.emitting = false
	set_pose("Idle")
	react("alert")
	game.on_pan_fire(self)


## Out goes the fire: tapped in time the chef carries on; left to burn out, the dish is ruined
## and has to be cooked again.
func put_out_fire(tapped: bool) -> void:
	if fire == null:
		return
	fire.queue_free()
	fire = null
	set_pose("Interact")
	if not tapped:
		cook_left = cook_total
		day_stats.burnt += 1
		game.on_dish_burnt(self)


func _on_arrived() -> void:
	match role:
		"chef": _chef_arrived()
		"waiter", "runner": _waiter_arrived()
		"busser": _busser_arrived()


func _chef_arrived() -> void:
	match state:
		"to_pass":
			var first := drop()
			for i in batch.size():
				var plate: Node3D = first if i == 0 else game.make_plate(batch[i].dish)
				game.put_on_pass(plate, batch[i])
			add_xp(batch.size())
			order = {}
			batch = []
			state = "returning"
			walk(game.extras.wing_route_home(home) if wing else [home])
		"returning":
			state = "idle"
			rotation.y = PI


# -------------------------------------------------------------- waiter
func _waiter_tick(delta: float) -> void:
	match state:
		"cleaning":
			_timer -= delta
			if _timer <= 0.0:
				game.clean_table(task.table)
				add_xp(1)
				task = {}
				_go_home()
			return
		"taking_order":
			_timer -= delta
			if _timer <= 0.0:
				game.take_party_order(task.party, self)
				add_xp(1)
				task = {}
				_go_home()
			return
		"tidying":
			_timer -= delta
			if _timer <= 0.0:
				_go_home()
			return
	if not state in ["idle", "returning", "to_tidy"]:
		return
	# 1. plates waiting on the pass (two at once if they go the same way)
	var items: Array = game.claim_pass_items(self, plate_capacity())
	if not items.is_empty():
		task = {"items": items}
		state = "to_pickup"
		walk(game.route(position, Vector3(game.pass_x[items[0].slot], 0, game.PASS_Z + 1.3)))
		return
	# 2. guests are queuing and every table is taken or dirty: clear one so they can sit down
	if game.needs_tables():
		var dt: Dictionary = game.claim_dirty_table(self)
		if not dt.is_empty():
			task = {"table": dt}
			state = "to_clean"
			walk(game.route(position, dt.clean_stand))
			return
	# 3. a table ready to order
	var p = game.claim_order_party(self)
	if p != null:
		task = {"party": p}
		state = "to_order"
		walk(game.route(position, p.leader().seat.stand_waiter))
		return
	# 4. a dirty table
	var t: Dictionary = game.claim_dirty_table(self)
	if not t.is_empty():
		task = {"table": t}
		state = "to_clean"
		walk(game.route(position, t.clean_stand))
		return
	# 5. nothing to do: a coffee break if tired, or tidy up a table in their area now and then
	if state == "idle" and _maybe_break():
		return
	if state == "idle":
		_idle_t += delta
		if _idle_t > randf_range(6.0, 10.0):
			_idle_t = 0.0
			var spot = game.tidy_spot(self)
			if spot != null:
				tidy_at = spot
				state = "to_tidy"
				walk(game.route(position, spot))


func _waiter_arrived() -> void:
	match state:
		"to_pickup":
			var items: Array = task.items
			var first: Dictionary = items[0]
			var cart := items.size() > 2 and has_trolley()
			_show_trolley(cart)
			carry(game.take_from_pass(first))
			for i in range(1, items.size()):
				var n: Node3D = game.take_from_pass(items[i])
				if n.get_parent():
					n.get_parent().remove_child(n)
				add_child(n)
				n.position = TROLLEY_PLATES[mini(i, TROLLEY_PLATES.size() - 1)] if cart \
					else EXTRA_PLATES[mini(i - 1, EXTRA_PLATES.size() - 1)]
				n.rotation = Vector3.ZERO
				_extra.append(n)
			_on_trolley()
			var c = first.customer
			# mishap: a slippery plate (less often for experienced waiters); the dish is made again
			if _alive(c) and randf() < game.drop_chance() * (1.0 - 0.15 * (level - 1)):
				game.plate_dropped(self, drop(), {"customer": c, "dish": c.dish})
				task.items = items.slice(1)
				if not _extra.is_empty():
					carry(_take_second())
					_on_trolley()
				_next_delivery()
				return
			_next_delivery()
		"delivering":
			var it: Dictionary = task.items[0]
			var c = it.customer
			var plate := drop()
			if _alive(c):
				face_toward(c.global_position)
				c.quality = int(it.get("quality", 2))
				c.flair = bool(it.get("flair", false))
				c.served_by = self
				c.serve(plate)
				add_xp(1)
				set_pose("PickUp", false)
				if randf() < 0.3:
					game.popup_text(c.global_position + Vector3(0, 2.3, 0), tr("Enjoy!"), Color("fff1c9"), 0.6)
			elif plate:
				plate.queue_free()
			task.items = task.items.slice(1)
			if not _extra.is_empty():
				carry(_take_second())
				_on_trolley()
			_next_delivery()
		"to_order":
			var p = task.party
			if p == null or p.state != "seated" or p.members.is_empty() or not is_instance_valid(p.members[0]):
				task = {}
				_go_home()
				return
			face_toward(p.leader().global_position)
			state = "taking_order"
			_timer = maxf(1.0 - 0.1 * (level - 1), 0.5) * game.extras.order_time_mult()
			set_pose("Interact")
			game.sfx_near("notepad", global_position)
		"to_clean":
			face_toward(task.table.center)
			state = "cleaning"
			_timer = game.clean_time()
			set_pose("PickUp", false)
		"to_tidy":
			state = "tidying"
			_timer = randf_range(1.2, 2.0)
			set_pose("PickUp", false)
		"returning":
			state = "idle"
			_idle_t = 0.0
			rotation.y = PI if role == "runner" else 0.0


func _alive(c) -> bool:
	return is_instance_valid(c) and c.state == "waiting_food"


func _take_second() -> Node3D:
	if _extra.is_empty():
		return null
	var n: Node3D = _extra.pop_front()
	if is_instance_valid(n) and n.get_parent() == self:
		remove_child(n)
	return n if is_instance_valid(n) else null


## Plates carried in one trip: two, three with Serving Trays; a food runner always takes three;
## five with the Serving Trolley.
func plate_capacity() -> int:
	if has_trolley():
		return 5
	if role == "runner" or (game and "serving_trays" in game.upgrades):
		return 3
	return 2


func has_trolley() -> bool:
	return game != null and role in ["waiter", "runner"] and "serving_trolley" in game.upgrades


## The plate in hand rides on the trolley too while it's out (both hands on the handle).
func _on_trolley() -> void:
	if _trolley and _trolley.visible and carried:
		carried.position = TROLLEY_PLATES[0]


func _show_trolley(on: bool) -> void:
	if not on:
		if _trolley:
			_trolley.visible = false
		return
	if _trolley == null:
		_trolley = _make_trolley()
		add_child(_trolley)
	_trolley.visible = true
	_trolley.scale = Vector3.ONE * 0.6
	create_tween().tween_property(_trolley, "scale", Vector3.ONE, 0.15)


## A small steel serving trolley with two shelves, a push handle and four wheels (in front of the waiter).
static func _make_trolley() -> Node3D:
	var root := Node3D.new()
	var steel: StandardMaterial3D = Sarawak._col(Color("c3c9cc"), true, 0.35).duplicate()
	steel.metallic = 0.7
	var wood := Sarawak._col(Color("8a5a36"))
	var dark := Sarawak._col(Color("2b2b2b"))
	Sarawak._mesh(root, Sarawak._box(0.62, 0.04, 0.8), wood, Vector3(0, 0.88, 0.87))
	Sarawak._mesh(root, Sarawak._box(0.62, 0.04, 0.8), wood, Vector3(0, 0.45, 0.87))
	for x in [-0.29, 0.29]:
		for z in [0.5, 1.24]:
			Sarawak._mesh(root, Sarawak._cyl(0.02, 0.02, 0.8, 6), steel, Vector3(x, 0.5, z))
			Sarawak._mesh(root, Sarawak._cyl(0.05, 0.05, 0.03, 10), dark, Vector3(x, 0.06, z), Vector3(0, 0, PI / 2))
		# the push handle rises at the waiter's end
		Sarawak._mesh(root, Sarawak._cyl(0.02, 0.02, 0.18, 6), steel, Vector3(x, 0.98, 0.5))
	Sarawak._mesh(root, Sarawak._cyl(0.025, 0.025, 0.62, 6), steel, Vector3(0, 1.07, 0.5), Vector3(0, 0, PI / 2))
	for mi in root.get_children():
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## Walks to the next guest on this trip, or home when the hands are empty.
func _next_delivery() -> void:
	while not task.get("items", []).is_empty() and not _alive(task.items[0].customer):
		task.items = task.items.slice(1)
		var extra := drop()
		if extra:
			extra.queue_free()
		if not _extra.is_empty():
			carry(_take_second())
			_on_trolley()
	if task.get("items", []).is_empty():
		var left := drop()
		if left:
			left.queue_free()
		task = {}
		_go_home()
		return
	state = "delivering"
	walk(game.route(position, task.items[0].customer.seat.stand_waiter))


# -------------------------------------------------------------- food runner
## A food runner waits at the pass and only carries plates (three at a time) to the tables, so
## the waiters have more time for orders and clearing up.
func _runner_tick(_delta: float) -> void:
	if not state in ["idle", "returning"]:
		return
	var items: Array = game.claim_pass_items(self, plate_capacity())
	if items.is_empty():
		if state == "idle":
			_maybe_break()
		return
	task = {"items": items}
	state = "to_pickup"
	walk(game.route(position, Vector3(game.pass_x[items[0].slot], 0, game.PASS_Z + 1.3)))


# -------------------------------------------------------------- kitchen helpers
## Porter: washes up at the sink (the kitchen keeps clean). Prep cook: chops at the counter by the
## pass (every dish 10% faster, see Main.cook_time). Sous chef: walks over to help the chef with
## the most work (everyone 15% faster).
func _helper_tick(delta: float) -> void:
	match helper_kind:
		"kitchen_porter":
			game.clean_kitchen(delta * 0.006)
		"sous_chef":
			_timer -= delta
			if _timer <= 0.0 and path.is_empty():
				_timer = randf_range(6.0, 9.0)
				var busy: Array = game.chefs.filter(func(c): return c.state == "cooking" and not c.wing)
				if not busy.is_empty():
					var c = busy.pick_random()
					# just behind the chef (towards the pass), never in another cook's place
					walk(game.route(position, Vector3(c.stove_x, 0, game.STOVE_Z + 2.45)))
	if path.is_empty() and pose == "":
		rotation.y = PI if helper_kind != "prep_cook" else 0.0
		set_pose("Use_Item" if helper_kind == "prep_cook" else "Interact")


# -------------------------------------------------------------- busser
## A busser clears dirty tables and, when the kitchen gets messy, scrubs the dishes at the pass.
func _busser_tick(delta: float) -> void:
	match state:
		"cleaning":
			_timer -= delta
			if _timer <= 0.0:
				game.clean_table(task.table)
				task = {}
				_go_home()
			return
		"scrubbing":
			_timer -= delta
			game.clean_kitchen(delta * 0.06)
			if _timer <= 0.0 or game.kitchen_dirt <= 0.02:
				_go_home()
			return
	if not state in ["idle", "returning"]:
		return
	var t: Dictionary = game.claim_dirty_table(self)
	if not t.is_empty():
		task = {"table": t}
		state = "to_clean"
		walk(game.route(position, t.clean_stand))
		return
	if state == "idle" and _maybe_break():
		return
	if game.kitchen_dirt > 0.25 and state == "idle":
		state = "to_scrub"
		walk(game.route(position, Vector3(0.5, 0, game.PASS_Z + 1.3)))


func _busser_arrived() -> void:
	match state:
		"to_clean":
			face_toward(task.table.center)
			state = "cleaning"
			_timer = game.clean_time() * 0.6
			set_pose("PickUp", false)
		"to_scrub":
			rotation.y = PI
			state = "scrubbing"
			_timer = 4.0
			set_pose("Interact")
		"returning":
			state = "idle"
			rotation.y = 0.0


# ------------------------------------------------------------- cashier
## The cashier stays at the register by the door and rings up each bill.
func _cashier_tick(delta: float) -> void:
	if state == "ringing":
		_timer -= delta
		if _timer <= 0.0:
			state = "idle"
			set_pose("")
	elif state == "idle":
		position = position.move_toward(home, delta)
		rotation.y = 0.0


func ring_up() -> void:
	if state == "on_break":
		return
	state = "ringing"
	_timer = 1.1
	rotation.y = 0.0
	set_pose("Interact", false)
	add_xp(1)


# ---------------------------------------------------------- levels
func role_title() -> String:
	match role:
		"chef": return tr("Chef")
		"busser": return tr("Cleaner")
		"cashier": return tr("Cashier")
		"runner": return tr("Food Runner")
		"helper": return tr(game.up_info(helper_kind).name)
	return tr("Server")


func max_level() -> int:
	return 8 if game and "staff_academy" in game.upgrades else MAX_LEVEL


## Chefs cook 8% faster per level up to 5, then 4% per Academy level.
func cook_mult() -> float:
	return (1.0 - 0.08 * mini(level - 1, 4) - 0.04 * maxi(level - 5, 0)) * (0.88 if "fast" in perks else 1.0)


func xp_to_next() -> int:
	return LEVEL_XP[level] - xp if level < max_level() else 0


func add_xp(amount: int) -> void:
	if game.extras.staff_xp_bonus():
		amount *= 2     # Staff Break Room: double XP 30% of the time (+30% on average)
	xp += amount
	var leveled := false
	while level < max_level() and xp >= LEVEL_XP[level]:
		level += 1
		leveled = true
	if leveled:
		_apply_level()
		react("levelup")
		game.staff_leveled(self)


func set_progress(saved_xp: int) -> void:
	xp = saved_xp
	while level < max_level() and xp >= LEVEL_XP[level]:
		level += 1
	_apply_level()


## Waiters walk faster with each level (runners faster still); chefs cook faster (see cook_mult).
func _apply_level() -> void:
	var lvl_speed := 1.0 + (0.06 * (level - 1) if role != "chef" else 0.0)
	if role == "waiter" and waiter_specialty(data) == "runner":
		lvl_speed *= 1.25
	if role == "waiter":
		lvl_speed *= game.extras.waiter_speed_mult()
	_walk_speed = base_speed * float(stats.walk_speed_mult) * lvl_speed
	speed = _walk_speed * energy_mult()


## Walking (and cooking) speed from energy: full speed above half, 75% when worn out.
func energy_mult() -> float:
	return lerpf(0.75, 1.0, clampf(energy / 0.5, 0.0, 1.0))


func is_tired() -> bool:
	return energy < TIRED and state != "on_break"


func _tick_energy(delta: float) -> void:
	if state == "on_break":
		_break_left -= delta
		energy = minf(1.0, energy + delta / BREAK_TIME)
		if _break_left <= 0.0:
			_end_break()
		return
	var busy: bool = state == "cooking" if role == "chef" else not state in ["idle", "returning", "to_tidy", "tidying"]
	energy = clampf(energy + delta * (-DRAIN if busy else REST), 0.0, 1.0)
	speed = _walk_speed * energy_mult()


## Called when a worker has nothing to do: a tired one takes a coffee break (Staff Break Room).
func _maybe_break() -> bool:
	if energy >= TIRED or game == null or not "break_room" in game.upgrades or not game.can_take_break(self):
		return false
	state = "on_break"
	_break_left = BREAK_TIME
	_body_scale = scale
	set_pose("Idle")
	game.popup_text(global_position + Vector3(0, 2.4, 0), tr("Coffee break"), Color("fff1c9"), 0.6)
	var tw := create_tween()
	tw.tween_property(self, "scale", _body_scale * 0.05, 0.3)
	tw.tween_callback(func(): visible = false)
	return true


func _end_break() -> void:
	energy = 1.0
	state = "idle"
	_idle_t = 0.0
	visible = true
	scale = _body_scale * 0.05
	create_tween().tween_property(self, "scale", _body_scale, 0.3)
	speed = _walk_speed


## A new day: everyone comes in rested.
func rest_overnight() -> void:
	if state == "on_break":
		_end_break()
	energy = 1.0
	speed = _walk_speed


func _go_home() -> void:
	state = "returning"
	set_pose("")
	walk(game.route(position, home))
