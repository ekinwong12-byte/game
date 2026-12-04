class_name SaveTransfer
extends Node
## Moving a restaurant to another phone or computer (Settings > Save file):
## - Export save: a .json file (downloaded in the browser; a file dialog in the app)
## - Import save: pick such a file on the other device
## - Save code: the save as text to copy and paste (works everywhere, e.g. send it to yourself)

var game
var _js_callback          # keeps the browser callback alive
var _dialog: FileDialog


func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS


func _file_name() -> String:
	var n: String = str(game.shown_name()).to_lower().replace(" ", "_")
	var safe := ""
	for ch in n:
		if ch.unicode_at(0) < 128 and (ch.is_valid_identifier() or ch.is_valid_int()):
			safe += ch
	return "%s_day%d.json" % [safe if safe != "" else "bistro", game.day]


func export_save() -> void:
	var text: String = game.save_text()
	if text == "":
		return
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), _file_name(), "application/json")
		game.show_toast(tr("Save downloaded: %s") % _file_name())
		return
	_open_dialog(FileDialog.FILE_MODE_SAVE_FILE, func(path: String):
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			game.show_toast(tr("Couldn't save the file there"))
			return
		f.store_string(text)
		f.close()
		game.show_toast(tr("Save exported")))


func import_save() -> void:
	if OS.has_feature("web"):
		# a hidden file picker in the page; the chosen file's text comes back to _on_text
		_js_callback = JavaScriptBridge.create_callback(func(args): _on_text(str(args[0])))
		JavaScriptBridge.get_interface("window").bistroImport = _js_callback
		# browsers (iPhone Safari above all) only open a file picker from a real tap on the page,
		# so a small page panel with a "Choose save file" button is shown over the game
		var labels := JSON.stringify([tr("Import save"), tr("Choose save file"), tr("Cancel")])
		JavaScriptBridge.eval("""
			(function (t) {
				var old = document.getElementById('bistro-import-box');
				if (old) old.remove();
				var box = document.createElement('div');
				box.id = 'bistro-import-box';
				box.style.cssText = 'position:fixed;inset:0;z-index:1000;display:flex;align-items:center;justify-content:center;background:rgba(0,0,0,.55);font-family:sans-serif';
				box.innerHTML = '<div style="background:#2a1d15;border:3px solid #e0a84a;border-radius:16px;padding:22px 26px;text-align:center;color:#f3e6d3;min-width:260px">'
					+ '<div id="bistro-t" style="color:#ffd34d;font-size:22px;font-weight:bold;margin-bottom:16px"></div>'
					+ '<label style="display:block;background:#f5a62b;color:#432b25;font-size:20px;font-weight:bold;padding:14px 18px;border-radius:12px;cursor:pointer">'
					+ '<span id="bistro-c"></span><input id="bistro-f" type="file" accept=".json,.txt,application/json,text/plain" style="display:none"></label>'
					+ '<button id="bistro-x" style="margin-top:14px;background:#3a2a1f;color:#f3e6d3;border:2px solid #e0a84a;border-radius:10px;font-size:17px;padding:8px 18px"></button></div>';
				document.body.appendChild(box);
				document.getElementById('bistro-t').textContent = t[0];
				document.getElementById('bistro-c').textContent = t[1];
				document.getElementById('bistro-x').textContent = t[2];
				document.getElementById('bistro-x').onclick = function () { box.remove(); };
				document.getElementById('bistro-f').onchange = function (e) {
					var f = e.target.files[0];
					box.remove();
					if (!f) return;
					var r = new FileReader();
					r.onload = function () { window.bistroImport(r.result); };
					r.readAsText(f);
				};
			})(%s);
		""" % labels, true)
		return
	_open_dialog(FileDialog.FILE_MODE_OPEN_FILE, func(path: String):
		_on_text(FileAccess.get_file_as_string(path)))


func _open_dialog(mode: FileDialog.FileMode, done: Callable) -> void:
	if _dialog:
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.file_mode = mode
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.use_native_dialog = true
	_dialog.filters = PackedStringArray(["*.json ; Bistro Tycoon save", "*.txt ; Save code"])
	_dialog.current_file = _file_name()
	_dialog.title = tr("Export save") if mode == FileDialog.FILE_MODE_SAVE_FILE else tr("Import save")
	_dialog.file_selected.connect(done)
	add_child(_dialog)
	_dialog.popup_centered_ratio(0.7)


## A save file's text or a save code arrived: check it, ask, then open that restaurant.
func _on_text(text: String) -> void:
	var data: Dictionary = game.parse_save(text)
	if data.is_empty():
		game.show_toast(tr("That isn't a Bistro Tycoon save"))
		return
	var who: String = "%s, %s %d, %s %d" % [str(data.get("name", "Bistro")), tr("level"), int(data.get("level", 1)), tr("day"), int(data.get("day", 1))]
	game.ui.confirm(game.hud, tr("Load this restaurant?\n%s\nThe restaurant on this device will be replaced.") % who,
		tr("Load"), func(): game.import_save(data))


# ------------------------------------------------------------------- save code
var _code_panel: PanelContainer


func show_code() -> void:
	if is_instance_valid(_code_panel) and _code_panel.visible and not _code_panel.is_queued_for_deletion():
		return     # (already open: don't stack another)
	var p: PanelContainer = game.ui._panel(tr("SAVE CODE"))
	_code_panel = p
	var vb: VBoxContainer = p.get_child(0)
	var info: Label = game._label(tr("Copy this code and paste it on your other device (Settings > Save file > Save code). To load a code, paste it here instead."), 14, Color(0.85, 0.8, 0.72))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(520, 0)
	vb.add_child(info)
	var box := TextEdit.new()
	box.text = game.save_code()
	box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.custom_minimum_size = Vector2(520, 150)
	box.add_theme_font_size_override("font_size", 12)
	vb.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	var copy: Button = game._button(tr("Copy code"))
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(box.text)
		box.select_all()
		game.show_toast(tr("Save code copied")))
	row.add_child(copy)
	var paste: Button = game._button(tr("Paste"))
	paste.pressed.connect(func():
		var clip := DisplayServer.clipboard_get()
		if clip.strip_edges() != "":
			box.text = clip)
	row.add_child(paste)
	var load_b: Button = game._button(tr("Load this code"))
	load_b.pressed.connect(func(): _on_text(box.text))
	row.add_child(load_b)
	p.visibility_changed.connect(func():
		if not p.visible:
			p.queue_free())   # the Close button hides it; it is rebuilt fresh each time
	p.visible = true
	game.ui._center(p)
