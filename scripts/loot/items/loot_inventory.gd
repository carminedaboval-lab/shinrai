extends Node
## Map 1's host for the game's one inventory (2026-12-16).
##
## The owner's rule: one inventory, not two. The game's inventory is the park raid's: the cargo
## screen (scripts/extraction_inventory.gd with its gear overview), the container screen
## (scripts/extraction_loot_panel.gd), the item catalogue (extraction_loot_containers.gd ITEMS),
## cargo cells and masses (extraction_backpack_state.gd, extraction_storage_layout.gd), item art
## and food condition. Those screens read everything from the node that runs the raid
## (extraction_run.gd) and send every button to it. Map 1 runs no raid, so this node stands in
## for it: it holds the cargo in the same record shape, answers the same calls the screens make,
## and carries out the actions they send. Nothing of the screens is copied.
##
## What Map 1 adds on top, here: the crowbar's wear and tier (LootApi's inventory contract, which
## the containers, boards and door.gd ask), gloves worn on the hands, the bandage for a bleed,
## the crowbar repair kit, and the keys: I / Tab the inventory, V the crowbar, H dress a wound,
## left mouse swing the bar. A searched container opens the container screen (E takes the
## highlighted thing, F takes all, Esc closes).
##
## One group for both of LootApi's roles: GROUP_INVENTORY (the contract) and GROUP_UI
## (open_container). Guns found join the map's own `carried` list (Y changes gun); rounds for a
## gun he carries go to that gun's spare rounds, others wait in the cargo as boxes.

const LootApi = preload("res://scripts/loot/loot_api.gd")
const Items = preload("res://scripts/loot/items/item_db.gd")
const Catalogue = preload("res://scripts/extraction_loot_containers.gd")
const BackpackRules = preload("res://scripts/extraction_backpack_state.gd")
const Storage = preload("res://scripts/extraction_storage_layout.gd")
const Clothing = preload("res://scripts/extraction_clothing.gd")
const Profile = preload("res://scripts/extraction_profile.gd")
const Metabolism = preload("res://scripts/extraction_metabolism.gd")
const Cans = preload("res://scripts/extraction_canned_food.gd")
const WeaponCatalog = preload("res://scripts/extraction_weapon_catalog.gd")
const InventoryPanel = preload("res://scripts/extraction_inventory.gd")
const LootPanel = preload("res://scripts/extraction_loot_panel.gd")

## The raid's phases, because the screens compare against them (raid.Phase.HQ, PAUSED).
enum Phase { BOOT, HQ, RAID, PAUSED, RESULT }

signal changed
## Something worth a line on the screen: "Crowbar taken", "Your crowbar snapped".
signal said(text: String)

## (default) What he wears in Map 1, so the pockets give the cargo cells: work jacket (4),
## cargo trousers (6) and a utility pouch (3), 13 cells; the game's 20 kg limit. No backpacks are
## placed in the slice yet.
const MAP1_OUTFIT := {"top": "work_jacket", "legs": "cargo_trousers", "pouch": "utility_pouch", "armour": ""}
## (default) A bar found with no condition recorded on it.
const FOUND_DURABILITY := 1.0
## What the screens say about the weapons button here.
var weapon_hint := "Map 1: Y changes between the guns you carry."

# ---- what the screens read (the raid's names) -------------------------------------------------
var map: Node3D
var player: Node3D
var phase: int = Phase.RAID
var profile := Profile.new()             # never loaded or saved: credits 0, no stash
var metabolism := Metabolism.new()       # shown on the screen; Map 1 has no hunger clock yet
var backpack_state: Dictionary = BackpackRules.new_state("map1")
var bag: Array[Dictionary] = []
var medkits := 0
var notice := ""
var pending_cache_id := ""
var inventory_open := false
var hud: Node                            # this node: the screens call raid.hud.show_inventory(raid)
var body_status: Node = null
const ITEMS := []

## The same cargo under the loot slice's older name (the bar, gloves and bleeding use it).
var entries: Array[Dictionary]:
	get: return bag
## The gloves on his hands: the cargo record marked worn, or {}.
var worn_gloves: Dictionary = {}
## Why the last add_item took nothing.
var refused := ""

# ---- the other parts, wired by loot_items_install.gd -------------------------------------------
var hold: Node = null
var bleeding: Node = null

