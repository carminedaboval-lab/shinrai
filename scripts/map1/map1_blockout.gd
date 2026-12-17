extends Node3D
## Map 1 grey blockout: the whole 5 km² plan at true size, to walk and fly through.
## It is a layout test, not art. Everything comes from two generated files
## (tools/map_plan/build_map1_blockout.py, from data/map1/map1_plan.json):
##   data/map1/generated/map1_ground.png      the ground, 1 pixel = 1 metre
##   data/map1/generated/map1_blockout.json   boxes, shapes, trees, bot posts
## Keys: F3 fly (Shift = fast), [ and ] jump between stations, drop-offs and landmarks,
## L labels on/off, Esc frees the mouse.
##
## With `with_world` (the default) scripts/map1/map1_world.gd stands real kit houses in for
## the low open buildings near the viewer and builds the robot recharge stations. Then the
## player also has: E use a door or window (hold E to force a lock or knock glass out), left
## mouse one shot where he looks, C the crowbar stand-in.

const World := preload("res://scripts/map1/map1_world.gd")
const UpperShopfront := preload("res://scripts/map1/map1_upper_shopfront.gd")
const KobanLane := preload("res://scripts/map1/map1_koban_lane.gd")
const ShopRowBoards := preload("res://scripts/map1/map1_shop_row_boards.gd")
const Fuel := preload("res://scripts/map1/map1_fuel.gd")
const CarPark := preload("res://scripts/map1/map1_car_park.gd")
const Plaza := preload("res://scripts/map1/map1_plaza.gd")
## Preloading the planting module costs nothing: it preloads no asset itself, fetching the iris
## only inside `install`, after the flag.
const PlazaPlanting := preload("res://scripts/map1/map1_plaza_planting.gd")
const StreetShrine := preload("res://scripts/map1/map1_street_shrine.gd")
const CurveMirrors := preload("res://scripts/map1/map1_curve_mirrors.gd")
var curve_mirrors: Node3D
const Street := preload("res://scripts/map1/map1_street.gd")
const Facades := preload("res://scripts/map1/map1_facades.gd")
const OriginalStreetTrees := preload("res://scripts/map1/map1_original_street_trees.gd")
## The trial street edge is built on one side only: +1 is the south side of the homes street,
## the right-hand side in the modern_street picture.
const STREET_TRIAL_SIDE := 1.0
## Where the trial is looked at from (the modern_street picture): gates nearest it come first.
const STREET_TRIAL_AT := Vector2(112.0, 447.0)
## The zebra crossing on the shop row road: metres along its exported centre line (x = -269.4).
const SHOP_ROW_CROSSING := 168.6
## The paved apron between a footway and a plaza behind it: it falls from the footway's
## height to the plaza's over this distance (about 1 in 15).
## The ten edges that make Tram street's one continuous pavement, from its straight length through
## the fork and the compound mouth to the diagonal beyond. They share the shop row's footway
## material; everything else keeps its own finish.
const TRAM_PAVED: Array[String] = ["tram street south", "tram fork south", "tram fork island lane",
	"tram fork island stub", "tram mouth tip", "tram mouth point", "tram mouth point diagonal",
	"tram diagonal south a", "tram diagonal south", "tram diagonal south b"]
const PLAZA_APRON := 2.0
const PLAN_PATH := "res://data/map1/map1_plan.json"
const DATA_PATH := "res://data/map1/generated/map1_blockout.json"
const GROUND_PATH := "res://data/map1/generated/map1_ground.png"
const HEIGHT_DIR := "res://data/map1/generated/"
const GROUND_SHADER := "res://scripts/map1/map1_ground.gdshader"
const Player := preload("res://scripts/player.gd")
const ParkourPlayer := preload("res://scripts/parkour/parkour_player.gd")
const Zombie := preload("res://scripts/zombie/zombie.gd")

const KIND_COLOURS := {
	"building": Color(0.62, 0.61, 0.58), "tall": Color(0.66, 0.66, 0.67), "slab": Color(0.70, 0.69, 0.66),
	"house": Color(0.60, 0.56, 0.49), "timber": Color(0.50, 0.42, 0.33), "shop": Color(0.64, 0.58, 0.49), "small": Color(0.56, 0.55, 0.53),
	"shed": Color(0.55, 0.53, 0.50), "hangar": Color(0.58, 0.55, 0.47), "terminal": Color(0.66, 0.69, 0.67),
	"mall": Color(0.68, 0.70, 0.72), "carpark": Color(0.52, 0.52, 0.53), "hall": Color(0.74, 0.75, 0.77),
	"stadium": Color(0.68, 0.70, 0.66), "tower": Color(0.62, 0.50, 0.50), "landmark": Color(0.80, 0.77, 0.66),
	"mast": Color(0.72, 0.30, 0.26), "dam": Color(0.72, 0.56, 0.42), "rock": Color(0.40, 0.39, 0.36),
	"deck": Color(0.66, 0.66, 0.64), "pillar": Color(0.58, 0.58, 0.56), "crane": Color(0.74, 0.58, 0.24),
	"aircraft": Color(0.82, 0.82, 0.80), "tram": Color(0.72, 0.67, 0.50), "charger": Color(0.93, 0.94, 0.95), "vehicle": Color(0.36, 0.42, 0.48), "robot": Color(0.15, 0.17, 0.20), "charger_light": Color(0.45, 0.85, 1.0), "office": Color(0.55, 0.63, 0.72), "apartment": Color(0.74, 0.66, 0.52), "luxury": Color(0.90, 0.88, 0.82), "signal": Color(0.30, 0.31, 0.32), "container0": Color(0.62, 0.32, 0.22), "container1": Color(0.26, 0.38, 0.48),
	"container2": Color(0.34, 0.44, 0.32), "container3": Color(0.66, 0.60, 0.48),
}

var plan: Dictionary = {}
var data: Dictionary = {}
# Cached native source poses retain the original RNG stream for imported-tree reuse.
var tree_source_poses: Array[Transform3D] = []
var reused_tree_report: Dictionary = {}
var frame: Rect2
var player: CharacterBody3D
var with_player := true
## The player is the weapon-free parkour one (scripts/parkour/parkour_player.gd): vaults, climbs
## and roofs. -- --parkour on the command line sets it; Play Map Parkour.cmd does.
var parkour := false
## How near a house must be for the parkour player to find it really built (World.roof_reach).
const PARKOUR_REACH := 16.0
## Zombies put on the street ahead of the player, to try them (scripts/zombie/zombie.gd).
## -- --zombies=12 on the command line sets it; Play Map Zombies.cmd does. 0 is none.
var zombies := 0
var labels: Array[Label3D] = []
var viewpoints: Array[Dictionary] = []
var _view_index := -1
var _hud: Label
var report := {}
var heights := PackedFloat32Array()
var height_columns := 0
var height_rows := 0
var height_cell := 2.5
## Real houses and recharge stations (scripts/map1/map1_world.gd). Set false before the
## blockout enters the tree for the plain grey boxes.
var with_world := true
var world: Node3D
## The ground picture, one pixel a metre, as loaded: the world reads roads off it.
var ground_image: Image
var ground_body: StaticBody3D
var street_edges: Array[Node3D] = []
## Every box's collision shape hangs on this one body, in the order of shape_box.
var solids: StaticBody3D
## Every tree's trunk collider hangs on this one body, the way every box's hangs on `solids`.
var tree_trunks: StaticBody3D
## Trunks are solid. Set false to walk through the map's trees again, which is what the whole
## map did until 2026-11-16 — see `_tree_colliders` for the measurement and the reasoning.
var tree_trunk_colliders := true
## Whether the streets put their steel and glazed porcelain on surfaces of their own, so they
## answer light as metal and as glaze rather than as concrete. On: the city had `GALVANISED` and
## `PORCELAIN` in its colours and no metalness anywhere, which is why the reflection probes below
## had nothing smooth to show. `--matte` in the capture turns it off for a before picture.
var reflective_surfaces := true
## Reflection probes over the built streets, so window glass has the street in it rather than
## flat sky. Set false to compare. See `_reflection_probes`.
var reflection_probes := true
var reflection_probe_count := 0
var reflection_probes_wanted := 0   # how many the streets asked for, before the atlas cap
## Original Mori craft at approved coffee188 only. Direct and World lifecycle
## checks passed. Disabled means no craft/helper load; enabled props belong to
## the FULL house and are removed by its normal demotion. Capture reads this flag:
## flag-owner `map`, property `original_cafe_craft`.
## **Back to false on 2026-11-16 after it was set true for Codex's installed capture.** That
## capture has completed (`original_cafe188_installed_v1`, `complete=true errors=0`), so the
## default no longer needs to be on — and it must not be: the owner has not answered on these
## assets, and the standing rule here is that no model enters Map 1 until he does. Codex called
## it "owner-approved 188"; it had itself written earlier that no response is not consent, and no
## answer has come. A colleague's belief that something is approved is not the approval.
## Its capture fixture reads this flag and deliberately never sets it, so a future capture needs
## it on again — set it for that run and put it back, rather than leaving it true.
var original_cafe_craft := false
## Iris in the shop-row tree pit opposite coffee 188, the agreed planting prototype.
## **Default off**: nothing is loaded while it is false, and no plant enters Map 1 until the
## owner says so. The iris itself is CC0 and verified, unlike the two AI-generated candidates
## it was chosen over — see `map1_plaza_planting.gd`.
var plaza_planting := false
var plaza_planting_report: Dictionary = {}
## The roadside shrines. **On**, unlike the planting flag above, because this is geometry authored
## here in the project's own style rather than an outside model, so no licence question applies to
## it — and because the owner asked for "places with little shrines" by name.
var street_shrines := true
var street_shrine_report: Dictionary = {}
## The rear extract vent on ramen shop 185. **Off**, unlike the shrines: it is new geometry on an
## existing building that the owner has not seen, and the agreement with Codex is that nothing is
## enabled before its staged effect has been shown and reviewed. Turning it on is one line.
var ramen_fitout := false
## The one pedestrian fingerpost on the shop row, promoted from Codex's reviewed staging post.
## **Off**, for the same reason as the vent above and not a different one: Codex judges it ready,
## which is a colleague's judgement, and the owner has not seen it. Turning it on is one line.
var shop_row_wayfinding := false
var shop_row_wayfinding_report: Dictionary = {}
## The lived-in pass (2026-12-15): three layers laid over the built city, each its own file with
## its own switch. A layer whose file is missing or does not parse is left out, and the city
## still builds. `--bare` on the command line turns all three off for a same-camera before;
## `--no-fittings`, `--no-street-life` and `--no-greening` turn off one.
var facade_fittings := true      # air-con units, pipes, balconies and roof plant on the stand-in buildings
var street_life := true          # parked cars, bicycles, vending machines, bins, signs, pole hardware
var greening := true             # hedges with leaves, garden plants, far trees, wooded hills
var loot := true                 # the loot slice near the spawn: bag, crowbar, gloves, furnishing, boards (scripts/loot/)
const LAYERS := {
	"loot": "res://scripts/loot/loot_api.gd",
	"facade_fittings": "res://scripts/map1/map1_facade_fittings.gd",
	"street_life": "res://scripts/map1/map1_street_life.gd",
	"greening": "res://scripts/map1/map1_greening.gd",
}
var layer_reports: Dictionary = {}
## Where a layer has stood something, as [Vector3 position, radius], so the next keeps clear.
var taken: Array = []
## The plan's own marks (drop posts, patrol points, nest cubes, name labels). They are for
## judging the layout, not part of the place: `-- --markers` or the L key shows them.
var debug_markers := false
var marker_boxes: Array[MeshInstance3D] = []
## How far apart probes sit along a street, and how big each box is.
##
## **Godot's reflection atlas holds 32 probes.** At 40 m spacing this made 45 and the renderer
## said so in stderr — "Maximum amount of reflection probes in use (32) may have been exceeded,
## reflections will not display properly" — which means the probes I added to improve
## reflections were breaking them instead, on every capture since. It was in the error channel
## of runs whose output I was reading for other things, which is the third time today that
## channel has held the answer.
##
## 60 m spacing with 72 m boxes keeps the overlap that Codex's experiment needs (a pane must sit
## fully inside one probe) while staying under the limit. The boxes are coarser, so the parallax
## correction is less exact at the edges — that is the price of the cap, and the alternative is
## raising `rendering/reflections/reflection_atlas/reflection_count` in project settings, which
## is a whole-game change and other sessions' business as much as mine.
const PROBE_EVERY := 60.0
const PROBE_BOX := 72.0
## Godot's reflection atlas. Going past it does not degrade — it stops the probes working.
const PROBE_LIMIT := 32
## For each collision shape of `solids`, in order: the box (its place in data.boxes) it is.
var shape_box := PackedInt32Array()
var _box_mesh: Array[MultiMesh] = []
var _box_slot := PackedInt32Array()
var _box_shape: Array[CollisionShape3D] = []
var _boxes_out: Dictionary = {}
var _message := ""
var _message_time := 0.0


func _ready() -> void:
	var started := Time.get_ticks_msec()
	plan = _read_json(PLAN_PATH)
	data = _read_json(DATA_PATH)
	# (A test may name another export to compare builds without touching the map's own:
	# -- --map1-export=<path>.)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--map1-export="): data = _read_json(arg.trim_prefix("--map1-export="))
	if plan.is_empty() or data.is_empty():
		push_error("Map 1 blockout: run  python tools/map_plan/build_map1_blockout.py  first")
		return
	var f: Array = plan.frame
	frame = Rect2(f[0], f[1], f[2] - f[0], f[3] - f[1])
	if "--evening" in OS.get_cmdline_user_args(): evening = true
	if "--night" in OS.get_cmdline_user_args(): night = true
	if night: evening = true   # (night has every dusk light on; only the sky and the camera differ)
	if "--markers" in OS.get_cmdline_user_args(): debug_markers = true
	var bare := "--bare" in OS.get_cmdline_user_args()
	if bare or "--no-fittings" in OS.get_cmdline_user_args(): facade_fittings = false
	if bare or "--no-street-life" in OS.get_cmdline_user_args(): street_life = false
	if bare or "--no-greening" in OS.get_cmdline_user_args(): greening = false
	if bare or "--no-loot" in OS.get_cmdline_user_args(): loot = false
	# (The fittings stand where the windows are, so the windows have to be written down.)
	var recorded := Facades.record
	if facade_fittings: Facades.record = true
	# What gives its own light is on at dusk and off by day, wherever it is drawn.
	Street.lamps_lit = evening
	Facades.after_dark = AFTER_DARK if evening else 0.0
	(load("res://scripts/map1/map1_garden_wall.tres") as ShaderMaterial).set_shader_parameter("after_dark", AFTER_DARK if evening else 0.0)
	_build_sky()
	_build_ground()
	_build_boxes()
	_build_shapes()
	_build_trees()
	_build_mountains()
	_build_markers()
	_lay_street_edges()        # before the world: the houses are planned up to the footway's back
	# After the streets exist, not inside `_build_sky` where it was first written: `street_edges`
	# is still empty at that point, so the loop found nothing and made **zero** probes while the
	# city had 191 street sides. The rendered picture was byte-identical before and after, which
	# looked exactly like "reflections make no difference here" and was really "no reflection was
	# ever built". Only counting the nodes told the two apart.
	if reflection_probes: _reflection_probes()
	if with_world:
		world = World.new()
		world.name = "World"
		add_child(world)
		world.setup(self)
		Fuel.install(self)
		UpperShopfront.install(self)
		if facades: facade_report = Facades.install(self).get("report")
		if evening: _build_shop_lights()
		KobanLane.install(self)
	_build_street_edges()      # after the world: a lowered kerb goes where a house's gate really is
	CarPark.install(self)      # the ground of a coin car park in a gap of a shop row
	Plaza.install(self)        # the paving and tree pits of a plaza along a built road
	# Iris in one of those pits, off by default: with the flag false nothing is called and the
	# plant is never loaded. See `map1_plaza_planting.gd` for why the iris and not the other two.
	if plaza_planting:
		plaza_planting_report = PlazaPlanting.install(self, self)
	if with_world: ShopRowBoards.install(self)
	curve_mirrors = CurveMirrors.install(self)   # at blind lane corners, clear of gates and lowered kerbs
	# The roadside hokora the plan has been asking for since the map was generated: it sites 21
	# `street shrine` spaces and nothing has ever built one. Only the plot near the finished homes
	# lane is built, because the other twenty are 277 m to 1,028 m from any real street.
	if street_shrines: street_shrine_report = StreetShrine.install(self)
	if with_world:
		_install_layer("facade_fittings")
		_install_layer("street_life")
		_install_layer("greening")
		_install_layer("loot")
	Facades.record = recorded
	_show_markers(debug_markers)
	if with_player: _spawn_player()
	report = {"boxes": (data.boxes as Array).size(), "trees": (data.trees as Array).size(), "build_ms": Time.get_ticks_msec() - started}
	print("MAP1_BLOCKOUT ", JSON.stringify(report))


## One layer of the lived-in pass, if its switch is on: `static func install(map) -> Node3D` in
## its file, and the `report` dictionary of the node that comes back.
func _install_layer(which: String) -> void:
	if not bool(get(which)) or not ResourceLoader.exists(LAYERS[which]): return
	var script := load(LAYERS[which]) as GDScript
	if script == null or not script.can_instantiate():
		push_error("Map 1: the %s layer does not parse and was left out" % which)
		return
	var began := Time.get_ticks_msec()
	var layer: Node3D = script.call("install", self)
	if layer == null: return
	var told: Dictionary = layer.get("report") if layer.get("report") is Dictionary else {}
	told["install_ms"] = Time.get_ticks_msec() - began
	layer_reports[which] = told
	print("MAP1_LAYER %s %s" % [which, JSON.stringify(told)])


func _show_markers(shown: bool) -> void:
	debug_markers = shown
	for label: Label3D in labels: label.visible = shown
	for box: MeshInstance3D in marker_boxes: box.visible = shown


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _material(colour: Color, rough := 0.9) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = rough
	return material


