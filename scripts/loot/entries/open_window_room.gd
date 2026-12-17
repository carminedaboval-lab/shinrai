extends RefCounted
## A top-floor window left open in a three-floor stand-in building, with a real room behind it
## (part C of the loot slice). The window is over a kit house's roof, close enough that a climber
## on that roof gets in (the places were measured: tests/probe_loot_entries_measure.gd).
##
## A stand-in building is one box of a MultiMesh, drawn with map1_box_wall.gdshader from its place
## in the box (its size from the instance transform, its finish from the instance colour and custom
## data). The replacement keeps all of that: the box is taken out of the map's MultiMesh and drawn
## again by a MultiMesh of one instance with the very same transform, colour, custom data and
## material, whose mesh is the same unit box with the window's hole cut in it. Every face that
## was there is drawn by the same shader from the same numbers, so the building looks as it did,
## less the hole. It is all built when the map loads: nothing is swapped while anyone looks.
##
## Behind the hole: the window (an aluminium sliding window, one sash slid over the other, which is
## how a window is left open in Japan), the reveal, and one room of the top floor (floor, walls,
## ceiling, skirting, a ceiling light, a door to the rest of the floor that will not open, and a
## little furniture with something in it). The map's solid box is cut down to the floors below; the
## top floor is solid round the room.
##
## Where the facade already put a window there (map1_facades.gd `placed`), that window's pane is
## taken out of its MultiMesh, so the real window stands in its place; elsewhere the window is new
## in a wall the facade left blank because the neighbour's box was taller than the sill (the kit
## house's pitched roof is in fact well below it).

const LootApi := preload("res://scripts/loot/loot_api.gd")
const BoardSet := preload("res://scripts/loot/entries/board_set.gd")
const Facades := preload("res://scripts/map1/map1_facades.gd")
const Geometry := preload("res://scripts/building_access/geometry.gd")
const KitWindow := preload("res://scripts/interior_kit/window.gd")
const EntryContainer := preload("res://scripts/loot/entries/entry_container.gd")
const JammedDoor := preload("res://scripts/loot/entries/jammed_door.gd")

## The facade's sash window (map1_facades.gd UNITS.sash): width, height, sill above the floor.
const SASH := Vector3(1.65, 1.25, 0.90)
## (defaults) Outer wall, floor slab, the room's size, the window's parts.
const WALL := 0.20
const SLAB := 0.22
const ROOM_HALF := 1.6
const ROOM_DEEP := 2.9
const REVEAL := 0.06              # the wall's finish turns this far into the opening
const FRAME_FACE := 0.035
const FRAME_DEEP := 0.07
const SASH_BAR := 0.03
## The render layer the room's own faces are also on, so its bounce light touches nothing else.
## (Layer 17: no other script in the repo uses it.)
const INSIDE_LAYER := 1 << 16

## Colours (sRGB) of what is inside.
const PLASTER := Color(0.80, 0.78, 0.73)
const CEILING := Color(0.87, 0.86, 0.83)
const SKIRTING := Color(0.36, 0.29, 0.22)
const FLOORING := Color(0.50, 0.41, 0.32)
const ALUMINIUM := Color(0.60, 0.61, 0.60)
const DOOR_LEAF := Color(0.64, 0.55, 0.43)
const STEEL_RACK := Color(0.72, 0.73, 0.71)
const KRAFT := Color(0.60, 0.46, 0.31)
const CHEST := Color(0.47, 0.34, 0.23)

## What the containers here may hold (ids from LootApi.PLACEABLE): [id, chance, most]. A store room
## over a shop holds the shop's stock; a bedroom chest of drawers what a chest of drawers holds.
const STOCK := {
	"store": [["bottled_water_closed", 0.55, 3], ["cup_noodles", 0.5, 4], ["retort_curry", 0.35, 3], ["canned_mackerel", 0.3, 2],
		["bottled_tea", 0.35, 2], ["rice_crackers", 0.3, 2], ["adhesive_plasters", 0.2, 1]],
	"bedroom": [["gloves_winter", 0.35, 1], ["painkillers", 0.35, 1], ["bandage", 0.3, 2], ["torch", 0.15, 1]],
}

static var _plain: StandardMaterial3D
static var _metal: StandardMaterial3D


static func _plain_material() -> StandardMaterial3D:
	if _plain == null:
		_plain = StandardMaterial3D.new()
		_plain.vertex_color_use_as_albedo = true
		_plain.roughness = 0.9
	return _plain


static func _metal_material() -> StandardMaterial3D:
	if _metal == null:
		_metal = StandardMaterial3D.new()
		_metal.vertex_color_use_as_albedo = true
		_metal.metallic = 0.65
		_metal.roughness = 0.38
	return _metal


