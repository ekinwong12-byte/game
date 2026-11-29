class_name Catalog
## Everything you can build or buy. Item ids match assets/styles/catalog.json (the supplied
## 3D asset pack); Bistro items use the KayKit packs.
##
## kind: "table" (seats guests), "floor" (blocks walking), "rug" (flat, can go under tables),
## "wall" (hangs on a side wall), "ceiling" (hangs from the ceiling).
## size: footprint in metres (x, z) before rotation.
## fx: "fire", "water", "fountain", "light" (+ light offset in light: [x, y, z]).

const STYLES := {
	"bistro": {"name": "Bistro", "color": Color("e0a84a")},
	"japanese": {"name": "Japanese", "color": Color("d9433a")},
	"oldstyle": {"name": "Old Style", "color": Color("9b5ab8")},
	"italian": {"name": "Italian", "color": Color("4f9a45")},
	"french": {"name": "French", "color": Color("5a8fd8")},
	"shared": {"name": "Extras", "color": Color("a0a0a0")},
}

const ITEMS := {
	# ------------------------------------------------------------------ tables (table + its seats)
	"bistro_round_table": {"name": "Bistro Round Table", "style": "bistro", "kind": "table", "cost": 80, "beauty": 1, "size": Vector2(4.3, 4.3), "level": 1, "seats": 4},
	"french_cafe_table": {"name": "Cafe Duo", "style": "french", "kind": "table", "cost": 60, "beauty": 2, "size": Vector2(2.7, 1.3), "level": 2, "seats": 2},
	"italian_trattoria_table": {"name": "Trattoria Table", "style": "italian", "kind": "table", "cost": 150, "beauty": 2, "size": Vector2(3.8, 3.8), "level": 3, "seats": 4},
	"japanese_low_table": {"name": "Low Table & Cushions", "style": "japanese", "kind": "table", "cost": 200, "beauty": 3, "size": Vector2(3.6, 3.0), "level": 4, "seats": 4},
	"oldstyle_banquet_table": {"name": "Banquet Table", "style": "oldstyle", "kind": "table", "cost": 420, "beauty": 3, "size": Vector2(3.8, 3.6), "level": 6, "seats": 6},
	"shared_parasol_table": {"name": "Parasol Table", "style": "shared", "kind": "table", "cost": 260, "beauty": 2, "size": Vector2(3.1, 3.1), "level": 5, "seats": 4},
	# ------------------------------------------------------------------ bistro (KayKit)
	"bistro_cactus": {"name": "Potted Cactus", "style": "bistro", "kind": "floor", "cost": 30, "beauty": 1, "size": Vector2(1, 1), "level": 1},
	"bistro_floor_lamp": {"name": "Floor Lamp", "style": "bistro", "kind": "floor", "cost": 70, "beauty": 2, "size": Vector2(1, 1), "level": 1, "fx": "light", "light": [0.0, 2.3, 0.0]},
	"bistro_bookcase": {"name": "Bookcase", "style": "bistro", "kind": "floor", "cost": 110, "beauty": 2, "size": Vector2(2, 1), "level": 2},
	"bistro_armchair": {"name": "Cozy Armchair", "style": "bistro", "kind": "floor", "cost": 80, "beauty": 1, "size": Vector2(2, 1.6), "level": 2},
	"bistro_rug": {"name": "Oval Rug", "style": "bistro", "kind": "rug", "cost": 40, "beauty": 1, "size": Vector2(3, 2), "level": 1},
	"bistro_painting": {"name": "Framed Painting", "style": "bistro", "kind": "wall", "cost": 60, "beauty": 1, "size": Vector2(1.0, 0.2), "level": 1},
	"bistro_pendant": {"name": "Pendant Lamp", "style": "bistro", "kind": "ceiling", "cost": 70, "beauty": 1, "size": Vector2(1, 1), "level": 2, "fx": "light", "light": [0.0, 2.4, 0.0]},
	# ---------------------------------------------------------------- japanese
	"japanese_paper_lantern": {"name": "Paper Lantern", "style": "japanese", "kind": "floor", "cost": 70, "beauty": 2, "size": Vector2(1, 1), "level": 3, "fx": "light", "light": [0.0, 1.2, 0.0]},
	"japanese_bamboo": {"name": "Bamboo Grove", "style": "japanese", "kind": "floor", "cost": 60, "beauty": 1, "size": Vector2(1, 1), "level": 3},
	"japanese_stone_lantern": {"name": "Stone Lantern", "style": "japanese", "kind": "floor", "cost": 95, "beauty": 2, "size": Vector2(1, 1), "level": 3, "fx": "light", "light": [0.0, 1.05, 0.0]},
	"japanese_sake_barrel": {"name": "Sake Barrel", "style": "japanese", "kind": "floor", "cost": 75, "beauty": 1, "size": Vector2(1, 1), "level": 3},
	"japanese_bonsai": {"name": "Bonsai Tree", "style": "japanese", "kind": "floor", "cost": 140, "beauty": 3, "size": Vector2(1, 1), "level": 4},
	"japanese_shoji_screen": {"name": "Shoji Screen", "style": "japanese", "kind": "floor", "cost": 110, "beauty": 2, "size": Vector2(2.4, 0.5), "level": 4},
	"japanese_lucky_cat": {"name": "Lucky Cat", "style": "japanese", "kind": "floor", "cost": 170, "beauty": 3, "size": Vector2(1, 1), "level": 5},
	"japanese_torii": {"name": "Mini Torii Gate", "style": "japanese", "kind": "floor", "cost": 340, "beauty": 4, "size": Vector2(3, 0.8), "level": 6},
	"japanese_koi_pond": {"name": "Koi Pond", "style": "japanese", "kind": "floor", "cost": 590, "beauty": 6, "size": Vector2(3, 2), "level": 8, "fx": "water", "water": [0.0, 0.33, 0.0, 2.4, 1.4]},
	"japanese_wall_scroll": {"name": "Hanging Scroll", "style": "japanese", "kind": "wall", "cost": 95, "beauty": 2, "size": Vector2(0.9, 0.2), "level": 3},
	"japanese_wall_fan": {"name": "Folding Fan", "style": "japanese", "kind": "wall", "cost": 80, "beauty": 1, "size": Vector2(1.2, 0.1), "level": 3},
	"japanese_noren": {"name": "Noren Curtain", "style": "japanese", "kind": "wall", "cost": 125, "beauty": 2, "size": Vector2(2.0, 0.1), "level": 4},
	"japanese_lantern_string": {"name": "Lantern String", "style": "japanese", "kind": "ceiling", "cost": 185, "beauty": 3, "size": Vector2(3, 1), "level": 4, "fx": "light", "light": [0.0, 3.4, 0.0]},
	# --------------------------------------------------------------- old style
	"oldstyle_fern_pedestal": {"name": "Fern on Pedestal", "style": "oldstyle", "kind": "floor", "cost": 90, "beauty": 2, "size": Vector2(1, 1), "level": 4},
	"oldstyle_globe": {"name": "Antique Globe", "style": "oldstyle", "kind": "floor", "cost": 155, "beauty": 2, "size": Vector2(1, 1), "level": 5},
	"oldstyle_gramophone": {"name": "Gramophone", "style": "oldstyle", "kind": "floor", "cost": 190, "beauty": 3, "size": Vector2(1, 1), "level": 5},
	"oldstyle_velvet_armchair": {"name": "Velvet Armchair", "style": "oldstyle", "kind": "floor", "cost": 170, "beauty": 2, "size": Vector2(1.6, 1.4), "level": 5},
	"oldstyle_bookshelf": {"name": "Old Bookshelf", "style": "oldstyle", "kind": "floor", "cost": 205, "beauty": 2, "size": Vector2(2, 0.6), "level": 5},
	"oldstyle_grandfather_clock": {"name": "Grandfather Clock", "style": "oldstyle", "kind": "floor", "cost": 230, "beauty": 3, "size": Vector2(1, 0.8), "level": 6},
	"oldstyle_grand_piano": {"name": "Grand Piano", "style": "oldstyle", "kind": "floor", "cost": 925, "beauty": 7, "size": Vector2(2.6, 2.2), "level": 9},
	"oldstyle_persian_rug": {"name": "Persian Rug", "style": "oldstyle", "kind": "rug", "cost": 205, "beauty": 2, "size": Vector2(4, 3), "level": 5},
	"oldstyle_portrait": {"name": "Gilded Portrait", "style": "oldstyle", "kind": "wall", "cost": 190, "beauty": 2, "size": Vector2(1.2, 0.2), "level": 5},
	"oldstyle_wall_sconce": {"name": "Candle Sconce", "style": "oldstyle", "kind": "wall", "cost": 120, "beauty": 1, "size": Vector2(0.5, 0.3), "level": 5, "fx": "light", "light": [0.0, 2.3, 0.35]},
	"oldstyle_fireplace": {"name": "Fireplace", "style": "oldstyle", "kind": "wall", "cost": 580, "beauty": 5, "size": Vector2(2.4, 1.0), "level": 7, "fx": "fire", "fire": [0.0, 0.35, 0.55]},
	"oldstyle_chandelier": {"name": "Crystal Chandelier", "style": "oldstyle", "kind": "ceiling", "cost": 455, "beauty": 4, "size": Vector2(2, 2), "level": 6, "fx": "light", "light": [0.0, 3.0, 0.0]},
	# ----------------------------------------------------------------- italian
	"italian_wine_barrel": {"name": "Wine Barrel", "style": "italian", "kind": "floor", "cost": 55, "beauty": 1, "size": Vector2(1, 1), "level": 2},
	"italian_olive_tree": {"name": "Olive Tree", "style": "italian", "kind": "floor", "cost": 120, "beauty": 2, "size": Vector2(1, 1), "level": 3},
	"italian_wine_rack": {"name": "Wine Rack", "style": "italian", "kind": "floor", "cost": 185, "beauty": 2, "size": Vector2(2, 0.6), "level": 4},
	"italian_pasta_shelf": {"name": "Pasta Shelf", "style": "italian", "kind": "floor", "cost": 155, "beauty": 2, "size": Vector2(2, 0.6), "level": 4},
	"italian_vine_arch": {"name": "Grapevine Arch", "style": "italian", "kind": "floor", "cost": 275, "beauty": 3, "size": Vector2(3, 0.8), "level": 5},
	"italian_fountain": {"name": "Small Fountain", "style": "italian", "kind": "floor", "cost": 420, "beauty": 4, "size": Vector2(1.6, 1.6), "level": 6, "fx": "fountain", "water": [0.0, 0.62, 0.0, 1.1, 1.1]},
	"italian_vespa": {"name": "Vespa Scooter", "style": "italian", "kind": "floor", "cost": 380, "beauty": 4, "size": Vector2(2, 1), "level": 6},
	"italian_pizza_oven": {"name": "Pizza Oven", "style": "italian", "kind": "floor", "cost": 625, "beauty": 5, "size": Vector2(2.4, 2.2), "level": 7, "fx": "fire", "fire": [0.0, 0.9, 0.95]},
	"italian_plate_rack": {"name": "Plate Rack", "style": "italian", "kind": "wall", "cost": 110, "beauty": 2, "size": Vector2(2.0, 0.2), "level": 3},
	"italian_garlic_string": {"name": "Garlic & Peppers", "style": "italian", "kind": "wall", "cost": 60, "beauty": 1, "size": Vector2(0.6, 0.2), "level": 3},
	"italian_bottle_lamp": {"name": "Wicker Bottle Lamp", "style": "italian", "kind": "ceiling", "cost": 140, "beauty": 2, "size": Vector2(1, 1), "level": 4, "fx": "light", "light": [0.0, 3.1, 0.0]},
	# ------------------------------------------------------------------ french
	"french_lavender_pot": {"name": "Lavender Pot", "style": "french", "kind": "floor", "cost": 50, "beauty": 1, "size": Vector2(1, 1), "level": 2},
	"french_easel_menu": {"name": "Chalkboard Easel", "style": "french", "kind": "floor", "cost": 45, "beauty": 1, "size": Vector2(1, 0.6), "level": 2},
	"french_paris_lamp": {"name": "Paris Street Lamp", "style": "french", "kind": "floor", "cost": 135, "beauty": 2, "size": Vector2(1, 1), "level": 3, "fx": "light", "light": [0.0, 3.0, 0.0]},
	"french_bicycle": {"name": "Flower Bicycle", "style": "french", "kind": "floor", "cost": 120, "beauty": 2, "size": Vector2(1.8, 0.6), "level": 3},
	"french_macaron_case": {"name": "Macaron Display", "style": "french", "kind": "floor", "cost": 170, "beauty": 2, "size": Vector2(1.6, 0.8), "level": 4},
	"french_eiffel_model": {"name": "Eiffel Tower Model", "style": "french", "kind": "floor", "cost": 225, "beauty": 3, "size": Vector2(1, 1), "level": 5},
	"french_flower_cart": {"name": "Flower Cart", "style": "french", "kind": "floor", "cost": 285, "beauty": 3, "size": Vector2(2.4, 1.2), "level": 6},
	"french_striped_rug": {"name": "Striped Runner", "style": "french", "kind": "rug", "cost": 60, "beauty": 1, "size": Vector2(3.4, 1.2), "level": 2},
	"french_poster": {"name": "Paris Poster", "style": "french", "kind": "wall", "cost": 50, "beauty": 1, "size": Vector2(0.9, 0.1), "level": 2},
	"french_mirror": {"name": "Gilded Mirror", "style": "french", "kind": "wall", "cost": 170, "beauty": 2, "size": Vector2(1.2, 0.2), "level": 4},
	"french_glass_pendant": {"name": "Glass Pendant", "style": "french", "kind": "ceiling", "cost": 110, "beauty": 2, "size": Vector2(1, 1), "level": 3, "fx": "light", "light": [0.0, 3.2, 0.0]},
	# ------------------------------------------------------------------ extras
	"shared_bar_counter": {"name": "Bar Counter", "style": "shared", "kind": "floor", "cost": 165, "beauty": 1, "size": Vector2(2, 1), "level": 3},
	"shared_bar_stool": {"name": "Bar Stool", "style": "shared", "kind": "floor", "cost": 40, "beauty": 0, "size": Vector2(0.6, 0.6), "level": 3},
	"shared_patio_heater": {"name": "Patio Heater", "style": "shared", "kind": "floor", "cost": 155, "beauty": 1, "size": Vector2(1, 1), "level": 5, "fx": "light", "light": [0.0, 2.0, 0.0]},
	"shared_terrace_fence": {"name": "Low Fence", "style": "shared", "kind": "floor", "cost": 45, "beauty": 0, "size": Vector2(2, 0.2), "level": 5},
	"shared_terrace_deck": {"name": "Deck Tile", "style": "shared", "kind": "rug", "cost": 35, "beauty": 0, "size": Vector2(2, 2), "level": 5},
}

