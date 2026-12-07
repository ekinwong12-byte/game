extends StaticBody3D
## Static things you can use: placed decor (pick it back up), the wardrobe, house doors, signs.
## kind: "decor", "wardrobe", "door", "sign"

var kind := "sign"
var item_id := ""          # decor item id
var label := ""            # what the sign / door says
var place_index := -1      # index into Game.placed for decor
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


func _process(_delta: float) -> void:
	if _light != null and Game.world != null:
		_light.light_energy = Game.world.sky.night_amount() * 1.6


func get_prompt() -> String:
	match kind:
		"decor":
			return "Pick up the " + Data.item_name(item_id)
		"wardrobe":
			return "Open the wardrobe (change your look)"
		"door":
			return "Knock on the door"
	return "Read the sign"


func interact(_player) -> void:
	match kind:
		"decor":
			if not Game.add_item(item_id):
				return
			Game.world.remove_decor(self)
		"wardrobe":
			Game.hud.open_creator(false)
		"door", "sign":
			Game.hud.show_dialogue("", Color(0.8, 0.7, 0.55), [label], [], func(_i: int): pass)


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