## Builds one open window and its room. Returns {ok, report, ...}.
static func build(map: Node3D, parent: Node3D, entry: Dictionary) -> Dictionary:
	var index := int(entry.box)
	var boxes: Array = map.data.boxes
	var box: Array = boxes[index]
	var kind := str(map.data.kinds[int(box[7])])
	var what := Facades.facade_kind(kind, box)
	var facades: Node3D = map.get_node_or_null("Facades")
	var report := {"box": index, "side": int(entry.side), "at": float(entry.at)}
	if what == "" or facades == null or not (facades.get("_skins") as Dictionary).has(index):
		report["why"] = "not a dressed stand-in building"
		return {"ok": false, "report": report}
	var W := float(box[3])
	var H := float(box[4])
	var D := float(box[5])
	var base := float(box[1])
	var turn := Basis(Vector3.UP, deg_to_rad(float(box[6])))
	var frame := Transform3D(turn, Vector3(float(box[0]), base, float(box[2])))
	# The facade's own floors, so the window sits where its windows sit.
	var storey := float(Facades.KINDS[what].storey)
	var floors := maxi(1, roundi((H - Facades.ROOF_ZONE) / storey))
	storey = (H - Facades.ROOF_ZONE) / float(floors)
	var f := float(floors - 1) * storey                 # the top floor, above the box's foot
	var sill := f + SASH.z
	var head := sill + SASH.y
	var ceiling := f + storey - SLAB
	var side := int(entry.side)
	var out: Vector3 = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][side]
	var along := Vector3(out.z, 0, -out.x)
	var wid := W if side % 2 == 0 else D
	var deep := D if side % 2 == 0 else W
	var at := float(entry.at)
	var w := SASH.x
	# Side coordinates (u along the wall, y up, d in from its face) to the box's own space.
	var to_local := func(u: float, y: float, d: float) -> Vector3: return out * (deep * 0.5 - d) + along * u + Vector3.UP * y
	# The facade windows of this wall at the top floor: one may be this one; the others the room
	# must keep clear of.
	var wall_mid := frame * (out * deep * 0.5)
	var using_facade := false
	var others: Array[float] = []
	for unit: Array in facades.placed:
		if int(unit[0]) != index: continue
		var u_out: Vector3 = unit[3]
		if u_out.dot(turn * out) < 0.9: continue
		var foot: Vector3 = unit[2]
		if absf(foot.y - (base + sill)) > 0.3 and absf(foot.y - (base + f)) > 0.3: continue
		var offset := (foot - wall_mid).dot(turn * along)
		if absf(offset - at) < 0.1 and str(unit[1]) == "sash": using_facade = true
		else: others.append(offset)
	# The room: along the wall either side of the window, clear of the corners and other windows.
	var u0 := maxf(at - ROOM_HALF, -wid * 0.5 + 0.6)
	var u1 := minf(at + ROOM_HALF, wid * 0.5 - 0.6)
	for o: float in others:
		if o > at: u1 = minf(u1, o - 0.85 - 0.3)
		else: u0 = maxf(u0, o + 0.85 + 0.3)
	var d0 := WALL
	var d1 := WALL + minf(ROOM_DEEP, deep - 1.4)
	if u1 - u0 < w + 0.4 or at - w * 0.5 < u0 + 0.05 or at + w * 0.5 > u1 - 0.05:
		report["why"] = "no room for the window here"
		return {"ok": false, "report": report}
	report.merge({"floors": floors, "storey": snappedf(storey, 0.01), "sill_y": snappedf(base + sill, 0.01), "facade_window": using_facade, "room": [snappedf(u1 - u0, 0.01), snappedf(d1 - d0, 0.01)]})

	var holder := Node3D.new()
	holder.name = "OpenWindow_%d" % index
	parent.add_child(holder)

	# ---- the building drawn again, with the hole -------------------------------------------
	var skin: Array = facades._skins[index]
	var source := map.get_node_or_null("Boxes_" + kind.replace("-", "_shut")) as MultiMeshInstance3D
	var shell := BoardSet._arrays()
	var unit_of := func(p: Vector3) -> Vector3: return Vector3(p.x / W, (p.y - H * 0.5) / H, p.z / D)
	for face: int in 4:
		var f_out: Vector3 = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][face]
		var f_along := Vector3(f_out.z, 0, -f_out.x)
		var f_wid := W if face % 2 == 0 else D
		var f_deep := D if face % 2 == 0 else W
		var pieces: Array[Rect2] = [Rect2(-f_wid * 0.5, 0.0, f_wid, H)]
		if face == side: pieces = Geometry.cut(pieces, Rect2(at - w * 0.5, sill, w, SASH.y))
		for r: Rect2 in pieces:
			var pts: Array = []
			for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				pts.append(unit_of.call(f_out * f_deep * 0.5 + f_along * c.x + Vector3.UP * c.y))
			BoardSet._poly(shell, Transform3D.IDENTITY, pts, [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], f_out)
	for top: float in [-1.0, 1.0]:
		var y := 0.5 * top
		BoardSet._poly(shell, Transform3D.IDENTITY, [Vector3(-0.5, y, -0.5), Vector3(0.5, y, -0.5), Vector3(0.5, y, 0.5), Vector3(-0.5, y, 0.5)],
			[Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3.UP * top)
	var shell_mesh := _commit(shell, source.material_override if source != null else _plain_material())
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = shell_mesh
	multimesh.instance_count = 1
	multimesh.set_instance_transform(0, Transform3D(turn * Basis.from_scale(Vector3(W, H, D)), Vector3(float(box[0]), base + H * 0.5, float(box[2]))))
	multimesh.set_instance_color(0, skin[0])
	multimesh.set_instance_custom_data(0, skin[1])
	var drawn := MultiMeshInstance3D.new()
	drawn.name = "Building"
	drawn.multimesh = multimesh
	holder.add_child(drawn)
	map.set_box_drawn(index, false)
	if using_facade: report["panes_hidden"] = _hide_pane(facades, frame * to_local.call(at, sill, 0.0), turn * out)

	# ---- solid: the floors below, and the top floor round the room ---------------------------
	var solid: CollisionShape3D = map._box_shape[index]
	if solid != null:
		(solid.shape as BoxShape3D).size = Vector3(W, f, D)
		solid.position = Vector3(float(box[0]), base + f * 0.5, float(box[2]))
	var body := StaticBody3D.new()
	body.name = "TopFloorSolid"
	body.collision_layer = 1
	body.collision_mask = 0
	holder.add_child(body)
	body.transform = frame
	var room_rect := _rect(to_local, u0, u1, d0, d1)
	var room_to_face := _rect(to_local, u0, u1, 0.0, d1)
	var rest: Array[Rect2] = _cut(Rect2(-W * 0.5, -D * 0.5, W, D), room_to_face)
	for r: Rect2 in rest: _solid(body, Vector3(r.get_center().x, (f + H) * 0.5, r.get_center().y), Vector3(r.size.x, H - f, r.size.y))
	# The wall in front of the room, round the hole.
	_solid_side(body, to_local, u0, u1, f, sill, 0.0, d0)
	_solid_side(body, to_local, u0, u1, head, H, 0.0, d0)
	_solid_side(body, to_local, u0, at - w * 0.5, sill, head, 0.0, d0)
	_solid_side(body, to_local, at + w * 0.5, u1, sill, head, 0.0, d0)
	# The ceiling and the roof over the room.
	_solid(body, Vector3(room_rect.get_center().x, (ceiling + H) * 0.5, room_rect.get_center().y), Vector3(room_rect.size.x, H - ceiling, room_rect.size.y))
	# The two sashes, slid together over one half of the window.
	_solid_side(body, to_local, at, at + w * 0.5, sill, head, REVEAL, REVEAL + FRAME_DEEP)

	# ---- inside ------------------------------------------------------------------------------
	var plain := BoardSet._arrays()
	var wood := BoardSet._arrays()
	var metal := BoardSet._arrays()
	var glass := BoardSet._arrays()
	var dice := LootApi.dice_for(LootApi.key_for(index, "w_room"))
	var lin := func(c: Color) -> Color:
		var l := c.srgb_to_linear()
		return Color(l.r, l.g, l.b, 1.0)
	var quad := func(into: Dictionary, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, colour: Color, uv_scale: float) -> void:
		var uvs := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
		if uv_scale > 0.0: uvs = [Vector2(a.x, a.z) / uv_scale, Vector2(b.x, b.z) / uv_scale, Vector2(c.x, c.z) / uv_scale, Vector2(d.x, d.z) / uv_scale]
		BoardSet._poly(into, Transform3D.IDENTITY, [a, b, c, d], [colour, colour, colour, colour], uvs, n)
	# A box in side coordinates: u, y, d ranges.
	var block := func(into: Dictionary, ua: float, ub: float, ya: float, yb: float, da: float, db: float, colour: Color) -> void:
		var c := []
		for k: int in 8: c.append(to_local.call(ua if (k & 1) == 0 else ub, ya if (k & 2) == 0 else yb, da if (k & 4) == 0 else db))
		var faces := [[0, 2, 6, 4, -along], [1, 5, 7, 3, along], [0, 4, 5, 1, Vector3.DOWN], [2, 3, 7, 6, Vector3.UP], [0, 1, 3, 2, out], [4, 6, 7, 5, -out]]
		for q: Array in faces: BoardSet._poly(into, Transform3D.IDENTITY, [c[q[0]], c[q[1]], c[q[2]], c[q[3]]], [colour, colour, colour, colour],
			[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], q[4])
	var P: Color = lin.call(PLASTER)
	# Floor, ceiling.
	quad.call(wood, to_local.call(u0, f, d0), to_local.call(u1, f, d0), to_local.call(u1, f, d1), to_local.call(u0, f, d1), Vector3.UP, lin.call(FLOORING), 0.85)
	quad.call(plain, to_local.call(u0, ceiling, d0), to_local.call(u1, ceiling, d0), to_local.call(u1, ceiling, d1), to_local.call(u0, ceiling, d1), Vector3.DOWN, lin.call(CEILING), 0.0)
	# The walls, facing into the room.
	quad.call(plain, to_local.call(u0, f, d1), to_local.call(u1, f, d1), to_local.call(u1, ceiling, d1), to_local.call(u0, ceiling, d1), out, P, 0.0)
	quad.call(plain, to_local.call(u0, f, d0), to_local.call(u0, f, d1), to_local.call(u0, ceiling, d1), to_local.call(u0, ceiling, d0), along, P, 0.0)
	quad.call(plain, to_local.call(u1, f, d0), to_local.call(u1, f, d1), to_local.call(u1, ceiling, d1), to_local.call(u1, ceiling, d0), -along, P, 0.0)
	for r: Rect2 in _cut(Rect2(u0, f, u1 - u0, ceiling - f), Rect2(at - w * 0.5, sill, w, SASH.y)):
		quad.call(plain, to_local.call(r.position.x, r.position.y, d0), to_local.call(r.end.x, r.position.y, d0), to_local.call(r.end.x, r.end.y, d0), to_local.call(r.position.x, r.end.y, d0), -out, P, 0.0)
	# The reveal: the wall's own finish for the first few centimetres, then the frame, then plaster.
	var outside := Color((skin[0] as Color).r, (skin[0] as Color).g, (skin[0] as Color).b, 1.0)
	for part: Array in [[0.0, REVEAL, outside], [REVEAL + FRAME_DEEP, d0, P]]:
		var da: float = part[0]
		var db: float = part[1]
		var col: Color = part[2]
		quad.call(plain, to_local.call(at - w * 0.5, sill, da), to_local.call(at - w * 0.5, sill, db), to_local.call(at - w * 0.5, head, db), to_local.call(at - w * 0.5, head, da), along, col, 0.0)
		quad.call(plain, to_local.call(at + w * 0.5, sill, da), to_local.call(at + w * 0.5, sill, db), to_local.call(at + w * 0.5, head, db), to_local.call(at + w * 0.5, head, da), -along, col, 0.0)
		quad.call(plain, to_local.call(at - w * 0.5, head, da), to_local.call(at + w * 0.5, head, da), to_local.call(at + w * 0.5, head, db), to_local.call(at - w * 0.5, head, db), Vector3.DOWN, col, 0.0)
		quad.call(plain, to_local.call(at - w * 0.5, sill, da), to_local.call(at + w * 0.5, sill, da), to_local.call(at + w * 0.5, sill, db), to_local.call(at - w * 0.5, sill, db), Vector3.UP, col, 0.0)
	# Skirting round the floor (not across the door).
	var S: Color = lin.call(SKIRTING)
	var door_u := u0 + 0.25 + 0.42 if dice.randf() < 0.5 else u1 - 0.25 - 0.42
	block.call(plain, u0, u1, f, f + 0.06, d0, d0 + 0.012, S)
	block.call(plain, u0, u0 + 0.012, f, f + 0.06, d0, d1, S)
	block.call(plain, u1 - 0.012, u1, f, f + 0.06, d0, d1, S)
	block.call(plain, u0, door_u - 0.45, f, f + 0.06, d1 - 0.012, d1, S)
	block.call(plain, door_u + 0.45, u1, f, f + 0.06, d1 - 0.012, d1, S)
	# Interior sill board, and the metal flashing outside under the frame.
	block.call(wood, at - w * 0.5 - 0.03, at + w * 0.5 + 0.03, sill - 0.02, sill, REVEAL + FRAME_DEEP, d0 + 0.03, lin.call(Color(0.55, 0.42, 0.30)))
	var A: Color = lin.call(ALUMINIUM)
	block.call(metal, at - w * 0.5, at + w * 0.5, sill - 0.012, sill + 0.004, -0.035, REVEAL + 0.01, A)
	# The window frame, and the two sashes stacked over the right half (from inside: one slid over
	# the other), the left half open.
	block.call(metal, at - w * 0.5, at - w * 0.5 + FRAME_FACE, sill, head, REVEAL, REVEAL + FRAME_DEEP, A)
	block.call(metal, at + w * 0.5 - FRAME_FACE, at + w * 0.5, sill, head, REVEAL, REVEAL + FRAME_DEEP, A)
	block.call(metal, at - w * 0.5, at + w * 0.5, head - FRAME_FACE, head, REVEAL, REVEAL + FRAME_DEEP, A)
	block.call(metal, at - w * 0.5, at + w * 0.5, sill, sill + FRAME_FACE * 0.6, REVEAL, REVEAL + FRAME_DEEP, A)
	var sash_w := (w - FRAME_FACE * 2.0) * 0.5 + 0.02
	# (Each sash stands 3 mm clear of the frame all round: it runs in the frame's track, and faces that
	# met exactly flickered against each other.)
	var sash_a := at + w * 0.5 - FRAME_FACE - sash_w
	var sash_b := at + w * 0.5 - FRAME_FACE - 0.003
	var sy0 := sill + FRAME_FACE * 0.6 + 0.003
	var sy1 := head - FRAME_FACE - 0.003
	for track: Array in [[REVEAL + 0.012, REVEAL + 0.034], [REVEAL + 0.038, REVEAL + 0.060]]:
		var ta: float = track[0]
		var tb: float = track[1]
		block.call(metal, sash_a, sash_a + SASH_BAR, sy0, sy1, ta, tb, A)
		block.call(metal, sash_b - SASH_BAR, sash_b, sy0, sy1, ta, tb, A)
		block.call(metal, sash_a, sash_b, sy0, sy0 + SASH_BAR, ta, tb, A)
		block.call(metal, sash_a, sash_b, sy1 - SASH_BAR, sy1, ta, tb, A)
		var mid := (ta + tb) * 0.5
		quad.call(glass, to_local.call(sash_a + SASH_BAR, sy0 + SASH_BAR, mid), to_local.call(sash_b - SASH_BAR, sy0 + SASH_BAR, mid), to_local.call(sash_b - SASH_BAR, sy1 - SASH_BAR, mid), to_local.call(sash_a + SASH_BAR, sy1 - SASH_BAR, mid), -out, Color.WHITE, 0.0)
	# The door to the rest of the floor: a flush door in its casing, a lever, on the back wall.
	var leaf: Color = lin.call(DOOR_LEAF)
	block.call(plain, door_u - 0.45, door_u + 0.45, f, f + 2.04, d1 - 0.012, d1, lin.call(Color(0.52, 0.43, 0.33)))
	block.call(plain, door_u - 0.40, door_u + 0.40, f + 0.01, f + 1.99, d1 - 0.018, d1 - 0.012, leaf)
	var handle_u := door_u + (0.33 if door_u < at else -0.33)
	block.call(metal, handle_u - 0.06, handle_u + 0.06, f + 0.98, f + 1.0, d1 - 0.075, d1 - 0.055, A)
	block.call(metal, handle_u - 0.012, handle_u + 0.012, f + 0.975, f + 1.005, d1 - 0.06, d1 - 0.018, A)
	var stuck := JammedDoor.new()
	stuck.name = "JammedDoor"
	stuck.transform = Transform3D(Basis(Vector3.UP, atan2((turn * out).x, (turn * out).z)), frame * (to_local.call(door_u, f, d1)))
	holder.add_child(stuck)
	# The ceiling light: a round flat fitting, off (the power is out).
	var light_at: Vector3 = to_local.call((u0 + u1) * 0.5, ceiling, (d0 + d1) * 0.5)
	_disc(plain, light_at + Vector3.DOWN * 0.07, 0.25, 0.07, 20, lin.call(Color(0.90, 0.90, 0.88)))

	# ---- furniture and what is in it ---------------------------------------------------------
	var room := str(entry.get("room", "store"))
	var container_at := Vector3.ZERO
	var container_size := Vector3.ONE
	var container_title := "Shelf"
	if room == "store":
		# A steel shelving unit against the side wall away from the door, cartons on it.
		var on_left := door_u > (u0 + u1) * 0.5
		var ua := u0 + 0.02 if on_left else u1 - 0.47
		var ub := ua + 0.45
		var da := d0 + 0.55
		var db := minf(da + 0.9, d1 - 0.05)
		var R: Color = lin.call(STEEL_RACK)
		for corner: Vector2 in [Vector2(ua, da), Vector2(ub - 0.03, da), Vector2(ua, db - 0.03), Vector2(ub - 0.03, db - 0.03)]:
			block.call(metal, corner.x, corner.x + 0.03, f, f + 1.8, corner.y, corner.y + 0.03, R)
		var shelves: Array[float] = [0.12, 0.62, 1.12, 1.62]
		for sy: float in shelves: block.call(metal, ua, ub, f + sy, f + sy + 0.025, da, db, R)
		var K: Color = lin.call(KRAFT)
		for sy: float in shelves:
			var cursor := da + 0.03
			while cursor < db - 0.25:
				var long := dice.randf_range(0.22, 0.42)
				var tall := dice.randf_range(0.16, 0.34)
				if dice.randf() < 0.3:
					cursor += long * dice.randf_range(0.5, 1.0)
					continue
				if cursor + long > db - 0.02: break
				var tone: Color = K * dice.randf_range(0.88, 1.08)
				var inset := dice.randf_range(0.0, 0.06)
				block.call(plain, ua + 0.02 + inset, ub - 0.02, f + sy + 0.025, f + sy + 0.025 + tall, cursor, cursor + long, Color(tone.r, tone.g, tone.b, 1.0))
				# The packing tape over the seam where its top flaps meet.
				var mid_u := (ua + 0.02 + inset + ub - 0.02) * 0.5
				block.call(plain, mid_u - 0.024, mid_u + 0.024, f + sy + 0.025 + tall, f + sy + 0.027 + tall, cursor - 0.002, cursor + long + 0.002, Color(tone.r * 1.18, tone.g * 1.14, tone.b * 1.05, 1.0))
				cursor += long + dice.randf_range(0.01, 0.05)
		# One carton left on the floor, its flaps torn open.
		var cu := (u0 + u1) * 0.5 + dice.randf_range(-0.3, 0.3)
		var cd := d1 - 0.6
		block.call(plain, cu - 0.2, cu + 0.2, f, f + 0.3, cd - 0.15, cd + 0.15, K)
		for flap: Array in [[cu - 0.2, cu - 0.06, 0.55], [cu + 0.06, cu + 0.2, -0.5]]:
			block.call(plain, flap[0], flap[1], f + 0.3, f + 0.31, cd - 0.15, cd + 0.15, Color(K.r * 0.9, K.g * 0.9, K.b * 0.9, 1.0))
		_solid_side(body, to_local, ua, ub, f, f + 1.8, da, db)
		var face_u := ub if on_left else ua
		container_at = frame * to_local.call(face_u, f + 1.0, (da + db) * 0.5)
		container_size = Vector3(db - da, 1.8, 0.45)
		container_title = "Cartons on the shelves"
		var facing := (turn * (along if on_left else -along))
		_container(holder, index, "c_store", container_title, container_at, facing, container_size, STOCK.store, dice)
	else:
		# A chest of drawers against the back wall beside the door, futons folded in the far corner.
		var cu := door_u + (0.9 if door_u < at else -0.9)
		cu = clampf(cu, u0 + 0.45, u1 - 0.45)
		var C: Color = lin.call(CHEST)
		# Carcass, a plinth set back under it, and a top that overhangs it a little.
		block.call(wood, cu - 0.4, cu + 0.4, f + 0.06, f + 0.93, d1 - 0.42, d1 - 0.005, C)
		block.call(wood, cu - 0.39, cu + 0.39, f, f + 0.06, d1 - 0.40, d1 - 0.005, Color(C.r * 0.8, C.g * 0.8, C.b * 0.8, 1.0))
		block.call(wood, cu - 0.415, cu + 0.415, f + 0.93, f + 0.952, d1 - 0.437, d1 - 0.005, C)
		var drawers := 4
		for k: int in drawers:
			var y0 := f + 0.065 + float(k) * 0.215
			block.call(wood, cu - 0.385, cu + 0.385, y0 + 0.004, y0 + 0.209, d1 - 0.432, d1 - 0.42, Color(C.r * 1.06, C.g * 1.06, C.b * 1.06, 1.0))
			block.call(metal, cu - 0.06, cu + 0.06, y0 + 0.095, y0 + 0.115, d1 - 0.452, d1 - 0.432, lin.call(Color(0.30, 0.28, 0.26)))
		_solid_side(body, to_local, cu - 0.4, cu + 0.4, f, f + 0.95, d1 - 0.42, d1)
		container_at = frame * to_local.call(cu, f + 0.8, d1 - 0.43)
		_container(holder, index, "c_chest", "Chest of drawers", container_at, turn * out, Vector3(0.8, 0.95, 0.42), STOCK.bedroom, dice)
		# Bedding, folded and stacked (a futon is put away by day; nobody came back for this one).
		var fu := u0 + 0.6 if cu > (u0 + u1) * 0.5 else u1 - 0.6
		# A mattress folded in three, a quilt folded the same, a blanket: put down by hand, so not
		# lined up.
		var stack := [[0.24, Color(0.82, 0.80, 0.75)], [0.17, Color(0.40, 0.47, 0.56)], [0.07, Color(0.70, 0.62, 0.50)]]
		var y := f
		for layer: Array in stack:
			var su := dice.randf_range(-0.04, 0.04)
			var sd := dice.randf_range(-0.05, 0.05)
			_soft_slab(plain, to_local, fu - 0.5 + su, fu + 0.5 + su, y, y + float(layer[0]), d0 + 0.25 + sd, d0 + 0.97 + sd, lin.call(layer[1]))
			y += float(layer[0])
		# Curtains on a rail over the window, drawn back to either side.
		block.call(metal, at - w * 0.5 - 0.32, at + w * 0.5 + 0.32, head + 0.11, head + 0.13, d0 + 0.08, d0 + 0.1, A)
		var cloth: Color = lin.call(Color(0.74, 0.68, 0.58))
		_curtain(plain, to_local, at - w * 0.5 - 0.30, at - w * 0.5 + 0.10, sill - 0.18, head + 0.11, d0 + 0.07, cloth, dice)
		_curtain(plain, to_local, at + w * 0.5 - 0.10, at + w * 0.5 + 0.30, sill - 0.18, head + 0.11, d0 + 0.07, cloth, dice)

	for part: Array in [[plain, _plain_material(), "Inside"], [wood, BoardSet.material(), "Wood"], [metal, _metal_material(), "Metal"]]:
		var made := _add_mesh(holder, frame, _commit(part[0], part[1]), part[2])
		made.layers = 1 | INSIDE_LAYER
	# By day the room is lit by the sky through the window and by that light coming back off its walls.
	# The engine gives the first; this soft light, which touches only the room's own faces (its cull
	# mask), stands in for the second, so the wall round the window is not black. Off after dark.
	if not bool(map.get("evening")):
		var fill := OmniLight3D.new()
		fill.name = "RoomBounce"
		fill.position = frame * to_local.call((u0 + u1) * 0.5, f + 1.5, (d0 + d1) * 0.5)
		fill.light_color = Color(1.0, 0.97, 0.92)
		fill.light_energy = 0.55
		fill.omni_range = 4.2
		fill.omni_attenuation = 0.9
		fill.shadow_enabled = false
		fill.light_cull_mask = INSIDE_LAYER
		holder.add_child(fill)
	var panes := _add_mesh(holder, frame, _commit(glass, KitWindow.pane_material()), "Glass")
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tris := 0
	for child: Node in holder.get_children():
		if child is MeshInstance3D: tris += BoardSet.triangles((child as MeshInstance3D).mesh)
	tris += BoardSet.triangles(shell_mesh)
	report["triangles"] = tris
	report["window_world"] = frame * to_local.call(at, sill, 0.0)
	report["out_world"] = turn * out
	return {"ok": true, "report": report, "holder": holder, "sill_world": frame * to_local.call(at, sill, 0.0), "out": turn * out,
		"along": turn * along, "open_u": at - w * 0.25, "frame": frame, "to_local": to_local}


static func _cut(whole: Rect2, hole: Rect2) -> Array[Rect2]:
	var fields: Array[Rect2] = [whole]
	return Geometry.cut(fields, hole)


static func _rect(to_local: Callable, ua: float, ub: float, da: float, db: float) -> Rect2:
	var a: Vector3 = to_local.call(ua, 0.0, da)
	var b: Vector3 = to_local.call(ub, 0.0, db)
	return Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(a.x - b.x), absf(a.z - b.z))


