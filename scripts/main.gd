extends Node3D
## Bistro Tycoon: one restaurant you grow and decorate freely. Builds the restaurant (sized by
## its expansions), keeps the placed furniture, runs guests, staff, the economy, days,
## restaurant level, achievements and saving, and the HUD.
## Art: KayKit packs (CC0, Kay Lousberg) + the supplied style asset pack (assets/styles).
## Audio is synthesized by tools/make_audio.py.

const RB := "res://addons/kaykit_restaurant_bits/gltf/"
const CH := "res://addons/kaykit_character_pack_adventures/Characters/gltf/"
const SAVE_PATH := "user://bistro_save.json"
const SAVE_VERSION := 3

# ------------------------------------------------------------------ layout
const STOVE_SLOTS := [-2.0, 2.0, -6.0, 6.0, -10.0, -14.0, -18.0, -22.0]
const STOVE_Z := -8.7
const PASS_Z := -4.5
const ENTRY := Vector3(10.6, 0, 4)
const DOOR_OUT := Vector3(13.6, 0, 4)
const SPAWN := Vector3(34, 0, 12.3)
const SIDEWALK_Z := 12.3
const PATH_X := 24.5
const WAITER_SPOTS := [Vector3(-1.2, 0, -2.9), Vector3(1.2, 0, -2.9), Vector3(-5.5, 0, -2.9), Vector3(5.5, 0, -2.9),
	Vector3(-9.5, 0, -2.9), Vector3(9.0, 0, -2.9), Vector3(-13.5, 0, -2.9), Vector3(-17.5, 0, -2.9),
	Vector3(-21.5, 0, -2.9), Vector3(-25.5, 0, -2.9)]
const MAX_QUEUE := 3
const BASE_MIN_X := -12.0
const TERRACE_MIN_X := -38.0
const DINING_Z := Vector2(-2.0, 9.9)        # placeable band (the strip by the pass is kept clear for servers)
## Always kept clear: the door, the host stand and jukebox spots, and the terrace door.
const RESERVED := [Rect2(9.2, 2.3, 3.0, 3.4), Rect2(10.1, 5.6, 1.9, 1.4), Rect2(10.3, 8.2, 1.7, 1.6)]

