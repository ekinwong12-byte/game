class_name Kitchen
extends RefCounted
## Kitchen rules shared by main.gd and the chefs:
## - every dish belongs to a cooking group (noodles & soups, curries & stews, grill & roast,
##   raw & salads, baking & desserts, cold drinks & desserts)
## - the group decides what the chef cooks it in (pot, frying pan, cutting board, baking tray,
##   bowl) and whether it steams
## - chefs who specialise in a group (from their character: sushi master, pizza maker, pastry
##   chef, grill master ...) cook it 30% faster; head chefs are a little faster at everything
## - the pantry: every dish uses one portion of ingredients

const KINDS := {
	"noodle": "Noodles & soups", "stew": "Curries & stews", "grill": "Grill & roast",
	"raw": "Raw & salads", "bake": "Baking & desserts", "cold": "Cold drinks & desserts",
}

const DISH_KIND := {
	"burger": "grill", "mash": "stew", "stew": "stew", "veggie": "grill", "dinner": "grill", "ham": "grill",
	"croissant": "bake", "crepe": "bake", "pasta": "noodle", "pizza": "bake", "ramen": "noodle",
	"sushi": "raw", "tea": "bake",
	"sarawak_laksa": "noodle", "kolo_mee": "noodle", "kampua_mee": "noodle", "kuih_cincin": "bake",
	"ais_kacang": "cold", "midin_belacan": "grill", "blue_nasi_lemak": "stew", "roti_jala": "bake",
	"onde_onde": "bake", "sago_gula_apong": "cold", "umai": "raw", "terung_dayak": "stew",
	"cangkuk_manis_egg": "grill", "pucuk_ubi": "stew", "kuih_seri_muka": "bake", "manok_pansoh": "grill",
	"bubur_pedas": "stew", "ikan_masak_asam": "stew", "rebung_sambal": "raw", "tebaloi": "bake",
	"sarawak_chicken_curry": "stew", "ikan_masak_kuning": "stew", "lemang": "grill", "pulut_panggang": "grill",
	"bak_chang": "stew", "pansoh_roast_chicken": "grill", "kek_lapis": "bake", "caramel_pudding": "cold",
	"pandan_coconut_kuih": "bake",
	"fish_chips": "grill", "coconut_smoothie": "cold", "clam_chowder": "noodle", "mango_sorbet": "cold",
	"prawn_skewers": "grill", "grilled_squid": "grill", "lobster_roll": "raw", "seafood_platter": "raw",
}

## kind -> [model on the stove, steams]
const TOOLS := {
	"noodle": ["pot_A_stew", true], "stew": ["pot_B_stew", true], "grill": ["pan_A", true],
	"raw": ["cuttingboard", false], "bake": ["pan_B", true], "cold": ["bowl", false],
}

## chef id (part of it) -> the group they specialise in
const SPECIALTY := {
	"sushi_master": "raw", "garde_manger": "raw", "ramen_chef": "noodle", "dimsum_chef": "noodle",
	"pizza_maker": "bake", "pastry_chef": "bake", "artisan_baker": "bake", "chocolatier": "bake",
	"dessert_stylist": "bake", "grill_master": "grill", "bbq_pitmaster": "grill", "roast_chef": "grill",
	"butcher_prep": "grill", "line_cook_skillet": "grill", "saucier": "stew", "sous_chef_whisk": "stew",
	"barista_roaster": "cold",
}

const SPECIALIST_SPEED := 0.7     # specialists cook their group in 70% of the time
const HEAD_CHEF_SPEED := 0.9      # head chefs: 10% faster at everything

## pantry: four ingredient groups, each with its own shelf space and a market price that changes
## every day; every dish uses one portion of its group
const GROUPS := {"noodles": "Noodles & rice", "meat": "Meat & fish", "fresh": "Fresh produce", "sweets": "Baking & sweets"}
const KIND_GROUP := {"noodle": "noodles", "stew": "meat", "grill": "meat", "raw": "fresh", "bake": "sweets", "cold": "sweets"}
const GROUP_SHARE := {"noodles": 0.3, "meat": 0.4, "fresh": 0.25, "sweets": 0.3}   # of the pantry size
const GROUP_CRATE := {"noodles": "crate_potatoes", "meat": "crate_steak", "fresh": "crate_lettuce", "sweets": "crate_cheese"}
const PORTION_COST := 3           # average groceries price per portion, delivered at closing time
const RUSH_MULT := 1.5            # restocking during the day costs 50% more
const BASE_PANTRY := 120
const PANTRY_PER_EXPANSION := 60

## station upgrades (Upgrades > Kitchen): each makes one group of dishes 20% faster
const STATIONS := {"wok": "noodle", "steamer": "stew", "charcoal_grill": "grill", "cold_prep": "raw", "stone_oven": "bake"}


static func group_of(dish: String) -> String:
	return KIND_GROUP[kind(dish)]


## Stars for a finished dish (1-3): normal food is 2 stars; specialists (their kind of dish) and
## level 5+ chefs cook 3-star food; a messy kitchen costs a star.
static func quality(chef_level: int, specialist: bool, dirt: float) -> int:
	var q := 2
	if chef_level >= 5 or specialist:
		q += 1
	if dirt > 0.6:
		q -= 1
	return clampi(q, 1, 3)


static func kind(dish: String) -> String:
	return DISH_KIND.get(dish, "grill")


static func tool_for(dish: String) -> Array:
	return TOOLS[kind(dish)]


static func specialty(entry: Dictionary) -> String:
	var id := str(entry.get("id", ""))
	for k in SPECIALTY:
		if k in id:
			return SPECIALTY[k]
	return ""


static func speed_for(entry: Dictionary, dish: String) -> float:
	var s := specialty(entry)
	if s != "" and s == kind(dish):
		return SPECIALIST_SPEED
	if str(entry.get("subcategory", "")) == "head_chef":
		return HEAD_CHEF_SPEED
	return 1.0


static var _icons := {}


## The small picture of a dish (menu art), for the order tickets above the pass.
static func dish_icon(game, dish: String) -> Texture2D:
	if _icons.has(dish):
		return _icons[dish]
	var tex: Texture2D = null
	var info: Dictionary = game.DISHES.get(dish, {})
	if info.has("icon"):
		tex = Art.dish_texture(info.icon)
	else:
		var p := "res://assets/ui/dishes/%s.png" % dish
		tex = load(p) if ResourceLoader.exists(p) else null
	_icons[dish] = tex
	return tex
