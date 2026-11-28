extends SceneTree
## Builds every character in assets/characters/models_catalog.json as a chibi model and
## exports it to assets/characters/chibi/<id>.glb (skinned mesh + shared humanoid rig +
## animations + separate hat / face accessory / prop meshes + embedded palette texture).
## Run: godot --headless -s tools/build_chibi.gd [-- --only=id1,id2]
## then:  godot --headless --import

const OUT_DIR := "res://assets/characters/chibi"


func _initialize() -> void:
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/models_catalog.json"))
	var report: Array = []
	var total_verts := 0
	for entry in data.models:
		if not only.is_empty() and not entry.id in only:
			continue
		var node := Chibi.create(entry)
		root.add_child(node)
		var verts := 0
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				verts += mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size()
		total_verts += verts
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_scene(node, state)
		if err == OK:
			err = doc.write_to_filesystem(state, ProjectSettings.globalize_path("%s/%s.glb" % [OUT_DIR, entry.id]))
		report.append("%s  verts %d  %s" % [entry.id, verts, "ok" if err == OK else "ERROR %d" % err])
		node.queue_free()
	for r in report:
		print(r)
	print("exported %d characters, average %d vertices" % [report.size(), total_verts / maxi(report.size(), 1)])
	quit()
