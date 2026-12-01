class_name Visuals
extends Node
## The game's "look": filmic tonemapping, bloom, colour grading, a soft vignette, softer
## high-resolution shadows, contact shadows under characters and furniture, ambient
## occlusion along walls and counters, floating dust in the light, door-side sconces and
## props, plus full-screen fades for transitions. Everything here runs on the Compatibility
## renderer, so it looks the same on desktop, web and mobile.

const VIGNETTE := """
shader_type canvas_item;
uniform float strength = 0.34;
uniform vec4 tint : source_color = vec4(1.0, 0.95, 0.88, 1.0);
void fragment() {
	vec2 d = UV - 0.5;
	float v = smoothstep(0.42, 0.95, length(d * vec2(1.25, 1.0)));
	COLOR = vec4(0.07, 0.04, 0.03, v * strength);
}
"""

var game
var env: Environment
var _blob_tex: Texture2D
var _edge_tex: Texture2D
var _blob_mat: StandardMaterial3D
var _edge_mat: StandardMaterial3D
var _fade: ColorRect
var _dim: ColorRect
var _vignette: ColorRect
var _dust: Array = []
var low := false
var fill: DirectionalLight3D      # cool sky-bounce light from the side opposite the sun


func setup(g) -> void:
	game = g
	env = g.env
	process_mode = Node.PROCESS_MODE_ALWAYS
	_textures()
	_post()
	_overlays()


# ================================================================ post-processing
func _post() -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.82
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.3
	env.glow_hdr_scale = 2.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for i in 7:
		env.set_glow_level(i, i in [1, 2, 3, 4])
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.12
	# image-based ambient: a sky lights everything softly from above, so up-facing surfaces are
	# brighter than sides and undersides (a cheap stand-in for global illumination); blended
	# with the time-of-day ambient colour that main.gd animates
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("8fc3ea")
	sky_mat.sky_horizon_color = Color("e9e3d2")
	sky_mat.ground_bottom_color = Color("6f8f4a")
	sky_mat.ground_horizon_color = Color("c9c4ae")
	sky_mat.sun_angle_max = 30.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.25
	# fill light: the bounce from the sky on the side away from the sun, so shaded sides aren't flat
	fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-28, 48 + 180, 0)
	fill.light_color = Color("a9c4ff")
	fill.light_energy = 0.22
	fill.shadow_enabled = false
	fill.light_specular = 0.0
	game.add_child(fill)
	# softer, finer shadows
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	game.sun.shadow_blur = 1.6
	game.sun.shadow_bias = 0.03
	game.sun.shadow_normal_bias = 1.2
	game.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	game.sun.directional_shadow_max_distance = 90.0   # covers the camera fully zoomed out


var quality := 2


func set_quality(q: int) -> void:
	quality = q
	low = q == 0
	# phones run every setting a step lighter (they heat up): glow only on High and with fewer
	# blur levels, hard shadows from a smaller map below High, no floating dust except on High
	var phone: bool = game.perf != null and game.perf.is_phone()
	env.glow_enabled = q == 2 if phone else q > 0
	for i in 7:
		env.set_glow_level(i, i in ([2, 3] if q == 1 or phone else [1, 2, 3, 4]))
	RenderingServer.directional_soft_shadow_filter_set_quality(
		[RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_HARD if phone else RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW if phone else RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])
	RenderingServer.directional_shadow_atlas_set_size(([1024, 1024, 2048] if phone else [1024, 2048, 4096])[q], true)
	var dust := not low and (q == 2 or not phone)
	for d in _dust:
		if is_instance_valid(d):
			d.emitting = dust
			d.visible = dust
	if _vignette:
		_vignette.visible = not low


func set_low_graphics(on: bool) -> void:
	set_quality(0 if on else 2)


# ------------------------------------------------------------ idle throttle
## While the game is paused (or a summary is open) and nobody is touching the screen,
## drop to a low frame rate: the picture hardly changes, so the phone can rest.
static var last_input_ms := 0
var _idle := false


func _input(_event: InputEvent) -> void:
	last_input_ms = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	var paused: bool = Engine.time_scale == 0.0 or game.get_tree().paused
	var idle := paused and Time.get_ticks_msec() - last_input_ms > 2500 and _fade_idle()
	if idle != _idle:
		_idle = idle
		Engine.max_fps = 12 if idle else game.target_fps()


func _fade_idle() -> bool:
	return _fade == null or not _fade.visible


