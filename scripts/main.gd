extends Node3D
## Bistro Tycoon: builds the restaurant, runs the economy and the HUD.
## Art: KayKit Restaurant Bits + KayKit Character Pack: Adventurers (CC0, Kay Lousberg),
## installed from the Godot Asset Library.

const RB := "res://addons/kaykit_restaurant_bits/gltf/"
const CH := "res://addons/kaykit_character_pack_adventures/Characters/gltf/"

# ------------------------------------------------------------------ layout
const TABLE_SLOTS := [Vector3(0, 0, 0), Vector3(-7, 0, 0), Vector3(7, 0, 0),
		Vector3(0, 0, 8), Vector3(-7, 0, 8), Vector3(7, 0, 8)]
const STOVE_SLOTS := [-2.0, 2.0, -6.0, 6.0]
const STOVE_Z := -8.7
const PASS_Z := -4.5
const PASS_SLOTS := [-2.5, -1.5, -0.5, 0.5, 1.5, 2.5]
const AISLES := [-2.2, 4.0]
const LANES := [-10.6, -3.5, 3.5, 10.6]
const ENTRY := Vector3(10.6, 0, 4)
const DOOR_OUT := Vector3(13.6, 0, 4)
const SPAWN := Vector3(22, 0, 4)
const WAITER_HOMES := [Vector3(-1.2, 0, -2.6), Vector3(1.2, 0, -2.6), Vector3(-5.5, 0, -2.6), Vector3(5.5, 0, -2.6)]
const CUSTOMER_MODELS := ["Knight", "Mage", "Rogue", "Rogue_Hooded", "Barbarian"]

const DISHES := {
	"burger": {"name": "Burger", "model": "food_burger", "price": 10, "cook": 4.0, "unlock": 0},
	"stew": {"name": "Hearty Stew", "model": "food_stew", "price": 16, "cook": 5.5, "unlock": 150},
	"dinner": {"name": "Steak Dinner", "model": "food_dinner", "price": 28, "cook": 7.0, "unlock": 400},
}
const DAY_LENGTH := 120.0

# ------------------------------------------------------------------- state
var money := 60
var rating := 3.5
var day := 1
var day_clock := 0.0
var day_earnings := 0
var served := 0
var unlocked: Array[String] = ["burger"]
var cook_level := 0
var marketing_level := 0
var decor_level := 0
var seats: Array = []
var table_count := 0
var chefs: Array = []
var waiters: Array = []
var customers: Array = []
var orders: Array = []
var pass_items: Array = []
var pass_used := [false, false, false, false, false, false]
var queue: Array = []
var spawn_timer := 2.0
var demo := false
var _auto_timer := 3.0
var _scenes := {}

var camera: Camera3D
var hud: CanvasLayer
var overlay: Control
var money_label: Label
var info_label: Label
var stars: Control
var toast: Label
var shop_buttons := {}
var music: AudioStreamPlayer
var coin_sfx: AudioStreamPlayer
var music_button: Button


func _ready() -> void:
	randomize()
	demo = "--demo" in OS.get_cmdline_user_args()
	if demo:
		money = 180
		spawn_timer = 0.5
		Engine.time_scale = 1.5
	_build_environment()
	_build_room()
	_build_kitchen()
	add_table()
	add_table()
	hire_chef()
	hire_waiter()
	_build_hud()
	_build_audio()
	_refresh_hud()
	show_toast("Day 1 - Bistro is open!")


# ============================================================ asset helpers
func has_model(model_name: String) -> bool:
	return ResourceLoader.exists(RB + model_name + ".gltf")


func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


func make_model(model_name: String) -> Node3D:
	return _scene(RB + model_name + ".gltf").instantiate()


func place(model_name: String, pos: Vector3, rot_y := 0.0, scale_v := 1.0) -> Node3D:
	var n := make_model(model_name)
	add_child(n)
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * scale_v
	return n


