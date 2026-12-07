extends Node3D
## Builds Pawprint Isle and keeps it alive: houses, trees, villagers, the market,
## bugs and fish that come and go with the clock, and everything you plant or place.

const FruitTree := preload("res://scripts/fruit_tree.gd")
const Pickup := preload("res://scripts/pickup.gd")
const Rock := preload("res://scripts/rock.gd")
const Bug := preload("res://scripts/bug.gd")
const FishShadow := preload("res://scripts/fish_shadow.gd")
const Villager := preload("res://scripts/villager.gd")
const Prop := preload("res://scripts/prop.gd")
const Player := preload("res://scripts/player.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const Hud := preload("res://scripts/hud.gd")
const HomeInterior := preload("res://scripts/home_interior.gd")

const MAX_BUGS := 9
const MAX_SEA_FISH := 8
const MAX_POND_FISH := 3

var sky: SkyClock
var island: Island
var player      # player.gd
var camera      # camera_rig.gd
var hud         # hud.gd
var home        # home_interior.gd
var rng := RandomNumberGenerator.new()
var _blocked_spots: Array = []      # [Vector2 centre, radius] where nothing wild should grow
var _spawn_timer := 0.0
var _day_seen := ""
var _daily_nodes: Array = []


func _ready() -> void:
	Game.world = self
	rng.randomize()
	sky = SkyClock.new()
	add_child(sky)
	island = Island.new()
	island.name = "Island"
	add_child(island)
	Game.island = island
	island.build()

	_build_town()
	home = HomeInterior.new()
	home.name = "HomeInterior"
	add_child(home)
	_build_nature()
	_restore_player_changes()
	_spawn_daily()

	player = Player.new()
	player.name = "Player"
	add_child(player)
	Game.player = player
	var start := Data.PLAYER_HOME + Vector2(0, 3.5)
	if Game.saved_player_pos is Vector2 and island.is_walkable(Game.saved_player_pos.x, Game.saved_player_pos.y):
		start = Game.saved_player_pos
	player.global_position = Vector3(start.x, island.height_at(start.x, start.y), start.y)

	camera = CameraRig.new()
	camera.target = player
	add_child(camera)

	hud = Hud.new()
	add_child(hud)
	Game.hud = hud

	for i in range(6):
		_spawn_critters()
	if Game.player_name == "":
		hud.open_creator(true)
	else:
		hud.show_toast("Welcome back to Pawprint Isle, %s!" % Game.player_name)


func _process(delta: float) -> void:
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = 2.0
		_spawn_critters()
		if Game.day_key != _day_seen:
			_spawn_daily()


# ---------------------------------------------------------------------------------------------
# Town
# ---------------------------------------------------------------------------------------------

## Every front door faces the camera (+Z), like a storybook street.
func _facing_plaza(_home: Vector2) -> float:
	return 0.0


func _build_house(home: Vector2, wall: Color, roof: Color, label: String, door_text: String, door_kind := "door") -> void:
	var body := StaticBody3D.new()
	add_child(body)
	body.global_position = Vector3(home.x, island.height_at(home.x, home.y), home.y)
	body.rotation.y = _facing_plaza(home)
	body.add_child(Models.build_house(wall, roof, label))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.1, 2.4, 2.9)
	cs.shape = bs
	cs.position.y = 1.2
	body.add_child(cs)
	var door := Prop.new()
	door.kind = door_kind
	door.label = door_text
	door.radius = 0.0
	door.reach = 1.6
	body.add_child(door)
	door.position = Vector3(0, 0, 1.75)
	_blocked_spots.append([home, 6.5])