func _overlays() -> void:
	var vl := CanvasLayer.new()
	vl.layer = 0
	game.add_child(vl)
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = VIGNETTE
	sm.shader = sh
	_vignette.material = sm
	vl.add_child(_vignette)
	# dims the game behind the end-of-day summary
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.color = Color(0.05, 0.03, 0.02, 0.0)
	_dim.visible = false
	vl.add_child(_dim)
	# full-screen fades sit above everything
	var fl := CanvasLayer.new()
	fl.layer = 60
	game.add_child(fl)
	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = Color(0.06, 0.04, 0.03, 1.0)
	fl.add_child(_fade)


# ===================================================================== transitions
## A tween that keeps running while the game is paused or the speed is set to 0.
static func ui_tween(n: Node) -> Tween:
	return n.create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)


## Fades the game in from dark (used at startup and after loading).
func fade_in(duration := 1.1) -> void:
	_fade.visible = true
	_fade.color.a = 1.0
	var tw := Visuals.ui_tween(self)
	tw.tween_property(_fade, "color:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _fade.visible = false)


## Fades to a colour, runs `mid` while the screen is covered, then fades back.
func transition(mid: Callable, col := Color(1.0, 0.96, 0.88), cover := 0.35, reveal := 0.7) -> void:
	_fade.visible = true
	_fade.color = Color(col.r, col.g, col.b, 0.0)
	var tw := Visuals.ui_tween(self)
	tw.tween_property(_fade, "color:a", 1.0, cover).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(mid)
	tw.tween_interval(0.08)
	tw.tween_property(_fade, "color:a", 0.0, reveal).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _fade.visible = false)


func dim(on: bool) -> void:
	_dim.visible = true
	var tw := Visuals.ui_tween(self)
	tw.tween_property(_dim, "color:a", 0.45 if on else 0.0, 0.35).set_trans(Tween.TRANS_SINE)
	if not on:
		tw.tween_callback(func(): _dim.visible = false)


## Pops a Control in: fade + slight scale from its centre.
static func pop_in(c: Control, target_scale := Vector2.ONE, duration := 0.22) -> void:
	c.pivot_offset = c.size * 0.5
	c.modulate.a = 0.0
	c.scale = target_scale * 0.92
	var tw := Visuals.ui_tween(c).set_parallel()
	tw.tween_property(c, "modulate:a", 1.0, duration * 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "scale", target_scale, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func pop_out(c: Control, done := Callable(), duration := 0.14) -> void:
	if not c.visible:
		return
	c.pivot_offset = c.size * 0.5
	var original := c.scale
	var tw := Visuals.ui_tween(c).set_parallel()
	tw.tween_property(c, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "scale", original * 0.95, duration).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(func():
		c.visible = false
		c.modulate.a = 1.0
		c.scale = original
		if done.is_valid():
			done.call())


## Slides a bottom-anchored Control up into view.
static func slide_up(c: Control, duration := 0.28) -> void:
	c.modulate.a = 0.0
	var tw := Visuals.ui_tween(c).set_parallel()
	var y := c.position.y
	c.position.y = y + 60.0
	tw.tween_property(c, "position:y", y, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, duration * 0.7)


# ======================================================== grounding: contact shadows & AO
func _textures() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 1))
	g.set_color(1, Color(0, 0, 0, 0))
	g.add_point(0.45, Color(0, 0, 0, 0.55))
	var rt := GradientTexture2D.new()
	rt.gradient = g
	rt.fill = GradientTexture2D.FILL_RADIAL
	rt.fill_from = Vector2(0.5, 0.5)
	rt.fill_to = Vector2(1.0, 0.5)
	rt.width = 64
	rt.height = 64
	_blob_tex = rt
	var lg := Gradient.new()
	lg.set_color(0, Color(0, 0, 0, 1))
	lg.set_color(1, Color(0, 0, 0, 0))
	var lt := GradientTexture2D.new()
	lt.gradient = lg
	lt.fill_from = Vector2(0, 0)
	lt.fill_to = Vector2(0, 1)
	lt.width = 4
	lt.height = 32
	_edge_tex = lt
	_blob_mat = _shadow_mat(_blob_tex, 0.5)
	_edge_mat = _shadow_mat(_edge_tex, 0.42)


func _shadow_mat(tex: Texture2D, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.08, 0.05, 0.03, alpha)
	m.albedo_texture = tex
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = -1
	return m