func make_plate(dish: String) -> Node3D:
	var plate := make_model("plate")
	var food := make_model(DISHES[dish].model)
	food.scale = Vector3.ONE * 0.8
	food.position.y = 0.06
	plate.add_child(food)
	plate.scale = Vector3.ONE * 0.85
	return plate


# ============================================================ world building
func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("9ccbe6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1dc")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 28, 0)
	sun.light_energy = 0.85
	sun.light_color = Color("fff4e2")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)

	camera = Camera3D.new()
	camera.fov = 34.0
	add_child(camera)
	camera.position = Vector3(4, 25, 24)
	camera.look_at(Vector3(0.6, 0, 1.2))

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("7fae62")
	ground.material_override = gm
	ground.position.y = -0.05
	add_child(ground)

	var walk_path := MeshInstance3D.new()
	var wp := BoxMesh.new()
	wp.size = Vector3(12, 0.08, 3.2)
	walk_path.mesh = wp
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color("d9cdb4")
	walk_path.material_override = wm
	walk_path.position = Vector3(18, -0.01, 4)
	add_child(walk_path)


func _build_room() -> void:
	# floor: 4x4 tiles (their top surface is at y=0.5)
	for x in range(-10, 11, 4):
		for z in range(-8, 9, 4):
			place("floor_kitchen", Vector3(x, -0.5, z))
	# back wall
	for x in range(-10, 11, 4):
		place("wall", Vector3(x, 0, -10))
	# side walls
	for z in range(-8, 9, 4):
		var left := "wall_window_open" if z in [0, 8] else "wall"
		place(left, Vector3(-12, 0, z), PI / 2)
		var right := "wall"
		if z == 4:
			right = "wall_doorway"
		elif z in [-4, 0, 8]:
			right = "wall_window_open" if z != -4 else "wall"
		place(right, Vector3(12, 0, z), -PI / 2)
	# front is left open so the camera can see inside
	# corner pillars
	for p in [Vector3(-12, 0, -10), Vector3(12, 0, -10)]:
		place("pillar_B", p, 0, 0.9)


func _build_kitchen() -> void:
	# serving pass (tables in the middle, counters on the sides)
	for x in [-3, -1, 1, 3]:
		place("kitchentable_A", Vector3(x, 0, PASS_Z))
	for x in [-11, -9, -7, -5, 5, 7, 9, 11]:
		place("kitchencounter_straight_A", Vector3(x, 0, PASS_Z), PI)
	place("jar_A_large", Vector3(-9, 1.0, PASS_Z), 0, 1.0)
	place("jar_B_medium", Vector3(-8.4, 1.0, PASS_Z + 0.3), 0, 1.0)
	place("papertowel", Vector3(8.6, 1.0, PASS_Z), 0, 1.0)
	place("mustard", Vector3(4.6, 1.0, PASS_Z + 0.2), 0, 1.0)
	# back-of-house decoration
	place("fridge_A_decorated", Vector3(-10.3, 0, -9.0))
	place("kitchencounter_sink", Vector3(9.6, 0, -9.0))
	place("kitchencounter_straight_A_decorated", Vector3(11, 0, -7.5), -PI / 2)
	place("crate_tomatoes", Vector3(-10.8, 0, -6.3), PI / 2, 0.75)
	place("crate_potatoes", Vector3(10.8, 0, -5.9), 0, 0.75)
	place("towelrail", Vector3(-8.0, 0, -9.6))


func add_table() -> bool:
	if table_count >= TABLE_SLOTS.size():
		return false
	var c: Vector3 = TABLE_SLOTS[table_count]
	table_count += 1
	place("table_round_A", c)
	var aisle_side := -1.0 if c.z < 2.0 else -1.0
	for side in [-1.0, 1.0]:
		var chair_pos := c + Vector3(side * 1.75, 0, 0)
		place("chair_A", chair_pos, side * -PI / 2 + 0.0)
		seats.append({
			"pos": chair_pos + Vector3(side * 0.05, 0, 0),
			"facing": atan2(-side, 0.0),
			"food_pos": c + Vector3(side * 0.75, 1.0, 0),
			"stand_waiter": c + Vector3(side * 1.75, 0, aisle_side * 1.35),
			"stand_customer": c + Vector3(side * 1.75, 0, 0),
			"customer": null,
			"dirty": null,
			"claimed": false,
		})
	_pop_in(get_child(get_child_count() - 3))
	return true


