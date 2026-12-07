class_name Data
extends RefCounted
## All the static content of Pawprint Isle: items, critters, villagers, shop stock and dialogue.

## Item fields:
##   name, kind (fruit / bug / fish / shell / flower / material / decor / seed), price (what the market pays),
##   color (icon tint), quip (said when you catch or find it).
## Bugs:  move (fly / flower / tree / beach / pond), hours [start, end), weight (spawn chance).
## Fish:  where (sea / pond), hours, weight, size (shadow size 1-5).
## Decor: model (res path), size (largest side in metres), buy (shop price), light (glows at night).
const ITEMS := {
	# ---- Fruit -------------------------------------------------------------------------------
	"apple": {"name": "Apple", "kind": "fruit", "price": 50, "color": Color(0.9, 0.22, 0.25), "quip": "Crunchy and sweet!"},
	"orange": {"name": "Orange", "kind": "fruit", "price": 50, "color": Color(1.0, 0.6, 0.15), "quip": "Smells like sunshine."},
	"pear": {"name": "Pear", "kind": "fruit", "price": 50, "color": Color(0.8, 0.85, 0.3), "quip": "Juicy and a little lumpy."},
	"peach": {"name": "Peach", "kind": "fruit", "price": 60, "color": Color(1.0, 0.72, 0.62), "quip": "So soft and fuzzy!"},
	"coconut": {"name": "Coconut", "kind": "fruit", "price": 80, "color": Color(0.5, 0.33, 0.2), "quip": "Bonk! Right off the palm."},

	# ---- Bugs --------------------------------------------------------------------------------
	"white_butterfly": {"name": "White Butterfly", "kind": "bug", "price": 60, "color": Color(0.97, 0.97, 0.92),
		"quip": "Flutter flutter... gotcha!", "move": "fly", "hours": [5, 19], "weight": 10},
	"swallowtail": {"name": "Swallowtail", "kind": "bug", "price": 220, "color": Color(1.0, 0.85, 0.25),
		"quip": "Those wings are like stained glass!", "move": "fly", "hours": [6, 17], "weight": 5},
	"blue_morpho": {"name": "Blue Morpho", "kind": "bug", "price": 900, "color": Color(0.25, 0.55, 1.0),
		"quip": "It shimmers like a little piece of sky!", "move": "fly", "hours": [8, 16], "weight": 1},
	"ladybug": {"name": "Ladybug", "kind": "bug", "price": 120, "color": Color(0.9, 0.15, 0.15),
		"quip": "Spotted, and very lucky!", "move": "flower", "hours": [7, 17], "weight": 6},
	"honeybee": {"name": "Honeybee", "kind": "bug", "price": 150, "color": Color(1.0, 0.8, 0.1),
		"quip": "Bzz! Please don't sting!", "move": "flower", "hours": [8, 17], "weight": 5},
	"dragonfly": {"name": "Dragonfly", "kind": "bug", "price": 180, "color": Color(0.3, 0.8, 0.6),
		"quip": "Zip! It hovered right into my net.", "move": "pond", "hours": [8, 18], "weight": 4},
	"firefly": {"name": "Firefly", "kind": "bug", "price": 300, "color": Color(0.85, 1.0, 0.35),
		"quip": "It glows like a tiny lantern!", "move": "pond", "hours": [19, 4], "weight": 7},
	"moth": {"name": "Moth", "kind": "bug", "price": 90, "color": Color(0.75, 0.68, 0.55),
		"quip": "It was drawn to the lights!", "move": "fly", "hours": [19, 5], "weight": 8},
	"cicada": {"name": "Cicada", "kind": "bug", "price": 250, "color": Color(0.45, 0.55, 0.35),
		"quip": "Meeeeeen! So loud!", "move": "tree", "hours": [8, 17], "weight": 4},
	"stag_beetle": {"name": "Stag Beetle", "kind": "bug", "price": 1200, "color": Color(0.35, 0.22, 0.15),
		"quip": "Look at those mighty jaws!", "move": "tree", "hours": [17, 8], "weight": 2},
	"hermit_crab": {"name": "Hermit Crab", "kind": "bug", "price": 500, "color": Color(1.0, 0.5, 0.4),
		"quip": "Excuse me, is this your shell?", "move": "beach", "hours": [17, 9], "weight": 4},

	# ---- Fish --------------------------------------------------------------------------------
	"sardine": {"name": "Sardine", "kind": "fish", "price": 60, "color": Color(0.6, 0.72, 0.85),
		"quip": "Tiny, shiny and very wiggly!", "where": "sea", "hours": [0, 24], "weight": 10, "size": 1},
	"horse_mackerel": {"name": "Horse Mackerel", "kind": "fish", "price": 150, "color": Color(0.5, 0.65, 0.7),
		"quip": "It's got stripes like a racing horse!", "where": "sea", "hours": [0, 24], "weight": 8, "size": 2},
	"sea_bream": {"name": "Sea Bream", "kind": "fish", "price": 400, "color": Color(1.0, 0.55, 0.55),
		"quip": "A pink and proper catch!", "where": "sea", "hours": [6, 20], "weight": 4, "size": 3},
	"pufferfish": {"name": "Pufferfish", "kind": "fish", "price": 300, "color": Color(0.95, 0.85, 0.5),
		"quip": "It puffed up! So round!", "where": "sea", "hours": [20, 6], "weight": 4, "size": 3},
	"squid": {"name": "Squid", "kind": "fish", "price": 500, "color": Color(1.0, 0.9, 0.95),
		"quip": "Ten wiggly legs of trouble!", "where": "sea", "hours": [0, 24], "weight": 3, "size": 3},
	"tuna": {"name": "Tuna", "kind": "fish", "price": 3000, "color": Color(0.25, 0.35, 0.6),
		"quip": "WHOA! It's as big as me!", "where": "sea", "hours": [16, 9], "weight": 1, "size": 5},
	"tadpole": {"name": "Tadpole", "kind": "fish", "price": 100, "color": Color(0.25, 0.25, 0.3),
		"quip": "A frog in training!", "where": "pond", "hours": [0, 24], "weight": 6, "size": 1},
	"crucian_carp": {"name": "Crucian Carp", "kind": "fish", "price": 160, "color": Color(0.6, 0.55, 0.4),
		"quip": "A pond classic!", "where": "pond", "hours": [0, 24], "weight": 8, "size": 2},
	"goldfish": {"name": "Goldfish", "kind": "fish", "price": 1300, "color": Color(1.0, 0.45, 0.1),
		"quip": "A golden treasure with fins!", "where": "pond", "hours": [0, 24], "weight": 1, "size": 1},
	"catfish": {"name": "Catfish", "kind": "fish", "price": 800, "color": Color(0.4, 0.35, 0.3),
		"quip": "It has whiskers! Hello, kitty?", "where": "pond", "hours": [16, 9], "weight": 3, "size": 4},
	"koi": {"name": "Koi", "kind": "fish", "price": 4000, "color": Color(1.0, 0.95, 0.9),
		"quip": "Elegant! The queen of the pond!", "where": "pond", "hours": [16, 9], "weight": 1, "size": 4},

	# ---- Beach finds ---------------------------------------------------------------------------
	"scallop": {"name": "Scallop Shell", "kind": "shell", "price": 120, "color": Color(1.0, 0.8, 0.7), "quip": "A pretty fan of a shell."},
	"cowrie": {"name": "Cowrie", "kind": "shell", "price": 60, "color": Color(0.95, 0.9, 0.8), "quip": "Smooth like a pebble."},
	"conch": {"name": "Conch", "kind": "shell", "price": 400, "color": Color(1.0, 0.7, 0.6), "quip": "I can hear the sea!"},
	"sand_dollar": {"name": "Sand Dollar", "kind": "shell", "price": 120, "color": Color(0.95, 0.9, 0.75), "quip": "Can I spend this? ...No."},
	"coral": {"name": "Coral", "kind": "shell", "price": 500, "color": Color(1.0, 0.45, 0.5), "quip": "A rare beach treasure!"},

	# ---- Flowers -------------------------------------------------------------------------------
	"tulip": {"name": "Red Tulip", "kind": "flower", "price": 20, "color": Color(0.95, 0.25, 0.3), "quip": "Classic and cheerful."},
	"cosmos": {"name": "Pink Cosmos", "kind": "flower", "price": 20, "color": Color(1.0, 0.55, 0.75), "quip": "Light as a feather."},
	"daisy": {"name": "Daisy", "kind": "flower", "price": 20, "color": Color(1.0, 1.0, 0.95), "quip": "Loves me, loves me not..."},
	"bluebell": {"name": "Bluebell", "kind": "flower", "price": 30, "color": Color(0.45, 0.55, 1.0), "quip": "Ding-a-ling!"},

	# ---- Materials -----------------------------------------------------------------------------
	"branch": {"name": "Tree Branch", "kind": "material", "price": 5, "color": Color(0.55, 0.38, 0.22), "quip": "A nice sturdy stick."},
	"pebble": {"name": "Pebble", "kind": "material", "price": 10, "color": Color(0.62, 0.62, 0.66), "quip": "Just a little rock."},
	"clay": {"name": "Clay", "kind": "material", "price": 60, "color": Color(0.8, 0.5, 0.35), "quip": "Squishy!"},
	"amethyst": {"name": "Amethyst", "kind": "material", "price": 700, "color": Color(0.7, 0.4, 1.0), "quip": "Sparkly! A gem in a rock!"},

	# ---- Seeds (sold at the market) -------------------------------------------------------------
	"seeds_tulip": {"name": "Tulip Seeds", "kind": "seed", "price": 20, "buy": 80, "color": Color(0.95, 0.25, 0.3), "grows": "tulip", "quip": ""},
	"seeds_cosmos": {"name": "Cosmos Seeds", "kind": "seed", "price": 20, "buy": 80, "color": Color(1.0, 0.55, 0.75), "grows": "cosmos", "quip": ""},
	"seeds_bluebell": {"name": "Bluebell Seeds", "kind": "seed", "price": 30, "buy": 120, "color": Color(0.45, 0.55, 1.0), "grows": "bluebell", "quip": ""},
	"peach_sapling": {"name": "Peach Sapling", "kind": "seed", "price": 100, "buy": 500, "color": Color(1.0, 0.72, 0.62), "grows": "peach", "quip": ""},

	# ---- Decor (KayKit models, CC0) ------------------------------------------------------------
	"bench": {"name": "Park Bench", "kind": "decor", "price": 300, "buy": 1200, "color": Color(0.6, 0.45, 0.3),
		"model": "res://assets/kaykit/city/bench.gltf", "size": 1.6, "quip": "A spot to watch the waves."},
	"streetlight": {"name": "Street Lamp", "kind": "decor", "price": 500, "buy": 2000, "color": Color(0.35, 0.4, 0.45),
		"model": "res://assets/kaykit/city/streetlight.gltf", "size": 3.0, "light": true, "quip": "Lights the way home."},
	"hedge": {"name": "Round Hedge", "kind": "decor", "price": 80, "buy": 300, "color": Color(0.35, 0.65, 0.3),
		"model": "res://assets/kaykit/city/bush.gltf", "size": 1.1, "quip": "Neatly trimmed."},
	"hydrant": {"name": "Fire Hydrant", "kind": "decor", "price": 120, "buy": 500, "color": Color(0.9, 0.25, 0.2),
		"model": "res://assets/kaykit/city/firehydrant.gltf", "size": 0.8, "quip": "Safety first!"},
	"crate": {"name": "Wooden Crate", "kind": "decor", "price": 50, "buy": 200, "color": Color(0.7, 0.5, 0.3),
		"model": "res://assets/kaykit/city/box_A.gltf", "size": 0.8, "quip": "Good for sitting on."},
	"armchair": {"name": "Comfy Armchair", "kind": "decor", "price": 400, "buy": 1500, "color": Color(0.5, 0.65, 0.85),
		"model": "res://assets/kaykit/furniture/armchair_pillows.gltf", "size": 1.1, "quip": "Sink right in."},
	"couch": {"name": "Pillow Couch", "kind": "decor", "price": 600, "buy": 2400, "color": Color(0.5, 0.65, 0.85),
		"model": "res://assets/kaykit/furniture/couch_pillows.gltf", "size": 1.9, "quip": "Room for friends!"},
	"table": {"name": "Little Table", "kind": "decor", "price": 200, "buy": 800, "color": Color(0.75, 0.55, 0.35),
		"model": "res://assets/kaykit/furniture/table_small.gltf", "size": 0.8, "quip": "Perfect for tea."},
	"chair": {"name": "Wooden Chair", "kind": "decor", "price": 180, "buy": 700, "color": Color(0.7, 0.5, 0.3),
		"model": "res://assets/kaykit/furniture/chair_A_wood.gltf", "size": 0.9, "quip": "Simple and sturdy."},
	"rug": {"name": "Oval Rug", "kind": "decor", "price": 220, "buy": 900, "color": Color(0.9, 0.55, 0.5),
		"model": "res://assets/kaykit/furniture/rug_oval_A.gltf", "size": 2.0, "flat": true, "quip": "Picnic time!"},
	"floor_lamp": {"name": "Floor Lamp", "kind": "decor", "price": 280, "buy": 1100, "color": Color(1.0, 0.9, 0.6),
		"model": "res://assets/kaykit/furniture/lamp_standing.gltf", "size": 1.7, "light": true, "quip": "Cozy glow."},
	"cactus": {"name": "Potted Cactus", "kind": "decor", "price": 150, "buy": 600, "color": Color(0.4, 0.7, 0.4),
		"model": "res://assets/kaykit/furniture/cactus_medium_A.gltf", "size": 0.8, "quip": "Don't hug it."},
	"photo_stand": {"name": "Photo Stand", "kind": "decor", "price": 120, "buy": 500, "color": Color(0.85, 0.75, 0.6),
		"model": "res://assets/kaykit/furniture/pictureframe_standing_A.gltf", "size": 0.6, "quip": "Say cheese!"},
	"bookshelf": {"name": "Little Bookshelf", "kind": "decor", "price": 320, "buy": 1300, "color": Color(0.65, 0.45, 0.3),
		"model": "res://assets/kaykit/furniture/shelf_B_small_decorated.gltf", "size": 1.0, "quip": "Full of stories."},
	"bed": {"name": "Cozy Bed", "kind": "decor", "price": 500, "buy": 2000, "color": Color(0.55, 0.7, 0.95),
		"model": "res://assets/kaykit/furniture/bed_single_A.gltf", "size": 2.0, "quip": "Sweet dreams!"},
	"big_bed": {"name": "Double Bed", "kind": "decor", "price": 900, "buy": 3600, "color": Color(0.95, 0.6, 0.65),
		"model": "res://assets/kaykit/furniture/bed_double_B.gltf", "size": 2.1, "quip": "Room to sprawl."},
	"dresser": {"name": "Dresser", "kind": "decor", "price": 400, "buy": 1600, "color": Color(0.7, 0.5, 0.35),
		"model": "res://assets/kaykit/furniture/cabinet_medium_decorated.gltf", "size": 1.2, "quip": "Socks go in the top drawer."},
	"nightstand": {"name": "Nightstand", "kind": "decor", "price": 200, "buy": 800, "color": Color(0.72, 0.52, 0.36),
		"model": "res://assets/kaykit/furniture/cabinet_small_decorated.gltf", "size": 0.7, "quip": "For bedtime stories."},
	"table_lamp": {"name": "Table Lamp", "kind": "decor", "price": 150, "buy": 600, "color": Color(1.0, 0.88, 0.55),
		"model": "res://assets/kaykit/furniture/lamp_table.gltf", "size": 0.6, "light": true, "quip": "A warm little glow."},
	"tall_shelf": {"name": "Tall Shelf", "kind": "decor", "price": 350, "buy": 1400, "color": Color(0.65, 0.45, 0.3),
		"model": "res://assets/kaykit/furniture/shelf_A_big.gltf", "size": 1.8, "quip": "Room for all your treasures."},
	"dining_table": {"name": "Dining Table", "kind": "decor", "price": 400, "buy": 1500, "color": Color(0.75, 0.55, 0.35),
		"model": "res://assets/kaykit/furniture/table_medium.gltf", "size": 1.6, "quip": "Dinner for four!"},
	"stool": {"name": "Wooden Stool", "kind": "decor", "price": 100, "buy": 400, "color": Color(0.72, 0.52, 0.34),
		"model": "res://assets/kaykit/furniture/chair_stool_wood.gltf", "size": 0.6, "quip": "Short but sweet."},
	"cushion": {"name": "Floor Cushion", "kind": "decor", "price": 80, "buy": 350, "color": Color(1.0, 0.7, 0.75),
		"model": "res://assets/kaykit/furniture/pillow_A.gltf", "size": 0.7, "flat": true, "quip": "Plop!"},
	"stripe_rug": {"name": "Striped Rug", "kind": "decor", "price": 250, "buy": 1000, "color": Color(0.55, 0.7, 0.9),
		"model": "res://assets/kaykit/furniture/rug_rectangle_stripes_A.gltf", "size": 2.6, "flat": true, "quip": "Stripes make it snappy."},
	"books": {"name": "Stack of Books", "kind": "decor", "price": 80, "buy": 300, "color": Color(0.85, 0.4, 0.4),
		"model": "res://assets/kaykit/furniture/book_set.gltf", "size": 0.5, "quip": "Your reading list."},
	"big_frame": {"name": "Big Painting", "kind": "decor", "price": 300, "buy": 1200, "color": Color(0.95, 0.8, 0.5),
		"model": "res://assets/kaykit/furniture/pictureframe_large_A.gltf", "size": 1.2, "quip": "A real masterpiece."},
}

