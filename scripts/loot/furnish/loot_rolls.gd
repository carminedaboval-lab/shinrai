extends RefCounted
## What is left in each kind of container in the Map 1 loot slice (part A, 2026-12-16).
##
## Rolled once, when a house is planned, from LootApi.dice_for(the container's key): the same
## house always holds the same things, in a test and in the game, and nothing here draws from a
## shared random stream. The figures are the planner's table (PLAN.md section 3) turned into
## chances per container; all of them are labelled defaults and can be tuned here alone.
##
## The owner's rules this keeps:
##   - food and water only where they belong: fridges, kitchen cupboards and drawers, shop
##     stock, and the household emergency kit (a box kept at home, never a travel bag);
##   - medicine where a household keeps it (the mirror cabinet, a first-aid box in a drawer);
##   - tools where tools live (store-room shelves, a toolbox);
##   - shops were stripped first, so their shelves are nearly empty and what is left is in
##     the back: stock cartons, a locked staff locker, under the counter.

const LootApi := preload("res://scripts/loot/loot_api.gd")

## Each line: [item id, chance this container has it, least count, most count].
## Ammunition counts are boxes (a box of 9 mm holds 15 rounds, of 5.56 mm 20, of 7.62 mm 10).
const TABLES := {
	# ---- a home ----
	"fridge": [["bottled_water_closed", 0.28, 1, 2], ["bottled_tea", 0.18, 1, 2], ["canned_coffee", 0.15, 1, 3], ["sports_bottle_closed", 0.08, 1, 1]],
	"wall_cupboard": [["cup_noodles", 0.24, 1, 3], ["retort_curry", 0.18, 1, 2], ["pack_rice", 0.15, 1, 2], ["canned_mackerel", 0.14, 1, 2], ["canned_peaches", 0.08, 1, 1], ["rice_crackers", 0.10, 1, 1]],
	"under_sink": [["bottled_water_closed", 0.15, 1, 2], ["canned_mackerel", 0.08, 1, 2]],
	"kitchen_drawers": [["can_opener", 0.25, 1, 1], ["scissors", 0.20, 1, 1], ["utility_knife", 0.10, 1, 1], ["torch", 0.06, 1, 1], ["bandage", 0.10, 1, 1], ["adhesive_plasters", 0.10, 1, 1]],
	"mirror_cabinet": [["bandage", 0.38, 1, 2], ["adhesive_plasters", 0.25, 1, 1], ["painkillers", 0.22, 1, 1], ["antiseptic", 0.15, 1, 1]],
	"vanity": [["adhesive_plasters", 0.05, 1, 1]],
	"medicine_cabinet": [["bandage", 0.38, 1, 2], ["adhesive_plasters", 0.25, 1, 1], ["painkillers", 0.22, 1, 1], ["antiseptic", 0.15, 1, 1]],
	"toilet_cabinet": [["adhesive_plasters", 0.12, 1, 1], ["painkillers", 0.10, 1, 1]],
	"shoe_cupboard": [["torch", 0.15, 1, 1]],
	"oshiire": [],
	"wardrobe": [],
	"drawers": [["painkillers", 0.08, 1, 1], ["adhesive_plasters", 0.08, 1, 1], ["torch", 0.05, 1, 1]],
	"tansu": [["painkillers", 0.06, 1, 1], ["scissors", 0.06, 1, 1]],
	"desk": [["scissors", 0.10, 1, 1], ["torch", 0.04, 1, 1]],
	"tv_cabinet": [["torch", 0.08, 1, 1], ["painkillers", 0.04, 1, 1]],
	"shelves": [["torch", 0.12, 1, 1], ["hammer", 0.08, 1, 1]],
	"toolbox": [["screwdriver", 0.40, 1, 1], ["pliers", 0.30, 1, 1], ["wrench", 0.25, 1, 1], ["hammer", 0.25, 1, 1], ["utility_knife", 0.15, 1, 1], ["bolt_cutters", 0.04, 1, 1]],
	# ---- a shop that was stripped ----
	"shop_shelves": [["canned_peaches", 0.06, 1, 1], ["rice_crackers", 0.05, 1, 1]],
	"shop_counter": [["rice_crackers", 0.25, 1, 1], ["bottled_water_closed", 0.20, 1, 1], ["canned_coffee", 0.15, 1, 2], ["bandage", 0.08, 1, 1]],
	"cartons": [["cup_noodles", 0.45, 2, 4], ["bottled_water_closed", 0.35, 2, 3], ["retort_curry", 0.25, 1, 3], ["bottled_tea", 0.25, 1, 2], ["canned_mackerel", 0.25, 1, 3]],
	"rack": [["torch", 0.12, 1, 1], ["utility_knife", 0.12, 1, 1], ["canned_coffee", 0.15, 1, 2]],
	"staff_locker": [["gloves_leather", 0.20, 1, 1], ["painkillers", 0.30, 1, 1], ["bandage", 0.25, 1, 1], ["torch", 0.25, 1, 1], ["canned_coffee", 0.25, 1, 1]],
	"cold_case": [["sports_bottle_closed", 0.12, 1, 1], ["bottled_tea", 0.08, 1, 1]],
	"restaurant_counter": [["canned_coffee", 0.20, 1, 2], ["rice_crackers", 0.12, 1, 1], ["bottled_water_closed", 0.12, 1, 1]],
	# ---- the evacuation aid post ----
	"medical_case": [["bandage", 0.9, 2, 3], ["tourniquet", 0.6, 1, 1], ["splint", 0.5, 1, 1], ["antiseptic", 0.5, 1, 1], ["painkillers", 0.5, 1, 1]],
	"ammo_case": [],
	"rifle_case": [],
	"gun_safe": [],
}