# ---- screens -----------------------------------------------------------------------------------
var container: Node = null               # the container on the container screen, if any
var _selected := 0
var _layer: CanvasLayer
var _screen_root: Control
var _backdrop: TextureRect
var _tint: ColorRect
var _bag_holder: CenterContainer
var _bag_panel: Control = null
var _loot_panel: Control = null
var _toast: Label
var _toast_time := 0.0
var _status: Label


func _init() -> void:
	hud = self
	backpack_state["clothing"] = Clothing.normalize(MAP1_OUTFIT)


func _ready() -> void:
	add_to_group(LootApi.GROUP_INVENTORY)
	add_to_group(LootApi.GROUP_UI)
	_build_layer()


func _process(delta: float) -> void:
	if map != null and is_instance_valid(map):
		var body: Variant = map.get("player")
		player = body as Node3D if body is Node3D and is_instance_valid(body) else null
	if player != null:
		var carrying := tool_tier() >= LootApi.TIER_CROWBAR
		if bool(player.get_meta("has_crowbar", false)) != carrying: player.set_meta("has_crowbar", carrying)
	_tick_screen(delta)


# ==== LootApi's inventory contract =============================================================

func add_item(entry: Dictionary) -> int:
	refused = ""
	var id := str(entry.get("id", ""))
	var count := maxi(1, int(entry.get("count", 1)))
	if id.is_empty(): return 0
	var taken := 0
	match Items.kind(id):
		"weapon": taken = _add_weapon(id)
		"ammo": taken = _add_rounds(id, count)
		_: taken = _add_to_cargo(id, count, entry)
	if taken > 0:
		say("%s taken" % Items.label({"id": id, "count": taken, "durability": entry.get("durability", FOUND_DURABILITY)}))
		changed.emit()
	elif not refused.is_empty():
		say(refused)
	return taken


func has_item(id: String) -> bool:
	for one: Dictionary in bag:
		if str(one.id) == id and (not Items.durable(id) or float(one.get("durability", 1.0)) > 0.0): return true
	return false


func tool_tier() -> int:
	var best := LootApi.TIER_NONE
	for one: Dictionary in bag:
		var id := str(one.id)
		if Items.MELEE.has(id) and float(one.get("durability", 1.0)) > 0.0:
			best = maxi(best, int(Items.MELEE[id].tier))
	return best


## Wears the bar tool_tier() names by LootApi.WEAR[reason]. False if it broke doing it.
func wear_tool(reason: String) -> bool:
	var index := tool_index()
	if index < 0: return true
	return wear_entry(index, reason)


func tool_seconds(base: float) -> float:
	var index := tool_index()
	var seconds := base
	if index >= 0 and str(bag[index].id) == LootApi.HEAVY_BAR: seconds *= LootApi.HEAVY_TIME_SCALE
	if not worn_gloves.is_empty():
		seconds *= float(Items.GLOVE_STATS.get(str(worn_gloves.id), {}).get("grip", 1.0))
	return seconds


# ==== the crowbar ================================================================================

## The cargo record of the best unbroken bar (of two crowbars, the more worn one first, so a spare
## stays fresh). -1 if none.
func tool_index() -> int:
	var best := -1
	for n: int in bag.size():
		var id := str(bag[n].id)
		if not Items.MELEE.has(id) or float(bag[n].get("durability", 1.0)) <= 0.0: continue
		if best < 0:
			best = n
			continue
		var tier_now := int(Items.MELEE[id].tier)
		var tier_best := int(Items.MELEE[str(bag[best].id)].tier)
		if tier_now > tier_best or (tier_now == tier_best and float(bag[n].durability) < float(bag[best].durability)):
			best = n
	return best


## The records of every bar V cycles through, best first. The heavy bar is not placed in this
## slice; if one were ever carried, V would offer it only while it is the one in the hands.
func bar_indices() -> Array[int]:
	var found: Array[int] = []
	var in_hands := str(hold.get("tool_id")) if hold != null and bool(hold.get("drawn")) else ""
	for n: int in bag.size():
		var id := str(bag[n].id)
		if not Items.MELEE.has(id) or float(bag[n].get("durability", 1.0)) <= 0.0: continue
		if id == LootApi.HEAVY_BAR and in_hands != id: continue
		found.append(n)
	found.sort_custom(func(a: int, b: int) -> bool: return int(Items.MELEE[str(bag[a].id)].tier) > int(Items.MELEE[str(bag[b].id)].tier))
	return found