const BASE_DISHES := {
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
const TRAIN_COST := [0, 100, 200, 350, 550, 1500, 2500, 4000]   # (levels 6-8 need the Staff Academy)
const BANKRUPT_DAYS := 3
const SELL_REFUND := 0.75

# ------------------------------------------------------------------- state
var DISHES := {}                 # base dishes + themed dishes (from Catalog)
var money := 150
var rating := 3.5
var food_review := 4.0     # running average of the guests' food scores (from dish stars)
var day := 1
var day_clock := 0.0
var served_total := 0
var unlocked: Array[String] = ["burger"]
var cook_level := 0
var marketing_level := 0
var goal_index := 0
var vips_total := 0
var special_dish := "burger"
var guestbook := {}
var staff_hired := {}
var debt_days := 0
# the restaurant you build
var restaurant_name := "Bistro Tycoon"


## The restaurant's name on screen: the default name follows the language, a chosen one stays.
func shown_name() -> String:
	return tr("Bistro Tycoon") if restaurant_name == "Bistro Tycoon" else restaurant_name
var min_x := BASE_MIN_X
var expansions: Array = []
var placed: Array = []           # {uid, id, pos, rot, yaw, node, glows, table, extras}
var _uid := 0
var wall_style := "bistro"
var floor_style := "bistro"
var owned_surfaces := {"walls": ["bistro"], "floors": ["bistro"]}
var upgrades: Array = []
var items_seen := {}
var level := 1
var xp := 0
var achievements := {}
var stats := {"placed": 0, "tables_placed": 0, "night_guests": 0, "storm_guests": 0, "fast_parties": 0, "critic_raves": 0, "best_day": 0}
var today_dishes := {}     # dish -> [plates served today, total stars] (for the day's highlights)
var service_ema := 0.556     # a new restaurant starts with a neutral 3.5-star service review
# runtime
var nav := NavGrid.new()
var tables: Array = []
var chefs: Array = []
var waiters: Array = []
var customers: Array = []
var orders: Array = []
var stock := {}                       # pantry portions per ingredient group (see Kitchen.GROUPS)
var market := {}                      # today's price per portion, per group
var kitchen_dirt := 0.0               # 0 = spotless .. 1 = filthy (slows chefs, costs a star)
var bussers: Array = []
var runners: Array = []         # food runners (Upgrades > Kitchen staff): pass to tables only
var cashiers: Array = []        # the cashier at the register by the door (Staff panel)
var cleaners_hired := 0         # cleaners hired in the Staff panel (on top of the Busser upgrades)
var _saved_cashiers := 0
var _cashier_desk: Node3D
var _sfx_ms := {}
var _pass_wait := {}                  # plate node -> time it has waited on the pass
var groceries_today := 0              # paid for rush restocks today (shown in the summary)
var _stock_warned_ms := -100000
var _last_groceries := 0
var pass_items: Array = []
## The pass grows with the restaurant: 6 plate spots, 4 more with each wing (see _pass_layout).
var pass_x: Array = [-2.5, -1.5, -0.5, 0.5, 1.5, 2.5]
var pass_shelf_from := 6         # plate spots from this index on are up on the Plate Shelf
const SHELF_X := [-2.5, -1.5, -0.5, 0.5, 1.5, 2.5]
const SHELF_Y := 1.62
var pass_used: Array = [false, false, false, false, false, false]
var queue: Array = []
var today := {}
var spawn_timer := 2.0
var demo := false
var factory: BistroCharacterFactory
var dining: Dining
var zones: Zones
var extras: Extras
var floors_button: Button
var restaurants_button: Button
var _pending_booking_note := ""
var _extra_lines: Array = []       # end-of-day income from the food truck / second restaurant
var event_spawn_mult := 1.0
var challenges: Challenges       # weekly challenges
var _weekly_data = {}
var beach_biz: BeachBiz          # the Seaside Cafe's beach upgrades (cart, bar, surf hut, sunset)
var event_tip_mult := 1.0        # festivals: guests tip more
var power_out := false
var _power_dim := 0.0   # 0 = lights normal, 1 = fully dimmed by a power cut (eased in and out)
var events: EventDirector
var ui: UIPanels
var panels: GamePanels
var build: BuildMode
var neighborhood: Neighborhood
var weather: WeatherSystem
var ground_mat: StandardMaterial3D
var env: Environment
var sun: DirectionalLight3D
var camera: CameraRig
var room_root: Node3D
var wall_mat: ShaderMaterial
var floor_mat: ShaderMaterial
## Each area can have its own wall and floor finish (Build > Walls & Floors). "main" is the
## dining room (wall_style / floor_style); the others follow it until given their own.
const STYLE_AREAS := {"main": "Dining Room", "east_wing": "East Wing", "kitchen_wing": "Kitchen Wing", "bakery": "Bakery Room",
	"private_rooms": "Private Dining", "basement": "Wine Bar", "rooftop": "Rooftop Dining", "sidewalk_cafe": "Sidewalk Cafe"}
const FLOOR_ONLY_AREAS := ["sidewalk_cafe"]
var area_styles := {}          # area -> {"walls": style, "floors": style}
var _area_mats := {}           # area -> [wall material, floor material]
var style_area := "main"       # the area being built right now (style_wall / style_floor use its finish)
var upgrade_nodes := {}
var _awning_style := ""
var _glows: Array = []
var _room_glows: Array = []
var _time := 0.0
var _was_rush := false
var _auto_timer := 3.0
var _autosave_timer := AUTOSAVE_EVERY
var _ach_timer := 1.0
var _scenes := {}
var _saved_weather := ["", ""]
var _pending_banner := ""
var _wall_tex := {}
var _floor_tex := {}
# HUD
var hud: CanvasLayer
var overlay: Control
var money_label: Label
var title_label: Label
var info_label: Label
var kitchen_hud: Control
var _towelrail: Node3D
var stars: Control
var level_bar: ProgressBar
var toast: Label
var summary: PanelContainer
var shop_buttons := {}
var corner_row: HBoxContainer
var goal_panel: Control
var shop_bar: Control
var top_panel: PanelContainer
var goal_title: Label
var goal_text: Label
var goal_bar: ProgressBar
var goal_reward: Label
var music: MusicDirector
var visuals: Visuals
var perf: PerfTuner
var music_button: Button
var details_button: Button
var details_box: VBoxContainer
var level_label: Label
var clock_label: Label
var rush_label: Label
var speed_row: HBoxContainer
var sizzle: AudioStreamPlayer
var bubble: AudioStreamPlayer
var _sfx := {}
var _toast_tween: Tween


func _init() -> void:
	DISHES = BASE_DISHES.duplicate(true)
	for id in Catalog.THEMED_DISHES:
		DISHES[id] = Catalog.THEMED_DISHES[id].duplicate()
	for id in Catalog.SEASIDE_DISHES:
		DISHES[id] = Catalog.SEASIDE_DISHES[id].duplicate()
		DISHES[id]["seaside"] = true


func _ready() -> void:
	randomize()
	var args := OS.get_cmdline_user_args()
	demo = "--demo" in args
	_reset_today()
	factory = BistroCharacterFactory.new()
	add_child(factory)
	dining = Dining.new()
	add_child(dining)
	dining.setup(self)
	zones = Zones.new()
	add_child(zones)
	zones.setup(self)
	extras = Extras.new()
	add_child(extras)
	extras.setup(self)
	beach_biz = BeachBiz.new()
	add_child(beach_biz)
	beach_biz.setup(self)
	challenges = Challenges.new()
	add_child(challenges)
	challenges.setup(self)
	_build_environment()
	visuals = Visuals.new()
	add_child(visuals)
	visuals.setup(self)
	perf = PerfTuner.new()
	add_child(perf)
	perf.setup(self)
	if not demo and not "--new" in args:
		slot = _read_slot()
	elif "--seaside" in args:
		slot = 1     # (tests: a fresh Seaside Cafe)
	neighborhood = Neighborhood.new()
	add_child(neighborhood)
	neighborhood.build(self)
	fill_pantry()
	roll_market()
	var loaded := false
	if not demo and not "--new" in args:
		loaded = _load_game()
	if not loaded and slot == 1:
		if _branch_name() != "":
			restaurant_name = _branch_name()
		unlocked.assign(["fish_chips"])    # the Seaside Cafe opens with its own dish
		_carry_over_progress()
	challenges.load_from(_weekly_data if loaded else {})
	var gift := 0 if demo or "--new" in args else _take_sent_money()
	_rebuild_room()
	if not loaded:
		_start_layout()
	for p in placed:
		_spawn_record(p, false)
	_refresh_layout()
	_update_floors_button()
	if not loaded:
		hire_chef(str(_carried_chef.get("id", "")))
		if not _carried_chef.is_empty() and not chefs.is_empty():
			chefs[0].set_progress(int(_carried_chef.get("xp", 0)))
			for pk in _carried_chef.get("perks", []):
				if pk in Staff.PERKS and not pk in chefs[0].perks:
					chefs[0].perks.append(pk)
		hire_waiter()
	if demo:
		money = 400
		spawn_timer = 0.5
	_build_hud()
	add_child(TouchScroll.new())
	ui = UIPanels.new()
	add_child(ui)
	ui.setup(self)
	panels = GamePanels.new()
	add_child(panels)
	panels.setup(self)
	kitchen_panels = KitchenPanels.new()
	add_child(kitchen_panels)
	kitchen_panels.setup(self)
	build = BuildMode.new()
	add_child(build)
	build.setup(self)
	_setup_mobile_ui()
	_build_audio()
	weather = WeatherSystem.new()
	add_child(weather)
	weather.setup(self)
	perf.set_mode(ui.quality_mode)
	weather.begin_day(_saved_weather[0], _saved_weather[1])
	if not loaded:
		special_dish = _pick_special()
		buzz = 0.0
	for u in upgrades:
		_build_upgrade(u)
	_hire_role_staff()
	zones.build_all()
	extras.build_all()
	dining.new_day()
	extras.new_day()
	_pending_booking_note = ""   # (the Reserved cards show them)
	events = EventDirector.new()
	events.game = self
	add_child(events)
	_refresh_hud()
	var skip_title: bool = demo or "--new" in args or Engine.has_meta("skip_title")
	if Engine.has_meta("skip_title"):
		Engine.remove_meta("skip_title")
	if Engine.has_meta("travelling"):
		Engine.remove_meta("travelling")   # (the travel screen covers the switch and fades itself)
		visuals.fade_in(0.01)
	else:
		visuals.fade_in(1.4 if not skip_title else 0.8)
	if not skip_title:
		ui.show_title(loaded)
	show_toast((tr("Welcome back to %s! Day %d, %s") % [shown_name(), day, clock_text()]) if loaded else tr("Day 1 - %s is open!") % shown_name())
	if _carry_note != "":
		event_banner(_carry_note)
		_save_game()
	if gift > 0:
		_save_game()   # (so the money is kept even if the game closes straight away)
		show_toast(tr("$%d arrived from %s.") % [gift, other_restaurant_name()], 4.0)
	if _restored_backup:
		show_toast(tr("Your save was damaged, so the game loaded the backup from just before."), 4.0)


## Rebuilds every panel, button and label (after a language change) without touching the game:
## guests, staff, the clock, the camera and the speed all carry on.
func rebuild_ui() -> void:
	if build and build.active:
		build.close()
	var speed: int = ui.speed_index
	var was_paused := get_tree().paused
	var at_title: bool = ui.title_layer != null
	if at_title:
		ui.title_layer.free()
	for n in [build, kitchen_panels, panels, ui, hud]:
		if is_instance_valid(n):
			n.free()
	_build_hud()
	ui = UIPanels.new()
	add_child(ui)
	ui.setup(self)
	panels = GamePanels.new()
	add_child(panels)
	panels.setup(self)
	kitchen_panels = KitchenPanels.new()
	add_child(kitchen_panels)
	kitchen_panels.setup(self)
	build = BuildMode.new()
	add_child(build)
	build.setup(self)
	_setup_mobile_ui()
	_update_music_button()
	ui.set_speed(speed)
	get_tree().paused = was_paused
	_refresh_hud()
	if at_title:
		ui.show_title(FileAccess.file_exists(save_path()))
	ui.toggle_settings()   # back where the player was: the settings panel, now in the new language


## A brand-new restaurant: two bistro tables.
func _start_layout() -> void:
	for p in [Vector3(-1.0, 0, 1.5), Vector3(5.5, 0, 1.5)]:
		_add_record("bistro_round_table", p, 0)


func _touch_scale() -> float:
	return 1.6 if DisplayServer.is_touchscreen_available() or OS.has_environment("BISTRO_TOUCH") else 1.0


var quality := 2
var anim_hz := 0   # >0: characters' animations update this many times a second (low-end phones)


## 0 = low (older phones), 1 = medium, 2 = high. Trades looks for heat and battery.
## PerfTuner picks the level (Auto) and fine-tunes the 3D resolution afterwards.
func set_quality(q: int) -> void:
	quality = clampi(q, 0, 2)
	var vp := get_viewport()
	# 30 fps is plenty for a tycoon game and halves the work a phone does every second
	Engine.max_fps = target_fps()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = [0.6, 0.8, 1.0][quality] if perf == null else perf.final_scale([0.6, 0.8, 1.0][quality])
	anim_hz = 15 if quality == 0 else 0
	vp.msaa_3d = Viewport.MSAA_4X if quality == 2 else Viewport.MSAA_DISABLED   # High: smooth edges
	sun.shadow_enabled = quality > 0
	if visuals:
		visuals.set_quality(quality)
	for g in _glows:
		if g.has("light") and g.get("decor", false):
			g.light.shadow_enabled = false
			g.light.visible = quality > 0   # low: lamps still glow, but don't light the room
	if weather:
		weather.rain.amount = [200, 600, 1400][quality]
		weather.snow.amount = [160, 420, 900][quality]


func target_fps() -> int:
	if fps_choice == 1:
		return 30
	if fps_choice == 2:
		return 60
	var phone := is_mobile() or DisplayServer.is_touchscreen_available()
	return ([30, 30, 60] if phone else [30, 60, 0])[quality]


## Settings > Frame rate: 0 Auto (30 on phones), 1 = 30, 2 = 60.
var fps_choice := 0


func set_fps_choice(i: int) -> void:
	fps_choice = clampi(i, 0, 2)
	Engine.max_fps = target_fps()


func set_low_graphics(on: bool) -> void:
	set_quality(0 if on else 2)


func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func demo_title_hold() -> bool:
	return ui != null and ui.title_layer != null


var _actors: Array = []
var _actors_frame := -1


## Everyone walking around (rebuilt at most once per frame; actors ask for it constantly).
func all_actors() -> Array:
	var fr := Engine.get_process_frames()
	if fr != _actors_frame:
		_actors_frame = fr
		_actors = customers + chefs + waiters + bussers + runners + cashiers + helpers
	return _actors


func _reset_today() -> void:
	today = {"revenue": 0, "tips": 0, "served": 0, "lost": 0, "vips": 0, "rating_start": rating}
	today_dishes = {}
	for w in waiters:
		w.tips_today = 0
	for c in chefs:
		c.day_stats = {"cooked": 0, "stars": 0, "fires": 0, "burnt": 0}
	special_dish = _pick_special()
	if dining and weather:
		dining.new_day()
		extras.new_day()
		extras.check_season()
		beach_biz.new_day()


func _pick_special() -> String:
	if weather == null:
		return unlocked.pick_random()
	var likes: Array = {"Winter": ["stew", "ham", "dinner", "ramen", "tea", "clam_chowder"], "Autumn": ["stew", "dinner", "ham", "pasta", "grilled_squid"],
		"Spring": ["veggie", "mash", "burger", "croissant", "sushi", "fish_chips", "lobster_roll"],
		"Summer": ["veggie", "burger", "pizza", "crepe", "coconut_smoothie", "mango_sorbet", "prawn_skewers"]}[weather.season()]
	var pool: Array = unlocked.filter(func(d): return d in likes)
	return (pool if not pool.is_empty() and randf() < 0.75 else unlocked).pick_random()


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


## The model of a dish (KayKit food for the classics, the asset pack for themed dishes).
func dish_model(dish: String) -> Node3D:
	if DISHES[dish].has("icon"):
		return Art.dish_sprite(DISHES[dish].icon)
	var m: String = DISHES[dish].model
	return Art.food(m) if m.begins_with("food_") and not has_model(m) else make_model(m)


func make_plate(dish: String) -> Node3D:
	if DISHES[dish].has("icon"):
		return Art.dish_sprite(DISHES[dish].icon)   # the picture already shows its bowl or plate
	var plate := make_model("plate")
	var food := dish_model(dish)
	food.scale *= 0.8
	food.position.y = 0.06
	plate.add_child(food)
	plate.scale = Vector3.ONE * 0.85
	return plate


func _pop_in(n: Node3D) -> void:
	var s := n.scale
	n.scale = s * 0.01
	Visuals.ui_tween(n).tween_property(n, "scale", s, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	camera = CameraRig.new()
	add_child(camera)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(320, 200)    # room for every expansion around the restaurant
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
	# shared style materials for walls and the dining floor
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = load("res://shaders/wall_style.gdshader")
	floor_mat = ShaderMaterial.new()
	floor_mat.shader = load("res://shaders/wood_floor.gdshader")
	for s in ["japanese", "oldstyle", "italian", "french", "sarawak"]:
		_wall_tex[s] = load("res://assets/styles/textures/tex_wall_%s.png" % s)
		_floor_tex[s] = load("res://assets/styles/textures/tex_floor_%s.png" % s)


func terrace_owned() -> bool:
	return "terrace" in expansions


func _room_place(model_name: String, pos: Vector3, rot_y := 0.0, s := 1.0) -> Node3D:
	var n := make_model(model_name)
	room_root.add_child(n)
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * s
	return n


func _room_wall(model_name: String, pos: Vector3, rot_y: float) -> void:
	_style_wall_meshes(_room_place(model_name, pos, rot_y))


func _style_wall_meshes(n: Node3D) -> void:
	var mat := area_mat(style_area, "walls")
	var base_mat: BaseMaterial3D
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		base_mat = mi.get_active_material(0) as BaseMaterial3D
		if base_mat and base_mat.albedo_texture:
			mat.set_shader_parameter("albedo_tex", base_mat.albedo_texture)
		mi.material_override = mat


## The finish of an area's walls or floors (kind "walls" / "floors").
func area_style(area: String, kind: String) -> String:
	if area == "main" or not area_styles.get(area, {}).has(kind):
		return wall_style if kind == "walls" else floor_style
	return area_styles[area][kind]


func area_mat(area: String, kind: String) -> ShaderMaterial:
	if area == "main":
		return wall_mat if kind == "walls" else floor_mat
	if not _area_mats.has(area):
		var w := ShaderMaterial.new()
		w.shader = wall_mat.shader
		var f := ShaderMaterial.new()
		f.shader = floor_mat.shader
		_area_mats[area] = [w, f]
		_style_mats(w, f, area_style(area, "walls"), area_style(area, "floors"))
	return _area_mats[area][0 if kind == "walls" else 1]


## Which area a point is in, for styling (the camera's focus picks the area in Build).
func style_area_at(p: Vector3) -> String:
	var z: String = zones.zone_of(p)
	if z != "main":
		return z if STYLE_AREAS.has(z) else "main"
	var v := Vector2(p.x, p.z)
	if "east_wing" in expansions and Zones.EAST_WING.grow(1.0).has_point(v):
		return "east_wing"
	if "sidewalk_cafe" in expansions and Zones.CAFE.grow(0.5).has_point(v):
		return "sidewalk_cafe"
	if "kitchen_wing" in expansions and Extras.WING.grow(0.5).has_point(v):
		return "kitchen_wing"
	if "bakery" in expansions and extras.bakery_rect().grow(0.5).has_point(v):
		return "bakery"
	return "main"


## Build > Walls & Floors: shows the area being styled.
func focus_style_area(area: String) -> void:
	if area in Zones.FLOORS:
		zones.show_floor(area)
		return
	if zones.current != "main":
		zones.show_floor("main")
	var rects := {"east_wing": Zones.EAST_WING, "sidewalk_cafe": Zones.CAFE, "kitchen_wing": Extras.WING, "bakery": extras.bakery_rect()}
	if rects.has(area):
		var r: Rect2 = rects[area]
		camera._target_focus = Vector3(r.get_center().x, 0, r.get_center().y)
	else:
		camera._target_focus = camera.home_focus


## Areas you own that can be styled.
func style_areas() -> Array:
	return STYLE_AREAS.keys().filter(func(a): return a == "main" or a in expansions)


## A straight wall from a to b made of the dining room's wall pieces, so it follows the
## Build > Walls style. Pieces are stretched a little to fit; h scales the height and
## models[i] swaps piece i for another (a doorway, a hatch, a window).
func style_wall(parent: Node3D, a: Vector3, b: Vector3, h := 1.0, models: Array = []) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.3:
		return
	var n := maxi(1, roundi(length / 4.0))
	var rot := atan2(-d.z, d.x)
	for i in n:
		var w := make_model(models[i] if i < models.size() and models[i] != "" else "wall")
		parent.add_child(w)
		w.position = a + d * ((i + 0.5) / n)
		w.rotation.y = rot
		w.scale = Vector3(length / (n * 4.0), h, 1.0)
		_style_wall_meshes(w)


## A floor for an area: the dining floor style (Build > Floors), or kitchen tiles.
func style_floor(parent: Node3D, r: Rect2, kitchen := false) -> void:
	if kitchen and not area_styles.get(style_area, {}).has("floors"):   # kitchen tiles until given a floor
		var nx := maxi(1, roundi(r.size.x / 2.0))
		var nz := maxi(1, roundi(r.size.y / 2.0))
		for i in nx:
			for k in nz:
				var t := make_model("floor_kitchen_small")
				parent.add_child(t)
				t.scale = Vector3(r.size.x / (nx * 2.0), 1.0, r.size.y / (nz * 2.0))
				t.position = Vector3(r.position.x + (i + 0.5) * r.size.x / nx, -0.5, r.position.y + (k + 0.5) * r.size.y / nz)
		return
	var f := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(r.size.x, 0.3, r.size.y)
	f.mesh = box
	f.material_override = area_mat(style_area, "floors")
	f.position = Vector3(r.get_center().x, -0.15, r.get_center().y)
	parent.add_child(f)


## (Re)builds walls, floors, the pass counter and the kitchen for the current size.
func _rebuild_room() -> void:
	if room_root:
		for g in _room_glows:
			_glows.erase(g)
		_room_glows.clear()
		room_root.queue_free()
	room_root = Node3D.new()
	add_child(room_root)
	style_area = "main"
	var width := 12.0 - min_x
	# kitchen tiles and dining floor
	var x := min_x + 1.0
	while x < 12.0:
		for z in [-9, -7, -5]:
			_room_place("floor_kitchen_small", Vector3(x, -0.5, z))
		x += 2.0
	var floor := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, 0.5, 14)
	floor.mesh = box
	floor.material_override = floor_mat
	floor.position = Vector3((min_x + 12.0) * 0.5, -0.25, 3)
	room_root.add_child(floor)
	# walls: back, west (with a door to the terrace if owned) and east (with the front door)
	x = min_x + 2.0
	while x < 12.0:
		_room_wall(extras.back_wall_piece(x) if extras else "wall", Vector3(x, 0, -10), 0.0)
		x += 4.0
	for z in range(-8, 9, 4):
		var west := "wall_window_open" if z in [0, 8] else "wall"
		if z == 4 and terrace_owned():
			west = "wall_doorway"
		_room_wall(west, Vector3(min_x, 0, z), PI / 2)
		var east := "wall"
		if z == 4:
			east = "wall_doorway"
		elif z in [0, 8]:
			east = "wall_window_open"
		_room_wall(east, Vector3(12, 0, z), -PI / 2)
	for p in [Vector3(min_x, 0, -10), Vector3(12, 0, -10)]:
		_style_wall_meshes(_room_place("pillar_B", p, 0, 0.9))
	# the pass (longer with each wing) and kitchen counters
	var pass_tables := _pass_layout()
	for px in pass_tables:
		_room_place("kitchentable_A", Vector3(px, 0, PASS_Z))
	var pass_left: float = pass_tables.min() - 1.0
	x = min_x + 1.0
	while x < pass_left:
		_room_place("kitchencounter_straight_A", Vector3(x, 0, PASS_Z), PI)
		x += 2.0
	for cx in [5, 7, 9, 11]:
		_room_place("kitchencounter_straight_A", Vector3(cx, 0, PASS_Z), PI)
	if pass_left - 2.0 > min_x + 1.0:
		_room_place("jar_A_large", Vector3(pass_left - 2.0, 1.0, PASS_Z))
	_room_place("papertowel", Vector3(6.0 if "kitchen_wing" in expansions else 8.6, 1.0, PASS_Z))
	_room_place("mustard", Vector3(4.6, 1.0, PASS_Z + 0.2))
	# the fridge and sink step aside when the Bakery / Kitchen Wing doorways open behind them
	var bakery_door := extras != null and extras.has_exp("bakery")
	var wing_door := extras != null and extras.has_exp("kitchen_wing")
	if bakery_door:
		_room_place("fridge_A_decorated", Vector3(min_x + 0.75, 0, -8.7), PI / 2)
	else:
		_room_place("fridge_A_decorated", Vector3(min_x + 1.7, 0, -9.0))
	_towelrail = _room_place("towelrail", Vector3(min_x + 4.0, 0, -9.6))
	_towelrail.visible = not "stone_oven" in upgrades
	if wing_door:
		# the sink goes into the Kitchen Wing; only a counter stays, flat against the east wall
		_room_place("kitchencounter_straight_A_decorated", Vector3(11.25, 0, -8.6), -PI / 2)
	else:
		_room_place("kitchencounter_sink", Vector3(9.6, 0, -9.0))
		_room_place("kitchencounter_straight_A_decorated", Vector3(11, 0, -7.5), -PI / 2)
	_pantry_props.clear()
	_update_pantry.call_deferred()
	# warm ceiling lights spread over the dining room
	x = min_x + 5.5
	while x < 12.0:
		for z in [0.5, 7.0]:
			var l := OmniLight3D.new()
			l.light_color = Color("ffd9a8")
			l.omni_range = 10.0
			l.light_energy = 0.0
			room_root.add_child(l)
			l.position = Vector3(x, 4.6, z)
			var g := {"light": l, "max": 1.0}
			_glows.append(g)
			_room_glows.append(g)
		x += 11.0
	if terrace_owned():
		_build_terrace()
	for h in helpers:   # the porter washes up wherever the sink is
		if is_instance_valid(h) and h.helper_kind == "kitchen_porter":
			h.home = porter_spot()
			h.position = h.home
	if extras and extras.has_exp("bakery") and extras._nodes.has("bakery"):
		extras.build("bakery")   # it follows the west end of the kitchen as the room grows
	_apply_styles()
	if neighborhood:
		neighborhood.set_plots(min_x, expansions)
	if visuals:
		visuals.dress_room(room_root, min_x, _glows, _room_glows)
	if zones and extras:
		_rebuild_camera_home()
	else:
		camera.set_home((min_x + 12.0) * 0.5 - (5.0 if terrace_owned() else 0.0), 1.0 + (width - 24.0) / 40.0)


func _build_terrace() -> void:
	var z := -3.0
	while z < 10.0:
		var x := TERRACE_MIN_X + 1.0
		while x < min_x:
			var d := Art.model("shared_terrace_deck", false)
			room_root.add_child(d)
			d.position = Vector3(x, 0.0, z)
			x += 2.0
		z += 2.0
	for i in 5:
		var f := Art.model("shared_terrace_fence")
		room_root.add_child(f)
		f.position = Vector3(TERRACE_MIN_X + 1.0 + i * 2.0, 0, 10.2)
		var b := Art.model("shared_terrace_fence")
		room_root.add_child(b)
		b.position = Vector3(TERRACE_MIN_X + 1.0 + i * 2.0, 0, -3.9)
	for zz in range(-3, 10, 2):
		var f := Art.model("shared_terrace_fence")
		room_root.add_child(f)
		f.position = Vector3(TERRACE_MIN_X - 0.1, 0, zz + 0.5)
		f.rotation.y = PI / 2
	for p in [Vector3(-36.6, 0, -2.6), Vector3(-36.6, 0, 9.0)]:
		var h := Art.model("shared_patio_heater")
		room_root.add_child(h)
		h.position = p


## Applies the chosen wall and floor finishes.
func _apply_styles() -> void:
	_style_mats(wall_mat, floor_mat, wall_style, floor_style)
	for a in _area_mats:
		_style_mats(_area_mats[a][0], _area_mats[a][1], area_style(a, "walls"), area_style(a, "floors"))


func _style_mats(wm: ShaderMaterial, fm: ShaderMaterial, ws: String, fs: String) -> void:
	var tiles := {"japanese": 3.0, "oldstyle": 2.5, "italian": 2.5, "french": 3.0, "sarawak": 3.6}
	wm.set_shader_parameter("mode", 0 if ws == "bistro" else 1)
	var trims := {"japanese": Color("4a3626"), "oldstyle": Color("5c2a24"), "italian": Color("8a5a3a"), "french": Color("efe9dc"), "sarawak": Color("3d2818")}
	if trims.has(ws):
		wm.set_shader_parameter("trim_col", trims[ws])
	if ws != "bistro":
		wm.set_shader_parameter("style_tex", _wall_tex[ws])
		wm.set_shader_parameter("tile_m", tiles[ws])
	fm.set_shader_parameter("mode", 0 if fs == "bistro" else 1)
	if fs != "bistro":
		fm.set_shader_parameter("style_tex", _floor_tex[fs])
		fm.set_shader_parameter("tile_m", {"japanese": 7.2, "oldstyle": 4.0, "italian": 5.0, "french": 4.0, "sarawak": 2.5}[fs])
		fm.set_shader_parameter("glossy", 1.0 if fs == "french" else 0.0)


# =========================================================== placed items
## Adds a placed record (no cost, no visuals yet).
func _add_record(id: String, pos: Vector3, rot: int, yaw := INF) -> Dictionary:
	_uid += 1
	var rec := {"uid": _uid, "id": id, "pos": pos, "rot": rot, "yaw": rot * PI / 2.0 if yaw == INF else yaw,
		"node": null, "glows": [], "table": {}, "extras": []}
	placed.append(rec)
	return rec


func _spawn_record(rec: Dictionary, animate := true) -> void:
	rec.glows = []
	rec.node = Art.build(rec.id, rec.glows)
	add_child(rec.node)
	rec.node.position = rec.pos
	rec.node.rotation.y = rec.yaw
	_glows.append_array(rec.glows)
	var it := Catalog.item(rec.id)
	if it.kind == "rug":
		# rugs may overlap: give each its own height so two never share a surface (and flicker)
		rec.node.position.y += 0.006 * float(rec.uid % 6)
	if it.kind in ["table", "floor"]:
		var fp: Vector2 = it.size
		visuals.contact_shadow(rec.node, Vector2(fp.x + 0.35, fp.y + 0.35) * (0.92 if it.kind == "table" else 1.0))
	if animate:
		_pop_in(rec.node)
	if Catalog.item(rec.id).kind == "table" and rec.table.is_empty():
		rec.table = {"center": rec.pos, "seats": [], "party": null, "dirty": [], "claimed": false, "rec": rec}


func _despawn_record(rec: Dictionary) -> void:
	for g in rec.glows:
		_glows.erase(g)
	rec.glows = []
	for e in rec.extras:
		if is_instance_valid(e):
			e.queue_free()
	rec.extras = []
	if is_instance_valid(rec.node):
		rec.node.queue_free()
	rec.node = null


## Footprint used for walking/overlap: rect centre and size in world space.
func _footprint(rec_id: String, pos: Vector3, rot: int, yaw: float) -> Dictionary:
	var it := Catalog.item(rec_id)
	if it.kind == "wall":
		var depth: float = it.size.y
		var width: float = it.size.x
		var dir := Vector3(sin(yaw), 0, cos(yaw))  # the way it faces (into the room)
		return {"pos": pos + dir * depth * 0.5, "size": Vector2(depth, width)}
	return {"pos": pos, "size": Catalog.footprint(rec_id, rot)}


func _blocks_walking(rec_id: String) -> bool:
	var it := Catalog.item(rec_id)
	return it.kind in ["table", "floor"] or (it.kind == "wall" and it.size.y >= 0.5)


func _furniture(exclude: Dictionary = {}, extra: Array = []) -> Array:
	var out: Array = []
	for r in placed:
		if r == exclude or not _blocks_walking(r.id):
			continue
		out.append(_footprint(r.id, r.pos, r.rot, r.yaw))
	if not cashiers.is_empty():
		out.append({"pos": CASHIER_DESK, "size": Vector2(1.2, 0.6)})
	out.append_array(extra)
	return out


## Recomputes walkable cells, tables, seats and their approach points after any change.
func _refresh_layout() -> void:
	zones.rebuild_navs(_furniture())
	tables.clear()
	for r in placed:
		if Catalog.item(r.id).kind != "table":
			continue
		if r.table.is_empty():
			r.table = {"center": r.pos, "seats": [], "party": null, "dirty": [], "claimed": false, "rec": r}
		var t: Dictionary = r.table
		t.center = r.pos
		t.top_y = Art.TOP_Y.get(r.id, 1.0)
		t.seats = _world_seats(r)
		t.clean_stand = t.seats[0].stand_waiter if not t.seats.is_empty() else r.pos
		tables.append(t)
	_rebuild_table_vases()
	_update_awning_style()
	update_outdoor_closed()


## Rain, storms and snow close the open-air tables: the Sidewalk Cafe, the Hawker Court, the
## Rooftop and the garden terrace. Guests are only seated indoors, and a "Closed" sign hangs over
## each outdoor table until the weather clears.
func outdoor_closed() -> bool:
	return weather != null and weather.weather in ["Rain", "Storm", "Snow"]


func outdoor_table(t: Dictionary) -> bool:
	var c: Vector3 = t.center
	if zones.roofed(c):
		return false
	var z: String = zones.zone_of(c)
	if z == "rooftop" or z == "pier":
		return true
	if z != "main":
		return false
	var v := Vector2(c.x, c.z)
	return Zones.CAFE.has_point(v) or Zones.HAWKER.has_point(v) or c.x < min_x - 0.3


var _closed_signs: Array = []


func update_outdoor_closed() -> void:
	for s in _closed_signs:
		if is_instance_valid(s):
			s.queue_free()
	_closed_signs.clear()
	if not outdoor_closed():
		return
	for t in tables:
		if not outdoor_table(t):
			continue
		var l := Label3D.new()
		l.text = tr("Closed")
		l.font_size = 96
		l.pixel_size = 0.006
		l.outline_size = 22
		l.modulate = Color("ffffff")
		l.outline_modulate = Color("c0392b")
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.render_priority = 2
		add_child(l)
		l.position = t.center + Vector3(0, 4.1, 0)   # (above a parasol)
		_closed_signs.append(l)


func _world_seats(r: Dictionary) -> Array:
	var out: Array = []
	var basis := Basis(Vector3.UP, r.yaw)
	for s in Art.seats(r.id):
		var pos: Vector3 = r.pos + basis * s.pos
		var dir: Vector3 = basis * s.dir
		var approach := _approach_point(pos, -dir)
		out.append({"pos": pos, "facing": atan2(dir.x, dir.z), "food_pos": r.pos + basis * s.food, "floor": s.floor,
			"seat_h": float(s.get("seat_h", 0.5)), "seat_c": float(s.get("seat_c", 0.05)),
			"stand_waiter": approach, "approach": approach, "table": r.table})
	return out


## A walkable spot next to a seat where guests step in from and servers stand.
func _approach_point(seat: Vector3, out: Vector3) -> Vector3:
	var side := Vector3(-out.z, 0, out.x)
	var grid: NavGrid = zones.grid_for(seat)
	for c in [seat + out * 0.8, seat + out * 1.3, seat + side * 0.9, seat - side * 0.9, seat + out * 1.8, seat + side * 1.4, seat - side * 1.4]:
		if grid.is_walkable(c):
			return grid.to_world(grid.to_cell(c))
	return seat + out * 0.8


## Every area furniture can be placed in: the dining room, the terrace and the extra areas.
func build_areas() -> Array:
	var out: Array = [Rect2(min_x + 0.3, DINING_Z.x, 11.7 - (min_x + 0.3), DINING_Z.y - DINING_Z.x)]
	if terrace_owned():
		out.append(Rect2(TERRACE_MIN_X + 0.3, DINING_Z.x - 1.0, min_x - 0.4 - (TERRACE_MIN_X + 0.3), DINING_Z.y - DINING_Z.x + 1.0))
	if zones:
		out.append_array(zones.build_rects())
	return out


func _inside_build_area(pos: Vector3, size: Vector2) -> bool:
	var r := Rect2(pos.x - size.x * 0.5, pos.z - size.y * 0.5, size.x, size.y).grow(-0.02)
	var indoor := Rect2(min_x + 0.3, DINING_Z.x, 11.7 - (min_x + 0.3), DINING_Z.y - DINING_Z.x)
	if indoor.encloses(r):
		return true
	if zones and zones.build_ok(r):
		return true     # the Sidewalk Cafe, East Wing, Rooftop and Hawker Court
	if terrace_owned():
		var outdoor := Rect2(TERRACE_MIN_X + 0.3, DINING_Z.x - 1.0, min_x - 0.4 - (TERRACE_MIN_X + 0.3), DINING_Z.y - DINING_Z.x + 1.0)
		return outdoor.encloses(r)
	return false


func _overlaps_reserved(pos: Vector3, size: Vector2) -> bool:
	var r := Rect2(pos.x - size.x * 0.5, pos.z - size.y * 0.5, size.x, size.y)
	for q in RESERVED:
		if r.intersects(q):
			return true
	if terrace_owned() and r.intersects(Rect2(min_x - 1.5, 2.6, 3.0, 2.8)):
		return true
	return false


## Where a wall item would hang if dropped near p: the nearest side wall, facing into the room.
func wall_snap(p: Vector3, size: Vector2) -> Dictionary:
	var west := absf(p.x - min_x) < absf(p.x - 12.0)
	var z := clampf(round((p.z - size.x * 0.5) / 0.5) * 0.5 + size.x * 0.5, -1.6, 9.6)
	if west:
		return {"pos": Vector3(min_x + 0.25, 0, z), "yaw": PI / 2, "side": "west"}
	return {"pos": Vector3(11.75, 0, z), "yaw": -PI / 2, "side": "east"}


## Can this item go here? Returns {ok, reason}. `ignore` = the record being moved.
func check_placement(id: String, pos: Vector3, rot: int, ignore: Dictionary = {}, quick := false) -> Dictionary:
	var it := Catalog.item(id)
	if level < it.level:
		return {"ok": false, "reason": tr("Unlocks at restaurant level %d") % it.level}
	if ignore.is_empty() and money < it.cost:
		return {"ok": false, "reason": tr("Not enough money")}
	var yaw := rot * PI / 2.0
	if it.kind == "wall":
		var snap := wall_snap(pos, it.size)
		yaw = snap.yaw
		var span := Vector2(pos.z - it.size.x * 0.5, pos.z + it.size.x * 0.5)
		var holes: Array = [Vector2(-1.1, 1.1), Vector2(6.9, 9.1)]
		if snap.side == "east" or terrace_owned():
			holes.append(Vector2(2.9, 5.1))
		for h in holes:
			if span.x < h.y and span.y > h.x:
				return {"ok": false, "reason": tr("That's a window or door")}
		for r in placed:
			if r == ignore or Catalog.item(r.id).kind != "wall":
				continue
			if absf(r.pos.x - pos.x) < 0.5 and absf(r.pos.z - pos.z) < (Catalog.item(r.id).size.x + it.size.x) * 0.5:
				return {"ok": false, "reason": tr("Overlaps another wall item")}
		if it.size.y < 0.5:
			return {"ok": true, "reason": ""}
	var fp := _footprint(id, pos, rot, yaw)
	if it.kind != "wall":
		if not _inside_build_area(fp.pos, fp.size):
			return {"ok": false, "reason": tr("Must be inside the dining room")}
	if it.kind in ["table", "floor", "wall"] and _overlaps_reserved(fp.pos, fp.size):
		return {"ok": false, "reason": tr("Keep the door and service spots clear")}
	var rect := Rect2(fp.pos.x - fp.size.x * 0.5, fp.pos.z - fp.size.y * 0.5, fp.size.x, fp.size.y)
	var layer := "rug" if it.kind == "rug" else ("ceiling" if it.kind == "ceiling" else "solid")
	for r in placed:
		if r == ignore:
			continue
		var rk: String = Catalog.item(r.id).kind
		var rl := "rug" if rk == "rug" else ("ceiling" if rk == "ceiling" else ("solid" if _blocks_walking(r.id) else "none"))
		if rl != layer:
			continue
		var f := _footprint(r.id, r.pos, r.rot, r.yaw)
		var other := Rect2(f.pos.x - f.size.x * 0.5, f.pos.z - f.size.y * 0.5, f.size.x, f.size.y)
		if rect.grow(-0.01).intersects(other):
			return {"ok": false, "reason": tr("Overlaps %s") % tr(Catalog.item(r.id).name)}
	if layer != "solid" or quick:
		return {"ok": true, "reason": ""}
	# make sure nobody gets trapped: every seat, server spot and the pass must stay reachable
	# (on the floor this goes on: the restaurant, or the rooftop / hawker court)
	var floor_id: String = zones.zone_of(fp.pos)
	var grid: NavGrid = zones.grid_for(fp.pos)
	# fast path: the grids already hold every placed item, so only the new footprint is added
	# (an item still standing in the world, e.g. during undo, needs the full rebuild instead)
	var fast: bool = ignore.is_empty() or not placed.has(ignore)
	var reach: Dictionary
	if fast:
		var extra := {}
		for c in grid.rect_cells(fp.pos, fp.size):
			extra[c] = true
		reach = grid.reachable_from(zones.reach_start(fp.pos), extra)
	else:
		zones.rebuild_navs(_furniture(ignore, [fp]))
		reach = grid.reachable_from(zones.reach_start(fp.pos))
	var ok := true
	var check: Array = []
	if floor_id == "main":
		for s in waiter_homes():
			check.append(s)
		for px in pass_x:
			if px < 8.0:   # (the wing cooks' spots are skipped while furniture blocks them)
				check.append(Vector3(px, 0, PASS_Z + 1.3))
	var tmp_tables: Array = []
	for r in placed:
		if r != ignore and Catalog.item(r.id).kind == "table":
			tmp_tables.append(r)
	if it.kind == "table":
		tmp_tables.append({"id": id, "pos": pos, "yaw": yaw})
	for r in tmp_tables:
		if zones.zone_of(r.pos) != floor_id:
			continue
		var basis := Basis(Vector3.UP, r.yaw)
		for s in Art.seats(r.id):
			var sp: Vector3 = r.pos + basis * s.pos
			check.append(_approach_point(sp, -(basis * s.dir)))
	for c in check:
		if not reach.has(grid.to_cell(c)):
			ok = false
			break
	if not fast:
		zones.rebuild_navs(_furniture())
	if not ok:
		return {"ok": false, "reason": tr("That would block a path or a seat")}
	return {"ok": true, "reason": ""}


## Places an item (buying it, or putting down one that is being moved).
func place_item(id: String, pos: Vector3, rot: int, moving: Dictionary = {}) -> Dictionary:
	var it := Catalog.item(id)
	var yaw := rot * PI / 2.0
	if it.kind == "wall":
		var snap := wall_snap(pos, it.size)
		pos = snap.pos
		yaw = snap.yaw
	var rec: Dictionary
	if moving.is_empty():
		money -= it.cost
		rec = _add_record(id, pos, rot, yaw)
		stats.placed += 1
		if it.kind == "table":
			stats.tables_placed += 1
		if not items_seen.has(id):
			items_seen[id] = true
			add_xp(5 + int(it.beauty) * 4)
	else:
		rec = moving
		rec.pos = pos
		rec.rot = rot
		rec.yaw = yaw
		placed.append(rec)
	_spawn_record(rec)
	_refresh_layout()
	sfx("build_place")
	_seat_queue()
	_save_game()
	return rec


func _table_busy(rec: Dictionary) -> bool:
	var t: Dictionary = rec.table
	return not t.is_empty() and (t.party != null or not t.dirty.is_empty() or t.claimed)


## Takes an item out of the world so it can be moved.
func pick_up(rec: Dictionary) -> bool:
	if _table_busy(rec) or zones.is_fixed(rec.pos):
		return false
	placed.erase(rec)
	_despawn_record(rec)
	_refresh_layout()
	return true


func put_back(rec: Dictionary) -> void:
	placed.append(rec)
	_spawn_record(rec, false)
	_refresh_layout()


func sell_value(rec: Dictionary) -> int:
	return int(Catalog.item(rec.id).cost * SELL_REFUND)


func sell_item(rec: Dictionary) -> bool:
	if not pick_up(rec):
		return false
	money += sell_value(rec)
	sfx("build_sell")
	_save_game()
	return true


func rotate_item(rec: Dictionary) -> bool:
	if _table_busy(rec) or Catalog.item(rec.id).kind == "wall" or zones.is_fixed(rec.pos):
		return false
	var new_rot: int = (rec.rot + 1) % 4
	if not check_placement(rec.id, rec.pos, new_rot, rec).ok:
		return false
	rec.rot = new_rot
	rec.yaw = new_rot * PI / 2.0
	rec.node.rotation.y = rec.yaw
	sfx("build_rotate")
	_refresh_layout()
	return true


func item_at(p: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_area := INF
	for r in placed:
		var f := _footprint(r.id, r.pos, r.rot, r.yaw)
		var size: Vector2 = f.size
		if Catalog.item(r.id).kind == "wall":
			size = Vector2(maxf(size.x, 1.2), size.y)
		var rect := Rect2(f.pos.x - size.x * 0.5, f.pos.z - size.y * 0.5, size.x, size.y)
		if rect.has_point(Vector2(p.x, p.z)) and size.x * size.y < best_area:
			best_area = size.x * size.y
			best = r
	return best


## Buys (or switches to) a wall or floor finish.
func apply_surface(kind: String, style: String, area := "main") -> void:
	var table: Dictionary = Catalog.WALLS if kind == "walls" else Catalog.FLOORS
	var s: Dictionary = table[style]
	if not style in owned_surfaces[kind]:
		if money < s.cost or level < s.level:
			return
		money -= s.cost
		owned_surfaces[kind].append(style)
		add_xp(20)
	if area != "main":
		if not area_styles.has(area):
			area_styles[area] = {}
		var first: bool = kind == "floors" and not area_styles[area].has("floors")
		area_styles[area][kind] = style
		_apply_styles()
		if first and area in ["kitchen_wing", "bakery"]:
			extras.build(area)   # the kitchen tiles give way to the chosen floor
		sfx("coin")
		show_toast(tr("%s: %s") % [area_label(area), tr(s.name)])
		_save_game()
		return
	if kind == "walls":
		wall_style = style
	else:
		floor_style = style
	_apply_styles()
	_update_awning_style()
	sfx("coin")
	show_toast(tr("%s: %s") % [tr("Walls") if kind == "walls" else tr("Floor"), tr(s.name)])
	_save_game()


func style_points() -> Dictionary:
	var pts := {}
	for s in Catalog.STYLE_IDS:
		pts[s] = 0
	for r in placed:
		var st: String = Catalog.item(r.id).style
		if pts.has(st):
			pts[st] += 1
	pts[wall_style] += 3
	pts[floor_style] += 3
	return pts


func dominant_style() -> String:
	var pts := style_points()
	var best := "bistro"
	for s in pts:
		if pts[s] > pts[best]:
			best = s
	return best


## Set bonus: each style with 6+ points adds +5% tips, 12+ adds +10%.
func style_tip_bonus() -> float:
	var b := 0.0
	for s in Catalog.STYLE_IDS:
		var p: int = style_points()[s]
		b += 0.10 if p >= 12 else (0.05 if p >= 6 else 0.0)
	return b


func ambience() -> int:
	var total := 0
	for r in placed:
		total += int(Catalog.item(r.id).beauty)
	for u in upgrades:
		total += int(Catalog.UPGRADES[u].ambience)
	if wall_style != "bistro":
		total += 2
	if floor_style != "bistro":
		total += 2
	if dining:
		total += dining.ambience_bonus()
	return total


func seat_count() -> int:
	var n := 0
	for t in tables:
		n += t.seats.size()
	return n


## The back wall of the kitchen: stoves and cooking stations can swap places (Kitchen layout).
const STATION_GAPS := {"wok": 0.0, "steamer": -4.0, "charcoal_grill": 4.0, "stone_oven": -8.0}
var kitchen_layout := {}      # "s0".. (stove by hire order) or station id -> x on the back wall
var stove_nodes := {}         # stove index -> its model


func base_stove_count() -> int:
	return STOVE_SLOTS.filter(func(x): return x > min_x + 3.0).size()


func stove_pos(i: int) -> float:
	return float(kitchen_layout.get("s%d" % i, STOVE_SLOTS[i]))


func station_x(id: String) -> float:
	return float(kitchen_layout.get(id, STATION_GAPS.get(id, 0.0)))


## Where chefs cook: one place per stove, two with the Kitchen Extension (the second cook uses the
## right-hand burners).
func stove_slots() -> Array:
	var n := base_stove_count()
	var out: Array = []
	for i in n:
		out.append(stove_pos(i))
	if "kitchen_ext" in upgrades:
		for i in n:
			out.append(stove_pos(i) + 0.9)
	return out


func waiter_homes() -> Array:
	return WAITER_SPOTS.filter(func(p): return p.x > min_x + 1.0)


func is_blocked(p: Vector3) -> bool:
	var c := nav.to_cell(p)
	return nav.in_grid(c) and nav.astar.is_point_solid(c) and p.x < 11.7 and p.z < 10.1 and p.z > -3.8 and p.x > min_x


# ================================================================ staff
func _staff_ids(list: Array) -> Array:
	return list.map(func(s): return s.data.get("id", ""))


## How many chefs there is room for: the main kitchen plus the Kitchen Wing.
func chef_capacity() -> int:
	return stove_slots().size() + extras.wing_slots()


func hire_chef(model_id := "") -> bool:
	var slots := stove_slots()
	if chefs.size() >= chef_capacity():
		return false
	var entry := factory.entry_by_id(model_id)
	if entry.is_empty():
		entry = factory.pick_entry("chefs", false, _staff_ids(chefs))
	var main_chefs := chefs.filter(func(c): return not c.wing)
	if main_chefs.size() >= slots.size():
		return _hire_wing_chef(entry)
	var n := base_stove_count()
	var i := main_chefs.size()
	var x: float = slots[i]
	var chef := Staff.new()
	chef.stove_index = i % n
	chef.second = i >= n
	if not chef.second:
		stove_nodes[chef.stove_index] = place("stove_multi", Vector3(x, 0, STOVE_Z))
		if "extractor_hood" in upgrades:
			_build_upgrade.call_deferred("extractor_hood")
	add_child(chef)
	chef.stove_x = x
	chef.begin(self, "chef", Vector3(x, 0, STOVE_Z + 1.55), entry)
	chef.steam = _make_steam(Vector3(x - 0.45, 1.35, STOVE_Z + 0.25))
	chefs.append(chef)
	staff_hired[entry.get("id", "")] = true
	return true


## A chef in the Kitchen Wing (behind the kitchen): cooks there and passes plates through a hatch.
func _hire_wing_chef(entry: Dictionary) -> bool:
	var used := chefs.filter(func(c): return c.wing).map(func(c): return c.stove_index)
	var k := -1
	for j in Extras.WING_X.size():
		if not j in used:
			k = j
			break
	if k < 0:
		return false
	var x: float = Extras.WING_X[k]
	var chef := Staff.new()
	chef.stove_index = k
	chef.wing = true
	chef.stove_z = Extras.WING_Z
	add_child(chef)
	chef.stove_x = x
	chef.begin(self, "chef", Vector3(x, 0, Extras.WING_Z + 1.55), entry)
	chef.steam = _make_steam(Vector3(x - 0.45, 1.35, Extras.WING_Z + 0.25))
	chefs.append(chef)
	staff_hired[entry.get("id", "")] = true
	return true


## The things along the kitchen's back wall that can swap places: stoves and cooking stations.
func kitchen_wall_items() -> Array:
	var out: Array = []
	for i in stove_nodes:
		out.append({"key": "s%d" % i, "x": stove_pos(i), "kind": "stove"})
	for id in STATION_GAPS:
		if id in upgrades:
			out.append({"key": id, "x": station_x(id), "kind": id})
	out.sort_custom(func(a, b): return a.x < b.x)
	return out


func swap_kitchen(a: String, b: String) -> void:
	var xa: float = stove_pos(int(a.substr(1))) if a.begins_with("s") and not a in STATION_GAPS else station_x(a)
	var xb: float = stove_pos(int(b.substr(1))) if b.begins_with("s") and not b in STATION_GAPS else station_x(b)
	kitchen_layout[a] = xb
	kitchen_layout[b] = xa
	_apply_kitchen_layout()
	sfx("build_place")
	_save_game()


func _apply_kitchen_layout() -> void:
	for i in stove_nodes:
		if is_instance_valid(stove_nodes[i]):
			stove_nodes[i].position.x = stove_pos(i)
	for c in chefs:
		if c.wing:
			continue
		var x: float = stove_pos(c.stove_index) + (0.9 if c.second else 0.0)
		c.stove_x = x
		c.home = Vector3(x, 0, STOVE_Z + 1.55)
		if c.steam:
			c.steam.global_position = Vector3(x - 0.45, 1.35, STOVE_Z + 0.25)
		if c._pan:
			c._pan.global_position.x = x - 0.45
		if c.state in ["idle", "wiping", "returning"]:
			c.position = c.home
			c.state = "idle"
	for id in STATION_GAPS:
		if id in upgrades:
			_build_upgrade(id)
	if "extractor_hood" in upgrades:
		_build_upgrade("extractor_hood")


## The busser (Upgrades > Kitchen): one of the runners or servers, based at the end of the pass.
func _hire_busser(home_pos := Vector3(4.6, 0, PASS_Z + 1.3)) -> void:
	var pool := factory.entries("waitstaff").filter(func(e): return e.get("subcategory", "") == "runner")
	var entry: Dictionary = pool.pick_random() if not pool.is_empty() else factory.pick_entry("waitstaff", false, _staff_ids(waiters))
	var b := Staff.new()
	add_child(b)
	b.begin(self, "busser", home_pos, entry)
	bussers.append(b)


# ------------------------------------------------------------- cleaners & cashier
const CLEANER_WAGE := 12
const CASHIER_WAGE := 14
const CASHIER_DESK := Vector3(10.2, 0, 3.05)
const CASHIER_SPOT := Vector3(10.2, 0, 2.45)
const CLEANER_X := [4.6, -4.6, 7.6, -7.6, -11.5, -15.5, -19.5, -23.5, 2.2, -2.2]


## Cleaners look after the tables only (and scrub the kitchen when it's quiet). One for every
## five tables or so, up to ten (the Busser upgrades count too).
func cleaner_cap() -> int:
	return clampi(2 + tables.size() / 5, 2, 10)


func cleaner_cost() -> int:
	return int(160 * pow(1.4, cleaners_hired))


func hire_cleaner() -> bool:
	if bussers.size() >= cleaner_cap():
		return false
	_hire_busser(_cleaner_home(bussers.size()))
	cleaners_hired += 1
	return true


## Each cleaner waits in their own part of the room, so they share the tables out.
func _cleaner_home(i: int) -> Vector3:
	var xs: Array = CLEANER_X.filter(func(x): return x > min_x + 1.0)
	var x: float = xs[i % xs.size()]
	var p := Vector3(x, 0, PASS_Z + 1.3 if absf(x) < 5.0 else -2.3)
	if not nav.is_walkable(p):
		var c := nav.nearest_walkable(p)
		if c.x >= 0:
			p = nav.to_world(c)
	return p


func cashier_cost() -> int:
	return 420


## The cashier stands at a register by the door: bills are paid at once, the queue is greeted
## (it waits 25% longer) and happy guests tip a little more on the way out.
func hire_cashier() -> bool:
	if not cashiers.is_empty():
		return false
	var pool := factory.entries("waitstaff")
	var used := _staff_ids(waiters + bussers + runners)
	var fresh := pool.filter(func(e): return not e.get("id", "") in used)
	var entry: Dictionary = (fresh if not fresh.is_empty() else pool).pick_random() if not pool.is_empty() \
		else factory.pick_entry("waitstaff", false, used)
	var c := Staff.new()
	add_child(c)
	c.begin(self, "cashier", CASHIER_SPOT, entry)
	cashiers.append(c)
	_build_cashier_desk()
	_refresh_layout()
	return true


func has_cashier() -> bool:
	return not cashiers.is_empty()


func _build_cashier_desk() -> void:
	if is_instance_valid(_cashier_desk):
		return
	_cashier_desk = Node3D.new()
	add_child(_cashier_desk)
	_cashier_desk.position = CASHIER_DESK
	var wood := Color("8a5a3b") if not seaside() else Color("d9c4a0")
	var top := Color("3f2a1e") if not seaside() else Color("5aa7b0")
	_desk_box(Vector3(1.1, 0.95, 0.5), Vector3(0, 0.475, 0), wood)
	_desk_box(Vector3(1.2, 0.05, 0.6), Vector3(0, 0.975, 0), top)
	_desk_box(Vector3(0.36, 0.18, 0.3), Vector3(0.22, 1.09, 0.02), Color("2b2f36"))     # the till
	_desk_box(Vector3(0.3, 0.16, 0.03), Vector3(0.22, 1.28, -0.1), Color("8fe3c0"))     # its screen
	_desk_box(Vector3(0.16, 0.03, 0.22), Vector3(-0.3, 1.01, 0.0), Color("f4efe6"))     # receipts
	var lbl := Label3D.new()
	lbl.text = tr("Pay here")
	lbl.font_size = 40
	lbl.pixel_size = 0.004
	lbl.outline_size = 8
	lbl.modulate = Color("fff3d6")
	lbl.position = Vector3(0, 1.62, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_cashier_desk.add_child(lbl)


func _desk_box(size: Vector3, pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.7
	mi.material_override = m
	mi.position = pos
	_cashier_desk.add_child(mi)


func _hire_role_staff() -> void:
	for i in cleaners_hired:
		_hire_busser(_cleaner_home(bussers.size()))
	if _saved_cashiers > 0:
		hire_cashier()


## Food runners wait at the pass and only take plates to the tables (three at a time).
func _hire_runner(home_pos: Vector3) -> void:
	var pool := factory.entries("waitstaff").filter(func(e): return e.get("subcategory", "") == "runner")
	var used := _staff_ids(waiters + bussers + runners)
	var fresh := pool.filter(func(e): return not e.get("id", "") in used)
	var entry: Dictionary = (fresh if not fresh.is_empty() else pool).pick_random() if not pool.is_empty() \
		else factory.pick_entry("waitstaff", false, used)
	var r := Staff.new()
	add_child(r)
	r.begin(self, "runner", home_pos, entry)
	runners.append(r)


func hire_waiter(model_id := "") -> bool:
	var homes := waiter_homes()
	if waiters.size() >= homes.size():
		return false
	var entry := factory.entry_by_id(model_id)
	if entry.is_empty():
		entry = factory.pick_entry("waitstaff", false, _staff_ids(waiters))
	var w := Staff.new()
	add_child(w)
	w.begin(self, "waiter", homes[waiters.size()], entry)
	staff_hired[entry.get("id", "")] = true
	waiters.append(w)
	return true


func _make_steam(pos: Vector3) -> CPUParticles3D:
	var p := Art.steam(self, pos)
	p.amount = 24
	p.lifetime = 2.2
	p.emitting = false
	return p


func train_cost(s: Staff) -> int:
	return TRAIN_COST[mini(s.level, TRAIN_COST.size() - 1)]


func train_staff(s: Staff) -> void:
	if s.level >= s.max_level() or money < train_cost(s):
		return
	money -= train_cost(s)
	s.add_xp(Staff.LEVEL_XP[s.level] - s.xp)
	sfx("coin")


func staff_leveled(s: Staff) -> void:
	if s.perk_pending():
		show_toast(tr("%s reached level %d and can pick a perk: tap them!") % [s.display_name(), s.level], 3.5)
	else:
		show_toast(tr("%s reached level %d!") % [s.display_name(), s.level])
	sfx("register")
	_save_game()


func clean_time() -> float:
	return 0.5 if "dishwasher" in upgrades else 1.0


# ================================================================ routing
## Walking route between two points, around furniture (nav grid inside, straight outside).
func route(from: Vector3, to: Vector3) -> Array:
	return zones.route(from, to)


## Where something is, for working out who serves it: tables upstairs or next door count as
## the stairs (or gate) plus a few metres, so they aren't left until last.
func service_x(p: Vector3) -> float:
	var z := zones.zone_of(p)
	return p.x if z == "main" else Zones.FLOORS[z].portal.x + 3.0


func arrival_path(i: int, from_x: float) -> Array:
	var off := 0.45 * (i % 2) - 0.2
	return [Vector3(PATH_X + off, 0, SIDEWALK_Z + off), Vector3(PATH_X + off, 0, 4.6 + off),
		DOOR_OUT + Vector3(1.1 * i, 0, 0.5 if i % 2 else -0.5)]


func exit_path(c: Node3D) -> Array:
	var away: float = c.from_x if absf(c.from_x) > 1.0 else 36.0
	return [DOOR_OUT, Vector3(PATH_X, 0, 4.4), Vector3(PATH_X, 0, SIDEWALK_Z), Vector3(away, 0, SIDEWALK_Z + randf_range(-0.4, 0.4))]


func _queue_spot(party_i: int, member_i: int) -> Vector3:
	return extras.queue_spot(party_i, member_i)


# =============================================================== gameplay
## Real-time sun: rises in the east (the street side, right), passes high over the restaurant at
## midday and sets in the west, so shadows swing and shorten through the day and stretch long
## in the evening. At night the light is the moon, high and still. The angle changes a tiny bit
## every frame (never in steps) and never drops below 24 degrees, which keeps shadow edges
## steady instead of shimmering.
func sun_angles(h: float) -> Vector2:
	var t := clampf((h - 6.0) / 14.0, 0.0, 1.0)          # 06:00 sunrise .. 20:00 sunset
	var elev := 24.0 + sin(t * PI) * 40.0                  # 24 deg at the ends, 64 deg at noon
	var yaw := lerpf(118.0, -62.0, t)                      # east -> south -> west
	var moon := smoothstep(0.45, 0.85, night_amount())
	return Vector2(lerpf(elev, 50.0, moon), lerp_angle(deg_to_rad(yaw), deg_to_rad(28.0), moon) * 180.0 / PI)


func _move_sun() -> void:
	var a := sun_angles(hour())
	sun.rotation_degrees = Vector3(-a.x, a.y, 0)
	if visuals and visuals.fill:
		visuals.fill.rotation_degrees = Vector3(-28, a.y + 180.0, 0)   # sky bounce from the other side


func _process(delta: float) -> void:
	_move_sun()
	day_clock += delta
	if day_clock >= DAY_LENGTH:
		day_clock = 0.0
		_end_day()
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = _spawn_interval()
		if _parties_present() < tables.size() + extras.max_queue() and not tables.is_empty() and customers.size() < MAX_GUESTS:
			_spawn_party()
	if demo:
		_autopilot(delta)
	_time += delta
	_cool_pass_plates()
	dining.tick(delta)
	extras.tick(delta)
	_mishap_quiet = maxf(_mishap_quiet - delta, 0.0)
	_update_rush()
	# lighting, goals and the HUD don't need updating every frame (real time, so they keep
	# working while paused)
	var now := Time.get_ticks_msec()
	if now - _light_ms >= 66:
		_power_dim = move_toward(_power_dim, 1.0 if power_out else 0.0, float(now - _light_ms) / 1000.0 / 1.2)
		_light_ms = now
		_update_daylight()
	if now - _goal_ms >= 500:
		_goal_ms = now
		_check_goals()
	_ach_timer -= delta
	if _ach_timer <= 0.0:
		_ach_timer = 1.0
		_check_achievements()
	_autosave_timer -= delta
	if _autosave_timer <= 0.0:
		_autosave_timer = AUTOSAVE_EVERY
		_save_game()
	# each tool has its own sound: pans sizzle, pots bubble (chopping plays as one-shots)
	var pans := false
	var pots := false
	for c in chefs:
		if c.is_cooking() and not c.order.is_empty():
			var tool: String = Kitchen.tool_for(c.order.dish)[0]
			pans = pans or tool.begins_with("pan")
			pots = pots or tool.begins_with("pot")
	sizzle.volume_db = move_toward(sizzle.volume_db, -17.0 if pans else -60.0, delta * 60.0)
	if bubble:
		bubble.volume_db = move_toward(bubble.volume_db, -19.0 if pots else -60.0, delta * 60.0)
	if now - _hud_ms >= 200:
		_hud_ms = now
		_refresh_hud()
	overlay.queue_redraw()


var _light_ms := 0
var _goal_ms := 0
var _hud_ms := 0


func _parties_present() -> int:
	var seen := {}
	for c in customers:
		if is_instance_valid(c) and c.state != "leave":
			seen[c.party] = true
	return seen.size()


const MAX_TABLE_DRAW := 30   # past this many tables, more tables don't pull in more guests
const MAX_GUESTS := 90        # guests on screen at once (keeps phones smooth)


func _spawn_interval() -> float:
	var base := lerpf(17.0, 6.5, clampf((rating - 1.0) / 3.5, 0.0, 1.0)) * pow(0.82, marketing_level)
	# more tables, more guests (closed outdoor tables on a wet day don't count)
	var open_tables := tables.size()
	if outdoor_closed():
		open_tables -= tables.filter(outdoor_table).size()
	base *= 6.0 / (4.0 + mini(open_tables, MAX_TABLE_DRAW))
	base /= 1.0 + 0.02 * mini(ambience(), 40)
	if "awning" in upgrades:
		base *= 0.87
	base *= extras.spawn_mult()
	if is_rush():
		base *= 0.7
	base *= event_spawn_mult * beach_biz.spawn_mult()
	if weather:
		base /= dining.weather_guests(weather.effect("guests"))
	var h := hour()
	if h < 8.0 or h > 22.0:
		base *= 1.8
	return base * randf_range(0.7, 1.3)


func _spawn_party() -> void:
	var biggest := 0
	for t in tables:
		biggest = maxi(biggest, t.seats.size())
	var r := randf()
	var n := 1 if r < 0.4 else (2 if r < 0.75 else (3 if r < 0.9 else 4))
	if biggest >= 6 and randf() < (0.16 if "hawker" in expansions else 0.08):   # the hawker court draws big groups
		n = randi_range(5, 6)
	n = mini(n, maxi(biggest, 1))
	var vip_chance := ((0.24 if "chefs_table" in upgrades else 0.12) + dining.vip_bonus() + extras.vip_bonus()) * beach_biz.vip_mult()
	var p := spawn_party(n, n <= 2 and randf() < vip_chance and day + served_total > 3)
	if "kids_corner" in upgrades and n >= 3 and randf() < 0.4:
		p.tag = 'family'


func spawn_party(n: int, vip: bool, forced: Array = []) -> Party:
	var p := Party.new()
	p.vip = vip
	var used: Array = []
	var side := 1.0 if randf() < 0.7 else -1.0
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


## The smallest free, clean table that fits the party. The private dining rooms are only for VIPs
## and booked parties (who get them first).
func _free_table(n: int, p = null) -> Dictionary:
	var vip_like: bool = p != null and (p.vip or p.tag == "booking")
	var closed := outdoor_closed()
	var fits := tables.filter(func(t): return t.party == null and t.dirty.is_empty() and t.seats.size() >= n and not t.get("booked", false) \
		and (vip_like or zones.zone_of(t.center) != "private_rooms") and not (closed and outdoor_table(t)))
	if fits.is_empty():
		return {}
	if vip_like:
		var priv := fits.filter(func(t): return zones.zone_of(t.center) == "private_rooms")
		if not priv.is_empty():
			fits = priv
	var smallest: int = fits.map(func(t): return t.seats.size()).min()
	return fits.filter(func(t): return t.seats.size() == smallest).pick_random()


func party_at_door(p: Party) -> void:
	if p.state != "arriving":
		return
	sfx("bell")
	if p.vip:
		show_toast(tr("VIP arriving: ") + " & ".join(p.members.map(func(m): return m.display_name())))
	if p.tag == "booking":
		# a booked party: straight to their table, or first in line if it isn't ready
		var held := dining.held_table(p)
		if held.is_empty():
			held = _free_table(p.size(), p)
		if not held.is_empty():
			_seat_party(p, held)
			popup_text(p.leader().global_position + Vector3(0, 2.4, 0), tr("Booked table"), Color("c9f2b4"), 0.7)
		else:
			queue.push_front(p)
			p.state = "queue"
			_reflow_queue()
		return
	var t := _free_table(p.size(), p)
	# seat them if a table is free and nobody waiting in line could use it (a 2-top
	# shouldn't sit empty just because a party of 6 is waiting for a big table)
	if not t.is_empty() and (queue.is_empty() or not queue.any(func(q): return q.size() <= t.seats.size())):
		_seat_party(p, t)
	elif (queue.size() >= 1 or t.is_empty()) and randf() < 0.6 and dining.try_takeaway(p):
		pass
	elif queue.size() < extras.max_queue():
		queue.append(p)
		p.state = "queue"
		_reflow_queue()
	else:
		popup_text(p.leader().global_position + Vector3(0, 2.4, 0), tr("Too busy!"), Color("ffb3a8"), 0.7)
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


## Seats waiting parties at any table that fits them (a big group doesn't block smaller ones).
func _seat_queue() -> void:
	for p in queue.duplicate():
		var t := _free_table(p.size(), p)
		if t.is_empty():
			continue
		queue.erase(p)
		_seat_party(p, t)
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
	walkout_review(p, never_seated)
	if p.tag == "booking":
		walkout_review(p, false)   # they had booked: twice as harsh
	popup_text(where + Vector3(0, 2.4, 0), tr("Too slow!"), Color("ff5a4f"))
	sfx("angry")
	if p.tag == "inspector":
		extras.inspector_judged(p, false)
	if p.tag == "critic":
		add_buzz(-0.4)
		event_banner(tr("The critic walked out. A scathing review hurts your rating!"))


func member_finished(c: Customer) -> void:
	var p := c.party
	if p.state != "seated" or not p.all_done() or p.paying:
		return
	p.paying = true
	if p.tag == "takeaway":
		_pay_party(p)
		return
	if has_cashier():
		cashiers[0].ring_up()      # the cashier takes it straight away
		get_tree().create_timer(0.3, false).timeout.connect(func():
			if p.state == "seated":
				_pay_party(p))
		return
	# waiting for the bill (a card machine makes it instant)
	if dining.bill_wait() > 1.0 and randf() < 0.5:
		popup_text(p.leader().global_position + Vector3(0, 2.4, 0), tr("Bill, please!"), Color("fff1c9"), 0.55)
	get_tree().create_timer(dining.bill_wait(), false).timeout.connect(func():
		if p.state == "seated":
			_pay_party(p))


func _pay_party(p: Party) -> void:
	var total := 0
	var tips := 0
	var bonus := style_tip_bonus()
	for m in p.members:
		var price: int = int(DISHES[m.dish].price * (VIP_MULT if p.vip else 1.0)
			* (1.3 if m.dish == special_dish else 1.0) * (1.2 if is_rush() else 1.0) * dining.price_mult()
			* (1.2 if p.tag == "booking" else 1.0) * (0.9 if p.tag == "takeaway" else 1.0) * extras.price_mult()
			* (2.0 if not m.seat.is_empty() and zones.zone_of(m.seat.pos) == "private_rooms" else 1.0))
		if p.tag == "family":
			price += 5
		if "espresso" in upgrades:
			price += 4
		if "wine_cellar" in upgrades:
			price += 6
		if is_mastered(m.dish):
			price = int(price * 1.2)
		if m.flair:
			price = int(price * 1.15)          # a chef with the Flair perk plated it
		price += m.extra                       # drinks / dessert the waiter sold
		# tip: service speed, dish stars (1-3), the waiter's experience; VIP servers charm VIPs
		var q_mult: float = [0.85, 1.0, 1.25][clampi(m.quality, 1, 3) - 1]
		var w_mult := 1.0
		var server = m.served_by
		if is_instance_valid(server):
			w_mult += 0.04 * (server.level - 1)
			if p.vip and Staff.waiter_specialty(server.data) == "vip":
				w_mult += 0.25
		# every bonus multiplies, but past 1x they count only half, and a tip is never more than 60%
		# of the bill (late-game bonuses used to push tips above food sales)
		var boost: float = float(m.stats.tip_multiplier) * q_mult * w_mult * (1.0 + 0.01 * mini(ambience(), 40) + bonus) \
			* weather.effect("tips") * (1.2 if "golden_service" in upgrades else 1.0) * event_tip_mult * beach_biz.tip_mult() * dining.tip_mult() * extras.tip_mult(m) * (1.04 if has_cashier() else 1.0)
		if boost > 1.0:
			boost = 1.0 + (boost - 1.0) * 0.5
		var tip := mini(int(round(price * 0.24 * m.patience * boost)), int(price * 0.6))
		if p.tag == "takeaway":
			tip = int(tip * 0.3)
		total += price + tip
		tips += tip
		if is_instance_valid(server):
			server.tips_today += tip
		guest_review(m, p.vip)
		var td: Array = today_dishes.get(m.dish, [0, 0])
		today_dishes[m.dish] = [td[0] + 1, td[1] + m.quality]
	money += total
	today.revenue += total - tips
	if p.tag == "takeaway":
		today.takeaway = int(today.get("takeaway", 0)) + p.size()
	_record_guests(p)
	var avg := 0.0
	for m in p.members:
		avg += m.patience / p.size()
	buzz *= 0.95
	update_rating()
	if avg > 0.75:
		p.leader().react("star")
	if avg > 0.9:
		stats.fast_parties += 1
	if hour() >= 21.0:
		stats.night_guests += p.size()
	if weather.weather == "Storm":
		stats.storm_guests += p.size()
	if p.tag == "critic":
		_critic_review(p, avg)
	if p.tag == "wedding":
		var gift := 60 * p.size()
		money += gift
		total += gift
		stats.wedding_guests = int(stats.get("wedding_guests", 0)) + p.size()
	today.tips += tips
	today.served += p.size()
	challenges.on_party_paid(p, tips)
	if p.vip:
		today.vips += 1
		vips_total += 1
	served_total += p.size()
	add_xp(p.size() * 2 + (6 if p.vip else 0))
	var avg_stars := 0
	for m in p.members:
		avg_stars += m.quality
	avg_stars = int(round(float(avg_stars) / p.size()))
	popup_text(p.leader().global_position + Vector3(0, 2.6, 0), ("VIP +$%d" if p.vip else "+$%d") % total + ("  ★★★" if avg_stars >= 3 else ""),
		Color("ffd34d"), 0.8 if p.vip else 0.65)
	_bounce_money()
	sfx("coin")
	if p.tag == "inspector":
		var m0 = p.members[0]
		extras.inspector_judged(p, m0.patience >= 0.55 and m0.quality >= 3)
	extras.after_meal(p)
	_vacate(p, p.members)
	p.state = "leaving"
	# after 18:00 some go down to the wine bar for a nightcap
	var nightcap: bool = "basement" in expansions and hour() >= 18.0 and p.tag != "takeaway" and randf() < 0.35
	for m in p.members:
		if nightcap and m.nightcap():
			continue
		m.leave(false)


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
	if Zones.HAWKER.has_point(Vector2(t.center.x, t.center.z)):
		# the hawker stalls clear their own tables
		t.claimed = true
		get_tree().create_timer(4.0, false).timeout.connect(func():
			if not t.dirty.is_empty():
				clean_table(t)
			t.claimed = false)
	_seat_queue()


func customer_gone(c: Customer) -> void:
	customers.erase(c)


## Sends every guest home at once and frees every table (dirty plates cleared too), so tables
## can be moved, turned or sold. No rating loss and no "lost guests": used by Build's
## "Clear guests" button and at closing time, so each day starts with an empty restaurant.
func clear_guests() -> int:
	var n := 0
	for c in customers.duplicate():
		if is_instance_valid(c):
			if c.party:
				c.party.state = "gone"
			c.vanish()
			n += 1
	customers.clear()
	queue.clear()
	orders.clear()
	dining.clear()
	zones.lounge_used.clear()
	for t in tables:
		t.party = null
		t.claimed = false
		for d in t.dirty:
			if is_instance_valid(d):
				d.queue_free()
		t.dirty.clear()
	return n


## Guests are waiting in the queue but no clean table is free.
func needs_tables() -> bool:
	if queue.is_empty():
		return false
	return not tables.any(func(t): return t.party == null and t.dirty.is_empty() and not t.get("booked", false))


## The dirty table a waiter or busser should clear: the nearest one to their own area.
func claim_dirty_table(who = null) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for t in tables:
		if not t.dirty.is_empty() and not t.claimed and t.party == null:
			var d: float = absf(service_x(t.center) - who.home.x) if who else 0.0
			if d < best_d:
				best_d = d
				best = t
	if not best.is_empty():
		best.claimed = true
	return best


func clean_table(t: Dictionary) -> void:
	for d in t.dirty:
		d.queue_free()
	t.dirty.clear()
	t.claimed = false
	_seat_queue()


func pick_dish() -> String:
	var pool: Array = unlocked.duplicate()
	if special_dish in unlocked:
		pool.append(special_dish)
	# themed dishes are ordered more when the restaurant leans into that style
	var pts := style_points()
	for d in unlocked:
		var st: String = DISHES[d].get("style", "")
		if st != "" and pts.get(st, 0) >= 12:
			pool.append(d)
	# a heatwave: everyone wants something cold
	if weather and weather.weather == "Heatwave":
		for d in unlocked:
			if Kitchen.kind(d) == "cold":
				pool.append_array([d, d])
	return pool.pick_random()


func place_order(c: Customer) -> void:
	orders.append({"customer": c, "dish": c.dish})


## The food critic's verdict: speed, the dish's stars, the dining room and how clean it all is,
## printed as a newspaper review. 4+ stars is a rave (money and a big rating boost).
func _critic_review(p: Party, avg_patience: float) -> void:
	var c = p.leader()
	var speed := clampf(1.0 + 4.0 * avg_patience / 0.85, 1.0, 5.0)
	var food: float = FOOD_SCORE[clampi(int(c.quality), 1, 3) - 1]
	var room := ambience_score()
	var dirty_tables := tables.filter(func(t): return not t.dirty.is_empty()).size()
	var clean := clampf(5.0 - 3.0 * kitchen_dirt - 0.5 * dirty_tables, 1.0, 5.0)
	var stars: float = snappedf((speed + food + room + clean) / 4.0, 0.5)
	var reward := 0
	var head := ""
	var foot := ""
	if stars >= 4.5:
		reward = 400
		add_buzz(0.5)
		head = tr("\"A triumph. Run, don't walk, to %s.\"") % shown_name()
	elif stars >= 4.0:
		reward = 200
		add_buzz(0.3)
		head = tr("\"A delight from start to finish.\"")
	elif stars >= 3.0:
		reward = 50
		add_buzz(0.05)
		head = tr("\"Pleasant enough, but it didn't wow me.\"")
	else:
		add_buzz(-0.25)
		head = tr("\"I expected better. Much better.\"")
	if stars >= 4.0:
		stats.critic_raves += 1
		foot = tr("Rave review! +$%d and a big rating boost") % reward
		sfx("register")
	elif reward > 0:
		foot = tr("A fair review. +$%d") % reward
	else:
		foot = tr("A bad review hurts your rating. Serve the next critic faster, with better dishes and a clean room.")
		sfx("angry")
	money += reward
	today.other = int(today.get("other", 0)) + reward
	var stars_txt := func(v: float) -> String:
		return "★".repeat(clampi(int(round(v)), 1, 5)) + "☆".repeat(5 - clampi(int(round(v)), 1, 5))
	ReviewCard.open(self, tr(ReviewCard.PAPERS.pick_random()) + "  ·  " + tr("Restaurant review by %s") % tr(c.data.get("name", "the critic")),
		head, stars, [[tr("Food: %s") % tr(DISHES[c.dish].name) if c.dish != "" else tr("Food"), stars_txt.call(food)],
			[tr("Speed of service"), stars_txt.call(speed)], [tr("Dining room"), stars_txt.call(room)], [tr("Cleanliness"), stars_txt.call(clean)]],
		foot, Color("2fa07a") if stars >= 4.0 else Color("c0392b") if reward == 0 else Color("e0a020"))


## How urgent a guest's order is (lower = cook first): the less patience left, the sooner; VIPs and
## the food critic jump ahead.
func order_urgency(c) -> float:
	var u: float = c.patience
	if c.party.vip:
		u -= 0.35
	if c.party.tag == "critic":
		u -= 0.5
	return u


func _order_alive(o: Dictionary) -> bool:
	return is_instance_valid(o.customer) and o.customer.state == "waiting_food" and DISHES.has(o.get("dish", ""))


## The order a free chef should cook: the most urgent one whose ingredients are in stock; a
## specialist prefers their kind of dish (the sushi master grabs the sushi). Uses one portion.
func take_order(chef = null) -> Dictionary:
	if power_out and not "generator" in upgrades:
		return {}
	orders = orders.filter(_order_alive)
	if orders.is_empty():
		return {}
	var spec: String = Kitchen.specialty(chef.data) if chef else ""
	var best: Dictionary = {}
	var best_u := INF
	var missing := ""
	for o in orders:
		var g := Kitchen.group_of(o.dish)
		if stock.get(g, 0) <= 0:
			missing = g
			continue
		var u: float = order_urgency(o.customer) - (0.3 if spec != "" and Kitchen.kind(o.dish) == spec else 0.0)
		if u < best_u:
			best_u = u
			best = o
	if best.is_empty():
		if missing != "":
			_warn_stock(missing)
		return {}
	orders.erase(best)
	_use_stock(best.dish)
	return best


## Batch cooking: another waiting order for the same dish goes in with this one.
func take_batch_mate(o: Dictionary) -> Dictionary:
	for m in orders:
		if m.dish == o.dish and _order_alive(m) and stock.get(Kitchen.group_of(m.dish), 0) > 0:
			orders.erase(m)
			_use_stock(m.dish)
			return m
	return {}


func _use_stock(dish: String) -> void:
	var g := Kitchen.group_of(dish)
	stock[g] = maxi(stock.get(g, 0) - 1, 0)
	_update_pantry()


func _warn_stock(group: String) -> void:
	var now := Time.get_ticks_msec()
	if now - _stock_warned_ms > 20000:
		_stock_warned_ms = now
		event_banner(tr("Out of %s! Tap Restock to keep cooking.") % tr(Kitchen.GROUPS[group]))


## Stars for a dish this chef just finished.
func dish_quality(chef, dish: String) -> int:
	var spec := Kitchen.specialty(chef.data)
	var q := Kitchen.quality(chef.level, spec != "" and spec == Kitchen.kind(dish), kitchen_dirt)
	var k := Kitchen.kind(dish)
	for st in Kitchen.STATIONS:
		if station_level(st) >= 3 and (Kitchen.STATIONS[st] == k or (st == "cold_prep" and k == "cold")):
			q += 1     # a top-level station: one star better
	if is_mastered(dish):
		q += 1         # a mastered recipe: one star better
	q = clampi(q, 1, 3)
	return maxi(q, 2) if "copper_cookware" in upgrades else q


# --------------------------------------------------------------- kitchen cleanliness
## Cooking makes the kitchen messier (less so with the Dishwasher); idle chefs wipe their
## stations and the busser scrubs. Above 60% mess chefs are slower and food loses a star.
func add_dirt(amount: float) -> void:
	amount *= (0.6 if "dishwasher" in upgrades else 1.0) * (0.7 if "extractor_hood" in upgrades else 1.0)
	kitchen_dirt = clampf(kitchen_dirt + amount, 0.0, 1.0)


func clean_kitchen(amount: float) -> void:
	kitchen_dirt = maxf(kitchen_dirt - amount, 0.0)


# ------------------------------------------------------------------- service
## Parties sitting with the menu read, waiting for a waiter to take their order.
func claim_order_party(waiter) -> Party:
	var best: Party = null
	var best_u := INF
	var seen := {}
	for c in customers:
		if not is_instance_valid(c) or c.state != "wants_order" or seen.has(c.party):
			continue
		var p: Party = c.party
		seen[p] = true
		if p.order_claimed or p.state != "seated":
			continue
		if not p.members.all(func(m): return m.state in ["wants_order", "waiting_food", "eating", "done"]):
			continue
		var u: float = order_urgency(c) + absf(service_x(c.global_position) - waiter.home.x) * 0.02
		if u < best_u:
			best_u = u
			best = p
	if best:
		best.order_claimed = true
	return best


## A waiter (or nobody, at the counter) takes a party's order: dishes go to the kitchen, and a
## good waiter may sell a drink or dessert with the meal.
func take_party_order(p: Party, waiter) -> void:
	p.order_claimed = true
	for m in p.members:
		if not is_instance_valid(m) or m.state != "wants_order":
			continue
		m.order_now()
		if waiter:
			var spec := Staff.waiter_specialty(waiter.data)
			var chance: float = 0.12 + 0.03 * (waiter.level - 1) + (0.2 if spec in ["sommelier", "barista"] else 0.0)
			if randf() < chance:
				m.extra = 9 if spec == "sommelier" else 5
				popup_text(m.global_position + Vector3(0, 2.4, 0), tr("+ wine") if spec == "sommelier" else (tr("+ coffee") if spec == "barista" else tr("+ dessert")), Color("c9f2b4"), 0.6)


## Somewhere to tidy in the waiter's own part of the dining room: an empty, clean table.
func tidy_spot(waiter):
	var hx: float = waiter.home.x
	# not a table another waiter is already tidying (they would stand inside each other)
	var taken: Array = waiters.filter(func(w): return w != waiter and w.state in ["to_tidy", "tidying"]).map(func(w): return w.tidy_at)
	var free_spot := func(t) -> bool:
		return not taken.any(func(p): return p.distance_to(t.clean_stand) < 1.0)
	var options := tables.filter(func(t): return t.party == null and t.dirty.is_empty() and not t.claimed and absf(t.center.x - hx) < 8.0 and free_spot.call(t))
	if options.is_empty():
		return null
	return options.pick_random().clean_stand


## A sound from somewhere in the restaurant, not more than a few times a second per sound.
func sfx_near(sound: String, _pos: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_sfx_ms.get(sound, -10000)) < 350:
		return
	_sfx_ms[sound] = now
	sfx(sound)


# ------------------------------------------------------------- kitchen mishaps
## Pan fires and dropped plates: never more than one fire at a time, and a quiet spell after each
## mishap, so they stay occasional surprises rather than a chore. Not on the first day.
var _mishap_quiet := 30.0


func fire_rate() -> float:
	if day < 2 or _mishap_quiet > 0.0 or demo or chefs.any(func(c): return c.fire != null):
		return 0.0
	return 0.006 * (0.4 if "extractor_hood" in upgrades else 1.0)     # per second of cooking


func drop_chance() -> float:
	return 0.0 if day < 2 or _mishap_quiet > 0.0 or demo else 0.03


func make_fire(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.position = pos
	var flame := CPUParticles3D.new()
	flame.amount = 26
	flame.lifetime = 0.6
	flame.direction = Vector3.UP
	flame.spread = 18.0
	flame.gravity = Vector3(0, 1.6, 0)
	flame.initial_velocity_min = 0.8
	flame.initial_velocity_max = 1.4
	flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flame.emission_sphere_radius = 0.18
	flame.scale_amount_min = 0.6
	flame.scale_amount_max = 1.1
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.3, 1.0))
	ramp.add_point(0.5, Color(1.0, 0.4, 0.1, 0.9))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.25, 0.2, 0.2, 0.0))
	flame.color_ramp = ramp
	var m := SphereMesh.new()
	m.radius = 0.12
	m.height = 0.24
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	m.material = mat
	flame.mesh = m
	root.add_child(flame)
	# grey smoke curling up from the flames
	var smoke := CPUParticles3D.new()
	smoke.amount = 14
	smoke.lifetime = 2.2
	smoke.direction = Vector3.UP
	smoke.spread = 12.0
	smoke.gravity = Vector3(0.15, 0.5, 0)
	smoke.initial_velocity_min = 0.5
	smoke.initial_velocity_max = 0.8
	smoke.position.y = 0.5
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.15
	smoke.scale_amount_min = 1.2
	smoke.scale_amount_max = 2.4
	var sramp := Gradient.new()
	sramp.set_color(0, Color(0.35, 0.33, 0.32, 0.55))
	sramp.set_color(sramp.get_point_count() - 1, Color(0.55, 0.55, 0.55, 0.0))
	smoke.color_ramp = sramp
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = mat
	smoke.mesh = sm
	root.add_child(smoke)
	var light := OmniLight3D.new()
	light.light_color = Color("ff8a3a")
	light.light_energy = 1.6
	light.omni_range = 4.0
	light.position.y = 0.4
	root.add_child(light)
	return root


func on_pan_fire(chef) -> void:
	sfx("fire_alarm")
	show_toast(tr("Pan fire! Tap the stove to put it out."))


## Fire Sprinklers: a short burst of water puts the pan fire out.
func on_sprinkler(pos: Vector3) -> void:
	var water := CPUParticles3D.new()
	water.amount = 40
	water.lifetime = 0.7
	water.one_shot = true
	water.explosiveness = 0.6
	water.direction = Vector3.DOWN
	water.spread = 25.0
	water.initial_velocity_min = 2.0
	water.initial_velocity_max = 3.5
	water.gravity = Vector3(0, -6, 0)
	water.scale_amount_min = 0.5
	water.scale_amount_max = 0.9
	var m := SphereMesh.new()
	m.radius = 0.04
	m.height = 0.08
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.85, 1.0, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	water.mesh = m
	add_child(water)
	water.global_position = pos + Vector3(0, 1.4, 0)
	water.emitting = true
	get_tree().create_timer(1.5).timeout.connect(water.queue_free)
	popup_text(pos + Vector3(0, 1.0, 0), tr("Sprinkler!"), Color("9fd3ff"), 0.6)


func on_dish_burnt(chef) -> void:
	_mishap_quiet = 45.0
	food_review = lerpf(food_review, FOOD_SCORE[0], REVIEW_RATE)   # a burnt dish: a poor food review
	update_rating()
	popup_text(chef.global_position + Vector3(0, 2.4, 0), tr("Burnt!"), Color("ff7a5a"), 0.9)


func plate_dropped(waiter, plate: Node3D, o: Dictionary) -> void:
	_mishap_quiet = 30.0
	sfx("plate")
	popup_text(waiter.global_position + Vector3(0, 2.4, 0), tr("Oops!"), Color("ffd166"), 0.8)
	if plate:
		add_child(plate)
		plate.global_position = waiter.global_position + Vector3(0, 1.0, 0.4)
		var tw := create_tween()
		tw.tween_property(plate, "global_position:y", 0.05, 0.25).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(plate, "rotation:z", 1.4, 0.25)
		tw.tween_interval(0.6)
		tw.tween_property(plate, "scale", Vector3.ONE * 0.01, 0.3)
		tw.tween_callback(plate.queue_free)
	# the dish is made again, first in line (it uses another portion from the pantry)
	requeue(o)


## A tap on a burning stove puts the fire out.
func _try_put_out_fire(screen_pos: Vector2) -> bool:
	for c in chefs:
		if c.fire and camera.unproject_position(c.fire.global_position).distance_to(screen_pos) < 80.0 * _touch_scale():
			var where: Vector3 = c.fire.global_position + Vector3(0, 1.0, 0)
			c.put_out_fire(true)
			_mishap_quiet = 45.0
			popup_text(where, tr("Fire out!"), Color("9be7ff"), 0.8)
			sfx("click")
			return true
	return false


## A dish that has to be made again (dropped plate, burnt pan): back to the front of the queue.
func requeue(o: Dictionary) -> void:
	if _order_alive(o):
		orders.push_front({"customer": o.customer, "dish": o.dish})


func pantry_cap() -> int:
	var cap := Kitchen.BASE_PANTRY + Kitchen.PANTRY_PER_EXPANSION * expansions.size()
	return int(cap * (1.5 if "walk_in_fridge" in upgrades else 1.0))


func group_cap(g: String) -> int:
	return int(round(pantry_cap() * float(Kitchen.GROUP_SHARE[g])))


func stock_total() -> int:
	var n := 0
	for g in Kitchen.GROUPS:
		n += stock.get(g, 0)
	return n


func stock_capacity() -> int:
	var n := 0
	for g in Kitchen.GROUPS:
		n += group_cap(g)
	return n


func fill_pantry() -> void:
	for g in Kitchen.GROUPS:
		stock[g] = group_cap(g)


## Today's market: each group costs between 75% and 135% of the usual price.
func roll_market() -> void:
	for g in Kitchen.GROUPS:
		market[g] = snappedf(Kitchen.PORTION_COST * randf_range(0.75, 1.35), 0.5)


func groceries_cost(mult := 1.0) -> int:
	var c := 0.0
	for g in Kitchen.GROUPS:
		c += (group_cap(g) - stock.get(g, 0)) * float(market.get(g, Kitchen.PORTION_COST)) * mult * extras.groceries_mult()
	return int(ceil(c))


func rush_restock_cost() -> int:
	return groceries_cost(Kitchen.RUSH_MULT)


## Rush delivery during the day (at closing the pantry is refilled at the normal price).
func restock_now() -> void:
	var cost := rush_restock_cost()
	if cost <= 0 or money < cost:
		return
	money -= cost
	groceries_today += cost
	fill_pantry()
	_update_pantry()
	popup_text(Vector3(min_x + 1.5, 1.6, -6.3), tr("Restocked!"), Color("9be7a0"), 0.9)


## Four crates in the kitchen, one per ingredient group: full, then an empty crate when that
## group runs below a quarter, and gone when it is out.
var _pantry_props: Array = []
var _pantry_shown := ""


func _update_pantry() -> void:
	if room_root == null:
		return
	var key := ""
	var levels := {}
	for g in Kitchen.GROUPS:
		var f: float = float(stock.get(g, 0)) / maxf(group_cap(g), 1)
		levels[g] = 2 if f > 0.25 else (1 if f > 0.0 else 0)
		key += str(levels[g])
	if key == _pantry_shown and not _pantry_props.is_empty():
		return
	_pantry_shown = key
	for p in _pantry_props:
		if is_instance_valid(p):
			p.queue_free()
	_pantry_props.clear()
	var spots := [Vector3(min_x + 1.2, 0, -6.6), Vector3(min_x + 1.2, 0, -5.6), Vector3(10.8, 0, -5.4), Vector3(10.8, 0, -6.4)]
	if "bakery" in expansions:   # the fridges stand along the west wall, out of the Bakery door's way
		spots[0] = Vector3(min_x + 0.8, 0, -5.4)
		spots[1] = Vector3(min_x + 1.7, 0, -5.4)
	if "kitchen_wing" in expansions:   # keep the walk from the wing's door clear
		spots[2] = Vector3(8.6, 0, -5.5)
		spots[3] = Vector3(11.4, 0, -5.3)
	var i := 0
	for g in Kitchen.GROUPS:
		if levels[g] > 0:
			var n := make_model(Kitchen.GROUP_CRATE[g] if levels[g] == 2 else "crate")
			room_root.add_child(n)
			n.position = spots[i]
			n.rotation.y = PI / 2 if i < 2 else 0.0
			n.scale = Vector3.ONE * 0.7
			_pantry_props.append(n)
		i += 1


func cook_time(dish: String) -> float:
	var t: float = DISHES[dish].cook * pow(0.8, cook_level) * (0.88 if "prep" in upgrades else 1.0) \
		* (0.9 if "copper_cookware" in upgrades else 1.0)
	var k := Kitchen.kind(dish)
	for st in Kitchen.STATIONS:
		if st in upgrades and (Kitchen.STATIONS[st] == k or (st == "cold_prep" and k == "cold")):
			t *= [0.8, 0.7, 0.6][station_level(st) - 1]
	if "sous_chef" in upgrades:
		t *= 0.85
	if "prep_cook" in upgrades:
		t *= 0.9
	if kitchen_dirt > 0.6:
		t *= 1.0 + 0.3 * (kitchen_dirt - 0.6) / 0.4     # a messy kitchen slows everyone down
	return t * extras.cook_mult(dish)


## Pass tables for the current size (x of each), and the plate spots on them. Each wing adds
## two tables (four plate spots); plates already on the pass keep their spots.
func _pass_layout() -> Array:
	var wings := ["west_wing", "grand_hall"].filter(func(e): return e in expansions).size()
	var tables_x: Array = [-3.0, -1.0, 1.0, 3.0]
	for k in wings:
		tables_x.append(-5.0 - 4.0 * k)
		tables_x.append(-7.0 - 4.0 * k)
	pass_x = [-2.5, -1.5, -0.5, 0.5, 1.5, 2.5]
	for k in wings * 4:
		pass_x.append(-3.5 - k)
	if "kitchen_wing" in expansions:
		pass_x.append_array([9.9, 8.9])   # the wing cooks' end of the pass, just inside their door
	# Plate Shelf: a second, upper row of plate spots over the middle of the pass
	pass_shelf_from = pass_x.size()
	if "pass_shelf" in upgrades:
		pass_x.append_array(SHELF_X)
	while pass_used.size() < pass_x.size():
		pass_used.append(false)
	return tables_x


## "Pass full!": a chef has a finished dish and nowhere to put it. Checked live every frame, so
## the warning goes away as soon as a waiter takes a plate.
func pass_full() -> bool:
	return chefs.any(func(c): return c.state == "cooking" and c.cook_left <= 0.0 and c.fire == null)


## How far a chef reaches to put a plate down; the Plate Shelf only fills once the counter is busy.
func _pass_cost(i: int, near_x: float) -> float:
	return absf(pass_x[i] - near_x) + (6.0 if i >= pass_shelf_from else 0.0)


## Reserves the free plate spot nearest to `near_x` (the chef's stove), or -1 if the pass is full.
func reserve_pass_slot(near_x := 0.0) -> int:
	var best := -1
	for i in pass_x.size():
		if pass_x[i] > 8.0 and not nav.is_walkable(Vector3(pass_x[i], 0, PASS_Z + 1.3)):
			continue   # a waiter couldn't get there
		if i < pass_used.size() and not pass_used[i] and (best < 0 or _pass_cost(i, near_x) < _pass_cost(best, near_x)):
			best = i
	if best >= 0:
		pass_used[best] = true
	return best


## Recipe mastery: a dish cooked 150 times is mastered: +20% price and one star better
## (a popular dish takes about a week or two; balanced on a 30-day play test).
const MASTERY := 150
var dish_cooked := {}


func is_mastered(dish: String) -> bool:
	return int(dish_cooked.get(dish, 0)) >= MASTERY


## A chef finished a batch: count it for mastery and for the chef's day report.
func on_dishes_cooked(chef, dish: String, n: int, q: int) -> void:
	var before := is_mastered(dish)
	dish_cooked[dish] = int(dish_cooked.get(dish, 0)) + n
	chef.day_stats.cooked += n
	chef.day_stats.stars += q * n
	if not before and is_mastered(dish):
		event_banner(tr("Recipe mastered: %s! +20%% price and one star better") % tr(DISHES[dish].name))


## Plates waiting on the pass cool down: after 12 s (36 s under Heat Lamps) a dish loses a star.
func _cool_pass_plates() -> void:
	var limit := 36.0 if "heat_lamps" in upgrades else 12.0
	for it in pass_items:
		if not it.get("cooled", false) and _time - float(it.since) > limit and is_instance_valid(it.node):
			it.cooled = true
			it.quality = maxi(1, int(it.quality) - 1)
			popup_text(it.node.global_position + Vector3(0, 0.6, 0), tr("Cold!"), Color("9fd3ff"), 0.5)


## A steel shelf over the middle of the pass, on four thin legs, for six more plates.
func _make_pass_shelf() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var steel: StandardMaterial3D = Sarawak._col(Color("7d868c"), true, 0.35).duplicate()
	steel.metallic = 0.6
	var brass: StandardMaterial3D = Sarawak._col(Color("d9a441"), true, 0.3).duplicate()
	brass.metallic = 0.5
	var x0: float = SHELF_X.min() - 0.55
	var x1: float = SHELF_X.max() + 0.55
	var mid := (x0 + x1) * 0.5
	Sarawak._mesh(root, Sarawak._box(x1 - x0, 0.05, 0.5), steel, Vector3(mid, SHELF_Y - 0.03, PASS_Z - 0.05))
	Sarawak._mesh(root, Sarawak._box(x1 - x0, 0.08, 0.05), brass, Vector3(mid, SHELF_Y - 0.01, PASS_Z + 0.21))
	for x in [x0 + 0.05, mid, x1 - 0.05]:
		for z in [PASS_Z - 0.27, PASS_Z + 0.17]:
			Sarawak._mesh(root, Sarawak._cyl(0.025, 0.025, SHELF_Y - 1.0, 6), steel, Vector3(x, (SHELF_Y + 1.0) * 0.5 - 0.03, z))
	for mi in root.get_children():
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## Where a plate sits for a pass slot: on the counter, or up on the Plate Shelf.
func pass_spot(slot: int) -> Vector3:
	if slot >= pass_shelf_from and "pass_shelf" in upgrades:
		return Vector3(pass_x[slot], SHELF_Y, PASS_Z - 0.05)
	return Vector3(pass_x[slot], 1.0, PASS_Z)


func put_on_pass(plate: Node3D, order: Dictionary) -> void:
	add_child(plate)
	plate.position = pass_spot(order.slot)
	pass_items.append({"node": plate, "customer": order.customer, "slot": order.slot, "claimed": false,
		"quality": order.get("quality", 2), "since": _time, "flair": order.get("flair", false)})
	sfx_near("pass_ding", plate.global_position)


## The plates a free waiter should take: dishes for guests who left are cleared away; the most
## urgent plate goes first (in this waiter's part of the room when it's a close call), plus a
## second plate going to the same or a nearby table.
func claim_pass_items(waiter, max_n := 2) -> Array:
	for it in pass_items.duplicate():
		if not it.claimed and not (is_instance_valid(it.customer) and it.customer.state == "waiting_food"):
			it.node.queue_free()
			pass_used[it.slot] = false
			pass_items.erase(it)
	var best: Dictionary = {}
	var best_u := INF
	for it in pass_items:
		if it.claimed:
			continue
		var u: float = order_urgency(it.customer) + absf(service_x(it.customer.global_position) - waiter.home.x) * 0.015
		if u < best_u:
			best_u = u
			best = it
	if best.is_empty():
		return []
	best.claimed = true
	var out := [best]
	var reach := 5.0 if max_n <= 2 else 9.0
	for it in pass_items:
		if out.size() >= max_n:
			break
		if not it.claimed and it.customer.global_position.distance_to(best.customer.global_position) < reach:
			it.claimed = true
			out.append(it)
	return out


func take_from_pass(it: Dictionary) -> Node3D:
	pass_items.erase(it)
	pass_used[it.slot] = false
	return it.node


func patience_mult() -> float:
	var w: float = dining.weather_patience(weather.effect("patience")) if weather else 1.0
	return w / (1.0 + 0.05 * mini(ambience(), 40))


func queue_mult() -> float:
	var m := patience_mult()
	if "lounge" in upgrades:
		m *= 0.6
	if "host" in upgrades:
		m *= 0.7
	if waiters.any(func(w): return Staff.waiter_specialty(w.data) == "host"):
		m *= 0.8     # a host on the floor keeps the queue happy
	if has_cashier():
		m *= 0.8     # the cashier greets the queue
	return m


func hour() -> float:
	return OPEN_HOUR + day_clock / DAY_LENGTH * (CLOSE_HOUR - OPEN_HOUR)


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
		show_toast(tr("%s! More guests, and they pay +20%%") % tr(rush_name()))
		sfx("bell")
	_was_rush = rush


func _update_daylight() -> void:
	var h := hour()
	var night := night_amount()
	var golden := maxf(1.0 - absf(h - 7.3) / 1.4, 0.0) + maxf(1.0 - absf(h - 19.2) / 1.8, 0.0)
	golden = clampf(golden, 0.0, 1.0) * (1.0 - night * 0.6)
	# (the sun's direction follows the clock every frame in _move_sun)
	var day_sky := Color("9ccbe6").lerp(Color("f2b48c"), golden)
	env.background_color = day_sky.lerp(Color("1b2440"), night)
	# night: a softer, warmer dusk (lamplight) rather than deep blue, so the room stays easy to see
	env.ambient_light_color = Color("fff1dc").lerp(Color("c9b8c8"), night)
	env.ambient_light_energy = lerpf(0.45, 0.34, night)
	sun.light_color = Color("fff4e2").lerp(Color("ffb070"), golden).lerp(Color("b8c4f0"), night)
	sun.light_energy = lerpf(lerpf(0.85, 0.65, golden), 0.42, night)
	weather.apply_atmosphere(env, sun)
	if visuals and visuals.fill:
		visuals.fill.light_energy = lerpf(0.22, 0.08, night) * (1.0 - weather.effect("clouds") * 0.3)
		visuals.fill.light_color = Color("a9c4ff").lerp(Color("6f7fb8"), night)
	if _power_dim > 0.0:
		# power cut: a steady dim (kitchen lights out), faded in and out over about a second
		env.ambient_light_energy *= lerpf(1.0, 0.55, _power_dim)
		sun.light_energy *= lerpf(1.0, 0.7, _power_dim)
	var glow := clampf(night * 1.15 + golden * 0.25 + weather.effect("clouds") * 0.2, 0.0, 1.0)
	for g in _glows:
		if g.get("fire", false):
			# a gentle, slow flicker (a fast one lit the whole room like a strobe)
			g.light.light_energy = g.max * (0.92 + 0.08 * sin(_time * 2.6 + g.phase))
		elif g.has("light"):
			if is_instance_valid(g.light):
				g.light.light_energy = g.max * glow
		elif g.get("steady", false):
			g.material.emission_energy_multiplier = g.max * maxf(glow, 0.25)
		else:
			g.material.emission_energy_multiplier = g.max * (0.1 + 0.9 * glow)   # steady: pulsing lamps looked like flicker


# ======================================================= level, goals, achievements
func xp_needed(l: int) -> int:
	return int(80 * pow(l, 1.45))


func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_needed(level):
		xp -= xp_needed(level)
		level += 1
		var new_items := Catalog.ITEMS.keys().filter(func(id): return Catalog.ITEMS[id].level == level).size()
		var reward := 40 * level
		money += reward
		event_banner(tr("Restaurant level %d!  +$%d%s") % [level, reward, (tr("   %d new items to build") % new_items) if new_items > 0 else ""])
		sfx("register")
		if build and build.active:
			build._fill_cards()


func goal_progress(kind: String) -> float:
	match kind:
		"served": return served_total
		"tables": return tables.size()
		"decor": return placed.size() - tables.size()
		"day_earn": return today.revenue + today.tips
		"vips": return vips_total
		"dishes": return unlocked.size()
		"chefs": return chefs.size()
		"rating": return snappedf(rating, 0.01)
		"staff_level": return (chefs + waiters).map(func(x): return x.level).max() if not (chefs + waiters).is_empty() else 0
		"guestbook": return guestbook.size()
		"level": return level
		"expansion": return expansions.size()
		"style": return style_points().values().max()
	return 0.0


func _check_goals() -> void:
	var g: Dictionary = Goals.goal(goal_index)
	if goal_progress(g.kind) < g.target:
		return
	money += g.reward
	goal_index += 1
	add_xp(25)
	show_toast(tr("Goal complete: %s   +$%d") % [Goals.text(g), g.reward])
	sfx("register")
	_bounce_money()
	_save_game()


func _achievement_met(id: String) -> bool:
	var pts := style_points()
	match id:
		"first_table": return stats.tables_placed >= 1
		"decorator": return stats.placed >= 10
		"designer": return stats.placed >= 30
		"collector": return items_seen.size() >= 20
		"zen": return pts.japanese >= 12
		"belle_epoque": return pts.oldstyle >= 12
		"bella_italia": return pts.italian >= 12
		"tres_chic": return pts.french >= 12
		"selamat_datang": return pts.sarawak >= 12
		"fusion": return pts.japanese >= 4 and pts.oldstyle >= 4 and pts.italian >= 4 and pts.french >= 4
		"west_wing", "grand_hall", "terrace": return id in expansions
		"full_house": return customers.filter(func(c): return is_instance_valid(c) and c.state in ["ordering", "waiting_food", "eating", "done"]).size() >= 16
		"night_owl": return stats.night_guests >= 30
		"storm_chaser": return stats.storm_guests >= 20
		"snowed_in": return weather.weather == "Snow" and today.revenue + today.tips >= 600
		"vip_host": return vips_total >= 10
		"critics_choice": return stats.critic_raves >= 1
		"speedy": return stats.fast_parties >= 25
		"menu_master": return unlocked.size() >= menu_size()
		"level10": return level >= 10
		"level20": return level >= 20
		"guestbook_half": return guestbook.size() >= 38
		"five_stars": return rating >= 4.9
		"signature_dish": return dish_cooked.keys().any(func(d): return is_mastered(d))
		"top_station": return Kitchen.STATIONS.keys().any(func(st): return station_level(st) >= STATION_MAX)
		"full_brigade": return chefs.size() >= 8
		"kitchen_crew": return HELPER_WAGES.keys().all(func(id): return id in upgrades)
	return false


func _check_achievements() -> void:
	for a in Catalog.ACHIEVEMENTS:
		if achievements.has(a.id) or not _achievement_met(a.id):
			continue
		achievements[a.id] = true
		money += a.money
		add_xp(40)
		event_banner(tr("Achievement unlocked: %s!  +$%d") % [tr(a.name), a.money])


## How guests rate a visit: each part scored 1-5, and the star rating is the weighted mix
## (food 30%, service 45%, ambience 15%, style 10%), so the Reviews page always adds up.
const REVIEW_WEIGHTS := {"Food": 0.30, "Service": 0.45, "Ambience": 0.15, "Style": 0.10}
const FOOD_SCORE := [2.5, 4.0, 5.0]   # 1, 2 and 3-star dishes


## Patience left when the meal ends -> service score: 5 stars needs really quick service (~90%
## patience left), half is 3.25 (tuned on a 20-day play test so the stars don't sit at 5.0).
func service_score(patience: float) -> float:
	return clampf(1.0 + 4.5 * patience, 1.0, 5.0)


func ambience_score() -> float:
	return 2.5 + 2.5 * (1.0 - exp(-float(ambience()) / 25.0))     # plain room ~2.7, 25 ambience ~4.1, 60+ ~4.8


func style_score() -> float:
	var pts := float(style_points().values().max())
	return 2.0 + 3.0 * (1.0 - exp(-pts / 8.0))                       # 6 points ~3.6, 12+ ~4.3


const REVIEW_RATE := 0.08     # how much one guest's review moves the running averages

## One guest's review of their visit: their dish (Food) and how fast they were served (Service).
## Ambience and Style are the room as it is now. VIPs' opinions count double.
func guest_review(m, vip := false) -> void:
	var k := REVIEW_RATE * (2.0 if vip else 1.0)
	food_review = lerpf(food_review, FOOD_SCORE[clampi(m.quality, 1, 3) - 1], k)
	service_ema = lerpf(service_ema, clampf(m.patience + (0.02 if "restrooms" in upgrades else 0.0), 0.0, 1.0), k)
	update_rating()


## Guests who walked out give the service the lowest score (half as harsh if never seated).
func walkout_review(p: Party, never_seated: bool) -> void:
	var k := REVIEW_RATE * (2.0 if p.vip else 1.0) * (0.5 if never_seated else 1.0)
	for i in p.size():
		service_ema = lerpf(service_ema, 0.0, k)
	update_rating()


## News & events (critics, inspections): a bonus or penalty on top of the reviews that fades
## as new guests come (5% per party) and overnight (by half).
var buzz := 0.0


func add_buzz(amount: float) -> void:
	buzz = clampf(buzz + amount, -1.0, 1.0)
	update_rating()


## The star rating is always the reviews' weighted mix plus the news & events bonus.
func update_rating() -> void:
	rating = clampf(review_mix() + buzz, 1.0, 5.0)


## The star rating the four reviews add up to.
func review_mix() -> float:
	var rv := reviews()
	var total := 0.0
	for k in rv:
		total += float(rv[k]) * float(REVIEW_WEIGHTS[k])
	return total


## Review scores (1-5) shown in the Achievements book: the average of what guests said lately.
func reviews() -> Dictionary:
	return {
		"Food": food_review,
		"Service": service_score(service_ema),
		"Ambience": ambience_score(),
		"Style": style_score(),
	}


# ============================================================ day & costs
## Rent grows with the restaurant: tables, expansions, and upkeep of 2% of the furniture's value.
func rent() -> int:
	var exp_rent := 0
	for x in Catalog.EXPANSIONS:
		var e := exp_info(x)
		if e.id in expansions and e.id != "franchise":
			exp_rent += int(e.cost * 0.01) if e.get("free", false) else 200
	return 40 + 12 * tables.size() + exp_rent + upkeep()


func upkeep() -> int:
	var value := 0
	for r in placed:
		value += int(Catalog.item(r.id).get("cost", 0))
	return int(value * 0.02)


## Trained staff earn more: +25% per level.
func wages() -> int:
	var total := 0.0
	for c in chefs:
		total += 20.0 * (1.0 + 0.25 * (c.level - 1))
	for w in waiters:
		total += 15.0 * (1.0 + 0.25 * (w.level - 1))
	for id in HELPER_WAGES:
		if id in upgrades:
			total += HELPER_WAGES[id]
	total += RUNNER_WAGE * runners.size()
	total += CLEANER_WAGE * cleaners_hired + CASHIER_WAGE * cashiers.size()
	total += dining.wages() + extras.wages()
	return int(total)


## Kitchen staff hired from Upgrades > Kitchen staff, and what they earn a day.
const HELPER_WAGES := {"kitchen_porter": 15, "prep_cook": 20, "sous_chef": 30}
const RUNNER_WAGE := 25          # each Food Runner, a day
var helpers: Array = []
var kitchen_panels: KitchenPanels


func _end_day() -> void:
	buzz *= 0.5   # yesterday's news fades
	update_rating()
	clear_guests()   # closing time: everyone goes home; tomorrow starts with fresh guests
	# groceries: the pantry is refilled overnight at the normal price
	var delivery := groceries_cost()
	fill_pantry()
	kitchen_dirt *= 0.3   # the night cleaners give it a good scrub
	roll_market()
	_update_pantry()
	var groceries := delivery + groceries_today
	groceries_today = 0
	_last_groceries = groceries
	var costs := rent() + wages() + delivery
	money -= costs
	_extra_lines = extras.end_of_day() + beach_biz.end_of_day()
	challenges.on_day_end()
	var net: int = today.revenue + today.tips + int(today.get("other", 0)) - costs
	sfx("register")
	debt_days = debt_days + 1 if money < 0 else 0
	if debt_days >= BANKRUPT_DAYS and not demo:
		_show_bankrupt()
		return
	var old_season := weather.season()
	_show_summary(costs, net)
	day += 1
	for st in chefs + waiters + runners + bussers + cashiers:
		st.rest_overnight()
	weather.begin_day()
	_reset_today()
	challenges.check_week()
	_save_game()
	if weather.season() != old_season:
		_pending_banner = tr("%s has arrived! %s") % [tr(weather.season()), tr({"Spring": "Blossoms and spring showers.",
			"Summer": "Long sunny days and the odd thunderstorm.", "Autumn": "Falling leaves, rain and misty mornings.",
			"Winter": "Snow is falling. Guests crave hot dishes."}[weather.season()])]


func _summary_box() -> VBoxContainer:
	get_tree().paused = true
	for c in summary.get_children():
		summary.remove_child(c)
		c.queue_free()   # deferred: the pressed button may still be emitting its signal
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	summary.add_child(vb)
	return vb


func _show_summary_panel() -> void:
	summary.visible = true
	summary.modulate.a = 0.0
	visuals.dim(true)
	# measured a frame later, once the labels have their real sizes, so the card hugs its content
	await get_tree().process_frame
	if not summary.visible:
		return
	summary.offset_left = 0
	summary.offset_right = 0
	summary.offset_top = 0
	summary.offset_bottom = 0
	summary.reset_size()
	var sz := summary.get_combined_minimum_size()
	summary.offset_left = -sz.x * 0.5
	summary.offset_right = sz.x * 0.5
	summary.offset_top = -sz.y * 0.5
	summary.offset_bottom = sz.y * 0.5
	# never taller or wider than the screen: shrink the whole card to fit (small phones, big kitchens)
	var room := get_viewport().get_visible_rect().size
	var fit := minf(1.0, minf(room.y * 0.94 / maxf(sz.y, 1.0), room.x * 0.96 / maxf(sz.x, 1.0)))
	Visuals.pop_in(summary, Vector2.ONE * fit, 0.3)


func _show_summary(costs: int, net: int) -> void:
	var vb := _summary_box()
	var title := _label(tr("Day %d complete") % day, 30, Color("ffd34d"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 36)
	vb.add_child(cols)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 2)
	cols.add_child(grid)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 4)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rows := [
		[tr("Guests served"), str(today.served)], [tr("Guests lost"), str(today.lost)], [tr("VIP parties"), str(today.vips)],
		[tr("Food sales"), "$%d" % today.revenue], [tr("Tips"), "$%d" % today.tips],
		[tr("Rent & upkeep"), "-$%d" % rent()], [tr("Staff wages"), "-$%d" % wages()], [tr("Groceries"), "-$%d" % _last_groceries],
		[tr("Rating"), "%.1f  ->  %.1f" % [today.rating_start, rating]], [tr("Weather"), weather.icon_text()],
	]
	# the dining-room upgrades' share of the day (only when there was some)
	if int(today.get("takeaway", 0)) + int(today.get("delivery", 0)) > 0:
		rows.insert(3, [tr("Takeaway / delivery"), "%d / %d" % [int(today.get("takeaway", 0)), int(today.get("delivery", 0))]])
	if int(today.get("bar", 0)) > 0:
		rows.insert(rows.size() - 5, [tr("Bar drinks"), "$%d" % int(today.bar)])
	if int(today.get("other", 0)) > 0:
		rows.insert(rows.size() - 5, [tr("Other income"), "$%d" % int(today.other)])
	for ln in _extra_lines:
		rows.insert(rows.size() - 5, ["  " + str(ln[0]), str(ln[1])])
	var mp: String = extras.michelin_progress()
	if mp != "":
		rows.append([tr("Michelin"), mp.get_slice(": ", 1)])
	for r in rows:
		grid.add_child(_label(r[0], 16, Color("f3e6d3")))
		var v := _label(r[1], 16, Color("ff8a7a") if r[1].begins_with("-") else Color("ffffff"))
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(v)
	# the day's highlights: best dish, top chef, top server, a record day
	var lines: Array = []
	var best_d := ""
	for dsh in today_dishes:
		if best_d == "" or today_dishes[dsh][0] > today_dishes[best_d][0]:
			best_d = dsh
	if best_d != "":
		var bd: Array = today_dishes[best_d]
		lines.append(tr("Best dish: %s  x%d  (avg %.1f stars)") % [tr(DISHES[best_d].name), bd[0], float(bd[1]) / bd[0]])
	var top_chef = null
	for c in chefs:
		if c.day_stats.cooked > 0 and (top_chef == null or c.day_stats.cooked > top_chef.day_stats.cooked):
			top_chef = c
	if top_chef:
		lines.append(tr("Top chef: %s  (%d dishes)") % [top_chef.display_name(), top_chef.day_stats.cooked])
	var top_server = null
	for w in waiters:
		if w.tips_today > 0 and (top_server == null or w.tips_today > top_server.tips_today):
			top_server = w
	if top_server:
		lines.append(tr("Top server: %s  ($%d tips)") % [top_server.display_name(), top_server.tips_today])
	var takings: int = today.revenue + today.tips
	if takings > int(stats.get("best_day", 0)):
		if int(stats.get("best_day", 0)) > 0:
			lines.append(tr("New record day: $%d!") % takings)
		stats["best_day"] = takings
	if not lines.is_empty():
		var hl_head := _label(tr("Highlights"), 16, UI_ACCENT)
		side.add_child(hl_head)
		for ln in lines:
			var hl := _label("★  " + ln, 15, Color("ffd34d") if ln.begins_with(tr("New record day: $%d!").get_slice("$", 0)) else UI_TEXT)
			side.add_child(hl)
	# the kitchen's day: each chef's dishes, average stars and mishaps
	# only the busiest few chefs, so a big brigade doesn't push the card off the screen
	var cooks := chefs.filter(func(c): return c.day_stats.cooked > 0 or c.day_stats.fires > 0)
	cooks.sort_custom(func(a, b): return a.day_stats.cooked > b.day_stats.cooked)
	const KITCHEN_ROWS := 5
	var rest := cooks.slice(KITCHEN_ROWS)
	cooks = cooks.slice(0, KITCHEN_ROWS)
	if not cooks.is_empty():
		var kh := _label(tr("Kitchen"), 16, UI_ACCENT)
		side.add_child(kh)
		var kg := GridContainer.new()
		kg.columns = 2
		kg.add_theme_constant_override("h_separation", 20)
		kg.add_theme_constant_override("v_separation", 0)
		side.add_child(kg)
		for c in cooks:
			kg.add_child(_label(c.display_name(), 14, UI_TEXT))
			var line := tr("%d dishes   avg %.1f stars") % [c.day_stats.cooked, float(c.day_stats.stars) / maxf(c.day_stats.cooked, 1)]
			if c.day_stats.fires > 0:
				line += "   " + tr("%d fires") % c.day_stats.fires
			if c.day_stats.burnt > 0:
				line += "   " + tr("%d burnt") % c.day_stats.burnt
			var v := _label(line, 14, UI_MUTED)
			v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			kg.add_child(v)
		if not rest.is_empty():
			var more := 0
			for c in rest:
				more += c.day_stats.cooked
			side.add_child(_label(tr("+ %d more chefs: %d dishes") % [rest.size(), more], 14, UI_MUTED))
	if side.get_child_count() > 0:
		cols.add_child(side)
	else:
		side.free()
	var fc := weather.season_for_day(day + 1)
	var forecast := _label(tr("Tomorrow: %s, %s (%s)") % [tr(fc), tr(weather.tomorrow).to_lower(), tr(weather.EFFECTS[weather.tomorrow].text)], 15, Color("bfe3ff"))
	forecast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(forecast)
	var net_l := _label(tr("Profit today:  %s$%d") % ["-" if net < 0 else "+", absi(net)], 24, Color("7be07f") if net >= 0 else Color("ff6a5a"))
	net_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(net_l)
	if money < 0:
		var warn := _label(tr("You're in debt (day %d of %d)! Get back above $0, or the bank closes your restaurant.") % [debt_days, BANKRUPT_DAYS], 15, Color("ff9a8a"))
		warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(warn)
	var btn := _button(tr("Open for Day %d") % (day + 1), Vector2(260, 48))
	btn.pressed.connect(_close_summary)
	var center := CenterContainer.new()
	center.add_child(btn)
	vb.add_child(center)
	_show_summary_panel()
	if demo:
		get_tree().create_timer(3.5, true).timeout.connect(_close_summary)