static func _solid(body: StaticBody3D, centre: Vector3, size: Vector3) -> void:
	if size.x <= 0.001 or size.y <= 0.001 or size.z <= 0.001: return
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = centre
	body.add_child(shape)


## A solid box given in side coordinates.
static func _solid_side(body: StaticBody3D, to_local: Callable, ua: float, ub: float, ya: float, yb: float, da: float, db: float) -> void:
	var r := _rect(to_local, ua, ub, da, db)
	_solid(body, Vector3(r.get_center().x, (ya + yb) * 0.5, r.get_center().y), Vector3(r.size.x, yb - ya, r.size.y))


static func _commit(into: Dictionary, material: Material) -> ArrayMesh:
	if (into.v as Array).is_empty(): return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(into.v)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(into.n)
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(into.c)
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(into.uv)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(into.i)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh


static func _add_mesh(holder: Node3D, frame: Transform3D, mesh: ArrayMesh, label: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.transform = frame
	holder.add_child(node)
	return node


## An upright many-sided disc (a ceiling light), top at `at` + height.
static func _disc(into: Dictionary, at: Vector3, radius: float, height: float, sides: int, colour: Color) -> void:
	var cols := []
	var top := []
	var bottom := []
	var uvs := []
	for k: int in sides:
		var a := TAU * float(k) / float(sides)
		top.append(at + Vector3(cos(a) * radius * 0.92, height, sin(a) * radius * 0.92))
		bottom.append(at + Vector3(cos(a) * radius, 0.0, sin(a) * radius))
		cols.append(colour)
		uvs.append(Vector2.ZERO)
	BoardSet._poly(into, Transform3D.IDENTITY, bottom, cols, uvs, Vector3.DOWN)
	for k: int in sides:
		var n := (k + 1) % sides
		var mid := (((bottom[k] as Vector3) + (bottom[n] as Vector3)) * 0.5 - at)
		mid.y = 0.0
		BoardSet._poly(into, Transform3D.IDENTITY, [bottom[k], bottom[n], top[n], top[k]], [colour, colour, colour, colour], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], mid.normalized())


