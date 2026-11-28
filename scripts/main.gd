extends Node3D
## Bistro Tycoon: builds the restaurant, runs the economy, days, saving and the HUD.
## Art: KayKit Restaurant Bits + KayKit Character Pack: Adventurers (CC0, Kay Lousberg),
## installed from the Godot Asset Library. Audio is synthesized by tools/make_audio.py.

const RB := "res://addons/kaykit_restaurant_bits/gltf/"
const CH := "res://addons/kaykit_character_pack_adventures/Characters/gltf/"
const SAVE_PATH := "user://bistro_save.json"

# ------------------------------------------------------------------ layout
const TABLE_SLOTS := [Vector3(0, 0, 0), Vector3(-7, 0, 0), Vector3(7, 0, 0),
		Vector3(0, 0, 7), Vector3(-7, 0, 7), Vector3(7, 0, 7)]
const SEAT_DIRS := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
const STOVE_SLOTS := [-2.0, 2.0, -6.0, 6.0]
const STOVE_Z := -8.7
const PASS_Z := -4.5
const PASS_SLOTS := [-2.5, -1.5, -0.5, 0.5, 1.5, 2.5]
const AISLES := [-2.8, 3.6, 9.7]
const LANES := [-10.6, -3.5, 3.5, 10.6]
const ENTRY := Vector3(10.6, 0, 4)
const DOOR_OUT := Vector3(13.6, 0, 4)
const SPAWN := Vector3(34, 0, 12.3)
const SIDEWALK_Z := 12.3
const PATH_X := 24.5
const WAITER_HOMES := [Vector3(-1.2, 0, -2.9), Vector3(1.2, 0, -2.9), Vector3(-5.5, 0, -2.9), Vector3(5.5, 0, -2.9)]
const MAX_QUEUE := 3

const DISHES := {
	"burger": {"name": "Burger", "model": "food_burger", "price": 12, "cook": 4.0, "unlock": 0},
	"mash": {"name": "Garden Mash", "model": "food_ingredient_potato_mashed", "price": 10, "cook": 2.8, "unlock": 90},
	"stew": {"name": "Hearty Stew", "model": "food_stew", "price": 18, "cook": 5.5, "unlock": 150},
	"veggie": {"name": "Veggie Burger", "model": "food_vegetableburger", "price": 16, "cook": 4.5, "unlock": 260},
	"dinner": {"name": "Steak Dinner", "model": "food_dinner", "price": 30, "cook": 7.0, "unlock": 400},
	"ham": {"name": "Glazed Ham", "model": "food_ingredient_ham_cooked", "price": 38, "cook": 8.5, "unlock": 700},
}
const DAY_LENGTH := 360.0  # six real minutes from 07:00 to 23:00
const OPEN_HOUR := 7.0
const CLOSE_HOUR := 23.0
const AUTOSAVE_EVERY := 10.0
const VIP_MULT := 2.2
const TRAIN_COST := [0, 100, 200, 350, 550]   # cost to train from level N to N+1
const BANKRUPT_DAYS := 3

# ------------------------------------------------------------------- state
var money := 120
var rating := 3.5
var day := 1
var day_clock := 0.0
var served_total := 0
var unlocked: Array[String] = ["burger"]
var cook_level := 0
var marketing_level := 0
var decor_owned: Array = []      # ids from Decor.ITEMS
var goal_index := 0
var vips_total := 0
var special_dish := "burger"     # Dish of the Day: +30% price, ordered more often
var _was_rush := false
var _glows: Array = []           # lights / glowing materials that brighten in the evening
var _time := 0.0
var env: Environment
var sun: DirectionalLight3D
var decor_panel: PanelContainer
var decor_buttons := {}
var goal_title: Label
var goal_text: Label
var goal_bar: ProgressBar
var goal_reward: Label
var table_count := 0
var today := {}
var tables: Array = []
var chefs: Array = []
var waiters: Array = []
var customers: Array = []
var orders: Array = []
var pass_items: Array = []
var pass_used := [false, false, false, false, false, false]
var queue: Array = []        # parties waiting at the door
var spawn_timer := 2.0
var demo := false
var factory: BistroCharacterFactory
var _auto_timer := 3.0
var _autosave_timer := AUTOSAVE_EVERY
var _scenes := {}
# progression that survives opening a new branch
var prestige_stars := 0
var branch := 1
var branch_earned := 0
var guestbook := {}          # catalog ids of guests served at least once
var staff_hired := {}        # catalog ids of staff ever hired
var debt_days := 0
# events
var event_spawn_mult := 1.0
var power_out := false
var events: EventDirector
var ui: UIPanels
var corner_row: HBoxContainer
var shop_bar: HBoxContainer
var top_panel: PanelContainer
var neighborhood: Neighborhood
var weather: WeatherSystem
var ground_mat: StandardMaterial3D
var _saved_weather := ["", ""]
var _ceiling_lights: Array = []

var camera: CameraRig
var hud: CanvasLayer
var overlay: Control
var money_label: Label
var info_label: Label
var stars: Control
var toast: Label
var summary: PanelContainer
var shop_buttons := {}
var music: AudioStreamPlayer
var music_button: Button
var sizzle: AudioStreamPlayer
var _sfx := {}


func _ready() -> void:
	randomize()
	var args := OS.get_cmdline_user_args()
	demo = "--demo" in args
	_reset_today()
	factory = BistroCharacterFactory.new()
	add_child(factory)
	_build_environment()
	_build_room()
	_build_kitchen()
	neighborhood = Neighborhood.new()
	add_child(neighborhood)
	neighborhood.build(self)
	_build_ceiling_lights()
	var loaded := false
	if not demo and not "--new" in args:
		loaded = _load_game()
	if not loaded:
		add_table()
		add_table()
		hire_chef()
		hire_waiter()
	if demo:
		money = 220
		spawn_timer = 0.5
		Engine.time_scale = 1.5
	_build_hud()
	ui = UIPanels.new()
	add_child(ui)
	ui.setup(self)
	_setup_mobile_ui()
	_build_audio()
	weather = WeatherSystem.new()
	add_child(weather)
	weather.setup(self)
	set_low_graphics(ui.low_gfx_box.button_pressed)
	weather.begin_day(_saved_weather[0], _saved_weather[1])
	if not loaded:
		special_dish = _pick_special()
	events = EventDirector.new()
	events.game = self
	add_child(events)
	_refresh_hud()
	var skip_title: bool = demo or "--new" in args or Engine.has_meta("skip_title")
	if Engine.has_meta("skip_title"):
		Engine.remove_meta("skip_title")
	if not skip_title:
		ui.show_title(loaded)
	if Engine.has_meta("branch_toast"):
		show_toast(Engine.get_meta("branch_toast"))
		Engine.remove_meta("branch_toast")
	else:
		show_toast(("Welcome back! Day %d, %s" % [day, clock_text()]) if loaded else "Day 1 - Bistro is open!")


## Fingers are less precise than a mouse, so taps get a bigger target.
func _touch_scale() -> float:
	return 1.6 if DisplayServer.is_touchscreen_available() else 1.0


