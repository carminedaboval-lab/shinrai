extends Node
## Bleeding in Map 1 (part B of the loot slice, 2026-12-16).
##
## Map 1 runs the player outside the raid (extraction_mode false), so the raid's per-limb medical
## model is off and he has one health figure. This adds the one thing the owner asked for there:
## a zombie's hit can open a wound that keeps bleeding until it is dressed. A light bleed is
## stopped by a bandage or plasters, a heavy one only by a tourniquet. H treats the worst wound
## with the right thing from the bag. Nothing in player.gd changes: it listens to his own
## damage_received signal and takes the blood off his health.

const Items = preload("res://scripts/loot/items/item_db.gd")

signal said(text: String)

enum Bleed { NONE, LIGHT, HEAVY }

## (default) Chance a hit opens a light wound, and that a hit on a bleeding man makes it heavy.
const LIGHT_CHANCE := 0.40
const HEAVY_CHANCE := 0.12
## (default) Health lost a second.
const LOSS := {Bleed.LIGHT: 0.22, Bleed.HEAVY: 1.1}
## (default) Seconds to dress each.
const TREAT_SECONDS := {"bandage": 3.0, "tourniquet": 5.0}

var player: Node3D
var inventory: Node
var bleed: int = Bleed.NONE
var treating := ""
var treat_left := 0.0
var _dice := RandomNumberGenerator.new()
var _hooked: Node = null


func _ready() -> void:
	_dice.seed = 77031


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player): return
	if _hooked != player and player.has_signal("damage_received"):
		player.connect("damage_received", _on_hurt)
		_hooked = player
	if not (player.get("alive") != false):
		bleed = Bleed.NONE
		treating = ""
		return
	if not treating.is_empty():
		treat_left -= delta
		if treat_left <= 0.0: _finish_treatment()
	if bleed == Bleed.NONE: return
	var loss := float(LOSS[bleed]) * delta
	var health := float(player.get("health"))
	if health - loss <= 0.0:
		bleed = Bleed.NONE
		player.call("take_damage", maxf(health, 0.01))
		return
	player.set("health", health - loss)
	if player.has_method("_update_hud"): player.call("_update_hud")


func _on_hurt(amount: float) -> void:
	if amount < 3.0 or not (player.get("alive") != false): return
	if bleed == Bleed.NONE and _dice.randf() < LIGHT_CHANCE:
		bleed = Bleed.LIGHT
		said.emit("You are bleeding. H to dress it.")
	elif bleed == Bleed.LIGHT and _dice.randf() < HEAVY_CHANCE:
		bleed = Bleed.HEAVY
		said.emit("Bleeding badly. A tourniquet will stop it.")


## H: dress the worst wound with what is in the bag. True if it started.
func treat() -> bool:
	if bleed == Bleed.NONE or not treating.is_empty() or inventory == null: return false
	if bleed == Bleed.HEAVY:
		if not inventory.has_item("tourniquet"):
			said.emit("Bleeding badly, and no tourniquet")
			return false
		return _begin("tourniquet")
	for id: String in ["bandage", "adhesive_plasters"]:
		if inventory.has_item(id): return _begin(id)
	said.emit("Bleeding, and nothing to dress it with")
	return false


func _begin(id: String) -> bool:
	treating = id
	treat_left = float(TREAT_SECONDS.get("tourniquet" if id == "tourniquet" else "bandage", 3.0))
	said.emit("%s..." % ("Tying the tourniquet" if id == "tourniquet" else "Dressing the wound"))
	return true


func _finish_treatment() -> void:
	var id := treating
	treating = ""
	if inventory.remove(id, 1) <= 0: return
	bleed = Bleed.NONE
	said.emit("The bleeding has stopped")


func status() -> String:
	if not treating.is_empty(): return "%s  %d%%" % ["Tourniquet" if treating == "tourniquet" else "Dressing", int(100.0 * (1.0 - treat_left / float(TREAT_SECONDS.get("tourniquet" if treating == "tourniquet" else "bandage", 3.0))))]
	match bleed:
		Bleed.LIGHT: return "Bleeding  -  H to dress"
		Bleed.HEAVY: return "Bleeding badly  -  H for a tourniquet"
	return ""