## The market's stock, in display order.
const SHOP_STOCK := ["seeds_tulip", "seeds_cosmos", "seeds_bluebell", "peach_sapling", "cushion", "books", "stool",
	"hedge", "crate", "table", "table_lamp", "chair", "photo_stand", "cactus", "nightstand", "rug", "stripe_rug",
	"floor_lamp", "big_frame", "bench", "bookshelf", "tall_shelf", "dining_table", "armchair", "dresser", "bed",
	"streetlight", "couch", "big_bed", "hydrant"]

## House interior: wallpaper and flooring you can switch with the Paint Kit.
## stripe / plank / checker add a pattern on top of the base colour.
const WALLPAPERS := [
	{"name": "Cream", "base": Color(1.0, 0.95, 0.85), "stripe": Color(1.0, 0.9, 0.78)},
	{"name": "Mint Stripes", "base": Color(0.78, 0.95, 0.86), "stripe": Color(0.68, 0.9, 0.8)},
	{"name": "Strawberry Milk", "base": Color(1.0, 0.84, 0.88), "stripe": Color(1.0, 0.92, 0.94)},
	{"name": "Sky Blue", "base": Color(0.75, 0.88, 1.0), "stripe": Color(0.82, 0.92, 1.0)},
	{"name": "Lavender", "base": Color(0.86, 0.8, 1.0), "stripe": Color(0.8, 0.74, 0.96)},
	{"name": "Butter", "base": Color(1.0, 0.94, 0.66), "stripe": Color(1.0, 0.98, 0.8)},
	{"name": "Log Cabin", "base": Color(0.72, 0.5, 0.33), "stripe": Color(0.64, 0.43, 0.28)},
]
const FLOORINGS := [
	{"name": "Honey Wood", "base": Color(0.86, 0.66, 0.44), "pattern": "plank"},
	{"name": "Dark Wood", "base": Color(0.55, 0.38, 0.27), "pattern": "plank"},
	{"name": "Mint Tiles", "base": Color(0.75, 0.93, 0.85), "pattern": "checker"},
	{"name": "Cherry Tiles", "base": Color(1.0, 0.8, 0.82), "pattern": "checker"},
	{"name": "Cloud Carpet", "base": Color(0.92, 0.92, 0.97), "pattern": "plain"},
	{"name": "Meadow", "base": Color(0.55, 0.8, 0.45), "pattern": "plain"},
]
## Furniture already in your house the first time you walk in (offsets from the room centre).
const STARTER_HOME := [
	{"id": "bed", "x": -3.3, "z": -2.6, "r": 0.0},
	{"id": "nightstand", "x": -1.8, "z": -3.3, "r": 0.0},
	{"id": "rug", "x": 0.6, "z": 0.4, "r": 0.0},
	{"id": "crate", "x": 3.8, "z": -3.2, "r": 0.0},
]

