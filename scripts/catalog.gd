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
	"sarawak": {"name": "Sarawak", "color": Color("c42820")},
}
## The decorating styles (every style except the shared Extras).
const STYLE_IDS := ["bistro", "japanese", "oldstyle", "italian", "french", "sarawak"]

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
	# ------------------------------------------------------------------ sarawak (sprites from the decor sheet)
	"sarawak_round_table": {"name": "Belian Round Table", "style": "sarawak", "kind": "table", "cost": 120, "beauty": 2, "size": Vector2(4.3, 4.3), "level": 2, "seats": 4},
	"sarawak_long_table": {"name": "Longhouse Feast Table", "style": "sarawak", "kind": "table", "cost": 380, "beauty": 3, "size": Vector2(3.8, 3.6), "level": 5, "seats": 6},
	"sarawak_totem_pole": {"name": "Carved Totem Pole", "style": "sarawak", "kind": "floor", "cost": 320, "beauty": 4, "size": Vector2(1.0, 1.0), "level": 5, "sprite": "totem_pole", "h": 3.4},
	"sarawak_kenyalang_statue": {"name": "Kenyalang Statue", "style": "sarawak", "kind": "floor", "cost": 260, "beauty": 4, "size": Vector2(1.2, 1.0), "level": 4, "sprite": "kenyalang_statue", "h": 1.6},
	"sarawak_lantern_post": {"name": "Lantern Post", "style": "sarawak", "kind": "floor", "cost": 140, "beauty": 2, "size": Vector2(1.0, 1.0), "level": 2, "sprite": "lantern_post", "h": 2.6, "fx": "light", "light": [0.0, 2.1, 0.0]},
	"sarawak_floor_lantern": {"name": "Carved Floor Lantern", "style": "sarawak", "kind": "floor", "cost": 90, "beauty": 2, "size": Vector2(1.0, 1.0), "level": 1, "sprite": "floor_lantern", "h": 1.3, "fx": "light", "light": [0.0, 0.8, 0.0]},
	"sarawak_potted_palm": {"name": "Potted Palm", "style": "sarawak", "kind": "floor", "cost": 45, "beauty": 1, "size": Vector2(1.0, 1.0), "level": 1, "sprite": "potted_palm", "h": 1.5},
	"sarawak_heliconia_pot": {"name": "Heliconia Pot", "style": "sarawak", "kind": "floor", "cost": 50, "beauty": 1, "size": Vector2(1.0, 1.0), "level": 1, "sprite": "heliconia_pot", "h": 1.4},
	"sarawak_bunga_raya_pot": {"name": "Bunga Raya Pot", "style": "sarawak", "kind": "floor", "cost": 55, "beauty": 2, "size": Vector2(1.0, 1.0), "level": 1, "sprite": "bunga_raya_pot", "h": 1.3},
	"sarawak_yellow_orchids": {"name": "Yellow Orchids", "style": "sarawak", "kind": "floor", "cost": 70, "beauty": 2, "size": Vector2(1.0, 1.0), "level": 2, "sprite": "yellow_orchids", "h": 1.0},
	"sarawak_pink_orchids": {"name": "Pink Orchids", "style": "sarawak", "kind": "floor", "cost": 70, "beauty": 2, "size": Vector2(1.0, 1.0), "level": 2, "sprite": "pink_orchids", "h": 1.0},
	"sarawak_leafy_pot": {"name": "Woven Pot Plant", "style": "sarawak", "kind": "floor", "cost": 45, "beauty": 1, "size": Vector2(1.0, 1.0), "level": 1, "sprite": "leafy_pot", "h": 1.4},
	"sarawak_wide_planter": {"name": "Wide Woven Planter", "style": "sarawak", "kind": "floor", "cost": 60, "beauty": 1, "size": Vector2(1.5, 1.0), "level": 2, "sprite": "wide_planter", "h": 1.1},
	"sarawak_low_planter": {"name": "Low Woven Planter", "style": "sarawak", "kind": "floor", "cost": 55, "beauty": 1, "size": Vector2(1.4, 1.0), "level": 2, "sprite": "low_planter", "h": 0.9},
	"sarawak_stump_table": {"name": "Tree-stump Table", "style": "sarawak", "kind": "floor", "cost": 110, "beauty": 2, "size": Vector2(1.6, 1.6), "level": 3, "sprite": "stump_table", "h": 1.1},
	"sarawak_rattan_sofa": {"name": "Rattan Sofa", "style": "sarawak", "kind": "floor", "cost": 240, "beauty": 3, "size": Vector2(2.6, 1.2), "level": 4, "sprite": "rattan_sofa", "h": 1.2},
	"sarawak_rattan_loveseat": {"name": "Rattan Loveseat", "style": "sarawak", "kind": "floor", "cost": 220, "beauty": 3, "size": Vector2(2.6, 1.2), "level": 4, "sprite": "rattan_loveseat", "h": 1.2},
	"sarawak_carved_chair": {"name": "Carved Chair", "style": "sarawak", "kind": "floor", "cost": 60, "beauty": 1, "size": Vector2(1.0, 1.0), "level": 2, "sprite": "carved_chair", "h": 1.4},
	"sarawak_rattan_chair": {"name": "Rattan Chair", "style": "sarawak", "kind": "floor", "cost": 55, "beauty": 1, "size": Vector2(1.0, 1.0), "level": 1, "sprite": "rattan_chair", "h": 1.4},
	"sarawak_bamboo_chair": {"name": "Bamboo Chair", "style": "sarawak", "kind": "floor", "cost": 50, "beauty": 1, "size": Vector2(1.0, 1.0), "level": 1, "sprite": "bamboo_chair", "h": 1.4},
	"sarawak_rattan_armchair": {"name": "Rattan Armchair", "style": "sarawak", "kind": "floor", "cost": 90, "beauty": 2, "size": Vector2(1.1, 1.1), "level": 3, "sprite": "rattan_armchair", "h": 1.3},
	"sarawak_rattan_drum_stool": {"name": "Rattan Drum Stool", "style": "sarawak", "kind": "floor", "cost": 40, "beauty": 1, "size": Vector2(1.0, 1.0), "level": 1, "sprite": "rattan_drum_stool", "h": 0.9},
	"sarawak_carved_drum": {"name": "Carved Drum", "style": "sarawak", "kind": "floor", "cost": 120, "beauty": 2, "size": Vector2(1.0, 1.0), "level": 3, "sprite": "carved_drum", "h": 1.0},
	"sarawak_bamboo_stool": {"name": "Bamboo Stool", "style": "sarawak", "kind": "floor", "cost": 35, "beauty": 1, "size": Vector2(1.0, 1.0), "level": 1, "sprite": "bamboo_stool", "h": 0.9},
	"sarawak_woven_drum": {"name": "Woven Drum", "style": "sarawak", "kind": "floor", "cost": 95, "beauty": 2, "size": Vector2(1.0, 1.0), "level": 3, "sprite": "woven_drum", "h": 1.0},
	"sarawak_pua_bench": {"name": "Pua Kumbu Bench", "style": "sarawak", "kind": "floor", "cost": 120, "beauty": 2, "size": Vector2(2.0, 1.0), "level": 3, "sprite": "pua_bench", "h": 0.7},
	"sarawak_painted_cabinet": {"name": "Painted Cabinet", "style": "sarawak", "kind": "floor", "cost": 280, "beauty": 3, "size": Vector2(1.8, 1.0), "level": 5, "sprite": "painted_cabinet", "h": 1.7},
	"sarawak_dish_cabinet": {"name": "Dish Dresser", "style": "sarawak", "kind": "floor", "cost": 260, "beauty": 3, "size": Vector2(1.8, 1.0), "level": 5, "sprite": "dish_cabinet", "h": 1.8},
	"sarawak_drinks_station": {"name": "Drinks Station", "style": "sarawak", "kind": "floor", "cost": 320, "beauty": 3, "size": Vector2(1.9, 1.0), "level": 6, "sprite": "drinks_station", "h": 1.6},
	"sarawak_buffet_counter": {"name": "Buffet Counter", "style": "sarawak", "kind": "floor", "cost": 380, "beauty": 4, "size": Vector2(2.4, 1.1), "level": 6, "sprite": "buffet_counter", "h": 1.5},
	"sarawak_feather_stand": {"name": "Hornbill Feather Stand", "style": "sarawak", "kind": "floor", "cost": 200, "beauty": 3, "size": Vector2(1.0, 1.0), "level": 5, "sprite": "feather_stand", "h": 1.7},
	"sarawak_ingan_basket": {"name": "Ingan Basket", "style": "sarawak", "kind": "floor", "cost": 65, "beauty": 1, "size": Vector2(1.0, 1.0), "level": 2, "sprite": "ingan_basket", "h": 1.1},
	"sarawak_lidded_basket": {"name": "Lidded Basket", "style": "sarawak", "kind": "floor", "cost": 60, "beauty": 1, "size": Vector2(1.0, 1.0), "level": 2, "sprite": "lidded_basket", "h": 0.9},
	"sarawak_gong_stand": {"name": "Gong Stand", "style": "sarawak", "kind": "floor", "cost": 300, "beauty": 4, "size": Vector2(1.8, 1.0), "level": 6, "sprite": "gong_stand", "h": 1.8},
	"sarawak_bell_stand": {"name": "Bell Stand", "style": "sarawak", "kind": "floor", "cost": 220, "beauty": 3, "size": Vector2(1.4, 1.0), "level": 5, "sprite": "bell_stand", "h": 1.8},
	"sarawak_fern_planter": {"name": "Fern Planter Box", "style": "sarawak", "kind": "floor", "cost": 70, "beauty": 1, "size": Vector2(1.8, 0.9), "level": 2, "sprite": "fern_planter", "h": 1.0},
	"sarawak_hibiscus_planter": {"name": "Hibiscus Planter Box", "style": "sarawak", "kind": "floor", "cost": 85, "beauty": 2, "size": Vector2(1.8, 0.9), "level": 3, "sprite": "hibiscus_planter", "h": 1.0},
	"sarawak_palm_planter": {"name": "Palm Planter Box", "style": "sarawak", "kind": "floor", "cost": 75, "beauty": 1, "size": Vector2(1.8, 0.9), "level": 2, "sprite": "palm_planter", "h": 1.0},
	"sarawak_carved_railing": {"name": "Carved Railing", "style": "sarawak", "kind": "floor", "cost": 90, "beauty": 1, "size": Vector2(2.0, 0.5), "level": 3, "sprite": "carved_railing", "h": 1.1},
	"sarawak_carved_gate": {"name": "Carved Gate", "style": "sarawak", "kind": "floor", "cost": 110, "beauty": 2, "size": Vector2(2.0, 0.5), "level": 4, "sprite": "carved_gate", "h": 1.2},
	"sarawak_rattan_screen": {"name": "Rattan Folding Screen", "style": "sarawak", "kind": "floor", "cost": 140, "beauty": 2, "size": Vector2(2.2, 0.6), "level": 3, "sprite": "rattan_screen", "h": 1.8},
	"sarawak_kenyalang_panel": {"name": "Kenyalang Carved Panel", "style": "sarawak", "kind": "wall", "cost": 300, "beauty": 4, "size": Vector2(3.2, 0.2), "level": 6, "sprite": "kenyalang_panel", "h": 0.7, "y": 2.9},
	"sarawak_carved_panel": {"name": "Carved Wood Panel", "style": "sarawak", "kind": "wall", "cost": 180, "beauty": 3, "size": Vector2(0.9, 0.2), "level": 4, "sprite": "carved_panel", "h": 2.2, "y": 1.9},
	"sarawak_woven_panel": {"name": "Woven Rattan Panel", "style": "sarawak", "kind": "wall", "cost": 110, "beauty": 2, "size": Vector2(0.9, 0.2), "level": 2, "sprite": "woven_panel", "h": 2.2, "y": 1.9},
	"sarawak_pua_weave": {"name": "Pua Kumbu Weave", "style": "sarawak", "kind": "wall", "cost": 150, "beauty": 2, "size": Vector2(0.8, 0.2), "level": 3, "sprite": "pua_weave", "h": 2.2, "y": 1.9},
	"sarawak_pua_hanging_a": {"name": "Pua Kumbu Hanging", "style": "sarawak", "kind": "wall", "cost": 120, "beauty": 2, "size": Vector2(0.7, 0.2), "level": 2, "sprite": "pua_hanging_a", "h": 1.6, "y": 2.0},
	"sarawak_pua_hanging_b": {"name": "Pua Kumbu Hanging II", "style": "sarawak", "kind": "wall", "cost": 120, "beauty": 2, "size": Vector2(0.7, 0.2), "level": 2, "sprite": "pua_hanging_b", "h": 1.6, "y": 2.0},
	"sarawak_sun_disc": {"name": "Woven Sun Disc", "style": "sarawak", "kind": "wall", "cost": 130, "beauty": 2, "size": Vector2(1.1, 0.2), "level": 3, "sprite": "sun_disc", "h": 1.1, "y": 2.2},
	"sarawak_woven_fan": {"name": "Woven Fan", "style": "sarawak", "kind": "wall", "cost": 90, "beauty": 1, "size": Vector2(1.1, 0.2), "level": 2, "sprite": "woven_fan", "h": 0.9, "y": 2.3},
	"sarawak_terendak_hat": {"name": "Terendak Hat", "style": "sarawak", "kind": "wall", "cost": 80, "beauty": 1, "size": Vector2(1.1, 0.2), "level": 1, "sprite": "terendak_hat", "h": 0.7, "y": 2.4},
	"sarawak_buffalo_horns": {"name": "Buffalo Horns", "style": "sarawak", "kind": "wall", "cost": 160, "beauty": 2, "size": Vector2(1.0, 0.2), "level": 4, "sprite": "buffalo_horns", "h": 0.8, "y": 2.6},
	"sarawak_terabai_shield_a": {"name": "Terabai Shield", "style": "sarawak", "kind": "wall", "cost": 140, "beauty": 2, "size": Vector2(0.5, 0.2), "level": 3, "sprite": "terabai_shield_a", "h": 1.4, "y": 2.0},
	"sarawak_terabai_shield_b": {"name": "Terabai Shield II", "style": "sarawak", "kind": "wall", "cost": 140, "beauty": 2, "size": Vector2(0.5, 0.2), "level": 3, "sprite": "terabai_shield_b", "h": 1.4, "y": 2.0},
	"sarawak_terabai_shield_c": {"name": "Terabai Shield III", "style": "sarawak", "kind": "wall", "cost": 140, "beauty": 2, "size": Vector2(0.5, 0.2), "level": 3, "sprite": "terabai_shield_c", "h": 1.4, "y": 2.0},
	"sarawak_spirit_paddle_a": {"name": "Carved Paddle", "style": "sarawak", "kind": "wall", "cost": 70, "beauty": 1, "size": Vector2(0.3, 0.2), "level": 2, "sprite": "spirit_paddle_a", "h": 1.5, "y": 2.0},
	"sarawak_spirit_paddle_b": {"name": "Carved Paddle II", "style": "sarawak", "kind": "wall", "cost": 70, "beauty": 1, "size": Vector2(0.3, 0.2), "level": 2, "sprite": "spirit_paddle_b", "h": 1.5, "y": 2.0},
	"sarawak_rattan_dome_lamp": {"name": "Rattan Dome Lamp", "style": "sarawak", "kind": "ceiling", "cost": 90, "beauty": 2, "size": Vector2(1.0, 1.0), "level": 2, "sprite": "rattan_dome_lamp", "h": 0.8, "y": 2.8, "fx": "light", "light": [0.0, 3.1, 0.0]},
	"sarawak_rattan_lantern": {"name": "Rattan Lantern", "style": "sarawak", "kind": "ceiling", "cost": 80, "beauty": 2, "size": Vector2(1.0, 1.0), "level": 1, "sprite": "rattan_lantern", "h": 1.0, "y": 2.6, "fx": "light", "light": [0.0, 2.9, 0.0]},
	"sarawak_belian_lantern": {"name": "Belian Lantern", "style": "sarawak", "kind": "ceiling", "cost": 100, "beauty": 2, "size": Vector2(1.0, 1.0), "level": 3, "sprite": "belian_lantern", "h": 1.0, "y": 2.6, "fx": "light", "light": [0.0, 2.9, 0.0]},
	"sarawak_hanging_fern": {"name": "Hanging Fern", "style": "sarawak", "kind": "ceiling", "cost": 60, "beauty": 1, "size": Vector2(1.0, 1.0), "level": 1, "sprite": "hanging_fern", "h": 1.3, "y": 2.4},
	"sarawak_hanging_hibiscus": {"name": "Hanging Hibiscus", "style": "sarawak", "kind": "ceiling", "cost": 75, "beauty": 2, "size": Vector2(1.0, 1.0), "level": 2, "sprite": "hanging_hibiscus", "h": 1.2, "y": 2.5},
	"sarawak_bamboo_chimes": {"name": "Bamboo Wind Chimes", "style": "sarawak", "kind": "ceiling", "cost": 50, "beauty": 1, "size": Vector2(1.0, 1.0), "level": 1, "sprite": "bamboo_chimes", "h": 1.0, "y": 2.6},
	"sarawak_pua_rug": {"name": "Pua Kumbu Rug", "style": "sarawak", "kind": "rug", "cost": 90, "beauty": 1, "size": Vector2(3.0, 2.0), "level": 2, "sprite": "pua_rug"},
	"sarawak_pua_runner": {"name": "Diamond Weave Rug", "style": "sarawak", "kind": "rug", "cost": 85, "beauty": 1, "size": Vector2(2.4, 2.4), "level": 2, "sprite": "pua_runner"},
	"sarawak_round_woven_rug": {"name": "Round Woven Rug", "style": "sarawak", "kind": "rug", "cost": 80, "beauty": 1, "size": Vector2(2.6, 2.6), "level": 2, "sprite": "round_woven_rug"},
	"sarawak_tasselled_rug": {"name": "Tasselled Rug", "style": "sarawak", "kind": "rug", "cost": 95, "beauty": 1, "size": Vector2(3.0, 2.0), "level": 3, "sprite": "tasselled_rug"},
	"sarawak_rattan_mat": {"name": "Rattan Mat", "style": "sarawak", "kind": "rug", "cost": 50, "beauty": 1, "size": Vector2(3.0, 3.0), "level": 1, "sprite": "rattan_mat"},
}