func _show_bankrupt() -> void:
	var vb := _summary_box()
	var t := _label(tr("BANKRUPT"), 36, Color("ff6a5a"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var body := _label(tr("Three days in debt: the bank has taken over.\nYou keep your Guestbook, achievements and restaurant level,\nbut start again in a small dining room."), 17, Color("f3e6d3"))
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(body)
	var btn := _button(tr("Start again"), Vector2(280, 50))
	btn.pressed.connect(_restart_after_bankruptcy)
	var center := CenterContainer.new()
	center.add_child(btn)
	vb.add_child(center)
	_show_summary_panel()


func _restart_after_bankruptcy() -> void:
	var keep := {"version": SAVE_VERSION, "fresh_start": true, "money": 200, "rating": 3.0, "day": 1,
		"guestbook": guestbook.keys(), "staff_hired": staff_hired.keys(), "achievements": achievements.keys(),
		"level": level, "xp": xp, "items_seen": items_seen.keys(), "goal_index": goal_index, "vips_total": vips_total,
		"served_total": served_total, "name": restaurant_name, "stats": stats}
	_write_save(keep)
	Engine.set_meta("skip_title", true)
	get_tree().paused = false
	get_tree().reload_current_scene()


func _close_summary() -> void:
	if not summary.visible:
		return
	Visuals.pop_out(summary)
	visuals.dim(false)
	get_tree().paused = false
	if _pending_banner != "":
		event_banner(_pending_banner)
		_pending_banner = ""
		return
	extras.show_offer()
	if _pending_booking_note != "":
		show_toast(_pending_booking_note, 4.5)
		_pending_booking_note = ""
		return
	show_toast(tr("Day %d - %s is open!") % [day, shown_name()])


# ================================================================ upgrades
## Cooking stations (wok, steamer, grill, cold prep, stone oven) have levels 1-3: each level cooks
## that kind of dish faster (20 / 30 / 40%), and level 3 adds a star.
const STATION_MAX := 3
var upgrade_levels := {}


func station_level(id: String) -> int:
	return int(upgrade_levels.get(id, 1)) if id in upgrades else 0


## Upgrades bought again to level them up (cooking stations, restaurant rank, comfy seating).
func is_leveled(id: String) -> bool:
	return id in Kitchen.STATIONS or Catalog.UPGRADES[id].has("level_costs")


func next_level_cost(id: String) -> int:
	var u: Dictionary = Catalog.UPGRADES[id]
	if u.has("level_costs"):
		return int(u.level_costs[clampi(station_level(id), 0, 2)])
	return int(u.cost * [1.0, 2.5, 5.0][clampi(station_level(id), 0, 2)])


func next_level_needs(id: String) -> int:
	var u: Dictionary = Catalog.UPGRADES[id]
	if u.has("level_needs"):
		return int(u.level_needs[clampi(station_level(id), 0, 2)])
	return int(u.level) + 3 * station_level(id)


## Upgrades that need something else first (Valet Parking: the Car Park; the Michelin challenge:
## Grand Restaurant rank).
func upgrade_unlocked(id: String) -> bool:
	var u: Dictionary = Catalog.UPGRADES[id]
	if u.has("needs_exp") and not u.needs_exp in expansions:
		return false
	if u.has("needs_rank") and station_level("restaurant_rank") < int(u.needs_rank):
		return false
	if u.has("needs_up") and not u.needs_up in upgrades:
		return false
	if u.get("seaside", false) and not seaside():
		return false    # beach upgrades: only at the Seaside Cafe
	return true


func buy_upgrade(id: String) -> void:
	var u: Dictionary = up_info(id)
	if is_leveled(id) and id in upgrades:
		var lv := station_level(id)
		if lv >= STATION_MAX or money < next_level_cost(id) or level < next_level_needs(id):
			return
		money -= next_level_cost(id)
		upgrade_levels[id] = lv + 1
		_build_upgrade(id)
		add_xp(15)
		show_toast(tr("%s: level %d") % [tr(u.name), lv + 1])
		sfx("coin")
		_save_game()
		return
	if id in upgrades or money < u.cost or level < u.level or not upgrade_unlocked(id):
		return
	money -= u.cost
	upgrades.append(id)
	_build_upgrade(id)
	match id:
		"catering":     # the first offer comes straight away (if there's time left today)
			if extras.contract.is_empty() and hour() < 15.0:
				extras.new_day()
				extras.show_offer()
		"michelin_challenge":
			extras.start_michelin()
		"head_waiter":
			for w in waiters:
				w._apply_level()
	add_xp(15)
	show_toast(tr("Upgrade: ") + tr(u.name))
	sfx("coin")
	_save_game()


func _clear_upgrade(id: String) -> void:
	for n in upgrade_nodes.get(id, []):
		if is_instance_valid(n):
			n.queue_free()
	upgrade_nodes[id] = []


func _build_upgrade(id: String) -> void:
	_clear_upgrade(id)
	var nodes: Array = []
	match id:
		"vases":
			_rebuild_table_vases()
			return
		"planters", "lounge", "fairy_lights":
			nodes = Decor.build(self, id, _glows)
		"awning":
			_awning_style = dominant_style()
			nodes = Decor.build(self, "awning", _glows)
		"host":
			nodes = [_upgrade_model("shared_host_stand", Vector3(10.9, 0, 6.3), -PI / 2)]
		"music":
			nodes = [_upgrade_model("shared_jukebox", Vector3(11.0, 0, 9.0), -PI / 2)]
		"dishwasher":
			nodes = [_upgrade_model("shared_dishwasher", Vector3(7.6, 0, -9.2), 0.0)]
		"espresso":
			var m := _upgrade_model("shared_espresso_machine", Vector3(7.0, 1.0, PASS_Z), 0.0)
			var st := Art.steam(m, Vector3(0.15, 0.6, 0.1))
			st.emitting = true
			nodes = [m]
		"prep":   # against the east wall when the Kitchen Wing's door needs the corner clear
			nodes = [_upgrade_model("shared_prep_station", Vector3(11.2, 0, -6.4) if "kitchen_wing" in expansions else Vector3(10.3, 0, -6.9), -PI / 2)]
		"busser":
			if bussers.is_empty():
				_hire_busser()
		"busser2":
			if bussers.size() < 2:
				_hire_busser(Vector3(-4.6, 0, PASS_Z + 1.3))
		"food_runner":
			if runners.is_empty():
				_hire_runner(Vector3(-1.6, 0, PASS_Z + 1.3))
		"food_runner2":
			if runners.size() < 2:
				_hire_runner(Vector3(1.6, 0, PASS_Z + 1.3))
		"wok", "steamer", "charcoal_grill", "stone_oven", "cold_prep":
			nodes = _build_station(id)
		"extractor_hood":
			for i in stove_nodes:
				var hood := make_model("extractorhood")
				add_child(hood)
				# shorter than the model (it would hide the back wall), hanging just over the stove
				hood.scale = Vector3(0.9, 0.55, 0.8)
				hood.position = Vector3(stove_pos(i), 1.05, STOVE_Z - 0.95)
				nodes.append(hood)
		"ice_cream_cart", "beach_bar", "surf_rental", "sunset_happy_hour", "lifeguard", "sandcastle_contest", "vip_cabanas":
			nodes = beach_biz.build(id)
		"pass_shelf":
			_pass_layout()
			nodes = [_make_pass_shelf()]
		"heat_lamps":
			# a warm lamp bar over the pass
			var x0: float = pass_x.min() - 0.6
			var x1: float = pass_x.max() + 0.6
			var bar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(x1 - x0, 0.05, 0.12)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("8a7d70")
			mat.metallic = 0.6
			bm.material = mat
			bar.mesh = bm
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(bar)
			bar.position = Vector3((x0 + x1) * 0.5, 2.15, PASS_Z)
			nodes.append(bar)
			var glow_mat := StandardMaterial3D.new()
			glow_mat.albedo_color = Color("ffb46a")
			glow_mat.emission_enabled = true
			glow_mat.emission = Color("ff9a3a")
			glow_mat.emission_energy_multiplier = 2.0
			var x := x0 + 0.5
			while x < x1:
				var bulb := MeshInstance3D.new()
				var sm := CylinderMesh.new()
				sm.top_radius = 0.06
				sm.bottom_radius = 0.2
				sm.height = 0.18
				sm.material = glow_mat
				bulb.mesh = sm
				bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(bulb)
				bulb.position = Vector3(x, 2.02, PASS_Z)
				nodes.append(bulb)
				x += 1.0
			var light := OmniLight3D.new()
			light.light_color = Color("ffa860")
			light.light_energy = 0.9
			light.omni_range = maxf((x1 - x0) * 0.6, 3.0)
			add_child(light)
			light.position = Vector3((x0 + x1) * 0.5, 1.8, PASS_Z)
			nodes.append(light)
		"walk_in_fridge":
			nodes = [_upgrade_model_rb("fridge_B", Vector3(min_x + (0.8 if "bakery" in expansions else 1.7), 0, -6.6), PI / 2, 0.8)]
		"sprinkler":
			# a fire extinguisher on the wall and sprinkler heads over the stoves
			var ext := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.13
			cm.bottom_radius = 0.13
			cm.height = 0.55
			var red := StandardMaterial3D.new()
			red.albedo_color = Color("d6332a")
			cm.material = red
			ext.mesh = cm
			add_child(ext)
			ext.position = Vector3(min_x + 3.1, 1.2, -9.35)
			nodes = [ext]
		"kitchen_porter", "prep_cook", "sous_chef":
			_hire_helper(id)
		"qr_menus", "restaurant_rank":
			dining.rebuild_table_extras()
		"queue_benches", "generator", "herb_garden", "valet", "seasonal_decor", "dessert_case", "food_truck", \
				"gift_shop", "break_room", "head_waiter":
			extras.build(id)
		"loyalty_cards", "catering", "michelin_challenge":
			pass
		"reservations":
			if dining.bookings.is_empty():
				dining.new_day()
				if _pending_booking_note != "":
					show_toast(_pending_booking_note, 4.0)
					_pending_booking_note = ""
		_:
			nodes = dining.build(id)
	upgrade_nodes[id] = nodes
	for n in nodes:
		if n is Node3D:
			_pop_in(n)


## Kitchen station upgrades stand in the gaps between the stoves along the back wall (the cold
## prep board sits on the counter at the left end of the pass).
func _build_station(id: String) -> Array:
	var root := Node3D.new()
	add_child(root)
	var rb := func(m: String, pos: Vector3, sc := 1.0) -> Node3D:
		var n := make_model(m)
		root.add_child(n)
		n.position = pos
		n.scale = Vector3.ONE * sc
		return n
	match id:
		"wok":
			root.position = Vector3(station_x("wok"), 0, STOVE_Z)
			rb.call("stove_single", Vector3.ZERO, 0.95)
			var pan: Node3D = rb.call("pan_006", Vector3(0.2, 1.15, 0.2), 1.3)
			pan.rotation.y = 0.6
			Art.steam(pan, Vector3(0, 0.3, 0)).emitting = true
		"steamer":
			root.position = Vector3(station_x("steamer"), 0, STOVE_Z)
			rb.call("kitchencounter_straight_B", Vector3.ZERO, 0.95)
			var pot: Node3D = rb.call("pot_large", Vector3(0, 0.95, 0), 0.55)
			Art.steam(pot, Vector3(0, 0.8, 0)).emitting = true
		"charcoal_grill":
			root.position = Vector3(station_x("charcoal_grill"), 0, STOVE_Z)
			rb.call("stove_single", Vector3.ZERO, 0.95)
			rb.call("food_ingredient_steak", Vector3(-0.2, 1.17, 0.15), 0.45)
			var glow := OmniLight3D.new()
			glow.light_color = Color("ff7a3a")
			glow.light_energy = 0.8
			glow.omni_range = 1.8
			glow.position = Vector3(0, 1.4, 0.3)
			root.add_child(glow)
		"stone_oven":
			root.position = Vector3(station_x("stone_oven"), 0, STOVE_Z)
			rb.call("oven", Vector3.ZERO, 0.95)
			if is_instance_valid(_towelrail):
				_towelrail.visible = false
		"cold_prep":
			root.position = Vector3(min_x + 3.0, 1.0, PASS_Z)
			var board: Node3D = rb.call("cuttingboard", Vector3.ZERO, 0.6)
			board.rotation.y = 0.3
			rb.call("food_ingredient_lettuce", Vector3(-0.2, 0.08, 0), 0.5)
			rb.call("knife", Vector3(0.3, 0.1, 0.1), 0.8)
	return [root]


func _upgrade_model_rb(model: String, pos: Vector3, yaw: float, sc: float) -> Node3D:
	var n := make_model(model)
	add_child(n)
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * maxf(sc, 0.001)
	n.visible = sc > 0.0
	return n


## Kitchen staff (Upgrades > Kitchen staff): a porter at the sink, a prep cook at the counter by the
## pass, and a sous chef who goes to help whichever chef is busiest.
func _hire_helper(id: String) -> void:
	for h in helpers:
		if is_instance_valid(h) and h.helper_kind == id:
			return
	var pool: String = "waitstaff" if id == "kitchen_porter" else "chefs"
	var entry: Dictionary = factory.pick_entry(pool, false, _staff_ids(chefs + waiters + helpers))
	var spot: Vector3 = {"kitchen_porter": porter_spot(), "prep_cook": Vector3(min_x + 3.0, 0, PASS_Z - 1.25),
		"sous_chef": Vector3(0.0, 0, STOVE_Z + 2.6)}[id]
	var h := Staff.new()
	h.helper_kind = id
	add_child(h)
	h.begin(self, "helper", spot, entry)
	helpers.append(h)


## Where the kitchen porter washes up: at the sink, which moves into the Kitchen Wing.
func porter_spot() -> Vector3:
	return Vector3(10.4, 0, -13.6) if "kitchen_wing" in expansions else Vector3(9.6, 0, -7.75)


func _upgrade_model(id: String, pos: Vector3, yaw: float) -> Node3D:
	var n := Art.model(id)
	add_child(n)
	n.position = pos
	n.rotation.y = yaw
	if pos.y < 0.1:
		visuals.contact_shadow(n, Vector2(1.3, 1.3))
	return n


func _rebuild_table_vases() -> void:
	if dining:
		dining.rebuild_table_extras()
	_clear_upgrade("vases")
	if not "vases" in upgrades:
		return
	var nodes: Array = []
	for t in tables:
		if t.rec.id == "shared_parasol_table":
			continue
		nodes.append_array(Decor.build_for_table(self, "vases", t))
	upgrade_nodes["vases"] = nodes


func _update_awning_style() -> void:
	if neighborhood:
		neighborhood.set_parasol_theme(dominant_style())
	if not "awning" in upgrades or _awning_style == dominant_style():
		return
	_build_upgrade("awning")


func buy_expansion(index: int) -> void:
	var e: Dictionary = exp_info(Catalog.EXPANSIONS[index])
	if not expansion_available(index) or money < e.cost:
		return
	money -= e.cost
	var old_caps := {}
	for g in Kitchen.GROUPS:
		old_caps[g] = group_cap(g)
	expansions.append(e.id)
	for g in Kitchen.GROUPS:   # the bigger pantry comes stocked
		stock[g] = stock.get(g, 0) + group_cap(g) - old_caps[g]
	min_x = minf(min_x, e.get("min_x", min_x))
	sfx("register")
	# a soft fade while the builders knock through the wall
	visuals.transition(func():
		if e.get("free", false):
			_open_area(e.id)
		else:
			_rebuild_room()
		_refresh_layout()
		for u in ["fairy_lights", "planters", "heat_lamps", "pass_shelf"]:
			if u in upgrades:
				_build_upgrade(u)   # (the pass is longer now)
		add_xp(100)
		if e.id == "franchise":
			_update_floors_button()
			event_banner(tr("Your second restaurant is ready! Tap the Restaurants button to go there and start it from scratch."))
			return
		event_banner(tr("%s is open! More room to build and decorate.") % tr(e.name) if e.id in AREA_ROOMS
			else tr("%s is open!") % tr(e.name))
		_update_floors_button()
		_save_game())


## Expansions with room for tables (the rest are rooms out back or across town).
const AREA_ROOMS := ["west_wing", "grand_hall", "terrace", "sidewalk_cafe", "east_wing", "hawker", "rooftop", "private_rooms", "pier"]


## Can this expansion be bought now (level reached, and what it needs is there)?
func expansion_available(index: int) -> bool:
	var e: Dictionary = exp_info(Catalog.EXPANSIONS[index])
	if e.id in expansions or level < e.level or (e.id == "franchise" and slot == 1):
		return false
	if e.get("seaside", false) and not seaside():
		return false    # the Pier: only at the Seaside Cafe
	if e.get("free", false):
		return not e.has("needs_upgrade") or e.needs_upgrade in upgrades
	if e.id == "terrace":
		return "grand_hall" in expansions
	return index == 0 or Catalog.EXPANSIONS[index - 1].id in expansions


## Builds a newly bought area, and gives the private rooms their (fixed) banquet tables.
func _open_area(id: String) -> void:
	if id in ["sidewalk_cafe", "east_wing", "rooftop", "private_rooms", "basement", "hawker", "pier"]:
		zones.build(id)
	else:
		extras.build(id)
	if id in ["kitchen_wing", "bakery"]:
		_rebuild_room()   # knock a doorway through the kitchen's back wall
		for u in ["prep", "walk_in_fridge", "heat_lamps", "pass_shelf"]:
			if u in upgrades:
				_build_upgrade(u)
	if id == "private_rooms":
		for t in PRIVATE_TABLES:
			_spawn_record(_add_record(t[0], t[1], 0))
	_rebuild_camera_home()
	if id in Zones.FLOORS:
		zones.show_floor(id)
	else:
		# show off the new area
		var at := {"sidewalk_cafe": Zones.CAFE, "east_wing": Zones.EAST_WING, "hawker": Zones.HAWKER,
			"car_park": extras.car_park(), "bakery": extras.bakery_rect(), "kitchen_wing": Extras.WING}
		if at.has(id):
			var c: Vector2 = at[id].get_center()
			camera._target_focus = Vector3(c.x, 0, c.y)


## Table sets in the two private dining rooms.
const PRIVATE_TABLES := [["oldstyle_banquet_table", Vector3(305.0, 0, 2.2)], ["oldstyle_banquet_table", Vector3(312.0, 0, 2.2)]]


## The Floors button (top right): cycles the camera between the restaurant and the extra floors.
func _update_floors_button() -> void:
	if floors_button:
		floors_button.visible = zones.any_floor()
	if restaurants_button:
		restaurants_button.visible = has_second_restaurant() and not demo


## The camera's home view, also widened to the east plot when the cafe or East Wing is built.
func _rebuild_camera_home() -> void:
	var width := 12.0 - min_x
	var cx := (min_x + 12.0) * 0.5 - (5.0 if terrace_owned() else 0.0)
	var east := "sidewalk_cafe" in expansions or "east_wing" in expansions or "hawker" in expansions
	if east:
		cx += 3.0
	camera.set_home(cx, 1.0 + (width - 24.0) / 40.0)
	# far enough to reach every area that's built: the east plots, the hawker court, the back lot
	var east_x := 61.0 if "hawker" in expansions else (38.0 if east else 12.0)
	if seaside() and extras and (extras.has_exp("car_park") or extras.has("food_truck") or extras.has("ice_cream_cart")):
		east_x = 61.0   # (the Beach Parking, food truck and stalls reach out along the east lawn)
	var back := extras and (extras.has_exp("car_park") or extras.has_exp("kitchen_wing") or extras.has_exp("bakery"))
	camera.pan_limit = Vector2(maxf(22.0, east_x - cx + 2.0), 22.0 if seaside() else (18.0 if back else 12.0))
	if zones:
		zones.current = "main"


## Opening the Seaside Cafe: some of the main restaurant's progress comes along. Its recipes
## (dishes it has on the menu), the wall and floor finishes it bought, and its best chef, who
## helps open the cafe at the same level. Money, tables, staff and upgrades start from scratch.
var _carried_chef := {}
var _carry_note := ""


func _carry_over_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return
	var recipes := 0
	for d in data.get("unlocked", []):
		if dish_available(str(d)) and not str(d) in unlocked:
			unlocked.append(str(d))
			recipes += 1
	var finishes := 0
	var os_ = data.get("owned_surfaces", {})
	if os_ is Dictionary:
		for k in ["walls", "floors"]:
			for s in os_.get(k, []):
				if str(s) in Catalog.WALLS and not str(s) in owned_surfaces[k]:
					owned_surfaces[k].append(str(s))
					finishes += 1
	var best := {}
	for c in data.get("chefs", []):
		if c is Dictionary and (best.is_empty() or int(c.get("xp", 0)) > int(best.get("xp", 0))):
			best = c
	if int(best.get("xp", 0)) > 0:
		_carried_chef = best
	var from := str(data.get("name", "Bistro Tycoon"))
	from = tr("Bistro Tycoon") if from == "Bistro Tycoon" else from
	_carry_note = tr("From %s: %d recipes, %d wall & floor finishes%s") % [from, recipes, finishes,
		tr(" and your best chef") if not _carried_chef.is_empty() else ""]


## The second restaurant is the Seaside Cafe, by the beach, with its own seafood menu.
func seaside() -> bool:
	return slot == 1


## An upgrade as this restaurant shows it: the Seaside Cafe has beach versions of many of them
## (the same effect under its own name and description).
func up_info(id: String) -> Dictionary:
	var u: Dictionary = Catalog.UPGRADES[id]
	if seaside() and Catalog.SEA_UPGRADES.has(id):
		return u.merged(Catalog.SEA_UPGRADES[id], true)
	return u


## An expansion as this restaurant shows it: the Seaside Cafe's are its own beach areas.
func exp_info(e: Dictionary) -> Dictionary:
	if seaside() and Catalog.SEA_EXPANSIONS.has(e.id):
		return e.merged(Catalog.SEA_EXPANSIONS[e.id], true)
	return e


## A Walls & Floors area's name (the Seaside Cafe's areas go by their beach names).
func area_label(a: String) -> String:
	if seaside() and a != "main":
		return exp_name(a)
	return tr(STYLE_AREAS[a])


func exp_name(id: String) -> String:
	for e in Catalog.EXPANSIONS:
		if e.id == id:
			return tr(exp_info(e).name)
	return id


## Seaside dishes are only on the Seaside Cafe's menu.
func dish_available(d: String) -> bool:
	return DISHES.has(d) and (seaside() or not DISHES[d].get("seaside", false))


## How many dishes this restaurant can have on its menu.
func menu_size() -> int:
	return DISHES.keys().filter(dish_available).size()


func buy_dish(d: String) -> void:
	var info: Dictionary = DISHES[d]
	if d in unlocked or money < info.unlock or not dish_available(d):
		return
	var st: String = info.get("style", "")
	if st != "" and style_points().get(st, 0) < int(info.needs):
		return
	money -= info.unlock
	unlocked.append(d)
	add_xp(15)
	show_toast(tr("New on the menu: ") + tr(info.name))
	sfx("coin")
	_save_game()


# =========================================================== save & load
func _write_save(data: Dictionary) -> void:
	if demo:
		return
	var tmp := save_path() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	# keep the previous save as a backup (used if the main save is ever damaged), then swap in the
	# new one; the new file is complete on disk before anything is replaced
	if FileAccess.file_exists(save_path()) and _readable_save(save_path()):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(save_path()), ProjectSettings.globalize_path(backup_path()))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(save_path()))