const NATIVE_FRUIT := ["apple", "orange", "pear"]
const WILD_FLOWERS := ["tulip", "cosmos", "daisy", "bluebell"]
const SHELLS := ["scallop", "cowrie", "conch", "sand_dollar", "coral"]
const SHELL_WEIGHTS := [6, 7, 2, 5, 1]

## Villagers. home is the house position on the island; the door faces the plaza.
const VILLAGERS := [
	{"id": "mochi", "name": "Mochi", "species": "cat", "fur": Color(1.0, 0.94, 0.84), "accent": Color(1.0, 0.7, 0.45),
		"shirt": Color(0.55, 0.78, 1.0), "personality": "peppy", "catchphrase": "purr-fect", "likes": "flower",
		"home": Vector2(-18, -6), "wall": Color(1.0, 0.85, 0.88), "roof": Color(0.95, 0.5, 0.6)},
	{"id": "biscuit", "name": "Biscuit", "species": "dog", "fur": Color(0.95, 0.68, 0.38), "accent": Color(1.0, 0.97, 0.92),
		"shirt": Color(0.95, 0.4, 0.35), "personality": "lazy", "catchphrase": "arf arf", "likes": "fruit",
		"home": Vector2(20, 6), "wall": Color(1.0, 0.95, 0.8), "roof": Color(0.95, 0.6, 0.3)},
	{"id": "pip", "name": "Pip", "species": "bunny", "fur": Color(1.0, 0.98, 0.98), "accent": Color(1.0, 0.75, 0.82),
		"shirt": Color(0.75, 0.6, 0.95), "personality": "sweet", "catchphrase": "hoppity", "likes": "shell",
		"home": Vector2(-4, -22), "wall": Color(0.92, 0.88, 1.0), "roof": Color(0.6, 0.5, 0.9)},
	{"id": "bramble", "name": "Bramble", "species": "bear", "fur": Color(0.62, 0.43, 0.3), "accent": Color(0.85, 0.7, 0.55),
		"shirt": Color(0.35, 0.6, 0.4), "personality": "grumpy", "catchphrase": "hmph", "likes": "fish",
		"home": Vector2(-22, 12), "wall": Color(0.9, 0.82, 0.7), "roof": Color(0.45, 0.6, 0.4)},
	{"id": "lily", "name": "Lily", "species": "frog", "fur": Color(0.55, 0.85, 0.45), "accent": Color(0.95, 1.0, 0.8),
		"shirt": Color(1.0, 0.85, 0.35), "personality": "sporty", "catchphrase": "ribbit", "likes": "bug",
		"home": Vector2(8, 22), "wall": Color(0.85, 1.0, 0.9), "roof": Color(0.3, 0.7, 0.65)},
]