func _build_town() -> void:
	# Your house, with the wardrobe beside it.
	_build_house(Data.PLAYER_HOME, Color(1.0, 0.96, 0.88), Color(0.95, 0.55, 0.45), "Home", "", "home_door")
	var rot := _facing_plaza(Data.PLAYER_HOME)
	var side := Vector3(2.6, 0, 0.9).rotated(Vector3.UP, rot)
	var wardrobe := Prop.new()
	wardrobe.kind = "wardrobe"
	wardrobe.radius = 0.6
	add_child(wardrobe)
	var wp := Vector3(Data.PLAYER_HOME.x, 0, Data.PLAYER_HOME.y) + side
	wardrobe.global_position = Vector3(wp.x, island.height_at(wp.x, wp.z), wp.z)
	wardrobe.rotation.y = rot

	# Neighbours' houses and the neighbours themselves.
	for v in Data.VILLAGERS:
		var home: Vector2 = v["home"]
		_build_house(home, v["wall"], v["roof"], str(v["name"]),
			"%s's house. Knock knock... Nobody's home. They must be out exploring!" % v["name"])
		var vil := Villager.new()
		vil.data = v
		var p := home + Vector2(0, 3.5)
		vil.position = Vector3(p.x, 0, p.y)
		add_child(vil)

	# The plaza: market stall with Hazel, a fountain and a notice board.
	var stall := StaticBody3D.new()
	add_child(stall)
	stall.global_position = Vector3(0, 0, -4.0)
	stall.add_child(Models.build_stall())
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.2, 1.2, 2.2)
	cs.shape = bs
	cs.position = Vector3(0, 0.6, 0.1)
	stall.add_child(cs)
	var hazel := Villager.new()
	hazel.data = Data.SHOPKEEPER
	hazel.reach = 2.8
	hazel.position = Vector3(0, 0, -4.5)
	add_child(hazel)

	_build_fountain(Vector3(0, 0, 2.5))
	var board := Prop.new()
	board.kind = "sign"
	board.radius = 0.35
	board.label = "ISLAND NEWS: Fireflies have been spotted over the pond after dark! Bramble asks everyone to please stop running through the flower beds."
	add_child(board)
	board.global_position = Vector3(5.2, 0, -1.5)
	board.rotation.y = -0.5
	Models.part(board, Models.box(Vector3(1.3, 0.9, 0.08)), Color(0.75, 0.55, 0.35), Vector3(0, 1.15, 0))
	Models.part(board, Models.box(Vector3(1.1, 0.7, 0.1)), Color(1.0, 0.96, 0.85), Vector3(0, 1.15, 0.0))
	for x in [-0.55, 0.55]:
		Models.part(board, Models.cylinder(0.05, 0.05, 1.2, 6), Color(0.6, 0.42, 0.28), Vector3(x, 0.6, 0))
	_blocked_spots.append([Data.PLAZA, 9.5])
	_blocked_spots.append([Data.POND, Data.POND_RADIUS + 3.0])


func _build_fountain(at: Vector3) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	body.global_position = at
	Models.blob_shadow(body, 1.6)
	Models.part(body, Models.cylinder(1.4, 1.5, 0.5, 20), Color(0.85, 0.82, 0.78), Vector3(0, 0.25, 0))
	Models.part(body, Models.cylinder(1.2, 1.2, 0.05, 20), Color(0.45, 0.8, 0.95, 0.85), Vector3(0, 0.47, 0))
	Models.part(body, Models.cylinder(0.18, 0.25, 1.0, 10), Color(0.85, 0.82, 0.78), Vector3(0, 0.8, 0))
	Models.part(body, Models.cylinder(0.55, 0.4, 0.2, 14), Color(0.85, 0.82, 0.78), Vector3(0, 1.3, 0))
	Models.part(body, Models.sphere(0.2), Color(0.55, 0.88, 1.0, 0.8), Vector3(0, 1.5, 0), Vector3(1, 1.3, 1))
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.5
	cyl.height = 1.0
	cs.shape = cyl
	cs.position.y = 0.5
	body.add_child(cs)


# ---------------------------------------------------------------------------------------------
# Nature (the same every time: generated from a fixed seed)
# ---------------------------------------------------------------------------------------------