## Low graphics: no shadows or anti-aliasing and lighter weather particles, for phones.
func set_low_graphics(on: bool) -> void:
	sun.shadow_enabled = not on
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if on else Viewport.MSAA_2X
	if weather:
		weather.rain.amount = 500 if on else 1400
		weather.snow.amount = 350 if on else 900


func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func demo_title_hold() -> bool:
	return ui != null and ui.title_layer != null


func all_actors() -> Array:
	return customers + chefs + waiters


func _reset_today() -> void:
	today = {"revenue": 0, "tips": 0, "served": 0, "lost": 0, "vips": 0, "rating_start": rating}
	special_dish = _pick_special()


## Seasonal comfort food: hot dishes in winter and autumn, lighter ones in spring and summer.
func _pick_special() -> String:
	if weather == null:
		return unlocked.pick_random()
	var likes: Array = {"Winter": ["stew", "ham", "dinner"], "Autumn": ["stew", "dinner", "ham"],
		"Spring": ["veggie", "mash", "burger"], "Summer": ["veggie", "burger", "mash"]}[weather.season()]
	var pool: Array = unlocked.filter(func(d): return d in likes)
	return (pool if not pool.is_empty() and randf() < 0.75 else unlocked).pick_random()


func _build_ceiling_lights() -> void:
	for p in [Vector3(-6, 4.6, 0.5), Vector3(6, 4.6, 0.5), Vector3(-6, 4.6, 7), Vector3(6, 4.6, 7), Vector3(0, 4.6, -7)]:
		var l := OmniLight3D.new()
		l.light_color = Color("ffd9a8")
		l.omni_range = 10.0
		l.light_energy = 0.0
		add_child(l)
		l.position = p
		_glows.append({"light": l, "max": 1.1})


# ============================================================ asset helpers
func has_model(model_name: String) -> bool:
	return ResourceLoader.exists(RB + model_name + ".gltf")


func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


func character_scene(base: String) -> PackedScene:
	return _scene(CH + base + ".glb")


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
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("9ccbe6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1dc")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 28, 0)
	sun.light_energy = 0.85
	sun.light_color = Color("fff4e2")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)

	camera = CameraRig.new()
	add_child(camera)

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	ground.mesh = pm
	ground_mat = StandardMaterial3D.new()
	ground_mat.albedo_color = Color("7fae62")
	ground.material_override = ground_mat
	ground.position.y = -0.05
	add_child(ground)

	var walk_path := MeshInstance3D.new()
	var wp := BoxMesh.new()
	wp.size = Vector3(14, 0.08, 3.4)
	walk_path.mesh = wp
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color("d9cdb4")
	walk_path.material_override = wm
	walk_path.position = Vector3(19, -0.01, 4)
	add_child(walk_path)


func _build_room() -> void:
	# kitchen: small checker tiles (their top surface is at y=0.5)
	for x in range(-11, 12, 2):
		for z in [-9, -7, -5]:
			place("floor_kitchen_small", Vector3(x, -0.5, z))
	# dining room: wooden planks
	var wood := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(24, 0.5, 14)
	wood.mesh = box
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://shaders/wood_floor.gdshader")
	wood.material_override = wmat
	wood.position = Vector3(0, -0.25, 3)
	add_child(wood)
	# walls
	for x in range(-10, 11, 4):
		place("wall", Vector3(x, 0, -10))
	for z in range(-8, 9, 4):
		place("wall_window_open" if z in [0, 8] else "wall", Vector3(-12, 0, z), PI / 2)
		var right := "wall"
		if z == 4:
			right = "wall_doorway"
		elif z in [0, 8]:
			right = "wall_window_open"
		place(right, Vector3(12, 0, z), -PI / 2)
	for p in [Vector3(-12, 0, -10), Vector3(12, 0, -10)]:
		place("pillar_B", p, 0, 0.9)


func _build_kitchen() -> void:
	for x in [-3, -1, 1, 3]:
		place("kitchentable_A", Vector3(x, 0, PASS_Z))
	for x in [-11, -9, -7, -5, 5, 7, 9, 11]:
		place("kitchencounter_straight_A", Vector3(x, 0, PASS_Z), PI)
	place("jar_A_large", Vector3(-9, 1.0, PASS_Z))
	place("jar_B_medium", Vector3(-8.4, 1.0, PASS_Z + 0.3))
	place("papertowel", Vector3(8.6, 1.0, PASS_Z))
	place("mustard", Vector3(4.6, 1.0, PASS_Z + 0.2))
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
	var t := {"center": c, "seats": [], "party": null, "dirty": [], "claimed": false}
	_pop_in(place("table_round_A", c))
	for d in SEAT_DIRS:
		var pos: Vector3 = c + d * 1.75
		var facing := atan2(-d.x, -d.z)
		_pop_in(place("chair_A", pos, facing))
		var aisle := _aisle_for(pos)
		var stand := Vector3(pos.x + (0.9 if d.x == 0.0 else 0.0), 0, pos.z + signf(aisle - pos.z) * 1.0)
		t.seats.append({"pos": pos, "facing": facing, "food_pos": c + d * 0.78 + Vector3(0, 1.0, 0),
			"stand_waiter": stand, "table": t})
	t.clean_stand = t.seats[0].stand_waiter
	tables.append(t)
	for id in ["rugs", "vases"]:
		if id in decor_owned:
			for n in Decor.build_for_table(self, id, t):
				_pop_in(n)
	return true


func _staff_ids(list: Array) -> Array:
	return list.map(func(s): return s.data.get("id", ""))


func hire_chef(model_id := "") -> bool:
	if chefs.size() >= STOVE_SLOTS.size():
		return false
	var entry := factory.entry_by_id(model_id)
	if entry.is_empty():
		entry = factory.pick_entry("chefs", false, _staff_ids(chefs))
	var x: float = STOVE_SLOTS[chefs.size()]
	place("stove_multi", Vector3(x, 0, STOVE_Z))
	var chef := Staff.new()
	add_child(chef)
	chef.stove_x = x
	chef.begin(self, "chef", Vector3(x, 0, STOVE_Z + 1.55), entry)
	chef.steam = _make_steam(Vector3(x - 0.45, 1.35, STOVE_Z + 0.25))
	chefs.append(chef)
	staff_hired[entry.get("id", "")] = true
	return true


func hire_waiter(model_id := "") -> bool:
	if waiters.size() >= WAITER_HOMES.size():
		return false
	var entry := factory.entry_by_id(model_id)
	if entry.is_empty():
		entry = factory.pick_entry("waitstaff", false, _staff_ids(waiters))
	var w := Staff.new()
	add_child(w)
	w.begin(self, "waiter", WAITER_HOMES[waiters.size()], entry)
	staff_hired[entry.get("id", "")] = true
	waiters.append(w)
	return true


func _make_steam(pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 2.2
	p.emitting = false
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0.15, 0.35, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.75))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	var mesh := SphereMesh.new()
	mesh.radius = 0.3
	mesh.height = 0.6
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	add_child(p)
	p.position = pos
	return p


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


## Manhattan-style path along aisles and lanes so nobody walks through tables.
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