## Wears one bar record. A bar worn through is gone from the cargo; false when that happened.
func wear_entry(index: int, reason: String) -> bool:
	if index < 0 or index >= bag.size(): return true
	var id := str(bag[index].id)
	var wear := float(LootApi.WEAR.get(reason, 0.0))
	if id == LootApi.HEAVY_BAR: wear *= LootApi.HEAVY_WEAR_SCALE
	var left := float(bag[index].get("durability", 1.0)) - wear
	bag[index]["durability"] = maxf(left, 0.0)
	_retitle(bag[index])
	if left <= 0.0001:
		bag.remove_at(index)
		settle_cargo()
		say("Your crowbar gives out: the claw has cracked through" if id == LootApi.CROWBAR else "Your %s gives out" % Items.title(id).to_lower())
		changed.emit()
		return false
	changed.emit()
	return true


## The repair kit at cargo record `index` mends the most worn crowbar: back REPAIR_SHARE of the
## wear it has taken. False (and the kit kept) if there is no crowbar.
func repair_crowbar(index: int) -> bool:
	if index < 0 or index >= bag.size() or str(bag[index].id) != LootApi.CROWBAR_REPAIR_KIT: return false
	var worst := -1
	for n: int in bag.size():
		if str(bag[n].id) != LootApi.CROWBAR: continue
		if worst < 0 or float(bag[n].get("durability", 1.0)) < float(bag[worst].get("durability", 1.0)): worst = n
	if worst < 0:
		say("No crowbar to mend")
		return false
	var before := float(bag[worst].get("durability", 1.0))
	if before >= 0.995:
		say("The crowbar needs no mending")
		return false
	var after := before + (1.0 - before) * LootApi.REPAIR_SHARE
	bag[worst]["durability"] = after
	_retitle(bag[worst])
	bag.remove_at(index)
	settle_cargo()
	say("Crowbar mended: %d %% -> %d %%" % [int(round(before * 100.0)), int(round(after * 100.0))])
	changed.emit()
	return true


# ==== the cargo ==================================================================================

func mass() -> float:
	return cargo_mass_kg()


func count_of(id: String) -> int:
	var total := 0
	for one: Dictionary in bag:
		if str(one.id) == id: total += 1
	return total


## Takes `count` of `id` out of the cargo (gloves on the hands last). Returns how many came out.
func remove(id: String, count: int = 1) -> int:
	var out := 0
	for worn_pass: bool in [false, true]:
		for n: int in range(bag.size() - 1, -1, -1):
			if out >= count: break
			if str(bag[n].id) != id or bool(bag[n].get("worn", false)) != worn_pass: continue
			bag.remove_at(n)
			out += 1
	if out > 0:
		_sync_worn()
		settle_cargo()
		changed.emit()
	return out


## How many of `entry` the cargo would take now, without taking any.
func room_for(entry: Dictionary) -> int:
	var id := str(entry.get("id", ""))
	var count := maxi(1, int(entry.get("count", 1)))
	match Items.kind(id):
		"weapon": return 1 if _weapon_refusal(id).is_empty() else 0
		"ammo":
			if not _gun_for_rounds(id).is_empty(): return count
	var candidate: Array = bag.duplicate(true)
	var fit := 0
	for k: int in count:
		candidate.append(_record(id, FOUND_DURABILITY, {}))
		if not BackpackRules.fits(backpack_state, candidate, 0): break
		fit += 1
	return fit


## One cargo record in the catalogue's shape, with Map 1's extras.
func _record(id: String, durability: float, data: Dictionary) -> Dictionary:
	var made := Catalogue.spec(id)
	if made.is_empty(): made = {"id": id, "title": Items.title(id), "value": 0, "mass_kg": Items.mass(id), "description": ""}
	made["count"] = 1
	if Items.durable(id): made["durability"] = clampf(durability, 0.0, 1.0)
	if not data.is_empty(): made["data"] = data.duplicate(true)
	_retitle(made)
	return made


## The title the screens show: the catalogue's, plus the bar's condition or "worn".
func _retitle(record: Dictionary) -> void:
	var id := str(record.get("id", ""))
	var text := Items.title(id)
	if record.has("durability"): text += "  ·  %d %%" % int(round(float(record.durability) * 100.0))
	if bool(record.get("worn", false)): text += "  ·  worn"
	record["title"] = text