func _free_spot(p: Vector2, gap: float, taken: Array) -> bool:
	for b in _blocked_spots:
		if p.distance_to(b[0]) < float(b[1]):
			return false
	if island.path_distance(p.x, p.y) < 1.8:
		return false
	for q in taken:
		if p.distance_to(q) < gap:
			return false
	return true


func _build_nature() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 2024
	var taken: Array = []
	var n := 0
	var tries := 0
	while n < 58 and tries < 2000:
		tries += 1
		var p := island.random_spot("grass", r)
		if p == Vector2.INF or not _free_spot(p, 3.4, taken) or island.inland(p.x, p.y) < Island.BEACH + 2.0:
			continue
		taken.append(p)
		var roll := r.randf()
		var kind := "round"
		var fruit := ""
		if roll < 0.45:
			fruit = Data.NATIVE_FRUIT[r.randi() % Data.NATIVE_FRUIT.size()]
		elif roll > 0.78:
			kind = "cedar"
		_add_tree("t%d" % n, kind, fruit, p, -1.0)
		n += 1
	# Palms with coconuts along the beach.
	var palms := 0
	tries = 0
	while palms < 12 and tries < 1000:
		tries += 1
		var a := r.randf() * TAU
		var dist := island.shore_radius(cos(a), sin(a))
		var p2 := Vector2(cos(a), sin(a)) * (dist - r.randf_range(3.2, 5.0))
		if not island.is_walkable(p2.x, p2.y) or not _free_spot(p2, 6.0, taken):
			continue
		taken.append(p2)
		_add_tree("palm%d" % palms, "palm", "coconut", p2, -1.0)
		palms += 1
	# Rocks
	var rocks := 0
	tries = 0
	while rocks < 7 and tries < 500:
		tries += 1
		var p3 := island.random_spot("grass", r)
		if p3 == Vector2.INF or not _free_spot(p3, 4.0, taken):
			continue
		taken.append(p3)
		var rock := Rock.new()
		rock.key = "r%d" % rocks
		add_child(rock)
		rock.global_position = Vector3(p3.x, island.height_at(p3.x, p3.y), p3.y)
		rocks += 1
	_blocked_spots.append_array(taken.map(func(q): return [q, 1.5]))


func _add_tree(key: String, kind: String, fruit: String, p: Vector2, planted_at: float) -> Node:
	var t := FruitTree.new()
	t.key = key
	t.kind = kind
	t.fruit = fruit
	t.planted_at = planted_at
	add_child(t)
	t.global_position = Vector3(p.x, island.height_at(p.x, p.y), p.y)
	t.rotation.y = float(hash(key) % 628) / 100.0
	return t


## Wild flowers and beach shells: a fresh set every day.
func _spawn_daily() -> void:
	_day_seen = Game.day_key
	for nd in _daily_nodes:
		if is_instance_valid(nd):
			nd.queue_free()
	_daily_nodes.clear()
	var r := RandomNumberGenerator.new()
	r.seed = 99
	# Flower patches are always in the same places; they regrow each day.
	var patches := 0
	var tries := 0
	while patches < 16 and tries < 800:
		tries += 1
		var c := island.random_spot("grass", r)
		if c == Vector2.INF or not _free_spot(c, 0.0, []):
			continue
		var fid: String = Data.WILD_FLOWERS[r.randi() % Data.WILD_FLOWERS.size()]
		for k in range(3):
			var p := c + Vector2(r.randf_range(-0.9, 0.9), r.randf_range(-0.9, 0.9))
			var key := "flower_%d_%d" % [patches, k]
			if not Game.did_today(key):
				var f = spawn_pickup(fid, Vector3(p.x, 0, p.y))
				f.save_key = key
				f.add_to_group("wild_flower")
				_daily_nodes.append(f)
		patches += 1
	# Shells wash up in different places every day.
	r.seed = hash(Game.day_key)
	var shells := 0
	tries = 0
	while shells < 9 and tries < 400:
		tries += 1
		var sp := island.random_spot("beach", r)
		if sp == Vector2.INF:
			continue
		var w := r.randf() * 21.0
		var sid: String = Data.SHELLS[0]
		for i in range(Data.SHELLS.size()):
			w -= float(Data.SHELL_WEIGHTS[i])
			if w <= 0.0:
				sid = Data.SHELLS[i]
				break
		var skey := "shell_%d" % shells
		shells += 1
		if Game.did_today(skey):
			continue
		var s = spawn_pickup(sid, Vector3(sp.x, 0, sp.y))
		s.save_key = skey
		_daily_nodes.append(s)


