extends SceneTree
## Renders the pictures for the Upgrades & Expansions panel (assets/ui/upgrades/<id>.png, 128 px,
## transparent) from the game's own models. (The expansion pictures are floor plans drawn by
## tools/make_expansion_icons.py.) Run (needs a display, e.g. xvfb-run):
##   godot --rendering-driver opengl3 -s tools/make_upgrade_icons.gd
const KF := "res://addons/kaykit_furniture_bits/gltf/"
const JOBS := [
	["vases", "item", "french_lavender_pot"], ["planters", "item", "french_flower_cart"],
	["awning", "pack", "shared_awning_french"], ["lounge", "kaykit", "couch_pillows"],
	["host", "pack", "shared_host_stand"], ["fairy_lights", "item", "japanese_lantern_string"],
	["music", "pack", "shared_jukebox"], ["dishwasher", "pack", "shared_dishwasher"],
	["espresso", "pack", "shared_espresso_machine"], ["prep", "pack", "shared_prep_station"],
	["busser", "rb", "dishrack_plates"], ["wok", "rb", "pan_006"], ["steamer", "rb", "pot_large"],
	["charcoal_grill", "rb", "stove_single"], ["cold_prep", "rb", "cuttingboard"], ["stone_oven", "rb", "oven"],
	["busser2", "rb", "dishrack"], ["copper_cookware", "rb", "pot_A"], ["wine_cellar", "pack", "shared_bar_counter"],
	["chefs_table", "rb", "table_round_A_decorated"], ["golden_service", "rb", "menu"], ["staff_academy", "kaykit", "book_set"],
	["extractor_hood", "rb", "extractorhood"], ["walk_in_fridge", "rb", "fridge_B"], ["kitchen_ext", "rb", "stove_multi"],
	["kitchen_porter", "rb", "kitchencounter_sink"], ["prep_cook", "rb", "food_ingredient_carrot_chopped"], ["sous_chef", "rb", "stew_pot"],
	["restaurant_rank", "pack", "oldstyle_chandelier"], ["comfy_seating", "kaykit", "armchair_pillows"], ["climate", "pack", "shared_patio_heater"],
	["restrooms", "rb", "door_A"], ["kids_corner", "pack", "japanese_lucky_cat"], ["stage", "pack", "oldstyle_grand_piano"],
	["card_machine", "kaykit", "book_single"], ["qr_menus", "rb", "menu"], ["bar_counter", "pack", "shared_bar_counter"],
	["takeaway", "rb", "crate_buns"], ["delivery", "pack", "italian_vespa"], ["reservations", "kaykit", "pictureframe_standing_A"],
	["queue_benches", "item", "french_bistro_chair"], ["generator", "rb", "crate"], ["herb_garden", "item", "japanese_bonsai"],
	["loyalty_cards", "item", "french_easel_menu"], ["valet", "rb", "door_B"], ["seasonal_decor", "item", "japanese_paper_lantern"],
	["dessert_case", "item", "french_macaron_case"], ["food_truck", "rb", "food_burger"], ["catering", "rb", "food_dinner"],
	["gift_shop", "item", "french_eiffel_model"], ["break_room", "item", "oldstyle_velvet_armchair"], ["head_waiter", "item", "oldstyle_grandfather_clock"],
	["michelin_challenge", "item", "oldstyle_globe"], ["sidewalk_cafe", "item", "french_cafe_table"], ["car_park", "item", "french_bicycle"],
	["bakery", "item", "italian_pizza_oven"], ["kitchen_wing", "rb", "stove_multi"], ["east_wing", "item", "oldstyle_bookshelf"],
	["hawker", "item", "sarawak_long_table"], ["private_rooms", "item", "oldstyle_banquet_table"], ["basement", "item", "italian_wine_barrel"],
	["rooftop", "item", "shared_parasol_table"], ["franchise", "item", "italian_fountain"],
]
const RB := "res://addons/kaykit_restaurant_bits/gltf/"
var vp: SubViewport
var cam: Camera3D
var holder: Node3D
var i := -1
var wait := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui/upgrades"))
	vp = SubViewport.new()
	vp.size = Vector2i(128, 128)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1dc")
	env.ambient_light_energy = 0.65
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)


func _process(_d: float) -> bool:
	if wait > 0:
		wait -= 1
		if wait == 0:
			vp.get_texture().get_image().save_png("res://assets/ui/upgrades/%s.png" % JOBS[i][0])
		return false
	i += 1
	if i >= JOBS.size():
		print("upgrade icons: %d written" % JOBS.size())
		quit()
		return false
	if holder:
		holder.free()
	holder = Node3D.new()
	vp.add_child(holder)
	var j: Array = JOBS[i]
	var only := OS.get_environment("ONLY")   # e.g. ONLY=stage,delivery renders just those
	if only != "" and not j[0] in only.split(","):
		return false
	var n: Node3D
	match j[1]:
		"item": n = Art.build(j[2], [])
		"pack": n = Art.model(j[2])
		"kaykit": n = load(KF + j[2] + ".gltf").instantiate()
		"rb": n = load(RB + j[2] + ".gltf").instantiate()
	holder.add_child(n)
	for p in n.find_children("*", "CPUParticles3D", true, false):
		p.visible = false
	for l in n.find_children("*", "OmniLight3D", true, false):
		l.visible = false
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var c := box.get_center()
	var r := maxf(box.size.length() * 0.5, 0.3)
	cam.position = c + Vector3(0.75, 0.62, 1.0).normalized() * r / tan(deg_to_rad(15.0)) * 1.05
	cam.look_at(c)
	wait = 4
	return false
