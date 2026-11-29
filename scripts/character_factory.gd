class_name BistroCharacterFactory
extends Node
## Character factory for Bistro Tycoon, adapted from the 120-model pack's
## godot_integration/character_factory.gd.
##
## It reads assets/characters/models_catalog.json (120 chefs, waitstaff, customers and VIPs)
## and spawns each one's premium chibi model from assets/characters/chibi/<id>.glb (built by
## tools/build_chibi.gd from scripts/chibi.gd: a sculpted, skinned mesh on the shared humanoid
## rig with its hat, face accessory and prop as separate meshes). If a GLB is missing the model
## is built on the fly. The API matches the original factory, and every spawned model carries
## its catalog entry as the "character_data" meta, including gameplay_stats.

@export var base_assets_dir: String = "res://assets/characters"

const CH := "res://addons/kaykit_character_pack_adventures/Characters/gltf/"
const DEFAULT_STATS := {"spawn_weight": 1.0, "tip_multiplier": 1.0, "walk_speed_mult": 1.0, "patience_mult": 1.0}

var _catalog: Array = []
var _by_id := {}
var _by_category: Dictionary = {"chefs": [], "waitstaff": [], "customers": [], "vips": []}
var _scene_cache: Dictionary = {}


func _init() -> void:
	load_catalog()


func load_catalog() -> void:
	var json_path := base_assets_dir.path_join("models_catalog.json")
	if not FileAccess.file_exists(json_path):
		push_error("BistroCharacterFactory: Missing catalog at " + json_path)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("models"):
		push_error("BistroCharacterFactory: Invalid JSON format.")
		return
	_catalog = parsed["models"]
	_by_id.clear()
	for cat in _by_category.keys():
		_by_category[cat].clear()
	for entry in _catalog:
		_by_id[entry["id"]] = entry
		var cat: String = entry.get("category", "customers")
		if _by_category.has(cat):
			_by_category[cat].append(entry)


func entries(category: String) -> Array:
	return _by_category.get(category, [])


func entry_by_id(model_id: String) -> Dictionary:
	return _by_id.get(model_id, {})


static func stats_of(entry: Dictionary) -> Dictionary:
	var s := DEFAULT_STATS.duplicate()
	s.merge(entry.get("gameplay_stats", {}), true)
	return s


## Picks a catalog entry, weighted by gameplay_stats.spawn_weight. `exclude` skips ids already in use.
func pick_entry(category: String, weighted := true, exclude: Array = [], discovered: Dictionary = {}) -> Dictionary:
	var pool: Array = _by_category.get(category, []).filter(func(e): return not e["id"] in exclude)
	if pool.is_empty():
		pool = _by_category.get(category, [])
	if pool.is_empty():
		return {}
	if not weighted:
		return pool.pick_random()
	# characters you haven't met yet show up a bit more often (Guestbook)
	var weight := func(item): return float(stats_of(item).spawn_weight) * (0.6 if discovered.has(item["id"]) else 1.0)
	var total := 0.0
	for item in pool:
		total += weight.call(item)
	var roll := randf() * total
	var acc := 0.0
	for item in pool:
		acc += weight.call(item)
		if roll <= acc:
			return item
	return pool.back()


# ------------------------------------------------- original factory API
func spawn_by_id(model_id: String) -> Node3D:
	if not _by_id.has(model_id):
		push_warning("BistroCharacterFactory: Model ID not found: " + model_id)
		return null
	return instantiate_entry(_by_id[model_id])


func spawn_random_from_category(category: String, weighted: bool = true) -> Node3D:
	var e := pick_entry(category, weighted)
	return null if e.is_empty() else instantiate_entry(e)


func spawn_chef() -> Node3D:
	return spawn_random_from_category("chefs", false)


func spawn_waitstaff() -> Node3D:
	return spawn_random_from_category("waitstaff", false)


func spawn_customer(include_vip_chance: float = 0.12) -> Node3D:
	if randf() < include_vip_chance:
		return spawn_random_from_category("vips", true)
	return spawn_random_from_category("customers", true)


func spawn_vip() -> Node3D:
	return spawn_random_from_category("vips", true)


const CHIBI_DIR := "res://assets/characters/chibi/"


func instantiate_entry(entry: Dictionary) -> Node3D:
	var look := Outfits.from_catalog(entry)
	var path: String = CHIBI_DIR + str(entry.get("id", "")) + ".glb"
	var instance: Node3D
	if ResourceLoader.exists(path):
		if not _scene_cache.has(path):
			var scene: PackedScene = load(path)
			_scene_cache[path] = scene
			_crisp_palette(scene.instantiate())
		instance = _scene_cache[path].instantiate()
		_ensure_animations(instance)
	else:
		instance = Chibi.create(entry)
	instance.scale = Vector3.ONE * look.scale
	instance.set_meta("character_data", entry)
	instance.set_meta("look", look)
	return instance


## All 120 characters share one rig and identical animations, so only the reference model keeps
## them in its file (the others are imported without animations, which makes the game download
## about 15 MB smaller); each character gets an AnimationPlayer playing the shared set.
const ANIM_SOURCE := "res://assets/characters/chibi/chef_01_head_chef_classic.glb"
static var _shared_anims: AnimationLibrary


static func _ensure_animations(instance: Node) -> void:
	if instance.find_child("AnimationPlayer", true, false):
		return
	if _shared_anims == null:
		var ref: Node = load(ANIM_SOURCE).instantiate()
		var rap: AnimationPlayer = ref.find_child("AnimationPlayer", true, false)
		_shared_anims = rap.get_animation_library("") if rap else null
		ref.free()
	if _shared_anims == null:
		return
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	instance.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", _shared_anims)


## The chibi materials sample a small colour palette: nearest filtering keeps colours exact at
## any distance. Materials are shared by every instance, so this runs once per model.
static func _crisp_palette(probe: Node) -> void:
	for mi in probe.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if m:
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	probe.free()


## Call every frame for a character's movement and idle states. The original pack swung
## separate limb nodes; these characters are rigged, so this drives their skeletal walk and
## idle cycles instead, with the walk sped up by walk_speed_mult.
static func animate_character(model_root: Node3D, _time_sec: float, is_moving: bool) -> void:
	if model_root == null:
		return
	var ap: AnimationPlayer
	if model_root.has_meta("anim_player"):
		ap = model_root.get_meta("anim_player")
	else:
		ap = model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
		model_root.set_meta("anim_player", ap)
	if ap == null:
		return
	var wanted := "Walking_A" if is_moving else "Idle"
	var speed := 1.0
	if is_moving and model_root.has_meta("character_data"):
		speed = float(stats_of(model_root.get_meta("character_data")).walk_speed_mult)
	ap.speed_scale = speed
	if ap.current_animation != wanted:
		ap.get_animation(wanted).loop_mode = Animation.LOOP_LINEAR
		ap.play(wanted, 0.2)
