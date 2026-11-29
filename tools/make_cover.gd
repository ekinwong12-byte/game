extends SceneTree
## Renders the Bistro Tycoon cover art from the real game: a decorated restaurant at golden
## hour, guests dining, staff in front, and the title.
## Run: xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 \
##        --resolution 1920x1080 -s tools/make_cover.gd -- --new
## Writes cover/cover_1920x1080.png (and is cropped to other sizes by the caller).

var main
var f := 0
var out := "res://cover/cover_1920x1080.png"
var cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func put(id: String, pos: Vector3, rot := 0) -> void:
	if not Catalog.ITEMS.has(id):
		return
	var b = main.build
	if main.check_placement(id, pos, rot).ok:
		main.place_item(id, pos, rot)
		return
	b.ghost_id = id
	b.ghost_rot = rot
	var spot: Vector3 = b._find_spot(pos, 6)
	if b._spot_found:
		main.place_item(id, b._wall_pos(spot), rot)
	b.ghost_id = ""


func figure(id: String, pos: Vector3, yaw: float, anim: String, t := 0.4) -> Node3D:
	var e: Dictionary = main.factory.entry_by_id(id)
	var c: Node3D = main.factory.instantiate_entry(e)
	main.add_child(c)
	c.position = pos
	c.rotation.y = yaw
	c.scale *= 1.0
	main.visuals.contact_shadow(c, Vector2(1.0, 1.0) / c.scale.x * c.scale.x)
	var ap: AnimationPlayer = c.find_child("AnimationPlayer", true, false)
	ap.play(anim)
	ap.seek(t, true)
	ap.pause()
	return c


func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		_stage()
	if f == 40:
		_title()
	if f == 48:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
		root.get_texture().get_image().save_png(out)
		print("cover written: ", out)
		quit()
	return false


