class_name PhotoStudio
extends Node
## Photo mode: hides the HUD so you can frame the restaurant, then "Take photo" saves a picture.
## Every photo goes in the in-game Album (the newest 24 are kept). It is also saved for you to
## keep: in the Pictures folder (Android phones/tablets and computers, under "Bistro Tycoon"),
## or as a download in a web browser.

const DIR := "user://photos"
const KEEP := 24

var game
var active := false
var _layer: CanvasLayer
var _bar: HBoxContainer
var _note: Label
var _flash: ColorRect
var _album: Control
var _note_tw: Tween


func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 15
	add_child(_layer)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_flash)
	_note = game._label("", 16, Color("fff3df"))
	_note.add_theme_constant_override("outline_size", 8)
	_note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_note.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.offset_top = 18
	_note.visible = false
	_layer.add_child(_note)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 12)
	_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.offset_bottom = -18
	_bar.visible = false
	_layer.add_child(_bar)
	var shoot: Button = game._button(tr("Take photo"), Vector2(190, 56))
	shoot.add_theme_stylebox_override("normal", game._style(Color("5d9b25"), 14, Color("b8e986")))
	shoot.pressed.connect(take_photo)
	var album: Button = game._button(tr("Album"), Vector2(130, 56))
	album.pressed.connect(show_album)
	var done: Button = game._button(tr("Done"), Vector2(110, 56))
	done.pressed.connect(leave)
	for b in [album, shoot, done]:
		_bar.add_child(b)


func enter() -> void:
	game.ui.close_all()
	active = true
	game.hud.visible = false
	_bar.visible = true
	_say(tr("Photo mode: move the camera, then tap Take photo"), 3.0)


func leave() -> void:
	active = false
	_bar.visible = false
	_note.visible = false
	if _album:
		_album.queue_free()
		_album = null
	game.hud.visible = true


func _say(text: String, hold := 2.5) -> void:
	_note.text = text
	_note.visible = true
	_note.modulate.a = 1.0
	_note.reset_size()
	_note.offset_left = -_note.size.x * 0.5
	_note.offset_right = _note.size.x * 0.5
	if _note_tw:
		_note_tw.kill()
	_note_tw = create_tween()
	_note_tw.tween_interval(hold)
	_note_tw.tween_property(_note, "modulate:a", 0.0, 0.6)


## Hides the buttons for a frame, grabs the screen, saves it and flashes like a camera.
func take_photo() -> void:
	_bar.visible = false
	_note.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	_bar.visible = true
	game.sfx("build_select")   # a soft click, like a shutter
	_flash.color.a = 0.8
	create_tween().tween_property(_flash, "color:a", 0.0, 0.35)
	var name := "bistro_%s.png" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(DIR)
	img.save_png(DIR + "/" + name)
	_trim_album()
	_say(_export(img, name), 3.5)


## Saves a copy the player can keep outside the game; returns what to tell them.
func _export(img: Image, name: String) -> String:
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(img.save_png_to_buffer(), name, "image/png")
		return tr("Photo saved: check your downloads")
	var pics := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if pics != "":
		var dir := pics.path_join("Bistro Tycoon")
		DirAccess.make_dir_recursive_absolute(dir)
		if img.save_png(dir.path_join(name)) == OK:
			return tr("Photo saved to Pictures/Bistro Tycoon (and the Album)")
	return tr("Photo saved in the Album")


func _photos() -> Array:
	var files: Array = []
	var d := DirAccess.open(DIR)
	if d == null:
		return files
	for f in d.get_files():
		if f.ends_with(".png"):
			files.append(f)
	files.sort()
	files.reverse()   # newest first (the names are dated)
	return files


func _trim_album() -> void:
	var files := _photos()
	for i in range(KEEP, files.size()):
		DirAccess.remove_absolute(DIR + "/" + files[i])


## The Album: the latest photos as thumbnails; tap one to see it big.
func show_album() -> void:
	if _album:
		_album.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(dim)
	_album = dim
	_bar.visible = false
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = game._style(Color(0.12, 0.08, 0.06, 0.98), 18, Color("e0a84a"))
	sb.set_content_margin_all(16)
	p.add_theme_stylebox_override("panel", sb)
	dim.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	var files := _photos()
	vb.add_child(game._label(tr("Photo album  (%d)") % files.size(), 22, Color("ffd34d")))
	var big := TextureRect.new()
	big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	big.custom_minimum_size = Vector2(minf(vs.x - 80, 620), minf(vs.y * 0.45, 360))
	big.visible = false
	vb.add_child(big)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(minf(vs.x - 80, 620), minf(vs.y * 0.32, 260) if not files.is_empty() else 40)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	TouchScroll.instance.register(scroll)
	var grid := GridContainer.new()
	grid.columns = 4 if vs.x > 700 else 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	if files.is_empty():
		vb.add_child(game._label(tr("No photos yet. Tap Take photo to snap your restaurant!"), 15, Color(0.86, 0.8, 0.72)))
	for f in files:
		var img := Image.load_from_file(DIR + "/" + f)
		if img == null or img.is_empty():
			continue
		var full := ImageTexture.create_from_image(img)
		var th := img.duplicate()
		th.resize(240, int(240.0 * img.get_height() / maxf(img.get_width(), 1.0)), Image.INTERPOLATE_BILINEAR)
		var b := TextureButton.new()
		b.texture_normal = ImageTexture.create_from_image(th)
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.custom_minimum_size = Vector2(140, 88)
		b.pressed.connect(func():
			big.texture = full
			big.visible = true
			p.reset_size()
			p.position = (get_viewport().get_visible_rect().size - p.size) * 0.5)
		grid.add_child(b)
	var close: Button = game._button(tr("Close"), Vector2(150, 48))
	close.pressed.connect(func():
		dim.queue_free()
		_album = null
		if active:
			_bar.visible = true)
	vb.add_child(close)
	p.reset_size()
	(func():
		p.position = (get_viewport().get_visible_rect().size - p.size) * 0.5).call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not active or _album:
		return
	# Escape / Back leaves photo mode (taps on the scene just look around)
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_BACK]:
		leave()
		get_viewport().set_input_as_handled()
