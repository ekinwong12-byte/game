extends Node3D
## The inside of your house: a cozy room with wallpaper, flooring, a window that shows the sky,
## a ceiling light, the Paint Kit (change wallpaper and floor) and the doormat to go back outside.
## Furniture you place in here is saved in Game.home_placed.

const Prop := preload("res://scripts/prop.gd")

var _style: Node3D
var _glass_mat := StandardMaterial3D.new()
var _sky_t := 0.0


func _ready() -> void:
	position = Island.INTERIOR
	# Darkness all around the room, like stepping indoors.
	var void_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(160, 160)
	void_mi.mesh = pm
	void_mi.position.y = -0.12
	void_mi.material_override = Models.mat(Color(0.1, 0.08, 0.07))
	add_child(void_mi)

	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.0, 0.5)
	lamp.light_color = Color(1.0, 0.9, 0.75)
	lamp.light_energy = 1.4
	lamp.omni_range = 10.0
	lamp.shadow_enabled = false
	add_child(lamp)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 2.5, 4.5)
	fill.light_color = Color(1.0, 0.95, 0.9)
	fill.light_energy = 0.6
	fill.omni_range = 8.0
	add_child(fill)

	_glass_mat.emission_enabled = true
	_glass_mat.emission_energy_multiplier = 0.6
	rebuild_style()

	# The Paint Kit: cans and a brush in the corner.
	var kit := Prop.new()
	kit.kind = "paint"
	kit.radius = 0.45
	kit.position = Vector3(4.2, 0, 0.2)
	add_child(kit)
	# The doormat by the door: step on it to go outside.
	var mat := Prop.new()
	mat.kind = "exit"
	mat.radius = 0.0
	mat.reach = 1.3
	mat.position = Vector3(0, 0, 3.5)
	add_child(mat)
	Models.part(mat, Models.box(Vector3(1.3, 0.03, 0.75)), Color(0.85, 0.4, 0.35), Vector3(0, 0.015, 0))
	Models.part(mat, Models.box(Vector3(1.1, 0.035, 0.55)), Color(0.95, 0.75, 0.5), Vector3(0, 0.017, 0))


func _process(delta: float) -> void:
	_sky_t -= delta
	if _sky_t <= 0.0 and Game.world != null:
		_sky_t = 2.0
		var c: Color = Game.world.sky.env.background_color
		_glass_mat.albedo_color = c.lightened(0.25)
		_glass_mat.emission = c