func _add_to_cargo(id: String, count: int, entry: Dictionary) -> int:
	var take := room_for({"id": id, "count": count})
	if take <= 0:
		refused = "No room: %d of %d cells, %.1f of %.0f kg" % [cargo_cells_used(), capacity(), cargo_mass_kg(), cargo_limit_kg()]
		return 0
	var data: Dictionary = entry.get("data", {}) if entry.get("data", {}) is Dictionary else {}
	for k: int in take:
		bag.append(_record(id, float(entry.get("durability", FOUND_DURABILITY)), data))
	settle_cargo()
	return take


# ---- guns and rounds -----------------------------------------------------------------------------

func _carried() -> Array:
	if map == null or not "carried" in map: return []
	return map.get("carried")


func _gun_record(gun: String) -> Dictionary:
	for one: Dictionary in _carried():
		if str(one.get("id", "")) == gun: return one
	return {}


## Why a found gun cannot be taken ("" when it can).
func _weapon_refusal(id: String) -> String:
	var gun := str(LootApi.WEAPON_GUN_ID.get(id, ""))
	if gun.is_empty() or map == null or player == null or not "carried" in map: return "Nowhere to carry the %s" % Items.title(id)
	if not _gun_record(gun).is_empty() or str(player.get("weapon_id")) == gun: return "You already have the %s" % Items.title(id)
	return ""


## The gun (map id) these rounds go to straight away, or "" if he carries none that takes them.
func _gun_for_rounds(id: String) -> String:
	for weapon: String in LootApi.AMMO_FOR:
		if str(LootApi.AMMO_FOR[weapon]) != id: continue
		var gun := str(LootApi.WEAPON_GUN_ID[weapon])
		if (player != null and str(player.get("weapon_id")) == gun) or not _gun_record(gun).is_empty(): return gun
	return ""


func _add_weapon(id: String) -> int:
	refused = _weapon_refusal(id)
	if not refused.is_empty(): return 0
	var gun := str(LootApi.WEAPON_GUN_ID.get(id, ""))
	# Found with an empty magazine in it; the boxes of its rounds already carried go to its spare.
	var ammo_id := str(LootApi.AMMO_FOR.get(id, ""))
	var spare := remove(ammo_id, 999) * int(Items.ROUNDS.get(ammo_id, 0))
	var record := {"id": gun, "optic": "", "ammo": 0, "reserve": spare, "chambered": false}
	var carried: Array[Dictionary] = map.get("carried")
	# The gun in his hands so far was never in the list: put it in first, so Y comes back to it.
	if carried.is_empty() and not str(player.get("weapon_id")).is_empty():
		carried.append({"id": str(player.get("weapon_id")), "optic": "", "ammo": int(player.get("ammo")), "reserve": int(player.get("reserve")), "chambered": bool(player.get("chambered"))})
		map.set("_carried_index", 0)
	carried.append(record)
	return 1


func _add_rounds(id: String, count: int) -> int:
	var rounds := int(Items.ROUNDS.get(id, 0)) * count
	var gun := _gun_for_rounds(id)
	if gun.is_empty(): return _add_to_cargo(id, count, {})
	if player != null and str(player.get("weapon_id")) == gun:
		player.set("reserve", mini(999, int(player.get("reserve")) + rounds))
		if player.has_method("_update_hud"): player.call("_update_hud")
		return count
	var record := _gun_record(gun)
	record["reserve"] = mini(999, int(record.get("reserve", 0)) + rounds)
	return count


# ---- gloves --------------------------------------------------------------------------------------

## Puts on the gloves at cargo record `index` (any pair worn before comes off).
func wear_gloves_at(index: int) -> bool:
	if index < 0 or index >= bag.size() or Items.kind(str(bag[index].id)) != "gloves": return false
	for one: Dictionary in bag:
		if bool(one.get("worn", false)):
			one.erase("worn")
			_retitle(one)
	bag[index]["worn"] = true
	_retitle(bag[index])
	_sync_worn()
	say("You put on the %s" % Items.title(str(bag[index].id)).to_lower())
	changed.emit()
	return true