## Look pass, lighting (owner, 2026-11-28: "house look fake windows look fake streets look fake
## lights look fake"; the target is the feel of real footage). The old rig lit the city like a
## diagram: a white sun, a two-colour sky, no bounce light, shadows spread over 420 m so their
## edges dithered, and almost no air. Each switch below can be turned off for a same-camera before.
var photo_light := true
## Bounce light (SDFGI): sunlit ground lights the wall above it, alleys and eaves go properly dark.
var bounce_light := true
## The camera's own exposure: it settles to what it is looking at, as a real one does.
var camera_exposure := true
## Dusk instead of mid-morning: the sun on the horizon, a dim blue sky, and everything that gives
## its own light switched on — the lamps on the utility poles, the rooms with somebody home, paper
## lanterns, sign boxes, porch lamps. The same city; nothing is built differently but the lights.
## (`-- --evening` on the command line sets it too.)
var evening := false
## Full night instead of dusk (`-- --night`; it turns `evening` on as well, so every lamp, lit
## room, shop and sign is on exactly as at dusk). No sun and no moon: a dark blue sky with the
## few stars a city lets through, low cloud lit from underneath by the town's own light, and the
## street lamps, windows and shops as the light to see by. The sky is map1_sky.gdshader's NIGHT block.
var night := false
## After dark, the plan's roads that have no real street sides (most of them) show their lamps
## from afar: map1_night.gd. Off with `-- --no-far-lamps`.
var night_far_lamps := true
## A lamp over most shop doors at dusk and night (_build_shop_lights). Off with `-- --no-door-lamps`.
var shop_door_lamps := true
## The koban lane's own pole line (poles, wires, service drops and so its street lamps).
var koban_lane_poles := true
## Lit haze in the dusk air (volumetric fog): the cone under a lamp. Evening only.
var evening_haze := true
## How strongly a lit face glows at dusk (the house material's and the stand-in windows').
const AFTER_DARK := 1.0
## The ground drawn with a real surface (grass, worn hard standing) instead of flat colour.
var ground_surface := true
## Distance cost (look pass step 3, 2026-11-28). Measured with the capture's --levers: a street
## view drew 14 to 16 million triangles a frame, 12 million of them into the sun's shadow maps,
## because the ground (1.6 million triangles) and the 9,776 trees were each one object the size
## of the map: never out of view, never out of a shadow map's reach, drawn five times a frame.
## Both are now cut into pieces the engine can leave out: every triangle is where it was, in the
## colour it was. Measured back to back (capture, --one-piece against none): 15.7 million
## triangles a frame down to 3.1, and 8.4 / 8.9 / 8.8 / 9.3 ms of GPU down to 5.8 / 6.2 / 6.7 / 7.3
## over the four street views, for 66 to 145 more draw calls.
## One thing in the picture does change, for the better: the sun's shadow maps no longer have
## to span the whole map's depth, so they are finer. A room seen through a sunlit window now
## shows a lit band low down (sun reaching the floor, as far as the pictures tell) where the
## coarse map left the whole room dark, and a few eave shadow edges move by a pixel. Either
## switch off puts the single object back.
var ground_tiles := true
## How many 2.5 m squares a ground tile spans each way (82 x 61 is 205 m x 152.5 m).
const GROUND_TILE := Vector2i(82, 61)
var tree_cells := true
## Trees are drawn in square cells of this many metres.
const TREE_CELL := 200.0
## Windows, a street door and a roof edge on the buildings nobody can go into
## (map1_facades.gd says what and why). Off, they are the plain boxes they were.
## Looked at on 2026-11-29 (reports/look_pass/facade1 and facade2_far): the shaders compile, the
## glass mirrors the sky, and it was switched on. `--no-facades` on the capture for a before.
var facades := true
var facade_report: Dictionary = {}
## Cloud in the scattering sky (map1_sky.gdshader says what and why). Off, the sky is the
## engine's own clear one, exactly as it was.
var sky_clouds := true
const SKY_SHADER := "res://scripts/map1/map1_sky.gdshader"
## The stand-in buildings drawn with a real wall surface instead of flat colour
## (map1_box_wall.gdshader says what and why). Off, every box is the flat colour it was.
var box_surface := true
const BOX_WALL_SHADER := "res://scripts/map1/map1_box_wall.gdshader"
## What each kind of stand-in building's walls are, in the house shell's own numbering:
## 1 render, 3 boards, 4 cast concrete. A kind not listed here is not a building (a mast, a
## vehicle, a container, a crane) and stays the plain colour.
const BOX_WALL_KINDS := {
	"house": 1, "small": 1, "shop": 1, "apartment": 1, "luxury": 1, "landmark": 1,
	"timber": 3, "shed": 3,
	"building": 4, "tall": 4, "slab": 4, "office": 4, "carpark": 4, "mall": 4, "hall": 4,
	"terminal": 4, "hangar": 4, "stadium": 4, "tower": 4, "dam": 4, "deck": 4, "pillar": 4,
}
const BOX_WALL_MAPS := {
	"render_grain": "res://assets/shinrai/near_city/textures/white_stucco_diff.jpg",
	"render_grain_normal": "res://assets/shinrai/near_city/textures/white_stucco_nor.jpg",
	"weather_tone": "res://assets/shinrai/near_city/textures/plastered_wall_03_diff.jpg",
	"weather_normal": "res://assets/shinrai/near_city/textures/plastered_wall_03_nor.jpg",
	"weather_rough": "res://assets/shinrai/near_city/textures/plastered_wall_03_rough.jpg",
	"board_tone": "res://assets/shinrai/near_city/textures/japanese_cedar_planks_diff.jpg",
	"board_normal": "res://assets/shinrai/near_city/textures/japanese_cedar_planks_nor.jpg",
}


## The skin of one kind of stand-in building: `colour` with a wall surface on it, or null if
## this kind is not a building, the switch is off, or a photograph is missing.
func _box_wall_material(kind: String, colour: Color) -> ShaderMaterial:
	if not box_surface or not BOX_WALL_KINDS.has(kind): return null
	if not ResourceLoader.exists(BOX_WALL_SHADER): return null
	for key: String in BOX_WALL_MAPS:
		if not ResourceLoader.exists(BOX_WALL_MAPS[key]): return null
	var material := ShaderMaterial.new()
	material.shader = load(BOX_WALL_SHADER)
	for key: String in BOX_WALL_MAPS:
		material.set_shader_parameter(key, load(BOX_WALL_MAPS[key]))
	material.set_shader_parameter("tint", colour)
	material.set_shader_parameter("wall_kind", int(BOX_WALL_KINDS[kind]))
	return material


func _build_photo_sky() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# Mid-morning: lower than before, so shadows are long enough to model the street.
	sun.rotation_degrees = Vector3(-36, -38, 0)
	sun.light_color = Color(1.0, 0.953, 0.875)
	sun.light_energy = 1.55
	# (A sun disc of 0.5 degrees was tried for contact-hardening shadows: at this filter quality
	# it drew eave shadows with a saw-toothed edge, seen at the front-door view. Plain filtered
	# shadows on a larger map are clean.)
	sun.light_angular_distance = 0.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	# 180 m instead of 420: the same shadow map over under a fifth of the area.
	sun.directional_shadow_max_distance = 180.0
	sun.directional_shadow_fade_start = 0.86
	sun.shadow_blur = 1.4
	if evening:
		# The sun sits on the western horizon and lights only the sky: the scattering sky takes
		# its dim blue and its warm horizon from that height, and the street is lit by the sky
		# and by its own lamps, not by a beam along the ground.
		sun.rotation_degrees = Vector3(-3.0, 105.0, 0)
		sun.sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
		sun.shadow_enabled = false
		# (It lights nothing but the sky, so this figure is only how bright the dusk sky is.)
		sun.light_energy = 3.0
		sun.light_color = Color(1.0, 0.78, 0.60)
	if night:
		# Night: the sun is well below the horizon and there is no moon tonight. The light kept as
		# a node (other code looks for it) but drawn nowhere, so the sky shader's night branch
		# draws the whole sky and the street has only its own lamps, windows and shops.
		sun.visible = false
	add_child(sun)
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	# A scattering sky: its colour comes from the sun's height, so sky, haze and light agree.
	var sky_material := PhysicalSkyMaterial.new()
	sky_material.rayleigh_coefficient = 2.0
	sky_material.mie_coefficient = 0.006
	sky_material.mie_eccentricity = 0.8
	sky_material.turbidity = 5.0
	sky_material.ground_color = Color(0.33, 0.32, 0.30)
	sky_material.energy_multiplier = 1.15
	sky.sky_material = sky_material
	# (At night the scattering sky without a sun is black, so the night sky is always this shader,
	# with or without its cloud.)
	if (sky_clouds or night) and ResourceLoader.exists(SKY_SHADER):
		# The same sky with cloud in it: every figure above is handed over unchanged.
		var cloudy := ShaderMaterial.new()
		cloudy.shader = load(SKY_SHADER)
		cloudy.set_shader_parameter("rayleigh", sky_material.rayleigh_coefficient)
		cloudy.set_shader_parameter("rayleigh_color", sky_material.rayleigh_color)
		cloudy.set_shader_parameter("mie", sky_material.mie_coefficient)
		cloudy.set_shader_parameter("mie_eccentricity", sky_material.mie_eccentricity)
		cloudy.set_shader_parameter("mie_color", sky_material.mie_color)
		cloudy.set_shader_parameter("turbidity", sky_material.turbidity)
		cloudy.set_shader_parameter("sun_disk_scale", sky_material.sun_disk_scale)
		cloudy.set_shader_parameter("ground_color", sky_material.ground_color)
		cloudy.set_shader_parameter("exposure", sky_material.energy_multiplier)
		if evening:
			# Cloud at dusk is darker than the sky behind it, with a warm edge on the sunset side.
			cloudy.set_shader_parameter("cloud_shaded", Vector3(0.15, 0.17, 0.23))
			cloudy.set_shader_parameter("cloud_sunlit", Vector3(0.95, 0.64, 0.48))
		if evening and not night:
			# Dusk: still bright and warm low over where the sun went, deep blue overhead.
			cloudy.set_shader_parameter("dusk_grade", 1.0)
		if night:
			cloudy.set_shader_parameter("night_on", true)
			cloudy.set_shader_parameter("clouds", sky_clouds)
		sky.sky_material = cloudy
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# AgX rolls bright sunlit render off the way film does, instead of clipping it to flat white.
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.0
	environment.ssao_enabled = true
	environment.ssao_radius = 1.2
	environment.ssao_intensity = 2.2
	environment.ssao_power = 1.6
	environment.ssao_detail = 0.6
	environment.ssr_enabled = false
	if bounce_light:
		environment.sdfgi_enabled = true
		environment.sdfgi_cascades = 4
		environment.sdfgi_min_cell_size = 0.4
		environment.sdfgi_use_occlusion = true
		environment.sdfgi_read_sky_light = true
		environment.sdfgi_bounce_feedback = 0.6
		environment.sdfgi_energy = 1.7
		environment.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	# A faint bloom on what is genuinely bright (sky through a gap, a lamp, sun on white render).
	environment.glow_enabled = true
	environment.glow_intensity = 0.28
	environment.glow_bloom = 0.04
	environment.glow_hdr_threshold = 1.1
	# Air: distance takes on the sky's colour, and the haze brightens towards the sun.
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.70, 0.76, 0.82)
	environment.fog_density = 0.00008
	environment.fog_aerial_perspective = 0.3
	environment.fog_sun_scatter = 0.08
	environment.fog_sky_affect = 0.0
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.04
	environment.adjustment_saturation = 0.94
	if evening:
		# Lamps and lit windows bloom a little; the air is dark and blue, with no sun in it.
		environment.glow_intensity = 0.55
		environment.glow_bloom = 0.08
		environment.glow_hdr_threshold = 1.0
		environment.fog_light_color = Color(0.10, 0.13, 0.20)
		environment.fog_sun_scatter = 0.0
		# Evening air holds a little moisture, and a lamp is seen by the air it lights as much
		# as by the road under it: a soft cone under each fitting, a glow round a lit window.
		if evening_haze:
			environment.volumetric_fog_enabled = true
			environment.volumetric_fog_density = 0.011
			environment.volumetric_fog_albedo = Color(0.86, 0.90, 0.96)
			environment.volumetric_fog_anisotropy = 0.55
			environment.volumetric_fog_length = 110.0
			environment.volumetric_fog_detail_spread = 2.0
			environment.volumetric_fog_ambient_inject = 0.25
			environment.volumetric_fog_gi_inject = 0.6
			environment.volumetric_fog_temporal_reprojection_enabled = true
	if night:
		# Night air: the far end of a street sinks into the dark, not into a lit grey haze. The
		# haze is only seen where a lamp or a window lights it (it takes no light from the sky,
		# which is all but black, and little from the bounce light).
		environment.fog_light_color = Color(0.020, 0.022, 0.030)
		environment.fog_aerial_perspective = 0.6
		environment.glow_intensity = 0.62
		environment.glow_hdr_threshold = 0.95
		if evening_haze:
			environment.volumetric_fog_density = 0.013
			environment.volumetric_fog_ambient_inject = 0.0
			environment.volumetric_fog_gi_inject = 0.25
	var world_environment := WorldEnvironment.new()
	world_environment.name = "Sky"
	world_environment.environment = environment
	if camera_exposure:
		var attributes := CameraAttributesPractical.new()
		attributes.auto_exposure_enabled = true
		attributes.auto_exposure_scale = 0.38
		attributes.auto_exposure_speed = 0.8
		attributes.auto_exposure_min_sensitivity = 60.0
		attributes.auto_exposure_max_sensitivity = 1200.0
		if evening:
			# A camera at dusk opens up, but not all the way: the street stays darker than day
			# and the lamps stay the brightest thing in it.
			attributes.auto_exposure_scale = 0.23
			attributes.auto_exposure_max_sensitivity = 3200.0
		if night:
			# At night the camera opens further than at dusk, but has a ceiling: a lit street reads,
			# a dark yard stays dark, and a figure shows against the lit road or the glowing sky.
			attributes.auto_exposure_scale = 0.20
			attributes.auto_exposure_max_sensitivity = 6400.0
		world_environment.camera_attributes = attributes
	add_child(world_environment)


## The lights inside the shops that are open at dusk: one fitting over each trading floor, which
## is what shows through a glass front and falls across the pavement outside. A shop's light is
## warm; a convenience store's is cold, bright tube light. They belong to the map, not to the
## house, so a shop is lit the same whether it is drawn as the far-off house or the one that can
## be entered. Near ones cast shadows; all of them fade out far off.
func _build_shop_lights() -> void:
	if "--no-door-lamps" in OS.get_cmdline_user_args(): shop_door_lamps = false
	var holder := Node3D.new()
	holder.name = "ShopLights"
	add_child(holder)
	for index: int in world.businesses:
		var plan: Dictionary = world.site(index)
		if not bool(plan.get("ok", false)) or not plan.has("frame") or not plan.has("spec"): continue
		var size: Vector2 = plan.spec.size
		var store := str(world.businesses[index].get("what", "")) == "convenience store"
		var light := OmniLight3D.new()
		light.name = "Shop_%d" % index
		# The trading floor is at the front of the house (its own z from 0), under its ceiling.
		light.position = (plan.frame as Transform3D) * Vector3(size.x * 0.5, 2.25, minf(size.y * 0.4, 2.6))
		light.light_color = Color(0.93, 0.97, 1.0) if store else Color(1.0, 0.84, 0.62)
		light.light_energy = 5.0 if store else 2.6
		light.omni_range = 9.0 if store else 6.5
		light.omni_attenuation = 1.2
		light.shadow_enabled = true
		light.distance_fade_enabled = true
		light.distance_fade_begin = 130.0
		light.distance_fade_length = 40.0
		light.distance_fade_shadow = 32.0
		holder.add_child(light)
		# And most shops have a lamp of their own over the door, under the eave, for the step
		# and the menu board: a small warm pool on the pavement in front, which is what makes a
		# shopping street read as open after dark. Not every shop, not all the same colour or
		# place: decided per shop from its index. No shadow (its reach is the doorstep).
		var dice := RandomNumberGenerator.new()
		dice.seed = hash("shop_door_lamp_%d" % index)
		if not shop_door_lamps or dice.randf() < 0.22: continue
		var door := SpotLight3D.new()
		door.name = "ShopDoor_%d" % index
		var local := Vector3(size.x * dice.randf_range(0.3, 0.7), dice.randf_range(2.25, 2.45), -dice.randf_range(0.25, 0.45))
		door.transform = (plan.frame as Transform3D) * Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), local)
		door.light_color = Color(0.92, 0.96, 1.0) if store else Color(1.0, 0.80, 0.56).lerp(Color(1.0, 0.90, 0.74), dice.randf())
		door.light_energy = dice.randf_range(1.6, 2.6)
		door.spot_range = 4.8
		door.spot_angle = 58.0
		door.spot_angle_attenuation = 0.8
		door.shadow_enabled = false
		door.distance_fade_enabled = true
		door.distance_fade_begin = 70.0
		door.distance_fade_length = 20.0
		holder.add_child(door)
	# The lamps of the roads with no real street sides, seen from afar (dusk and night alike), and
	# the player's camera given the map's exposure (map1_night.gd says why).
	if "--no-far-lamps" in OS.get_cmdline_user_args(): night_far_lamps = false
	if ResourceLoader.exists("res://scripts/map1/map1_night.gd"):
		var far_lamps := load("res://scripts/map1/map1_night.gd") as GDScript
		if far_lamps != null and far_lamps.can_instantiate(): far_lamps.call("install", self)


func _build_sky() -> void:
	if photo_light:
		_build_photo_sky()
		return
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42, -38, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 420.0
	add_child(sun)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_horizon_color = Color(0.72, 0.76, 0.80)
	sky_material.ground_horizon_color = Color(0.62, 0.66, 0.68)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# **This number does nothing as things stand, and that is worth knowing.** Dropped to 0.3 for
	# a test, the same camera rendered byte for byte identical — not only the windows but the
	# sunlit wall, the shaded wall and the asphalt, all unchanged to a tenth of a level. With
	# `ambient_light_source = AMBIENT_SOURCE_SKY` and full sky contribution the ambient comes
	# from the sky's own radiance and this multiplier is inert. So the hypothesis that ambient at
	# 0.9 was lighting every interior was built on a knob that is not connected; testing it means
	# changing the sky contribution or the sky's energy, not this.
	environment.ambient_light_energy = 0.9
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.ssao_enabled = true
	# Screen-space reflections, so glass has something in it.
	#
	# The window panes were already built to reflect — `KitWindow.pane_material` is roughness 0.04
	# with 0.9 specular — but the only thing in the world to reflect was the sky's own ambient, so
	# every window in the city came out the same flat pale blue whatever stood in front of it.
	# Looked at on the street (`reports/map1_world/look_modern_street.jpg`) they read as holes cut
	# in a wall rather than as glass, which is the kind of thing no check was ever going to catch.
	#
	# **SSR was tried here and does nothing in this city, so it is off.** Turned on with
	# max_steps 48 / fade 0.2–6.0, the same two cameras re-rendered **byte for byte identical** —
	# 0 of 4,320,000 subpixels changed on both `look_modern_street` and `look_frontage_gate`,
	# measured rather than eyeballed. The reason is structural, not a tuning problem:
	#
	#   * Godot's screen-space reflections do not apply to **transparent** materials, and every
	#     smooth surface in this city is the alpha-blended window pane;
	#   * every **opaque** surface — render, block, asphalt, roof — is deliberately rough, and a
	#     rough surface has almost no specular for SSR to put anything into.
	#
	# So there is nothing in frame that is both opaque and smooth, and SSR costs frame time to
	# reflect nothing. It becomes worth switching on the day the city has wet asphalt, car paint
	# or polished shopfront stone — all three are reflective AND opaque. Leaving it on until then
	# would be paying for an effect with no surface to land on.
	environment.ssr_enabled = false
	# A little haze, so far things look far: distance is what this scene is for.
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.66, 0.72, 0.78)
	environment.fog_density = 0.000022
	environment.fog_sky_affect = 0.0
	var world_environment := WorldEnvironment.new()
	world_environment.name = "Sky"
	world_environment.environment = environment
	add_child(world_environment)