# ---------------------------------------------------------------------------------------------
# Things you changed: planted trees and flowers, placed decor
# ---------------------------------------------------------------------------------------------

func _restore_player_changes() -> void:
	if not Game.home_init:
		Game.home_init = true
		for s in Data.STARTER_HOME:
			Game.home_placed.append({"id": s["id"], "x": Island.INTERIOR.x + float(s["x"]), "z": Island.INTERIOR.z + float(s["z"]),
				"r": float(s["r"]), "k": "start_%s" % s["id"]})
	for e in Game.placed:
		_spawn_decor(e)
	for e in Game.home_placed:
		_spawn_decor(e)
	for e in Game.planted:
		_spawn_planted(e)


func _spawn_decor(e: Dictionary) -> void:
	var d := Prop.new()
	d.kind = "decor"
	d.item_id = str(e["id"])
	d.radius = clampf(float(Data.item(d.item_id).get("size", 1.0)) * 0.35, 0.25, 0.9)
	if Data.item(d.item_id).get("flat", false):
		d.radius = 0.0    # rugs and cushions: walk right over them
	d.set_meta("key", str(e.get("k", "")))
	add_child(d)
	var x := float(e["x"])
	var z := float(e["z"])
	d.global_position = Vector3(x, island.height_at(x, z), z)
	d.rotation.y = float(e.get("r", 0.0))


func _spawn_planted(e: Dictionary) -> void:
	var x := float(e["x"])
	var z := float(e["z"])
	if str(e["kind"]) == "tree":
		_add_tree(str(e["key"]), "round", str(e["fruit"]), Vector2(x, z), float(e["t"]))
	else:
		var f = spawn_pickup(str(e["flower"]), Vector3(x, 0, z))
		f.set_meta("planted_key", str(e["key"]))
		f.add_to_group("wild_flower")


func spawn_pickup(id: String, to: Vector3, from = null):
	var p := Pickup.new()
	p.item_id = id
	add_child(p)
	to.y = island.height_at(to.x, to.z)
	if from is Vector3:
		p.drop(from, to)
	else:
		p.global_position = to
	return p


func _decor_entry(node: Node) -> Dictionary:
	var key := str(node.get_meta("key", ""))
	for list in [Game.placed, Game.home_placed]:
		for e in list:
			if str(e.get("k", "")) == key:
				return e
	return {}


func remove_decor(node: Node) -> void:
	var e := _decor_entry(node)
	Game.placed.erase(e)
	Game.home_placed.erase(e)
	node.queue_free()
	Game.save_game()


## Turns placed furniture a quarter turn.
func rotate_decor(node: Node3D) -> void:
	node.rotation.y = wrapf(node.rotation.y + PI / 2.0, -PI, PI)
	Sound.play("place", -6.0, 1.3)
	var e := _decor_entry(node)
	if not e.is_empty():
		e["r"] = node.rotation.y
	Game.save_game()


# ---------------------------------------------------------------------------------------------
# Going in and out of your house
# ---------------------------------------------------------------------------------------------

func is_inside() -> bool:
	return player != null and island.in_interior(player.global_position.x, player.global_position.z)


func enter_home() -> void:
	hud.fade_through(_teleport.bind(Island.INTERIOR + Vector3(0, 0, 2.6), Vector3(0, 0, -1)))