## Seat models placed around each table (the parasol table has its seats built in).
const TABLE_SEAT_MODEL := {
	"french_cafe_table": "french_bistro_chair", "italian_trattoria_table": "italian_rustic_chair",
	"japanese_low_table": "japanese_floor_cushion", "oldstyle_banquet_table": "oldstyle_velvet_chair",
}

const TABS := [
	["tables", "Tables"], ["bistro", "Bistro"], ["japanese", "Japanese"], ["oldstyle", "Old Style"],
	["italian", "Italian"], ["french", "French"], ["sarawak", "Sarawak"], ["shared", "Extras"], ["surfaces", "Walls & Floors"],
]

## Wall and floor finishes for the dining room (textures from the asset pack). Each counts as 3 style points.
const WALLS := {
	"bistro": {"name": "Bistro Teal", "cost": 0, "level": 1},
	"french": {"name": "Pastel Panels", "cost": 350, "level": 2},
	"italian": {"name": "Rustic Brick", "cost": 350, "level": 3},
	"japanese": {"name": "Shoji Panels", "cost": 350, "level": 4},
	"oldstyle": {"name": "Damask Wallpaper", "cost": 400, "level": 5},
	"sarawak": {"name": "Belian & Pua Kumbu", "cost": 380, "level": 3},
}
const FLOORS := {
	"bistro": {"name": "Wood Planks", "cost": 0, "level": 1},
	"french": {"name": "Marble Checker", "cost": 400, "level": 2},
	"italian": {"name": "Terracotta Tiles", "cost": 350, "level": 3},
	"japanese": {"name": "Tatami Mats", "cost": 350, "level": 4},
	"oldstyle": {"name": "Herringbone Parquet", "cost": 400, "level": 5},
	"sarawak": {"name": "Woven Rattan", "cost": 380, "level": 3},
}