## Seat models placed around each table (the parasol table has its seats built in).
const TABLE_SEAT_MODEL := {
	"french_cafe_table": "french_bistro_chair", "italian_trattoria_table": "italian_rustic_chair",
	"japanese_low_table": "japanese_floor_cushion", "oldstyle_banquet_table": "oldstyle_velvet_chair",
}

const TABS := [
	["tables", "Tables"], ["bistro", "Bistro"], ["japanese", "Japanese"], ["oldstyle", "Old Style"],
	["italian", "Italian"], ["french", "French"], ["shared", "Extras"], ["surfaces", "Walls & Floors"],
]

## Wall and floor finishes for the dining room (textures from the asset pack). Each counts as 3 style points.
const WALLS := {
	"bistro": {"name": "Bistro Teal", "cost": 0, "level": 1},
	"french": {"name": "Pastel Panels", "cost": 350, "level": 2},
	"italian": {"name": "Rustic Brick", "cost": 350, "level": 3},
	"japanese": {"name": "Shoji Panels", "cost": 350, "level": 4},
	"oldstyle": {"name": "Damask Wallpaper", "cost": 400, "level": 5},
}
const FLOORS := {
	"bistro": {"name": "Wood Planks", "cost": 0, "level": 1},
	"french": {"name": "Marble Checker", "cost": 400, "level": 2},
	"italian": {"name": "Terracotta Tiles", "cost": 350, "level": 3},
	"japanese": {"name": "Tatami Mats", "cost": 350, "level": 4},
	"oldstyle": {"name": "Herringbone Parquet", "cost": 400, "level": 5},
}