func exit_home() -> void:
	var dir := Vector2(0, 1)
	var out := Data.PLAYER_HOME + dir * 3.2
	hud.fade_through(_teleport.bind(Vector3(out.x, island.height_at(out.x, out.y), out.y), Vector3(dir.x, 0, dir.y)))


func _teleport(to: Vector3, face: Vector3) -> void:
	player.global_position = to
	player.velocity = Vector3.ZERO
	player.facing = face.normalized()
	player.model.rotation.y = atan2(face.x, face.z)
	camera.snap()
	Game.save_game()


## Called when a planted flower is picked.
func unplant(key: String) -> void:
	for i in range(Game.planted.size()):
		if str(Game.planted[i].get("key", "")) == key:
			Game.planted.remove_at(i)
			return


func _spot_is_free(p: Vector3, gap: float) -> bool:
	if not island.is_walkable(p.x, p.z) or island.height_at(p.x, p.z) < Island.WATER_Y + 0.05:
		return false
	for n in get_tree().get_nodes_in_group("interactable"):
		if n == player or n.is_in_group("bug"):
			continue
		var q: Vector3 = n.global_position
		if Vector2(q.x - p.x, q.z - p.z).length() < gap:
			return false
	return true


## The bag's "Place it here" / "Plant it here" / "Drop" buttons.
func use_from_bag(what: String, id: String) -> void:
	var spot: Vector3 = player.front_spot(1.5)
	var it := Data.item(id)
	var key := "%d_%d" % [int(Game.now_unix()), rng.randi() % 100000]
	match what:
		"place":
			var inside := is_inside()
			var gap := 0.4 if Data.item(id).get("flat", false) else 1.0
			if not _spot_is_free(spot, gap) or (inside and not island.in_interior(spot.x, spot.z, 0.45)):
				hud.show_toast("There's no room here. Try an open spot!")
				return
			Game.remove_item(id)
			var snapped_rot := snappedf(atan2(player.facing.x, player.facing.z) + PI, PI / 2.0)
			var e := {"id": id, "x": spot.x, "z": spot.z, "r": snapped_rot, "k": key}
			if inside:
				Game.home_placed.append(e)
			else:
				Game.placed.append(e)
			_spawn_decor(e)
			Sound.play("place")
			hud.show_toast("Placed the %s!" % it["name"])
		"plant":
			if is_inside():
				hud.show_toast("Plants need sunshine! Let's plant this outside.")
				return
			var kind := str(it["kind"])
			var makes_tree := kind == "fruit" or id == "peach_sapling"
			if not _spot_is_free(spot, 2.5 if makes_tree else 0.6) or not island.is_grass(spot.x, spot.z):
				hud.show_toast("You can only plant on open grass.")
				return
			if makes_tree and island.path_distance(spot.x, spot.z) < 1.5:
				hud.show_toast("Let's not plant a tree in the middle of the path!")
				return
			Game.remove_item(id)
			var e2 := {}
			if makes_tree:
				var fruit := id if kind == "fruit" else str(it.get("grows", "peach"))
				e2 = {"kind": "tree", "fruit": fruit, "x": spot.x, "z": spot.z, "t": Game.now_unix(), "key": "p" + key}
				hud.show_toast("You planted a %s! It'll grow into a tree in a few hours." % it["name"])
			else:
				var flower := id if kind == "flower" else str(it.get("grows", "tulip"))
				e2 = {"kind": "flower", "flower": flower, "x": spot.x, "z": spot.z, "key": "f" + key}
				hud.show_toast("You planted a %s!" % Data.item_name(flower))
			Game.planted.append(e2)
			_spawn_planted(e2)
			Sound.play("place", -4.0, 1.4)
		"drop":
			if not island.is_walkable(spot.x, spot.z):
				spot = player.global_position
			Game.remove_item(id)
			spawn_pickup(id, spot, player.global_position + Vector3(0, 0.8, 0))
	Game.save_game()


# ---------------------------------------------------------------------------------------------
# Bugs and fish
# ---------------------------------------------------------------------------------------------