## Sidewalk -> garden path -> front door.
func arrival_path(i: int, from_x: float) -> Array:
	var off := 0.45 * (i % 2) - 0.2
	return [Vector3(PATH_X + off, 0, SIDEWALK_Z + off), Vector3(PATH_X + off, 0, 4.6 + off),
		DOOR_OUT + Vector3(1.1 * i, 0, 0.5 if i % 2 else -0.5)]


## Front door -> garden path -> along the sidewalk and away.
func exit_path(c: Node3D) -> Array:
	var away: float = c.from_x if absf(c.from_x) > 1.0 else 36.0
	return [DOOR_OUT, Vector3(PATH_X, 0, 4.4), Vector3(PATH_X, 0, SIDEWALK_Z), Vector3(away, 0, SIDEWALK_Z + randf_range(-0.4, 0.4))]


func _queue_spot(party_i: int, member_i: int) -> Vector3:
	return DOOR_OUT + Vector3(1.4 + party_i * 3.2 + (member_i % 2) * 1.1, 0, -0.55 + (member_i / 2) * 1.1)


# =============================================================== gameplay
func _process(delta: float) -> void:
	day_clock += delta
	if day_clock >= DAY_LENGTH:
		day_clock = 0.0
		_end_day()
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = _spawn_interval()
		if _parties_present() < tables.size() + MAX_QUEUE:
			_spawn_party()
	if demo:
		_autopilot(delta)
	_time += delta
	_update_rush()
	_update_daylight()
	_check_goals()
	_autosave_timer -= delta
	if _autosave_timer <= 0.0:
		_autosave_timer = AUTOSAVE_EVERY
		_save_game()
	var cooking := chefs.any(func(c): return c.is_cooking())
	sizzle.volume_db = move_toward(sizzle.volume_db, -17.0 if cooking else -60.0, delta * 60.0)
	_refresh_hud()
	overlay.queue_redraw()


func _parties_present() -> int:
	var seen := {}
	for c in customers:
		if is_instance_valid(c) and c.state != "leave":
			seen[c.party] = true
	return seen.size()


func _spawn_interval() -> float:
	var base := lerpf(17.0, 6.5, (rating - 1.0) / 4.0) * pow(0.82, marketing_level)
	base *= 6.0 / (4.0 + table_count)
	base /= 1.0 + 0.02 * ambience()
	if "awning" in decor_owned:
		base *= 0.87
	if is_rush():
		base *= 0.7
	base *= event_spawn_mult
	if weather:
		base /= weather.effect("guests")
	var h := hour()
	if h < 8.0 or h > 22.0:
		base *= 1.8  # quiet early mornings and late nights
	return base * randf_range(0.7, 1.3)


func _spawn_party() -> void:
	var r := randf()
	var n := 1 if r < 0.4 else (2 if r < 0.75 else (3 if r < 0.9 else 4))
	spawn_party(n, n <= 2 and randf() < 0.12 and day + served_total > 3)


## Spawns a party of n guests. `forced` can supply specific catalog entries (used by events).
func spawn_party(n: int, vip: bool, forced: Array = []) -> Party:
	var p := Party.new()
	p.vip = vip
	var used: Array = []
	var side := 1.0 if randf() < 0.7 else -1.0   # most guests come along the sidewalk from the right
	for i in n:
		var entry: Dictionary = forced[i] if i < forced.size() else \
			factory.pick_entry("vips" if p.vip else "customers", true, used, guestbook)
		used.append(entry.get("id", ""))
		var c := Customer.new()
		add_child(c)
		c.position = Vector3(side * (34.0 + 1.3 * i) if side > 0 else -30.0 - 1.3 * i, 0, SIDEWALK_Z + randf_range(-0.5, 0.5))
		c.from_x = c.position.x
		c.begin(self, p, i, entry)
		p.members.append(c)
		customers.append(c)
	return p


func _free_table() -> Dictionary:
	var free := tables.filter(func(t): return t.party == null and t.dirty.is_empty())
	return {} if free.is_empty() else free.pick_random()


func party_at_door(p: Party) -> void:
	if p.state != "arriving":
		return
	sfx("bell")
	if p.vip:
		show_toast("VIP arriving: " + " & ".join(p.members.map(func(m): return m.display_name())))
	var t := _free_table()
	if not t.is_empty() and queue.is_empty():
		_seat_party(p, t)
	elif queue.size() < MAX_QUEUE:
		queue.append(p)
		p.state = "queue"
		_reflow_queue()
	else:
		popup_text(p.leader().global_position + Vector3(0, 2.4, 0), "Too busy!", Color("ffb3a8"), 0.7)
		p.state = "leaving"
		today.lost += p.size()
		for m in p.members:
			m.leave(false)


func _seat_party(p: Party, t: Dictionary) -> void:
	p.state = "seated"
	p.table = t
	t.party = p
	for i in p.members.size():
		p.members[i].go_to_seat(t.seats[i])


func _seat_queue() -> void:
	while not queue.is_empty():
		var t := _free_table()
		if t.is_empty():
			return
		_seat_party(queue.pop_front(), t)
		_reflow_queue()


func _reflow_queue() -> void:
	for pi in queue.size():
		var p: Party = queue[pi]
		for mi in p.members.size():
			p.members[mi].join_queue(_queue_spot(pi, mi))


func party_storm_out(p: Party) -> void:
	if p.state == "leaving":
		return
	var where := p.leader().global_position
	var never_seated := p.table.is_empty()
	queue.erase(p)
	_reflow_queue()
	var ate := []
	for m in p.members:
		if m.state == "done":
			ate.append(m)
	_vacate(p, ate)
	p.state = "leaving"
	for m in p.members:
		m.leave(true)
	today.lost += p.size()
	var hit := 0.05 * p.size() * (2.0 if p.vip else 1.0) * (0.5 if never_seated else 1.0)
	rating = clampf(lerpf(rating, 1.0, minf(hit, 0.22)), 1.0, 5.0)
	popup_text(where + Vector3(0, 2.4, 0), "Too slow!", Color("ff5a4f"))
	sfx("angry")
	if p.tag == "critic":
		rating = clampf(rating - 0.4, 1.0, 5.0)
		event_banner("The critic walked out. A scathing review hurts your rating!")


func member_finished(c: Customer) -> void:
	var p := c.party
	if p.state != "seated" or not p.all_done():
		return
	var total := 0
	var tips := 0
	for m in p.members:
		var price: int = int(DISHES[m.dish].price * (VIP_MULT if p.vip else 1.0)
			* (1.3 if m.dish == special_dish else 1.0) * (1.2 if is_rush() else 1.0) * (1.0 + 0.1 * prestige_stars))
		var tip := int(round(price * 0.6 * m.patience * float(m.stats.tip_multiplier) * (1.0 + 0.03 * ambience()) * weather.effect("tips")))
		total += price + tip
		tips += tip
		var review: float = 3.0 + 2.0 * m.patience
		rating = clampf(lerpf(rating, review, 0.1 * (2.0 if p.vip else 1.0)), 1.0, 5.0)
	money += total
	branch_earned += total
	today.revenue += total - tips
	_record_guests(p)
	var avg := 0.0
	for m in p.members:
		avg += m.patience / p.size()
	if avg > 0.75:
		p.leader().react("star")
	if p.tag == "critic":
		if avg > 0.5:
			money += 150
			rating = clampf(rating + 0.3, 1.0, 5.0)
			event_banner("Rave review from the critic! +$150 and a rating boost")
		else:
			rating = clampf(rating - 0.2, 1.0, 5.0)
			event_banner("The critic found it a bit slow. Mixed review.")
	today.tips += tips
	today.served += p.size()
	if p.vip:
		today.vips += 1
		vips_total += 1
	served_total += p.size()
	popup_text(p.leader().global_position + Vector3(0, 2.6, 0), ("VIP +$%d" if p.vip else "+$%d") % total,
		Color("ffd34d"), 1.2 if p.vip else 1.0)
	_bounce_money()
	sfx("coin")
	_vacate(p, p.members)
	p.state = "leaving"
	for m in p.members:
		m.leave(false)