const UPGRADES := {
	"vases": {"name": "Table Flowers", "cat": "Exterior & Service", "desc": "a vase on every table (+1 ambience)", "cost": 70, "level": 1, "ambience": 1},
	"planters": {"name": "Flower Planters", "cat": "Exterior & Service", "desc": "blooms along the front (+2 ambience)", "cost": 130, "level": 1, "ambience": 2},
	"awning": {"name": "Awning & Sign", "cat": "Exterior & Service", "desc": "your name on a sign, +15% passers-by", "cost": 200, "level": 1, "ambience": 1},
	"lounge": {"name": "Waiting Lounge", "cat": "Exterior & Service", "desc": "the queue waits 40% longer", "cost": 275, "level": 2, "ambience": 1},
	"host": {"name": "Host Stand", "cat": "Exterior & Service", "desc": "a greeter: the queue waits 30% longer", "cost": 225, "level": 2, "ambience": 0},
	"fairy_lights": {"name": "Fairy Lights", "cat": "Exterior & Service", "desc": "twinkling string lights (+3 ambience)", "cost": 420, "level": 3, "ambience": 3},
	"music": {"name": "Jukebox", "cat": "Exterior & Service", "desc": "music for the dining room (+2 ambience)", "cost": 360, "level": 3, "ambience": 2},
	"queue_benches": {"name": "Queue Benches", "cat": "Exterior & Service", "desc": "the queue holds 5 parties", "cost": 300, "level": 2, "ambience": 0,
		"level_costs": [300, 900, 2200], "level_needs": [2, 5, 9],
		"level_desc": ["the queue holds 5 parties", "the queue holds 7 parties", "the queue holds 9 parties"]},
	"loyalty_cards": {"name": "Loyalty Cards", "cat": "Exterior & Service", "desc": "regulars come back more often and tip 8% more", "cost": 600, "level": 4, "ambience": 0},
	"valet": {"name": "Valet Parking", "cat": "Exterior & Service", "desc": "more VIPs, and they arrive relaxed (needs the Car Park)", "cost": 1500, "level": 8, "ambience": 0, "needs_exp": "car_park"},
	"food_truck": {"name": "Food Truck", "cat": "Exterior & Service", "desc": "sells your dishes around town: earns money every day", "cost": 2500, "level": 7, "ambience": 0},
	"gift_shop": {"name": "Gift Shop", "cat": "Exterior & Service", "desc": "some guests buy an $8 souvenir on the way out", "cost": 1200, "level": 6, "ambience": 0},
	# dining room (rank and comfy seating have levels 1-3: "level_costs" / "level_needs" / "level_desc")
	"restaurant_rank": {"name": "Restaurant Rank", "cat": "Dining room", "desc": "Fine Bistro: prices +12%, more VIPs, candles on every table; guests expect quicker service", "cost": 3000, "level": 6, "ambience": 1,
		"level_costs": [3000, 12000, 35000], "level_needs": [6, 12, 20],
		"level_desc": ["Fine Bistro: prices +12%, more VIPs, candles on every table; guests expect quicker service", "Fine Dining: prices +24%, even more VIPs", "Grand Restaurant: prices +36%, the most VIPs"]},
	"comfy_seating": {"name": "Comfy Seating", "cat": "Dining room", "desc": "seated guests lose patience 10% slower", "cost": 400, "level": 2, "ambience": 1,
		"level_costs": [400, 1200, 3000], "level_needs": [2, 6, 10],
		"level_desc": ["seated guests lose patience 10% slower", "seated guests lose patience 20% slower", "seated guests lose patience 30% slower"]},
	"climate": {"name": "Air Conditioning & Heaters", "cat": "Dining room", "desc": "bad weather no longer wears guests down, and keeps fewer away", "cost": 900, "level": 5, "ambience": 0},
	"restrooms": {"name": "Restrooms", "cat": "Dining room", "desc": "+2 ambience, guests leave a little happier", "cost": 450, "level": 2, "ambience": 2},
	"kids_corner": {"name": "Kids' Corner", "cat": "Dining room", "desc": "families come: they stay patient longer and add a $5 dessert each", "cost": 650, "level": 4, "ambience": 1},
	"seasonal_decor": {"name": "Seasonal Decorations", "cat": "Dining room", "desc": "decorations that change with the season (+5 ambience)", "cost": 700, "level": 4, "ambience": 5},
	"dessert_case": {"name": "Dessert Display Case", "cat": "Dining room", "desc": "some parties buy a cake to take home", "cost": 650, "level": 3, "ambience": 1},
	"stage": {"name": "Live Music Stage", "cat": "Dining room", "desc": "a pianist plays from 17:00: +4 ambience and +8% tips in the evening ($30/day)", "cost": 1800, "level": 7, "ambience": 0},
	# service & income
	"ice_cream_cart": {"name": "Ice-Cream Cart", "cat": "Beach", "seaside": true, "desc": "a cart on the beach sells cones all day: steady income, double in a heatwave", "cost": 600, "level": 2, "ambience": 1},
	"beach_bar": {"name": "Beach Bar", "cat": "Beach", "seaside": true, "desc": "a thatched bar on the sand sells drinks to beachgoers, busiest at sunset", "cost": 1400, "level": 4, "ambience": 2},
	"surf_rental": {"name": "Surfboard Rental", "cat": "Beach", "seaside": true, "desc": "a surf hut and surfers in the waves: pays out at closing, twice as much on windy days", "cost": 1800, "level": 6, "ambience": 1},
	"sunset_happy_hour": {"name": "Sunset Happy Hour", "cat": "Beach", "seaside": true, "desc": "17:30 to 19:30 is a sunset rush: 40% more guests and +15% tips (not in the rain)", "cost": 900, "level": 3, "ambience": 1},
	"shade_umbrellas": {"name": "Shade Umbrellas", "cat": "Beach", "seaside": true, "desc": "big umbrellas over the open-air tables: guests out there lose patience 25% slower, rain or shine", "cost": 700, "level": 3, "ambience": 1},
	"lifeguard": {"name": "Lifeguard on Duty", "cat": "Beach", "seaside": true, "desc": "a lifeguard in the tower keeps the beach safe: 10% more guests on beach days", "cost": 1000, "level": 5, "ambience": 0},
	"sandcastle_contest": {"name": "Sandcastle Contest", "cat": "Beach", "seaside": true, "desc": "families flock to build sandcastles: 15% more guests when the sun is out", "cost": 1200, "level": 7, "ambience": 1},
	"vip_cabanas": {"name": "VIP Cabanas", "cat": "Beach", "seaside": true, "desc": "three shaded cabanas on the sand, rented by the day, and VIPs come 50% more often", "cost": 2600, "level": 9, "ambience": 2},
	"serving_trays": {"name": "Serving Trays", "cat": "Service & income", "desc": "waiters carry three plates at once instead of two", "cost": 750, "level": 5, "ambience": 0},
	"serving_trolley": {"name": "Serving Trolley", "cat": "Service & income", "desc": "waiters and food runners wheel out up to five plates at once", "cost": 1600, "level": 8, "ambience": 0, "needs_up": "serving_trays"},
	"card_machine": {"name": "Card Machine", "cat": "Service & income", "desc": "guests pay at once instead of waiting for the bill, +6% tips", "cost": 300, "level": 2, "ambience": 0},
	"qr_menus": {"name": "QR Menus", "cat": "Service & income", "desc": "guests order from their phones when no waiter is free", "cost": 350, "level": 2, "ambience": 0},
	"bar_counter": {"name": "Bar Counter", "cat": "Service & income", "desc": "guests in the queue buy $4 drinks and wait 20% longer", "cost": 700, "level": 4, "ambience": 1},
	"takeaway": {"name": "Takeaway Window", "cat": "Service & income", "desc": "when it's full, small parties take their food away instead of leaving", "cost": 800, "level": 4, "ambience": 0},
	"delivery": {"name": "Delivery Rider", "cat": "Service & income", "desc": "phone orders from 11:00 to 21:30, delivered by scooter (+$4 each, $25/day)", "cost": 1200, "level": 6, "ambience": 0},
	"catering": {"name": "Catering Contracts", "cat": "Service & income", "desc": "offers to cook big orders for events: accept or decline", "cost": 900, "level": 6, "ambience": 0},
	"reservations": {"name": "Reservations Book", "cat": "Service & income", "desc": "parties book a table for a set time and pay 20% more if it's ready", "cost": 500, "level": 3, "ambience": 0},
	"dishwasher": {"name": "Dishwasher", "cat": "Kitchen", "desc": "tables are cleared twice as fast", "cost": 275, "level": 2, "ambience": 0},
	"espresso": {"name": "Espresso Machine", "cat": "Kitchen", "desc": "every guest adds a $4 coffee", "cost": 390, "level": 3, "ambience": 0},
	"busser": {"name": "Busser", "cat": "Kitchen", "desc": "clears tables and scrubs the kitchen", "cost": 450, "level": 3, "ambience": 0},
	"wok": {"name": "Wok Burner", "cat": "Kitchen", "desc": "noodles & soups cook 20% faster", "cost": 380, "level": 3, "ambience": 0},
	"steamer": {"name": "Steamer & Stockpot", "cat": "Kitchen", "desc": "curries & stews cook 20% faster", "cost": 380, "level": 4, "ambience": 0},
	"charcoal_grill": {"name": "Charcoal Grill", "cat": "Kitchen", "desc": "grill & roast dishes cook 20% faster", "cost": 420, "level": 4, "ambience": 0},
	"cold_prep": {"name": "Cold Prep Counter", "cat": "Kitchen", "desc": "sushi, salads & cold desserts 20% faster", "cost": 360, "level": 5, "ambience": 0},
	"stone_oven": {"name": "Stone Oven", "cat": "Kitchen", "desc": "baking & desserts cook 20% faster", "cost": 450, "level": 5, "ambience": 0},
	"prep": {"name": "Prep Station", "cat": "Kitchen", "desc": "cooking 12% faster", "cost": 560, "level": 4, "ambience": 0},
	"generator": {"name": "Backup Generator", "cat": "Kitchen", "desc": "the kitchen keeps cooking in a power cut", "cost": 800, "level": 5, "ambience": 0},
	"herb_garden": {"name": "Herb Garden", "cat": "Kitchen", "desc": "grow your own: groceries cost 15% less", "cost": 1100, "level": 6, "ambience": 1},
	"pass_shelf": {"name": "Plate Shelf", "cat": "Kitchen", "desc": "a steel shelf over the pass: room for six more finished dishes", "cost": 900, "level": 4, "ambience": 0},
	"heat_lamps": {"name": "Heat Lamps", "cat": "Kitchen", "desc": "plates stay hot on the pass 3x longer", "cost": 500, "level": 3, "ambience": 0},
	"sprinkler": {"name": "Fire Sprinklers", "cat": "Kitchen", "desc": "pan fires go out by themselves", "cost": 600, "level": 4, "ambience": 0},
	"extractor_hood": {"name": "Extractor Hoods", "cat": "Kitchen", "desc": "60% fewer pan fires, 30% less mess", "cost": 700, "level": 4, "ambience": 0},
	"walk_in_fridge": {"name": "Walk-in Fridge", "cat": "Kitchen", "desc": "the pantry holds 50% more", "cost": 900, "level": 5, "ambience": 0},
	"kitchen_ext": {"name": "Kitchen Extension", "cat": "Kitchen", "desc": "a second cook at every stove", "cost": 1600, "level": 6, "ambience": 0},
	"kitchen_porter": {"name": "Kitchen Porter", "cat": "Kitchen staff", "desc": "washes up all day: the kitchen stays clean ($15/day)", "cost": 400, "level": 3, "ambience": 0},
	"prep_cook": {"name": "Prep Cook", "cat": "Kitchen staff", "desc": "prepares ingredients: every dish 10% faster ($20/day)", "cost": 500, "level": 4, "ambience": 0},
	"sous_chef": {"name": "Sous Chef", "cat": "Kitchen staff", "desc": "helps the busiest chef: everyone cooks 15% faster ($30/day)", "cost": 900, "level": 6, "ambience": 0},
	"break_room": {"name": "Staff Break Room", "cat": "Kitchen staff", "desc": "tired staff take short coffee breaks and come back at full speed; rested staff learn faster: +30% XP", "cost": 800, "level": 5, "ambience": 0},
	"food_runner": {"name": "Food Runner", "cat": "Kitchen staff", "desc": "waits at the pass and only carries plates to the tables, three at a time ($25/day)", "cost": 1000, "level": 5, "ambience": 0},
	"food_runner2": {"name": "Second Food Runner", "cat": "Kitchen staff", "desc": "another food runner for a busy pass ($25/day)", "cost": 1800, "level": 9, "ambience": 0, "needs_up": "food_runner"},
	"head_waiter": {"name": "Head Waiter", "cat": "Kitchen staff", "desc": "runs the floor: waiters move 12% faster and take orders quicker ($35/day)", "cost": 1400, "level": 7, "ambience": 0},
	"busser2": {"name": "Second Busser", "cat": "Kitchen", "desc": "another busser for busy dining rooms", "cost": 900, "level": 8, "ambience": 0},
	"copper_cookware": {"name": "Copper Cookware", "cat": "Prestige", "desc": "every dish 2+ stars, cooking 10% faster", "cost": 4000, "level": 10, "ambience": 0},
	"wine_cellar": {"name": "Wine Cellar", "cat": "Prestige", "desc": "every guest adds a $6 drink", "cost": 6000, "level": 12, "ambience": 1},
	"chefs_table": {"name": "Chef's Table", "cat": "Prestige", "desc": "VIP parties come twice as often", "cost": 8000, "level": 14, "ambience": 1},
	"golden_service": {"name": "Golden Service", "cat": "Prestige", "desc": "+20% tips from every guest", "cost": 12000, "level": 16, "ambience": 0},
	"staff_academy": {"name": "Staff Academy", "cat": "Prestige", "desc": "staff can train up to level 8", "cost": 15000, "level": 18, "ambience": 0},
	"michelin_challenge": {"name": "Michelin Star Challenge", "cat": "Prestige", "desc": "invite the inspectors: impress 3 of them for a star (+10% prices, more guests; needs Grand Restaurant)", "cost": 20000, "level": 20, "ambience": 0, "needs_rank": 3},
}