const BACKUP_PATH := "user://bistro_save.bak.json"
var _restored_backup := false


# ------------------------------------------------------- two restaurants
## 0 = your main restaurant, 1 = the second restaurant (bought as "Second Restaurant"). Each has
## its own save; the one you last played is remembered in user://restaurant.cfg.
var slot := 0
const SLOT_PATH := "user://restaurant.cfg"


func save_path() -> String:
	return SAVE_PATH if slot == 0 else "user://bistro_save_2.json"


func backup_path() -> String:
	return BACKUP_PATH if slot == 0 else "user://bistro_save_2.bak.json"


func _read_slot() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SLOT_PATH) != OK:
		return 0
	return clampi(int(cfg.get_value("game", "slot", 0)), 0, 1)


func _write_slot(n: int, new_name := "") -> void:
	var cfg := ConfigFile.new()
	cfg.load(SLOT_PATH)
	cfg.set_value("game", "slot", n)
	if new_name != "":
		cfg.set_value("game", "branch_name", new_name)   # the name the new second restaurant gets
	cfg.save(SLOT_PATH)


func _branch_name() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SLOT_PATH) != OK:
		return ""
	return str(cfg.get_value("game", "branch_name", ""))


## Can the player go to the other restaurant from here?
func has_second_restaurant() -> bool:
	return slot == 1 or "franchise" in expansions


