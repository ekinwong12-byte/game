extends SceneTree
## Renders a 160x160 thumbnail of every buildable item for the Build menu.
## Run (needs a display, e.g. xvfb-run):
##   godot --rendering-driver opengl3 -s tools/make_thumbnails.gd [-- --only=id1,id2]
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
	for kind in ["walls", "floors"]:
		for style in (Catalog.WALLS if kind == "walls" else Catalog.FLOORS):
			ids.append("surface_%s_%s" % [kind, style])
	# --only=id1,id2: just these (e.g. after adding new items)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			var only := a.substr(7).split(",")
			ids = ids.filter(func(x): return x in only)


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
	if id.begins_with("surface_"):
		_surface(id)
		wait = 4
		return false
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


const WALL_TILE := {"japanese": 3.0, "oldstyle": 2.5, "italian": 2.5, "french": 3.0, "sarawak": 3.6}
const FLOOR_TILE := {"japanese": 7.2, "oldstyle": 4.0, "italian": 5.0, "french": 4.0, "sarawak": 2.5}


## A little room corner showing one wall or floor finish (the other surface stays bistro).
func _surface(id: String) -> void:
	var parts := id.split("_")
	var kind := parts[1]
	var style := parts[2]
	var wall_style := style if kind == "walls" else "bistro"
	var floor_style := style if kind == "floors" else "bistro"
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/wall_style.gdshader")
	wm.set_shader_parameter("mode", 0 if wall_style == "bistro" else 1)
	if wall_style != "bistro":
		wm.set_shader_parameter("style_tex", load("res://assets/styles/textures/tex_wall_%s.png" % wall_style))
		wm.set_shader_parameter("tile_m", WALL_TILE[wall_style])
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/wood_floor.gdshader")
	fm.set_shader_parameter("mode", 0 if floor_style == "bistro" else 1)
	if floor_style != "bistro":
		fm.set_shader_parameter("style_tex", load("res://assets/styles/textures/tex_floor_%s.png" % floor_style))
		fm.set_shader_parameter("tile_m", FLOOR_TILE[floor_style])
		fm.set_shader_parameter("glossy", 1.0 if floor_style == "french" else 0.0)
	var floor := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(4.2, 0.2, 4.2)
	floor.mesh = bm
	floor.material_override = fm
	holder.add_child(floor)
	floor.position = Vector3(0, -0.1, 0)
	var wall_scene: PackedScene = load("res://addons/kaykit_restaurant_bits/gltf/wall.gltf")
	for w in [[Vector3(0, 0, -2.0), 0.0], [Vector3(-2.0, 0, 0), PI / 2]]:
		var wall: Node3D = wall_scene.instantiate()
		holder.add_child(wall)
		wall.position = w[0]
		wall.rotation.y = w[1]
		for mi in wall.find_children("*", "MeshInstance3D", true, false):
			var base := mi.get_active_material(0) as BaseMaterial3D
			var m: ShaderMaterial = wm.duplicate()
			if base and base.albedo_texture:
				m.set_shader_parameter("albedo_tex", base.albedo_texture)
			mi.material_override = m
	cam.fov = 40.0
	var target := Vector3(-0.4, 0.9 if kind == "walls" else 0.2, -0.4)
	if id == "surface_walls_sarawak":
		target.y = 1.5   # show the pua kumbu band along the top of the wall
	var dir := Vector3(1.0, 0.75 if kind == "walls" else 1.3, 1.0).normalized()
	cam.position = target + dir * 5.2
	cam.look_at(target)