## Each expansion pushes the west wall out (and widens the kitchen).
const EXPANSIONS := [
	{"id": "west_wing", "name": "West Wing", "desc": "+8 m dining room, +2 stoves, +2 server spots", "cost": 2000, "level": 4, "min_x": -20.0},
	{"id": "grand_hall", "name": "Grand Hall", "desc": "+8 m more dining room, +2 stoves, +2 server spots", "cost": 7500, "level": 8, "min_x": -28.0},
	{"id": "terrace", "name": "Garden Terrace", "desc": "open-air terrace through a side door (needs the Grand Hall)", "cost": 15000, "level": 12, "min_x": -28.0},
	# extra areas ("free": bought in any order once the level is reached)
	{"id": "sidewalk_cafe", "name": "Sidewalk Cafe", "desc": "open-air tables on the plot next door (busy in good weather)", "cost": 1200, "level": 3, "free": true},
	{"id": "car_park", "name": "Car Park", "desc": "parking behind the restaurant: 8% more guests (unlocks Valet Parking)", "cost": 2500, "level": 5, "free": true},
	{"id": "bakery", "name": "Bakery Room", "desc": "a baker out back: sweets cook 30% faster, cakes sell better", "cost": 5000, "level": 7, "free": true},
	{"id": "kitchen_wing", "name": "Kitchen Wing", "desc": "a back kitchen with 4 more stoves, passing plates through a hatch", "cost": 9000, "level": 9, "free": true},
	{"id": "east_wing", "name": "East Wing", "desc": "an indoor annex next door for more tables", "cost": 10000, "level": 10, "free": true},
	{"id": "hawker", "name": "Hawker Court", "desc": "an open-air food court past the East Wing: big groups come", "cost": 11000, "level": 11, "free": true},
	{"id": "private_rooms", "name": "Private Dining Rooms", "desc": "two rooms upstairs for VIPs and bookings: they pay double", "cost": 12000, "level": 12, "free": true},
	{"id": "basement", "name": "Basement Wine Bar", "desc": "guests go down for a nightcap after dinner (needs the Wine Cellar)", "cost": 14000, "level": 13, "free": true, "needs_upgrade": "wine_cellar"},
	{"id": "rooftop", "name": "Rooftop Dining", "desc": "tables on the roof: +15% tips at sunset", "cost": 20000, "level": 14, "free": true},
	{"id": "pier", "name": "Pier Restaurant", "desc": "tables out at the end of the pier, over the waves: +20% tips there (closed in the rain)", "cost": 25000, "level": 15, "free": true, "seaside": true},
	{"id": "franchise", "name": "Second Restaurant", "desc": "open a Seaside Cafe on the beach with its own seafood menu and run it from scratch (your recipes, wall & floor finishes and best chef come along); switch with the Restaurants button", "cost": 50000, "level": 16, "free": true},
]