## Free the party's table, leaving dirty plates where guests ate.
func _vacate(p: Party, ate: Array) -> void:
	if p.table.is_empty():
		return
	var t: Dictionary = p.table
	for m in ate:
		var plate := make_model("plate_dirty")
		add_child(plate)
		plate.global_position = m.seat.food_pos
		plate.scale = Vector3.ONE * 0.85
		t.dirty.append(plate)
	t.party = null
	t.claimed = false
	p.table = {}
	_seat_queue()


func customer_gone(c: Customer) -> void:
	customers.erase(c)


func claim_dirty_table() -> Dictionary:
	for t in tables:
		if not t.dirty.is_empty() and not t.claimed and t.party == null:
			t.claimed = true
			return t
	return {}


func clean_table(t: Dictionary) -> void:
	for d in t.dirty:
		d.queue_free()
	t.dirty.clear()
	t.claimed = false
	_seat_queue()


func pick_dish() -> String:
	# the Dish of the Day is twice as likely to be ordered
	var pool: Array = unlocked.duplicate()
	if special_dish in unlocked:
		pool.append(special_dish)
	return pool.pick_random()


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
			it.node.queue_free()  # guest left: bin the plate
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


func ambience() -> int:
	var total := 0
	for id in decor_owned:
		total += int(Decor.item(id).get("ambience", 0))
	return total


## How fast patience drains (lower is better): ambience calms guests down.
func patience_mult() -> float:
	var w: float = weather.effect("patience") if weather else 1.0
	return w / ((1.0 + 0.05 * ambience()) * (1.0 + 0.04 * prestige_stars))


func queue_mult() -> float:
	return patience_mult() * (0.6 if "lounge" in decor_owned else 1.0)


func hour() -> float:
	return OPEN_HOUR + day_clock / DAY_LENGTH * (CLOSE_HOUR - OPEN_HOUR)


## 0 in daylight, 1 at night (early dawn is a little dark too).
func night_amount() -> float:
	var h := hour()
	return clampf(smoothstep(19.3, 21.0, h) + (1.0 - smoothstep(6.5, 8.0, h)) * 0.6, 0.0, 1.0)


func rush_name() -> String:
	var h := hour()
	if h >= 11.5 and h < 13.5:
		return "Lunch rush"
	if h >= 18.0 and h < 20.0:
		return "Dinner rush"
	return ""


func is_rush() -> bool:
	return rush_name() != ""


func _update_rush() -> void:
	var rush := is_rush()
	if rush and not _was_rush:
		show_toast("%s! More guests, and they pay +20%%" % rush_name())
		sfx("bell")
	_was_rush = rush


## A full day: pink sunrise, bright noon with moving shadows, golden hour, dusk and moonlit night.
## The weather then tints it (clouds, fog, lightning). Lamps and lights glow after dark.
func _update_daylight() -> void:
	var h := hour()
	var night := night_amount()
	var golden := maxf(1.0 - absf(h - 7.3) / 1.4, 0.0) + maxf(1.0 - absf(h - 19.2) / 1.8, 0.0)
	golden = clampf(golden, 0.0, 1.0) * (1.0 - night * 0.6)
	# the sun travels from east (morning) to west (evening); at night a moon takes over
	var t := clampf((h - 6.0) / 14.0, 0.0, 1.0)
	var elev := maxf(sin(t * PI) * 62.0, 12.0)
	var yaw := lerpf(105.0, -75.0, t)
	if night > 0.55:
		elev = 48.0
		yaw = 25.0
	sun.rotation_degrees = Vector3(-elev, yaw, 0)
	var day_sky := Color("9ccbe6").lerp(Color("f2b48c"), golden)
	env.background_color = day_sky.lerp(Color("1b2440"), night)
	env.ambient_light_color = Color("fff1dc").lerp(Color("8fa0d0"), night)
	env.ambient_light_energy = lerpf(0.45, 0.2, night)
	sun.light_color = Color("fff4e2").lerp(Color("ffb070"), golden).lerp(Color("9db4ff"), night)
	sun.light_energy = lerpf(lerpf(0.85, 0.65, golden), 0.28, night)
	weather.apply_atmosphere(env, sun)
	var glow := clampf(night * 1.15 + golden * 0.25 + weather.effect("clouds") * 0.2, 0.0, 1.0)
	for g in _glows:
		if g.has("light"):
			g.light.light_energy = g.max * glow
		elif g.get("steady", false):
			g.material.emission_energy_multiplier = g.max * glow
		else:
			g.material.emission_energy_multiplier = g.max * (0.1 + 0.9 * glow) * (0.7 + 0.3 * sin(_time * 2.5 + g.phase))


# ================================================================= goals
func goal_progress(kind: String) -> float:
	match kind:
		"served": return served_total
		"tables": return table_count
		"decor": return decor_owned.size()
		"day_earn": return today.revenue + today.tips
		"vips": return vips_total
		"dishes": return unlocked.size()
		"chefs": return chefs.size()
		"rating": return snappedf(rating, 0.01)
		"staff_level": return (chefs + waiters).map(func(x): return x.level).max() if not (chefs + waiters).is_empty() else 0
		"guestbook": return guestbook.size()
		"branch": return branch
	return 0.0


func _check_goals() -> void:
	if goal_index >= Goals.LIST.size():
		return
	var g: Dictionary = Goals.LIST[goal_index]
	if goal_progress(g.kind) < g.target:
		return
	money += g.reward
	goal_index += 1
	show_toast("Goal complete: %s   +$%d" % [g.text, g.reward])
	sfx("register")
	_bounce_money()
	_save_game()


# ============================================================ day & costs
func rent() -> int:
	return 30 + 12 * table_count


func wages() -> int:
	return 20 * chefs.size() + 15 * waiters.size()


func _end_day() -> void:
	var costs := rent() + wages()
	money -= costs
	var net: int = today.revenue + today.tips - costs
	sfx("register")
	debt_days = debt_days + 1 if money < 0 else 0
	if debt_days >= BANKRUPT_DAYS and not demo:
		_show_bankrupt()
		return
	var old_season := weather.season()
	_show_summary(costs, net)
	day += 1
	weather.begin_day()
	_reset_today()  # the summary has already been built from today's numbers
	_save_game()
	if weather.season() != old_season:
		_pending_banner = "%s has arrived! %s" % [weather.season(), {"Spring": "Blossoms and spring showers.",
			"Summer": "Long sunny days and the odd thunderstorm.", "Autumn": "Falling leaves, rain and misty mornings.",
			"Winter": "Snow is falling. Guests crave hot dishes."}[weather.season()]]