## A folded futon or quilt: a slab whose long edges are rounded off (the fold), not a sharp box.
static func _soft_slab(into: Dictionary, to_local: Callable, ua: float, ub: float, ya: float, yb: float, da: float, db: float, colour: Color) -> void:
	var r := (yb - ya) * 0.5
	var steps := 5
	# The profile across d: flat top and bottom, half-round ends.
	var profile: Array[Vector2] = []
	for k: int in range(steps + 1):
		var a := -PI * 0.5 + PI * float(k) / float(steps)
		profile.append(Vector2(db - r + cos(a) * r, (ya + yb) * 0.5 + sin(a) * r))
	for k: int in range(steps + 1):
		var a := PI * 0.5 + PI * float(k) / float(steps)
		profile.append(Vector2(da + r + cos(a) * r, (ya + yb) * 0.5 + sin(a) * r))
	var n_count := profile.size()
	var white := [colour, colour, colour, colour]
	var zero := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for k: int in n_count:
		var p: Vector2 = profile[k]
		var q: Vector2 = profile[(k + 1) % n_count]
		var mid := (p + q) * 0.5 - Vector2((da + db) * 0.5, (ya + yb) * 0.5)
		var nrm: Vector3 = (to_local.call(0.0, mid.y, mid.x) - to_local.call(0.0, 0.0, 0.0)).normalized()
		BoardSet._poly(into, Transform3D.IDENTITY, [to_local.call(ua, p.y, p.x), to_local.call(ub, p.y, p.x), to_local.call(ub, q.y, q.x), to_local.call(ua, q.y, q.x)], white, zero, nrm)
	for end: Array in [[ua, -1.0], [ub, 1.0]]:
		var pts := []
		var cols := []
		var uvs := []
		for p: Vector2 in profile:
			pts.append(to_local.call(end[0], p.y, p.x))
			cols.append(colour)
			uvs.append(Vector2.ZERO)
		var nrm: Vector3 = (to_local.call(float(end[1]), 0.0, 0.0) - to_local.call(0.0, 0.0, 0.0)).normalized()
		BoardSet._poly(into, Transform3D.IDENTITY, pts, cols, uvs, nrm)


