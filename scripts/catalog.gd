class_name Catalog
## Everything you can build or buy: furniture and decorations for free placement (in five
## styles), wall and floor styles, upgrades, building expansions, themed dishes and achievements.
##
## Item kinds: "table" (seats guests), "floor" (blocks walking), "rug" (flat, can go under
## tables), "wall" (hangs on the side walls), "ceiling" (hangs from the ceiling).
## size = footprint in metres (width along x, depth along z) before rotation.

const STYLES := {
	"bistro": {"name": "Bistro", "color": Color("e0a84a")},
	"japanese": {"name": "Japanese", "color": Color("d9433a")},
	"oldstyle": {"name": "Old Style", "color": Color("8e5ab0")},
	"italian": {"name": "Italian", "color": Color("4f9a45")},
	"french": {"name": "French", "color": Color("5a8fd8")},
}

const ITEMS := {
	# ------------------------------------------------------------------ tables
	"table_bistro": {"name": "Bistro Round Table", "style": "bistro", "kind": "table", "cost": 80, "beauty": 1, "size": Vector2(4.6, 4.6), "level": 1, "seats": 4},
	"table_french": {"name": "Cafe Duo", "style": "french", "kind": "table", "cost": 60, "beauty": 2, "size": Vector2(3.6, 1.8), "level": 2, "seats": 2},
	"table_italian": {"name": "Trattoria Table", "style": "italian", "kind": "table", "cost": 110, "beauty": 2, "size": Vector2(4.4, 4.4), "level": 3, "seats": 4},
	"table_japanese": {"name": "Low Table & Cushions", "style": "japanese", "kind": "table", "cost": 130, "beauty": 3, "size": Vector2(4.2, 3.6), "level": 4, "seats": 4},
	"table_oldstyle": {"name": "Banquet Table", "style": "oldstyle", "kind": "table", "cost": 220, "beauty": 3, "size": Vector2(5.4, 4.6), "level": 6, "seats": 6},
	# ------------------------------------------------------------------ bistro
	"cactus": {"name": "Potted Cactus", "style": "bistro", "kind": "floor", "cost": 30, "beauty": 1, "size": Vector2(1, 1), "level": 1},
	"floor_lamp": {"name": "Floor Lamp", "style": "bistro", "kind": "floor", "cost": 70, "beauty": 2, "size": Vector2(1, 1), "level": 1, "light": true},
	"bookcase": {"name": "Bookcase", "style": "bistro", "kind": "floor", "cost": 110, "beauty": 2, "size": Vector2(2, 1), "level": 2},
	"armchair": {"name": "Cozy Armchair", "style": "bistro", "kind": "floor", "cost": 80, "beauty": 1, "size": Vector2(2, 1.6), "level": 2},
	"rug_oval": {"name": "Oval Rug", "style": "bistro", "kind": "rug", "cost": 40, "beauty": 1, "size": Vector2(3, 2), "level": 1},
	"painting": {"name": "Framed Painting", "style": "bistro", "kind": "wall", "cost": 60, "beauty": 1, "size": Vector2(1.0, 0.2), "level": 1},
	"pendant": {"name": "Pendant Lamp", "style": "bistro", "kind": "ceiling", "cost": 70, "beauty": 1, "size": Vector2(1, 1), "level": 2, "light": true},
	# ---------------------------------------------------------------- japanese
	"paper_lantern": {"name": "Paper Lantern", "style": "japanese", "kind": "floor", "cost": 50, "beauty": 2, "size": Vector2(1, 1), "level": 3, "light": true},
	"bamboo": {"name": "Bamboo Grove", "style": "japanese", "kind": "floor", "cost": 45, "beauty": 1, "size": Vector2(1, 1), "level": 3},
	"bonsai": {"name": "Bonsai Tree", "style": "japanese", "kind": "floor", "cost": 90, "beauty": 3, "size": Vector2(1, 1), "level": 4},
	"shoji_screen": {"name": "Shoji Screen", "style": "japanese", "kind": "floor", "cost": 70, "beauty": 2, "size": Vector2(2.4, 0.5), "level": 4},
	"lucky_cat": {"name": "Lucky Cat", "style": "japanese", "kind": "floor", "cost": 100, "beauty": 3, "size": Vector2(1, 1), "level": 5},
	"torii": {"name": "Mini Torii Gate", "style": "japanese", "kind": "floor", "cost": 180, "beauty": 4, "size": Vector2(3, 0.8), "level": 6},
	"koi_pond": {"name": "Koi Pond", "style": "japanese", "kind": "floor", "cost": 260, "beauty": 6, "size": Vector2(3, 2), "level": 8},
	"scroll": {"name": "Hanging Scroll", "style": "japanese", "kind": "wall", "cost": 70, "beauty": 2, "size": Vector2(0.9, 0.2), "level": 3},
	"lantern_string": {"name": "Lantern String", "style": "japanese", "kind": "ceiling", "cost": 120, "beauty": 3, "size": Vector2(3, 1), "level": 4, "light": true},
	# --------------------------------------------------------------- old style
	"fern": {"name": "Fern on Pedestal", "style": "oldstyle", "kind": "floor", "cost": 60, "beauty": 2, "size": Vector2(1, 1), "level": 4},
	"globe": {"name": "Antique Globe", "style": "oldstyle", "kind": "floor", "cost": 90, "beauty": 2, "size": Vector2(1, 1), "level": 5},
	"velvet_armchair": {"name": "Velvet Armchair", "style": "oldstyle", "kind": "floor", "cost": 100, "beauty": 2, "size": Vector2(1.6, 1.4), "level": 5},
	"grandfather_clock": {"name": "Grandfather Clock", "style": "oldstyle", "kind": "floor", "cost": 120, "beauty": 3, "size": Vector2(1, 0.8), "level": 6},
	"piano": {"name": "Grand Piano", "style": "oldstyle", "kind": "floor", "cost": 380, "beauty": 7, "size": Vector2(2.6, 2.2), "level": 9},
	"rug_persian": {"name": "Persian Rug", "style": "oldstyle", "kind": "rug", "cost": 120, "beauty": 2, "size": Vector2(4, 3), "level": 5},
	"portrait": {"name": "Gilded Portrait", "style": "oldstyle", "kind": "wall", "cost": 110, "beauty": 2, "size": Vector2(1.2, 0.2), "level": 5},
	"fireplace": {"name": "Fireplace", "style": "oldstyle", "kind": "wall", "cost": 280, "beauty": 5, "size": Vector2(2.4, 1.0), "level": 7, "light": true},
	"chandelier": {"name": "Crystal Chandelier", "style": "oldstyle", "kind": "ceiling", "cost": 240, "beauty": 4, "size": Vector2(2, 2), "level": 6, "light": true},
	# ----------------------------------------------------------------- italian
	"wine_barrel": {"name": "Wine Barrel", "style": "italian", "kind": "floor", "cost": 55, "beauty": 1, "size": Vector2(1, 1), "level": 2},
	"olive_tree": {"name": "Olive Tree", "style": "italian", "kind": "floor", "cost": 90, "beauty": 2, "size": Vector2(1, 1), "level": 3},
	"wine_rack": {"name": "Wine Rack", "style": "italian", "kind": "floor", "cost": 120, "beauty": 2, "size": Vector2(2, 0.6), "level": 4},
	"vine_arch": {"name": "Grapevine Arch", "style": "italian", "kind": "floor", "cost": 160, "beauty": 3, "size": Vector2(3, 0.8), "level": 5},
	"vespa": {"name": "Vespa Scooter", "style": "italian", "kind": "floor", "cost": 200, "beauty": 4, "size": Vector2(2, 1), "level": 6},
	"pizza_oven": {"name": "Pizza Oven", "style": "italian", "kind": "floor", "cost": 300, "beauty": 5, "size": Vector2(2.4, 2.2), "level": 7, "light": true},
	"plate_rack": {"name": "Plate Rack", "style": "italian", "kind": "wall", "cost": 80, "beauty": 2, "size": Vector2(2.0, 0.2), "level": 3},
	# ------------------------------------------------------------------ french
	"lavender": {"name": "Lavender Pot", "style": "french", "kind": "floor", "cost": 50, "beauty": 1, "size": Vector2(1, 1), "level": 2},
	"easel_menu": {"name": "Chalkboard Easel", "style": "french", "kind": "floor", "cost": 45, "beauty": 1, "size": Vector2(1, 0.6), "level": 2},
	"paris_lamp": {"name": "Paris Street Lamp", "style": "french", "kind": "floor", "cost": 100, "beauty": 2, "size": Vector2(1, 1), "level": 3, "light": true},
	"macaron_case": {"name": "Macaron Display", "style": "french", "kind": "floor", "cost": 110, "beauty": 2, "size": Vector2(1.6, 0.8), "level": 4},
	"eiffel": {"name": "Eiffel Tower Model", "style": "french", "kind": "floor", "cost": 130, "beauty": 3, "size": Vector2(1, 1), "level": 5},
	"flower_cart": {"name": "Flower Cart", "style": "french", "kind": "floor", "cost": 150, "beauty": 3, "size": Vector2(2.4, 1.2), "level": 6},
	"rug_runner": {"name": "Striped Runner", "style": "french", "kind": "rug", "cost": 60, "beauty": 1, "size": Vector2(3.4, 1.2), "level": 2},
	"mirror": {"name": "Gilded Mirror", "style": "french", "kind": "wall", "cost": 110, "beauty": 2, "size": Vector2(1.2, 0.2), "level": 4},
}