func _show_summary(costs: int, net: int) -> void:
	get_tree().paused = true
	for c in summary.get_children():
		summary.remove_child(c)
		c.free()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	summary.add_child(vb)
	var title := _label("Day %d complete" % day, 30, Color("ffd34d"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(grid)
	var rows := [
		["Guests served", str(today.served)],
		["Guests lost", str(today.lost)],
		["VIP parties", str(today.vips)],
		["Food sales", "$%d" % today.revenue],
		["Tips", "$%d" % today.tips],
		["Rent", "-$%d" % rent()],
		["Staff wages", "-$%d" % wages()],
		["Rating", "%.1f  ->  %.1f" % [today.rating_start, rating]],
		["Weather", weather.icon_text()],
	]
	for r in rows:
		grid.add_child(_label(r[0], 18, Color("f3e6d3")))
		var v := _label(r[1], 18, Color("ff8a7a") if r[1].begins_with("-") else Color("ffffff"))
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(v)
	var fc := weather.season_for_day(day + 1)
	var forecast := _label("Tomorrow: %s, %s (%s)" % [fc, weather.tomorrow.to_lower(), weather.EFFECTS[weather.tomorrow].text], 15, Color("bfe3ff"))
	forecast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(forecast)
	var net_l := _label("Profit today:  %s$%d" % ["-" if net < 0 else "+", absi(net)], 24,
		Color("7be07f") if net >= 0 else Color("ff6a5a"))
	net_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(net_l)
	if money < 0:
		var warn := _label("You're in debt (day %d of %d)! Get back above $0, or the bank closes your bistro." % [debt_days, BANKRUPT_DAYS],
			15, Color("ff9a8a"))
		warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(warn)
	var btn := _button("Open for Day %d" % (day + 1), Vector2(260, 48))
	btn.pressed.connect(_close_summary)
	var center := CenterContainer.new()
	center.add_child(btn)
	vb.add_child(center)
	summary.visible = true
	summary.reset_size()
	summary.offset_left = -summary.size.x * 0.5
	summary.offset_right = summary.size.x * 0.5
	summary.offset_top = -summary.size.y * 0.5
	summary.offset_bottom = summary.size.y * 0.5
	if demo:
		get_tree().create_timer(3.5, true).timeout.connect(_close_summary)


func _show_bankrupt() -> void:
	get_tree().paused = true
	for c in summary.get_children():
		summary.remove_child(c)
		c.free()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	summary.add_child(vb)
	var t := _label("BANKRUPT", 36, Color("ff6a5a"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var body := _label("Three days in debt: the bank has closed this bistro.\nYou keep your stars, Guestbook and goals.", 17, Color("f3e6d3"))
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(body)
	var btn := _button("Start a new bistro", Vector2(280, 50))
	btn.pressed.connect(func(): _restart_branch(0, "A fresh start! Keep an eye on rent and wages."))
	var center := CenterContainer.new()
	center.add_child(btn)
	vb.add_child(center)
	summary.visible = true
	summary.reset_size()
	summary.offset_left = -summary.size.x * 0.5
	summary.offset_right = summary.size.x * 0.5
	summary.offset_top = -summary.size.y * 0.5
	summary.offset_bottom = summary.size.y * 0.5


var _pending_banner := ""


func _close_summary() -> void:
	if not summary.visible:
		return
	summary.visible = false
	get_tree().paused = false
	if _pending_banner != "":
		event_banner(_pending_banner)
		_pending_banner = ""
		return
	show_toast("Day %d - Bistro is open!" % day)


# =========================================================== save & load
func _save_game() -> void:
	if demo:
		return
	var data := {"money": money, "rating": rating, "day": day, "served_total": served_total,
		"unlocked": unlocked, "cook_level": cook_level, "marketing_level": marketing_level,
		"decor": decor_owned, "goal_index": goal_index, "vips_total": vips_total, "special": special_dish,
		"tables": table_count, "chefs": _staff_saves(chefs), "waiters": _staff_saves(waiters),
		"day_clock": day_clock, "today": today, "debt_days": debt_days,
		"weather": weather.weather if weather else "", "tomorrow": weather.tomorrow if weather else ""}
	data.merge(_persistent_data())
	# write to a temp file first so a crash mid-write can't corrupt the save
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(SAVE_PATH))


func _load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return false
	money = int(data.get("money", money))
	rating = float(data.get("rating", rating))
	day = int(data.get("day", 1))
	served_total = int(data.get("served_total", 0))
	unlocked.clear()
	for d in data.get("unlocked", ["burger"]):
		if DISHES.has(d):
			unlocked.append(d)
	cook_level = int(data.get("cook_level", 0))
	marketing_level = int(data.get("marketing_level", 0))
	var owned = data.get("decor", [])
	if owned is Array:
		for id in owned:
			if not Decor.item(id).is_empty() and not id in decor_owned:
				decor_owned.append(id)
	else:
		# saves from before the Decor Shop stored a "Cozy Decor" level: grant that many items
		for i in mini(int(data.get("decor_level", 0)), Decor.ITEMS.size()):
			decor_owned.append(Decor.ITEMS[i].id)
	_load_persistent(data)
	debt_days = int(data.get("debt_days", 0))
	if data.get("fresh_branch", false):
		return false  # a new branch: keep the progression above, build a fresh restaurant
	for i in clampi(int(data.get("tables", 2)), 1, TABLE_SLOTS.size()):
		add_table()
	_load_staff(data.get("chefs", 1), hire_chef, STOVE_SLOTS.size())
	_load_staff(data.get("waiters", 1), hire_waiter, WAITER_HOMES.size())
	day_clock = clampf(float(data.get("day_clock", 0.0)), 0.0, DAY_LENGTH - 1.0)
	_was_rush = is_rush()
	_saved_weather = [str(data.get("weather", "")), str(data.get("tomorrow", ""))]
	if data.get("special", "") in unlocked:
		special_dish = data.special
	else:
		special_dish = unlocked.pick_random()
	for id in decor_owned:
		Decor.build(self, id, _glows)
	today.rating_start = rating
	var saved_today = data.get("today", {})
	if saved_today is Dictionary:
		for k in today:
			if saved_today.has(k):
				today[k] = float(saved_today[k]) if k == "rating_start" else int(saved_today[k])
	return true


func _staff_saves(list: Array) -> Array:
	return list.map(func(s): return {"id": s.data.get("id", ""), "xp": s.xp})


## Staff are saved as {id, xp} (older saves stored plain ids or only a count).
func _load_staff(saved, hire: Callable, limit: int) -> void:
	var items: Array = saved if saved is Array else []
	var count: int = items.size() if saved is Array else int(saved)
	var list: Array = chefs if hire == hire_chef else waiters
	for i in clampi(count, 1, limit):
		var it = items[i] if i < items.size() else ""
		var id: String = it.get("id", "") if it is Dictionary else str(it)
		hire.call(id)
		if it is Dictionary:
			list.back().set_progress(int(it.get("xp", 0)))


## Progression kept across branches and bankruptcies.
func _persistent_data() -> Dictionary:
	return {"goal_index": goal_index, "vips_total": vips_total, "prestige_stars": prestige_stars, "branch": branch,
		"branch_earned": branch_earned, "guestbook": guestbook.keys(), "staff_hired": staff_hired.keys(),
		"served_total": served_total}


func _load_persistent(data: Dictionary) -> void:
	goal_index = int(data.get("goal_index", 0))
	vips_total = int(data.get("vips_total", 0))
	prestige_stars = int(data.get("prestige_stars", 0))
	branch = int(data.get("branch", 1))
	branch_earned = int(data.get("branch_earned", 0))
	served_total = int(data.get("served_total", served_total))
	for id in data.get("guestbook", []):
		guestbook[id] = true
	for id in data.get("staff_hired", []):
		staff_hired[id] = true


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT,
			NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST]:
		_save_game()


func _new_game() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	Engine.set_meta("skip_title", true)
	get_tree().paused = false
	get_tree().reload_current_scene()


# ============================================================== branches
func can_open_branch() -> bool:
	return table_count >= TABLE_SLOTS.size() and day >= 4


func stars_for_branch() -> int:
	return maxi(1, int(branch_earned / 3000))


func open_new_branch() -> void:
	if not can_open_branch():
		return
	var earned := stars_for_branch()
	_restart_branch(earned, "Branch #%d is open! You now hold %d stars." % [branch + 1, prestige_stars + earned])


## Saves only the lasting progression (plus starting cash) and reloads into a fresh restaurant.
func _restart_branch(new_stars: int, message: String) -> void:
	prestige_stars += new_stars
	branch += 1
	branch_earned = 0
	var data := _persistent_data()
	data.merge({"fresh_branch": true, "money": 120 + 100 * prestige_stars, "rating": 3.5, "day": 1})
	if not demo:
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(data, "  "))
			f.close()
	Engine.set_meta("skip_title", true)
	Engine.set_meta("branch_toast", message)
	get_tree().paused = false
	get_tree().reload_current_scene()


# ======================================================== guestbook & staff
func _record_guests(p: Party) -> void:
	var fresh: Array = []
	for m in p.members:
		var id: String = m.data.get("id", "")
		if id != "" and not guestbook.has(id):
			guestbook[id] = true
			fresh.append(m.display_name())
	if fresh.is_empty():
		return
	var bonus := 0
	var before: int = guestbook.size() - fresh.size()
	if int(guestbook.size() / 10) > int(before / 10):
		bonus += 100
	for cat in [["customers", 1000], ["vips", 1500]]:
		var all_found := factory.entries(cat[0]).all(func(e): return guestbook.has(e.id))
		var had_all := factory.entries(cat[0]).all(func(e): return guestbook.has(e.id) and not e.name in fresh)
		if all_found and not had_all:
			bonus += cat[1]
			event_banner("Guestbook page complete: every %s! +$%d" % ["guest" if cat[0] == "customers" else "VIP", cat[1]])
	money += bonus
	show_toast("New in your Guestbook: %s%s" % [", ".join(fresh), ("   +$%d" % bonus) if bonus > 0 else ""])


func train_cost(s: Staff) -> int:
	return TRAIN_COST[mini(s.level, TRAIN_COST.size() - 1)]


func train_staff(s: Staff) -> void:
	if s.level >= Staff.MAX_LEVEL or money < train_cost(s):
		return
	money -= train_cost(s)
	s.add_xp(Staff.LEVEL_XP[s.level] - s.xp)
	sfx("coin")


func staff_leveled(s: Staff) -> void:
	show_toast("%s reached level %d!" % [s.display_name(), s.level])
	sfx("register")
	_save_game()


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
		{"id": "table", "title": "New Table", "desc": "+4 seats, +$12 rent",
			"cost": int(70 * pow(1.6, table_count - 2)), "max": table_count >= TABLE_SLOTS.size()},
		{"id": "chef", "title": "Hire Chef", "desc": "+1 stove, $20/day",
			"cost": int(110 * pow(1.8, chefs.size() - 1)), "max": chefs.size() >= STOVE_SLOTS.size()},
		{"id": "waiter", "title": "Hire Waiter", "desc": "faster, $15/day",
			"cost": int(90 * pow(1.8, waiters.size() - 1)), "max": waiters.size() >= WAITER_HOMES.size()},
		{"id": "cook", "title": "Better Stoves", "desc": "cook 20% faster",
			"cost": int(70 * pow(2.0, cook_level)), "max": cook_level >= 5},
		{"id": "menu", "title": menu_title, "desc": menu_desc, "cost": menu_cost, "max": next_dish == "", "dish": next_dish},
		{"id": "decor", "title": "Decor Shop", "desc": "%d of %d owned" % [decor_owned.size(), Decor.ITEMS.size()],
			"cost": 0, "max": false},
		{"id": "ads", "title": "Marketing", "desc": "more guests",
			"cost": int(90 * pow(2.0, marketing_level)), "max": marketing_level >= 5},
	]