## A soft contact shadow on the floor under a character or piece of furniture.
## y: 5 cm up, clear of the thin rugs' surface (2 cm; a shadow inside it fights with it and
## flickers) but below the characters' shoes. On thick rugs it simply stays hidden underneath.
func contact_shadow(parent: Node3D, size: Vector2, y := 0.05, strength := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = _blob_mat if strength >= 1.0 else _with_alpha(_blob_mat, 0.5 * strength)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = y
	parent.add_child(mi)
	return mi


func _with_alpha(base: StandardMaterial3D, a: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = base.duplicate()
	m.albedo_color.a = a
	return m


## A darkening strip on the floor along a wall: `a` to `b` on the floor, fading `depth` metres
## in direction `inward`.
func edge_ao(parent: Node3D, a: Vector3, b: Vector3, inward: Vector3, depth := 0.9) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var along := b - a
	pm.size = Vector2(along.length(), depth)
	mi.mesh = pm
	mi.material_override = _edge_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var x := along.normalized()
	var z := inward.normalized()
	mi.global_transform = Transform3D(Basis(x, Vector3.UP, z), (a + b) * 0.5 + z * depth * 0.5 + Vector3(0, 0.022, 0))


# ===================================================================== room dressing
## Called whenever the room is (re)built: wall AO, dust in the light, sconces and door props.
func dress_room(root: Node3D, min_x: float, glows: Array, room_glows: Array) -> void:
	# ambient occlusion where the floor meets the walls and the pass counter
	edge_ao(root, Vector3(min_x + 0.15, 0, -3.8), Vector3(min_x + 0.15, 0, 9.9), Vector3.RIGHT)
	edge_ao(root, Vector3(11.85, 0, -3.8), Vector3(11.85, 0, 9.9), Vector3.LEFT)
	edge_ao(root, Vector3(min_x, 0, -3.95), Vector3(12, 0, -3.95), Vector3.BACK, 0.7)
	edge_ao(root, Vector3(min_x, 0, -9.85), Vector3(12, 0, -9.85), Vector3.BACK, 0.8)
	# dust motes drifting through the dining room
	var dust := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.albedo_color = Color(1.0, 0.93, 0.78, 0.45)
	dm.vertex_color_use_as_albedo = true
	q.material = dm
	dust.mesh = q
	var w := 12.0 - min_x
	dust.amount = int(w * 4)
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(w * 0.5, 1.4, 6.5)
	dust.gravity = Vector3(0, 0.015, 0)
	dust.direction = Vector3(1, 0.2, 0.3)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.03
	dust.initial_velocity_max = 0.12
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.3, Color(1, 1, 1, 1))
	ramp.add_point(0.7, Color(1, 1, 1, 1))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	dust.color_ramp = ramp
	root.add_child(dust)
	dust.position = Vector3((min_x + 12.0) * 0.5, 1.9, 3.0)
	dust.emitting = not low
	dust.visible = not low
	_dust = _dust.filter(func(d): return is_instance_valid(d))
	_dust.append(dust)
	# warm sconces either side of the front door, and a doormat + potted bays outside
	for z in [2.35, 5.65]:
		var s := _sconce(root, Vector3(12.12, 2.45, z), glows)
		room_glows.append(glows.back())
		room_glows.append(glows[glows.size() - 2])
		s.rotation.y = PI / 2
	var mat := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, 0.03, 1.7)
	mat.mesh = bm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color("7a4b2c")
	mm.roughness = 1.0
	mat.material_override = mm
	root.add_child(mat)
	mat.position = Vector3(12.75, 0.015, 4.0)
	for z in [1.75, 6.25]:
		var pot: Node3D = game.make_model("plant_A_big") if game.has_model("plant_A_big") else Art.build("bistro_cactus", [])
		root.add_child(pot)
		pot.position = Vector3(12.9, 0, z)
		contact_shadow(pot, Vector2(1.0, 1.0))


func _sconce(root: Node3D, pos: Vector3, glows: Array) -> Node3D:
	var n := Node3D.new()
	root.add_child(n)
	n.position = pos
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("b8893a")
	brass.metallic = 0.7
	brass.roughness = 0.35
	var plate := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.22, 0.34, 0.05)
	plate.mesh = pb
	plate.material_override = brass
	n.add_child(plate)
	var arm := MeshInstance3D.new()
	var ab := BoxMesh.new()
	ab.size = Vector3(0.05, 0.05, 0.22)
	arm.mesh = ab
	arm.material_override = brass
	arm.position = Vector3(0, 0.02, 0.12)
	n.add_child(arm)
	var shade := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.09
	sm.bottom_radius = 0.13
	sm.height = 0.22
	shade.mesh = sm
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("ffe6b0")
	glass.emission_enabled = true
	glass.emission = Color("ffc977")
	glass.emission_energy_multiplier = 0.3
	shade.material_override = glass
	shade.position = Vector3(0, 0.12, 0.24)
	n.add_child(shade)
	glows.append({"material": glass, "max": 2.6, "phase": 0.0, "steady": true})
	var l := OmniLight3D.new()
	l.light_color = Color("ffc98a")
	l.omni_range = 4.5
	l.light_energy = 0.0
	n.add_child(l)
	l.position = Vector3(0, 0.1, 0.45)
	glows.append({"light": l, "max": 1.4, "decor": true})
	return n