## The other restaurant's name, from its save (or the name the new one will get).
func other_restaurant_name() -> String:
	var other := "user://bistro_save_2.json" if slot == 0 else SAVE_PATH
	if FileAccess.file_exists(other):
		var data = JSON.parse_string(FileAccess.get_file_as_string(other))
		if typeof(data) == TYPE_DICTIONARY and data.has("name"):
			var n := str(data.name)
			return tr("Bistro Tycoon") if n == "Bistro Tycoon" else n
	return tr("%s 2") % shown_name()


## Saves this restaurant and opens the other one. The second restaurant starts from scratch the
## first time (day 1, level 1, starting money); the main one is kept exactly as it was.
func switch_restaurant() -> void:
	if not has_second_restaurant() or demo:
		return
	if build and build.active:
		build.close()
	_save_game()
	var to := 1 - slot
	var going_to := other_restaurant_name()
	_write_slot(to, tr("Seaside Cafe") if to == 1 and not FileAccess.file_exists("user://bistro_save_2.json") else "")
	Engine.set_meta("skip_title", true)
	get_tree().paused = false
	RestaurantTravel.go(get_tree(), going_to, to == 1)


## Money sent between the restaurants waits in user://restaurant.cfg until that restaurant is
## next opened (so it can even be sent to a second restaurant that hasn't been started yet).
func _sent_key(to_slot: int) -> String:
	return "sent_to_%d" % to_slot