func buy(id: String) -> void:
	if id == "decor":
		_toggle_decor_panel()
		return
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
			"chef":
				hire_chef()
				show_toast("Hired chef: " + chefs.back().display_name())
			"waiter":
				hire_waiter()
				show_toast("Hired server: " + waiters.back().display_name())
			"cook":
				cook_level += 1
			"menu":
				unlocked.append(d.dish)
			"ads":
				marketing_level += 1
		if id != "chef" and id != "waiter":
			show_toast("Bought: " + d.title)
		sfx("coin")
		_save_game()
		_refresh_hud()
		return


func buy_decor(id: String) -> void:
	var it := Decor.item(id)
	if it.is_empty() or id in decor_owned or money < it.cost:
		return
	money -= it.cost
	decor_owned.append(id)
	for n in Decor.build(self, id, _glows):
		_pop_in(n)
	_update_daylight()
	show_toast("Decorated: %s  (+%d ambience)" % [it.name, it.ambience])
	sfx("coin")
	_save_game()
	_refresh_hud()


## Demo mode: buys upgrades on its own so the preview shows the restaurant growing.
func _autopilot(delta: float) -> void:
	_auto_timer -= delta
	if _auto_timer > 0.0:
		return
	_auto_timer = 2.5
	var plan := ["table", "chef", "waiter", "menu", "table", "cook", "chef", "ads", "table", "decor", "menu", "waiter", "table"]
	for id in plan:
		if id == "decor":
			for it in Decor.ITEMS:
				if not it.id in decor_owned and money >= it.cost + rent() + wages():
					buy_decor(it.id)
					return
			continue
		for d in _shop_defs():
			if d.id == id and not d.max and money >= d.cost + rent() + wages():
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


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, min_size := Vector2.ZERO) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _style(Color("3b2a1f"), 12, Color("8a6338")))
	b.add_theme_stylebox_override("hover", _style(Color("4d3626"), 12, Color("e0a84a")))
	b.add_theme_stylebox_override("pressed", _style(Color("2a1d15"), 12, Color("e0a84a")))
	b.add_theme_stylebox_override("disabled", _style(Color(0.17, 0.14, 0.12, 0.85), 12, Color(0.35, 0.3, 0.25)))
	b.add_theme_color_override("font_color", Color("fff3df"))
	b.add_theme_color_override("font_hover_color", Color("ffffff"))
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.55, 0.5))
	b.pressed.connect(sfx.bind("click"))
	return b