func take_off_gloves() -> void:
	if worn_gloves.is_empty(): return
	worn_gloves.erase("worn")
	_retitle(worn_gloves)
	_sync_worn()
	say("Gloves off")
	changed.emit()


func _sync_worn() -> void:
	worn_gloves = {}
	for one: Dictionary in bag:
		if bool(one.get("worn", false)):
			worn_gloves = one
			return


## Share of glass and splinter cuts the worn gloves stop (0 bare).
func hand_protection() -> float:
	return 0.0 if worn_gloves.is_empty() else float(Items.GLOVE_STATS.get(str(worn_gloves.id), {}).get("protect", 0.0))


# ==== what the game's inventory screens call (extraction_run.gd's names) ======================

func capacity() -> int:
	return int(BackpackRules.limits(backpack_state, bag, 0).slots)


func cargo_cells_used() -> int:
	var used := 0
	for item: Dictionary in bag:
		if item.has(Storage.POSITION):
			var footprint := Storage.footprint(item)
			used += footprint.x * footprint.y
	return used


func cargo_mass_kg() -> float:
	return BackpackRules.cargo_mass(bag)


func cargo_item_mass(item: Dictionary) -> float:
	return BackpackRules.item_mass(item)


func cargo_limit_kg() -> float:
	return float(BackpackRules.limits(backpack_state, bag, 0).kg)


func equipped_backpack_id() -> String:
	return BackpackRules.equipped_id(backpack_state, bag)


func inventory_gear() -> Array:
	return bag


func inventory_outfit() -> Dictionary:
	return backpack_state.clothing


func storage_layout() -> Dictionary:
	return BackpackRules.layout(backpack_state, bag, 0)


func settle_cargo() -> void:
	BackpackRules.settle(backpack_state, bag, 0)


func move_storage_item(index: int, expected_record: Dictionary, target: String, x: int, y: int) -> bool:
	if not inventory_open or index < 0 or index >= bag.size() or not is_same(bag[index], expected_record): return false
	return Storage.move(bag, storage_layout(), index, target, x, y)


## The guns, in the shape the screens read: {"equipped": id, "weapons": {id: {optic, ammo, reserve}}}.
func active_weapon_loadout() -> Dictionary:
	var weapons := {}
	for one: Dictionary in _carried():
		var gun := str(one.get("id", ""))
		if WeaponCatalog.WEAPONS.has(gun): weapons[gun] = {"optic": str(one.get("optic", "")), "ammo": int(one.get("ammo", 0)), "reserve": int(one.get("reserve", 0))}
	var held := str(player.get("weapon_id")) if player != null else ""
	if not held.is_empty() and WeaponCatalog.WEAPONS.has(held) and player != null:
		weapons[held] = {"optic": "", "ammo": int(player.get("ammo")), "reserve": int(player.get("reserve"))}
	return {"equipped": held, "weapons": weapons}


## What the map's own E would use now, for the screen's VICINITY line.
func nearest_site() -> Dictionary:
	if map == null or not map.has_method("_nearest_target") or player == null: return {}
	var target: Variant = map.call("_nearest_target")
	if not target is Object or not (target as Object).has_method("interaction_prompt"): return {}
	return {"title": str((target as Object).call("interaction_prompt", player)), "kind": "map1"}


func can_take_site(site: Dictionary, replace_index: int = -1) -> bool:
	var loot: Dictionary = site.get("loot", {})
	if loot.is_empty() or replace_index < -1 or replace_index >= bag.size(): return false
	var id := str(loot.get("id", ""))
	var count := maxi(1, int((loot.get("_entry", {}) as Dictionary).get("count", 1)))
	if Items.kind(id) == "weapon": return replace_index == -1 and _weapon_refusal(id).is_empty()
	if Items.kind(id) == "ammo" and not _gun_for_rounds(id).is_empty(): return replace_index == -1
	var candidate: Array = bag.duplicate(true)
	if replace_index >= 0: candidate.remove_at(replace_index)
	for k: int in count: candidate.append(_record(id, FOUND_DURABILITY, {}))
	return BackpackRules.fits(backpack_state, candidate, 0)