const UPGRADES := {
	"vases": {"name": "Table Flowers", "cat": "Exterior & Service", "desc": "a vase on every table (+1 ambience)", "cost": 70, "level": 1, "ambience": 1},
	"planters": {"name": "Flower Planters", "cat": "Exterior & Service", "desc": "blooms along the front (+2 ambience)", "cost": 130, "level": 1, "ambience": 2},
	"awning": {"name": "Awning & Sign", "cat": "Exterior & Service", "desc": "your name on a sign, +15% passers-by", "cost": 200, "level": 1, "ambience": 1},
	"lounge": {"name": "Waiting Lounge", "cat": "Exterior & Service", "desc": "the queue waits 40% longer", "cost": 275, "level": 2, "ambience": 1},
	"host": {"name": "Host Stand", "cat": "Exterior & Service", "desc": "a greeter: the queue waits 30% longer", "cost": 225, "level": 2, "ambience": 0},
	"fairy_lights": {"name": "Fairy Lights", "cat": "Exterior & Service", "desc": "twinkling string lights (+3 ambience)", "cost": 420, "level": 3, "ambience": 3},
	"music": {"name": "Jukebox", "cat": "Exterior & Service", "desc": "music for the dining room (+2 ambience)", "cost": 360, "level": 3, "ambience": 2},
	"dishwasher": {"name": "Dishwasher", "cat": "Kitchen", "desc": "tables are cleared twice as fast", "cost": 275, "level": 2, "ambience": 0},
	"espresso": {"name": "Espresso Machine", "cat": "Kitchen", "desc": "every guest adds a $4 coffee", "cost": 390, "level": 3, "ambience": 0},
	"prep": {"name": "Prep Station", "cat": "Kitchen", "desc": "cooking 12% faster", "cost": 560, "level": 4, "ambience": 0},
}