## Phones: lay the HUD out at 960x540 instead of 1280x720 so text and buttons are bigger,
## then shrink the wide bars if a narrow screen still can't fit them.
func _setup_mobile_ui() -> void:
	if is_mobile() or (DisplayServer.is_touchscreen_available() and DisplayServer.screen_get_size().y < 900):
		get_window().content_scale_size = Vector2i(960, 540)
	get_viewport().size_changed.connect(_fit_hud)
	_fit_hud.call_deferred()


func _fit_hud() -> void:
	if shop_bar == null:
		return
	var vw: float = get_viewport().get_visible_rect().size.x
	shop_bar.pivot_offset = Vector2(shop_bar.size.x * 0.5, shop_bar.size.y)
	var bar_scale := minf(1.0, (vw - 24.0) / maxf(shop_bar.size.x, 1.0))
	shop_bar.scale = Vector2.ONE * bar_scale
	var left := (top_panel.size.x + 32.0) if top_panel else 300.0
	corner_row.pivot_offset = Vector2(corner_row.size.x, 0)
	corner_row.scale = Vector2.ONE * minf(1.0, (vw - left - 16.0) / maxf(corner_row.size.x, 1.0))


func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)

	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	hud.add_child(overlay)

	var top := PanelContainer.new()
	top_panel = top
	top.add_theme_stylebox_override("panel", _style(Color(0.13, 0.09, 0.07, 0.88), 14, Color("e0a84a")))
	top.position = Vector2(16, 14)
	hud.add_child(top)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	top.add_child(vb)
	vb.add_child(_label("BISTRO TYCOON", 15, Color("e0a84a")))
	money_label = _label("", 34, Color("ffd34d"))
	money_label.pivot_offset = Vector2(0, 20)
	vb.add_child(money_label)
	stars = Control.new()
	stars.custom_minimum_size = Vector2(170, 26)
	stars.draw.connect(_draw_stars)
	vb.add_child(stars)
	info_label = _label("", 15, Color("f3e6d3"))
	vb.add_child(info_label)

	var bar := HBoxContainer.new()
	shop_bar = bar
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.add_theme_constant_override("separation", 8)
	hud.add_child(bar)
	for d in _shop_defs():
		var b := _button("", Vector2(158, 70))
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(buy.bind(d.id))
		bar.add_child(b)
		shop_buttons[d.id] = b
	_refresh_hud()
	bar.reset_size()
	bar.offset_left = -bar.size.x * 0.5
	bar.offset_right = bar.size.x * 0.5
	bar.offset_top = -bar.size.y - 14
	bar.offset_bottom = -14

	var corner := HBoxContainer.new()
	corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.offset_top = 16
	corner.offset_right = -16
	corner.add_theme_constant_override("separation", 8)
	hud.add_child(corner)
	music_button = _button("Music: On", Vector2(0, 44))
	music_button.pressed.connect(_toggle_music)
	corner.add_child(music_button)
	corner_row = corner
	for b in [["Guestbook", func(): ui.toggle_book()], ["Branches", func(): ui.toggle_branch()], ["Settings", func(): ui.toggle_settings()]]:
		var btn := _button(b[0], Vector2(0, 44))
		btn.pressed.connect(b[1])
		corner.add_child(btn)

	_build_goal_widget()
	_build_decor_panel()

	toast = _label("", 22, Color("fff3df"))
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.offset_top = 22
	toast.add_theme_stylebox_override("normal", _style(Color(0.13, 0.09, 0.07, 0.85), 18, Color("e0a84a")))
	toast.modulate.a = 0.0
	hud.add_child(toast)

	summary = PanelContainer.new()
	summary.set_anchors_preset(Control.PRESET_CENTER)
	var sb := _style(Color(0.12, 0.08, 0.06, 0.96), 18, Color("e0a84a"))
	sb.set_content_margin_all(26)
	summary.add_theme_stylebox_override("panel", sb)
	summary.visible = false
	hud.add_child(summary)


func _build_goal_widget() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.13, 0.09, 0.07, 0.88), 14, Color("e0a84a")))
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_top = 66
	panel.offset_right = -16
	panel.custom_minimum_size = Vector2(270, 0)
	hud.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)
	goal_title = _label("", 13, Color("e0a84a"))
	vb.add_child(goal_title)
	goal_text = _label("", 17, Color("fff3df"))
	vb.add_child(goal_text)
	goal_bar = ProgressBar.new()
	goal_bar.show_percentage = false
	goal_bar.custom_minimum_size = Vector2(0, 10)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.45)
	bg.set_corner_radius_all(5)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("7be07f")
	fill.set_corner_radius_all(5)
	goal_bar.add_theme_stylebox_override("background", bg)
	goal_bar.add_theme_stylebox_override("fill", fill)
	vb.add_child(goal_bar)
	goal_reward = _label("", 13, Color("ffd34d"))
	vb.add_child(goal_reward)


func _refresh_goal_widget() -> void:
	if goal_index >= Goals.LIST.size():
		goal_title.text = "GOALS COMPLETE"
		goal_text.text = "You're a bistro legend!"
		goal_bar.value = 100
		goal_reward.text = ""
		return
	var g: Dictionary = Goals.LIST[goal_index]
	var prog := goal_progress(g.kind)
	goal_title.text = "GOAL %d of %d" % [goal_index + 1, Goals.LIST.size()]
	goal_text.text = g.text
	goal_bar.value = clampf(prog / float(g.target), 0.0, 1.0) * 100.0
	var shown := ("%.1f / %.1f" % [prog, g.target]) if g.kind == "rating" else ("%d / %d" % [int(prog), int(g.target)])
	goal_reward.text = "%s      Reward: $%d" % [shown, g.reward]