func hire_chef() -> bool:
	if chefs.size() >= STOVE_SLOTS.size():
		return false
	var x: float = STOVE_SLOTS[chefs.size()]
	place("stove_multi", Vector3(x, 0, STOVE_Z))
	var chef := Staff.new()
	add_child(chef)
	chef.stove_x = x
	chef.begin(self, _scene(CH + "Barbarian.glb"), "chef", Vector3(x, 0, STOVE_Z + 1.55))
	chefs.append(chef)
	return true


func hire_waiter() -> bool:
	if waiters.size() >= WAITER_HOMES.size():
		return false
	var w := Staff.new()
	add_child(w)
	w.begin(self, _scene(CH + "Rogue.glb"), "waiter", WAITER_HOMES[waiters.size()])
	waiters.append(w)
	return true


func _pop_in(n: Node3D) -> void:
	var s := n.scale
	n.scale = s * 0.01
	create_tween().tween_property(n, "scale", s, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ================================================================ routing
func _aisle_for(p: Vector3) -> float:
	var best: float = AISLES[0]
	for a in AISLES:
		if absf(p.z - a) < absf(p.z - best):
			best = a
	return best


## Manhattan-style path that keeps to aisles and lanes so nobody walks through tables.
func route(from: Vector3, to: Vector3) -> Array:
	var a1 := _aisle_for(from)
	var a2 := _aisle_for(to)
	var pts: Array = [Vector3(from.x, 0, a1)]
	if not is_equal_approx(a1, a2):
		var mid := (from.x + to.x) * 0.5
		var lane: float = LANES[0]
		for l in LANES:
			if absf(l - mid) < absf(lane - mid):
				lane = l
		pts.append(Vector3(lane, 0, a1))
		pts.append(Vector3(lane, 0, a2))
	pts.append(Vector3(to.x, 0, a2))
	pts.append(to)
	return pts


func queue_point(i: int) -> Vector3:
	return DOOR_OUT + Vector3(1.4 * (i + 1), 0, 0.6 if i % 2 == 0 else -0.6)


# =============================================================== gameplay
func _process(delta: float) -> void:
	day_clock += delta
	if day_clock >= DAY_LENGTH:
		day_clock = 0.0
		show_toast("Day %d complete!  Earned $%d" % [day, day_earnings])
		day += 1
		day_earnings = 0
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = _spawn_interval()
		if customers.size() < seats.size() + 4:
			_spawn_customer()
	if demo:
		_autopilot(delta)
	_refresh_hud()
	overlay.queue_redraw()


func _spawn_interval() -> float:
	var base := lerpf(13.0, 4.0, (rating - 1.0) / 4.0) * pow(0.82, marketing_level)
	base *= 6.0 / (4.0 + table_count)
	return base * randf_range(0.7, 1.3)


func _spawn_customer() -> void:
	var c := Customer.new()
	add_child(c)
	c.position = SPAWN + Vector3(0, 0, randf_range(-0.6, 0.6))
	c.begin(self, _scene(CH + CUSTOMER_MODELS.pick_random() + ".glb"))
	customers.append(c)


func customer_at_door(c: Customer) -> void:
	var s := _free_seat()
	if not s.is_empty() and queue.is_empty():
		s.customer = c
		c.go_to_seat(s)
	elif queue.size() < 5:
		queue.append(c)
		c.join_queue(queue.size() - 1)
	else:
		c.storm_out()


func _free_seat() -> Dictionary:
	var free := seats.filter(func(s): return s.customer == null and s.dirty == null)
	if free.is_empty():
		return {}
	return free.pick_random()


func _seat_queue() -> void:
	while not queue.is_empty():
		var s := _free_seat()
		if s.is_empty():
			return
		var c: Customer = queue.pop_front()
		s.customer = c
		c.go_to_seat(s)
		_reflow_queue()


func _reflow_queue() -> void:
	for i in queue.size():
		queue[i].join_queue(i)


func leave_queue(c: Customer) -> void:
	queue.erase(c)
	_reflow_queue()


func free_seat(s: Dictionary) -> void:
	s.customer = null
	_seat_queue()


func leave_dirty_plate(s: Dictionary) -> void:
	var p := make_model("plate_dirty")
	add_child(p)
	p.global_position = s.food_pos
	p.scale = Vector3.ONE * 0.85
	s.dirty = p
	s.claimed = false


func claim_dirty_seat() -> Dictionary:
	for s in seats:
		if s.dirty != null and not s.claimed:
			s.claimed = true
			return s
	return {}


func clean_seat(s: Dictionary) -> void:
	if s.dirty:
		s.dirty.queue_free()
	s.dirty = null
	s.claimed = false
	_seat_queue()


func pick_dish() -> String:
	return unlocked.pick_random()


func place_order(c: Customer) -> void:
	orders.append({"customer": c, "dish": c.dish})


func take_order() -> Dictionary:
	while not orders.is_empty():
		var o: Dictionary = orders.pop_front()
		if is_instance_valid(o.customer) and o.customer.state == "waiting_food":
			return o
	return {}


func cook_time(dish: String) -> float:
	return DISHES[dish].cook * pow(0.8, cook_level)


func reserve_pass_slot() -> int:
	for i in pass_used.size():
		if not pass_used[i]:
			pass_used[i] = true
			return i
	return -1


func put_on_pass(plate: Node3D, order: Dictionary) -> void:
	add_child(plate)
	plate.position = Vector3(PASS_SLOTS[order.slot], 1.0, PASS_Z)
	pass_items.append({"node": plate, "customer": order.customer, "slot": order.slot, "claimed": false})


func claim_pass_item() -> Dictionary:
	for it in pass_items:
		if it.claimed:
			continue
		if not (is_instance_valid(it.customer) and it.customer.state == "waiting_food"):
			# guest left: bin the plate
			it.node.queue_free()
			pass_used[it.slot] = false
			pass_items.erase(it)
			return {}
		it.claimed = true
		return it
	return {}


func take_from_pass(it: Dictionary) -> Node3D:
	pass_items.erase(it)
	pass_used[it.slot] = false
	return it.node


func patience_mult() -> float:
	return pow(0.85, decor_level)


func customer_paid(c: Customer) -> void:
	var price: int = DISHES[c.dish].price
	var tip := int(round(price * 0.6 * c.patience))
	var total := price + tip
	money += total
	day_earnings += total
	served += 1
	var review := 3.0 + 2.0 * c.patience
	rating = clampf(lerpf(rating, review, 0.12), 1.0, 5.0)
	popup_text(c.global_position + Vector3(0, 2.4, 0), "+$%d" % total, Color("ffd34d"))
	_bounce_money()
	coin_sfx.pitch_scale = randf_range(0.95, 1.08)
	coin_sfx.play()


func customer_angry(c: Customer) -> void:
	rating = clampf(lerpf(rating, 1.0, 0.12), 1.0, 5.0)
	popup_text(c.global_position + Vector3(0, 2.4, 0), "Too slow!", Color("ff5a4f"))


# ================================================================== shop
func _shop_defs() -> Array:
	var next_dish := ""
	for d in DISHES:
		if d not in unlocked:
			next_dish = d
			break
	var menu_title := "Menu Complete"
	var menu_desc := "all dishes unlocked"
	var menu_cost := 0
	if next_dish != "":
		menu_title = "Add " + DISHES[next_dish].name
		menu_desc = "$%d per plate" % DISHES[next_dish].price
		menu_cost = DISHES[next_dish].unlock
	return [
		{"id": "table", "title": "New Table", "desc": "+2 seats",
			"cost": int(50 * pow(1.7, table_count - 2)), "max": table_count >= TABLE_SLOTS.size()},
		{"id": "chef", "title": "Hire Chef", "desc": "+1 stove & cook",
			"cost": int(110 * pow(1.9, chefs.size() - 1)), "max": chefs.size() >= STOVE_SLOTS.size()},
		{"id": "waiter", "title": "Hire Waiter", "desc": "faster service",
			"cost": int(90 * pow(1.9, waiters.size() - 1)), "max": waiters.size() >= WAITER_HOMES.size()},
		{"id": "cook", "title": "Better Stoves", "desc": "cook 20% faster",
			"cost": int(70 * pow(2.0, cook_level)), "max": cook_level >= 5},
		{"id": "menu", "title": menu_title, "desc": menu_desc, "cost": menu_cost, "max": next_dish == "", "dish": next_dish},
		{"id": "decor", "title": "Cozy Decor", "desc": "guests wait longer",
			"cost": int(120 * pow(2.0, decor_level)), "max": decor_level >= 4},
		{"id": "ads", "title": "Marketing", "desc": "more guests",
			"cost": int(90 * pow(2.0, marketing_level)), "max": marketing_level >= 5},
	]


func buy(id: String) -> void:
	for d in _shop_defs():
		if d.id != id:
			continue
		if d.max or money < d.cost:
			return
		money -= d.cost
		match id:
			"table":
				add_table()
				_seat_queue()
			"chef": hire_chef()
			"waiter": hire_waiter()
			"cook": cook_level += 1
			"menu": unlocked.append(d.dish)
			"decor":
				decor_level += 1
				_place_decor(decor_level)
			"ads": marketing_level += 1
		show_toast("Bought: " + d.title)
		_refresh_hud()
		return


func _place_decor(level: int) -> void:
	var spots := [[Vector3(-10.6, 0, 2.0), "crate_onions"], [Vector3(-10.6, 0, 6.2), "table_round_A_small_decorated"],
		[Vector3(3.5, 0, 9.0), "jar_D_large"], [Vector3(-3.5, 0, 9.0), "jar_C_small"]]
	var s: Array = spots[(level - 1) % spots.size()]
	if has_model(s[1]):
		_pop_in(place(s[1], s[0], 0.0, 0.8))


## Demo mode: buys upgrades on its own so the preview shows the restaurant growing.
func _autopilot(delta: float) -> void:
	_auto_timer -= delta
	if _auto_timer > 0.0:
		return
	_auto_timer = 2.5
	var order := ["table", "waiter", "chef", "menu", "table", "cook", "ads", "table", "chef", "decor", "menu", "table", "waiter"]
	for id in order:
		for d in _shop_defs():
			if d.id == id and not d.max and money >= d.cost:
				buy(id)
				return


# =================================================================== HUD
func _style(bg: Color, radius := 12, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(10)
	if border.a > 0:
		sb.set_border_width_all(2)
		sb.border_color = border
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	return sb


func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)

	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	hud.add_child(overlay)

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _style(Color(0.13, 0.09, 0.07, 0.88), 14, Color("e0a84a")))
	top.position = Vector2(16, 14)
	hud.add_child(top)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	top.add_child(vb)
	var title := Label.new()
	title.text = "BISTRO TYCOON"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color("e0a84a"))
	vb.add_child(title)
	money_label = Label.new()
	money_label.add_theme_font_size_override("font_size", 34)
	money_label.add_theme_color_override("font_color", Color("ffd34d"))
	money_label.pivot_offset = Vector2(0, 20)
	vb.add_child(money_label)
	stars = Control.new()
	stars.custom_minimum_size = Vector2(170, 26)
	stars.draw.connect(_draw_stars)
	vb.add_child(stars)
	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 15)
	info_label.add_theme_color_override("font_color", Color("f3e6d3"))
	vb.add_child(info_label)

	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.add_theme_constant_override("separation", 8)
	hud.add_child(bar)
	for d in _shop_defs():
		var b := Button.new()
		b.custom_minimum_size = Vector2(158, 70)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal", _style(Color("3b2a1f"), 12, Color("8a6338")))
		b.add_theme_stylebox_override("hover", _style(Color("4d3626"), 12, Color("e0a84a")))
		b.add_theme_stylebox_override("pressed", _style(Color("2a1d15"), 12, Color("e0a84a")))
		b.add_theme_stylebox_override("disabled", _style(Color(0.17, 0.14, 0.12, 0.85), 12, Color(0.35, 0.3, 0.25)))
		b.add_theme_color_override("font_color", Color("fff3df"))
		b.add_theme_color_override("font_hover_color", Color("ffffff"))
		b.add_theme_color_override("font_disabled_color", Color(0.6, 0.55, 0.5))
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(buy.bind(d.id))
		bar.add_child(b)
		shop_buttons[d.id] = b
	bar.reset_size()
	bar.offset_left = -bar.size.x * 0.5
	bar.offset_right = bar.size.x * 0.5
	bar.offset_top = -bar.size.y - 14
	bar.offset_bottom = -14

	toast = Label.new()
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.offset_top = 22
	toast.add_theme_font_size_override("font_size", 22)
	toast.add_theme_color_override("font_color", Color("fff3df"))
	toast.add_theme_stylebox_override("normal", _style(Color(0.13, 0.09, 0.07, 0.85), 18, Color("e0a84a")))
	toast.modulate.a = 0.0
	hud.add_child(toast)


