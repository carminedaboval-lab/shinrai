extends RefCounted
## Household things found in Map 1's homes and shops (the loot slice near the spawn, 2026-12-16),
## added to the game's one item catalogue (extraction_loot_containers.gd ITEMS) in its own record
## shape, so the existing inventory screens, cargo cells, masses and art all know them.
##
## `household` marks them: the park's yellow backpacks and loot pools never roll them
## (extraction_loot_containers.gd allows_spawn), so the park's loot is exactly as before.
## Temporary game-balance masses and sale values, not measured asset properties. No brands.

const ITEMS := [
	{"id":"crowbar", "title":"Crowbar", "value":30, "mass_kg":1.60, "household":true, "world_spawn":false,
		"description":"750 mm steel wrecking bar, gooseneck claw and chisel end. Prises boards off, forces locks, lockers and safes, and can be swung at a zombie. Wears with every job: about 50 kills, or 50 boards, before it breaks."},
	{"id":"crowbar_repair_kit", "title":"Crowbar repair kit", "value":18, "mass_kg":0.45, "household":true, "world_spawn":false,
		"description":"A file, a wire brush and a strip of emery cloth in a roll. Dresses a worn crowbar's claw and edge: gives back 30 % of the wear it has taken, never more. A fresh crowbar is always better."},
	{"id":"torch", "title":"Torch", "value":8, "mass_kg":0.18, "household":true, "world_spawn":false,
		"description":"Small LED torch from a kitchen drawer or an emergency box."},
	{"id":"gloves_work_thin", "title":"Knitted work gloves", "value":4, "mass_kg":0.05, "household":true, "world_spawn":false,
		"description":"Grey cotton knit with a dipped palm. A little protection from splinters and glass."},
	{"id":"gloves_leather", "title":"Leather work gloves", "value":12, "mass_kg":0.18, "household":true, "world_spawn":false,
		"description":"Cowhide work gloves. Good against glass and splinters, and a surer grip on a bar."},
	{"id":"gloves_tactical", "title":"Tactical gloves", "value":20, "mass_kg":0.12, "household":true, "world_spawn":false,
		"description":"Black synthetic gloves with padded knuckles. The best protection, and a sure grip."},
	{"id":"gloves_winter", "title":"Winter gloves", "value":10, "mass_kg":0.14, "household":true, "world_spawn":false,
		"description":"Insulated navy gloves. Warm, some protection, a clumsier grip."},
	{"id":"adhesive_plasters", "title":"Plasters", "value":5, "mass_kg":0.02, "household":true, "world_spawn":false,
		"description":"A box of adhesive plasters. Stops a small cut bleeding."},
	{"id":"painkillers", "title":"Painkillers", "value":8, "mass_kg":0.03, "household":true, "world_spawn":false,
		"description":"A strip of paracetamol tablets."},
	{"id":"antiseptic", "title":"Antiseptic", "value":9, "mass_kg":0.12, "household":true, "world_spawn":false,
		"description":"A small bottle of antiseptic."},
	{"id":"bottled_tea", "title":"Bottled green tea", "value":4, "mass_kg":0.53, "household":true, "world_spawn":false,
		"description":"500 ml, sealed."},
	{"id":"canned_coffee", "title":"Canned coffee", "value":3, "mass_kg":0.21, "household":true, "world_spawn":false,
		"description":"185 g can, sealed."},
	{"id":"pack_rice", "title":"Packed rice", "value":5, "mass_kg":0.21, "household":true, "world_spawn":false,
		"description":"A microwave rice tray, eaten cold."},
	{"id":"cup_noodles", "title":"Cup noodles", "value":4, "mass_kg":0.08, "household":true, "world_spawn":false,
		"description":"Dry. Better with hot water."},
	{"id":"retort_curry", "title":"Retort curry", "value":5, "mass_kg":0.21, "household":true, "world_spawn":false,
		"description":"A foil pouch of curry."},
	{"id":"hardtack", "title":"Emergency biscuits", "value":6, "mass_kg":0.12, "household":true, "world_spawn":false,
		"description":"From a home emergency box: a five-year tin of biscuits."},
	{"id":"rice_crackers", "title":"Rice crackers", "value":3, "mass_kg":0.10, "household":true, "world_spawn":false,
		"description":"A sealed bag."},
]