func _build_decor_panel() -> void:
	decor_panel = PanelContainer.new()
	var sb := _style(Color(0.12, 0.08, 0.06, 0.96), 18, Color("e0a84a"))
	sb.set_content_margin_all(18)
	decor_panel.add_theme_stylebox_override("panel", sb)
	decor_panel.set_anchors_preset(Control.PRESET_CENTER)
	decor_panel.visible = false
	hud.add_child(decor_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	decor_panel.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := _label("DECOR SHOP", 24, Color("ffd34d"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := _button("Close")
	close.pressed.connect(_toggle_decor_panel)
	head.add_child(close)
	vb.add_child(_label("Ambience makes guests more patient, tip more and visit more often.", 14, Color("f3e6d3")))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	for it in Decor.ITEMS:
		var b := _button("", Vector2(290, 58))
		b.add_theme_font_size_override("font_size", 14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(buy_decor.bind(it.id))
		grid.add_child(b)
		decor_buttons[it.id] = b


func _toggle_decor_panel() -> void:
	decor_panel.visible = not decor_panel.visible
	if decor_panel.visible:
		_refresh_decor_panel()
		decor_panel.reset_size()
		decor_panel.offset_left = -decor_panel.size.x * 0.5
		decor_panel.offset_right = decor_panel.size.x * 0.5
		decor_panel.offset_top = -decor_panel.size.y * 0.5 - 30
		decor_panel.offset_bottom = decor_panel.size.y * 0.5 - 30
	_refresh_hud()


func _refresh_decor_panel() -> void:
	for it in Decor.ITEMS:
		var b: Button = decor_buttons[it.id]
		var owned: bool = it.id in decor_owned
		b.text = "  %s   (+%d ambience)\n  %s   -   %s" % [it.name, it.ambience, it.desc, "OWNED" if owned else "$%d" % it.cost]
		b.disabled = owned or money < it.cost


func clock_text() -> String:
	var h := hour()
	return "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0) / 15 * 15]


func _refresh_hud() -> void:
	if money_label == null:
		return
	money_label.text = ("$ %d" % money) if money >= 0 else ("-$ %d" % -money)
	money_label.add_theme_color_override("font_color", Color("ffd34d") if money >= 0 else Color("ff6a5a"))
	var rush := rush_name()
	var summary_open := summary != null and summary.visible
	var shown_day := day - 1 if summary_open else day
	info_label.text = "Day %d   %s%s\n%s\nServed %d   Lost %d   Today +$%d\nSpecial: %s +30%%\nAmbience %d   Costs at close: $%d" % [
		shown_day, "23:00" if summary_open else clock_text(), ("   " + rush.to_upper() + "!") if rush != "" else "",
		weather.icon_text() if weather else "", today.served, today.lost,
		today.revenue + today.tips, DISHES[special_dish].name, ambience(), rent() + wages()]
	if goal_title:
		_refresh_goal_widget()
	if decor_panel and decor_panel.visible:
		_refresh_decor_panel()
	stars.queue_redraw()
	for d in _shop_defs():
		var b: Button = shop_buttons[d.id]
		if d.id == "decor":
			b.text = "%s\n%s\n%s" % [d.title, d.desc, "close" if decor_panel and decor_panel.visible else "browse"]
			b.disabled = false
			continue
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
		if not is_instance_valid(c) or c.state == "leave":
			continue
		var head := camera.unproject_position(c.global_position + Vector3(0, 2.05, 0))
		if c.party.vip and c.index == 0 and c.state != "enter":
			var label: String = "VIP  " + c.display_name()
			var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10
			var tag := Rect2(head.x - tw / 2, head.y - 34, tw, 16)
			overlay.draw_rect(tag, Color("d9b44a"))
			overlay.draw_string(font, Vector2(tag.position.x + 5, tag.position.y + 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("2b2140"))
		if c.state in ["queue", "waiting_food"]:
			var w := 46.0
			var r := Rect2(head.x - w / 2, head.y, w, 7)
			overlay.draw_rect(r.grow(2), Color(0, 0, 0, 0.55))
			var col := Color("5ad16a").lerp(Color("ff5a4f"), 1.0 - c.patience)
			overlay.draw_rect(Rect2(r.position, Vector2(w * clampf(c.patience, 0, 1), 7)), col)
	for p in queue:
		var lp := camera.unproject_position(p.leader().global_position + Vector3(0, 2.05, 0))
		overlay.draw_string(font, lp + Vector2(-23, 22), "waiting", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	for ch in chefs:
		if ch.state == "cooking":
			var p := camera.unproject_position(Vector3(ch.stove_x, 2.4, STOVE_Z))
			var w := 56.0
			var r := Rect2(p.x - w / 2, p.y, w, 8)
			overlay.draw_rect(r.grow(2), Color(0, 0, 0, 0.55))
			overlay.draw_rect(Rect2(r.position, Vector2(w * (1.0 - ch.cook_left / ch.cook_total), 8)), Color("ffb03a"))
			overlay.draw_string(font, p + Vector2(-w / 2, -6), DISHES[ch.order.dish].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


var _toast_tween: Tween


func show_toast(text: String, hold := 2.2) -> void:
	if toast == null:
		return
	toast.text = "  " + text + "  "
	toast.reset_size()
	toast.offset_left = -toast.size.x * 0.5
	toast.offset_right = toast.size.x * 0.5
	if _toast_tween:
		_toast_tween.kill()
	var tw := create_tween()
	_toast_tween = tw
	tw.tween_property(toast, "modulate:a", 1.0, 0.25)
	tw.tween_interval(hold)
	tw.tween_property(toast, "modulate:a", 0.0, 0.5)


func event_banner(text: String) -> void:
	show_toast(text, 4.0)
	sfx("bell")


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


# ================================================================= audio
func _build_audio() -> void:
	# Original lo-fi loop and sound effects synthesized by tools/make_audio.py
	var track: AudioStreamOggVorbis = load("res://audio/chill_bistro.ogg")
	track.loop = true
	music = AudioStreamPlayer.new()
	music.stream = track
	music.volume_db = -9.0
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	music.bus = "Music"
	add_child(music)
	music.play()
	var loop: AudioStreamOggVorbis = load("res://audio/sizzle.ogg")
	loop.loop = true
	sizzle = AudioStreamPlayer.new()
	sizzle.stream = loop
	sizzle.volume_db = -60.0
	sizzle.bus = "SFX"
	add_child(sizzle)
	sizzle.play()
	var levels := {"coin": -13.0, "click": -12.0, "bell": -12.0, "plate": -15.0, "angry": -10.0, "register": -9.0}
	for n in levels:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://audio/%s.ogg" % n)
		p.volume_db = levels[n]
		p.max_polyphony = 4
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		p.bus = "SFX"
		add_child(p)
		_sfx[n] = p


func sfx(sound: String) -> void:
	if not _sfx.has(sound):
		return
	var p: AudioStreamPlayer = _sfx[sound]
	p.pitch_scale = randf_range(0.95, 1.06)
	p.play()


func _toggle_music() -> void:
	music.stream_paused = not music.stream_paused
	music_button.text = "Music: Off" if music.stream_paused else "Music: On"


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_M:
		_toggle_music()


# ================================================================= input
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if camera.drag_distance > 14.0:  # the finger was panning or pinching, not tapping
			camera.drag_distance = 0.0
			return
		# click (or tap) a character to see their card
		var best: Node3D = null
		var best_d := 42.0 * _touch_scale()
		for a in all_actors():
			if not is_instance_valid(a) or (a is Customer and a.state == "leave"):
				continue
			for h in [1.0, 1.7]:
				var d := camera.unproject_position(a.global_position + Vector3(0, h, 0)).distance_to(event.position)
				if d < best_d:
					best_d = d
					best = a
		if best:
			ui.open_card(best)
			return
		# click a table with dirty plates to bus it yourself
		for t in tables:
			if t.dirty.is_empty() or t.claimed:
				continue
			if camera.unproject_position(t.center + Vector3(0, 1, 0)).distance_to(event.position) < 60.0 * _touch_scale():
				popup_text(t.center + Vector3(0, 1.5, 0), "Clean!", Color("9be7ff"), 0.7)
				sfx("plate")
				clean_table(t)
				return