## Map 1's own uses of a cargo record, offered as buttons on the item (extraction_inventory.gd).
func item_actions(entry: Dictionary) -> Array:
	var index := int(entry.get("bag_index", -1))
	if index < 0 or index >= bag.size(): return []
	var id := str(bag[index].id)
	match Items.use(id):
		"hold": return [["HOLD  ·  V", "loot_hold:%d" % index]]
		"wear":
			if bool(bag[index].get("worn", false)): return [["TAKE OFF", "loot_take_off:%d" % index]]
			return [["WEAR", "loot_wear:%d" % index]]
		"bandage", "tourniquet": return [["DRESS A WOUND  ·  H", "loot_treat:%d" % index]]
		"repair": return [["MEND THE CROWBAR  ·  +30 % OF ITS WEAR", "loot_repair:%d" % index]]
	return []


## The screens' buttons, as extraction_run.gd _on_action takes them.
func _on_action(action: String) -> void:
	notice = ""
	var slot := action.get_slice(":", 1)
	var index := int(slot) if slot.is_valid_int() else -1
	if action == "inventory_close":
		close()
		return
	if action.begins_with("cache_"):
		_on_cache_action(action, index)
		return
	if action == "sort_cargo":
		bag.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.title).naturalnocasecmp_to(String(b.title)) < 0)
		settle_cargo()
	elif action.begins_with("discard_item:") and index >= 0 and index < bag.size():
		bag.remove_at(index)
		_sync_worn()
		settle_cargo()
		changed.emit()
	elif action.begins_with("consume_provision:") and index >= 0 and index < bag.size():
		var item: Dictionary = bag[index]
		if metabolism.can_consume_item(item) and metabolism.consume_item(item):
			bag.remove_at(index)
			settle_cargo()
			notice = "Consumed %s" % str(item.get("title", "it"))
	elif action.begins_with("open_can:") and index >= 0 and index < bag.size():
		var can: Dictionary = bag[index]
		if not Cans.can_open(can, bag): notice = Cans.blocked_reason(can, bag)
		else:
			var opened: Dictionary = Cans.opened_copy(can)
			if not opened.is_empty():
				can.clear()
				can.merge(opened, true)
				notice = "Opened %s" % str(can.get("title", "the can"))
	elif action.begins_with("loot_hold:") and index >= 0 and index < bag.size():
		if hold != null and bool(hold.call("draw", str(bag[index].id))):
			close()
			return
	elif action.begins_with("loot_wear:"):
		wear_gloves_at(index)
	elif action.begins_with("loot_take_off:"):
		take_off_gloves()
	elif action.begins_with("loot_treat:"):
		if bleeding == null or not bool(bleeding.call("treat")):
			notice = "Nothing is bleeding" if bleeding == null or int(bleeding.get("bleed")) == 0 else ""
		else:
			close()
			return
	elif action.begins_with("loot_repair:"):
		repair_crowbar(index)
	else:
		notice = "Not in Map 1 yet"
	if not notice.is_empty(): say(notice)
	if inventory_open: show_inventory(self)


# ==== the screens ================================================================================

func _build_layer() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "InventoryLayer"
	_layer.layer = 6
	add_child(_layer)
	_screen_root = Control.new()
	_screen_root.name = "Screens"
	_screen_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_screen_root)
	_bag_holder = CenterContainer.new()
	_bag_holder.name = "InventoryScreen"
	_bag_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bag_holder.visible = false
	# The raid's own inventory backdrop and tint (extraction_hud.gd show_inventory).
	var backdrop := TextureRect.new()
	_backdrop = backdrop
	backdrop.name = "Backdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/ui/inventory/inventory_backdrop.png"): backdrop.texture = load("res://assets/ui/inventory/inventory_backdrop.png")
	backdrop.visible = false
	_screen_root.add_child(backdrop)
	var tint := ColorRect.new()
	_tint = tint
	tint.name = "Tint"
	tint.color = Color(0.022, 0.059, 0.065, 0.88)
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_STOP
	tint.visible = false
	_screen_root.add_child(tint)
	_screen_root.add_child(_bag_holder)
	_toast = _label(18)
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.offset_left = -360
	_toast.offset_right = 360
	_toast.offset_top = -150
	_toast.offset_bottom = -124
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.visible = false
	_layer.add_child(_toast)
	_status = _label(16)
	_status.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_status.offset_left = -420
	_status.offset_right = -22
	_status.offset_top = -96
	_status.offset_bottom = -22
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_layer.add_child(_status)


func _label(size: int) -> Label:
	var made := Label.new()
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	made.add_theme_constant_override("outline_size", 5)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