## A curtain drawn back: cloth gathered into folds of uneven width, hanging from the rail at `yb`
## to `ya`, between ua and ub, `d` in from the wall. Both faces drawn.
static func _curtain(into: Dictionary, to_local: Callable, ua: float, ub: float, ya: float, yb: float, d: float, colour: Color, dice: RandomNumberGenerator) -> void:
	var points: Array[Vector2] = []    # (u, d) across the cloth
	var u := ua
	while u < ub - 0.01:
		var fold := dice.randf_range(0.05, 0.09)
		var deep := dice.randf_range(0.03, 0.055)
		for k: int in 4:
			var t := float(k) / 4.0
			points.append(Vector2(minf(u + fold * t, ub), d + deep * (0.5 - 0.5 * cos(TAU * t))))
		u += fold
	points.append(Vector2(ub, d))
	# Smooth across the folds: each point's normal is the mean of the two runs either side of it,
	# so the light rolls over a fold instead of breaking into flat bands.
	var normals: Array[Vector3] = []
	for k: int in points.size():
		var before := points[k] - points[maxi(k - 1, 0)]
		var after := points[mini(k + 1, points.size() - 1)] - points[k]
		var run := (before + after).normalized()
		var n2 := Vector2(run.y, -run.x)
		normals.append((to_local.call(n2.x, 0.0, n2.y) - to_local.call(0.0, 0.0, 0.0)).normalized())
	var shade := Color(colour.r * 0.85, colour.g * 0.85, colour.b * 0.85, 1.0)
	var verts: Array = into.v
	var norms: Array = into.n
	var tints: Array = into.c
	var tex: Array = into.uv
	var idx: Array = into.i
	for side: float in [1.0, -1.0]:
		var first := verts.size()
		for k: int in points.size():
			for y: float in [ya, yb]:
				verts.append(to_local.call(points[k].x, y, points[k].y))
				norms.append(normals[k] * side)
				tints.append(colour if side > 0.0 else shade)
				tex.append(Vector2.ZERO)
		for k: int in points.size() - 1:
			var a := first + k * 2
			var quad_pts := [verts[a], verts[a + 2], verts[a + 3]]
			var facing: Vector3 = ((quad_pts[1] as Vector3) - (quad_pts[0] as Vector3)).cross((quad_pts[2] as Vector3) - (quad_pts[0] as Vector3))
			# Clockwise as seen from the side the normal points to (Godot's front face).
			if facing.dot(normals[k] * side) > 0.0: idx.append_array([a, a + 3, a + 2, a, a + 1, a + 3])
			else: idx.append_array([a, a + 2, a + 3, a, a + 3, a + 1])

