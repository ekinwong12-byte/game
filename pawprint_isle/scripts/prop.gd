extends StaticBody3D
## Static things you can use: placed decor (pick it back up), the wardrobe, house doors, signs.
## kind: "decor", "wardrobe", "door", "sign", "home_door" (go inside), "exit" (go outside), "paint"

var kind := "sign"
var item_id := ""          # decor item id
var label := ""            # what the sign / door says
var reach := 1.8
var radius := 0.5
var _light: OmniLight3D


func _ready() -> void:
	add_to_group("interactable")
	if radius > 0.0:
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = radius
		cyl.height = 1.2
		shape.shape = cyl
		shape.position.y = 0.6
		add_child(shape)
	if kind == "decor":
		add_child(Models.build_decor(item_id))
		if Data.item(item_id).get("light", false):
			_light = OmniLight3D.new()
			_light.light_color = Color(1.0, 0.85, 0.55)
			_light.omni_range = 6.0
			_light.position.y = float(Data.item(item_id).get("size", 1.0)) * 0.9
			add_child(_light)
	elif kind == "wardrobe":
		_build_wardrobe()
	elif kind == "paint":
		_build_paint_kit()


func _process(_delta: float) -> void:
	if _light != null and Game.world != null:
		var night: float = Game.world.sky.night_amount()
		if Game.island.in_interior(global_position.x, global_position.z):
			night = 0.5 + night * 0.5
		_light.light_energy = night * 1.6


func get_prompt() -> String:
	match kind:
		"decor":
			return "Move the " + Data.item_name(item_id)
		"home_door":
			return "Go inside"
		"exit":
			return "Go outside"
		"paint":
			return "Use the Paint Kit (wallpaper & floor)"
		"wardrobe":
			return "Open the wardrobe (change your look)"
		"door":
			return "Knock on the door"
	return "Read the sign"


func interact(_player) -> void:
	match kind:
		"decor":
			Game.hud.show_dialogue("", Color(0.8, 0.7, 0.55), ["What should we do with the %s?" % Data.item_name(item_id)],
				["Turn it", "Put it in my pockets", "Leave it"], _decor_choice)
		"home_door":
			Game.world.enter_home()
		"exit":
			Game.world.exit_home()
		"paint":
			_paint_menu()
		"wardrobe":
			Game.hud.open_creator(false)
		"door", "sign":
			Game.hud.show_dialogue("", Color(0.8, 0.7, 0.55), [label], [], func(_i: int): pass)


func _decor_choice(i: int) -> void:
	match i:
		0:
			Game.world.rotate_decor(self)
			# Keep the menu up so you can turn it again.
			interact(null)
		1:
			if Game.add_item(item_id):
				Game.world.remove_decor(self)


func _paint_menu() -> void:
	var w: Dictionary = Data.WALLPAPERS[posmod(int(Game.home_style["wall"]), Data.WALLPAPERS.size())]
	var f: Dictionary = Data.FLOORINGS[posmod(int(Game.home_style["floor"]), Data.FLOORINGS.size())]
	Game.hud.show_dialogue("", Color(0.8, 0.7, 0.55), ["Wallpaper: %s.  Floor: %s." % [w["name"], f["name"]]],
		["Next wallpaper", "Next floor", "All done!"], _paint_choice)


func _paint_choice(i: int) -> void:
	if i == 0 or i == 1:
		var key := "wall" if i == 0 else "floor"
		var count := Data.WALLPAPERS.size() if i == 0 else Data.FLOORINGS.size()
		Game.home_style[key] = posmod(int(Game.home_style[key]) + 1, count)
		Game.world.home.rebuild_style()
		_paint_menu()
	else:
		Game.save_game()


func _build_paint_kit() -> void:
	Models.blob_shadow(self, 0.5)
	var cols := [Color(0.95, 0.5, 0.55), Color(0.5, 0.75, 0.95), Color(1.0, 0.85, 0.4)]
	for i in range(3):
		var p := Vector3(-0.22 + i * 0.22, 0, 0.08 * (i % 2))
		Models.part(self, Models.cylinder(0.11, 0.11, 0.24, 12), Color(0.8, 0.8, 0.85), p + Vector3(0, 0.12, 0))
		Models.part(self, Models.cylinder(0.1, 0.1, 0.02, 12), cols[i], p + Vector3(0, 0.25, 0))
	Models.part(self, Models.box(Vector3(0.05, 0.5, 0.03)), Color(0.7, 0.5, 0.3), Vector3(0.1, 0.35, -0.15), Vector3.ONE, Vector3(0, 0, 0.5))
	Models.part(self, Models.box(Vector3(0.09, 0.1, 0.05)), cols[0], Vector3(0.22, 0.12, -0.15), Vector3.ONE, Vector3(0, 0, 0.5))
	var tag := Label3D.new()
	tag.text = "Paint Kit"
	tag.font_size = 36
	tag.outline_size = 10
	tag.pixel_size = 0.006
	tag.modulate = Color(0.4, 0.27, 0.2)
	tag.outline_modulate = Color(1, 0.97, 0.9)
	tag.position = Vector3(0, 0.7, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(tag)


func _build_wardrobe() -> void:
	var wood := Color(0.75, 0.52, 0.35)
	Models.blob_shadow(self, 0.8)
	Models.part(self, Models.box(Vector3(1.2, 1.7, 0.6)), wood, Vector3(0, 0.85, 0))
	Models.part(self, Models.box(Vector3(1.28, 0.1, 0.68)), wood.darkened(0.15), Vector3(0, 1.75, 0))
	for side in [-1.0, 1.0]:
		Models.part(self, Models.box(Vector3(0.54, 1.45, 0.04)), Color(1.0, 0.88, 0.75), Vector3(0.28 * side, 0.88, 0.31))
		Models.part(self, Models.sphere(0.04), Color(1.0, 0.8, 0.3), Vector3(0.06 * side, 0.9, 0.35))
	# A little shirt on a hanger on the side.
	Models.part(self, Models.box(Vector3(0.05, 0.4, 0.35)), Color(0.55, 0.78, 1.0), Vector3(0.65, 1.1, 0))
	var tag := Label3D.new()
	tag.text = "Wardrobe"
	tag.font_size = 40
	tag.outline_size = 10
	tag.pixel_size = 0.006
	tag.modulate = Color(0.4, 0.27, 0.2)
	tag.outline_modulate = Color(1, 0.97, 0.9)
	tag.position = Vector3(0, 2.05, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(tag)
