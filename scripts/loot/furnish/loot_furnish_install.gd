extends RefCounted
## Part A's installer, called by LootApi.install (scripts/loot/loot_api.gd) when the map's loot
## layer is on: hangs the searchable containers on every full house that has them.
##
## The furniture itself needs nothing here: it is in the house's plan (map1_house_furnish.gd),
## so the far-off look and the full house draw it alike whether or not this runs. Containers
## are only wanted on a FULL house (one the player can walk into); they are added to it in the
## same frame it enters the World node, before anyone can see or reach it, and go with it when
## it is freed. What was taken from them is kept in LootApi's store, so a house rebuilt later
## holds what it held when the player left.

const LootApi := preload("res://scripts/loot/loot_api.gd")
const LootContainer := preload("res://scripts/loot/furnish/loot_container.gd")


static func install(map: Node3D, root: Node3D) -> Dictionary:
	var world: Node = map.get("world") as Node
	var report := {"houses": 0, "containers": 0}
	if world == null:
		report["skipped"] = "no world"
		return report
	var hook := func(node: Node) -> void: _on_house(world, node, report)
	world.child_entered_tree.connect(hook)
	for child: Node in world.get_children(): _on_house(world, child, report)
	root.set_meta("furnish_report", report)
	return report


static func _on_house(world: Node, node: Node, report: Dictionary) -> void:
	if not node.has_meta("map1_house") or node.has_meta("loot_containers_hung"): return
	var index := int(node.get_meta("map1_house"))
	var site: Dictionary = world.call("site", index)
	var spec: Dictionary = site.get("spec", {})
	var entries: Array = spec.get("containers", [])
	node.set_meta("loot_containers_hung", true)
	if entries.is_empty(): return
	for entry: Dictionary in entries:
		node.add_child(LootContainer.make(index, entry))
	report["houses"] = int(report.houses) + 1
	report["containers"] = int(report.containers) + entries.size()
