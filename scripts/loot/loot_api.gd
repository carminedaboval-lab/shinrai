extends RefCounted
## The Map 1 loot slice: the small shared interface between its three builders (2026-12-16).
##
## Plan: the planner's PLAN.md for the slice. Three parts with no shared files:
##   A  furnishing, containers and loot placement (scripts/loot/furnish/, map1_house_rules.gd)
##   B  items, crowbar, gloves, bleeding (scripts/loot/items/). The inventory is the game's own
##      (scripts/extraction_inventory.gd and its loot panel), hosted for Map 1 by
##      scripts/loot/items/loot_inventory.gd: one inventory, not two (owner, 2026-12-16)
##   C  boarded entries and open top-floor windows (scripts/loot/entries/,
##      scripts/interior_kit/door.gd)
## All three read this file. None of them changes it on its own: a change here is agreed first,
## because the other two are building against it.
##
## Everything here is constants, the duck-typed calls each side implements, and one-line
## delegates so that A and C never load B's files (and still run, with a fallback, if B is not
## installed yet). No gameplay lives here.

# ---- the slice ------------------------------------------------------------------------------

## The player's spawn in "Play Zombie Fight.cmd" (--spawn=100,448.5,-90 is x, z, turn in degrees).
const SLICE_CENTRE := Vector2(100.0, 448.5)
## Loot, boards and open windows only within this many metres of SLICE_CENTRE, for now.
const SLICE_RADIUS := 200.0
## (default) Boxes just outside the radius that are taken in anyway: 2056 is the nearest
## convenience store, 202 m from the spawn; the owner named convenience stores as a loot place.
const SLICE_EXTRA_BOXES: Array[int] = [2056]


static func in_slice(x: float, z: float, box_index: int = -1) -> bool:
	return SLICE_EXTRA_BOXES.has(box_index) or Vector2(x, z).distance_to(SLICE_CENTRE) <= SLICE_RADIUS


# ---- item ids ---------------------------------------------------------------------------------
# B owns the full records (title, mass, value, icon, model, use). A places only ids listed in
# PLACEABLE. Existing ids are reused from scripts/extraction_loot_containers.gd and friends, so a
# later merge with the raid inventory needs no renaming. In-game names only: no real brands.

## Tools. CROWBAR has durability; the rest are ordinary loot.
const CROWBAR := "crowbar"
## A crowbar repair kit (owner, 2026-12-16): rarer than a crowbar, and it gives back only
## REPAIR_SHARE of the wear the bar has taken, so a fresh crowbar is always the better find.
const CROWBAR_REPAIR_KIT := "crowbar_repair_kit"
const REPAIR_SHARE := 0.30
## A firefighter's forcible-entry bar, tier 2. LEFT OUT of this slice (owner decision,
## 2026-12-16): the tier code stays so it can come back, but no heavy bar is placed anywhere and
## nothing in the slice needs one. It is not PLACEABLE.
const HEAVY_BAR := "forcible_entry_bar"
const TOOLS: Array[String] = [CROWBAR, CROWBAR_REPAIR_KIT, "hammer", "screwdriver", "wrench", "pliers", "bolt_cutters", "utility_knife", "scissors", "can_opener", "torch"]

## Gloves, worn on the hands (one pair at a time).
const GLOVES_THIN := "gloves_work_thin"        # knitted cotton work gloves with a dipped palm
const GLOVES_LEATHER := "gloves_leather"       # cowhide work gloves
const GLOVES_TACTICAL := "gloves_tactical"     # synthetic, padded knuckles
const GLOVES_WINTER := "gloves_winter"         # insulated, knitted cuff
const GLOVES: Array[String] = [GLOVES_THIN, GLOVES_LEATHER, GLOVES_TACTICAL, GLOVES_WINTER]

const MEDICAL: Array[String] = ["bandage", "adhesive_plasters", "tourniquet", "splint", "painkillers", "antiseptic"]
## Food and drink. Sealed things that last weeks after an evacuation; nothing fresh.
const FOOD: Array[String] = ["bottled_water_closed", "bottled_tea", "canned_coffee", "sports_bottle_closed",
	"pack_rice", "cup_noodles", "retort_curry", "canned_mackerel", "canned_peaches", "hardtack", "rice_crackers"]
const WEAPONS: Array[String] = ["weapon_akane", "weapon_raiden_r56", "weapon_hayate"]
const AMMO: Array[String] = ["ammo_9x19", "ammo_556x45", "ammo_762x51"]
## Which ammunition each weapon takes (scripts/extraction_weapon_supplies.gd agrees).
const AMMO_FOR := {"weapon_akane": "ammo_9x19", "weapon_raiden_r56": "ammo_556x45", "weapon_hayate": "ammo_762x51"}
## The guns the slice's launcher already carries, by the ids map1_blockout.gd's `carried` uses.
const WEAPON_GUN_ID := {"weapon_akane": "akane", "weapon_raiden_r56": "raiden_r56", "weapon_hayate": "hayate"}