func _refresh_hud() -> void:
	if money_label == null:
		return
	money_label.text = "$ %d" % money
	var hour := 9 + int(day_clock / DAY_LENGTH * 12.0)
	var minute := int(fmod(day_clock / DAY_LENGTH * 12.0, 1.0) * 60.0) / 15 * 15
	info_label.text = "Day %d   %02d:%02d   Served %d\nTables %d   Chefs %d   Waiters %d" % [
		day, hour, minute, served, table_count, chefs.size(), waiters.size()]
	stars.queue_redraw()
	for d in _shop_defs():
		var b: Button = shop_buttons[d.id]
		b.text = "%s\n%s\n%s" % [d.title, d.desc, "MAXED" if d.max else "$%d" % d.cost]
		b.disabled = d.max or money < d.cost


func _draw_stars() -> void:
	for i in 5:
		var c := Vector2(13 + i * 28, 13)
		var pts := PackedVector2Array()
		for k in 10:
			var r := 12.0 if k % 2 == 0 else 5.2
			var a := -PI / 2 + k * PI / 5
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		stars.draw_colored_polygon(pts, Color(0.35, 0.28, 0.22))
		var fill := clampf(rating - i, 0.0, 1.0)
		if fill > 0.0:
			var clipped := Geometry2D.intersect_polygons(pts, PackedVector2Array([
				c + Vector2(-13, -13), c + Vector2(-13 + 26 * fill, -13), c + Vector2(-13 + 26 * fill, 13), c + Vector2(-13, 13)]))
			for poly in clipped:
				stars.draw_colored_polygon(poly, Color("ffc93c"))
	stars.draw_string(ThemeDB.fallback_font, Vector2(146, 20), "%.1f" % rating, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("f3e6d3"))