static func _container(holder: Node3D, index: int, slot: String, title: String, at: Vector3, facing: Vector3, size: Vector3, table: Array, dice: RandomNumberGenerator) -> void:
	var key := LootApi.key_for(index, slot)
	var roll := LootApi.dice_for(key)
	var items: Array = []
	for row: Array in table:
		if roll.randf() < float(row[1]):
			items.append(LootApi.item(str(row[0]), 1 + roll.randi() % int(row[2])))
	var node := EntryContainer.new()
	node.setup(key, title, items, size)
	node.table = table
	var flat := Vector3(facing.x, 0, facing.z).normalized()
	node.transform = Transform3D(Basis(Vector3.UP, atan2(flat.x, flat.z)), at)
	holder.add_child(node)


## Takes the facade's pane at `foot` (world) out of its MultiMeshes, near and far. Returns how
## many instances it found (2 when both the near and the far cell had it).
static func _hide_pane(facades: Node3D, foot: Vector3, out: Vector3) -> int:
	if DisplayServer.get_name() == "headless": return -1    # (a headless run keeps no instance data)
	var hidden := 0
	var expect := foot + out * 0.006
	for child: Node in facades.get_children():
		if not (child is MultiMeshInstance3D and str(child.name).begins_with("Windows_")): continue
		var mm := (child as MultiMeshInstance3D).multimesh
		for i: int in mm.instance_count:
			var t := mm.get_instance_transform(i)
			if t.origin.distance_to(expect) < 0.05:
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), t.origin))
				hidden += 1
	return hidden