const PLACEABLE := TOOLS + GLOVES + MEDICAL + FOOD + WEAPONS + AMMO


# ---- an item as it is handed about ------------------------------------------------------------
# Always a Dictionary:
#   {"id": String, "count": int, "durability": float (0..1, tools only), "data": Dictionary}
# A container's contents, the inventory's add, and a dropped item all use this shape.

static func item(id: String, count: int = 1, durability: float = -1.0) -> Dictionary:
	var made := {"id": id, "count": count, "data": {}}
	if durability >= 0.0: made["durability"] = durability
	return made


# ---- groups and the interaction contract ------------------------------------------------------

## The map's own E loop (map1_blockout.gd _nearest_target / _process / _unhandled_input) already
## picks the nearest node in this group and calls, if present:
##   interaction_distance(actor) -> float   INF when out of reach
##   interaction_prompt(actor) -> String
##   interact(actor) -> bool                 one press of E (or RB)
##   hold_interact(actor, delta) -> float    every frame E is held; 0..1 progress, 1 = done
## Containers (A), boards (C) and loose pickups (B) join it and implement those. Nothing else
## has to change in the map for them to be usable.
const GROUP_TARGETS := "building_access_targets"
## Reach for a container, a board or a pickup: eye to the thing's nearest face, metres.
const INTERACT_REACH := 1.6

const GROUP_INVENTORY := "loot_inventory"     # B: exactly one node, the player's inventory
const GROUP_UI := "loot_ui"                   # B: the container / inventory screens
const GROUP_CONTAINERS := "loot_containers"   # A: every searchable container node
const GROUP_BOARDS := "loot_boards"           # C: every board still nailed on
const GROUP_ZOMBIES := "zombies"              # existing (map1_blockout.gd spawns them)

## Container contract (A implements on each container node):
##   loot_key() -> String                 world-state key, see key_for()
##   loot_title() -> String               "Kitchen drawer", "Fridge", "Toolbox" ...
##   loot_contents() -> Array             items (shape above) still in it
##   loot_take(index: int) -> Dictionary  removes and returns one item ({} if gone)
##   lock_tier: int                       TIER_NONE, or the tool tier it needs to open
##
## Inventory contract (B implements on the GROUP_INVENTORY node):
##   add_item(entry: Dictionary) -> int   how many of entry.count it took (0: no room)
##   has_item(id: String) -> bool
##   tool_tier() -> int                   best usable prying tool carried: a TIER_* value
##   wear_tool(reason: String) -> bool    wears the tool tool_tier() names by WEAR[reason];
##                                        false if it broke doing it (the job still counts)
##   tool_seconds(base: float) -> float   how long a job of `base` seconds takes with that tool
##
## UI contract (B implements on the GROUP_UI node):
##   open_container(actor: Node, container: Node) -> void


# ---- tools: tiers, wear, timing ---------------------------------------------------------------

const TIER_NONE := 0
const TIER_CROWBAR := 1     # the crowbar: every board, lock, locker and safe in this slice
const TIER_HEAVY := 2       # kept for later (see HEAVY_BAR); nothing in this slice asks for it

## Crowbar wear, all from the owner's figures (2026-12-16), and only here. A crowbar lasts about
## CROWBAR_KILLS zombie kills before it breaks; a kill takes about 3 head hits or 5-6 body hits,
## SWINGS_PER_KILL on average, so about 225 hits in all. A board prised off costs about one
## kill's wear; forcing a lock (a door, a staff locker, a gun safe) about two kills'.
const CROWBAR_KILLS := 50.0
const SWINGS_PER_KILL := 4.5
const KILL_WEAR := 1.0 / CROWBAR_KILLS         # 0.02 of a new bar
const BOARD_KILLS := 1.0
const LOCK_KILLS := 2.0
## Durability lost per job, as a share of a new tool (1.0).
const WEAR := {
	"melee_hit": KILL_WEAR / SWINGS_PER_KILL,   # 0.0044: one hit that lands
	"board": KILL_WEAR * BOARD_KILLS,           # 0.02: 50 boards
	"lock": KILL_WEAR * LOCK_KILLS,             # 0.04: a locked door
	"staff_door": KILL_WEAR * LOCK_KILLS,       # a staff locker
	"cage": KILL_WEAR * LOCK_KILLS,
	"safe": KILL_WEAR * LOCK_KILLS,             # a gun safe
}
const HEAVY_WEAR_SCALE := 0.5