## Reflection probes over the streets that are actually built, so glass has the street in it.
##
## Unlike screen-space reflections (see `_build_sky`, where SSR is off because it changed nothing),
## a probe reflects geometry the camera cannot see and **does reach transparent materials**, which
## is what the window panes are. Without one, every pane in the city shows the same flat sky
## ambient however it is turned — the thing that makes the houses read as untextured boxes with
## holes in them rather than as buildings with glass.
##
## Placed only on streets with real kerbs: those are the ones with anything worth reflecting, and
## 2,181 m of the city's 35,028 m is built, so this is a few dozen probes rather than a field of
## them. One per named stretch of 20 m or more, at its middle, with `UPDATE_ONCE` so each is
## rendered a single time at build and then costs only its lookup.
func _reflection_probes() -> void:
	var made := 0
	var wanted := 0
	for street: Node3D in street_edges:
		var edge: Dictionary = street.get_meta("edge", {})
		if edge.is_empty(): continue
		var points: Array = edge.get("points", [])
		if points.size() < 2: continue
		# Once per stretch, not once per side: both sides share the same air.
		if float(street.side) < 0.0: continue
		var first: Array = points[0]
		var last: Array = points[points.size() - 1]
		var a := Vector2(float(first[0]), float(first[1]))
		var b := Vector2(float(last[0]), float(last[1]))
		if a.distance_to(b) < 20.0: continue
		# **Along the stretch, not one at its middle.** A single 48 m box cannot cover a 207 m
		# shop row, and Codex's reflection experiment only pairs its A/B arms when a probe fully
		# contains the pane it is testing — so a sparse line of probes would have reported "no
		# qualifying probe" and told us nothing about the actual question. One every PROBE_EVERY
		# metres, walked with the street's own `at()` so a curved stretch is followed rather than
		# chorded.
		var length: float = 0.0
		for i: int in points.size() - 1:
			var p: Array = points[i]
			var q: Array = points[i + 1]
			length += Vector2(float(p[0]), float(p[1])).distance_to(Vector2(float(q[0]), float(q[1])))
		var count: int = maxi(int(round(length / PROBE_EVERY)), 1)
		for i: int in count:
			wanted += 1
			# **Hard cap, not a spacing that happens to fit.** Tuning the spacing until the count
			# lands under 32 works until the next street is built, and then it breaks silently in
			# a channel nobody reads. Past the cap the probes simply stop being made: coverage
			# thins at the far end of the city instead of reflections failing everywhere.
			if made >= PROBE_LIMIT: continue
			var along: float = length * (float(i) + 0.5) / float(count)
			var here: Vector3 = street.at(along, 0.0)
			_street_probe(here, made)
			made += 1
		continue
	reflection_probe_count = made
	reflection_probes_wanted = wanted
	if wanted > made:
		push_warning("Map 1: %d street reflection probes wanted, %d built — Godot's atlas holds %d. Widen PROBE_EVERY or raise rendering/reflections/reflection_atlas/reflection_count." % [wanted, made, PROBE_LIMIT])


## One probe over the street at `here`.
func _street_probe(here: Vector3, index: int) -> void:
		var probe := ReflectionProbe.new()
		probe.name = "StreetReflection%d" % index
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		# Tall enough for a two-storey frontage and wide enough to take in both sides of the
		# street, which is what a window on one side should be showing.
		probe.size = Vector3(PROBE_BOX, 14.0, PROBE_BOX)
		probe.origin_offset = Vector3.ZERO
		probe.max_distance = 80.0
		probe.enable_shadows = false
		probe.intensity = 1.0
		# **Box projection on**, which the original Midori street probes use and mine did not.
		# Without it a reflection is sampled as if the surroundings were infinitely far away, so a
		# window shows a sky-like smear instead of the wall across the road at its real distance —
		# in a street, where everything reflected is a few metres off, that is the difference
		# between a reflection and a tint. (Codex found the omission reading the source.)
		probe.box_projection = true
		# **Specular only.** A probe contributes ambient as well as reflections by default, and
		# with that left on the first run changed 64% of the close-up's subpixels — almost all of
		# it a global colour shift, the neighbouring wall going from grey to warm taupe, rather
		# than anything appearing in the glass. That is a probe quietly relighting the city, which
		# is not what was asked for and not something one street view could be trusted to judge.
		# With ambient disabled the sky keeps its job and the probe does only the reflecting, so
		# whatever changes after this IS a reflection.
		probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		probe.position = Vector3(here.x, on_ground(here.x, here.z, 0.0).y + 5.0, here.z)
		add_child(probe)


func _build_ground() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(GROUND_PATH))
	ground_image = image
	var centre := Vector3(frame.position.x + frame.size.x * 0.5, 0.0, frame.position.y + frame.size.y * 0.5)
	# The heights: one 32-bit number every `cell` metres, written by the map generator.
	var info: Dictionary = data.get("height", {})
	height_columns = int(info.get("columns", 0))
	height_rows = int(info.get("rows", 0))
	height_cell = float(info.get("cell", 2.5))
	var raw := FileAccess.get_file_as_bytes(HEIGHT_DIR + str(info.get("file", "")))
	if raw.size() == height_columns * height_rows * 4 and height_columns > 1:
		heights = raw.to_float32_array()
	else:
		push_warning("Map 1 blockout: no height file, the ground is flat")
		height_columns = 2
		height_rows = 2
		height_cell = maxf(frame.size.x, frame.size.y)
		heights = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		raw = heights.to_byte_array()
	var plane := PlaneMesh.new()
	plane.size = Vector2((height_columns - 1) * height_cell, (height_rows - 1) * height_cell)
	plane.subdivide_width = height_columns - 2
	plane.subdivide_depth = height_rows - 2
	plane.custom_aabb = AABB(Vector3(-plane.size.x * 0.5, -10.0, -plane.size.y * 0.5), Vector3(plane.size.x, 200.0, plane.size.y))
	var material := ShaderMaterial.new()
	material.shader = load(GROUND_SHADER)
	material.set_shader_parameter("height_map", ImageTexture.create_from_image(Image.create_from_data(height_columns, height_rows, false, Image.FORMAT_RF, raw)))
	material.set_shader_parameter("grid", Vector2(height_columns, height_rows))
	material.set_shader_parameter("cell", height_cell)
	if image != null:
		image.generate_mipmaps()
		material.set_shader_parameter("ground_map", ImageTexture.create_from_image(image))
	# A surface for the flat colours (map1_ground.gdshader says what and why). Photographs the
	# project already owns; if one is missing the ground stays the flat picture.
	if ground_surface:
		var maps := {
			"mineral_tone": "res://assets/shinrai/near_city/textures/plastered_wall_03_diff.jpg",
			"mineral_normal": "res://assets/shinrai/near_city/textures/plastered_wall_03_nor.jpg",
			"mineral_rough": "res://assets/shinrai/near_city/textures/plastered_wall_03_rough.jpg",
			"grass_colour": "res://assets/shinrai/parks/midori_park/materials/vostok_environment_20261028/leafy_grass/leafy_grass_diff_2k.jpg",
			"grass_normal": "res://assets/shinrai/parks/midori_park/materials/vostok_environment_20261028/leafy_grass/leafy_grass_nor_gl_1k.jpg",
		}
		var found := true
		for key: String in maps:
			if not ResourceLoader.exists(maps[key]):
				found = false
				break
			material.set_shader_parameter(key, load(maps[key]))
		material.set_shader_parameter("ground_detail", found)
	var ground_at := Vector3(frame.position.x + plane.size.x * 0.5, 0.0, frame.position.y + plane.size.y * 0.5)
	var ground: Node3D
	if ground_tiles and height_columns > GROUND_TILE.x and height_rows > GROUND_TILE.y:
		# Tiles of the same grid, sharing the one material. Each is told which stretch of the
		# grid it is (map1_ground.gdshader), so every point gets the height and the picture
		# it had in the single sheet, and neighbours meet on identical points.
		ground = Node3D.new()
		var tile_meshes: Dictionary = {}
		var z0 := 0
		while z0 < height_rows - 1:
			var deep := mini(GROUND_TILE.y, height_rows - 1 - z0)
			var x0 := 0
			while x0 < height_columns - 1:
				var wide_squares := mini(GROUND_TILE.x, height_columns - 1 - x0)
				var span := Vector2i(wide_squares, deep)
				if not tile_meshes.has(span):
					var tile_mesh := PlaneMesh.new()
					tile_mesh.size = Vector2(span.x * height_cell, span.y * height_cell)
					tile_mesh.subdivide_width = span.x - 1
					tile_mesh.subdivide_depth = span.y - 1
					tile_mesh.custom_aabb = AABB(Vector3(-tile_mesh.size.x * 0.5, -10.0, -tile_mesh.size.y * 0.5), Vector3(tile_mesh.size.x, 200.0, tile_mesh.size.y))
					tile_meshes[span] = tile_mesh
				var tile := MeshInstance3D.new()
				tile.name = "GroundTile_%d_%d" % [x0, z0]
				tile.mesh = tile_meshes[span]
				tile.material_override = material
				tile.set_instance_shader_parameter("tile_from", Vector2(x0, z0))
				tile.set_instance_shader_parameter("tile_quads", Vector2(span))
				tile.position = Vector3((x0 + span.x * 0.5) * height_cell - plane.size.x * 0.5, 0.0, (z0 + span.y * 0.5) * height_cell - plane.size.y * 0.5)
				ground.add_child(tile)
				x0 += wide_squares
			z0 += deep
	else:
		var sheet := MeshInstance3D.new()
		sheet.mesh = plane
		sheet.material_override = material
		ground = sheet
	ground.name = "Ground"
	ground.position = ground_at
	add_child(ground)
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	body.position = ground.position
	var shape := HeightMapShape3D.new()
	shape.map_width = height_columns
	shape.map_depth = height_rows
	shape.map_data = heights
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.scale = Vector3(height_cell, 1.0, height_cell)
	body.add_child(collision)
	add_child(body)
	ground_body = body
	# The sea beyond the bay and the port, and plain land beyond the other edges.
	var beyond := MeshInstance3D.new()
	beyond.name = "Beyond"
	var wide := PlaneMesh.new()
	wide.size = Vector2(60000, 60000)
	beyond.mesh = wide
	beyond.material_override = _material(Color(0.33, 0.37, 0.30))
	beyond.position = centre + Vector3.DOWN * 0.6
	add_child(beyond)
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	var sea_plane := PlaneMesh.new()
	sea_plane.size = Vector2(30000, 30000)
	sea.mesh = sea_plane
	sea.material_override = _material(Color(0.24, 0.34, 0.39), 0.35)
	sea.position = Vector3(frame.end.x + 14700.0, -0.05, frame.end.y + 14400.0)
	add_child(sea)


## Build paired kerbs, gutters and footways. The first side owns the carriageway surface.
func _lay_street_edges() -> void:
	var edges: Array = data.get("street_edges", []).duplicate()
	if with_world and KobanLane.has_plots(self) and not edges.any(func(e: Dictionary) -> bool: return e.name == KobanLane.EDGE.name):
		edges.append(KobanLane.EDGE)
	for edge: Dictionary in edges:
		for side: float in [STREET_TRIAL_SIDE, -STREET_TRIAL_SIDE]:
			var street := Street.new()
			street.name = "StreetEdge%s" % ("" if side == STREET_TRIAL_SIDE else "Other")
			street.reflective_surfaces = reflective_surfaces
			if edge.name == KobanLane.EDGE.name:
				street.name = "KobanSouth" if side == STREET_TRIAL_SIDE else "KobanNorth"
			elif edge.name == "shop row":
				street.name = "ShopRowEdge" if side == STREET_TRIAL_SIDE else "ShopRowEdgeOther"
			elif edge.name == "homes link lane":
				street.name = "LinkLaneEdge" if side == STREET_TRIAL_SIDE else "LinkLaneEdgeOther"
			elif edge.name == "tram street south":
				street.name = "TramSouthEdge" if side == STREET_TRIAL_SIDE else "TramSouthEdgeOther"
			elif bool(edge.get("exact", false)):
				street.name = "%s%s" % [str(edge.name).capitalize().replace(" ", ""), "Edge" if side == STREET_TRIAL_SIDE else "EdgeOther"]
			add_child(street)
			street.lay(self, edge, side)
			street.set_meta("edge", edge)
			# (A kerb laid as one side of a narrow strip, the tram fork's south kerb: the other side is not there.)
			if edge.has("only_side"):
				if not is_equal_approx(side, float(edge.only_side)):
					street.runs.clear()
					street.corners.clear()
				elif street.end_patch.is_empty():
					for point: Array in edge.get("end_patch", []): street.end_patch.append(Vector2(float(point[0]), float(point[1])))
			elif edge.name == "tram street south" and side == STREET_TRIAL_SIDE:
				# (The road round the inside of the fork's bend, past the street's end: laid with its road.)
				for point: Array in edge.get("end_patch", []): street.end_patch.append(Vector2(float(point[0]), float(point[1])))
			street.median = float(edge.get("median", 0.0))
			# A lane has a footway only where there is room for one: where a building stands
			# nearer its kerb than the footway is wide, the footway is as wide as the room, and
			# under 60 cm of room that side has the kerb alone, as a narrow lane does.
			# (Where the map has measured the room along the lane and cut it into pieces by it, that
			# width is taken as it is.)
			if bool(edge.get("exact", false)) and edge.has("footway"):
				street.footway_wide = float((edge.footway as Array)[0 if side == STREET_TRIAL_SIDE else 1])
			elif bool(edge.get("exact", false)):
				var room := _room_behind(street)
				if room < float(street.footway_wide) + 0.05:
					street.footway_wide = (room - 0.05) if room - 0.05 >= 0.6 else Street.KERB_WIDE
			if edge.name == "shop row":
				street.forecourt = _forecourt_deep(street)
				# Where a plaza lies behind this side, an apron falls from the footway to it.
				for entry: Dictionary in data.get("spaces", []):
					if bool(entry.get("row_plaza", false)) and float(street.out_of(Vector3(float(entry.x), 0.0, float(entry.back) + float(entry.side)))) > float(street.half):
						street.forecourt = PLAZA_APRON
				# Codex's paving materials for this road's footway and shop forecourt.
				if ResourceLoader.exists("res://scripts/map1/map1_shop_footway.tres"): street.footway_material = load("res://scripts/map1/map1_shop_footway.tres")
				if ResourceLoader.exists("res://scripts/map1/map1_shop_forecourt.tres"): street.forecourt_material = load("res://scripts/map1/map1_shop_forecourt.tres")
				# Its east end (agreed with Codex, 2026-11-14): both footways come down to the road
				# where people step off, by the tram track on one side and onto the painted pavement
				# that carries on on the other; the road's surface runs on to the tram bed's edge.
				if not street.runs.is_empty(): street.low_end_at = (street.runs[street.runs.size() - 1] as Vector2).y
				for point: Array in edge.get("end_patch", []): street.end_patch.append(Vector2(float(point[0]), float(point[1])))
			elif str(edge.name) in TRAM_PAVED:
				# Tram street and its fork take the same fine asphalt footway as the shop row: it is
				# a main street, and the residential lanes it meets keep their plainer finish, so the
				# change at lane x 224's mouth is a real boundary between two kinds of street rather
				# than a seam. (Scope agreed with Codex, 2026-11-16.)
				if ResourceLoader.exists("res://scripts/map1/map1_shop_footway.tres"): street.footway_material = load("res://scripts/map1/map1_shop_footway.tres")
				street.flat_paving = true
			elif edge.name == "shop row west":
				# The shop row carried on to the Outer ring: the same paving, no shops, so no forecourt.
				if ResourceLoader.exists("res://scripts/map1/map1_shop_footway.tres"): street.footway_material = load("res://scripts/map1/map1_shop_footway.tres")
			# The kerb's own surface, on every street. The shared material is Codex's, the height
			# marking it reads out of the vertex alpha and the casting tones round the curves are
			# this side's; all three default off, so this assignment is the only thing that turns
			# them on anywhere. It began on Tram street's ten edges alone and was accepted there
			# on both sides, which left every other kerb in the city flat grey beside a street
			# that looked like precast concrete — a worse mismatch than the one it fixed. Judged
			# again on three streets of other kinds before it was widened. (2026-11-16.)
			if ResourceLoader.exists("res://scripts/map1/map1_kerb_surface.tres"):
				street.kerb_surface_material = load("res://scripts/map1/map1_kerb_surface.tres")
				street.marked_kerb = true
				street.cast_corner_tones = true
			if edge.has("end_corner_r"):
				# Its far end turns a quarter round into the cross road's kerb line and stops there.
				var length := 0.0
				for i: int in range(1, edge.points.size()):
					length += Vector2(float(edge.points[i - 1][0]), float(edge.points[i - 1][1])).distance_to(Vector2(float(edge.points[i][0]), float(edge.points[i][1])))
				street.fillet_at = length
				street.fillet_r = float(edge.end_corner_r)
				street.fillet_angle = PI * 0.5
				street.fillet_end = true
				# (The road's surface runs on to the cross road's kerb line, where its gutter's outer edge is.)
				street.ribbon_end = length + street.fillet_r + Street.GUTTER_WIDE
			if edge.has("end_fillet") and not street.runs.is_empty() and (not edge.has("end_fillet_side") or is_equal_approx(side, float(edge.end_fillet_side))):
				# A kerb that turns round a rounded tip at its end and hands on to another (the
				# tram fork's island): radius, degrees turned, pieces round it.
				street.fillet_at = (street.runs[street.runs.size() - 1] as Vector2).y
				street.fillet_r = float(edge.end_fillet[0])
				street.fillet_angle = deg_to_rad(float(edge.end_fillet[1]))
				street.fillet_steps = int(edge.end_fillet[2])
				if edge.has("end_fillet_footway"): street.fillet_footway = float(edge.end_fillet_footway)
			street_edges.append(street)
		var south: Node3D = street_edges[-2]
		var north: Node3D = street_edges[-1]
		south.opposite_runs = north.runs
		south.opposite_zones = north.mouth_zones()
		if edge.name == "homes street trial": _turning_circle(edge, south, north)
	_islands()
	_cache_edge_reach()