## The Seaside Cafe (Restaurant 2) has its own beach expansions: the same kinds of room, but
## built and named for the beach (and a few priced differently). "pier" is only there.
const SEA_EXPANSIONS := {
	"west_wing": {"name": "Ocean View Room", "desc": "+8 m dining room with big sea windows, +2 stoves, +2 server spots", "cost": 2400},
	"grand_hall": {"name": "Sunset Hall", "desc": "+8 m more dining room facing the sunset, +2 stoves, +2 server spots", "cost": 8000},
	"terrace": {"name": "Dune Terrace", "desc": "an open-air terrace in the dunes through a side door (needs the Sunset Hall)", "cost": 15000},
	"sidewalk_cafe": {"name": "Beach Deck", "desc": "a driftwood deck with umbrella tables next door (busy in good weather)", "cost": 1500},
	"car_park": {"name": "Beach Parking", "desc": "parking for beachgoers: 8% more guests (unlocks the Beach Shuttle)", "cost": 2500},
	"bakery": {"name": "Gelato Parlour", "desc": "a gelato maker out back: sweets cook 30% faster, desserts sell better", "cost": 5000},
	"kitchen_wing": {"name": "Seafood Prep Kitchen", "desc": "a back kitchen for the day's catch: 4 more stoves, passing plates through a hatch", "cost": 9000},
	"east_wing": {"name": "Boathouse Lounge", "desc": "an old boathouse next door, done up with more tables", "cost": 10000},
	"hawker": {"name": "Boardwalk Food Hall", "desc": "six food stalls on a boardwalk past the Boathouse: big groups come", "cost": 12000},
	"private_rooms": {"name": "Sea View Suites", "desc": "two private rooms over the waves for VIPs and bookings: they pay double", "cost": 12000},
	"basement": {"name": "Sea Cave Bar", "desc": "guests stroll down to a candle-lit sea cave for a nightcap (needs the Beach Bar)", "cost": 14000, "needs_upgrade": "beach_bar"},
	"rooftop": {"name": "Sunset Roof Deck", "desc": "tables on the roof over the bay: +15% tips at sunset", "cost": 20000},
}

