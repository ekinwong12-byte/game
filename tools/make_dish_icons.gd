extends SceneTree
## Renders menu pictures (128 px, transparent) for dishes that have no illustrated picture in
## assets/ui/dishes. Run (needs a display, e.g. xvfb-run):
##   godot --rendering-driver opengl3 -s tools/make_dish_icons.gd
const MISSING := ["mash", "veggie", "dinner", "ham", "crepe", "tea"]
var vp: SubViewport
var cam: Camera3D
var holder: Node3D
var main
var i := -1
var wait := 0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()   # for its dish models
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
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	vp.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)


func _process(_d: float) -> bool:
	if wait > 0:
		wait -= 1
		if wait == 0:
			vp.get_texture().get_image().save_png("res://assets/ui/dishes/%s.png" % MISSING[i])
		return false
	i += 1
	if i >= MISSING.size():
		print("dish icons: %d written" % MISSING.size())
		quit()
		return false
	if i == 0:
		root.add_child(main)
	if holder:
		holder.free()
	holder = Node3D.new()
	vp.add_child(holder)
	var n: Node3D = main.make_plate(MISSING[i])
	n.get_parent().remove_child(n) if n.get_parent() else null
	holder.add_child(n)
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var c := box.get_center()
	var r := maxf(box.size.length() * 0.5, 0.2)
	cam.position = c + Vector3(0.0, 0.8, 1.0).normalized() * r / tan(deg_to_rad(15.0)) * 1.05
	cam.look_at(c)
	wait = 6
	return false