func say(text: String) -> void:
	if text.is_empty() or _toast == null: return
	_toast.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	_toast_time = 3.2
	said.emit(text)


func is_open() -> bool:
	return inventory_open or (_loot_panel != null and is_instance_valid(_loot_panel))


func _release_mouse(free: bool) -> void:
	var testing: bool = player != null and player.get("test_input_override") == true
	if testing: return
	if free: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif player != null and player.get("alive") != false: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---- the cargo screen (extraction_inventory.gd) --------------------------------------------------

func open_bag() -> void:
	_close_container()
	inventory_open = true
	phase = Phase.PAUSED
	show_inventory(self)
	_release_mouse(true)


## The raid HUD's call, by the same name: (re)build the cargo screen from the cargo as it is now.
func show_inventory(_raid: Node = null) -> void:
	if not inventory_open: return
	var previous: Dictionary = {}
	if _bag_panel != null and is_instance_valid(_bag_panel):
		previous = _bag_panel.call("view_state")
		_bag_holder.remove_child(_bag_panel)
		_bag_panel.queue_free()
	_backdrop.visible = true
	_tint.visible = true
	_bag_holder.visible = true
	var panel := InventoryPanel.new()
	panel.name = "FieldInventory"
	_bag_holder.add_child(panel)
	panel.configure(self)
	var room := get_viewport().get_visible_rect().size
	panel.custom_minimum_size = Vector2(clampf(room.x - 24.0, 1504.0, 2280.0), maxf(0.0, room.y - 28.0))
	panel.action_requested.connect(_on_action)
	if not previous.is_empty(): panel.call("restore_view_state", previous)
	_bag_panel = panel


func close() -> void:
	_close_container()
	if inventory_open:
		inventory_open = false
		phase = Phase.RAID
		if _bag_panel != null and is_instance_valid(_bag_panel):
			_bag_holder.remove_child(_bag_panel)
			_bag_panel.queue_free()
		_bag_panel = null
		_bag_holder.visible = false
		_backdrop.visible = false
		_tint.visible = false
	_release_mouse(false)


# ---- the container screen (extraction_loot_panel.gd; LootApi's UI contract) --------------------

func open_container(_actor: Node, what: Node) -> void:
	if inventory_open: close()
	if what.loot_contents().is_empty():
		say("%s · nothing left" % str(what.loot_title()))
		return
	container = what
	_selected = 0
	_show_container()
	_release_mouse(true)


## The container's contents as the loot panel's `site`: catalogue records, each knowing its line.
func _site() -> Dictionary:
	var contents: Array[Dictionary] = []
	var lines: Array = container.loot_contents() if container != null and is_instance_valid(container) else []
	for n: int in lines.size():
		var one: Dictionary = lines[n]
		var shown := _record(str(one.id), float(one.get("durability", FOUND_DURABILITY)), {})
		var count := int(one.get("count", 1))
		if count > 1: shown["title"] = "%s  ×%d" % [str(shown.title), count]
		shown["_entry"] = one
		shown["_line"] = n
		contents.append(shown)
	_selected = clampi(_selected, 0, maxi(0, contents.size() - 1))
	var title := str(container.loot_title()) if container != null and is_instance_valid(container) else ""
	return {"kind": "cache", "container_type": Catalogue.CONTEXT_TYPE, "container_title": title.to_upper(), "contents": contents,
		"selected_loot": _selected, "loot": contents[_selected] if not contents.is_empty() else {}, "done": contents.is_empty(), "spawned": true}


func _show_container() -> void:
	if _loot_panel != null and is_instance_valid(_loot_panel):
		_screen_root.remove_child(_loot_panel)
		_loot_panel.queue_free()
		_loot_panel = null
	var site := _site()
	if (site.contents as Array).is_empty():
		_close_container()
		_release_mouse(false)
		return
	var panel := LootPanel.new()
	_screen_root.add_child(panel)
	panel.configure(self, site)
	panel.action_requested.connect(_on_action)
	_loot_panel = panel


func _close_container() -> void:
	container = null
	if _loot_panel != null and is_instance_valid(_loot_panel):
		_screen_root.remove_child(_loot_panel)
		_loot_panel.queue_free()
	_loot_panel = null