const SHOPKEEPER := {"id": "hazel", "name": "Hazel", "species": "hedgehog", "fur": Color(0.95, 0.85, 0.7),
	"accent": Color(0.55, 0.4, 0.3), "shirt": Color(0.4, 0.65, 0.55)}

const PLAYER_HOME := Vector2(-6, 14)
const PLAZA := Vector2(0, 0)
const POND := Vector2(16, -14)
const POND_RADIUS := 5.5

## Lines by personality. {name} is the player's name, {cp} the villager's catchphrase.
const LINES := {
	"peppy": [
		"Hiii {name}! Isn't today just the BEST day ever, {cp}?",
		"I practiced my twirl this morning! Wanna see? ...Okay, maybe later, {cp}!",
		"The flowers by the pond are blooming! I could just squeal, {cp}!",
		"If you find a pretty flower, you should totally plant it by your house!",
		"I wonder what it's like to be a butterfly... floaty and fabulous, {cp}!",
	],
	"lazy": [
		"Oh, hey {name}... I was just resting my eyes, {cp}.",
		"Do you ever think about snacks? Like... all the snacks? {cp}.",
		"Shake a tree and fruit falls out. Best. Island. Ever, {cp}.",
		"I tried fishing once. I fell asleep and the fish took my bait. Fair trade, {cp}.",
		"Naps are like little vacations, {name}. You should take one, {cp}.",
	],
	"sweet": [
		"Oh! Hello, {name}! I hope you're having a lovely day, {cp}.",
		"I like walking on the beach at sunset. The shells sparkle, {cp}!",
		"Hazel's market got new things today. Have you peeked, {cp}?",
		"If you're ever sad, come visit me. I'll make tea, {cp}.",
		"I keep my favourite shells in a little jar by the window, {cp}.",
	],
	"grumpy": [
		"Oh. It's you, {name}. ...Fine. Hello, {cp}.",
		"Kids these days run everywhere. You'll scare off all the bugs, {cp}.",
		"Fish don't bite if you yank the line too early. Patience, {cp}.",
		"The pond's best at night. Don't tell anyone I told you, {cp}.",
		"I'm not smiling. My face just looks like that, {cp}.",
	],
	"sporty": [
		"Hey {name}! Ready for a jog around the island? Hup hup, {cp}!",
		"Catching bugs is great cardio! Sneak, sneak, POUNCE, {cp}!",
		"I did fifty hops before breakfast! Feel the burn, {cp}!",
		"Fireflies come out over the pond at night. Go get 'em, champ, {cp}!",
		"Hydration is important! That's why I live near water, {cp}!",
	],
}