const TABS := [
	["tables", "Tables"], ["bistro", "Bistro"], ["japanese", "Japanese"], ["oldstyle", "Old Style"],
	["italian", "Italian"], ["french", "French"], ["surfaces", "Walls & Floors"],
]

## Wall and floor finishes for the dining room. Each counts as 3 style points.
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
	# exterior
	"vases": {"name": "Table Flowers", "cat": "Exterior & Service", "desc": "a vase on every table (+1 ambience)", "cost": 70, "level": 1, "ambience": 1},
	"planters": {"name": "Flower Planters", "cat": "Exterior & Service", "desc": "blooms along the front (+2 ambience)", "cost": 130, "level": 1, "ambience": 2},
	"awning": {"name": "Awning & Sign", "cat": "Exterior & Service", "desc": "your name on a sign, +15% passers-by", "cost": 200, "level": 1, "ambience": 1},
	"lounge": {"name": "Waiting Lounge", "cat": "Exterior & Service", "desc": "queue waits 40% longer", "cost": 220, "level": 2, "ambience": 1},
	"host": {"name": "Host Stand", "cat": "Exterior & Service", "desc": "a greeter: queue waits 30% longer", "cost": 180, "level": 2, "ambience": 0},
	"fairy_lights": {"name": "Fairy Lights", "cat": "Exterior & Service", "desc": "twinkling string lights (+3 ambience)", "cost": 280, "level": 3, "ambience": 3},
	"music": {"name": "Music System", "cat": "Exterior & Service", "desc": "live atmosphere (+2 ambience)", "cost": 240, "level": 3, "ambience": 2},
	# kitchen
	"dishwasher": {"name": "Dishwasher", "cat": "Kitchen", "desc": "tables are cleared twice as fast", "cost": 220, "level": 2, "ambience": 0},
	"espresso": {"name": "Espresso Machine", "cat": "Kitchen", "desc": "every guest adds a $4 coffee", "cost": 260, "level": 3, "ambience": 0},
	"prep": {"name": "Prep Station", "cat": "Kitchen", "desc": "cooking 12% faster", "cost": 320, "level": 4, "ambience": 0},
}