## Where a household keeps each pair of gloves, in order of preference, and how many houses
## have them (the planner's table: thin 1 in 4, leather 1 in 12, winter 1 in 8).
const GLOVES_IN := {
	LootApi.GLOVES_THIN: [0.25, ["shoe_cupboard", "shelves", "toolbox", "under_sink"]],
	LootApi.GLOVES_LEATHER: [1.0 / 12.0, ["toolbox", "shelves"]],
	LootApi.GLOVES_WINTER: [0.125, ["wardrobe", "oshiire", "shoe_cupboard", "drawers", "tansu"]],
}
## The crowbar repair kit (owner, 2026-12-16): rarer than a crowbar (4 in the slice), found where
## tools are kept: one household in REPAIR_KIT_CHANCE that has a toolbox or store-room shelves.
const REPAIR_KIT_CHANCE := 1.0 / 60.0
const REPAIR_KIT_IN: Array[String] = ["toolbox", "shelves"]
## Ammunition (owner, 2026-12-16): about five finds of rounds for every gun found (3 guns in the
## slice), still rare overall, only where a Japanese home would plausibly have it in an outbreak.
## Besides the fixed places (the hunter's house, the police officer's home, the aid post):
##   - a home with a hunting licence: the rifle went with its owner, but a box of 7.62 mm or two is
##     left in the locked ammunition box the law makes him keep apart from the gun (a wardrobe,
##     the oshiire, a tansu, the store-room shelves);
##   - a box of rounds an evacuation escort dropped by a door, put in the shoe cupboard by whoever
##     found it.
const LICENCE_HOME_CHANCE := 1.0 / 26.0
const LICENCE_AMMO_IN: Array[String] = ["wardrobe", "oshiire", "tansu", "shelves"]
const DROPPED_AMMO_CHANCE := 1.0 / 30.0
const DROPPED_AMMO: Array[String] = ["ammo_9x19", "ammo_556x45"]
const DROPPED_AMMO_IN: Array[String] = ["shoe_cupboard"]
## (default) A home picked over before the player came (owner: some houses nearly bare, maybe
## one thing left, not necessarily a gun): one in BARE_CHANCE of the homes with no fixed find
## keeps a single thing, chosen by its own dice, and nothing else.
const BARE_CHANCE := 1.0 / 6.0

## (default) One house in three keeps an emergency kit (water, hardtack, a bandage, a torch) in
## a box at home: the genkan cupboard or the oshiire, as Japanese households are told to.
const KIT_CHANCE := 1.0 / 3.0
const KIT_IN: Array[String] = ["shoe_cupboard", "oshiire", "shelves", "wardrobe"]

## Titles shown on the screen and in the prompt.
const TITLES := {
	"fridge": "Fridge", "wall_cupboard": "Kitchen wall cupboard", "under_sink": "Cupboard under the sink",
	"kitchen_drawers": "Kitchen drawers", "mirror_cabinet": "Mirror cabinet", "vanity": "Cupboard under the washbasin",
	"toilet_cabinet": "Toilet cabinet", "medicine_cabinet": "Medicine cabinet", "shoe_cupboard": "Shoe cupboard", "oshiire": "Oshiire closet",
	"wardrobe": "Wardrobe", "drawers": "Chest of drawers", "tansu": "Tansu chest", "desk": "Desk drawer",
	"tv_cabinet": "TV cabinet", "shelves": "Storage shelves", "toolbox": "Toolbox",
	"shop_shelves": "Shop shelves", "shop_counter": "Under the counter", "cartons": "Stock cartons",
	"rack": "Stock rack", "staff_locker": "Staff locker", "cold_case": "Drinks fridge",
	"restaurant_counter": "Under the counter", "medical_case": "Medical case", "ammo_case": "Ammunition case",
	"rifle_case": "Rifle case", "gun_safe": "Gun safe",
}

## How long a search takes (seconds of holding E), by container. (default)
const SEARCH := {
	"fridge": 0.6, "wall_cupboard": 0.8, "under_sink": 0.9, "kitchen_drawers": 1.0, "mirror_cabinet": 0.6,
	"vanity": 0.7, "toilet_cabinet": 0.5, "medicine_cabinet": 0.6, "shoe_cupboard": 0.8, "oshiire": 1.4, "wardrobe": 1.3,
	"drawers": 1.2, "tansu": 1.2, "desk": 0.8, "tv_cabinet": 0.8, "shelves": 1.2, "toolbox": 0.9,
	"shop_shelves": 0.8, "shop_counter": 1.0, "cartons": 1.5, "rack": 1.0, "staff_locker": 0.9,
	"cold_case": 0.6, "restaurant_counter": 1.0, "medical_case": 1.0, "ammo_case": 0.8, "rifle_case": 0.8,
	"gun_safe": 0.8,
}

## The prying job (LootApi.SECONDS / WEAR key) a locked container of each kind costs.
const LOCK_JOB := {"staff_locker": "staff_door", "gun_safe": "safe", "rack": "cage"}


## The things in one container of `kind`, rolled from its own dice.
static func roll(kind: String, dice: RandomNumberGenerator) -> Array:
	var made: Array = []
	for line: Array in TABLES.get(kind, []):
		if dice.randf() < float(line[1]):
			made.append(LootApi.item(str(line[0]), dice.randi_range(int(line[2]), int(line[3]))))
	return made


static func title(kind: String) -> String:
	return str(TITLES.get(kind, kind.capitalize()))