## ...and beach versions of the upgrades: the same effects, under the Seaside Cafe's own names.
const SEA_UPGRADES := {
	"vases": {"name": "Seashell Centrepieces", "desc": "shells and sea glass on every table (+1 ambience)"},
	"planters": {"name": "Tropical Planters", "desc": "palms and hibiscus along the front (+2 ambience)"},
	"awning": {"name": "Surf Shack Sign", "desc": "your name over the door, +15% passers-by"},
	"lounge": {"name": "Shady Waiting Deck", "desc": "the queue waits 40% longer"},
	"host": {"name": "Beach Host", "desc": "a greeter with a lei: the queue waits 30% longer"},
	"fairy_lights": {"name": "Lantern Strings", "desc": "glowing lantern strings for warm beach nights (+3 ambience)"},
	"music": {"name": "Steel-Drum Jukebox", "desc": "island tunes for the dining room (+2 ambience)"},
	"queue_benches": {"name": "Driftwood Benches", "desc": "the queue holds 5 parties"},
	"loyalty_cards": {"name": "Beach Club Cards", "desc": "regulars come back more often and tip 8% more"},
	"valet": {"name": "Beach Shuttle", "desc": "more VIPs, and they arrive relaxed (needs Beach Parking)"},
	"food_truck": {"name": "Beach Food Truck", "desc": "sells your dishes along the seafront: earns money every day"},
	"gift_shop": {"name": "Seashell Gift Shop", "desc": "some guests buy an $8 souvenir on the way out"},
	"climate": {"name": "Sea-Breeze Fans & Heaters", "desc": "bad weather no longer wears guests down, and keeps fewer away"},
	"kids_corner": {"name": "Sandpit Kids' Corner", "desc": "families come: they stay patient longer and add a $5 dessert each"},
	"seasonal_decor": {"name": "Beach Festival Decorations", "desc": "decorations that change with the season (+5 ambience)"},
	"dessert_case": {"name": "Gelato Freezer", "desc": "some parties buy a tub of gelato to take home"},
	"stage": {"name": "Sunset Music Stage", "desc": "live music from 17:00: +4 ambience and +8% tips in the evening ($30/day)"},
	"bar_counter": {"name": "Smoothie Counter", "desc": "guests in the queue buy $4 smoothies and wait 20% longer"},
	"takeaway": {"name": "Beach Takeaway Hatch", "desc": "when it's full, small parties take their food to the beach instead of leaving"},
	"catering": {"name": "Beach Party Catering", "desc": "offers to cook big orders for beach parties: accept or decline"},
	"reservations": {"name": "Sunset Table Bookings", "desc": "parties book a table for a set time and pay 20% more if it's ready"},
	"espresso": {"name": "Iced Coffee Machine", "desc": "every guest adds a $4 iced coffee"},
	"charcoal_grill": {"name": "Seafood Grill", "desc": "grill & roast dishes cook 20% faster"},
	"herb_garden": {"name": "Fishing Boat Deal", "desc": "a local boat sells you its catch: groceries cost 15% less"},
	"copper_cookware": {"name": "Cast-Iron Seafood Pans", "desc": "every dish 2+ stars, cooking 10% faster"},
	"wine_cellar": {"name": "Cocktail Cabana", "desc": "every guest adds a $6 cocktail"},
	"chefs_table": {"name": "Captain's Table", "desc": "VIP parties come twice as often"},
	"golden_service": {"name": "Five-Star Beach Service", "desc": "+20% tips from every guest"},
	"staff_academy": {"name": "Beach Hospitality Academy", "desc": "staff can train up to level 8"},
}
## Upgrade groups with their own name at the Seaside Cafe.
const SEA_CATS := {"Exterior & Service": "Beachfront & Service", "Prestige": "Beach Prestige"}