func sent_money(to_slot: int) -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SLOT_PATH) != OK:
		return 0
	return int(cfg.get_value("game", _sent_key(to_slot), 0))


func _take_sent_money() -> int:
	var n := sent_money(slot)
	if n <= 0:
		return 0
	var cfg := ConfigFile.new()
	cfg.load(SLOT_PATH)
	cfg.set_value("game", _sent_key(slot), 0)
	cfg.save(SLOT_PATH)
	money += n
	return n


## The other restaurant's money: its save plus anything sent and not yet collected.
func other_restaurant_money() -> int:
	var path := "user://bistro_save_2.json" if slot == 0 else SAVE_PATH
	var m := 150 if slot == 0 else 0
	if FileAccess.file_exists(path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) == TYPE_DICTIONARY:
			m = int(data.get("money", m))
	return m + sent_money(1 - slot)


func send_money(amount: int) -> bool:
	if amount <= 0 or amount > money or not has_second_restaurant():
		return false
	money -= amount
	var cfg := ConfigFile.new()
	cfg.load(SLOT_PATH)
	cfg.set_value("game", "slot", slot)
	cfg.set_value("game", _sent_key(1 - slot), sent_money(1 - slot) + amount)
	cfg.save(SLOT_PATH)
	_save_game()
	_refresh_hud()
	sfx("register")
	show_toast(tr("Sent $%d to %s.") % [amount, other_restaurant_name()])
	return true