func _on_cache_action(action: String, index: int) -> void:
	if action == "cache_leave":
		close()
		return
	if action == "cache_take": take(_selected)
	elif action.begins_with("cache_quick:"): take(index)
	elif action.begins_with("cache_select:"):
		_selected = maxi(index, 0)
		_show_container()
	elif action.begins_with("cache_swap:") and index >= 0 and index < bag.size():
		bag.remove_at(index)
		_sync_worn()
		settle_cargo()
		take(_selected)


## Takes line `index` of the container on screen, whole or not at all. True if it moved.
func take(index: int) -> bool:
	if container == null or not is_instance_valid(container): return false
	var lines: Array = container.loot_contents()
	if index < 0 or index >= lines.size(): return false
	var line: Dictionary = lines[index]
	var count := maxi(1, int(line.get("count", 1)))
	if room_for(line) < count:
		var why := _weapon_refusal(str(line.id)) if Items.kind(str(line.id)) == "weapon" else "No room for %s" % Items.label(line)
		say(why)
		return false
	var lifted: Dictionary = container.loot_take(index)
	if lifted.is_empty(): return false
	add_item(lifted)
	_selected = 0
	if container != null and is_instance_valid(container): _show_container()
	return true


func take_all() -> int:
	if container == null or not is_instance_valid(container): return 0
	var got := 0
	var lines: Array = container.loot_contents()
	for index: int in range(lines.size() - 1, -1, -1):
		if container == null: break
		if take(index): got += 1
	return got


# ---- keys ----------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	var loot_open := _loot_panel != null and is_instance_valid(_loot_panel)
	if not loot_open and not inventory_open: return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if inventory_open:
			var typing := get_viewport().gui_get_focus_owner() is LineEdit
			if key == KEY_ESCAPE or key == KEY_TAB or (key == KEY_I and not typing):
				close()
				get_viewport().set_input_as_handled()
			return
		match key:
			KEY_ESCAPE, KEY_TAB, KEY_I:
				close()
				get_viewport().set_input_as_handled()
			KEY_E:
				take(_selected)
				get_viewport().set_input_as_handled()
			KEY_F:
				take_all()
				get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		# Pad (owner, 2026-12-16): A takes, X takes all, B or D-pad up closes.
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_B, JOY_BUTTON_DPAD_UP:
				close()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_A:
				if loot_open and not inventory_open:
					take(_selected)
					get_viewport().set_input_as_handled()
			JOY_BUTTON_X:
				if loot_open and not inventory_open:
					take_all()
					get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if player == null or is_open() or not (player.get("alive") != false) or (player.get("fly_mode") == true): return
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_I, KEY_TAB: open_bag()
			KEY_V:
				if hold != null:
					if bar_indices().is_empty(): say("No crowbar to hold")
					else: hold.call("cycle")
			KEY_H:
				if bleeding != null: bleeding.call("treat")
	elif event is InputEventJoypadMotion and event.is_action_pressed("sr_fire") and hold != null and bool(hold.get("drawn")):
		hold.call("swing")   # RT swings the bar on the pad
	elif event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_DPAD_UP:
		open_bag()   # D-pad up opens the bag on the pad (free in Map 1)
	elif event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_LEFT_SHOULDER and bleeding != null:
		bleeding.call("treat")   # LB: dress a wound, as H does
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (player.get("test_input_override") == true)
		if hold != null and bool(hold.get("drawn")) and captured: hold.call("swing")


func _tick_screen(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time / 0.6, 0.0, 1.0)
		if _toast_time <= 0.0: _toast.visible = false
	var lines: PackedStringArray = []
	if hold != null and bool(hold.get("drawn")):
		var index: int = hold.call("held_index")
		if index >= 0 and index < bag.size():
			lines.append("%s  %d %%      left mouse swing   V put away" % [Items.title(str(hold.get("tool_id"))), int(round(float(bag[index].get("durability", 1.0)) * 100.0))])
	if bleeding != null:
		var told: String = bleeding.call("status")
		if not told.is_empty(): lines.append(told)
	if not worn_gloves.is_empty(): lines.append(Items.title(str(worn_gloves.id)))
	_status.text = "\n".join(lines)
	_status.modulate = Color(1.0, 0.55, 0.5) if bleeding != null and int(bleeding.get("bleed")) > 0 else Color(0.92, 0.93, 0.9)
	if container != null and not is_instance_valid(container): close()