## Themed dishes need style points (decorate in that style) before you can add them.
const THEMED_DISHES := {
	"croissant": {"name": "Croissant & Cafe", "style": "french", "needs": 4, "price": 14, "cook": 3.0, "unlock": 200, "model": "food_croissant_coffee"},
	"crepe": {"name": "Crepes", "style": "french", "needs": 8, "price": 17, "cook": 3.5, "unlock": 280, "model": "food_crepes"},
	"pasta": {"name": "Pasta", "style": "italian", "needs": 4, "price": 20, "cook": 5.0, "unlock": 250, "model": "food_pasta"},
	"pizza": {"name": "Margherita Pizza", "style": "italian", "needs": 8, "price": 24, "cook": 6.0, "unlock": 320, "model": "food_pizza"},
	"ramen": {"name": "Ramen Bowl", "style": "japanese", "needs": 4, "price": 22, "cook": 6.0, "unlock": 300, "model": "food_ramen"},
	"sushi": {"name": "Sushi Platter", "style": "japanese", "needs": 8, "price": 28, "cook": 5.5, "unlock": 380, "model": "food_sushi"},
	"tea": {"name": "Afternoon Tea", "style": "oldstyle", "needs": 6, "price": 32, "cook": 5.0, "unlock": 420, "model": "food_afternoon_tea"},
	# Sarawak dishes (pictures cut from the food sheet; "icon" = assets/sarawak/food/<icon>.png)
	"sarawak_laksa": {"name": "Sarawak Laksa", "style": "sarawak", "needs": 0, "price": 18, "cook": 5.0, "unlock": 150, "icon": "sarawak_laksa"},
	"kolo_mee": {"name": "Kolo Mee", "style": "sarawak", "needs": 0, "price": 14, "cook": 3.5, "unlock": 120, "icon": "kolo_mee"},
	"kampua_mee": {"name": "Kampua Mee", "style": "sarawak", "needs": 0, "price": 14, "cook": 3.5, "unlock": 130, "icon": "kampua_mee"},
	"kuih_cincin": {"name": "Kuih Cincin", "style": "sarawak", "needs": 0, "price": 9, "cook": 2.5, "unlock": 90, "icon": "kuih_cincin"},
	"ais_kacang": {"name": "Ais Kacang", "style": "sarawak", "needs": 0, "price": 10, "cook": 2.5, "unlock": 100, "icon": "ais_kacang"},
	"midin_belacan": {"name": "Midin Belacan", "style": "sarawak", "needs": 3, "price": 13, "cook": 3.0, "unlock": 160, "icon": "midin_belacan"},
	"blue_nasi_lemak": {"name": "Blue Nasi Lemak", "style": "sarawak", "needs": 3, "price": 16, "cook": 4.0, "unlock": 200, "icon": "blue_nasi_lemak"},
	"roti_jala": {"name": "Roti Jala", "style": "sarawak", "needs": 3, "price": 12, "cook": 3.0, "unlock": 150, "icon": "roti_jala"},
	"onde_onde": {"name": "Onde-onde", "style": "sarawak", "needs": 3, "price": 9, "cook": 2.5, "unlock": 110, "icon": "onde_onde"},
	"sago_gula_apong": {"name": "Sago Gula Apong", "style": "sarawak", "needs": 3, "price": 10, "cook": 2.5, "unlock": 120, "icon": "sago_gula_apong"},
	"umai": {"name": "Umai", "style": "sarawak", "needs": 6, "price": 20, "cook": 3.5, "unlock": 260, "icon": "umai"},
	"terung_dayak": {"name": "Terung Dayak Curry", "style": "sarawak", "needs": 6, "price": 16, "cook": 4.5, "unlock": 220, "icon": "terung_dayak"},
	"cangkuk_manis_egg": {"name": "Cangkuk Manis with Egg", "style": "sarawak", "needs": 6, "price": 14, "cook": 3.5, "unlock": 180, "icon": "cangkuk_manis_egg"},
	"pucuk_ubi": {"name": "Pucuk Ubi Masak Lemak", "style": "sarawak", "needs": 6, "price": 15, "cook": 4.5, "unlock": 200, "icon": "pucuk_ubi"},
	"kuih_seri_muka": {"name": "Kuih Seri Muka", "style": "sarawak", "needs": 6, "price": 11, "cook": 3.0, "unlock": 140, "icon": "kuih_seri_muka"},
	"manok_pansoh": {"name": "Manok Pansoh", "style": "sarawak", "needs": 9, "price": 28, "cook": 7.0, "unlock": 380, "icon": "manok_pansoh"},
	"bubur_pedas": {"name": "Bubur Pedas", "style": "sarawak", "needs": 9, "price": 16, "cook": 5.0, "unlock": 240, "icon": "bubur_pedas"},
	"ikan_masak_asam": {"name": "Ikan Masak Asam", "style": "sarawak", "needs": 9, "price": 24, "cook": 6.0, "unlock": 320, "icon": "ikan_masak_asam"},
	"rebung_sambal": {"name": "Rebung Sambal", "style": "sarawak", "needs": 9, "price": 15, "cook": 4.0, "unlock": 220, "icon": "rebung_sambal"},
	"tebaloi": {"name": "Tebaloi", "style": "sarawak", "needs": 9, "price": 8, "cook": 2.0, "unlock": 100, "icon": "tebaloi"},
	"sarawak_chicken_curry": {"name": "Sarawak Chicken Curry", "style": "sarawak", "needs": 12, "price": 24, "cook": 6.0, "unlock": 340, "icon": "sarawak_chicken_curry"},
	"ikan_masak_kuning": {"name": "Ikan Masak Kuning", "style": "sarawak", "needs": 12, "price": 24, "cook": 6.0, "unlock": 340, "icon": "ikan_masak_kuning"},
	"lemang": {"name": "Lemang", "style": "sarawak", "needs": 12, "price": 14, "cook": 5.5, "unlock": 260, "icon": "lemang"},
	"pulut_panggang": {"name": "Pulut Panggang", "style": "sarawak", "needs": 12, "price": 12, "cook": 4.0, "unlock": 200, "icon": "pulut_panggang"},
	"bak_chang": {"name": "Bak Chang", "style": "sarawak", "needs": 12, "price": 13, "cook": 4.5, "unlock": 220, "icon": "bak_chang"},
	"pansoh_roast_chicken": {"name": "Pansoh Roast Chicken", "style": "sarawak", "needs": 15, "price": 34, "cook": 8.5, "unlock": 520, "icon": "pansoh_roast_chicken"},
	"kek_lapis": {"name": "Kek Lapis Sarawak", "style": "sarawak", "needs": 15, "price": 16, "cook": 4.0, "unlock": 360, "icon": "kek_lapis"},
	"caramel_pudding": {"name": "Caramel Pudding", "style": "sarawak", "needs": 15, "price": 11, "cook": 3.0, "unlock": 180, "icon": "caramel_pudding"},
	"pandan_coconut_kuih": {"name": "Pandan Coconut Kuih", "style": "sarawak", "needs": 15, "price": 10, "cook": 2.5, "unlock": 150, "icon": "pandan_coconut_kuih"},
}