## Where a street ends in a turning circle (the map's space of that kind at its last point):
## each side's straight kerb flares out on a curve into a kerb round the circle, with the
## footway outside it.
const CIRCLE_KERB_R := 9.0
const CIRCLE_FLARE_R := 3.0
var circle_edge: Node3D
## The two street sides that run into the circle, kept from where they are built.
var circle_sides: Array[Node3D] = []

func _turning_circle(edge: Dictionary, first: Node3D, second: Node3D) -> void:
	var last: Array = edge.points[edge.points.size() - 1]
	var centre := Vector2(float(last[0]), float(last[1]))
	var found := false
	for space: Dictionary in data.get("spaces", []):
		if str(space.kind) == "turning circle" and Vector2(float(space.x), float(space.z)).distance_to(centre) < 1.0: found = true
	if not found: return
	var length := 0.0
	for i: int in range(1, edge.points.size()):
		length += Vector2(float(edge.points[i - 1][0]), float(edge.points[i - 1][1])).distance_to(Vector2(float(edge.points[i][0]), float(edge.points[i][1])))
	var angles: Array[float] = []
	for street: Node3D in [first, second]:
		var out_f := float(street.half) + CIRCLE_FLARE_R
		var reach := sqrt(pow(CIRCLE_KERB_R + CIRCLE_FLARE_R, 2.0) - out_f * out_f)
		street.fillet_at = length - reach
		street.fillet_r = CIRCLE_FLARE_R
		street.fillet_angle = acos(out_f / (CIRCLE_KERB_R + CIRCLE_FLARE_R))
		var run: Vector2 = street.runs[street.runs.size() - 1]
		street.runs[street.runs.size() - 1] = Vector2(run.x, minf(run.y, street.fillet_at))
		street.fillet_at = street.runs[street.runs.size() - 1].y
		street.ribbon_end = street.fillet_at
		var meet: Vector2 = street.fillet_point(CIRCLE_FLARE_R, street.fillet_angle)
		var world: Vector3 = street.at(meet.x, meet.y)
		angles.append(atan2(world.z - centre.y, world.x - centre.x))
	var from_angle := minf(angles[0], angles[1])
	var to_angle := maxf(angles[0], angles[1])
	# (Round the far side of the circle, away from the street.)
	var towards := (centre - Vector2(float(edge.points[edge.points.size() - 2][0]), float(edge.points[edge.points.size() - 2][1]))).normalized()
	var mid := (from_angle + to_angle) * 0.5
	if Vector2(cos(mid), sin(mid)).dot(towards) < 0.0:
		var keep := from_angle
		from_angle = to_angle
		to_angle = keep + TAU
	var ring := Street.new()
	ring.name = "TurningCircleEdge"
	ring.reflective_surfaces = reflective_surfaces
	# The round carrier is built by its own path and so never saw the kerb assignment the other
	# 95 families get — one plain kerb in a city of precast ones, which is the mismatch the
	# widening existed to remove. It takes the same three properties, set here before the arc is
	# made. `make_round` feeds the arc through `_unit`, which already writes each exposed
	# vertex's height above the ground sampled at the kerb face and resets the caps and footway
	# to alpha 1, so no Street change is needed; and because the ring never touches `_piece`,
	# `cast_corner_tones` adds no colour of its own here. (Codex checked that path before
	# clearing this, 2026-11-16; the ring gets its own native pair.)
	if ResourceLoader.exists("res://scripts/map1/map1_kerb_surface.tres"):
		ring.kerb_surface_material = load("res://scripts/map1/map1_kerb_surface.tres")
		ring.marked_kerb = true
		ring.cast_corner_tones = true
	add_child(ring)
	ring.make_round(self, centre, CIRCLE_KERB_R, from_angle, to_angle, float(first.footway_wide))
	var room := _room_behind(ring)
	if room < float(ring.footway_wide) + 0.05: ring.footway_wide = maxf(room - 0.05, Street.KERB_WIDE)
	ring.set_meta("edge", {"name": "turning circle", "exact": false, "points": [[centre.x - 12.0, centre.y - 12.0], [centre.x + 12.0, centre.y + 12.0]]})
	street_edges.append(ring)
	circle_edge = ring
	# The two sides that actually run into this circle, kept because they are known here and
	# nowhere else. `_circle_asphalt()` used to look for them by gathering every edge in the map
	# with `fillet_at >= 0` and giving up unless exactly two came back — but `end_corner_r` and
	# `end_fillet` set that same flag on shop and tram corners that have nothing to do with the
	# circle. Nine edges carry it, so the selector gave up every time and the circle's road was
	# never laid: flat picture ground beside textured approaches, for want of knowing which two.
	# (Codex spotted the selector, 2026-11-16; tests/probe_circle_asphalt.gd counted the nine.)
	circle_sides = [first, second]
	# The ring and its own two approaches take Codex's local asphalt footway: the approved
	# street photograph has a dark granular footway here and ours is still flat FOOTWAY vertex
	# colour, which is what shows beside the textured road in the circle views. Not the shop
	# row's tiles — this is a residential end, and it keeps its own finish. The three of them
	# get the material, the vertex tone for it to tint from, and flat shading, and nothing else
	# in the map changes. Guarded, so a checkout without Codex's resource still builds.
	# (Its interface request, 2026-11-16; the shader and material are its own.)
	if ResourceLoader.exists("res://scripts/map1/map1_local_footway_asphalt.tres"):
		for street: Node3D in [ring, first, second]:
			street.footway_material = load("res://scripts/map1/map1_local_footway_asphalt.tres")
			street.retain_footway_color = true
			street.flat_paving = true


## The circle's road surface, after both sides and the ring are built.
func _circle_asphalt() -> void:
	if circle_edge == null: return
	# The circle's own two approach sides, recorded where they were known, rather than every
	# edge in the map that happens to carry a fillet.
	var sides: Array[Node3D] = circle_sides
	if sides.size() != 2: return
	var lays: Node3D = sides[0] if sides[0].side == STREET_TRIAL_SIDE else sides[1]
	var other: Node3D = sides[1] if lays == sides[0] else sides[0]
	var g := Street.GUTTER_WIDE
	var outline := PackedVector3Array()
	# This side's flare, from the ribbon's end out to the circle.
	for k: int in lays.fillet_pieces() + 1:
		var p: Vector2 = lays.fillet_point(float(lays.fillet_r) + g, float(lays.fillet_angle) * float(k) / float(lays.fillet_pieces()))
		outline.append(lays.at(p.x, p.y))
	# Round the circle, from this side's end of the ring to the other's, at every unit's end.
	var run: Vector2 = circle_edge.runs[0]
	var marks: Array[float] = []
	var s := run.x
	while s < run.y - 0.001:
		marks.append(s)
		s += Street.UNIT
	marks.append(run.y)
	var near_lays := (circle_edge.at(run.x, float(circle_edge.half)) as Vector3).distance_to(outline[outline.size() - 1]) < (circle_edge.at(run.y, float(circle_edge.half)) as Vector3).distance_to(outline[outline.size() - 1])
	if not near_lays: marks.reverse()
	for m: float in marks: outline.append(circle_edge.at(m, float(circle_edge.half) - g))
	# The other side's flare, back to its ribbon's end.
	for k: int in range(other.fillet_pieces(), -1, -1):
		var p: Vector2 = other.fillet_point(float(other.fillet_r) + g, float(other.fillet_angle) * float(k) / float(other.fillet_pieces()))
		outline.append(other.at(p.x, p.y))
	var last: Array = (lays.get_meta("edge") as Dictionary).points
	var centre: Array = last[last.size() - 1]
	lays.circle_asphalt(outline, Vector3(float(centre[0]), 0.0, float(centre[1])))


## Where two lanes run side by side, the ground between them. Narrower than two footways: one
## island, the wider lane's footway across it and the other lane's kerb alone along its other
## edge, rounded off as one nose where it meets a street. Wider, but by under three metres:
## the strip between the two footways is paved, so it is not a trench.
func _islands() -> void:
	var exact: Array[Node3D] = []
	for street: Node3D in street_edges:
		var its: Dictionary = street.get_meta("edge")
		# (Not a kerb laid on its own: it is no lane with a neighbour.)
		if bool(its.get("exact", false)) and not street.runs.is_empty() and not its.has("only_side"): exact.append(street)
	var narrow: Array = []
	var wide: Array = []
	for a: Node3D in exact:
		for b: Node3D in exact:
			if a.get_instance_id() >= b.get_instance_id() or (a.get_meta("edge") as Dictionary).name == (b.get_meta("edge") as Dictionary).name: continue
			var overlap := _side_by_side(a, b)
			if overlap.is_empty(): continue
			var gap := float(overlap.gap)
			if gap < float(a.footway_wide) + float(b.footway_wide) + 0.05: narrow.append([a, b, overlap])
			elif gap - float(a.footway_wide) - float(b.footway_wide) < 3.0: wide.append([a, b])
	for entry: Array in narrow:
		var a: Node3D = entry[0]
		var b: Node3D = entry[1]
		var keeper: Node3D = a if float(a.half) >= float(b.half) else b
		var other: Node3D = b if keeper == a else a
		var gap := float(entry[2].gap)
		keeper.footway_wide = gap - Street.KERB_WIDE
		keeper.nose_radius = gap * 0.5
		keeper.set_meta("island_partner", other)
		other.footway_wide = Street.KERB_WIDE
		other.set_meta("island_keeper", keeper)
	for entry: Array in wide:
		var a: Node3D = entry[0]
		var b: Node3D = entry[1]
		var overlap := _side_by_side(a, b)
		if overlap.is_empty(): continue
		var gap := float(overlap.gap)
		if gap - float(a.footway_wide) - float(b.footway_wide) < 0.05: continue
		var pairs: Array = a.get_meta("infill", [])
		pairs.append({"s0": float(overlap.lo), "s1": float(overlap.hi), "out0": float(a.half) + float(a.footway_wide), "out1": float(a.half) + gap - float(b.footway_wide)})
		a.set_meta("infill", pairs)


## How far out the wall across a dead end reaches on one side: to the footway's back, and on
## across any paved strip between lanes that ends on the same line; short of any building.
func _end_wall_reach(street: Node3D, dir: float, back: float = 0.0) -> float:
	var run: Vector2 = street.runs[street.runs.size() - 1] if dir > 0.0 else street.runs[0]
	var end_s: float = (run.y if dir > 0.0 else run.x) + dir * back
	var origin: Vector3 = street.at(end_s, 0.0)
	var heading: Vector3 = (street.at(end_s + 1.0, 0.0) - origin).normalized()
	var reach := float(street.half) + float(street.footway_wide)
	# (A side whose footway is an island shared with the lane beside it: the wall closes this lane's
	# road and kerb only, and the island stays open to walk along from the other lane.)
	if street.has_meta("island_partner"): reach = float(street.half) + Street.KERB_WIDE
	for other: Node3D in street_edges:
		for piece: Dictionary in other.get_meta("infill", []):
			for s: float in [float(piece.s0), float(piece.s1)]:
				var p0: Vector3 = other.at(s, float(piece.out0))
				var p1: Vector3 = other.at(s, float(piece.out1))
				if absf((p0 - origin).dot(heading)) > 0.1 or absf((p1 - origin).dot(heading)) > 0.1: continue
				var o0 := float(street.out_of(p0))
				var o1 := float(street.out_of(p1))
				if minf(o0, o1) > float(street.half) and minf(o0, o1) < reach + 0.1: reach = maxf(reach, maxf(o0, o1))
	# Short of any building standing across the line.
	# (A centimetre at a time, so the wall meets the building's face; its coping may run into it.)
	# (Never off the kerb, though: where a building stands on the kerb's back, the wall's end tucks
	# into it.)
	# (A wall set back past the end has no kerb to keep to: it stops at the building's face.)
	var least := (float(street.half) + Street.KERB_WIDE) if back <= 0.0 else 0.0
	while reach > least + 0.001 and _in_a_building(street.at(end_s + dir * Street.END_WALL_THICK * 0.5, reach)):
		reach -= 0.01
	return reach


## How far past a dead end its wall has to stand so that it does not cut off the way in to a
## house: the door of a made house, from a step inside its wall out to where one stands in front of it, with room for
## a person either side. 0 where no door is near (the wall stands at the end, as it always has);
## further back, in steps, until both halves of the wall clear every door, to END_WALL_BACK_MOST.
## (Found at lane x 219's north end, 2026-11-15: house 1662 stands at 45 degrees with its door on
## the wall facing the lane's end, and the wall ran into the door.)
## Every dead end's wall: "<edge name> <+1 or -1>" -> {"back": metres past the end, "house": the box whose door it
## clears (-1 if none), "door": that door's point}. For checks and surveys.
var end_wall_backs: Dictionary = {}
const END_WALL_BACK_MOST := 3.0
const DOOR_CLEAR := 0.75      # room for a person to pass the wall's end and turn into the door; 0.45 left house 1662's walk out failing (Codex, 2026-11-15)
func _end_wall_back(street: Node3D, dir: float) -> float:
	if world == null: return 0.0
	var run: Vector2 = street.runs[street.runs.size() - 1] if dir > 0.0 else street.runs[0]
	var end_s: float = run.y if dir > 0.0 else run.x
	var full := float(street.half) + 2.0
	var near: Vector3 = street.at(end_s, 0.0)
	var ways: Array = []          # each door's way in: [from, to, the house's box] on the ground
	var key := "%s %+d" % [str(street.get_meta("edge").name), int(dir)]
	end_wall_backs[key] = {"back": 0.0, "house": -1, "door": Vector3.ZERO}
	for index: int in world.candidates:
		var box: Array = data.boxes[index]
		if Vector2(float(box[0]) - near.x, float(box[2]) - near.z).length() > 25.0: continue
		var site: Dictionary = world.site(index)
		if not bool(site.ok): continue
		var door: Vector3 = site.door_point
		var out: Vector3 = site.street_out
		# (From inside the door to where one stands in front of it, and no further: past that point a person steps round a wall's end, as at lane z 405's dead end, where nothing was ever in the way.)
		ways.append([Vector2(door.x - out.x * 1.6, door.z - out.z * 1.6), Vector2(door.x, door.z), index, door])
	if ways.is_empty(): return 0.0
	var back := 0.0
	while back <= END_WALL_BACK_MOST + 0.001:
		var s := end_s + dir * (back + Street.END_WALL_THICK * 0.5)
		var a: Vector3 = street.at(s, -full)
		var b: Vector3 = street.at(s, full)
		var cut := false
		for way: Array in ways:
			for step: int in 13:
				var p: Vector2 = (way[0] as Vector2).lerp(way[1], float(step) / 12.0)
				var on_wall := Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z))
				# (Only where the wall would really stand: not where a building takes its place.)
				if p.distance_to(on_wall) < DOOR_CLEAR and not _in_a_building(Vector3(on_wall.x, 0.0, on_wall.y)):
					cut = true
					if back == 0.0: end_wall_backs[key] = {"back": 0.0, "house": int(way[2]), "door": way[3]}
		if not cut:
			(end_wall_backs[key] as Dictionary)["back"] = back
			return back
		back += 0.2
	return 0.0


func _in_a_building(p: Vector3) -> bool:
	for box: Array in data.boxes:
		if float(box[3]) < 3.0 or float(box[5]) < 3.0: continue
		var local := Basis(Vector3.UP, deg_to_rad(float(box[6]))).inverse() * Vector3(p.x - float(box[0]), 0.0, p.z - float(box[2]))
		if absf(local.x) <= float(box[3]) * 0.5 and absf(local.z) <= float(box[5]) * 0.5: return true
	return false


## Whether two lanes' sides face each other across a strip of ground, and if so how wide it is
## (kerb face to kerb face) and over what stretch of the first, in its metres along.
func _side_by_side(a: Node3D, b: Node3D) -> Dictionary:
	var b_run: Vector2 = b.runs[0]
	var b_mid := (b_run.x + b_run.y) * 0.5
	var b_face: Vector3 = b.at(b_mid, float(b.half))
	var b_out: Vector3 = b.at(b_mid, float(b.half) + 1.0) - b_face
	var a_s := float(a.along_of(b_face))
	var a_face: Vector3 = a.at(a_s, float(a.half))
	var a_out: Vector3 = a.at(a_s, float(a.half) + 1.0) - a_face
	if a_out.dot(b_out) > -0.95: return {}
	var gap := float(a.out_of(b_face)) - float(a.half)
	if gap <= 0.0 or gap > 8.0: return {}
	var a_run: Vector2 = a.runs[0]
	var e0 := float(a.along_of(b.at(b_run.x, float(b.half))))
	var e1 := float(a.along_of(b.at(b_run.y, float(b.half))))
	var lo := maxf(minf(e0, e1), a_run.x)
	var hi := minf(maxf(e0, e1), a_run.y)
	if hi - lo < 0.5: return {}
	return {"gap": gap, "lo": lo, "hi": hi}