func nearest_fish(at: Vector3, radius: float) -> Node:
	var best: Node = null
	var bd := radius
	for f in get_tree().get_nodes_in_group("fish"):
		if f.state != "free":
			continue
		var d: float = Vector2(f.global_position.x - at.x, f.global_position.z - at.z).length()
		if d < bd:
			bd = d
			best = f
	return best


func _spawn_critters() -> void:
	var hour: float = Game.hour()
	if get_tree().get_nodes_in_group("bug").size() < MAX_BUGS:
		var sid := Data.roll_critter("bug", "", "", hour, rng)
		if sid != "":
			var anchor := _bug_anchor(str(Data.item(sid)["move"]))
			if anchor != Vector3.INF and (player == null or anchor.distance_to(player.global_position) > 5.0):
				var b := Bug.new()
				b.species = sid
				b.anchor = anchor
				add_child(b)
	var sea := 0
	var pond := 0
	for f in get_tree().get_nodes_in_group("fish"):
		if f.where == "sea":
			sea += 1
		else:
			pond += 1
	if sea < MAX_SEA_FISH:
		var a := rng.randf() * TAU
		var p := Vector2(cos(a), sin(a)) * (island.shore_radius(cos(a), sin(a)) + rng.randf_range(2.5, 7.0))
		if island.height_at(p.x, p.y) < -0.9:
			_add_fish("sea", Vector3(p.x, 0, p.y), hour)
	if pond < MAX_POND_FISH:
		var a2 := rng.randf() * TAU
		var p2 := Data.POND + Vector2(cos(a2), sin(a2)) * rng.randf_range(0.0, Data.POND_RADIUS - 2.0)
		_add_fish("pond", Vector3(p2.x, 0, p2.y), hour)


func _add_fish(where: String, at: Vector3, hour: float) -> void:
	var sid := Data.roll_critter("fish", "where", where, hour, rng)
	if sid == "":
		return
	var f := FishShadow.new()
	f.species = sid
	f.where = where
	f.home = at
	add_child(f)


func _bug_anchor(move: String) -> Vector3:
	match move:
		"fly":
			var p := island.random_spot("grass", rng)
			if p != Vector2.INF:
				return Vector3(p.x, 0, p.y)
		"flower":
			var flowers := get_tree().get_nodes_in_group("wild_flower")
			if not flowers.is_empty():
				var f: Node3D = flowers[rng.randi() % flowers.size()]
				return f.global_position
		"tree":
			var trees := []
			for t in get_tree().get_nodes_in_group("tree"):
				if t.kind != "palm":
					trees.append(t)
			if not trees.is_empty():
				var t2: Node3D = trees[rng.randi() % trees.size()]
				return t2.global_position + Vector3(0, 1.0, 0.26)
		"beach":
			var b := island.random_spot("beach", rng)
			if b != Vector2.INF:
				return Vector3(b.x, 0, b.y)
		"pond":
			var a := rng.randf() * TAU
			var q := Data.POND + Vector2(cos(a), sin(a)) * rng.randf_range(1.0, Data.POND_RADIUS + 1.0)
			return Vector3(q.x, 0, q.y)
	return Vector3.INF


# ---------------------------------------------------------------------------------------------
# Story
# ---------------------------------------------------------------------------------------------

func start_intro() -> void:
	var n: String = Game.player_name
	hud.show_dialogue("Hazel", Color(0.4, 0.65, 0.55), [
		"Oh! You must be %s! Welcome to Pawprint Isle, dear!" % n,
		"I'm Hazel. I run the Acorn Market right here in the plaza.",
		"Your little house is just down the path. There's a wardrobe out front if you ever fancy a new look.",
		"Shake trees for fruit, catch bugs, go fishing... and bring me what you find. I pay in acorns!",
		"Here's 1,000 acorns to get you started. Now go say hello to your neighbours!",
	], [], _intro_done)


func _intro_done(_i: int) -> void:
	Game.intro_done = true
	Game.save_game()
	hud.show_toast("Press H any time for help.")