func _draw_overlay() -> void:
	var font := ThemeDB.fallback_font
	for c in customers:
		if not is_instance_valid(c):
			continue
		if c.state in ["queue", "waiting_food"]:
			var p := camera.unproject_position(c.global_position + Vector3(0, 2.05, 0))
			var w := 46.0
			var r := Rect2(p.x - w / 2, p.y, w, 7)
			overlay.draw_rect(r.grow(2), Color(0, 0, 0, 0.55))
			var col := Color("5ad16a").lerp(Color("ff5a4f"), 1.0 - c.patience)
			overlay.draw_rect(Rect2(r.position, Vector2(w * clampf(c.patience, 0, 1), 7)), col)
			if c.state == "queue":
				overlay.draw_string(font, p + Vector2(-w / 2, -6), "waiting", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	for ch in chefs:
		if ch.state == "cooking":
			var p := camera.unproject_position(Vector3(ch.stove_x, 2.3, STOVE_Z))
			var w := 56.0
			var r := Rect2(p.x - w / 2, p.y, w, 8)
			overlay.draw_rect(r.grow(2), Color(0, 0, 0, 0.55))
			overlay.draw_rect(Rect2(r.position, Vector2(w * (1.0 - ch.cook_left / ch.cook_total), 8)), Color("ffb03a"))
			overlay.draw_string(font, p + Vector2(-w / 2, -6), DISHES[ch.order.dish].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


func show_toast(text: String) -> void:
	if toast == null:
		return
	toast.text = "  " + text + "  "
	toast.reset_size()
	toast.offset_left = -toast.size.x * 0.5
	toast.offset_right = toast.size.x * 0.5
	var tw := create_tween()
	tw.tween_property(toast, "modulate:a", 1.0, 0.25)
	tw.tween_interval(2.2)
	tw.tween_property(toast, "modulate:a", 0.0, 0.5)


# ================================================================= audio
func _build_audio() -> void:
	# Original lo-fi loop synthesized by tools/make_music.py
	var track: AudioStreamOggVorbis = load("res://audio/chill_bistro.ogg")
	track.loop = true
	music = AudioStreamPlayer.new()
	music.stream = track
	music.volume_db = -9.0
	add_child(music)
	music.play()
	coin_sfx = AudioStreamPlayer.new()
	coin_sfx.stream = load("res://audio/coin.ogg")
	coin_sfx.volume_db = -14.0
	add_child(coin_sfx)

	music_button = Button.new()
	music_button.text = "Music: On"
	music_button.focus_mode = Control.FOCUS_NONE
	music_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	music_button.offset_left = -130
	music_button.offset_right = -16
	music_button.offset_top = 16
	music_button.add_theme_stylebox_override("normal", _style(Color(0.13, 0.09, 0.07, 0.88), 12, Color("e0a84a")))
	music_button.add_theme_stylebox_override("hover", _style(Color("4d3626"), 12, Color("e0a84a")))
	music_button.add_theme_stylebox_override("pressed", _style(Color("2a1d15"), 12, Color("e0a84a")))
	music_button.add_theme_color_override("font_color", Color("ffd34d"))
	music_button.pressed.connect(_toggle_music)
	hud.add_child(music_button)


func _toggle_music() -> void:
	music.stream_paused = not music.stream_paused
	music_button.text = "Music: Off" if music.stream_paused else "Music: On"


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_M:
		_toggle_music()


func _bounce_money() -> void:
	var tw := create_tween()
	tw.tween_property(money_label, "scale", Vector2(1.15, 1.15), 0.08)
	tw.tween_property(money_label, "scale", Vector2.ONE, 0.15)


func popup_text(pos: Vector3, text: String, color: Color, size_mult := 1.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = int(72 * size_mult)
	l.outline_size = 18
	l.pixel_size = 0.012
	l.modulate = color
	l.outline_modulate = Color(0.1, 0.05, 0.02)
	add_child(l)
	l.global_position = pos
	var tw := create_tween().set_parallel()
	tw.tween_property(l, "position:y", pos.y + 1.6, 1.3).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 1.3).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


# ================================================================= input
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# click a dirty table to bus it yourself
		for s in seats:
			if s.dirty != null and not s.claimed:
				if camera.unproject_position(s.food_pos).distance_to(event.position) < 40.0:
					popup_text(s.food_pos + Vector3(0, 0.5, 0), "Clean!", Color("9be7ff"), 0.7)
					clean_seat(s)
					return