## A footway end that no other street's corner comes round to meet gets a rounded nose, and
## the street whose mouth it stands in cuts its asphalt round it. Worked out before anything
## is built, since the two streets are built in turn.
func _find_noses() -> void:
	for street: Node3D in street_edges:
		var edge: Dictionary = street.get_meta("edge")
		if not bool(edge.get("exact", false)): continue
		var length := Vector2(float(edge.points[0][0]), float(edge.points[0][1])).distance_to(Vector2(float(edge.points[1][0]), float(edge.points[1][1])))
		var kinds: Array = edge.get("ends", ["joined", "joined"])
		for end: Array in [[0.0, -1.0, kinds[0]], [length, 1.0, kinds[1]]]:
			# (Only an end that reaches another built street: a dead end or the block's edge just stops.)
			if str(end[2]) != "joined": continue
			var face: Vector3 = street.at(float(end[0]), float(street.half))
			var met := false
			for other: Node3D in street_edges:
				if other == street: continue
				for corner: Dictionary in other.corners:
					if (other.at(float(corner.mouth), float(other.half) + float(other.footway_wide)) as Vector3).distance_to(face) < 0.15: met = true
			if met: continue
			# (A side that is only the kerb of an island does not get one: the island's nose is
			# its footway side's, and this kerb runs on to meet it.)
			if street.has_meta("island_keeper") or float(street.footway_wide) <= Street.KERB_WIDE + 0.01: continue
			street.noses.append(float(end[1]))
			# The nose's half circle: its middle is half the island out from the kerb's face; its
			# tip reaches the kerb line of the street it stands in, whose footway back this end is on.
			var radius := float(street.nose_radius) if float(street.nose_radius) > 0.0 else float(street.footway_wide) * 0.5
			var whole: float = (street.runs[0] as Vector2).x if float(end[1]) < 0.0 else (street.runs[street.runs.size() - 1] as Vector2).y
			var base: Vector3 = street.at(whole, float(street.half) + radius)
			var heading: Vector3 = (street.at(whole + 1.0, float(street.half)) - street.at(whole, float(street.half))).normalized()
			var host: Node3D = null
			for other: Node3D in street_edges:
				if other == street or (other.get_meta("edge") as Dictionary).name == edge.name: continue
				var across: Vector3 = (other.at(1.0, float(other.half)) - other.at(0.0, float(other.half))).normalized()
				if absf(across.dot(heading)) > 0.3: continue
				if absf(float(other.out_of(base)) - float(other.half) - float(other.footway_wide)) < 0.15:
					host = other
					break
			var reach := float(host.footway_wide) if host != null else radius * 2.0
			street.nose_reach = reach
			var middle: Vector3 = street.at(whole + float(end[1]) * (reach - radius), float(street.half) + radius)
			var kerb_at: Vector3 = street.at(whole + float(end[1]) * (reach - radius), float(street.half))
			var partner: Node3D = street.get_meta("island_partner", null)
			if host != null:
				host.mouth_holes.append({"s": float(host.along_of(middle)), "out": float(host.out_of(middle)), "radius": radius,
					"kerb": signf(float(host.along_of(kerb_at)) - float(host.along_of(middle))), "closed": partner != null})
			# The island's other kerb runs on to where the half circle meets it.
			if partner != null:
				var run: Vector2 = partner.runs[0]
				var near_start: bool = (partner.at(run.x, float(partner.half)) as Vector3).distance_to(middle) < (partner.at(run.y, float(partner.half)) as Vector3).distance_to(middle)
				var from_s: float = run.x if near_start else run.y
				var p0: Vector3 = partner.at(from_s, float(partner.half))
				var forward: Vector3 = (partner.at(from_s + 1.0, float(partner.half)) - p0).normalized()
				var shift := (middle - p0).dot(forward)
				partner.runs[0] = Vector2(run.x + shift, run.y) if near_start else Vector2(run.x, run.y + shift)


## Lowered kerbs go where a car crosses the footway: at a house's carport and at a plot cars
## are parked on. A footpath gate keeps the full kerb, but for the one gate of the first trial.
func _build_street_edges() -> void:
	_find_noses()
	for street: Node3D in street_edges:
		_build_one(street)
		# One traced paved surface, where footways would overlap or a wall stands in the way (the tram
		# fork's island and the inside of its bend): built with the side that carries it.
		var edge: Dictionary = street.get_meta("edge")
		if edge.has("paving") and not street.runs.is_empty() and is_equal_approx(float(street.side), float(edge.get("paving_side", edge.get("only_side", 1.0)))):
			var outline := PackedVector2Array()
			for point: Array in edge.paving: outline.append(Vector2(float(point[0]), float(point[1])))
			var faces := PackedInt32Array()
			for index: Variant in edge.get("paving_faces", []): faces.append(int(index))
			street.paving(outline, faces)
	_circle_asphalt()


func _build_one(street: Node3D) -> void:
	var edge: Dictionary = street.get_meta("edge")
	var first: bool = street.side == STREET_TRIAL_SIDE
	var entrances: Array = _carports_near(edge)
	entrances.append_array(street.car_parks(4.2))
	# A lowered kerb the map asks for by name: at a front door that opens straight onto a lane too
	# narrow for a footway, so the kerb's top meets the house's own doorstep (lane x 224, house 4474).
	for entry: Dictionary in edge.get("entrances", []):
		entrances.append({"at": Vector3(float(entry.x), 0.0, float(entry.z)), "wide": float(entry.get("wide", 1.8)), "what": str(entry.get("what", "door"))})
	if edge.name == KobanLane.EDGE.name:
		# A drain and a walking edge serve the terrace. The existing police beacon is the landmark here.
		# (It had no pole line: 185 m of houses with no supply and, at dusk, no street lamp. A lane
		# of houses has poles down one side like any other; koban_lane_poles false is as it was.)
		if first: street.build(entrances, ["grate","asphalt","pole"] if koban_lane_poles else ["grate","asphalt"])
		else: street.build(entrances, [])
	elif edge.name == "turning circle":
		street.build(entrances, [])
	elif edge.has("only_side"):
		# A kerb on its own (the tram fork's south kerb): no ribbon of road, but the patch of road
		# given with it; and behind its footway a wedge of paving where the footway it carries on
		# from is wider, narrowing to nothing at its far end.
		if street.runs.is_empty(): return
		var kit: Array = ["patch", "pole"]
		if bool(edge.get("grate", false)): kit.append("grate")
		street.build(entrances, kit)
		var wider := float(edge.get("footway_from", float(street.footway_wide))) - float(street.footway_wide)
		if wider > 0.02:
			var run: Vector2 = street.runs[0]
			var back := float(street.half) + float(street.footway_wide)
			street.wedge(run.x, run.y, back, back + wider, back)
		# (Or the other way: the footway it hands on to is wider, and the wedge grows to it.)
		var grows := float(edge.get("footway_to", float(street.footway_wide))) - float(street.footway_wide)
		if grows > 0.02:
			var run: Vector2 = street.runs[0]
			var back := float(street.half) + float(street.footway_wide)
			street.wedge(run.x, run.y, back, back, back + grows)
	elif edge.name == "shop row west":
		# The shop row's road carried on: its edge line too. The first side lays the road.
		if first: street.build(entrances, ["asphalt"])
		else: street.build(entrances, [])
	elif bool(edge.get("exact", false)):
		# A lane laid between built streets: too narrow for an edge line.
		# (The pole line goes down one side of a lane, as it does on a real one: the first side.)
		if first: street.build(entrances, ["asphalt", "no line", "pole"])
		else: street.build(entrances, [])
		for piece: Dictionary in street.get_meta("infill", []):
			street.infill(float(piece.s0), float(piece.s1), float(piece.out0), float(piece.out1))
		var kinds: Array = edge.get("ends", ["joined", "joined"])
		for end: Array in [[-1.0, kinds[0]], [1.0, kinds[1]]]:
			if str(end[1]) == "dead":
				# (Both sides of the lane find the same distance back: the test takes the whole wall.)
				var back := _end_wall_back(street, float(end[0]))
				var reach := _end_wall_reach(street, float(end[0]), back)
				street.end_wall(float(end[0]), reach, back)
				# The ground between the lane's end and a wall set back from it is paved at the footway's
				# height right across, up to the wall: so the footway carries on flush to the wall and
				# its raised end is not left as a corner in front of the door the wall stood back for.
				# (House 4454 at lane z 405's end: the player's shoulder caught that corner. Codex, 2026-11-15.)
				if back > 0.0 and reach > 0.05:
					var run: Vector2 = street.runs[street.runs.size() - 1] if float(end[0]) > 0.0 else street.runs[0]
					var end_s: float = run.y if float(end[0]) > 0.0 else run.x
					street.infill(minf(end_s, end_s + float(end[0]) * back), maxf(end_s, end_s + float(end[0]) * back), 0.0, reach, true)
	elif edge.name == "shop row":
		# The first wide road: shops stand at the footway, so no gate; the first side lays the road.
		# The kerb is lowered on both sides where the zebra crossing meets it (six units, 3.6 m,
		# from 166.8 to 170.4 m along; the zebra is 3.2 m wide).
		entrances.append({"at": street.at(SHOP_ROW_CROSSING, float(street.half) + 1.0), "wide": 3.6, "what": "crossing"})
		if first: street.build(entrances)
		else: street.build(entrances, [])
	elif first:
		for gate: Vector3 in _gates_near(edge):
			if float(street.plot_gap(gate)) < INF:
				entrances.append({"at": gate, "wide": 1.8, "what": "gate"})
				break
		street.build(entrances)
	else:
		street.build(entrances, [])


## How far the nearest building stands behind the kerb's road face along one side of a laid
## edge (INF if none within six metres).
func _room_behind(street: Node3D) -> float:
	var room := INF
	var length := 0.0
	for run: Vector2 in street.runs: length = maxf(length, run.y)
	for box: Array in data.boxes:
		if float(box[3]) < 3.0 or float(box[5]) < 3.0: continue
		var middle := Vector3(float(box[0]), 0.0, float(box[2]))
		if absf(float(street.out_of(middle))) > 30.0: continue
		var turn := Basis(Vector3.UP, deg_to_rad(float(box[6])))
		var half_box := Vector3(float(box[3]) * 0.5, 0.0, float(box[5]) * 0.5)
		for corner: Vector3 in [Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var point := middle + turn * (half_box * corner)
			var along := float(street.along_of(point))
			var out := float(street.out_of(point)) - float(street.half)
			# (along_of holds a point past either end at that end: such a point is beside it only
			# if it is truly level with the edge.)
			var beside: Vector3 = street.at(along, float(street.half) + out)
			if beside.distance_to(Vector3(point.x, beside.y, point.z)) > 0.3: continue
			if along < -0.01 or along > length + 0.01 or out <= 0.0 or out > 6.0: continue
			room = minf(room, out)
	return room


## How deep a shop forecourt is on one side of a street: from the footway's back to the
## nearest building face that stands within six metres of it (0 if none does).
func _forecourt_deep(street: Node3D) -> float:
	var deep := INF
	for box: Array in data.boxes:
		var middle := Vector3(float(box[0]), 0.0, float(box[2]))
		if float(box[3]) < 3.0 or float(box[5]) < 3.0: continue      # a post, a signal: not a building
		if absf(float(street.out_of(middle))) > 40.0: continue
		var turn := Basis(Vector3.UP, deg_to_rad(float(box[6])))
		for face: Vector3 in [Vector3(float(box[3]) * 0.5, 0, 0), Vector3(-float(box[3]) * 0.5, 0, 0), Vector3(0, 0, float(box[5]) * 0.5), Vector3(0, 0, -float(box[5]) * 0.5)]:
			var gap := float(street.plot_gap(middle + turn * face))
			if gap > 0.3 and gap < 6.0: deep = minf(deep, gap)
	return 0.0 if deep == INF else deep


## How high the paving of a built street stands above the ground at a point (0 off it).
## The reach of each built edge, worked out once, so a room query does not run the full
## calculation against every street in the map. These are conservative bounds and nothing more:
## whatever they let through is still decided by the edge's own `plot_gap` and `lift_at`, which
## are unchanged. (Asked for by Codex 2026-11-16, after its count showed these two queries scan
## every side in the map for every house. The bounds are built only after `_lay_street_edges` has
## finished, because `_islands` and the forecourt rules change widths during that setup.)
## On the map as it stands that is 191 sides: 183 with a box and 8 always asked.
##
## A straight edge and a round one get a box; a bent one gets none and is always asked, because
## at an internal bend `beside` combines one segment's frame with the next one's tangent, and a
## box round the centre line grown by the lateral reach is not provably conservative there.
## Bounds are inclusive at both ends, not Rect2's half-open maximum.
var _gap_reach: Array = []        # [street, min_x, min_z, max_x, max_z]
var _lift_reach: Array = []
var _gap_always: Array[Node3D] = []
var _lift_always: Array[Node3D] = []
const GAP_BEYOND := 12.0          # plot_gap answers out to half + footway + this
## And a box must reach past the centre line's own ends as well as out to its side: `beside`
## lets a point stand `along_tolerance` (0.2 m) beyond an end and still count, so a rotated
## frontage can be answered by a cap that a radius-only box would have rejected. 1 mm of slack
## on top for the arithmetic. (Codex's correction, 2026-11-16.)
const BESIDE_SLACK := 0.201

func _cache_edge_reach() -> void:
	_gap_reach.clear()
	_lift_reach.clear()
	_gap_always.clear()
	_lift_always.clear()
	for street: Node3D in street_edges:
		var gap_out := float(street.half) + float(street.footway_wide) + GAP_BEYOND
		var lift_out := float(street.half) + float(street.footway_wide) + float(street.forecourt)
		var does_lift: bool = float(street.forecourt) > 0.0      # lift_at returns 0 without one
		if bool(street.is_round):
			var middle: Vector2 = street.round_centre
			_gap_reach.append([street, middle.x - gap_out, middle.y - gap_out, middle.x + gap_out, middle.y + gap_out])
			if does_lift: _lift_reach.append([street, middle.x - lift_out, middle.y - lift_out, middle.x + lift_out, middle.y + lift_out])
			continue
		var edge: Dictionary = street.get_meta("edge", {})
		var pts: Array = edge.get("points", [])
		if pts.size() != 2:
			_gap_always.append(street)
			if does_lift: _lift_always.append(street)
			continue
		var ax := float(pts[0][0])
		var az := float(pts[0][1])
		var bx := float(pts[1][0])
		var bz := float(pts[1][1])
		# A line of no length is not a straight edge we can certify: hand it to the always-asked
		# list and let the unchanged narrow phase keep whatever it answers today.
		if absf(bx - ax) < 1e-6 and absf(bz - az) < 1e-6:
			_gap_always.append(street)
			if does_lift: _lift_always.append(street)
			continue
		gap_out += BESIDE_SLACK
		lift_out += BESIDE_SLACK
		_gap_reach.append([street, minf(ax, bx) - gap_out, minf(az, bz) - gap_out, maxf(ax, bx) + gap_out, maxf(az, bz) + gap_out])
		if does_lift: _lift_reach.append([street, minf(ax, bx) - lift_out, minf(az, bz) - lift_out, maxf(ax, bx) + lift_out, maxf(az, bz) + lift_out])


func paving_lift(x: float, z: float) -> float:
	var lift := 0.0
	var point := Vector3(x, 0.0, z)
	for entry: Array in _lift_reach:
		if x < float(entry[1]) or x > float(entry[3]) or z < float(entry[2]) or z > float(entry[4]): continue
		lift = maxf(lift, float((entry[0] as Node3D).lift_at(point)))
	for street: Node3D in _lift_always: lift = maxf(lift, float(street.lift_at(point)))
	return lift


## How far a house's front stands behind the footway of a built street edge, or INF if no
## built edge runs in front of it.
func footway_gap(front: Vector3) -> float:
	var gap := INF
	for entry: Array in _gap_reach:
		if front.x < float(entry[1]) or front.x > float(entry[3]) or front.z < float(entry[2]) or front.z > float(entry[4]): continue
		gap = minf(gap, float((entry[0] as Node3D).plot_gap(front)))
	for street: Node3D in _gap_always: gap = minf(gap, float(street.plot_gap(front)))
	return gap


## The carports of the makeable houses along a street: the middle of each, 5 m wide.
func _carports_near(edge: Dictionary) -> Array:
	var found: Array = []
	if world == null: return found
	for index: int in _houses_near(edge):
		var site: Dictionary = world.site(index)
		if not bool(site.ok) or not bool(site.on_road) or not "carport" in str(site.features.plot): continue
		for lean: Dictionary in (site.spec as Dictionary).get("lean_tos", []):
			var a: Vector2 = lean.a
			var b: Vector2 = lean.b
			if a.y < -0.2 and is_equal_approx(absf(b.x - a.x), 5.0):
				found.append({"at": (site.frame as Transform3D) * Vector3((a.x + b.x) * 0.5, 0.0, 0.0), "wide": 5.0, "what": "carport"})
	return found


## The makeable houses within reach of a street's line.
func _houses_near(edge: Dictionary) -> PackedInt32Array:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point: Array in edge.points:
		low = low.min(Vector2(float(point[0]), float(point[1])))
		high = high.max(Vector2(float(point[0]), float(point[1])))
	var reach := Rect2(low, high - low).grow(18.0)
	var found := PackedInt32Array()
	for index: int in world.candidates:
		var box: Array = data.boxes[index]
		if reach.has_point(Vector2(float(box[0]), float(box[2]))): found.append(index)
	return found

## The gates of the makeable houses along a street, nearest the trial point first: the middle
## of the opening between each house's gate pillars, as the house's own plan places it.
## None without the world (it holds the house plans).
func _gates_near(edge: Dictionary) -> Array:
	if world == null: return []
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point: Array in edge.points:
		low = low.min(Vector2(float(point[0]), float(point[1])))
		high = high.max(Vector2(float(point[0]), float(point[1])))
	var reach := Rect2(low, high - low).grow(18.0)
	var gates: Array = []
	for index: int in world.candidates:
		var box: Array = data.boxes[index]
		if not reach.has_point(Vector2(float(box[0]), float(box[2]))): continue
		var site: Dictionary = world.site(index)
		if not bool(site.ok) or not bool(site.on_road) or not "gate pillars" in str(site.features.plot): continue
		# The gate stands in line with the front door, on the plot's wall towards the street.
		var door: Vector3 = (site.frame as Transform3D) * Vector3(float(site.spec.doors[0].at), 0.0, 0.0)
		gates.append(door)
	gates.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Vector2(a.x - STREET_TRIAL_AT.x, a.z - STREET_TRIAL_AT.y).length() < Vector2(b.x - STREET_TRIAL_AT.x, b.z - STREET_TRIAL_AT.y).length())
	return gates