## (default) Seconds of holding E for each job with a crowbar; the heavy bar takes
## HEAVY_TIME_SCALE of it. A board is one board: a boarded door of four boards is four jobs.
const SECONDS := {"board": 1.6, "lock": 5.0, "staff_door": 4.0, "cage": 3.0, "safe": 7.0, "search": 0.0}
const HEAVY_TIME_SCALE := 0.6

## (default) How far each noise carries, metres.
const NOISE := {"board_pry": 22.0, "board_off": 30.0, "lock": 35.0, "melee_hit": 12.0, "search": 0.0}

## The ids of the containers' lock tiers, for A's data and C's entries alike.
const LOCK_TIER_OF := {"none": TIER_NONE, "crowbar": TIER_CROWBAR, "heavy": TIER_HEAVY}


# ---- delegates: A and C call these, B answers them --------------------------------------------

## The inventory that belongs to `actor`, or null if B is not installed.
static func inventory(actor: Node) -> Node:
	if not is_instance_valid(actor) or not actor.is_inside_tree(): return null
	return actor.get_tree().get_first_node_in_group(GROUP_INVENTORY)


## Gives `entry` to the actor. Returns how many it took. Without the inventory: 0.
static func add_item(actor: Node, entry: Dictionary) -> int:
	var bag := inventory(actor)
	return int(bag.add_item(entry)) if bag != null else 0


## The best prying tool the actor can use. Without B: the old stand-in, the has_crowbar meta that
## the map's C key and interior_kit/door.gd already know.
static func tool_tier(actor: Node) -> int:
	var bag := inventory(actor)
	if bag != null: return int(bag.tool_tier())
	return TIER_CROWBAR if is_instance_valid(actor) and bool(actor.get_meta("has_crowbar", false)) else TIER_NONE


## Wears the actor's prying tool for one job. False if it broke on this job.
static func wear_tool(actor: Node, reason: String) -> bool:
	var bag := inventory(actor)
	return bool(bag.wear_tool(reason)) if bag != null else true


## Seconds a job takes for this actor (job is a SECONDS key).
static func job_seconds(actor: Node, job: String) -> float:
	var base := float(SECONDS.get(job, 1.0))
	var bag := inventory(actor)
	return float(bag.tool_seconds(base)) if bag != null else base


## A container has been searched: show it. Without B's screen, everything in it that the
## inventory takes is taken (and without an inventory, nothing is).
static func open_container(actor: Node, container: Node) -> void:
	if not is_instance_valid(actor) or not actor.is_inside_tree(): return
	var screen := actor.get_tree().get_first_node_in_group(GROUP_UI)
	if screen != null:
		screen.open_container(actor, container)
		return
	var contents: Array = container.loot_contents()
	for index: int in range(contents.size() - 1, -1, -1):
		if add_item(actor, contents[index]) > 0: container.loot_take(index)


## A noise that is not gunfire. The existing noise path (interior_kit/noise.gd) tells birds and
## scavs; zombies only listen for gunfire, so those within `radius` are told through on_gunfire
## with the point (they check their own hearing distance).
static func make_noise(from: Node, point: Vector3, radius: float, kind: StringName) -> void:
	preload("res://scripts/interior_kit/noise.gd").emit(from, point, radius, kind)
	if radius <= 0.0 or not is_instance_valid(from) or not from.is_inside_tree(): return
	for one: Node in from.get_tree().get_nodes_in_group(GROUP_ZOMBIES):
		if one is Node3D and (one as Node3D).global_position.distance_to(point) <= radius and one.has_method("on_gunfire"):
			one.on_gunfire(point)


# ---- world state: what has been taken or prised off -------------------------------------------
# A FULL house is freed when it goes back to LOOK (map1_world.gd _to_look) and built again from
# its plan when it comes near: anything a player changed has to live outside the house node.
# One store for the whole session, keyed by place. Values are plain data.

static var _state: Dictionary = {}


## "h<box index>:<slot>" for anything in a house (slot: "c3" a container, "b_front_2" a board,
## "w_top" a window); "m:<name>" for anything placed by the map rather than in a house.
static func key_for(box_index: int, slot: String) -> String:
	return "h%d:%s" % [box_index, slot] if box_index >= 0 else "m:%s" % slot


static func get_state(key: String, fallback: Variant = null) -> Variant:
	return _state.get(key, fallback)


static func set_state(key: String, value: Variant) -> void:
	_state[key] = value


## A new session (a test, a restart of the map): forget everything.
static func reset() -> void:
	_state.clear()
	_places.clear()
	clock = -1.0


# ---- respawn: a cleared container fills again, but only when nobody is near ------------------
# Owner's rule (2026-12-16): a container that has been searched or taken from refills, with a
# fresh roll from its own seed, only when no player has been within RESPAWN_RADIUS of it for
# RESPAWN_SECONDS. Otherwise what was taken stays taken. A container tells the store where it is
# (note_place) when it is built; the Loot node's clock calls respawn_tick with the players'
# positions once a second. A refill keeps a forced lock forced; it clears what was taken and the
# searched flag and bumps the container's generation, which the container rolls its new
# contents from (refill_dice).