## Each expansion pushes the west wall out (and widens the kitchen).
const EXPANSIONS := [
	{"id": "west_wing", "name": "West Wing", "desc": "+8 m dining room, +2 stoves, +2 server spots", "cost": 1200, "level": 4, "min_x": -20.0},
	{"id": "grand_hall", "name": "Grand Hall", "desc": "+8 m more dining room, +2 stoves", "cost": 3000, "level": 8, "min_x": -28.0},
	{"id": "terrace", "name": "Garden Terrace", "desc": "open-air terrace through a side door", "cost": 5000, "level": 12, "min_x": -28.0},
]

## Themed dishes need style points (decorate in that style) before you can add them.
const THEMED_DISHES := {
	"croissant": {"name": "Croissant & Cafe", "style": "french", "needs": 4, "price": 14, "cook": 3.0, "unlock": 200},
	"crepe": {"name": "Crepes", "style": "french", "needs": 8, "price": 17, "cook": 3.5, "unlock": 280},
	"pasta": {"name": "Pasta al Pomodoro", "style": "italian", "needs": 4, "price": 20, "cook": 5.0, "unlock": 250},
	"pizza": {"name": "Margherita Pizza", "style": "italian", "needs": 8, "price": 24, "cook": 6.0, "unlock": 320},
	"ramen": {"name": "Ramen Bowl", "style": "japanese", "needs": 4, "price": 22, "cook": 6.0, "unlock": 300},
	"sushi": {"name": "Sushi Platter", "style": "japanese", "needs": 8, "price": 28, "cook": 5.5, "unlock": 380},
	"tea": {"name": "Afternoon Tea", "style": "oldstyle", "needs": 6, "price": 32, "cook": 5.0, "unlock": 420},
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
	{"id": "fusion", "name": "Fusion Cuisine", "desc": "Have 4+ points in every style", "money": 500},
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