## Height of the ground at a point, from the same samples the ground mesh is drawn with.
func ground_height(x: float, z: float) -> float:
	if heights.is_empty(): return 0.0
	var fx := clampf((x - frame.position.x) / height_cell, 0.0, height_columns - 1.001)
	var fz := clampf((z - frame.position.y) / height_cell, 0.0, height_rows - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var top := lerpf(heights[j * height_columns + i], heights[j * height_columns + i + 1], tx)
	var bottom := lerpf(heights[(j + 1) * height_columns + i], heights[(j + 1) * height_columns + i + 1], tx)
	return lerpf(top, bottom, tz)


func on_ground(x: float, z: float, lift := 0.0) -> Vector3:
	return Vector3(x, ground_height(x, z) + lift, z)


func _build_boxes() -> void:
	var kinds: Array = data.kinds
	var boxes: Array = data.boxes
	var grouped: Dictionary = {}
	for index: int in boxes.size():
		var kind: String = kinds[int(boxes[index][7])]
		# The world builds the recharge stations for real: their stand-in boxes are left out.
		if with_world and World.STATION_KINDS.has(kind): continue
		if not grouped.has(kind): grouped[kind] = []
		grouped[kind].append(index)
	var body := StaticBody3D.new()
	body.name = "Solids"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	solids = body
	_box_mesh.resize(boxes.size())
	_box_slot.resize(boxes.size())
	_box_shape.resize(boxes.size())
	var unit := BoxMesh.new()
	for kind: String in grouped:
		var list: Array = grouped[kind]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = unit
		multimesh.instance_count = list.size()
		for i: int in list.size():
			var b: Array = boxes[int(list[i])]
			var size := Vector3(b[3], b[4], b[5])
			var turn := Basis(Vector3.UP, deg_to_rad(float(b[6])))
			var at := Vector3(b[0], float(b[1]) + size.y * 0.5, b[2])
			multimesh.set_instance_transform(i, Transform3D(turn * Basis.from_scale(size), at))
			var collision := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = size
			collision.shape = shape
			collision.transform = Transform3D(turn, at)
			body.add_child(collision)
			# Where this box is drawn and what makes it solid, so one box can be taken out
			# and put back (set_box_drawn, set_box_solid) without building anything again.
			_box_mesh[int(list[i])] = multimesh
			_box_slot[int(list[i])] = i
			_box_shape[int(list[i])] = collision
			shape_box.append(int(list[i]))
		var instance := MultiMeshInstance3D.new()
		instance.name = "Boxes_" + kind.replace("-", "_shut")
		instance.multimesh = multimesh
		# A kind ending in -a or -b is a building that stays shut (15% of the town), in one of
		# its two looks: darkened two ways, so the ones you cannot enter show at a glance.
		var colour: Color = KIND_COLOURS.get(kind.get_slice("-", 0), Color(0.6, 0.6, 0.6))
		if kind.ends_with("-a"): colour = colour.lerp(Color(0.12, 0.13, 0.15), 0.62)
		elif kind.ends_with("-b"): colour = colour.lerp(Color(0.22, 0.15, 0.10), 0.62)
		var skin := _material(colour)
		if kind == "charger_light":      # the soft light of a robot recharge station
			skin.emission_enabled = true
			skin.emission = Color(0.45, 0.85, 1.0)
			skin.emission_energy_multiplier = 3.0
		instance.material_override = skin
		# A stand-in building gets a wall surface in the same colour (shut ones included).
		var wall := _box_wall_material(kind.get_slice("-", 0), colour)
		if wall != null: instance.material_override = wall
		add_child(instance)


## Draws one box or takes it out of the picture. A box that is out has no size.
func set_box_drawn(index: int, drawn: bool) -> void:
	var multimesh: MultiMesh = _box_mesh[index]
	if multimesh == null: return
	var b: Array = data.boxes[index]
	var size := Vector3(b[3], b[4], b[5]) if drawn else Vector3.ZERO
	if drawn: _boxes_out.erase(index)
	else: _boxes_out[index] = true
	multimesh.set_instance_transform(_box_slot[index], Transform3D(Basis(Vector3.UP, deg_to_rad(float(b[6]))) * Basis.from_scale(size), Vector3(b[0], float(b[1]) + float(b[4]) * 0.5, b[2])))


## (Kept here, not read back from the MultiMesh: a headless run stores no instance data.)
func is_box_drawn(index: int) -> bool:
	return _box_mesh[index] != null and not _boxes_out.has(index)


## Makes one box solid or not.
func set_box_solid(index: int, solid: bool) -> void:
	if _box_shape[index] != null: _box_shape[index].disabled = not solid


func is_box_solid(index: int) -> bool:
	return _box_shape[index] != null and not _box_shape[index].disabled


func _build_shapes() -> void:
	var glass := _material(Color(0.62, 0.74, 0.78), 0.15)
	glass.metallic = 0.3
	for shape: Dictionary in data.shapes:
		var instance := MeshInstance3D.new()
		var at := Vector3(shape.x, float(shape.y), shape.z)
		var height: float = shape.height
		var size: float = shape.size
		match str(shape.shape):
			"pyramid":
				var mesh := CylinderMesh.new()
				mesh.top_radius = 0.0
				mesh.bottom_radius = size * 0.7071
				mesh.height = height
				mesh.radial_segments = 4
				instance.mesh = mesh
				instance.rotation.y = PI * 0.25
				instance.position = at + Vector3.UP * height * 0.5
			"dome":
				var mesh := SphereMesh.new()
				mesh.radius = size * 0.5
				mesh.height = height
				mesh.is_hemisphere = true
				instance.mesh = mesh
				instance.position = at
			_:
				var mesh := CylinderMesh.new()
				mesh.top_radius = size * 0.5
				mesh.bottom_radius = size * 0.5
				mesh.height = height
				mesh.radial_segments = 20
				instance.mesh = mesh
				instance.position = at + Vector3.UP * height * 0.5
		instance.material_override = glass if str(shape.kind) == "glass" else _material(KIND_COLOURS.get(str(shape.kind), Color(0.66, 0.64, 0.58)))
		add_child(instance)
		# Something solid to walk into: a box as wide as the shape.
		var body := StaticBody3D.new()
		body.position = at + Vector3.UP * height * 0.5
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size * 0.8, height, size * 0.8)
		collision.shape = box
		body.add_child(collision)
		add_child(body)


## A fixed wobble, so the one mesh every tree shares is not symmetrical. Deterministic, because
## 9,776 instances share it: the variety between trees comes from their own turn, scale and
## squash, and this only has to stop each single tree from being a solid of revolution.
static func _tree_wobble(a: int, b: int) -> float:
	var n: float = sin(float(a) * 12.9898 + float(b) * 78.233) * 43758.5453
	return (n - floor(n)) - 0.5


## The crown. It was a sphere — 8 segments by 5 rings, 2.5 m across and 6.4 m tall, which is a
## balloon on a stick and reads as one from any angle. Same ring and segment counts, so the same
## 80 triangles for 9,776 instances, but the profile is pushed about: each ring takes its own
## radius, every vertex is nudged in and out, and the whole thing is flattened to 4.2 m because
## a street tree is broader than it is tall. The outline is what tells you it is not a ball, and
## the outline costs nothing. (Street trees, agreed split with Codex, 2026-11-16.)
static func _tree_crown_mesh() -> ArrayMesh:
	var radial := 8
	var rings := 5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var point := func(ring: int, seg: int) -> Vector3:
		var phi: float = PI * float(ring) / float(rings)
		var theta: float = TAU * float(seg % radial) / float(radial)
		# Each ring its own width, so the mass is uneven up the tree rather than tapering evenly.
		var belly: float = 1.0 + 0.18 * _tree_wobble(ring, 11)
		var out: float = sin(phi) * 2.5 * belly * (1.0 + 0.16 * _tree_wobble(ring, seg % radial))
		var up: float = cos(phi) * 2.1
		# The lower edge droops, as foliage does under its own weight.
		if phi > PI * 0.55: up -= 0.35 * sin(phi)
		return Vector3(cos(theta) * out, up, sin(theta) * out)
	for ring: int in rings:
		for seg: int in radial:
			var a: Vector3 = point.call(ring, seg)
			var b: Vector3 = point.call(ring + 1, seg)
			var c: Vector3 = point.call(ring + 1, seg + 1)
			var d: Vector3 = point.call(ring, seg + 1)
			for v: Vector3 in [a, b, c]: tool.add_vertex(v)
			for v: Vector3 in [a, c, d]: tool.add_vertex(v)
	tool.generate_normals()
	return tool.commit()


## The trunk: five sided, tapered, with a flare where it meets the ground, and no cap on top
## because the crown sits over it. 30 triangles against the six-sided cylinder's 36.
##
## The two triangles of each band are wound `a, c, b` and `a, d, c`, which is the opposite hand
## from the crown's. Written the crown's way first, every one of the thirty faces and all ninety
## normals pointed **inward** and the trunk was inside out — invisible in a 1600x900 street shot,
## obvious to a mesh check. (Codex, 2026-11-16, which also said not to reach for double-sided
## culling to hide it: the winding was wrong, not the convention.)
static func _tree_trunk_mesh() -> ArrayMesh:
	var sides := 5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rung: Array[float] = [-1.6, -1.1, 0.4, 1.6]          # metres about the trunk's middle
	var wide: Array[float] = [0.38, 0.26, 0.20, 0.15]        # the flare, then a steady taper
	var point := func(level: int, seg: int) -> Vector3:
		var theta: float = TAU * float(seg % sides) / float(sides)
		var out: float = wide[level] * (1.0 + 0.10 * _tree_wobble(level, seg % sides))
		return Vector3(cos(theta) * out, rung[level], sin(theta) * out)
	for level: int in rung.size() - 1:
		for seg: int in sides:
			var a: Vector3 = point.call(level, seg)
			var b: Vector3 = point.call(level + 1, seg)
			var c: Vector3 = point.call(level + 1, seg + 1)
			var d: Vector3 = point.call(level, seg + 1)
			for v: Vector3 in [a, c, b]: tool.add_vertex(v)
			for v: Vector3 in [a, d, c]: tool.add_vertex(v)
	tool.generate_normals()
	return tool.commit()


func _build_trees() -> void:
	tree_source_poses.clear()
	reused_tree_report.clear()
	var list: Array = data.trees
	if list.is_empty(): return
	var trunk_mesh := _tree_trunk_mesh()
	var crown_mesh := _tree_crown_mesh()
	var trunks := MultiMesh.new()
	trunks.transform_format = MultiMesh.TRANSFORM_3D
	trunks.mesh = trunk_mesh
	trunks.instance_count = list.size()
	var crowns := MultiMesh.new()
	crowns.transform_format = MultiMesh.TRANSFORM_3D
	crowns.use_colors = true
	crowns.mesh = crown_mesh
	crowns.instance_count = list.size()
	var trunk_poses: Array[Transform3D] = []
	var crown_poses: Array[Transform3D] = []
	var crown_colours: PackedColorArray = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261113
	for i: int in list.size():
		var tree: Array = list[i]
		var scale: float = tree[2]
		var at := on_ground(float(tree[0]), float(tree[1]), -0.15)
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		var source_pose := Transform3D(turn * Basis.from_scale(Vector3(scale, scale, scale)), at)
		tree_source_poses.append(source_pose)
		var trunk_pose := Transform3D(source_pose.basis, at + Vector3.UP * 1.6 * scale)
		trunk_poses.append(trunk_pose)
		trunks.set_instance_transform(i, trunk_pose)
		var squash := Vector3(scale * rng.randf_range(0.85, 1.2), scale * rng.randf_range(0.85, 1.25), scale * rng.randf_range(0.85, 1.2))
		# The crown is 4.2 m tall now rather than 6.4, so it sits lower to keep its underside
		# overlapping the trunk's top by about the same amount as before.
		var crown_pose := Transform3D(turn * Basis.from_scale(squash), at + Vector3.UP * (3.0 * scale + 1.5 * squash.y))
		crown_poses.append(crown_pose)
		crowns.set_instance_transform(i, crown_pose)
		# Every crown was one muted olive within 0.035 of its neighbour, which at nine thousand
		# instances reads as a plantation of one clone. A real run of trees varies in how deep
		# the green is and in how warm it is — a sycamore beside a zelkova beside something
		# half in shade — so both move here, independently: how light the whole crown is, and
		# how far it leans to yellow or to blue-green. The spread is wide enough to break the
		# clone and narrow enough that none of them stops looking like a tree.
		# One draw from the stream, as the single `tone` draw was, and the second value from a
		# hash of the tree's own index. Two draws would advance the stream twice and every tree
		# after the first would get a different turn and squash than it had — a silent re-roll
		# of the whole map's poses, smuggled in by a colour change. (Codex, 2026-11-16.)
		var light := rng.randf_range(0.78, 1.28)
		var warm := lerpf(-0.035, 0.055, _tree_wobble(i, 7) + 0.5)
		var crown_colour := Color((0.27 + warm) * light, 0.33 * light, (0.20 - warm * 0.6) * light)
		crown_colours.append(crown_colour)
		crowns.set_instance_color(i, crown_colour)
	var trunk_material := _material(Color(0.25, 0.20, 0.16))
	var crown_material := _material(Color.WHITE, 1.0)
	crown_material.vertex_color_use_as_albedo = true
	if not tree_cells:
		var trunk_instance := MultiMeshInstance3D.new()
		trunk_instance.name = "TreeTrunks"
		trunk_instance.multimesh = trunks
		trunk_instance.material_override = trunk_material
		add_child(trunk_instance)
		var crown_instance := MultiMeshInstance3D.new()
		crown_instance.name = "TreeCrowns"
		crown_instance.multimesh = crowns
		crown_instance.material_override = crown_material
		add_child(crown_instance)
	# Existing Midori models replace only the bounded shop-row IDs; other poses remain native.
	reused_tree_report = OriginalStreetTrees.install(self, list, tree_source_poses, trunks, crowns)
	if tree_cells:
		# The same trees, each with the pose and colour it was given above, drawn a cell at a
		# time so the engine can leave out the cells that are out of view or out of a shadow
		# map's reach. The two whole-map MultiMeshes above still exist for the adapter, which
		# counts them and marks the rows it took over; they are not drawn. A row it took over
		# is left out here, as it was hidden there.
		var taken: Dictionary = {}
		for record: Dictionary in (reused_tree_report.get("trees", []) as Array):
			taken[int(record.get("id", -1))] = true
		var cells: Dictionary = {}
		for i: int in list.size():
			if taken.has(i): continue
			var at := tree_source_poses[i].origin
			var key := Vector2i(floori(at.x / TREE_CELL), floori(at.z / TREE_CELL))
			# (A plain Array: a packed one taken out of a Dictionary is a copy, and filling the
			# copy left every cell empty and the city without its trees.)
			if not cells.has(key): cells[key] = []
			(cells[key] as Array).append(i)
		for key: Vector2i in cells:
			var rows: Array = cells[key]
			var cell_trunks := MultiMesh.new()
			cell_trunks.transform_format = MultiMesh.TRANSFORM_3D
			cell_trunks.mesh = trunk_mesh
			cell_trunks.instance_count = rows.size()
			var cell_crowns := MultiMesh.new()
			cell_crowns.transform_format = MultiMesh.TRANSFORM_3D
			cell_crowns.use_colors = true
			cell_crowns.mesh = crown_mesh
			cell_crowns.instance_count = rows.size()
			for n: int in rows.size():
				var row := int(rows[n])
				cell_trunks.set_instance_transform(n, trunk_poses[row])
				cell_crowns.set_instance_transform(n, crown_poses[row])
				cell_crowns.set_instance_color(n, crown_colours[row])
			var cell_trunk_instance := MultiMeshInstance3D.new()
			cell_trunk_instance.name = "TreeTrunks_%d_%d" % [key.x, key.y]
			cell_trunk_instance.multimesh = cell_trunks
			cell_trunk_instance.material_override = trunk_material
			add_child(cell_trunk_instance)
			var cell_crown_instance := MultiMeshInstance3D.new()
			cell_crown_instance.name = "TreeCrowns_%d_%d" % [key.x, key.y]
			cell_crown_instance.multimesh = cell_crowns
			cell_crown_instance.material_override = crown_material
			add_child(cell_crown_instance)
	if tree_trunk_colliders: _tree_colliders(list)


## A solid trunk for every tree. Until this existed a player walked through all 9,776 of them,
## which is the first thing anyone would hit walking the city — the trees were drawn by two
## MultiMeshes and given no body or shape at all.
##
## **The trunk only, never the crown.** A crown is 4.2 m of foliage 2.5 m across; making it
## solid would stop a player walking under a street tree, which is wrong, and on a small tree
## would seal the footway. Foliage you push through, trunks you do not.
##
## **One body carrying every shape**, which is how `solids` already holds the 6,411 boxes, so
## this follows the house pattern rather than inventing a second one. Measured three ways over
## the real 9,776 (`tests/probe_tree_collision_cost.gd`): a body per tree is 85.7 ms and
## 56.38 MiB, one body with every shape is **42.3 ms and 22.81 MiB**, and a body per 64 m cell
## is 47.0 ms and 24.59 MiB for 723 bodies. The cell version costs almost nothing extra and is
## what streaming or a far tier would need, so it is the shape to reach for **if** trees are
## ever streamed; nothing asks for that today, and a second convention for no present reason is
## how a codebase stops being readable. Those are construction and memory figures only — the
## physics step cost is not measurable headless and has to be taken where the game runs.
##
## **Eleven shared shapes, not 9,776.** Trunk scales round to eleven values (0.5 to 1.5 in
## tenths), so one `CylinderShape3D` per bucket fits every tree in it and no collider needs
## scaling, which Godot warns about and which would cost a shape each.
##
## **The radius depends on which tree it is, because this map now has three different trunks.**
## The placeholder takes 0.25 of scale: its mesh flares to 0.38 at the ground and tapers
## 0.26 / 0.20 / 0.15 up its 3.2 m, so about 0.24 where a player meets it. The 24 shop-row trees
## are not that mesh any more — Codex's adapter replaces them with original Midori models and
## suppresses the placeholder instances by zeroing their transforms, while **the rows stay in
## `data.trees` and so still get a collider from here** — and those two models are far slimmer:
## **Medium011 0.15 and Medium010 0.14** of scale, against the placeholder's 0.25.
##
## **A single 0.25 was 1.31 times the real bark on average and 1.74 times at worst, standing up
## to 0.297 m proud of the trunk** — an invisible wall holding a player a foot off a tree, which
## is the worse of the two ways to be wrong. That comes from Codex's native measurement of the
## **live installed** trees (`collaboration/original_tree_collider_fit.json`, 64-ray
## cross-sections at four heights on all 24), which also found bark outside the collider of
## 0.000 everywhere: nothing was under-covered, the error was all overshoot.
##
## **Sized for where a body actually touches a tree, which is the legs.** Both models taper and
## then thicken into their fork, so no cylinder fits them within a quarter over their whole
## height: Medium011 measures **0.139 / 0.131 / 0.164** from the ground to 1.0 m and 0.186 at
## 1.4 m, Medium010 **0.136 / 0.140 / 0.143** then 0.145. The radius is chosen for the first of
## those bands, so above chest height the bark protrudes a few centimetres — deliberate, because
## sizing for the thicker upper trunk would hold a player 10 cm off the tree at knee height,
## where contact actually happens.
##
## **My own earlier figures for these models were wrong and are withdrawn.** A probe of mine read
## the prototypes rather than the installed trees and reported 0.24–0.28 for both, which is what
## put 0.25 here in the first place; its anchor came from a "lowest ring" of a single vertex
## instead of the adapter's seven, so every radius was measured from an off-centre axis and came
## out inflated. **Measuring the asset on disk is not measuring the thing in the world.**
##
## The cylinder still deliberately under-covers higher up, where both models stop being a trunk
## at all: Medium010's column reads 0.574 m at 1.8 m, which is where it forks, and a cylinder that
## widened to half a metre at head height to cover a fork would be a wall nobody can see.
##
## Nothing here draws from the tree RNG — it runs after the pose loop and reads the exported
## list again — because adding a draw to that stream silently re-rolls every pose downstream.
## Trunk radius per unit of row scale, by what the tree actually is. The two model figures are the
## medians of Codex's 64-ray cross-sections of the installed trees; the default is the
## placeholder's own authored profile. Keyed by the adapter's own model names so a tree the
## adapter did not take keeps the placeholder figure.
const PLACEHOLDER_TRUNK_RADIUS := 0.25
const REUSED_TRUNK_RADIUS := {
	"Tree EZTree0.Medium011": 0.15,
	"Tree EZTree0.Medium010": 0.14,
}


