class_name Neighborhood
extends Node3D
## The world outside the bistro: street with traffic, sidewalk, street lamps, houses,
## a garden patio, trees and seasonal props. City pieces come from KayKit City Builder
## Bits (CC0), scaled up to match the restaurant; trees and small props are built here.

const CB := "res://addons/kaykit_city_builder_bits/gltf/"
const S := 3.5                       # City Builder pieces are tiny next to the restaurant
const ROAD_Z := 17.5
const LANES := [{"z": 16.0, "dir": 1.0}, {"z": 19.0, "dir": -1.0}]
const CAR_MODELS := ["car_sedan", "car_taxi", "car_hatchback", "car_stationwagon", "car_police"]

var game
var ground_mat: StandardMaterial3D
var path_mats: Array = []
var leaf_a := StandardMaterial3D.new()     # two foliage materials so autumn can mix colours
var leaf_b := StandardMaterial3D.new()
var blossom := StandardMaterial3D.new()
var snow_mat := StandardMaterial3D.new()
var _trees: Array = []                       # {"foliage": [...], "branches": [...], "snow": [...], "blossoms": [...], "pine": bool}
var _cars: Array = []                        # {"node", "lane", "speed"}
var _season_props := {"Spring": [], "Summer": [], "Autumn": [], "Winter": []}
var _flowers: Array = []
var _sale_signs: Array = []
var _parasols: Array = []
var beach: SeasideScenery           # the Seaside Cafe's beach and sea (second restaurant only)
const PARASOLS := {"italian": ["italian"], "japanese": ["japanese"], "french": ["french"],
	"oldstyle": ["old_style"], "sarawak": ["sarawak"], "bistro": ["bistro", "rainbow"]}
const PLOTS := {"west_wing": -16.0, "grand_hall": -24.0, "terrace": -33.0}


func build(g) -> void:
	game = g
	for m in [leaf_a, leaf_b, blossom, snow_mat]:
		m.roughness = 0.9
	snow_mat.albedo_color = Color("f4f8fb")
	blossom.albedo_color = Color("ffb7d0")
	_street()
	_sidewalk_furniture()
	_buildings()
	_garden()
	_alley()
	_trees_everywhere()
	_seasonal_props()
	var by_sea: bool = game.seaside()
	Sarawak.build(self, not by_sea)
	if by_sea:
		beach = SeasideScenery.create(self)
	set_parasol_theme("bistro")


func _city(model: String, pos: Vector3, rot_y := 0.0, s := S) -> Node3D:
	var n: Node3D = game._scene(CB + model + ".gltf").instantiate()
	add_child(n)
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * s
	return n