## Saves from before the floors were spread out (and the hawker court moved next door).
func _moved_zone_pos(p: Vector3) -> Vector3:
	if absf(p.x - 228.0) < 12.0:
		return p + Vector3(80, 0, 0)          # private dining
	if absf(p.x - 251.0) < 12.0:
		return p + Vector3(160, 0, 0)         # wine bar
	if absf(p.x - 276.0) < 12.0:
		return p + Vector3(-225.5, 0, 0.3)    # hawker court, now on the main map
	return p


func _readable_save(path: String) -> bool:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return typeof(data) == TYPE_DICTIONARY and data.has("money")


# ------------------------------------------------------- moving a save between devices
## The save as text (saved first, so it is up to date).
func save_text() -> String:
	_save_game()
	return FileAccess.get_file_as_string(save_path()) if FileAccess.file_exists(save_path()) else ""


## A save code: the save compressed and written as letters, to copy and paste on another device.
func save_code() -> String:
	var raw := save_text().to_utf8_buffer()
	return "BISTRO1:" + Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP))


## Reads a save file's text or a save code; returns the save data, or {} if it isn't a save.
func parse_save(text: String) -> Dictionary:
	text = text.strip_edges()
	if text.begins_with("BISTRO1:"):
		var packed := Marshalls.base64_to_raw(text.substr(8).replace("\n", "").replace(" ", ""))
		if packed.is_empty():
			return {}
		text = packed.decompress_dynamic(4 * 1024 * 1024, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or not data.has("money") or not data.has("day"):
		return {}
	return data


## Replaces this device's restaurant with the given save and opens it.
func import_save(data: Dictionary) -> void:
	_write_save(data)
	Engine.set_meta("skip_title", true)
	get_tree().paused = false
	get_tree().reload_current_scene()


func _save_game() -> void:
	if demo:
		return
	var items: Array = placed.map(func(r): return {"id": r.id, "x": snappedf(r.pos.x, 0.01), "z": snappedf(r.pos.z, 0.01), "rot": r.rot, "yaw": snappedf(r.yaw, 0.0001)})
	_write_save({"version": SAVE_VERSION, "name": restaurant_name, "money": money, "rating": rating, "day": day,
		"day_clock": day_clock, "served_total": served_total, "unlocked": unlocked, "cook_level": cook_level, "stock": stock, "market": market, "kitchen_dirt": kitchen_dirt,
		"marketing_level": marketing_level, "goal_index": goal_index, "vips_total": vips_total, "special": special_dish,
		"chefs": _staff_saves(chefs), "waiters": _staff_saves(waiters), "today": today, "debt_days": debt_days,
		"weather": weather.weather if weather else "", "tomorrow": weather.tomorrow if weather else "",
		"guestbook": guestbook.keys(), "staff_hired": staff_hired.keys(), "placed": items, "expansions": expansions,
		"wall_style": wall_style, "floor_style": floor_style, "area_styles": area_styles, "owned_surfaces": owned_surfaces, "upgrades": upgrades,
		"items_seen": items_seen.keys(), "level": level, "xp": xp, "achievements": achievements.keys(), "stats": stats,
		"service": service_ema, "food_review": food_review, "buzz": buzz,
		"upgrade_levels": upgrade_levels, "kitchen_layout": kitchen_layout, "dish_cooked": dish_cooked, "zones_v": 2,
		"cleaners": cleaners_hired, "cashiers": cashiers.size(),
		"weekly": challenges.to_save()})


func _load_game() -> bool:
	var path := save_path()
	if not FileAccess.file_exists(path) or not _readable_save(path):
		# the save is missing or damaged (e.g. the phone died while saving): use the backup
		if FileAccess.file_exists(backup_path()) and _readable_save(backup_path()):
			path = backup_path()
			_restored_backup = true
		else:
			return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return false
	money = int(data.get("money", money))
	_weekly_data = data.get("weekly", {})
	rating = float(data.get("rating", rating))
	day = int(data.get("day", 1))
	served_total = int(data.get("served_total", 0))
	restaurant_name = str(data.get("name", restaurant_name))
	goal_index = int(data.get("goal_index", 0))
	vips_total = int(data.get("vips_total", 0))
	level = int(data.get("level", 1))
	xp = int(data.get("xp", 0))
	for id in data.get("guestbook", []):
		guestbook[id] = true
	for id in data.get("staff_hired", []):
		staff_hired[id] = true
	for id in data.get("achievements", []):
		achievements[id] = true
	for id in data.get("items_seen", []):
		items_seen[id] = true
	var st = data.get("stats", {})
	if st is Dictionary:
		for k in st:
			stats[k] = st[k] if typeof(st[k]) in [TYPE_ARRAY, TYPE_DICTIONARY, TYPE_BOOL] else int(st[k])   # (Michelin visits)
	if data.get("fresh_start", false):
		return false  # after bankruptcy: keep progression, build a fresh restaurant
	unlocked.clear()
	for d in data.get("unlocked", ["burger"]):
		if dish_available(d):
			unlocked.append(d)
	if unlocked.is_empty():
		unlocked.append("fish_chips" if seaside() else "burger")
	cook_level = int(data.get("cook_level", 0))
	var saved_stock = data.get("stock", null)
	fill_pantry()
	if saved_stock is Dictionary:
		for g in Kitchen.GROUPS:   # (expansions load later, so the shelf size isn't known yet)
			stock[g] = maxi(int(saved_stock.get(g, stock[g])), 0)
	var mk = data.get("market", null)
	if mk is Dictionary and not mk.is_empty():
		for g in Kitchen.GROUPS:
			market[g] = float(mk.get(g, Kitchen.PORTION_COST))
	kitchen_dirt = clampf(float(data.get("kitchen_dirt", 0.0)), 0.0, 1.0)
	cleaners_hired = clampi(int(data.get("cleaners", 0)), 0, 10)
	_saved_cashiers = clampi(int(data.get("cashiers", 0)), 0, 1)
	marketing_level = int(data.get("marketing_level", 0))
	debt_days = int(data.get("debt_days", 0))
	service_ema = float(data.get("service", 0.556))
	food_review = float(data.get("food_review", 4.0))
	buzz = clampf(float(data.get("buzz", 0.0)), -1.0, 1.0)
	for e in data.get("expansions", []):
		for x in Catalog.EXPANSIONS:
			if x.id == e and not e in expansions:
				expansions.append(e)
				min_x = minf(min_x, x.get("min_x", min_x))
	wall_style = str(data.get("wall_style", "bistro"))
	floor_style = str(data.get("floor_style", "bistro"))
	var ast = data.get("area_styles", {})
	if ast is Dictionary:
		for a in ast:
			if STYLE_AREAS.has(a) and ast[a] is Dictionary:
				area_styles[a] = {}
				for k in ast[a]:
					if k in ["walls", "floors"]:
						area_styles[a][k] = str(ast[a][k])
	var os_ = data.get("owned_surfaces", {})
	if os_ is Dictionary:
		for k in ["walls", "floors"]:
			for s in os_.get(k, []):
				if not s in owned_surfaces[k]:
					owned_surfaces[k].append(s)
	var ul = data.get("upgrade_levels", {})
	if ul is Dictionary:
		for k in ul:
			upgrade_levels[k] = clampi(int(ul[k]), 1, STATION_MAX)
	var kl = data.get("kitchen_layout", {})
	if kl is Dictionary:
		for k in kl:
			kitchen_layout[k] = float(kl[k])
	var dc = data.get("dish_cooked", {})
	if dc is Dictionary:
		for k in dc:
			dish_cooked[k] = int(dc[k])
	for u in data.get("upgrades", []):
		if Catalog.UPGRADES.has(u) and not u in upgrades:
			upgrades.append(u)
	if data.has("placed"):
		var old_zones: bool = int(data.get("zones_v", 1)) < 2
		for p in data.placed:
			if Catalog.ITEMS.has(p.id):
				var pos := Vector3(float(p.x), 0, float(p.z))
				if old_zones and pos.x > 150.0:
					pos = _moved_zone_pos(pos)
				_add_record(p.id, pos, int(p.get("rot", 0)), float(p.get("yaw", int(p.get("rot", 0)) * PI / 2.0)))
	else:
		_migrate_old_save(data)
	_load_staff(data.get("chefs", 1), hire_chef, 99)     # hire_chef stops when every stove is taken
	_load_staff(data.get("waiters", 1), hire_waiter, 99) # hire_waiter stops when every server spot is taken
	day_clock = clampf(float(data.get("day_clock", 0.0)), 0.0, DAY_LENGTH - 1.0)
	_was_rush = is_rush()
	_saved_weather = [str(data.get("weather", "")), str(data.get("tomorrow", ""))]
	special_dish = data.special if data.get("special", "") in unlocked else unlocked.pick_random()
	today.rating_start = rating
	var saved_today = data.get("today", {})
	if saved_today is Dictionary:
		for k in today:
			if saved_today.has(k):
				today[k] = float(saved_today[k]) if k == "rating_start" else int(saved_today[k])
	return true


## Saves from before free placement: rebuild the old tables, keep exterior upgrades,
## refund interior decorations so they can be rearranged freely.
func _migrate_old_save(data: Dictionary) -> void:
	var old_slots := [Vector3(0, 0, 0), Vector3(-7, 0, 0), Vector3(7, 0, 0), Vector3(0, 0, 7), Vector3(-7, 0, 7), Vector3(7, 0, 7)]
	for i in clampi(int(data.get("tables", 2)), 1, old_slots.size()):
		_add_record("bistro_round_table", old_slots[i], 0)
	var refund := 0
	for id in data.get("decor", []):
		if id in ["vases", "planters", "awning", "lounge", "fairy_lights"]:
			if not id in upgrades:
				upgrades.append(id)
		else:
			refund += int(Decor.item(id).get("cost", 0))
	money += refund
	level = maxi(level, 1 + int(data.get("prestige_stars", 0)) * 2)
	if refund > 0:
		_pending_banner = tr("Free placement is here! Your old decorations were refunded ($%d) so you can arrange them yourself.") % refund


func _staff_saves(list: Array) -> Array:
	return list.map(func(s): return {"id": s.data.get("id", ""), "xp": s.xp, "perks": s.perks})


func _load_staff(saved, hire: Callable, limit: int) -> void:
	var items: Array = saved if saved is Array else []
	var count: int = items.size() if saved is Array else int(saved)
	var list: Array = chefs if hire == hire_chef else waiters
	for i in clampi(count, 1, limit):
		var it = items[i] if i < items.size() else ""
		var id: String = it.get("id", "") if it is Dictionary else str(it)
		if not hire.call(id):
			break
		if it is Dictionary:
			list.back().set_progress(int(it.get("xp", 0)))
			for pk in it.get("perks", []):
				if pk in Staff.PERKS and not pk in list.back().perks:
					list.back().perks.append(pk)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT,
			NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST]:
		_save_game()


func _new_game() -> void:
	for path in [save_path(), backup_path()]:   # (the backup too, or it would bring the old restaurant back)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Engine.set_meta("skip_title", true)
	get_tree().paused = false
	get_tree().reload_current_scene()


func rename_restaurant(n: String) -> void:
	n = n.strip_edges().left(28)
	if n == "":
		return
	restaurant_name = n
	title_label.text = shown_name().to_upper()
	if "awning" in upgrades:
		_build_upgrade("awning")
	_save_game()


# ======================================================== guestbook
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
			event_banner(tr("Guestbook page complete: every %s! +$%d") % [tr("guest") if cat[0] == "customers" else tr("VIP"), cat[1]])
	money += bonus
	show_toast(tr("New in your Guestbook: %s%s") % [tr(", ").join(fresh), ("   +$%d" % bonus) if bonus > 0 else ""])


# ================================================================== shop
func _shop_defs() -> Array:
	var slots := chef_capacity()
	var homes := waiter_homes().size()
	return [
		{"id": "build", "title": tr("Build"), "desc": tr("place & decorate"), "cost": 0, "max": false},
		{"id": "chef", "title": tr("Hire Chef"), "desc": tr("+1 stove, $20/day"),
			"cost": int(110 * pow(1.7, chefs.size() - 1)), "max": chefs.size() >= slots},
		{"id": "waiter", "title": tr("Hire Waiter"), "desc": tr("faster, $15/day"),
			"cost": int(90 * pow(1.7, waiters.size() - 1)), "max": waiters.size() >= homes},
		{"id": "staff", "title": tr("Staff"), "desc": tr("cleaners, cashier & team"), "cost": 0, "max": false},
		{"id": "cook", "title": tr("Better Stoves"), "desc": tr("cook 20% faster"),
			"cost": int(70 * pow(2.0, cook_level)), "max": cook_level >= 5},
		{"id": "restock", "title": tr("Restock"), "desc": tr("pantry %d%%") % int(100.0 * stock_total() / maxf(stock_capacity(), 1)),
			"cost": rush_restock_cost(), "max": stock_total() >= stock_capacity()},
		{"id": "menu", "title": tr("Menu"), "desc": tr("%d of %d dishes") % [unlocked.size(), menu_size()], "cost": 0, "max": false},
		{"id": "upgrades", "title": tr("Upgrades"), "desc": tr("expand & improve"), "cost": 0, "max": false},
		{"id": "ads", "title": tr("Marketing"), "desc": tr("more guests"),
			"cost": int(90 * pow(2.0, marketing_level)), "max": marketing_level >= 5},
	]


func buy(id: String) -> void:
	match id:
		"build":
			build.open()
			return
		"menu":
			panels.toggle_menu()
			return
		"upgrades":
			panels.toggle_upgrades()
			return
		"staff":
			panels.toggle_staff()
			return
	for d in _shop_defs():
		if d.id != id:
			continue
		if d.max or money < d.cost:
			return
		if id in ["chef", "waiter"] and not demo:
			kitchen_panels.show_candidates(id, d.cost)   # choose from three candidates
			return
		money -= d.cost
		match id:
			"chef":
				hire_chef()
				show_toast(tr("Hired chef: ") + chefs.back().display_name())
			"waiter":
				hire_waiter()
				show_toast(tr("Hired server: ") + waiters.back().display_name())
			"cook":
				cook_level += 1
				show_toast(tr("Bought: Better Stoves"))
			"ads":
				marketing_level += 1
				show_toast(tr("Bought: Marketing"))
			"restock":
				money += d.cost   # restock_now charges it
				restock_now()
		sfx("coin")
		_save_game()
		_refresh_hud()
		return


## Finds a free spot for an item (used by the demo autopilot).
func auto_place(id: String) -> bool:
	var fp := Catalog.footprint(id, 0)
	var cands: Array = []
	var x := min_x + 1.0
	while x < 11.0:
		var z := -1.5
		while z < 9.5:
			cands.append(Vector3(snappedf(x, 0.5) + fmod(fp.x, 1.0) * 0.5, 0, snappedf(z, 0.5) + fmod(fp.y, 1.0) * 0.5))
			z += 1.0
		x += 1.0
	cands.shuffle()
	for c in cands:
		var pos: Vector3 = c
		if Catalog.item(id).kind == "wall":
			pos = wall_snap(c, Catalog.item(id).size).pos
		if not _inside_build_area(pos, fp) and Catalog.item(id).kind != "wall":
			continue
		if check_placement(id, pos, 0).ok:
			place_item(id, pos, 0)
			return true
	return false


func _autopilot(delta: float) -> void:
	_auto_timer -= delta
	if _auto_timer > 0.0:
		return
	_auto_timer = 2.0
	var reserve := rent() + wages()
	if tables.size() < 3 + expansions.size() * 2 and money > 150 + reserve:
		var choices := Catalog.items_in_tab("tables").filter(func(id): return Catalog.item(id).level <= level and Catalog.item(id).cost < money - reserve)
		if not choices.is_empty() and auto_place(choices.pick_random()):
			return
	for d in _shop_defs():
		if d.id in ["chef", "waiter", "cook"] and not d.max and money >= d.cost + reserve and randf() < 0.5:
			buy(d.id)
			return
	for d in DISHES:
		var info: Dictionary = DISHES[d]
		if not d in unlocked and dish_available(d) and money > info.unlock + reserve and (info.get("style", "") == "" or style_points()[info.style] >= int(info.needs)):
			buy_dish(d)
			return
	for i in Catalog.EXPANSIONS.size():
		var e: Dictionary = exp_info(Catalog.EXPANSIONS[i])
		if expansion_available(i) and money > e.cost + reserve:
			buy_expansion(i)
			return
	for u in Catalog.UPGRADES:
		if not u in upgrades and level >= Catalog.UPGRADES[u].level and upgrade_unlocked(u) and money > Catalog.UPGRADES[u].cost + reserve and randf() < 0.3:
			buy_upgrade(u)
			return
	var decor := Catalog.ITEMS.keys().filter(func(id): return Catalog.item(id).kind != "table" and Catalog.item(id).level <= level and Catalog.item(id).cost < money - reserve)
	if not decor.is_empty():
		auto_place(decor.pick_random())


# =================================================================== HUD
## The modern look: soft rounded cards with a thin, quiet border and a soft drop shadow.
const UI_ACCENT := Color("f5a62b")
const UI_TEXT := Color("f6eee3")
const UI_MUTED := Color("bfb1a0")


func _style(bg: Color, radius := 12, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(maxi(radius, 14))
	sb.set_content_margin_all(10)
	sb.anti_aliasing = true
	if border.a > 0:
		# thin and quiet: the old thick gold outline becomes a 1 px tinted hairline
		sb.set_border_width_all(1)
		sb.border_color = Color(border.r, border.g, border.b, border.a * 0.45)
	sb.shadow_color = Color(0, 0, 0, 0.32)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	return sb


## A flat button face: rounded, a hairline edge, no shadow (buttons sit on cards).
func _flat(bg: Color, radius := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.set_border_width_all(1)
	sb.border_color = Color(1, 1, 1, 0.07)
	sb.anti_aliasing = true
	return sb


func _hairline() -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = Color(1, 1, 1, 0.09)
	l.thickness = 1
	return l


## The stats card's More / Less: served, special, costs, pantry and kitchen.
func _set_details(on: bool, save := true) -> void:
	details_box.visible = on
	details_button.icon = ui_icon("less" if on else "more")
	details_button.tooltip_text = tr("Less") if on else tr("More")
	top_panel.reset_size()
	if ui and save:
		ui.settings.set_value("hud", "details", on)
		ui._save_settings()


func _update_music_button() -> void:
	if music_button:
		var off: bool = AudioManager.music_paused if music == null else music.paused
		music_button.icon = ui_icon("music_off" if off else "music", false)


var _icon_cache := {}


func ui_icon(name: String, colour_set := true) -> Texture2D:
	var key := "%d:%s:%s" % [slot, name, colour_set]
	if not _icon_cache.has(key):
		var path := "res://assets/ui/icons/%s.png" % name
		if colour_set and ui_icon_coloured(name):
			path = "res://assets/ui/icons_r2/%s.png" % name
		_icon_cache[key] = load(path) if ResourceLoader.exists(path) else null
	return _icon_cache[key]


## The Seaside Cafe has its own full-colour icon set (assets/ui/icons_r2) for the shop dock and
## panels; those are drawn untinted, while the white glyphs take the button's text colour. The
## top bar (speed, music and the round tool buttons) keeps the white glyphs in both restaurants
## (pass colour_set = false).
func ui_icon_coloured(name: String) -> bool:
	return seaside() and ResourceLoader.exists("res://assets/ui/icons_r2/%s.png" % name)


## Shows a full-colour icon as drawn (dimmed when the button is disabled).
func untint_icon(b: Button, name: String) -> void:
	if not ui_icon_coloured(name):
		return
	for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.45))


## A round icon button (top-right tools); the name shows as a tooltip on computers.
func _icon_button(icon: String, tip: String, size := 46.0) -> Button:
	var b := _button("", Vector2(size, size))
	b.icon = ui_icon(icon, false)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = tip
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
		sb.set_corner_radius_all(int(size / 2))
		sb.set_content_margin_all(11)
		b.add_theme_stylebox_override(st, sb)
	return b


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
	var touch := DisplayServer.is_touchscreen_available()
	var normal := _flat(Color("2e2622"))
	b.add_theme_stylebox_override("normal", normal)
	# on touch screens the last tapped button keeps "hover": make it look normal, not selected
	b.add_theme_stylebox_override("hover", normal if touch else _flat(Color("3b322c")))
	b.add_theme_stylebox_override("pressed", _flat(Color("221c19")))
	b.add_theme_stylebox_override("disabled", _flat(Color(0.16, 0.14, 0.13, 0.75)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", UI_TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE if not touch else UI_TEXT)
	b.add_theme_color_override("font_pressed_color", UI_TEXT)
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.5, 0.46))
	b.add_theme_color_override("icon_normal_color", UI_TEXT)
	b.add_theme_color_override("icon_disabled_color", Color(0.45, 0.41, 0.38))
	b.pressed.connect(sfx.bind("click"))
	if not DisplayServer.is_touchscreen_available():
		b.mouse_entered.connect(_hover.bind(b, true))
		b.mouse_exited.connect(_hover.bind(b, false))
	return b


func _hover(b: Button, on: bool) -> void:
	if b.disabled and on:
		return
	b.pivot_offset = b.size * 0.5
	var tw := Visuals.ui_tween(b)
	tw.tween_property(b, "scale", Vector2.ONE * (1.045 if on else 1.0), 0.12).set_trans(Tween.TRANS_SINE)


func _setup_mobile_ui() -> void:
	# every device uses the 1280x720 layout; Settings > UI size scales it further
	ui.apply_ui_scale()
	for p in [build.panel, summary]:
		TouchScroll.instance.register_blocker(p)
	if not get_viewport().size_changed.is_connected(_fit_hud):
		get_viewport().size_changed.connect(_fit_hud)
	_fit_hud.call_deferred()


## The dock sits centred at the bottom, exactly as wide as its buttons.
func _place_dock() -> void:
	var sz: Vector2 = shop_bar.get_combined_minimum_size()
	shop_bar.size = sz
	shop_bar.offset_left = -sz.x * 0.5
	shop_bar.offset_right = sz.x * 0.5
	shop_bar.offset_top = -sz.y - 12
	shop_bar.offset_bottom = -12