func _stage() -> void:
	main.money = 999999
	main.level = 40
	main.restaurant_name = "Bistro Tycoon"
	main.ui.set_speed(0)
	main.spawn_timer = 99999
	main.weather.begin_day("Sunny", "Sunny")
	main.day_clock = 283.0   # about 19:35: golden light with the lamps coming on
	for r in main.placed.duplicate():
		main.sell_item(r)
	main.apply_surface("walls", "oldstyle")
	main.apply_surface("floors", "french")
	for u in ["awning", "fairy_lights", "planters", "vases", "lounge", "music", "host", "espresso"]:
		main.buy_upgrade(u)
	# tables: a little of every style
	put("bistro_round_table", Vector3(-6.5, 0, 6.8))
	put("italian_trattoria_table", Vector3(-1.5, 0, 6.8))
	put("french_cafe_table", Vector3(3.2, 0, 7.6))
	put("oldstyle_banquet_table", Vector3(-1.5, 0, 1.2))
	put("japanese_low_table", Vector3(-7.5, 0, 1.5))
	put("shared_parasol_table", Vector3(5.5, 0, 2.0))
	# decorations
	for d in [["oldstyle_chandelier", Vector3(-1.5, 0, 1.2)], ["oldstyle_chandelier", Vector3(-1.5, 0, 6.8)],
			["french_glass_pendant", Vector3(3.2, 0, 7.6)], ["japanese_paper_lantern", Vector3(-7.5, 0, 1.5)],
			["oldstyle_persian_rug", Vector3(-1.5, 0, 1.2)], ["oldstyle_fireplace", Vector3(-11.5, 0, 4.0)],
			["japanese_bonsai", Vector3(-10.5, 0, -1.2)], ["italian_olive_tree", Vector3(1.8, 0, 4.2)],
			["oldstyle_grand_piano", Vector3(8.2, 0, 7.2)], ["french_flower_cart", Vector3(-4.2, 0, 9.0)],
			["japanese_koi_pond", Vector3(-10.0, 0, 8.6)], ["italian_wine_barrel", Vector3(-3.8, 0, -1.4)],
			["oldstyle_grandfather_clock", Vector3(0.8, 0, -1.4)], ["french_lavender_pot", Vector3(5.8, 0, 9.2)],
			["italian_fountain", Vector3(8.8, 0, -1.0)], ["oldstyle_fern_pedestal", Vector3(-9.5, 0, 9.5)],
			["french_mirror", Vector3(11.7, 0, -0.5)], ["oldstyle_portrait", Vector3(-11.7, 0, 6.5)],
			["japanese_lantern_string", Vector3(-7.5, 0, 4.0)], ["bistro_floor_lamp", Vector3(9.8, 0, 9.4)]]:
		put(d[0], d[1])
	main.unlocked.append_array(["pasta", "pizza", "sushi", "ramen", "croissant", "tea", "crepe", "dinner", "stew"])
	# guests at every table, eating
	var dishes := ["pizza", "pasta", "sushi", "ramen", "croissant", "tea", "burger", "dinner", "crepe", "stew"]
	var k := 0
	for t in main.tables:
		var p = main.spawn_party(t.seats.size(), k % 3 == 1)
		main._seat_party(p, t)
		for m in p.members:
			m.path.clear()
			m._sit()
			m.dish = dishes[k % dishes.size()]
			m.serve(main.make_plate(m.dish))
			m._timer = 999.0
			k += 1
	# hide the HUD: the cover is just the restaurant
	main.hud.visible = false
	for n in main.find_children("*", "CanvasLayer", true, false):
		if n.layer >= 5:
			n.visible = false
	# the staff and a VIP out front
	figure("chef_02_line_cook_skillet", Vector3(3.6, 0, 12.6), 0.25, "Idle", 0.3)
	figure("waitress_04_formal_vest", Vector3(5.4, 0, 12.2), -0.35, "Idle", 0.9)
	figure("chef_01_head_chef_classic", Vector3(1.9, 0, 11.9), 0.55, "Cheer", 0.55)
	figure("vip_05_royal_queen", Vector3(7.3, 0, 11.4), -0.6, "Idle", 0.2)
	figure("waiter_02_formal_vest", Vector3(0.2, 0, 11.2), 0.7, "Idle", 1.3)
	# camera: low and close, looking into the dining room from the street
	cam = Camera3D.new()
	cam.fov = 38.0
	main.add_child(cam)
	cam.look_at_from_position(Vector3(4.2, 3.0, 18.5), Vector3(0.6, 1.25, 5.0))
	cam.current = true
	main.env.tonemap_exposure = 0.86


func _title() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var vp: Vector2 = root.get_visible_rect().size
	# soft dark band behind the title for legibility
	var band := ColorRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.08, 0.04, 0.02, 0.72))
	g.set_color(1, Color(0.08, 0.04, 0.02, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.position = Vector2.ZERO
	tr.size = Vector2(vp.x, vp.y * 0.42)
	layer.add_child(tr)
	var title := Label.new()
	title.text = "BISTRO TYCOON"
	title.add_theme_font_size_override("font_size", int(vp.y * 0.13))
	title.add_theme_color_override("font_color", Color("ffd34d"))
	title.add_theme_color_override("font_outline_color", Color("3a1d0e"))
	title.add_theme_constant_override("outline_size", int(vp.y * 0.022))
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", int(vp.y * 0.008))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, vp.y * 0.035)
	title.size = Vector2(vp.x, vp.y * 0.17)
	layer.add_child(title)
	var sub := Label.new()
	sub.text = "Build it.  Decorate it.  Serve with style."
	sub.add_theme_font_size_override("font_size", int(vp.y * 0.038))
	sub.add_theme_color_override("font_color", Color("fff3df"))
	sub.add_theme_color_override("font_outline_color", Color("3a1d0e"))
	sub.add_theme_constant_override("outline_size", int(vp.y * 0.01))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(0, vp.y * 0.205)
	sub.size = Vector2(vp.x, vp.y * 0.06)
	layer.add_child(sub)
