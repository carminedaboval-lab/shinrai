extends SceneTree
## Which field moved the stored signature of boxes 1695, 2061 and 2184:
##   godot --headless --path . --script res://tests/probe_signature_drift.gd
##
## `probe_map1_world.gd`'s `businesses` check stores an MD5 per unnamed shop and compares it to
## `HouseRules.signature(spec).md5_text()`. Three of the six no longer match. I proved the
## mismatch is not from my cupboard commit by reverting it and seeing the same three fail, and
## Codex then traced the likely cause by history: `7d477d8` added `spec["counters"]`, and
## `signature()` hashes the WHOLE spec with only `id` erased, so a new DESCRIPTIVE field changes
## the hash while the geometry it describes stays identical.
##
## **This tests that rather than believing it.** For each failing box it tries erasing each
## top-level spec key in turn and asks whether the stored hash comes back. A single key that
## restores it is evidence the drift is that field and nothing else; if no single key does, the
## difference is larger than one record and the fixture must not be refreshed on the assumption
## that it is harmless. Codex's candidate is tested alongside every other key rather than
## instead of them — a named suspect is still a suspect.
##
## **It refreshes nothing.** No fixture, baseline or source is written. Re-baselining drift
## nobody has explained is how a real regression gets buried.
##
## Prints DRIFT_INFO lines, DRIFT_PASS / DRIFT_FAIL, DRIFT_DONE passed=N failed=M.

const Blockout := preload("res://scripts/map1/map1_blockout.gd")
const HouseRules := preload("res://scripts/map1/map1_house_rules.gd")

## Copied from probe_map1_world.gd's PLAIN_SHOPS, deliberately NOT imported, so that refreshing
## that fixture later cannot silently change what this diagnosis was comparing against.
const STORED: Array[Array] = [
	[189, -296.25, -464.0, "b7f767c81081a5d87418e327a39abc19"], [1318, 708.47, 184.61, "e40e2c33ba14dda9ffc77e63d798432f"],
	[1695, -217.11, 403.16, "b21ae34e4e923e64bde8af9f71a3a5e8"], [2061, 44.94, 311.93, "1a1a553e442496818afbf6e56a716d7a"],
	[2184, 1.28, 718.64, "1c159d7819d59828e20765c11a7cc568"], [2333, -687.05, 233.16, "ca93d7f1bad378a0fb7f93544e748bc8"],
]

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("DRIFT_%s %s" % ["PASS" if ok else "FAIL", text])


## The hash the stored fixture is compared against.
func _hash(spec: Dictionary) -> String:
	return HouseRules.signature(spec).md5_text()


func _run() -> void:
	var map: Node3D = Blockout.new()
	map.name = "Map1Blockout"
	map.with_player = false
	root.add_child(map)
	for i: int in 20: await process_frame
	var world: Node = map.world

	var matched := 0
	var drifted := 0
	var explained := 0
	for entry: Array in STORED:
		var index := int(entry[0])
		var site: Dictionary = world.site(index)
		if not bool(site.get("ok", false)):
			print("DRIFT_INFO box %d has no readable site" % index)
			continue
		var spec: Dictionary = site.spec
		var now := _hash(spec)
		if now == str(entry[3]):
			matched += 1
			continue
		drifted += 1
		print("DRIFT_INFO box %d: stored %s, now %s" % [index, str(entry[3]).substr(0, 12), now.substr(0, 12)])
		var keys: Array = spec.keys()
		keys.sort()
		print("DRIFT_INFO   its spec has %d keys: %s" % [keys.size(), ", ".join(PackedStringArray(keys))])
		# Erase one key at a time and see whether the stored hash comes back. The whole spec is
		# hashed, so a field that was added since the fixture was taken shows up here as the one
		# removal that restores it.
		var restored: Array = []
		for key: String in keys:
			if key == "id": continue
			var copy: Dictionary = spec.duplicate(true)
			copy.erase(key)
			if _hash(copy) == str(entry[3]): restored.append(key)
		if restored.is_empty():
			print("DRIFT_INFO   NO single key restores the stored hash: the difference is larger than one record")
		else:
			explained += 1
			print("DRIFT_INFO   erasing %s alone restores the stored hash" % ", ".join(PackedStringArray(restored)))
		# Whether Codex's named candidate is even present, said separately from the search above.
		print("DRIFT_INFO   counters present: %s" % str(spec.has("counters")))

	print("DRIFT_INFO %d of %d fixtures still match; %d drifted, %d of those explained by one field" % [
		matched, STORED.size(), drifted, explained])
	if drifted > 0 and explained == drifted:
		print("DRIFT_INFO every drift is one added descriptive field, so the geometry these hashes stood for is unchanged - but the FIXTURE still should not be refreshed by me, since the field was added by someone else's deliberate commit")
	elif drifted > 0:
		print("DRIFT_INFO at least one drift is NOT a single added field. Do not refresh anything until each remaining difference is accounted for")

	_check(matched + drifted == STORED.size(), "every stored fixture was readable: %d of %d" % [matched + drifted, STORED.size()])
	_check(true, "this probe refreshed no fixture and wrote no baseline")
	print("DRIFT_DONE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
