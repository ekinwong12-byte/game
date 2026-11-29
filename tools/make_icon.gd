extends SceneTree
## Renders the artwork for the game icon: the head chef (waving hello) with a burger, on a
## transparent background. tools/make_icon.py then puts it on the rounded icon tile.
## Run (needs a display, e.g. xvfb-run):
##   godot --rendering-driver opengl3 -s tools/make_icon.gd
##   python3 tools/make_icon.py
## Writes res://art_src/icon_art.png (1024 x 1024, transparent).

const SIZE := 1024
var vp: SubViewport
var wait := 12


func _initialize() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1dc")
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 25, 0)
	key.light_energy = 1.05
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 200, 0)
	rim.light_energy = 0.7
	rim.light_color = Color("ffd29a")
	vp.add_child(rim)

	var factory := BistroCharacterFactory.new()
	root.add_child(factory)
	var chef := factory.instantiate_entry(factory.entry_by_id("chef_01_head_chef_classic"))
	vp.add_child(chef)
	chef.rotation.y = 0.35
	var ap: AnimationPlayer = chef.find_child("AnimationPlayer", true, false)
	if ap:
		var anim := "Cheer" if ap.has_animation("Cheer") else ("Interact" if ap.has_animation("Interact") else "Idle")
		ap.play(anim)
		ap.seek(0.35, true)
		ap.pause()
	var s: float = chef.scale.x

	# a big burger on a plate in front of the chef
	var rb := "res://addons/kaykit_restaurant_bits/gltf/"
	var plate: Node3D = load(rb + "plate.gltf").instantiate()
	vp.add_child(plate)
	var burger: Node3D = load(rb + "food_burger.gltf").instantiate()
	plate.add_child(burger)
	burger.position.y = 0.06
	plate.scale = Vector3.ONE * 0.85 * s
	plate.position = Vector3(0.62 * s, 0.82 * s, 0.85 * s)
	plate.rotation.y = -0.4

	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	var target := Vector3(0.18 * s, 1.3 * s, 0)
	cam.look_at_from_position(target + Vector3(0.1, 0.22, 1.0).normalized() * 7.0 * s, target)


func _process(_d: float) -> bool:
	wait -= 1
	if wait == 0:
		vp.get_texture().get_image().save_png("res://art_src/icon_art.png")
		print("icon art written")
		quit()
	return false