const GREETINGS := {
	"morning": "Good morning, {name}! The early bird catches the bugs, {cp}!",
	"day": "Hey, {name}! What are you up to today, {cp}?",
	"evening": "Evening, {name}! The sky's all orange and pink, {cp}.",
	"night": "Yawn... it's late, {name}. Shouldn't you be in bed, {cp}?",
}

const GIFT_LOVE := [
	"Wh-what?! For me? I LOVE this, {cp}!",
	"Oh my gosh, a {item}! This is exactly my style, {cp}!",
]
const GIFT_LIKE := [
	"A {item}? Thank you, {name}! That's so thoughtful, {cp}.",
	"Aww, you got me a {item}! I'll treasure it, {cp}.",
]
const GIFT_AGAIN := "You already gave me something today, {name}! Save it for tomorrow, {cp}."

## Villagers hand you a present when your friendship passes these points.
const FRIEND_REWARDS := [
	{"at": 15, "items": ["crate", "photo_stand", "cactus"]},
	{"at": 40, "items": ["table", "chair", "hedge"]},
	{"at": 70, "items": ["armchair", "floor_lamp", "bench"]},
]


static func item(id: String) -> Dictionary:
	return ITEMS.get(id, {"name": id, "kind": "material", "price": 1, "color": Color(0.8, 0.8, 0.8), "quip": ""})


