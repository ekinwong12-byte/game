extends SceneTree
## Renders a 160x160 thumbnail of every buildable item for the Build menu.
## Run (needs a display, e.g. xvfb-run):
##   godot --rendering-driver opengl3 -s tools/make_thumbnails.gd
## Writes res://assets/thumbnails/<id>.png, then run `godot --headless --import`.

const SIZE := 160
var vp: SubViewport
var cam: Camera3D
var holder: Node3D
var ids: Array = []
var i := -1
var wait := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/thumbnails"))
	vp = SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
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
	ids = Catalog.ITEMS.keys()


func _bounds(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _process(_d: float) -> bool:
	if wait > 0:
		wait -= 1
		if wait == 0:
			var img := vp.get_texture().get_image()
			img.save_png("res://assets/thumbnails/%s.png" % ids[i])
		return false
	i += 1
	if i >= ids.size():
		print("thumbnails: %d written" % ids.size())
		quit()
		return false
	if holder:
		holder.free()
	holder = Node3D.new()
	vp.add_child(holder)
	var id: String = ids[i]
	var n := Art.build(id, [])
	holder.add_child(n)
	for p in n.find_children("*", "CPUParticles3D", true, false):
		p.emitting = false
		p.visible = false
	for l in n.find_children("*", "OmniLight3D", true, false):
		l.visible = false
	var box := _bounds(n)
	var c := box.get_center()
	var r := maxf(box.size.length() * 0.5, 0.3)
	var dir := Vector3(0.75, 0.62, 1.0).normalized()
	if Catalog.item(id).kind == "wall":
		dir = Vector3(0.35, 0.25, 1.0).normalized()
	cam.position = c + dir * r / tan(deg_to_rad(cam.fov * 0.5)) * 1.05
	cam.look_at(c)
	wait = 4
	return false