## Each expansion pushes the west wall out (and widens the kitchen).
const EXPANSIONS := [
	{"id": "west_wing", "name": "West Wing", "desc": "+8 m dining room, +2 stoves, +2 server spots", "cost": 2000, "level": 4, "min_x": -20.0},
	{"id": "grand_hall", "name": "Grand Hall", "desc": "+8 m more dining room, +2 stoves, +2 server spots", "cost": 7500, "level": 8, "min_x": -28.0},
	{"id": "terrace", "name": "Garden Terrace", "desc": "open-air terrace through a side door (needs the Grand Hall)", "cost": 15000, "level": 12, "min_x": -28.0},
]

## Themed dishes need style points (decorate in that style) before you can add them.
const THEMED_DISHES := {
	"croissant": {"name": "Croissant & Cafe", "style": "french", "needs": 4, "price": 14, "cook": 3.0, "unlock": 200, "model": "food_croissant_coffee"},
	"crepe": {"name": "Crepes", "style": "french", "needs": 8, "price": 17, "cook": 3.5, "unlock": 280, "model": "food_crepes"},
	"pasta": {"name": "Pasta", "style": "italian", "needs": 4, "price": 20, "cook": 5.0, "unlock": 250, "model": "food_pasta"},
	"pizza": {"name": "Margherita Pizza", "style": "italian", "needs": 8, "price": 24, "cook": 6.0, "unlock": 320, "model": "food_pizza"},
	"ramen": {"name": "Ramen Bowl", "style": "japanese", "needs": 4, "price": 22, "cook": 6.0, "unlock": 300, "model": "food_ramen"},
	"sushi": {"name": "Sushi Platter", "style": "japanese", "needs": 8, "price": 28, "cook": 5.5, "unlock": 380, "model": "food_sushi"},
	"tea": {"name": "Afternoon Tea", "style": "oldstyle", "needs": 6, "price": 32, "cook": 5.0, "unlock": 420, "model": "food_afternoon_tea"},
}