func rebuild_style() -> void:
	if _style != null:
		_style.free()
	_style = Node3D.new()
	add_child(_style)
	var wall: Dictionary = Data.WALLPAPERS[posmod(int(Game.home_style["wall"]), Data.WALLPAPERS.size())]
	var floor_d: Dictionary = Data.FLOORINGS[posmod(int(Game.home_style["floor"]), Data.FLOORINGS.size())]
	var hx := Island.INTERIOR_HALF.x
	var hz := Island.INTERIOR_HALF.y
	var wall_col: Color = wall["base"]
	var stripe: Color = wall["stripe"]
	var trim := Color(1.0, 0.98, 0.94)

	# Floor
	var fcol: Color = floor_d["base"]
	Models.part(_style, Models.box(Vector3(hx * 2, 0.1, hz * 2)), fcol, Vector3(0, -0.05, 0))
	match str(floor_d["pattern"]):
		"plank":
			var z := -hz + 0.5
			while z < hz:
				Models.part(_style, Models.box(Vector3(hx * 2, 0.006, 0.03)), fcol.darkened(0.15), Vector3(0, 0.003, z))
				z += 0.5
		"checker":
			for i in range(int(hx * 2)):
				for j in range(int(hz * 2)):
					if (i + j) % 2 == 0:
						Models.part(_style, Models.box(Vector3(1.0, 0.008, 1.0)), fcol.lightened(0.35),
							Vector3(-hx + 0.5 + i, 0.004, -hz + 0.5 + j))

	# Walls: back, left and right are tall; the front is low so the camera can look in.
	var h := 3.2
	Models.part(_style, Models.box(Vector3(hx * 2 + 0.4, h, 0.2)), wall_col, Vector3(0, h / 2, -hz - 0.1))
	for side in [-1.0, 1.0]:
		Models.part(_style, Models.box(Vector3(0.2, h, hz * 2 + 0.4)), wall_col, Vector3((hx + 0.1) * side, h / 2, 0))
		Models.part(_style, Models.box(Vector3(hx - 0.8, 0.45, 0.2)), wall_col.darkened(0.08), Vector3((0.8 + (hx - 0.8) / 2 + 0.1) * side, 0.225, hz + 0.1))
		Models.part(_style, Models.box(Vector3(0.24, 2.2, 0.24)), trim, Vector3(0.82 * side, 1.1, hz + 0.1))
	Models.part(_style, Models.box(Vector3(1.9, 0.24, 0.24)), trim, Vector3(0, 2.2, hz + 0.1))
	# Wallpaper stripes
	var x := -hx + 0.25
	while x < hx:
		Models.part(_style, Models.box(Vector3(0.22, h - 0.2, 0.02)), stripe, Vector3(x, h / 2 + 0.1, -hz + 0.005))
		x += 0.5
	for side in [-1.0, 1.0]:
		var zz := -hz + 0.25
		while zz < hz:
			Models.part(_style, Models.box(Vector3(0.02, h - 0.2, 0.22)), stripe, Vector3((hx - 0.005) * side, h / 2 + 0.1, zz))
			zz += 0.5
	# Skirting boards and a chair rail
	Models.part(_style, Models.box(Vector3(hx * 2, 0.16, 0.05)), trim, Vector3(0, 0.08, -hz + 0.03))
	Models.part(_style, Models.box(Vector3(hx * 2, 0.06, 0.05)), trim, Vector3(0, 1.0, -hz + 0.03))
	for side in [-1.0, 1.0]:
		Models.part(_style, Models.box(Vector3(0.05, 0.16, hz * 2)), trim, Vector3((hx - 0.03) * side, 0.08, 0))
		Models.part(_style, Models.box(Vector3(0.05, 0.06, hz * 2)), trim, Vector3((hx - 0.03) * side, 1.0, 0))

	# Window on the back wall that shows the sky outside, with curtains.
	Models.part(_style, Models.box(Vector3(1.9, 1.3, 0.08)), trim, Vector3(1.8, 1.9, -hz + 0.04))
	var glass := MeshInstance3D.new()
	glass.mesh = Models.box(Vector3(1.7, 1.1, 0.06))
	glass.material_override = _glass_mat
	glass.position = Vector3(1.8, 1.9, -hz + 0.06)
	_style.add_child(glass)
	Models.part(_style, Models.box(Vector3(0.05, 1.1, 0.07)), trim, Vector3(1.8, 1.9, -hz + 0.1))
	Models.part(_style, Models.box(Vector3(1.7, 0.05, 0.07)), trim, Vector3(1.8, 1.9, -hz + 0.1))
	for side in [-1.0, 1.0]:
		Models.part(_style, Models.box(Vector3(0.4, 1.5, 0.06)), Color(1.0, 0.75, 0.75), Vector3(1.8 + 1.05 * side, 1.85, -hz + 0.14))
	Models.part(_style, Models.cylinder(0.03, 0.03, 2.8, 6), Color(0.6, 0.42, 0.28), Vector3(1.8, 2.62, -hz + 0.16), Vector3.ONE, Vector3(0, 0, PI / 2))

	# Ceiling lamp hanging over the middle of the room.
	Models.part(_style, Models.cylinder(0.01, 0.01, 0.6, 4), Color(0.3, 0.25, 0.2), Vector3(0, 3.0, 0.5))
	Models.part(_style, Models.cylinder(0.12, 0.35, 0.3, 14), Color(1.0, 0.85, 0.55), Vector3(0, 2.6, 0.5), Vector3.ONE, Vector3.ZERO, "", 0.6)