## The Seaside Cafe's own dishes (the second restaurant, by the beach): only on its menu.
## Pictures: assets/seaside/food (tools/make_seaside_food.py).
const SEASIDE_DISHES := {
	"fish_chips": {"name": "Fish & Chips", "price": 13, "cook": 4.0, "unlock": 0, "icon": "seaside/food/fish_chips"},
	"coconut_smoothie": {"name": "Coconut Smoothie", "price": 8, "cook": 2.0, "unlock": 70, "icon": "seaside/food/coconut_smoothie"},
	"clam_chowder": {"name": "Clam Chowder", "price": 13, "cook": 3.5, "unlock": 100, "icon": "seaside/food/clam_chowder"},
	"mango_sorbet": {"name": "Mango Sorbet", "price": 9, "cook": 2.5, "unlock": 110, "icon": "seaside/food/mango_sorbet"},
	"prawn_skewers": {"name": "Grilled Prawn Skewers", "price": 17, "cook": 4.0, "unlock": 160, "icon": "seaside/food/prawn_skewers"},
	"grilled_squid": {"name": "Grilled Squid", "price": 19, "cook": 4.5, "unlock": 220, "icon": "seaside/food/grilled_squid"},
	"lobster_roll": {"name": "Lobster Roll", "price": 24, "cook": 5.0, "unlock": 300, "icon": "seaside/food/lobster_roll"},
	"seafood_platter": {"name": "Seafood Platter", "price": 36, "cook": 7.5, "unlock": 520, "icon": "seaside/food/seafood_platter"},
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
	{"id": "selamat_datang", "name": "Selamat Datang", "desc": "Reach 12 Sarawak style points", "money": 300},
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
	{"id": "signature_dish", "name": "Signature Dish", "desc": "Master a recipe (cook it 150 times)", "money": 400},
	{"id": "top_station", "name": "Top of the Line", "desc": "Upgrade a cooking station to level 3", "money": 500},
	{"id": "full_brigade", "name": "Full Brigade", "desc": "Have 8 chefs in the kitchen", "money": 600},
	{"id": "kitchen_crew", "name": "Kitchen Crew", "desc": "Hire a Kitchen Porter, a Prep Cook and a Sous Chef", "money": 500},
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