const ACHIEVEMENTS := [
	{"id": "first_table", "name": "Open for Business", "desc": "Place a new table", "money": 50},
	{"id": "decorator", "name": "Interior Decorator", "desc": "Place 10 items", "money": 100},
	{"id": "designer", "name": "Master Designer", "desc": "Place 30 items", "money": 300},
	{"id": "collector", "name": "Collector", "desc": "Own 20 different kinds of item", "money": 400},
	{"id": "zen", "name": "Zen Master", "desc": "Reach 12 Japanese style points", "money": 300},
	{"id": "belle_epoque", "name": "Belle Epoque", "desc": "Reach 12 Old Style points", "money": 300},
	{"id": "bella_italia", "name": "Bella Italia", "desc": "Reach 12 Italian style points", "money": 300},
	{"id": "tres_chic", "name": "Tres Chic", "desc": "Reach 12 French style points", "money": 300},
	{"id": "fusion", "name": "Fusion Cuisine", "desc": "Have 4+ points in all four new styles", "money": 500},
	{"id": "west_wing", "name": "Room to Grow", "desc": "Open the West Wing", "money": 200},
	{"id": "grand_hall", "name": "Grand Hall", "desc": "Open the Grand Hall", "money": 400},
	{"id": "terrace", "name": "Al Fresco", "desc": "Open the Garden Terrace", "money": 600},
	{"id": "full_house", "name": "Full House", "desc": "Fill 16+ seats at once", "money": 300},
	{"id": "night_owl", "name": "Night Owl", "desc": "Serve 30 guests after 21:00", "money": 200},
	{"id": "storm_chaser", "name": "Storm Chaser", "desc": "Serve 20 guests in thunderstorms", "money": 250},
	{"id": "snowed_in", "name": "Snowed In", "desc": "Earn $600 on a snowy day", "money": 250},
	{"id": "vip_host", "name": "VIP Host", "desc": "Serve 10 VIP parties", "money": 300},
	{"id": "critics_choice", "name": "Critic's Choice", "desc": "Get a rave review from a critic", "money": 300},
	{"id": "speedy", "name": "Lightning Service", "desc": "Serve 25 parties at 90%+ patience", "money": 300},
	{"id": "menu_master", "name": "Menu Master", "desc": "Put every dish on the menu", "money": 800},
	{"id": "level10", "name": "Rising Star", "desc": "Reach restaurant level 10", "money": 500},
	{"id": "level20", "name": "Local Legend", "desc": "Reach restaurant level 20", "money": 1000},
	{"id": "guestbook_half", "name": "Friendly Face", "desc": "Meet 38 different guests", "money": 400},
	{"id": "five_stars", "name": "Five Stars", "desc": "Reach a 4.9 star rating", "money": 600},
]


static func item(id: String) -> Dictionary:
	return ITEMS.get(id, {})


static func items_in_tab(tab: String) -> Array:
	var out: Array = []
	for id in ITEMS:
		var it: Dictionary = ITEMS[id]
		if (tab == "tables" and it.kind == "table") or (tab != "tables" and it.kind != "table" and it.style == tab):
			out.append(id)
	out.sort_custom(func(a, b): return ITEMS[a].level < ITEMS[b].level or (ITEMS[a].level == ITEMS[b].level and ITEMS[a].cost < ITEMS[b].cost))
	return out


## Footprint size after rotating by rot * 90 degrees.
static func footprint(id: String, rot: int) -> Vector2:
	var s: Vector2 = ITEMS[id].size
	return s if rot % 2 == 0 else Vector2(s.y, s.x)


## Path of the supplied model for an asset-pack id (folder = the id's prefix).
static func model_path(id: String) -> String:
	return "res://assets/styles/%s/%s.glb" % [id.get_slice("_", 0), id]