func _slab(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Outfits._box(size.x, size.y, size.z)
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	mi.material_override = m
	add_child(mi)
	mi.position = pos
	return mi


# ------------------------------------------------------------------ street
func _street() -> void:
	for i in range(-7, 8):
		var x := i * 2.0 * S
		_city("road_straight_crossing" if i == 3 else "road_straight", Vector3(x + S, 0.0, ROAD_Z), PI / 2)
	# sidewalks on both sides of the road, plus the path from the sidewalk to the door
	path_mats.append(_slab(Vector3(110, 0.12, 4.0), Vector3(0, 0.0, 12.0), Color("cfc9bf")).material_override)
	path_mats.append(_slab(Vector3(110, 0.12, 3.0), Vector3(0, 0.0, 22.5), Color("cfc9bf")).material_override)
	path_mats.append(_slab(Vector3(3.0, 0.1, 6.5), Vector3(24.5, -0.01, 7.0), Color("d9cdb4")).material_override)
	for k in 3:
		var car := _city(CAR_MODELS[k % CAR_MODELS.size()], Vector3.ZERO, 0.0)
		var lane: Dictionary = LANES[k % 2]
		car.position = Vector3(randf_range(-45, 45), 0.25, lane.z)
		car.rotation.y = PI / 2 if lane.dir > 0 else -PI / 2
		_add_headlights(car)
		_cars.append({"node": car, "lane": lane, "speed": randf_range(5.0, 8.5)})


func _add_headlights(car: Node3D) -> void:
	for x in [-0.13, 0.13]:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("fff6d8")
		m.emission_enabled = true
		m.emission = Color("fff1c1")
		m.emission_energy_multiplier = 0.0
		var bulb := MeshInstance3D.new()
		bulb.mesh = Outfits._sphere(0.035)
		bulb.material_override = m
		car.add_child(bulb)
		bulb.position = Vector3(x, 0.12, 0.47)
		game._glows.append({"material": m, "max": 3.0, "phase": 0.0, "steady": true})


func _sidewalk_furniture() -> void:
	for x in [-35.0, -21.0, -7.0, 7.0, 21.0, 35.0]:
		var lamp := _city("streetlight", Vector3(x, 0, 13.7), PI / 2)
		var light := OmniLight3D.new()
		light.light_color = Color("ffd8a0")
		light.omni_range = 9.0
		light.light_energy = 0.0
		add_child(light)
		light.position = Vector3(x, 3.1, 14.4)
		game._glows.append({"light": light, "max": 1.8})
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("fff1c1")
		m.emission_enabled = true
		m.emission = Color("ffe0a0")
		var bulb := MeshInstance3D.new()
		bulb.mesh = Outfits._sphere(0.18)
		bulb.material_override = m
		add_child(bulb)
		bulb.position = Vector3(x, 3.25, 14.55)
		game._glows.append({"material": m, "max": 3.0, "phase": 0.0, "steady": true})
	for x in [-14.0, 0.0, 14.0, 30.0]:
		_city("bench", Vector3(x, 0.06, 11.0), PI)
	_city("firehydrant", Vector3(10.5, 0.06, 13.4))
	_city("trash_A", Vector3(-3.0, 0.06, 13.3))
	_city("trash_B", Vector3(28.0, 0.06, 13.3))
	for x in [-28.0, -10.0, 4.0, 18.0, 38.0]:
		_city("bush", Vector3(x, 0.06, 10.9), randf() * TAU, 2.8)


func _buildings() -> void:
	# a row of houses and shops across the street
	var row := ["building_A", "building_E", "building_B", "building_G", "building_C", "building_F", "building_D", "building_H"]
	for i in row.size():
		_city(row[i], Vector3(-42 + i * 12.0, 0, 28.5), PI, S * 1.1)
	# neighbours on each side and behind
	_city("building_C", Vector3(36, 0, -1), -PI / 2, S * 1.15)
	_city("building_E", Vector3(-48, 0, 0), PI / 2, S * 1.15)
	# (behind the restaurant: a Sarawak longhouse, built by Sarawak.build)
	var parked := _city("car_stationwagon", Vector3(30.5, 0.25, 6.5), 0.0)
	_add_headlights(parked)


func _garden() -> void:
	# patio tables with parasols in the side garden
	for p in [Vector3(-17.5, 0, 1.5), Vector3(-17.5, 0, 7.5)]:
		game.place("table_round_A_small_decorated", p, 0.0, 1.0).reparent(self)
		for side in [-1.0, 1.0]:
			game.place("chair_A", p + Vector3(side * 1.4, 0, 0), side * -PI / 2).reparent(self)
		var canopy := Node3D.new()        # parasol model, themed by set_parasol_theme
		add_child(canopy)
		canopy.position = p
		_parasols.append(canopy)
		_season_props["Summer"].append(canopy)
		_season_props["Spring"].append(canopy)
	# low hedge around the garden
	for z in range(-8, 11, 2):
		var hedge := _slab(Vector3(1.0, 0.9, 2.0), Vector3(-24.5, 0.45, z), Color("4f8f45"))
		_season_props["Spring"].append(hedge)
		_season_props["Summer"].append(hedge)
		_season_props["Autumn"].append(hedge)
	# flower beds
	for z in [-5.5, 4.5]:
		var bed := Node3D.new()
		add_child(bed)
		bed.position = Vector3(-14.0, 0, z)
		bed.add_child(Outfits._part(Outfits._box(1.6, 0.3, 3.4), Color("6b4428"), Vector3(0, 0.15, 0)))
		for i in 8:
			var f := Outfits._part(Outfits._sphere(0.16), Decor.FLOWER_COLORS.pick_random(), Vector3(randf_range(-0.5, 0.5), 0.42, -1.4 + i * 0.4))
			bed.add_child(f)
			_flowers.append(f)


func _alley() -> void:
	_city("dumpster", Vector3(-7, 0, -12.2), 0.0, 3.0)
	game.place("crate_tomatoes", Vector3(7, 0, -12.5), 0.3, 0.7).reparent(self)
	game.place("crate_potatoes", Vector3(9.2, 0, -12.2), -0.2, 0.7).reparent(self)
	_city("box_A", Vector3(4.6, 0, -12.6), 0.4, 3.0)
	_slab(Vector3(110, 0.1, 5), Vector3(0, -0.02, -13.0), Color("b9b3a8"))


# ------------------------------------------------------------------- trees
func _trees_everywhere() -> void:
	# most spots have Sarawak palms and banana plants instead (scripts/sarawak.gd); a few big
	# shade trees remain
	var spots := [Vector3(-20, 0, 9.5), Vector3(40, 0, 24.5), Vector3(-35, 0, -12), Vector3(38, 0, -14)]
	if game.seaside():
		spots[3] = Vector3(55, 0, -11)   # (the Seaside Cafe's Ice Cream Stall stands on the sand behind the old spot)
	for i in spots.size():
		_tree(spots[i], i % 4 == 3)


func _tree(pos: Vector3, pine: bool) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = pos
	var s := randf_range(0.85, 1.2)
	root.scale = Vector3.ONE * s
	root.rotation.y = randf() * TAU
	var t := {"foliage": [], "branches": [], "snow": [], "blossoms": [], "pine": pine}
	root.add_child(Outfits._part(Outfits._cyl(0.18, 0.28, 2.6), Color("6b4428"), Vector3(0, 1.3, 0)))
	if pine:
		for k in 3:
			var cone := MeshInstance3D.new()
			cone.mesh = Outfits._cyl(0.0, 1.6 - k * 0.4, 1.6)
			cone.material_override = leaf_a if k % 2 == 0 else leaf_b
			root.add_child(cone)
			cone.position = Vector3(0, 2.2 + k * 0.9, 0)
			var cap := MeshInstance3D.new()
			cap.mesh = Outfits._cyl(0.0, 1.0 - k * 0.25, 0.55)
			cap.material_override = snow_mat
			root.add_child(cap)
			cap.position = Vector3(0, 2.75 + k * 0.9, 0)
			t.snow.append(cap)
		t.foliage = []
	else:
		for b in [[Vector3(0.0, 3.6, 0.0), 1.45], [Vector3(0.9, 3.1, 0.3), 1.0], [Vector3(-0.8, 3.2, -0.3), 1.05], [Vector3(0.1, 4.4, 0.0), 0.9]]:
			var blob := MeshInstance3D.new()
			blob.mesh = Outfits._sphere(b[1])
			blob.material_override = leaf_a if randf() < 0.5 else leaf_b
			root.add_child(blob)
			blob.position = b[0]
			t.foliage.append(blob)
		for k in 4:
			var a := k * TAU / 4.0 + 0.3
			var br := Outfits._part(Outfits._cyl(0.04, 0.09, 1.6), Color("5a3a22"), Vector3(cos(a) * 0.45, 3.1, sin(a) * 0.45), Vector3(sin(a) * 0.7, 0, -cos(a) * 0.7))
			root.add_child(br)
			t.branches.append(br)
			var sn := MeshInstance3D.new()
			sn.mesh = Outfits._sphere(0.22)
			sn.material_override = snow_mat
			root.add_child(sn)
			sn.position = Vector3(cos(a) * 0.85, 3.75, sin(a) * 0.85)
			sn.scale = Vector3(1, 0.45, 1)
			t.snow.append(sn)
		for k in 8:
			var bl := MeshInstance3D.new()
			bl.mesh = Outfits._sphere(0.22)
			bl.material_override = blossom
			root.add_child(bl)
			var a := randf() * TAU
			bl.position = Vector3(cos(a) * 1.3, randf_range(3.0, 4.6), sin(a) * 1.3)
			t.blossoms.append(bl)
	_trees.append(t)


# --------------------------------------------------------- seasonal props
func _seasonal_props() -> void:
	# winter: a snowman in the garden
	var snowman := Node3D.new()
	add_child(snowman)
	snowman.position = Vector3(-15.5, 0, -1.5)
	for b in [[0.75, 0.7], [0.55, 1.75], [0.4, 2.5]]:
		snowman.add_child(Outfits._part(Outfits._sphere(b[0]), Color("f7fafc"), Vector3(0, b[1], 0)))
	snowman.add_child(Outfits._part(Outfits._cyl(0.02, 0.09, 0.4), Color("f28c28"), Vector3(0, 2.5, 0.5), Vector3(PI / 2, 0, 0)))
	snowman.add_child(Outfits._part(Outfits._cyl(0.3, 0.32, 0.4), Color("1f1f1f"), Vector3(0, 3.0, 0)))
	snowman.add_child(Outfits._part(Outfits._cyl(0.48, 0.48, 0.04), Color("1f1f1f"), Vector3(0, 2.8, 0)))
	snowman.add_child(Outfits._part(Outfits._cyl(0.58, 0.58, 0.12), Color("d9433a"), Vector3(0, 2.15, 0)))
	_season_props["Winter"].append(snowman)
	# autumn: pumpkins by the door and in the garden
	for p in [Vector3(12.9, 0, 6.8), Vector3(13.6, 0, 1.4), Vector3(-15.0, 0, -3.5), Vector3(-19.5, 0, 4.4)]:
		var pk := Node3D.new()
		add_child(pk)
		pk.position = p
		pk.add_child(Outfits._part(Outfits._sphere(0.4), Color("e8792b"), Vector3(0, 0.32, 0), Vector3.ZERO, Vector3(1.2, 0.8, 1.2)))
		pk.add_child(Outfits._part(Outfits._cyl(0.04, 0.06, 0.2), Color("4f6b2a"), Vector3(0, 0.7, 0)))
		_season_props["Autumn"].append(pk)
	# summer: an ice-cream cart on the sidewalk
	var cart := Node3D.new()
	add_child(cart)
	cart.position = Vector3(-24, 0, 12.0)
	cart.add_child(Outfits._part(Outfits._box(2.0, 1.0, 1.0), Color("fbf6ea"), Vector3(0, 0.9, 0)))
	cart.add_child(Outfits._part(Outfits._box(2.0, 0.2, 1.0), Color("ef7fa8"), Vector3(0, 1.5, 0)))
	for x in [-0.7, 0.7]:
		cart.add_child(Outfits._part(Outfits._cyl(0.3, 0.3, 0.1), Color("333333"), Vector3(x, 0.3, 0.55), Vector3(PI / 2, 0, 0)))
	cart.add_child(Outfits._part(Outfits._cyl(0.03, 0.03, 1.6), Color("888888"), Vector3(0, 2.3, 0)))
	cart.add_child(Outfits._part(Outfits._cyl(0.05, 1.3, 0.5), Color("5fc4e8"), Vector3(0, 3.1, 0)))
	_season_props["Summer"].append(cart)


## Recolours the world for a season.
func set_season(season: String) -> void:
	var leaves := {"Spring": [Color("8fd16a"), Color("a6dd7a")], "Summer": [Color("4f9a45"), Color("5fb04f")],
		"Autumn": [Color("e8792b"), Color("c9452f")], "Winter": [Color("2f6b3f"), Color("3a7a4a")]}
	leaf_a.albedo_color = leaves[season][0]
	leaf_b.albedo_color = leaves[season][1]
	var grass := {"Spring": Color("8ccf6a"), "Summer": Color("74b452"), "Autumn": Color("b5a05a"), "Winter": Color("eef3f6")}
	game.ground_mat.albedo_color = grass[season]
	for m in path_mats:
		m.albedo_color = Color("e9eef2") if season == "Winter" else Color("cfc9bf")
	for t in _trees:
		var winter := season == "Winter"
		for f in t.foliage:
			f.visible = not winter
		for b in t.branches:
			b.visible = winter or season == "Autumn"
		for s in t.snow:
			s.visible = winter
		for b in t.blossoms:
			b.visible = season == "Spring"
	for f in _flowers:
		f.visible = season in ["Spring", "Summer"]
	var shown := {}
	for s in _season_props:
		for n in _season_props[s]:
			shown[n] = shown.get(n, false) or s == season
	for n in shown:
		n.visible = shown[n] and not n.has_meta("cleared")


## Clears garden props off the land the restaurant has grown onto, and puts For Sale
## signs on the plots that can still be bought.
func set_plots(min_x: float, owned: Array) -> void:
	var west: float = -38.6 if "terrace" in owned else min_x - 0.6
	for n in get_children():
		if not n is Node3D or n in _sale_signs or n == beach:
			continue
		var p: Vector3 = n.position
		var inside := p.x > west - 1.2 and p.x < 12.5 and p.z > -11.0 and p.z < 10.6
		if inside:
			n.set_meta("cleared", true)
			n.visible = false
	for sgn in _sale_signs:
		sgn.queue_free()
	_sale_signs.clear()
	for id in PLOTS:
		if id in owned:
			continue
		var sgn := Art.model("shared_for_sale_sign")
		add_child(sgn)
		sgn.position = Vector3(PLOTS[id], 0, 9.6)
		_sale_signs.append(sgn)


func _process(delta: float) -> void:
	for c in _cars:
		var node: Node3D = c.node
		node.position.x += c.lane.dir * c.speed * delta
		if node.position.x > 52.0:
			node.position.x = -52.0
		elif node.position.x < -52.0:
			node.position.x = 52.0


## The garden parasols take the restaurant's main style (Italian, Japanese, French, vintage/British;
## plain canvas otherwise).
func set_parasol_theme(style: String) -> void:
	var names: Array = PARASOLS.get(style, PARASOLS.bistro)
	for i in _parasols.size():
		var holder: Node3D = _parasols[i]
		var want: String = names[i % names.size()]
		if holder.get_meta("theme", "") == want:
			continue
		holder.set_meta("theme", want)
		for c in holder.get_children():
			c.queue_free()
		var m := Art.pack_model("umbrellas/%s_parasol" % want)
		m.scale = Vector3.ONE * 1.3     # 3.4 m tall, 2.8 m across: shades the table and chairs
		holder.add_child(m)