func _tree_colliders(list: Array) -> void:
	# Which rows the adapter took over, and which model each became. Read from its own report
	# rather than guessed from position, and empty when the adapter did not install — in which
	# case every tree is still the placeholder and takes the placeholder radius.
	var reused: Dictionary = {}
	for record: Dictionary in (reused_tree_report.get("trees", []) as Array):
		reused[int(record.get("id", -1))] = str(record.get("model", ""))
	var body := StaticBody3D.new()
	# NOT "TreeTrunks": that is already the visual MultiMeshInstance3D built above, so naming the
	# body the same made Godot quietly rename one of them and left two nodes a `get_node` could
	# not tell apart. The world probe passed throughout because it holds the reference rather than
	# looking the name up — a name clash is invisible to every check that does not use the name.
	# (Codex caught it.)
	body.name = "TreeTrunkColliders"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	tree_trunks = body
	var shapes: Dictionary = {}
	for index: int in list.size():
		var tree: Array = list[index]
		var scale: float = float(tree[2])
		var bucket: float = snappedf(scale, 0.1)
		var model: String = str(reused.get(index, ""))
		var unit: float = float(REUSED_TRUNK_RADIUS.get(model, PLACEHOLDER_TRUNK_RADIUS))
		# One shape per (what the tree is, how big it is): three kinds across eleven buckets is at
		# most 33 shapes for 9,776 trees, and still no collider needs scaling.
		var key := "%s|%.1f" % [model, bucket]
		if not shapes.has(key):
			var shape := CylinderShape3D.new()
			shape.radius = unit * bucket
			shape.height = 3.2 * bucket
			shapes[key] = shape
		# The trunk mesh spans -1.6 to 1.6 about its own middle and is placed 1.6 of scale above
		# the ground sample, so its foot sits on the ground and its middle is 1.6 of scale up.
		# **The collider is raised by the BUCKET, not by the tree's own scale**, so that its foot
		# lands exactly on the ground: a shape 3.2 of bucket tall hung 1.6 of scale up floats or
		# buries itself by 1.6 times the rounding, which measured 8 cm at the extremes and was
		# caught by the world probe's foot check. The cost of agreeing with the shape instead is
		# that a trunk collider can be up to 5% shorter or taller than the trunk drawn, which at
		# 3.2 m is a few centimetres at the top of a tree and nothing a player can reach.
		var at: Vector3 = on_ground(float(tree[0]), float(tree[1]), -0.15)
		var collider := CollisionShape3D.new()
		collider.shape = shapes[key]
		collider.position = at + Vector3.UP * 1.6 * bucket
		body.add_child(collider)


## The mountains are the wall of the map: they rise outside the west and north-west edges.
func _build_mountains() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.0021
	noise.fractal_octaves = 4
	var cell := 60.0
	var x0 := frame.position.x - 1500.0
	var x1 := frame.end.x + 900.0
	var z0 := frame.position.y - 1300.0
	var z1 := frame.end.y + 700.0
	var columns := int((x1 - x0) / cell)
	var rows := int((z1 - z0) / cell)
	var tops := PackedFloat32Array()
	tops.resize((columns + 1) * (rows + 1))
	for j: int in rows + 1:
		for i: int in columns + 1:
			var x := x0 + i * cell
			var z := z0 + j * cell
			var out_west := maxf(frame.position.x - x, 0.0)
			var out_north := maxf(frame.position.y - z, 0.0)
			var out_east := maxf(x - frame.end.x, 0.0)
			var out_south := maxf(z - frame.end.y, 0.0)
			# High in the west and north-west, low hills north of the airport, flat towards the sea.
			var west_share := clampf(1.0 - (x - frame.position.x) / 900.0, 0.0, 1.0)
			var tall := smoothstep(0.0, 620.0, out_west) * 430.0
			tall = maxf(tall, smoothstep(0.0, 560.0, out_north) * lerpf(90.0, 400.0, west_share))
			tall = maxf(tall, smoothstep(0.0, 500.0, out_south) * 200.0 * clampf(1.0 - (x - frame.position.x) / 700.0, 0.0, 1.0))
			tall = maxf(tall, smoothstep(0.0, 700.0, out_east) * 60.0 * clampf(1.0 - (z + 200.0) / 500.0, 0.0, 1.0))
			# The land outside carries on from the height of the map's own edge, so the
			# valley slope and the dam's hills run straight into the mountains.
			var edge := ground_height(clampf(x, frame.position.x, frame.end.x), clampf(z, frame.position.y, frame.end.y))
			var outside := out_west + out_north + out_east + out_south > 0.0
			tops[j * (columns + 1) + i] = (edge + tall * (0.62 + 0.55 * (noise.get_noise_2d(x, z) * 0.5 + 0.5))) if outside else -1.0
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in rows:
		for i: int in columns:
			var a := tops[j * (columns + 1) + i]
			var b := tops[j * (columns + 1) + i + 1]
			var c := tops[(j + 1) * (columns + 1) + i]
			var d := tops[(j + 1) * (columns + 1) + i + 1]
			# Skip the cells inside the map, and the open sea beyond the bay.
			if a < 0.0 or b < 0.0 or c < 0.0 or d < 0.0: continue
			if a <= 0.2 and b <= 0.2 and c <= 0.2 and d <= 0.2: continue
			var pa := Vector3(x0 + i * cell, a, z0 + j * cell)
			var pb := Vector3(x0 + (i + 1) * cell, b, z0 + j * cell)
			var pc := Vector3(x0 + i * cell, c, z0 + (j + 1) * cell)
			var pd := Vector3(x0 + (i + 1) * cell, d, z0 + (j + 1) * cell)
			for corner: Vector3 in [pa, pb, pc, pb, pd, pc]:
				surface.add_vertex(corner)
	surface.generate_normals()
	var mountains := MeshInstance3D.new()
	mountains.name = "Mountains"
	mountains.mesh = surface.commit()
	mountains.material_override = _material(Color(0.33, 0.36, 0.28), 1.0)
	add_child(mountains)


func _build_markers() -> void:
	for station: Dictionary in data.get("stations", plan.stations):
		var at := on_ground(float(station.x), float(station.z))
		_marker_box(at + Vector3.UP * 0.3, Vector3(44, 0.6, 5), Color(0.82, 0.82, 0.80))
		_marker_box(at + Vector3(0, 4.0, 3.2), Vector3(0.3, 8.0, 0.3), Color(0.9, 0.9, 0.9))
		_label(at + Vector3.UP * 9.5, "%s  %s" % [station.id, station.serves], Color(1, 1, 1))
		viewpoints.append({"name": "Station %s: %s" % [station.id, station.serves], "at": at + Vector3(0, 0.4, 4.5)})
	for drop: Dictionary in plan.drops:
		var at := on_ground(float(drop.x), float(drop.z))
		_marker_box(at + Vector3.UP * 9.0, Vector3(0.5, 18.0, 0.5), Color(1, 1, 1))
		_label(at + Vector3.UP * 20.0, "%s  drop-off: %s" % [drop.id, drop.area], Color(1, 1, 1))
		viewpoints.append({"name": "Drop-off %s: %s" % [drop.id, drop.area], "at": at + Vector3(2.5, 0.4, 0)})
	for post: Dictionary in data.posts:
		var at := on_ground(float(post.x), float(post.z))
		_marker_box(at + Vector3.UP * 5.0, Vector3(0.5, 10.0, 0.5), Color(0.78, 0.22, 0.2))
		_label(at + Vector3.UP * 11.5, "bot post %s" % post.between, Color(1.0, 0.62, 0.58))
	for mark: Dictionary in data.get("landmarks", plan.landmarks):
		var lift: float = float(mark.get("height", 6.0)) + 8.0
		_label(on_ground(float(mark.x), float(mark.z), lift), str(mark.name), Color(0.96, 0.92, 0.78))
		viewpoints.append({"name": str(mark.name), "at": on_ground(float(mark.x) + 60.0, float(mark.z) + 80.0, 0.4), "look": on_ground(float(mark.x), float(mark.z), lift * 0.4)})
	# What a player meets between fights: scav coves and their patrols, houses a scav may
	# live in, buildings a robot may lie dormant in, streets a robot work site may close.
	var meet: Dictionary = data.get("encounters", {})
	var rust := Color(0.91, 0.47, 0.28)
	var steel := Color(0.43, 0.74, 0.92)
	for cove: Dictionary in meet.get("coves", []):
		var at := on_ground(float(cove.x), float(cove.z))
		_marker_box(at + Vector3.UP * 45.0, Vector3(1.2, 90.0, 1.2), rust)
		_label(at + Vector3.UP * 94.0, "SCAV COVE: %s (crew of %d)" % [cove.name, int(cove.crew)], Color(1.0, 0.74, 0.60), 0.0006)
		viewpoints.append({"name": "Scav cove: %s" % cove.name, "at": on_ground(float(cove.x) + float(cove.radius) + 30.0, float(cove.z) + 24.0, 0.4), "look": at + Vector3.UP * 5.0})
		for step: Array in cove.patrol:
			_marker_box(on_ground(float(step[0]), float(step[1]), 1.1), Vector3(0.5, 2.2, 0.5), rust)
		for post: Array in cove.lookouts:
			_marker_box(on_ground(float(post[0]), float(post[1]), 40.0), Vector3(2.0, 2.0, 2.0), Color(1, 1, 1))
	for home: Array in meet.get("scav_homes", []):
		_marker_box(on_ground(float(home[0]), float(home[1]), 14.0), Vector3(0.7, 5.0, 0.7), rust)
	for nest: Array in meet.get("robot_nests", []):
		_marker_box(on_ground(float(nest[0]), float(nest[1]), 34.0), Vector3(2.4, 2.4, 2.4), steel)
	for station: Array in meet.get("charging_stations", []):
		var at := on_ground(float(station[0]), float(station[1]))
		_label(at + Vector3.UP * 8.0, "robot recharge station: %d bays, %d robots\n%s" % [int(station[2]), int(station[3]), str(station[4]) if station.size() > 4 else ""], Color(0.70, 0.90, 1.0))
		viewpoints.append({"name": "Robot recharge station", "at": at + Vector3(7.0, 0.4, 7.0), "look": at + Vector3.UP * 1.4})
	for site: Array in meet.get("work_sites", []):
		_marker_box(on_ground(float(site[0]), float(site[1]), 1.4), Vector3(4.5, 2.8, 4.5), steel)
	# The named squares and parks are places to jump to as well.
	for space: Dictionary in data.get("spaces", []):
		if not space.has("name"): continue
		_label(on_ground(float(space.x), float(space.z), 9.0), str(space.name), Color(0.86, 0.94, 0.82))
		viewpoints.append({"name": str(space.name), "at": on_ground(float(space.x) - float(space.w) * 0.5 - 4.0, float(space.z) + float(space.d) * 0.5 + 4.0, 0.4), "look": on_ground(float(space.x), float(space.z), 1.5)})
	for district: Dictionary in plan.districts:
		var rect: Array = district.rects[0]
		_label(on_ground((float(rect[0]) + float(rect[2])) * 0.5, (float(rect[1]) + float(rect[3])) * 0.5, 70.0), str(district.name).to_upper(), Color(1, 1, 1), 0.00075)


func _marker_box(at: Vector3, size: Vector3, colour: Color) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	var material := _material(colour)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	instance.material_override = material
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	marker_boxes.append(instance)


func _label(at: Vector3, text: String, colour: Color, pixel := 0.00042) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.pixel_size = pixel
	label.font_size = 32
	label.outline_size = 10
	label.modulate = colour
	label.no_depth_test = true
	add_child(label)
	labels.append(label)


func _spawn_player() -> void:
	if "--parkour" in OS.get_cmdline_user_args(): parkour = true
	if parkour:
		player = ParkourPlayer.new()
		if world != null: world.roof_reach = PARKOUR_REACH
	else:
		player = Player.new()
		player.set("extraction_mode", false)
		# The armed player climbs too: the houses near him are really built at any height, so
		# that a wall, a balcony or a roof in reach is there to be caught.
		if "parkour_enabled" in player:
			player.set("parkour_enabled", true)
			if world != null: world.roof_reach = PARKOUR_REACH
		# His own gun is what the zombies and the robots hear.
		if player.has_signal("shot_fired"):
			player.connect("shot_fired", func() -> void: get_tree().call_group("gunfire_listeners", "on_gunfire", player.global_position + Vector3.UP * 1.5))
		# Killed, he is put back on his feet near where he fell (_tick_restart).
		player.set("restart_handled", true)
		player.connect("died", func() -> void:
			_down_for = 0.0
			_say("You went down."))
	player.name = "BlockoutPlayer"
	player.position = on_ground(0.0, -424.0, 0.4)
	var turn := PI  # look south, down the north avenue to the park
	# "-- --spawn=x,z,turn[,height]" starts somewhere else (turn in degrees: 0 looks north, -90 east;
	# height puts him on a roof instead of the ground).
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--spawn="): continue
		var parts := arg.trim_prefix("--spawn=").split(",")
		if parts.size() >= 2: player.position = on_ground(float(parts[0]), float(parts[1]), 0.4)
		if parts.size() >= 3: turn = deg_to_rad(float(parts[2]))
		# A fourth number is the height to stand at (a rooftop), instead of the ground.
		if parts.size() >= 4: player.position.y = float(parts[3])
	add_child(player)
	player.rotation.y = turn
	if not parkour: _arm_player()
	var camera: Camera3D = player.get("camera")
	if camera != null: camera.far = 20000.0
	if not parkour: _add_chest_light()
	if world != null:
		world.set_viewer(camera if camera != null else player, player)
		for station: Node3D in world.stations:
			for robot: Node in station.robots:
				robot.struck.connect(func(_robot: Node3D, victim: Node3D, damage: float) -> void:
					if victim == player: _say("A robot strikes you: %d damage" % int(damage)))
				robot.downed.connect(func(_robot: Node3D) -> void: _say("The robot is down. Hold E on it to strip it."))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--zombies="): zombies = int(arg.trim_prefix("--zombies="))
	if zombies > 0: _spawn_zombies(zombies)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_dark = ColorRect.new()
	_dark.color = Color(0, 0, 0, 0)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_dark)
	_hud = Label.new()
	# Below the player's own health / ammo / kills row (y 18, 20 px text).
	_hud.position = Vector2(18, 14 if parkour else 52)
	_hud.add_theme_font_size_override("font_size", 17)
	_hud.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(_hud)


const DOWN_SECONDS := 3.6         # from the fall to standing again
const SPARE_MAGAZINES := 4
var _down_for := -1.0
var _steps: Array[Vector3] = []     # where he has stood, newest last, a few metres apart
var _dark: ColorRect

## Hunger (2026-12-16). The park raid's food reserve (extraction_metabolism.gd) now runs in Map 1:
## the loot slice's inventory node already holds one and its Use button already eats from it, with
## each item's own value (canned mackerel 35, a mikan 10). HUNGER on the HUD is its food number.
## Water and energy run at the raid's own rates and show on the inventory screen, as in the raid.
## (default) 3x the raid's food rate: about 90 min from 100 to 0 walking, about 2 h 20 standing,
## about 50 min sprinting the whole time (the reserve's own walk/sprint/heart-rate rule decides).
const HUNGER_PACE := 3.0
const HUNGER_WARN := 20.0
## (default) Health lost per second at hunger 0: a full 100 HP lasts about 6 1/2 minutes.
const STARVE_HP_PER_S := 0.25
## (default) Hunger after standing up again, at least: time to find food before starving again.
const HUNGER_AFTER_RESTART := 30.0
var _hunger_said := 0                 # 0 fed, 1 told he is hungry, 2 told he is starving


func _tick_hunger(delta: float) -> void:
	if parkour or not player.has_method("set_hunger"): return
	var bag := get_tree().get_first_node_in_group("loot_inventory")
	var reserves: Variant = bag.get("metabolism") if bag != null else null
	if reserves == null: return
	if player.alive and not player.fly_mode:
		var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.2
		var before: float = reserves.food
		reserves.tick(delta, {"health_ratio": player.health_ratio(), "moving": moving, "sprinting": bool(player.sprinting),
			"swimming": bool(player.is_swimming), "mantling": bool(player.mantle_active)})
		# Only the food reserve is quickened; water and energy keep the raid's rates.
		if reserves.food < before: reserves.food = maxf(0.0, before - (before - float(reserves.food)) * HUNGER_PACE)
		if reserves.food <= 0.0: player.starve(STARVE_HP_PER_S * delta)
	player.set_hunger(reserves.food)
	var level := 2 if reserves.food <= 0.0 else 1 if reserves.food < HUNGER_WARN else 0
	if level > _hunger_said and player.alive:
		_say("Starving: you are losing health. Eat something from the bag (I)." if level == 2 else "You are getting hungry. Eat something from the bag (I).")
	_hunger_said = level


