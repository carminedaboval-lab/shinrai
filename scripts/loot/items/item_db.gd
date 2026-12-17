extends RefCounted
## What the Map 1 loot slice needs to know about an item, read from the game's one item
## catalogue (scripts/extraction_loot_containers.gd ITEMS, which now includes the household
## things in scripts/extraction_household_items.gd). Titles, masses and descriptions live there
## only; this file adds just what Map 1 uses on top: what kind of thing it is, what using it does,
## the crowbar's swing, the gloves' protection and the rounds in a box.

const LootApi = preload("res://scripts/loot/loot_api.gd")
const Catalogue = preload("res://scripts/extraction_loot_containers.gd")
const Supply = preload("res://scripts/extraction_weapon_supplies.gd")

## Rounds in one box (extraction_weapon_supplies.gd AMMUNITION).
const ROUNDS := {"ammo_9x19": 15, "ammo_556x45": 20, "ammo_762x51": 10}

## (default) What each pair of gloves does. `protect`: share of glass and splinter cuts it stops
## (0..1). `grip`: multiplies the seconds of a prying job (below 1 is quicker).
const GLOVE_STATS := {
	"gloves_work_thin": {"protect": 0.2, "grip": 1.0},
	"gloves_leather": {"protect": 0.6, "grip": 0.95},
	"gloves_tactical": {"protect": 0.7, "grip": 0.95},
	"gloves_winter": {"protect": 0.4, "grip": 1.05},
}

## (default) A bar in the hand: damage of one swing on a zombie, seconds between swings, reach in
## metres. The heavy bar's line is kept for the tier code; it is not placed in this slice.
const MELEE := {
	"crowbar": {"damage": 35.0, "head_damage": 55.0, "interval": 0.72, "reach": 1.6, "tier": LootApi.TIER_CROWBAR},
	"forcible_entry_bar": {"damage": 52.0, "head_damage": 80.0, "interval": 1.05, "reach": 1.7, "tier": LootApi.TIER_HEAVY},
}

## What using it does in Map 1: "hold" a bar, "wear" gloves, "bandage" / "tourniquet" a wound,
## "repair" the crowbar.
const USE := {
	"crowbar": "hold", "forcible_entry_bar": "hold", "crowbar_repair_kit": "repair",
	"gloves_work_thin": "wear", "gloves_leather": "wear", "gloves_tactical": "wear", "gloves_winter": "wear",
	"bandage": "bandage", "adhesive_plasters": "bandage", "tourniquet": "tourniquet",
}


static func has(id: String) -> bool:
	return not Catalogue.spec(id).is_empty()


## The catalogue's own record (a copy), or {} for an id it does not know.
static func spec(id: String) -> Dictionary:
	return Catalogue.spec(id)


static func title(id: String) -> String:
	var found := Catalogue.spec(id)
	return str(found.get("title", id.capitalize()))


static func mass(id: String) -> float:
	return float(Catalogue.spec(id).get("mass_kg", 0.2))


static func durable(id: String) -> bool:
	return MELEE.has(id)


static func use(id: String) -> String:
	return str(USE.get(id, ""))


static func kind(id: String) -> String:
	if LootApi.WEAPONS.has(id): return "weapon"
	if LootApi.AMMO.has(id): return "ammo"
	if LootApi.GLOVES.has(id): return "gloves"
	if LootApi.MEDICAL.has(id): return "medical"
	if LootApi.FOOD.has(id): return "food"
	if LootApi.TOOLS.has(id) or MELEE.has(id): return "tool"
	return "junk"


## A line for a prompt or a toast: "Crowbar  (64 %)" or "Bandage x3".
static func label(entry: Dictionary) -> String:
	var id := str(entry.get("id", ""))
	var text := title(id)
	if durable(id) and entry.has("durability"):
		text += "  (%d %%)" % int(round(float(entry.durability) * 100.0))
	elif int(entry.get("count", 1)) > 1:
		text += "  x%d" % int(entry.count)
	return text