static func item_name(id: String) -> String:
	return str(item(id).get("name", id))


## True when [code]hour[/code] (0-24, fractional) falls in the [start, end) window, which may wrap midnight.
static func in_hours(hours: Array, hour: float) -> bool:
	var a := float(hours[0])
	var b := float(hours[1])
	if a <= b:
		return hour >= a and hour < b
	return hour >= a or hour < b


static func ids_of_kind(kind: String) -> Array:
	var out := []
	for id in ITEMS.keys():
		if ITEMS[id]["kind"] == kind:
			out.append(id)
	return out


## Pick a weighted random critter id of [code]kind[/code] matching [code]filter_key[/code] == [code]filter_val[/code].
static func roll_critter(kind: String, filter_key: String, filter_val: String, hour: float, rng: RandomNumberGenerator) -> String:
	var pool := []
	var total := 0.0
	for id in ITEMS.keys():
		var it: Dictionary = ITEMS[id]
		if it["kind"] != kind:
			continue
		if filter_key != "" and str(it.get(filter_key, "")) != filter_val:
			continue
		if not in_hours(it.get("hours", [0, 24]), hour):
			continue
		pool.append(id)
		total += float(it.get("weight", 1))
	if pool.is_empty():
		return ""
	var r := rng.randf() * total
	for id in pool:
		r -= float(ITEMS[id].get("weight", 1))
		if r <= 0.0:
			return id
	return pool[pool.size() - 1]
