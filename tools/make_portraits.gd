extends SceneTree
## Renders a 128x128 head-and-shoulders portrait of every character for the Guestbook.
## Run (needs a display, e.g. xvfb-run):
##   godot --rendering-driver opengl3 -s tools/make_portraits.gd
## Writes res://assets/portraits/<id>.png, then run `godot --headless --import`.

var SIZE := 128
var only := ""
var out_dir := "res://assets/portraits"
var vp: SubViewport
var cam: Camera3D
var holder: Node3D
var entries: Array = []
var factory: BistroCharacterFactory
var i := -1
var wait := 0


## Options: --size=256 --only=<id> --out=<dir>
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="): SIZE = int(a.substr(7))
		if a.begins_with("--only="): only = a.substr(7)
		if a.begins_with("--out="): out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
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
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 30, 0)
	key.light_energy = 1.0
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.5
	rim.light_color = Color("ffe2c0")
	vp.add_child(rim)
	cam = Camera3D.new()
	cam.fov = 26.0
	vp.add_child(cam)
	factory = BistroCharacterFactory.new()
	root.add_child(factory)
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/models_catalog.json"))
	entries = data.models.filter(func(e): return only == "" or e.id == only)


func _process(_d: float) -> bool:
	if wait > 0:
		wait -= 1
		if wait == 0:
			vp.get_texture().get_image().save_png("%s/%s.png" % [out_dir, entries[i].id])
		return false
	i += 1
	if i >= entries.size():
		print("portraits: %d written" % entries.size())
		quit()
		return false
	if holder:
		holder.free()
	holder = Node3D.new()
	vp.add_child(holder)
	var c := factory.instantiate_entry(entries[i])
	holder.add_child(c)
	c.rotation.y = 0.3
	var ap: AnimationPlayer = c.find_child("AnimationPlayer", true, false)
	if ap:
		ap.play("Idle")
		ap.seek(0.2, true)
	# frame the head (and a tall hat) plus a little of the shoulders
	var s: float = c.scale.x
	var hat: String = entries[i].get("hat", "none")
	var tall: float = {"toque_tall": 0.55, "tophat_tall": 0.6, "toque_med": 0.4, "tophat": 0.4, "baker_puff": 0.25,
		"crown": 0.25, "cowboy": 0.2, "sunhat": 0.15}.get(hat, 0.0)
	var target := Vector3(0, (1.62 + tall * 0.5) * s, 0)
	cam.look_at_from_position(target + Vector3(0.0, 0.08, 1.0).normalized() * (4.0 + tall * 2.5) * s, target)
	wait = 4
	return false