func _fit_hud() -> void:
	if shop_bar == null:
		return
	_place_dock()
	var vw: float = get_viewport().get_visible_rect().size.x
	shop_bar.pivot_offset = Vector2(shop_bar.size.x * 0.5, shop_bar.size.y)
	shop_bar.scale = Vector2.ONE * minf(1.0, (vw - 24.0) / maxf(shop_bar.size.x, 1.0))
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

	# ---- stats card (top left): the essentials, with More for the details
	var top := PanelContainer.new()
	top_panel = top
	var card_sb := _style(Color(0.09, 0.075, 0.065, 0.9), 18, Color(1, 1, 1, 0.25))
	card_sb.content_margin_left = 14
	card_sb.content_margin_right = 14
	card_sb.content_margin_top = 10
	card_sb.content_margin_bottom = 10
	top.add_theme_stylebox_override("panel", card_sb)
	top.position = Vector2(16, 14)
	hud.add_child(top)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	top.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	title_label = _label(shown_name().to_upper(), 13, UI_ACCENT)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_label)
	details_button = _button("", Vector2(30, 26))
	details_button.icon = ui_icon("more")
	details_button.expand_icon = true
	for st in ["normal", "hover", "pressed"]:
		var fsb := _flat(Color(1, 1, 1, 0.06), 9)
		fsb.set_content_margin_all(5)
		details_button.add_theme_stylebox_override(st, fsb)
	details_button.tooltip_text = tr("More")
	details_button.pressed.connect(func(): _set_details(not details_box.visible))
	head.add_child(details_button)
	money_label = _label("", 32, Color("ffd34d"))
	money_label.pivot_offset = Vector2(0, 20)
	vb.add_child(money_label)
	stars = Control.new()
	stars.custom_minimum_size = Vector2(190, 26)
	stars.draw.connect(_draw_stars)
	vb.add_child(stars)
	var lvl_row := HBoxContainer.new()
	lvl_row.add_theme_constant_override("separation", 8)
	vb.add_child(lvl_row)
	level_label = _label("", 13, Color("8fc7ff"))
	lvl_row.add_child(level_label)
	level_bar = ProgressBar.new()
	level_bar.show_percentage = false
	level_bar.custom_minimum_size = Vector2(0, 8)
	level_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.08)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("8fc7ff")
	fill.set_corner_radius_all(4)
	level_bar.add_theme_stylebox_override("background", bg)
	level_bar.add_theme_stylebox_override("fill", fill)
	lvl_row.add_child(level_bar)
	clock_label = _label("", 15, UI_TEXT)
	vb.add_child(clock_label)
	rush_label = _label("", 12, Color("2a1d15"))
	var rush_sb := _flat(UI_ACCENT, 8)
	rush_sb.set_content_margin_all(3)
	rush_sb.content_margin_left = 8
	rush_sb.content_margin_right = 8
	rush_label.add_theme_stylebox_override("normal", rush_sb)
	rush_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rush_label.visible = false
	vb.add_child(rush_label)
	details_box = VBoxContainer.new()
	details_box.add_theme_constant_override("separation", 4)
	vb.add_child(details_box)
	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", _hairline())
	details_box.add_child(sep)
	info_label = _label("", 14, UI_MUTED)
	details_box.add_child(info_label)
	kitchen_hud = Control.new()
	kitchen_hud.custom_minimum_size = Vector2(230, 44)
	kitchen_hud.draw.connect(_draw_kitchen_hud)
	details_box.add_child(kitchen_hud)
	_set_details(false)

	# ---- shop dock (bottom): icon, name and price on each button
	var dock := PanelContainer.new()
	shop_bar = dock
	var dock_sb := _style(Color(0.09, 0.075, 0.065, 0.9), 20, Color(1, 1, 1, 0.25))
	dock_sb.set_content_margin_all(8)
	dock.add_theme_stylebox_override("panel", dock_sb)
	dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud.add_child(dock)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	dock.add_child(bar)
	for d in _shop_defs():
		var b := _button("", Vector2(112, 80))
		b.add_theme_font_size_override("font_size", 13)
		b.icon = ui_icon(d.id)
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 28)
		b.add_theme_constant_override("h_separation", 2)
		b.add_theme_color_override("icon_normal_color", UI_ACCENT)
		b.add_theme_color_override("icon_hover_color", UI_ACCENT)
		b.add_theme_color_override("icon_pressed_color", UI_ACCENT)
		untint_icon(b, d.id)
		if ui_icon_coloured(d.id):
			b.add_theme_constant_override("icon_max_width", 34)
		b.pressed.connect(buy.bind(d.id))
		bar.add_child(b)
		shop_buttons[d.id] = b
	_refresh_hud()
	_place_dock()

	# ---- top right: speed switch + round tool buttons
	var corner := HBoxContainer.new()
	corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.offset_top = 14
	corner.offset_right = -16
	corner.add_theme_constant_override("separation", 8)
	hud.add_child(corner)
	corner_row = corner
	var pill := PanelContainer.new()
	var pill_sb := _style(Color(0.09, 0.075, 0.065, 0.9), 23, Color(1, 1, 1, 0.25))
	pill_sb.set_content_margin_all(4)
	pill.add_theme_stylebox_override("panel", pill_sb)
	corner.add_child(pill)
	speed_row = HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 2)
	pill.add_child(speed_row)
	music_button = _icon_button("music", tr("Music"))
	music_button.pressed.connect(_toggle_music)
	corner.add_child(music_button)
	floors_button = _icon_button("upgrades", tr("Floors"))
	floors_button.pressed.connect(func(): zones.next_floor())
	floors_button.visible = false
	corner.add_child(floors_button)
	restaurants_button = _icon_button("chef", tr("Restaurants"))
	restaurants_button.pressed.connect(func(): ui.restaurants_dialog())
	restaurants_button.visible = false
	corner.add_child(restaurants_button)
	for b in [["guestbook", "Guestbook", func(): ui.toggle_book()], ["achievements", "Achievements", func(): panels.toggle_achievements()],
			["photo", "Photo", func(): panels.photo_mode()], ["settings", "Settings", func(): ui.toggle_settings()]]:
		var btn := _icon_button(b[0], tr(b[1]))
		btn.pressed.connect(b[2])
		corner.add_child(btn)

	_build_goal_widget()
	toast = _label("", 20, Color("fff3df"))
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var toast_sb := _style(Color(0.09, 0.075, 0.065, 0.94), 22, Color(1, 1, 1, 0.3))
	toast_sb.content_margin_left = 18
	toast_sb.content_margin_right = 18
	toast.add_theme_stylebox_override("normal", toast_sb)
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
	var gsb := _style(Color(0.09, 0.075, 0.065, 0.9), 18, Color(1, 1, 1, 0.25))
	gsb.content_margin_left = 14
	gsb.content_margin_right = 14
	panel.add_theme_stylebox_override("panel", gsb)
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_top = 70
	panel.offset_right = -16
	panel.custom_minimum_size = Vector2(280, 0)
	hud.add_child(panel)
	goal_panel = panel
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)
	goal_title = _label("", 12, UI_ACCENT)
	vb.add_child(goal_title)
	goal_text = _label("", 16, UI_TEXT)
	goal_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_text.custom_minimum_size = Vector2(250, 0)
	vb.add_child(goal_text)
	goal_bar = ProgressBar.new()
	goal_bar.show_percentage = false
	goal_bar.custom_minimum_size = Vector2(0, 10)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.08)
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
	var g: Dictionary = Goals.goal(goal_index)
	var prog := goal_progress(g.kind)
	if Goals.is_master(goal_index):
		goal_title.text = tr("MASTER GOAL %d") % (goal_index - Goals.LIST.size() + 1)
	else:
		goal_title.text = tr("GOAL %d of %d") % [goal_index + 1, Goals.LIST.size()]
	goal_text.text = Goals.text(g)
	goal_bar.value = clampf(prog / float(g.target), 0.0, 1.0) * 100.0
	var shown := ("%.1f / %.1f" % [prog, g.target]) if g.kind == "rating" else ("%d / %d" % [int(prog), int(g.target)])
	goal_reward.text = tr("%s      Reward: $%d") % [shown, g.reward]


func clock_text() -> String:
	var h := hour()
	return "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0) / 15 * 15]


func _refresh_hud() -> void:
	if money_label == null:
		return
	update_rating()    # ambience and style change as you decorate: the stars follow at once
	_update_floors_button()
	money_label.text = ("$ %d" % money) if money >= 0 else ("-$ %d" % -money)
	money_label.add_theme_color_override("font_color", Color("ffd34d") if money >= 0 else Color("ff6a5a"))
	level_bar.value = clampf(float(xp) / xp_needed(level), 0.0, 1.0) * 100.0
	var rush := rush_name()
	var summary_open := summary != null and summary.visible
	var shown_day := day - 1 if summary_open else day
	level_label.text = tr("Level %d") % level
	clock_label.text = "%s  ·  %s\n%s" % [tr("Day %d") % shown_day, "23:00" if summary_open else clock_text(), weather.icon_text() if weather else ""]
	rush_label.visible = rush != ""
	rush_label.text = tr(rush).to_upper() + "!" if rush != "" else ""
	info_label.text = tr("Served %d   Lost %d   Today +$%d\nSpecial: %s +30%%\nAmbience %d   Costs at close: $%d") % [
		today.served, today.lost, today.revenue + today.tips, tr(DISHES[special_dish].name), ambience(), rent() + wages() + groceries_cost()]
	if goal_title:
		_refresh_goal_widget()
	stars.queue_redraw()
	if kitchen_hud:
		kitchen_hud.queue_redraw()
	for d in _shop_defs():
		var b: Button = shop_buttons[d.id]
		b.tooltip_text = d.desc
		if d.id in ["build", "menu", "upgrades", "staff"]:
			b.text = d.title if d.id != "menu" else "%s\n%s" % [d.title, d.desc]
			b.disabled = false
			continue
		var price: String = (tr("Full") if d.id == "restock" else tr("Max")) if d.max else "$%d" % d.cost
		b.text = "%s\n%s" % [d.title, price]
		b.disabled = d.max or money < d.cost


const GROUP_ICON := {"noodles": "ramen", "meat": "burger", "fresh": "sushi", "sweets": "croissant"}


## Under the stats: the pantry (one bar per ingredient group, with a dish picture) and how clean
## the kitchen is.
func _draw_kitchen_hud() -> void:
	var font := ThemeDB.fallback_font
	var x := 0.0
	for g in Kitchen.GROUPS:
		var tex := Kitchen.dish_icon(self, GROUP_ICON[g])
		if tex:
			kitchen_hud.draw_texture_rect(tex, Rect2(x, 0, 20, 20), false)
		var frac := clampf(float(stock.get(g, 0)) / maxf(group_cap(g), 1), 0.0, 1.0)
		var r := Rect2(x + 22, 7, 30, 7)
		kitchen_hud.draw_rect(r, Color(0, 0, 0, 0.45))
		var col := Color("7ccf6a") if frac > 0.4 else (Color("ffb03a") if frac > 0.15 else Color("ff5a4f"))
		kitchen_hud.draw_rect(Rect2(r.position, Vector2(r.size.x * frac, r.size.y)), col)
		x += 57.0
	var clean := 1.0 - kitchen_dirt
	var text := tr("Kitchen %d%% clean") % int(round(clean * 100.0))
	var tcol := Color("f3e6d3") if kitchen_dirt <= 0.4 else (Color("ffb03a") if kitchen_dirt <= 0.6 else Color("ff7a6a"))
	kitchen_hud.draw_string(font, Vector2(0, 38), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tcol)
	var bw := 70.0
	var br := Rect2(kitchen_hud.size.x - bw, 28, bw, 7)
	kitchen_hud.draw_rect(br, Color(0, 0, 0, 0.45))
	kitchen_hud.draw_rect(Rect2(br.position, Vector2(bw * clean, 7)), tcol)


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


## Screen space already used this frame by the HUD and by labels drawn so far. Every label over
## the restaurant asks for a spot: if it would cover something it moves up a little, and if there
## is still no room it is left out (so nothing is ever drawn on top of something else).
var _occ: Array = []


func _claim(r: Rect2, tries := 3) -> Rect2:
	var rr := r
	for i in tries + 1:
		var free := true
		for o in _occ:
			if o.intersects(rr):
				free = false
				break
		if free:
			_occ.append(rr)
			return rr
		rr.position.y -= r.size.y * 0.6 + 3.0
	return Rect2()


func _hud_rect(c) -> Rect2:
	if c == null or not is_instance_valid(c) or not c.is_visible_in_tree():
		return Rect2()
	return (c.get_global_transform() * Rect2(Vector2.ZERO, c.size)).grow(4)


## How big world labels are: bigger on touch screens, smaller when zoomed out.
func _label_scale() -> float:
	return _touch_scale() * clampf(1.0 / maxf(camera.zoom, 0.01), 0.6, 1.1)


func _draw_overlay() -> void:
	if build and build.active:
		return
	_occ.clear()
	for c in [top_panel, corner_row, goal_panel, shop_bar, toast, ui.zoom_row if ui else null, ui.hint_box if ui else null]:
		var r := _hud_rect(c)
		if r.size != Vector2.ZERO and (c != toast or toast.modulate.a > 0.05):
			_occ.append(r)
	var font := ThemeDB.fallback_font
	_draw_tickets(font)              # fixed in place: claimed first
	_draw_staff_status()
	# chefs at the stove: a progress bar (and the dish name when zoomed in enough)
	var k := _label_scale()
	for ch in chefs:
		if ch.state != "cooking" or ch.order.is_empty():
			continue
		var p := camera.unproject_position(Vector3(ch.stove_x, 2.4, STOVE_Z))
		var w := 52.0 * minf(k, 1.0)
		var label: String = tr(DISHES[ch.order.dish].name)
		var show_name := camera.zoom < 1.05
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 8 if show_name else 0.0
		var box := _claim(Rect2(p.x - maxf(w, tw) / 2 - 2, p.y - (19.0 if show_name else 2.0), maxf(w, tw) + 4, (31.0 if show_name else 12.0)))
		if box.size == Vector2.ZERO:
			continue
		var bar := Rect2(box.get_center().x - w / 2, box.end.y - 10, w, 8)
		overlay.draw_rect(bar.grow(2), Color(0, 0, 0, 0.55))
		overlay.draw_rect(Rect2(bar.position, Vector2(w * (1.0 - ch.cook_left / maxf(ch.cook_total, 0.01)), 8)), Color("ffb03a"))
		if show_name:
			var tag := Rect2(box.get_center().x - tw / 2, box.position.y, tw, 16)
			overlay.draw_rect(tag, Color(0.1, 0.07, 0.05, 0.78))
			overlay.draw_string(font, Vector2(tag.position.x + 4, tag.position.y + 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	# guests: VIP name tags first, then patience bars
	for c in customers:
		if not is_instance_valid(c) or c.state == "leave" or not (c.party.vip and c.index == 0 and c.state != "enter"):
			continue
		var head := camera.unproject_position(c.global_position + Vector3(0, 2.05, 0))
		var label: String = tr("VIP") + "  " + c.display_name()
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10
		var tag := _claim(Rect2(head.x - tw / 2, head.y - 34, tw, 16), 2)
		if tag.size == Vector2.ZERO:
			continue
		overlay.draw_rect(tag, Color("d9b44a"))
		overlay.draw_string(font, Vector2(tag.position.x + 5, tag.position.y + 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("2b2140"))
	var bw := 42.0 * minf(k, 1.0)
	for c in customers:
		if not is_instance_valid(c) or not c.state in ["queue", "waiting_food", "wants_order"]:
			continue
		var head := camera.unproject_position(c.global_position + Vector3(0, 2.05, 0))
		var r := _claim(Rect2(head.x - bw / 2 - 2, head.y - 2, bw + 4, 11), 2)
		if r.size == Vector2.ZERO:
			continue
		var bar := Rect2(r.position + Vector2(2, 2), Vector2(bw, 7))
		overlay.draw_rect(bar.grow(2), Color(0, 0, 0, 0.55))
		var col := Color("5ad16a").lerp(Color("ff5a4f"), 1.0 - c.patience)
		overlay.draw_rect(Rect2(bar.position, Vector2(bw * clampf(c.patience, 0, 1), 7)), col)
	for p in queue:
		var lp := camera.unproject_position(p.leader().global_position + Vector3(0, 2.05, 0))
		var text := tr("waiting")
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var r := _claim(Rect2(lp.x - tw / 2, lp.y + 10, tw, 15), 1)
		if r.size != Vector2.ZERO:
			overlay.draw_string(font, r.position + Vector2(0, 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


## Order tickets above the pass: first the dishes on the stove (with a progress bar), then the
## ones waiting for a chef, most urgent first. A ticket turns red as its guest runs out of patience
## and goes grey when its ingredients have run out. Warnings above: pass full, plates waiting for a
## waiter, out of ingredients, a messy kitchen.
func _draw_tickets(font: Font) -> void:
	var cooking: Array = []
	for ch in chefs:
		if ch.state == "cooking" and ch.cook_total > 0.0:
			for o in ch.batch:
				if _order_alive(o):
					cooking.append([o, 1.0 - ch.cook_left / ch.cook_total])
	var waiting := orders.filter(_order_alive)
	waiting.sort_custom(func(a, b): return order_urgency(a.customer) < order_urgency(b.customer))
	var tickets: Array = cooking + waiting.map(func(o): return [o, -1.0])
	# on the back wall above the stoves (clear of the chefs), smaller when zoomed out
	var centre := camera.unproject_position(Vector3(0, 3.4, STOVE_Z - 0.9))
	var size := 40.0 * _label_scale()
	var gap := 5.0
	var shown := mini(tickets.size(), 8)
	# keep the row in the free gap between the HUD panels (and below the top buttons and toast)
	var tr_rect := _hud_rect(toast)
	if toast and toast.modulate.a > 0.05 and tr_rect.end.y > centre.y - size - 4 and tr_rect.position.y < centre.y + 12:
		centre.y = tr_rect.end.y + size + 6
	var lo := 8.0
	var hi: float = get_viewport().get_visible_rect().size.x - 8.0
	for o in _occ:
		if o == tr_rect:
			continue
		if o.position.y < centre.y + 12 and o.end.y > centre.y - size - 4:
			if o.end.y - (centre.y - size - 4) < size * 0.5 and o.size.x > 400:
				centre.y = o.end.y + size + 6     # a wide bar along the top: go below it
			elif o.get_center().x < centre.x:
				lo = maxf(lo, o.end.x + 4)
			else:
				hi = minf(hi, o.position.x - 4)
	shown = mini(shown, maxi(int((hi - lo - 36.0) / (size + gap)), 0))
	var x0 := clampf(centre.x - (shown * (size + gap)) * 0.5, lo, maxf(hi - shown * (size + gap) - 36.0, lo))
	if shown > 0:
		_occ.append(Rect2(x0 - 4, centre.y - size - 4, shown * (size + gap) + 40, size + 16))
	for i in shown:
		var o: Dictionary = tickets[i][0]
		var prog: float = tickets[i][1]
		var r := Rect2(x0 + i * (size + gap), centre.y - size, size, size)
		var pat: float = clampf(o.customer.patience, 0.0, 1.0)
		var out: bool = prog < 0.0 and stock.get(Kitchen.group_of(o.dish), 0) <= 0
		var bg := Color("fff6e2").lerp(Color("ff7a6a"), 1.0 - pat)
		if prog >= 0.0:
			bg = Color("fff1c4")
		if out:
			bg = Color("8a8580")
		overlay.draw_rect(r.grow(2), Color(0.12, 0.08, 0.06, 0.85))
		overlay.draw_rect(r, bg)
		var tex := Kitchen.dish_icon(self, o.dish)
		if tex:
			overlay.draw_texture_rect(tex, r.grow(-3), false, Color(1, 1, 1, 0.45) if out else Color.WHITE)
		if o.customer.party.vip:
			overlay.draw_string(font, r.position + Vector2(2, 14), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("d9a62a"))
		if prog >= 0.0:
			var bar := Rect2(r.position.x, r.end.y + 3, size, 6)
			overlay.draw_rect(bar.grow(1), Color(0, 0, 0, 0.6))
			overlay.draw_rect(Rect2(bar.position, Vector2(size * clampf(prog, 0, 1), 6)), Color("ffb03a"))
	if tickets.size() > shown:
		overlay.draw_string(font, Vector2(x0 + shown * (size + gap) + 2, centre.y - size * 0.35), "+%d" % (tickets.size() - shown),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	# warnings, one line each above the tickets
	var notes: Array = []
	var empty: Array = []
	for g in Kitchen.GROUPS:
		if stock.get(g, 0) <= 0 and waiting.any(func(o): return Kitchen.group_of(o.dish) == g):
			empty.append(tr(Kitchen.GROUPS[g]))
	if not empty.is_empty():
		notes.append([tr("Out of %s!") % ", ".join(empty), Color("ff8a7a")])
	if pass_full():
		notes.append([tr("Pass full!"), Color("ffb03a")])
	if pass_items.any(func(it): return _time - float(it.get("since", _time)) > 12.0):
		notes.append([tr("Waiters busy!"), Color("ffd166")])
	if kitchen_dirt > 0.6:
		notes.append([tr("Messy kitchen!"), Color("ff8a7a")])
	# all warnings on one line just above the tickets (stacking them ran into the top buttons)
	if notes.is_empty():
		return
	var y := centre.y - (size + 10.0 if not tickets.is_empty() else 0.0)
	var gap_w := 14.0
	var total := -gap_w
	for n in notes:
		total += font.get_string_size(n[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + gap_w
	var x := centre.x - total / 2
	var band := Rect2(x - 8, y - 16, total + 16, 22)
	for o in _occ:   # keep clear of the HUD panels at the top (only the warnings move down)
		if o.intersects(band) and not o.has_point(Vector2(x0, centre.y - size * 0.5)):
			band.position.y = o.end.y + 2
	y = band.position.y + 16
	_occ.append(band)
	overlay.draw_rect(band, Color(0.1, 0.07, 0.05, 0.78))
	for n in notes:
		overlay.draw_string(font, Vector2(x, y), n[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, n[1])
		x += font.get_string_size(n[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + gap_w


var _status_icons := {}


## Small icons over the waiters' heads: carrying a plate, taking an order, cleaning a table.
## Staff Break Room: at most a quarter of the kitchen (or of the floor staff) on a break at once.
func can_take_break(who) -> bool:
	var group: Array = chefs if who.role == "chef" else waiters + runners + bussers
	var away := group.filter(func(s): return s.state == "on_break").size()
	return away < maxi(1, group.size() / 4)


func _draw_staff_status() -> void:
	for w in waiters + runners + bussers + chefs:
		var icon := ""
		if not w.visible:
			continue
		if w.role == "chef":
			if w.perk_pending():
				icon = "star_bubble"   # this chef can pick a perk (tap them)
			elif w.is_tired() and w.state != "cooking":
				icon = "think_sleep"
		elif w.is_tired() and w.state in ["idle", "returning"]:
			icon = "think_sleep"   # worn out: slower until a break (Staff Break Room) or tomorrow
		else:
			match w.state:
				"delivering", "to_pickup":
					icon = "cloche"
				"to_order", "taking_order":
					icon = "think_scribble"
				"to_clean", "cleaning", "scrubbing", "to_scrub":
					icon = "sparkle"
		if icon == "":
			continue
		if not _status_icons.has(icon):
			var path := "res://assets/ui/reactions/%s.png" % icon
			_status_icons[icon] = load(path) if ResourceLoader.exists(path) else null
		var tex: Texture2D = _status_icons[icon]
		if tex == null:
			continue
		var p := camera.unproject_position(w.global_position + Vector3(0, 2.3, 0))
		var sz := 40.0 * _label_scale()
		var spot := _claim(Rect2(p.x - sz * 0.56, p.y - sz * 1.1, sz * 1.12, sz * 1.12), 1)
		if spot.size == Vector2.ZERO:
			continue
		var c := spot.get_center()
		# a soft round bubble behind the icon, with a little tail, so it reads at a glance
		overlay.draw_circle(c + Vector2(0, 2), sz * 0.56, Color(0, 0, 0, 0.25))
		# (a raw triangle: draw_colored_polygon's triangulator rejects it at some zooms)
		overlay.draw_primitive(PackedVector2Array([c + Vector2(-5, sz * 0.4), c + Vector2(5, sz * 0.4), c + Vector2(0, sz * 0.62)]),
			PackedColorArray([Color("fff8ea")]), PackedVector2Array())
		overlay.draw_circle(c, sz * 0.54, Color("fff8ea"))
		overlay.draw_texture_rect(tex, Rect2(c.x - sz * 0.4, c.y - sz * 0.4, sz * 0.8, sz * 0.8), false)


func show_toast(text: String, hold := 2.2) -> void:
	if toast == null:
		return
	toast.text = "  " + text + "  "
	_place_toast()
	if _toast_tween:
		_toast_tween.kill()
	var tw := Visuals.ui_tween(self)
	_toast_tween = tw
	tw.tween_property(toast, "modulate:a", 1.0, 0.25)
	tw.tween_interval(hold)
	tw.tween_property(toast, "modulate:a", 0.0, 0.5)


## The toast sits below the top buttons, in the gap between the stats panel and the goal panel,
## wrapping onto two lines when it is too long for the gap.
func _place_toast() -> void:
	var vw: float = get_viewport().get_visible_rect().size.x
	var left := _hud_rect(top_panel).end.x + 8.0 if top_panel else 16.0
	var gr := _hud_rect(goal_panel)
	var right := gr.position.x - 8.0 if gr.size != Vector2.ZERO else vw - 16.0
	var top := _hud_rect(corner_row).end.y + 4.0 if corner_row else 70.0
	var gap := maxf(right - left, 240.0)
	toast.autowrap_mode = TextServer.AUTOWRAP_OFF
	toast.custom_minimum_size = Vector2.ZERO
	toast.size = Vector2.ZERO
	toast.reset_size()
	if toast.size.x > gap:
		toast.autowrap_mode = TextServer.AUTOWRAP_WORD
		toast.custom_minimum_size = Vector2(gap, 0)
		toast.size = Vector2(gap, 0)
		toast.reset_size()
	toast.position = Vector2(left + (gap - toast.size.x) * 0.5, top)


func event_banner(text: String, sound := "bell") -> void:
	show_toast(text, 4.0)
	sfx(sound)


func _bounce_money() -> void:
	var tw := Visuals.ui_tween(self)
	tw.tween_property(money_label, "scale", Vector2(1.15, 1.15), 0.08)
	tw.tween_property(money_label, "scale", Vector2.ONE, 0.15)


var _popups: Array = []


func popup_text(pos: Vector3, text: String, color: Color, size_mult := 1.0) -> void:
	# don't stack on a popup that is still rising nearby: start this one a step higher
	_popups = _popups.filter(func(x): return is_instance_valid(x))
	var sp := camera.unproject_position(pos)
	for other in _popups:
		var op := camera.unproject_position(other.global_position)
		if absf(op.x - sp.x) < 120.0 and absf(op.y - sp.y) < 30.0:
			pos.y += 0.7
			sp = camera.unproject_position(pos)
	var l := Label3D.new()
	_popups.append(l)
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = int(60 * size_mult)
	l.outline_size = int(10 * size_mult) + 3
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
	music = MusicDirector.new()
	add_child(music)
	music.setup(self)
	music.play("title" if not (demo or "--new" in OS.get_cmdline_user_args() or Engine.has_meta("skip_title")) else music.track_for_hour(hour()), 1.0)
	sizzle = AudioManager.loop("sizzle", "res://audio/sizzle.ogg", "SFX", true, -60.0)
	bubble = AudioManager.loop("bubble", "res://audio/bubble.ogg", "SFX", true, -60.0)
	var levels := {"jingle_festival": -8.0, "jingle_wedding": -9.0, "jingle_judges": -9.0, "chop": -18.0, "pass_ding": -16.0, "fire_alarm": -13.0, "notepad": -14.0, "coin": -13.0, "click": -12.0, "bell": -12.0, "plate": -15.0, "angry": -10.0, "register": -9.0,
		"build_place": -8.0, "build_sell": -10.0, "build_rotate": -12.0, "build_select": -14.0, "build_undo": -11.0, "build_deny": -12.0}
	for n in levels:
		AudioManager.register_sfx(n, "res://audio/%s.ogg" % n, levels[n])
	_update_music_button()


func sfx(sound: String) -> void:
	AudioManager.play_sfx(sound)


func _toggle_music() -> void:
	music.set_paused(not music.paused)
	_update_music_button()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_M:
		_toggle_music()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_B and not build.active:
		build.open()


# ================================================================= input
func _unhandled_input(event: InputEvent) -> void:
	if build and build.active:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if camera.drag_distance > 14.0:
			camera.drag_distance = 0.0
			return
		if _try_put_out_fire(event.position):
			return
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
		for t in tables:
			if t.dirty.is_empty() or t.claimed:
				continue
			if camera.unproject_position(t.center + Vector3(0, 1, 0)).distance_to(event.position) < 60.0 * _touch_scale():
				popup_text(t.center + Vector3(0, 1.5, 0), tr("Clean!"), Color("9be7ff"), 0.7)
				sfx("plate")
				clean_table(t)
				return
