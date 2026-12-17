extends SceneTree
## Measures, in the built Map 1, where a stand-in building of three floors stands over the roof of
## a real kit house closely enough for a climber on that roof to reach a top-floor window
## (part C of the loot slice, scripts/loot/entries/). Prints MEASURE_ lines; changes nothing.
##   godot --headless --path . --script res://tests/probe_loot_entries_measure.gd
##
## For each three-floor box within the slice and each of its sides, rays are cast straight down
## 0.35 m and 0.75 m outside the wall, every 0.25 m along it, onto the full kit houses next door
## (built here for the purpose, headless). Each hit says how far the top floor's window sill would
## be above the roof surface there.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const HouseKit := preload("res://scripts/interior_kit/house_kit.gd")
const Rules := preload("res://scripts/map1/map1_house_rules.gd")
const LootApi := preload("res://scripts/loot/loot_api.gd")
const Facades := preload("res://scripts/map1/map1_facades.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.with_player = false
	root.add_child(map)
	for i: int in 3: await physics_frame
	var world: Node3D = map.world
	var facades: Node3D = map.get_node_or_null("Facades")
	var boxes: Array = map.data.boxes
	var kinds: Array = map.data.kinds
	var built := {}
	var holder := Node3D.new()
	root.add_child(holder)
	var found := 0
	for index: int in boxes.size():
		var box: Array = boxes[index]
		var kind := str(kinds[int(box[7])])
		if not ["house", "shop", "building"].has(kind): continue
		if Rules.floors_of(box) != 3: continue
		if not LootApi.in_slice(float(box[0]), float(box[2]), index): continue
		# Kit houses whose outline comes within 3 m of this box.
		var near: Array[int] = []
		for other: int in world.candidates:
			if Vector2(float(boxes[other][0]) - float(box[0]), float(boxes[other][2]) - float(box[2])).length() > 16.0: continue
			var plan: Dictionary = world.site(other)
			if not bool(plan.ok): continue
			near.append(other)
			if not built.has(other):
				var house: Node3D = HouseKit.build(plan.spec, false)
				house.transform = plan.frame
				holder.add_child(house)
				built[other] = house
		if near.is_empty(): continue
		for i: int in 2: await physics_frame
		var space := map.get_world_3d().direct_space_state
		var rule: Dictionary = Facades.KINDS[kind]
		var base := float(box[1])
		var height := float(box[4])
		var floors := maxi(1, roundi((height - Facades.ROOF_ZONE) / float(rule.storey)))
		var storey := (height - Facades.ROOF_ZONE) / float(floors)
		var top_floor := base + float(floors - 1) * storey
		var sill := top_floor + 0.90
		var turn := Rules.box_basis(box)
		var centre := Vector3(box[0], 0, box[2])
		var skin: Variant = facades._skins.get(index) if facades != null else null
		print("MEASURE_BOX %d %s at (%.1f, %.1f) size %.1f x %.1f h %.2f base %.2f floors %d storey %.2f top_floor %.2f sill %.2f turn %.1f near %s skin %s" % [index, kind, box[0], box[2], box[3], box[5], height, base, floors, storey, top_floor, sill, float(box[6]), str(near), str(skin)])
		for side: int in 4:
			var out: Vector3 = turn * [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][side]
			var along := Vector3(out.z, 0, -out.x)
			var wid := float(box[3] if side % 2 == 0 else box[5])
			var deep := float(box[5] if side % 2 == 0 else box[3])
			var wall := centre + out * (deep * 0.5)
			var hits: Array = []
			var steps := int(wid / 0.25)
			for s: int in range(steps + 1):
				var offset := -wid * 0.5 + float(s) * 0.25
				var row := []
				for gap: float in [0.35, 0.75]:
					var p := wall + along * offset + out * gap
					var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, sill + 3.0, p.z), Vector3(p.x, sill - 6.0, p.z), 1)
					ray.exclude = [map.solids.get_rid()]
					var hit := space.intersect_ray(ray)
					if hit.is_empty(): row.append("-")
					else:
						var owner := ""
						var node: Node = hit.collider
						for k: int in 4:
							if node == null: break
							if node.get_parent() == holder: owner = node.name; break
							node = node.get_parent()
						if owner == "": row.append("x")
						else: row.append("%.2f/%.2f" % [sill - float(hit.position.y), float((hit.normal as Vector3).y)])
				hits.append("%.2f:%s" % [offset, ",".join(row)])
			# The facade windows already on this side at the top floor.
			var already: Array = []
			if facades != null:
				for unit: Array in facades.placed:
					if int(unit[0]) != index: continue
					var at: Vector3 = unit[2]
					var o: Vector3 = unit[3]
					if o.dot(out) < 0.9: continue
					already.append("%s@%.2f y%.2f" % [unit[1], (at - wall).dot(along), at.y])
			print("MEASURE_SIDE %d side %d out (%.2f, %.2f) wide %.1f windows %s" % [index, side, out.x, out.z, wid, str(already)])
			var useful: Array = []
			for h: String in hits:
				if h.contains("/"): useful.append(h)
			if not useful.is_empty(): print("MEASURE_ROOF %d side %d %s" % [index, side, "  ".join(useful)])
		found += 1
	print("MEASURE_DONE boxes=%d" % found)
	quit(0)