const RESPAWN_RADIUS := 240.0
const RESPAWN_SECONDS := 14.0 * 60.0
## Seconds of the store's clock; a test sets it, -1 means the engine's own clock.
static var clock := -1.0
## key -> {"at": Vector2 (x, z), "near": the last time a player was within RESPAWN_RADIUS}
static var _places: Dictionary = {}


static func now() -> float:
	return clock if clock >= 0.0 else Time.get_ticks_msec() / 1000.0


## A container at `at` (world) answers to `key`. The first call starts its clock.
static func note_place(key: String, at: Vector3) -> void:
	var flat := Vector2(at.x, at.z)
	if _places.has(key): (_places[key] as Dictionary)["at"] = flat
	else: _places[key] = {"at": flat, "near": now()}


## How many times the container has been refilled (0: still as it was planned).
static func generation(key: String) -> int:
	var state: Variant = _state.get(key)
	return int((state as Dictionary).get("generation", 0)) if state is Dictionary else 0


## The dice a refilled container rolls its new contents from: its own seed and generation.
static func refill_dice(key: String) -> RandomNumberGenerator:
	return dice_for("%s#g%d" % [key, generation(key)])


## True when something was taken from it or it was searched since its last fill.
static func touched(key: String) -> bool:
	var state: Variant = _state.get(key)
	if not state is Dictionary: return false
	return bool((state as Dictionary).get("searched", false)) or not ((state as Dictionary).get("taken", []) as Array).is_empty()


## Once a second: `players` are the players' world positions. Returns the keys refilled.
static func respawn_tick(players: Array) -> Array[String]:
	var t := now()
	var refilled: Array[String] = []
	for key: String in _places:
		var place: Dictionary = _places[key]
		for at: Variant in players:
			if at is Vector3 and Vector2((at as Vector3).x, (at as Vector3).z).distance_to(place.at) <= RESPAWN_RADIUS:
				place["near"] = t
				break
		if not touched(key) or t - float(place.near) < RESPAWN_SECONDS: continue
		var old: Dictionary = _state.get(key, {})
		_state[key] = {"generation": generation(key) + 1, "opened": bool(old.get("opened", false))}
		place["near"] = t
		refilled.append(key)
	return refilled


## The Loot node's clock: the players' positions to respawn_tick, once a second.
class RespawnClock extends Node:
	var map: Node
	var _wait := 0.0

	func _process(delta: float) -> void:
		_wait -= delta
		if _wait > 0.0: return
		_wait = 1.0
		var players: Array = []
		var body: Variant = map.get("player") if map != null and is_instance_valid(map) else null
		if body is Node3D and is_instance_valid(body): players.append((body as Node3D).global_position)
		for one: Node in get_tree().get_nodes_in_group("players"):
			if one is Node3D and one != body: players.append((one as Node3D).global_position)
		var script: GDScript = load("res://scripts/loot/loot_api.gd")
		script.call("respawn_tick", players)


## A seeded dice for one place, so that what is in it is the same every time it is built and
## the same in a test. Never draw loot from a shared RNG (see CLOUD_START_HERE: a draw added to a
## shared stream re-rolls everything after it).
static func dice_for(key: String) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("shinrai_loot_v1:" + key)
	return dice


# ---- installing: one map layer, each part's own installer ------------------------------------
# B adds one entry to map1_blockout.gd LAYERS ("loot": this file), a `var loot := true` switch and
# `_install_layer("loot")` after "greening". That is the only map edit the slice needs for A and C:
# this calls each part's installer if its file exists, in this order, with the map and this node.
#   static func install(map: Node3D, root: Node3D) -> Dictionary   (its report)

const PART_INSTALLERS := {
	"items": "res://scripts/loot/items/loot_items_install.gd",       # B
	"furnish": "res://scripts/loot/furnish/loot_furnish_install.gd", # A
	"entries": "res://scripts/loot/entries/loot_entries_install.gd", # C
}


static func install(map: Node3D) -> Node3D:
	reset()
	var root := Node3D.new()
	root.name = "Loot"
	map.add_child(root)
	var ticker := RespawnClock.new()
	ticker.name = "RespawnClock"
	ticker.map = map
	root.add_child(ticker)
	var report := {}
	for part: String in PART_INSTALLERS:
		var path: String = PART_INSTALLERS[part]
		if not ResourceLoader.exists(path): continue
		var script := load(path) as GDScript
		if script == null or not script.can_instantiate():
			push_error("Loot: the %s part does not parse and was left out" % part)
			continue
		report[part] = script.call("install", map, root)
	root.set_meta("report", report)
	return root
