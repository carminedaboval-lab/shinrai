extends RefCounted
## Part B's installer for the Map 1 loot slice (called by LootApi.install).
## Puts Map 1's host for the game's one inventory (loot_inventory.gd: the cargo, the existing
## cargo and container screens, the keys), bleeding and the glove dresser under the map's Loot
## node, and once the player exists (the loot layer is installed before he is spawned) hangs the
## bar-in-hand on his camera and wires them together.

const Inventory = preload("res://scripts/loot/items/loot_inventory.gd")
const Hold = preload("res://scripts/loot/items/loot_tool_hold.gd")
const Bleeding = preload("res://scripts/loot/items/loot_bleeding.gd")
const Gloves = preload("res://scripts/loot/items/loot_gloves.gd")


static func install(map: Node3D, root: Node3D) -> Dictionary:
	var bag := Inventory.new()
	bag.name = "Inventory"
	bag.map = map
	root.add_child(bag)
	var bleeding := Bleeding.new()
	bleeding.name = "Bleeding"
	bleeding.inventory = bag
	root.add_child(bleeding)
	var gloves := Gloves.new()
	gloves.name = "Gloves"
	gloves.inventory = bag
	root.add_child(gloves)
	bag.bleeding = bleeding
	bleeding.said.connect(bag.say)
	var link := Linker.new()
	link.name = "LootItemsLink"
	link.map = map
	link.parts = {"bag": bag, "bleeding": bleeding, "gloves": gloves}
	root.add_child(link)
	return {"inventory": "extraction_inventory.gd (the game's own)", "cells": bag.capacity(), "kg": bag.cargo_limit_kg()}


## Waits for the map's player, then hangs the bar on his camera and hands him to the parts.
class Linker extends Node:
	var map: Node3D
	var parts: Dictionary
	var done := false

	func _process(_delta: float) -> void:
		if done: return
		var body: Node3D = map.get("player") if map != null else null
		if body == null or not is_instance_valid(body) or not body.is_inside_tree(): return
		if body.get("camera") == null: return
		done = true
		var hold: Node3D = Hold.new()
		hold.setup(body, parts.bag)
		parts.bag.hold = hold
		parts.bleeding.player = body
		parts.gloves.player = body
		parts.gloves.hold = hold
		set_process(false)