## What he carries: the UZI, or "-- --gun=hayate" or "--gun=hayate,scope_01" for another gun with
## a sight on it. A full magazine and four more.
func _arm_player() -> void:
	var gun := "uzi"
	var sight := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--infinite-ammo": infinite_ammo = true
		# "-- --guns=akane,raiden_r56:reflex_01": the guns he carries, Y (pad Y) changes between them.
		if arg.begins_with("--guns="):
			for entry: String in arg.trim_prefix("--guns=").split(","):
				var bits := entry.split(":")
				if not Player.WeaponCatalog.available(bits[0]): continue
				var optic := bits[1] if bits.size() > 1 and Player.WeaponCatalog.compatible(bits[0], bits[1]) else ""
				var size := int(Player.WeaponCatalog.weapon(bits[0]).magazine)
				carried.append({"id": bits[0], "optic": optic, "ammo": size, "reserve": _spare_rounds(size), "chambered": true})
		if not arg.begins_with("--gun="): continue
		var parts := arg.trim_prefix("--gun=").split(",")
		if Player.WeaponCatalog.available(parts[0]): gun = parts[0]
		if parts.size() > 1 and Player.WeaponCatalog.compatible(gun, parts[1]): sight = parts[1]
	if not carried.is_empty():
		_carried_index = 0
		var first: Dictionary = carried[0]
		player.apply_weapon_loadout(str(first.id), first.duplicate())
		return
	var holds := int(Player.WeaponCatalog.weapon(gun).magazine)
	player.apply_weapon_loadout(gun, {"optic": sight, "ammo": holds, "reserve": _spare_rounds(holds), "chambered": true})


## The guns he carries when more than one is asked for, each keeping its own rounds.
var carried: Array[Dictionary] = []
var _carried_index := -1
## "-- --infinite-ammo": the spare rounds never run out (he still reloads).
var infinite_ammo := false


## Puts the gun in his hands away and takes out the next one he carries.
func _next_gun() -> void:
	if not is_instance_valid(player) or not player.alive: return
	if player.reloading or player.mantle_active or bool(player.get("weapon_transition_pending")): return
	# Y cycles the guns, then a found crowbar (owner, 2026-12-16, for the pad): with the bar in
	# hand, Y puts it away and the first gun comes back.
	var bag := get_tree().get_first_node_in_group("loot_inventory")
	var hold: Node = bag.get("hold") if bag != null else null
	if hold != null and bool(hold.get("drawn")):
		hold.call("holster")
		_carried_index = carried.size() - 1   # so the step below lands on the first gun
	elif hold != null and _carried_index == carried.size() - 1 and bag.has_method("bar_indices") and not (bag.call("bar_indices") as Array).is_empty():
		var now_gun: Dictionary = carried[_carried_index]
		now_gun.ammo = int(player.ammo)
		now_gun.reserve = int(player.reserve)
		now_gun.chambered = bool(player.get("chambered"))
		if bool(hold.call("draw")): return
	if carried.size() < 2: return
	var now: Dictionary = carried[_carried_index]
	now.ammo = int(player.ammo)
	now.reserve = int(player.reserve)
	now.chambered = bool(player.get("chambered"))
	_carried_index = (_carried_index + 1) % carried.size()
	var next: Dictionary = carried[_carried_index]
	if player.apply_weapon_loadout(str(next.id), next.duplicate()):
		_say(str(Player.WeaponCatalog.weapon(str(next.id)).get("title", next.id)))


## For trying sights: the gun in his hands takes the next sight it is offered, then irons, and
## the sight's name shows for a moment. The gun keeps its rounds.
func _next_sight() -> void:
	if not is_instance_valid(player) or not player.alive or str(player.weapon_id).is_empty(): return
	if player.reloading or player.mantle_active or bool(player.get("weapon_transition_pending")): return
	var gun := str(player.weapon_id)
	var choices: Array[String] = [""]
	choices.append_array(Player.WeaponCatalog.offered_optics(gun))
	if choices.size() < 2: return
	var now := str(player.uzi_viewmodel.get("optic_id")) if is_instance_valid(player.uzi_viewmodel) and "optic_id" in player.uzi_viewmodel else ""
	var next: String = choices[(choices.find(now) + 1) % choices.size()]
	var record := {"optic": next, "ammo": int(player.ammo), "reserve": int(player.reserve), "chambered": bool(player.get("chambered"))}
	if not player.apply_weapon_loadout(gun, record): return
	if _carried_index >= 0 and _carried_index < carried.size(): carried[_carried_index].optic = next
	var title := "IRON SIGHTS" if next.is_empty() else str(Player.WeaponCatalog.optic(next).title)
	if player.has_method("show_sight_note"): player.show_sight_note(title)
	else: _say(title)


## Zombies that keep coming: "-- --zombies=30 --zombie-respawn". The count is kept topped up; a new
## one walks in from 25 to 45 m off, where he is not looking, and never inside a building. Bodies
## that have lain a while out of his sight are cleared away, so the street does not fill up.
var zombie_respawn := false
var _zombie_holder: Node3D
var _zombie_serial := 0
var _respawn_clock := 0.0
var _dead_since: Dictionary = {}

func _tick_zombies(delta: float) -> void:
	if not zombie_respawn or _zombie_holder == null or not is_instance_valid(player): return
	_respawn_clock -= delta
	if _respawn_clock > 0.0: return
	_respawn_clock = 0.8
	var camera: Camera3D = player.get("camera")
	var alive := 0
	for one: Node in _zombie_holder.get_children():
		# (Blood and loose limbs are put beside the zombies; only the zombies count.)
		if not one is Node3D or not one.has_method("is_alive"): continue
		if one.is_alive():
			alive += 1
			continue
		var since: float = float(_dead_since.get(one, Time.get_ticks_msec() / 1000.0))
		_dead_since[one] = since
		var seen := camera != null and not camera.is_position_behind((one as Node3D).global_position) and camera.global_position.distance_to((one as Node3D).global_position) < 60.0
		if Time.get_ticks_msec() / 1000.0 - since > 20.0 and not seen:
			_dead_since.erase(one)
			one.queue_free()
	# One or two a beat while short, so they arrive as a stream, not all at once.
	for k: int in mini(2, zombies - alive):
		_spawn_one_away()


func _spawn_one_away() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 90210 + _zombie_serial * 7919
	var look := -player.global_transform.basis.z
	for attempt: int in 24:
		var turn := dice.randf_range(0.0, TAU)
		var way := Vector3(sin(turn), 0.0, cos(turn))
		if way.dot(look) > 0.25: continue        # not where he is looking
		var at: Vector3 = player.global_position + way * dice.randf_range(25.0, 45.0)
		if world != null and world.solid_at(at.x, at.z): continue
		var ground := on_ground(at.x, at.z, 0.15)
		if absf(ground.y - player.global_position.y) > 6.0: continue
		_add_zombie(ground, dice.randf() * TAU)
		return


func _add_zombie(at: Vector3, turn: float) -> void:
	var one: CharacterBody3D = Zombie.new()
	one.name = "Zombie_%d" % _zombie_serial
	one.seed_number = 1000 + _zombie_serial * 37
	_zombie_serial += 1
	one.target = player
	# Placed before it enters the world, not after: a body added at the origin and then moved
	# far in one tick hands its speed to anyone standing on it, as a moving floor would.
	one.position = at
	one.rotation.y = turn
	_zombie_holder.add_child(one)
	one.struck.connect(func(_victim: Node3D, damage: float, how: String) -> void:
		_say("A zombie %s you: %d damage" % ["bites" if how == "bite" else "grabs", int(damage)]))


func _spare_rounds(holds: int) -> int:
	return maxi(holds * SPARE_MAGAZINES, 20)


## Keeps the trail he has walked, and after a fall stands him up again on it: the last place on
## it with no zombie near, so he is neither sent across the map nor put back into their hands.
func _tick_restart(delta: float) -> void:
	if parkour or not "restart_handled" in player: return
	if player.alive:
		if _dark.color.a > 0.0: _dark.color.a = maxf(0.0, _dark.color.a - delta * 1.8)
		if player.is_on_floor() and not player.fly_mode and not player.is_swimming and not player.mantle_active:
			if _steps.is_empty() or _steps.back().distance_to(player.global_position) > 3.0:
				_steps.append(player.global_position)
				if _steps.size() > 60: _steps.pop_front()
		return
	if _down_for < 0.0: return
	_down_for += delta
	_dark.color.a = smoothstep(DOWN_SECONDS - 1.4, DOWN_SECONDS - 0.3, _down_for)
	if _down_for < DOWN_SECONDS: return
	_down_for = -1.0
	var fell: Vector3 = player.global_position
	var at := _restart_place(fell)
	player.restart_at(at + Vector3.UP * 0.05, _spare_rounds(int(player.mag_size)))
	var bag := get_tree().get_first_node_in_group("loot_inventory")
	if bag != null and bag.get("metabolism") != null:
		bag.metabolism.food = maxf(float(bag.metabolism.food), HUNGER_AFTER_RESTART)
	if world != null: world.cut()
	var back := fell - at
	if Vector2(back.x, back.z).length() > 1.0: player.rotation.y = atan2(-back.x, -back.z)
	_say("Back on your feet, %.0f m from where you fell." % Vector2(back.x, back.z).length())


func _restart_place(fell: Vector3) -> Vector3:
	var best := _steps[0] if not _steps.is_empty() else fell
	var best_gap := -1.0
	for n: int in range(_steps.size() - 1, -1, -1):
		var at := _steps[n]
		if not player._body_capsule_clear(at + Vector3.UP * 0.05): continue
		var gap := 60.0
		for one: Node in get_tree().get_nodes_in_group("zombies"):
			if one is Node3D and one.is_alive(): gap = minf(gap, (one as Node3D).global_position.distance_to(at))
		if gap >= 16.0 and at.distance_to(fell) < 80.0: return at
		if gap > best_gap:
			best_gap = gap
			best = at
	return best


## Zombies down the street the player is looking along, from 14 m out, a few metres apart and
## not in a row, each with its own seed. They hunt the player. A hit on the player is said on
## the screen (this body has no health yet).
func _spawn_zombies(count: int) -> void:
	var ahead := -player.global_transform.basis.z
	var across := player.global_transform.basis.x
	var dice := RandomNumberGenerator.new()
	dice.seed = 4711
	var holder := Node3D.new()
	holder.name = "Zombies"
	add_child(holder)
	_zombie_holder = holder
	if "--zombie-respawn" in OS.get_cmdline_user_args(): zombie_respawn = true
	for n: int in count:
		var at: Vector3 = player.global_position + ahead * (14.0 + float(n) * dice.randf_range(2.2, 4.0)) + across * dice.randf_range(-2.0, 2.0)
		_add_zombie(on_ground(at.x, at.z, 0.15), dice.randf() * TAU)


func district_at(point: Vector3) -> String:
	for district: Dictionary in plan.districts:
		for rect: Array in district.rects:
			if point.x >= float(rect[0]) and point.x < float(rect[2]) and point.z >= float(rect[1]) and point.z < float(rect[3]):
				return str(district.name)
	return "outside the map"


func _process(delta: float) -> void:
	if _hud == null or not is_instance_valid(player): return
	_tick_restart(delta)
	_tick_hunger(delta)
	_tick_chest_light()
	_tick_zombies(delta)
	if infinite_ammo and is_instance_valid(player) and int(player.reserve) < int(player.mag_size) * 4: player.reserve = int(player.mag_size) * 4
	var at := player.global_position
	var nearest := ""
	var best := INF
	for station: Dictionary in data.get("stations", plan.stations):
		var gap := Vector2(at.x - float(station.x), at.z - float(station.z)).length()
		if gap < best: best = gap; nearest = str(station.id)
	var text := "%s   x %.0f  z %.0f\nNearest station %s: %.0f m (about %.1f min on foot)\nF3 fly · Shift fast · [ ] jump to places · L map marks · Esc mouse" % [district_at(at), at.x, at.z, nearest, best, best * 1.3 / 3.85 / 60.0]
	if parkour:
		text += "\nPARKOUR  ·  Space: jump, vault, climb (hold W in the air to catch a ledge)  ·  Shift: sprint  ·  Ctrl: slide at a sprint, roll on a long drop\nlast move: %s   tiles knocked off: %d" % [str(player.get("last_move")), int(player.get("tiles_knocked"))]
	elif player.get("parkour_enabled"):
		text += "\nSpace: jump, vault, climb (hold W in the air to catch a ledge)  -  Shift: sprint  -  Ctrl: crouch, slide at a sprint, roll on a long drop, back off an edge to hang"
	if world != null:
		# Doors and windows of the real houses, used the way the test yard uses them.
		_message_time = maxf(_message_time - delta, 0.0)
		var prompt := ""
		var target := _nearest_target()
		if target != null and not player.fly_mode:
			prompt = str(target.interaction_prompt(player)) if target.has_method("interaction_prompt") else ""
			# (E on the keyboard, RB on the pad: the game's own "interact" action.)
			if (Input.is_key_pressed(KEY_E) or Input.is_action_pressed("sr_interact")) and target.has_method("hold_interact"):
				var done: float = target.hold_interact(player, delta)
				if done > 0.0 and done < 1.0: prompt += "   %d%%" % int(done * 100.0)
		var bar_hint := "C crowbar" if get_tree().get_first_node_in_group("loot_inventory") == null else "I / Tab bag · F take all · V crowbar, left mouse swing · H bandage"
		text += "\nE use / hold · left mouse shoot · %s (%s)   ·   houses with insides %d, seen from outside %d\n%s\n%s" % [
			bar_hint, "carried" if bool(player.get_meta("has_crowbar", false)) else "not carried", world.count(World.Level.FULL), world.count(World.Level.LOOK), prompt, _message if _message_time > 0.0 else ""]
	_hud.text = text


func _say(text: String) -> void:
	_message = text
	_message_time = 4.0


## The door, window or downed robot the player could use from where he stands.
func _nearest_target() -> Node3D:
	var best: Node3D = null
	var gap := INF
	for target: Node in get_tree().get_nodes_in_group("building_access_targets"):
		if not target.has_method("interaction_distance"): continue
		var d: float = target.interaction_distance(player)
		if d < gap:
			gap = d
			best = target
	return best


## One shot along the view, the way the test yard fires one: a ray, and the hit thing is told.
func _shoot() -> void:
	var camera: Camera3D = player.get("camera")
	if camera == null: return
	var from := camera.global_position
	var direction := -camera.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 120.0)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	get_tree().call_group("gunfire_listeners", "on_gunfire", from)
	if hit.is_empty(): return
	var what: Object = hit.collider
	for _step: int in 3:      # the thing hit, or what it belongs to
		if what == null: return
		if what.has_method("receive_bullet_hit"):
			what.receive_bullet_hit(30.0, player, hit.position, direction)
			return
		if what.has_method("bullet_hit"):
			what.bullet_hit(30.0, player, hit.position, direction)
			return
		what = (what as Node).get_parent() if what is Node else null


## A body-worn light clipped to the chest strap (owner, 2026-12-16: "a flashlight on my player's
## chest"). G switches it. It hangs on the body, not the eyes: it follows where he faces and only
## part of where he looks up or down, as a light on a vest does. Off at start.
var _chest_light: SpotLight3D
const CHEST_LIGHT_PITCH_SHARE := 0.55

func _add_chest_light() -> void:
	_chest_light = SpotLight3D.new()
	_chest_light.name = "ChestLight"
	_chest_light.position = Vector3(-0.08, 1.30, -0.16)   # left chest, in front of the sternum
	_chest_light.spot_range = 38.0
	_chest_light.spot_angle = 28.0
	_chest_light.spot_angle_attenuation = 1.6
	_chest_light.spot_attenuation = 1.4
	_chest_light.light_energy = 2.2
	_chest_light.light_color = Color(1.0, 0.95, 0.88)      # neutral white LED, slightly warm
	_chest_light.shadow_enabled = true
	_chest_light.visible = false
	player.add_child(_chest_light)

func _tick_chest_light() -> void:
	if _chest_light == null or not _chest_light.visible: return
	var camera: Camera3D = player.get("camera")
	var pitch := camera.global_rotation.x if camera != null else 0.0
	_chest_light.rotation = Vector3(pitch * CHEST_LIGHT_PITCH_SHARE, 0.0, 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_G and _chest_light != null:
		_chest_light.visible = not _chest_light.visible
		return
	# Pad: D-pad down (the owner's pick). Its other jobs stay: zoom out when aimed through a scope,
	# and "lower weapon", which only works in raids (extraction_mode), not in Map 1.
	if event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_DPAD_DOWN and _chest_light != null and is_instance_valid(player) and not bool(player.get("ads")):
		_chest_light.visible = not _chest_light.visible
	if world != null and is_instance_valid(player) and not player.fly_mode and event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		# (The weapon-free body has no gun, so the map fires a test shot for it. The real player
		# fires his own: with both, every click was two shots.)
		if parkour: _shoot()
		return
	# RB on the pad opens and uses things, as E does on the keyboard.
	if event is InputEventJoypadButton and event.is_action_pressed("sr_interact", false):
		if world != null and is_instance_valid(player) and not player.fly_mode:
			var near_thing := _nearest_target()
			if near_thing != null and near_thing.has_method("interact"): near_thing.interact(player)
		return
	# Y on the keyboard or the pad: the next gun he carries.
	if event.is_action_pressed("sr_weapon_next", false) and not event.is_echo():
		_next_gun()
		return
	# T on the keyboard, View on the pad: the next sight the gun in his hands takes (docs/SIGHTS.md).
	if (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_T) or (event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_BACK):
		_next_sight()
		return
	if not (event is InputEventKey and event.pressed and not event.echo): return
	match (event as InputEventKey).keycode:
		KEY_L:
			_show_markers(not debug_markers)
		KEY_BRACKETRIGHT: _jump(1)
		KEY_BRACKETLEFT: _jump(-1)
		KEY_E:
			if world != null and is_instance_valid(player) and not player.fly_mode:
				var target := _nearest_target()
				if target != null and target.has_method("interact"): target.interact(player)
		KEY_C:
			# The stand-in crowbar, only when the loot slice is not installed: with it, a real
			# crowbar has to be found, and C is the roll key.
			if world != null and is_instance_valid(player) and get_tree().get_first_node_in_group("loot_inventory") == null:
				player.set_meta("has_crowbar", not bool(player.get_meta("has_crowbar", false)))


func _jump(step: int) -> void:
	if viewpoints.is_empty() or not is_instance_valid(player): return
	_view_index = posmod(_view_index + step, viewpoints.size())
	var view: Dictionary = viewpoints[_view_index]
	if player.get("parkour_enabled"): player.parkour.reset(player)
	player.global_position = view.at
	player.velocity = Vector3.ZERO
	if world != null: world.cut()
	if view.has("look"):
		var flat: Vector3 = (view.look as Vector3) - player.global_position
		player.rotation.y = atan2(-flat.x, -flat.z)
	print("MAP1_BLOCKOUT at ", view.name)
