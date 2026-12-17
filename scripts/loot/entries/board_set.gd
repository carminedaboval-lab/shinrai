extends RefCounted
## The boards nailed over a house's ground-floor doors and windows (part C of the loot slice).
##
## A house that was boarded up when its people left: every door and window of the ground floor
## has three to six boards across it, the upper floor is left alone (an upstairs window stays a
## climber's way in). Each board is a real piece of its own, worked out here from the house's spec
## and a dice of its own (LootApi.dice_for), so it is the same board every time the house is built,
## far off (the look) or near (the full house), and in a test.
##
## What a board is, and why it looks the way it does:
##   - Stock: rough-sawn Japanese cedar sheathing board (nojiita), 12 mm thick and 180 mm wide,
##     the cheapest board a hardware shop sells and what people board windows up with. One in five
##     was ripped narrower from an offcut to fill the last gap.
##   - Each is cut on the spot to span the opening and run on to the wall on both sides, where it
##     is nailed (two nails an end, one on a narrow board), each end its own length, sawn by hand a
##     little off square.
##   - They go on in a hurry: never evenly spaced, each at its own small angle, now and then one
##     well askew. Where one overlaps another it was nailed on top of it, so it has to come off
##     first. Some doors also have a long brace nailed corner to corner over the rest.
##   - Colour from causes: pale sapwood at the edges and pinker heartwood in the middle of a board
##     sawn near the heart, darker end grain, a few weeks of sun, the odd board reused from older
##     timber (greyed), and rain-splashed dirt on boards near the ground.
##
## Coordinates: a board's own frame has x along it, y across it and z out of the wall, origin at
## the middle of its back face. Its transform (`xf`) is in the house's own space.

const LootApi := preload("res://scripts/loot/loot_api.gd")
const HouseKit := preload("res://scripts/interior_kit/house_kit.gd")

const SHADER := "res://scripts/loot/entries/board_wood.gdshader"
const GRAIN := "res://assets/shinrai/streets/midori_frontage_construction/fine_grained_wood_col_2k.jpg"
const GRAIN_NORMAL := "res://assets/shinrai/streets/midori_frontage_construction/fine_grained_wood_nor_gl_2k.png"

## Board stock: thickness and the usual width (nojiita, 12 x 180 mm).
const THICK := 0.012
const WIDE := 0.18
## (default) How far a board runs on to the wall past the opening at each end, before it is cut.
const OVERHANG := Vector2(0.09, 0.17)
## Nail head (a common N50 wire nail): radius and how far it stands proud.
const NAIL_R := 0.0034
const NAIL_UP := 0.0016
## The outer walls a ground-floor opening can be in (house_kit.gd's names).
const OUTER_WALLS: Array[String] = ["front", "right", "back", "left", "entry"]
## Metres of board per repeat of the grain photograph.
const GRAIN_METRES := 0.85

## Colours (sRGB) of cedar as sawn: sapwood, heartwood; a board reused from old timber.
const SAPWOOD := Color(0.80, 0.70, 0.54)
const HEARTWOOD := Color(0.66, 0.45, 0.34)
const GREYED := Color(0.55, 0.52, 0.47)
const NAIL := Color(0.20, 0.19, 0.18)
const RUST := Color(0.33, 0.21, 0.14)

static var _material: ShaderMaterial


## The one material every board is drawn with.
static func material() -> ShaderMaterial:
	if _material != null: return _material
	_material = ShaderMaterial.new()
	_material.shader = load(SHADER)
	if ResourceLoader.exists(GRAIN):
		var grain := load(GRAIN) as Texture2D
		_material.set_shader_parameter("grain", grain)
		_material.set_shader_parameter("grain_mean", _mean_linear(grain))
	if ResourceLoader.exists(GRAIN_NORMAL): _material.set_shader_parameter("grain_normal", load(GRAIN_NORMAL))
	return _material


## The photograph's mean brightness, linear (what the shader divides by), measured once.
static func _mean_linear(texture: Texture2D) -> float:
	if texture == null or DisplayServer.get_name() == "headless": return 0.05
	var image := texture.get_image()
	if image == null: return 0.05
	image = image.duplicate()
	if image.is_compressed(): image.decompress()
	image.resize(16, 16, Image.INTERPOLATE_BILINEAR)
	var total := 0.0
	for y: int in 16:
		for x: int in 16:
			var c := image.get_pixel(x, y).srgb_to_linear()
			total += c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	return maxf(total / 256.0, 0.005)


# ---- the openings of a house --------------------------------------------------------------

## Every ground-floor door and window in an outer wall: [{name, kind, frame, width, height,
## lo, hi}]. `frame` (house space) has its origin at the middle of the opening's foot on the
## outside face of what the boards are nailed to, x along the wall, y up, z out of the house.
## `lo` and `hi` say how far along x a board may run before it meets the end of the wall or the
## next opening. Built from a full house made here, headless, and freed: exactly the kit's own
## placing, whatever the spec says.
static func openings_of(spec: Dictionary) -> Array:
	var house: Node3D = HouseKit.build(spec, false)
	var size: Vector2 = spec.size
	var centre := Vector3(size.x * 0.5, 0.0, size.y * 0.5)
	var found: Array = []
	for entry: Dictionary in spec.get("doors", []):
		if int(entry.get("floor", 0)) != 0 or not OUTER_WALLS.has(str(entry.get("wall", ""))): continue
		var door: Node3D = house.doors.get(str(entry.name))
		if door == null: continue
		var origin: Vector3 = door.transform.origin
		var out: Vector3 = door.transform.basis.z.normalized()
		if out.dot(Vector3(origin.x - centre.x, 0.0, origin.z - centre.z)) < 0.0: out = -out
		if str(entry.wall) == "entry": out = Vector3(0, 0, -1) if out.z <= 0.0 else out
		# (The door's lining stands 10 mm proud of the wall face: the boards lie on it.)
		var at := origin + out * (HouseKit.WALL_OUTER * 0.5 + 0.011)
		found.append({"name": "d_" + str(entry.name), "label": str(entry.name), "kind": "door", "wall": str(entry.wall),
			"frame": Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), at),
			"width": HouseKit.DOOR_WIDTH + HouseKit.LINING * 2.0, "height": HouseKit.DOOR_HEIGHT + HouseKit.LINING})
	for entry: Dictionary in spec.get("windows", []):
		if int(entry.get("floor", 0)) != 0: continue
		var window: Node3D = house.windows.get(str(entry.name))
		if window == null: continue
		var tall := float(entry.get("head", HouseKit.WINDOW_HEAD)) - float(entry.get("sill", HouseKit.WINDOW_SILL))
		var out: Vector3 = -window.transform.basis.z.normalized()
		var at: Vector3 = window.transform.origin + out * (HouseKit.WALL_OUTER * 0.5 + 0.001) - Vector3.UP * tall * 0.5
		found.append({"name": "w_" + str(entry.name), "label": str(entry.name), "kind": "window", "wall": str(entry.wall),
			"frame": Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), at),
			"width": float(entry.get("width", 1.2)), "height": tall})
	house.free()
	# How far each may reach: the ends of its wall and the openings beside it.
	var corners: Array[Vector3] = [Vector3(0, 0, 0), Vector3(size.x, 0, 0), Vector3(size.x, 0, size.y), Vector3(0, 0, size.y)]
	var recess: Dictionary = spec.get("recess", {})
	for one: Dictionary in found:
		var frame: Transform3D = one.frame
		var x_axis := frame.basis.x
		var lo := -INF
		var hi := INF
		var ends: Array[Vector3] = corners
		if one.wall == "entry" and not recess.is_empty():
			var depth := float(recess.depth)
			ends = [Vector3(float(recess.x0), 0, depth), Vector3(float(recess.x1), 0, depth)]
		var span := Vector2(INF, -INF)
		for corner: Vector3 in ends:
			var along := (corner - frame.origin).dot(x_axis)
			span = Vector2(minf(span.x, along), maxf(span.y, along))
		lo = span.x + 0.05
		hi = span.y - 0.05
		for other: Dictionary in found:
			if other == one: continue
			var of: Transform3D = other.frame
			if of.basis.z.dot(frame.basis.z) < 0.99 or absf((of.origin - frame.origin).dot(frame.basis.z)) > 0.06: continue
			var middle := (of.origin - frame.origin).dot(x_axis)
			var half := float(other.width) * 0.5
			# (Up to the middle of the strip of wall between the two, less a little.)
			if middle > 0.0: hi = minf(hi, (float(one.width) * 0.5 + middle - half) * 0.5 - 0.02)
			else: lo = maxf(lo, (-float(one.width) * 0.5 + middle + half) * 0.5 + 0.02)
		one["lo"] = lo
		one["hi"] = hi
	return found


# ---- the boards -----------------------------------------------------------------------------

## The boards for every opening of house `box_index`. Each:
##   {slot, opening, xf (house space), length, wide, skew (the two end cuts), layer,
##    blocked_by: [slots of boards nailed over it], nails: [Vector3 board space], colours}
static func plan_boards(box_index: int, openings: Array) -> Array:
	var boards: Array = []
	for opening: Dictionary in openings:
		var dice := LootApi.dice_for(LootApi.key_for(box_index, "boards_" + str(opening.name)))
		var made := _boards_for(box_index, opening, dice)
		boards.append_array(made)
	return boards


static func _boards_for(box_index: int, opening: Dictionary, dice: RandomNumberGenerator) -> Array:
	var width := float(opening.width)
	var tall := float(opening.height)
	var is_door: bool = opening.kind == "door"
	var frame: Transform3D = opening.frame
	# How many: enough that no gap is wider than a hand's breadth or two.
	var count := clampi(roundi(tall / 0.36), 3, 6)
	var widths: Array[float] = []
	var span_lo := -0.03
	var span_hi := tall + 0.03
	for attempt: int in 6:
		widths.clear()
		var total := 0.0
		for i: int in count:
			var w := WIDE if dice.randf() > 0.2 else dice.randf_range(0.09, 0.13)
			widths.append(w)
			total += w
		var spare := (span_hi - span_lo) - total
		if spare < 0.0 and count > 3:
			count -= 1
			continue
		if count < 6 and spare / float(count - 1) > 0.26 and spare > WIDE:
			count += 1
			continue
		break
	count = widths.size()
	var total_w := 0.0
	for w: float in widths: total_w += w
	var free := maxf((span_hi - span_lo) - total_w, 0.0)
	# The gaps: the outer two small (the first and last boards go at the edges), the rest uneven.
	var weights: Array[float] = []
	var weight_sum := 0.0
	for i: int in count + 1:
		var wt := dice.randf_range(0.35, 1.6)
		if i == 0 or i == count: wt *= 0.25
		weights.append(wt)
		weight_sum += wt
	var made: Array = []
	var y := span_lo
	for i: int in count:
		y += free * weights[i] / weight_sum
		var w: float = widths[i]
		var middle := y + w * 0.5
		y += w
		var angle := dice.randf_range(-0.07, 0.07)
		if dice.randf() < 0.22: angle = signf(angle) * dice.randf_range(0.10, 0.17)
		var over_l := dice.randf_range(OVERHANG.x, OVERHANG.y)
		var over_r := dice.randf_range(OVERHANG.x, OVERHANG.y)
		var left := maxf(-width * 0.5 - over_l, float(opening.lo))
		var right := minf(width * 0.5 + over_r, float(opening.hi))
		# (A wall too short for both ends still gets the board across: its ends just lie shorter.)
		left = minf(left, -width * 0.5 - 0.04)
		right = maxf(right, width * 0.5 + 0.04)
		var length := (right - left) / cos(angle)
		var centre := Vector2((left + right) * 0.5, middle)
		made.append(_board(box_index, opening, "%s_%d" % [opening.name, i], frame, centre, angle, length, w, dice, false))
	# A brace corner to corner over the door (one door in two), nailed last, so on top of the rest.
	if is_door and dice.randf() < 0.5:
		var lean := 1.0 if dice.randf() < 0.5 else -1.0
		var a := Vector2(-width * 0.5 - 0.10, 0.22) * Vector2(lean, 1.0)
		var b := Vector2(width * 0.5 + 0.10, tall - 0.24) * Vector2(lean, 1.0)
		a.x = clampf(a.x, float(opening.lo) + 0.03, float(opening.hi) - 0.03)
		b.x = clampf(b.x, float(opening.lo) + 0.03, float(opening.hi) - 0.03)
		var run := b - a
		made.append(_board(box_index, opening, "%s_brace" % opening.name, frame, (a + b) * 0.5, atan2(run.y, run.x), run.length() + 0.16, WIDE, dice, true))
	# Layers: where a board overlaps one nailed before it, it lies on top and must come off first.
	for j: int in made.size():
		var top: Dictionary = made[j]
		var layer := 0
		for i: int in j:
			var under: Dictionary = made[i]
			if not _overlap(under, top): continue
			layer = maxi(layer, int(under.layer) + 1)
			(under.blocked_by as Array).append(top.slot)
		top.layer = layer
		var xf: Transform3D = top.xf
		xf.origin += frame.basis.z * (float(layer) * THICK)
		top.xf = xf
	return made


static func _board(box_index: int, opening: Dictionary, slot: String, frame: Transform3D, centre: Vector2, angle: float, length: float, wide: float, dice: RandomNumberGenerator, brace: bool) -> Dictionary:
	var basis := frame.basis * Basis(Vector3.BACK, angle)
	var origin := frame * Vector3(centre.x, centre.y, 0.0)
	# The two ends: each sawn a little off square, each its own way.
	var skew := Vector2(dice.randf_range(-0.05, 0.05), dice.randf_range(-0.05, 0.05))
	# Its colour: how much heartwood, how much sun, whether it is old timber used again.
	var heart := dice.randf_range(0.0, 0.75)
	var reused := dice.randf() < 0.16
	var bright := dice.randf_range(0.92, 1.06)
	var edge := SAPWOOD.lerp(GREYED, 0.85) if reused else SAPWOOD
	var mid := edge.lerp(HEARTWOOD.lerp(GREYED, 0.7) if reused else HEARTWOOD, heart)
	if not reused:
		# A few weeks of sun: cedar goes a shade darker and more golden before it greys.
		edge = Color(edge.r * 0.97, edge.g * 0.95, edge.b * 0.90)
		mid = Color(mid.r * 0.97, mid.g * 0.95, mid.b * 0.90)
	edge = Color(edge.r * bright, edge.g * bright, edge.b * bright)
	mid = Color(mid.r * bright, mid.g * bright, mid.b * bright)
	# Nails, over the wall at each end (the brace also into the middle of its run).
	var nails: Array = []
	var ends: Array[float] = [-1.0, 1.0]
	for end: float in ends:
		var over := float(OVERHANG.x) * 0.5 + dice.randf_range(0.0, 0.03)
		var x := end * (length * 0.5 - over)
		if wide < 0.14: nails.append(Vector3(x + dice.randf_range(-0.01, 0.01), dice.randf_range(-0.02, 0.02), THICK))
		else:
			for side: float in [-1.0, 1.0]:
				nails.append(Vector3(x + dice.randf_range(-0.014, 0.014), side * wide * dice.randf_range(0.18, 0.30), THICK))
	return {"slot": slot, "box": box_index, "opening": opening.name, "xf": Transform3D(basis, origin), "length": length, "wide": wide,
		"skew": skew, "layer": 0, "blocked_by": [], "nails": nails, "edge": edge, "mid": mid, "brace": brace,
		"uv": Vector2(dice.randf(), dice.randf()) * 4.0, "rust": dice.randf() < 0.35, "nail_turn": dice.randf() * TAU}


## Whether two boards' outlines on the wall overlap (separating axis test on two rectangles).
static func _overlap(a: Dictionary, b: Dictionary) -> bool:
	var pa: Array[Vector2] = _outline(a)
	var pb: Array[Vector2] = _outline(b)
	for poly: Array[Vector2] in [pa, pb]:
		for i: int in 4:
			var e := poly[(i + 1) % 4] - poly[i]
			var n := Vector2(-e.y, e.x)
			var a_range := Vector2(INF, -INF)
			var b_range := Vector2(INF, -INF)
			for p: Vector2 in pa: a_range = Vector2(minf(a_range.x, p.dot(n)), maxf(a_range.y, p.dot(n)))
			for p: Vector2 in pb: b_range = Vector2(minf(b_range.x, p.dot(n)), maxf(b_range.y, p.dot(n)))
			if a_range.y <= b_range.x + 0.002 or b_range.y <= a_range.x + 0.002: return false
	return true


## A board's four corners on the wall, in its opening's plane (along, up).
static func _outline(board: Dictionary) -> Array[Vector2]:
	var xf: Transform3D = board.xf
	var corners: Array[Vector2] = []
	var half := Vector2(float(board.length) * 0.5, float(board.wide) * 0.5)
	var x := xf.basis.x
	var y := xf.basis.y
	# The opening plane's own axes: the board's frame turned back about its z.
	var z := xf.basis.z
	var along := Vector3.UP.cross(z).normalized()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := xf.origin + x * c.x * half.x + y * c.y * half.y
		corners.append(Vector2(p.dot(along), p.y))
	return corners


# ---- meshes ---------------------------------------------------------------------------------

## One board as a mesh in its own frame (nails included).
static func board_mesh(board: Dictionary) -> ArrayMesh:
	var into := _arrays()
	_add_board(into, board, Transform3D.IDENTITY)
	return _commit(into)


## Every board still on, in house space, as one mesh (the far-off look of the house). Empty
## mesh: null.
## `pose` (optional) gives each board's own lift off the wall, in its frame.
static func boards_mesh(boards: Array, is_on: Callable, pose: Callable = Callable()) -> ArrayMesh:
	var into := _arrays()
	for board: Dictionary in boards:
		if not is_on.call(board): continue
		var xf: Transform3D = board.xf
		if pose.is_valid(): xf = xf * (pose.call(board) as Transform3D)
		_add_board(into, board, xf)
	if (into.v as Array).is_empty(): return null
	return _commit(into)


static func triangles(mesh: ArrayMesh) -> int:
	if mesh == null: return 0
	var total := 0
	for s: int in mesh.get_surface_count(): total += mesh.surface_get_array_index_len(s) / 3
	return total


static func _arrays() -> Dictionary:
	# (Plain arrays while it is built: a packed array read out of a Dictionary is a copy, so appending
	# to it would add nothing. Packed once, in _commit.)
	return {"v": [], "n": [], "c": [], "uv": [], "i": []}


static func _commit(into: Dictionary) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(into.v)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(into.n)
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(into.c)
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(into.uv)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(into.i)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material())
	return mesh


## Adds a flat polygon (corners in order, any winding) facing `normal`.
static func _poly(into: Dictionary, xf: Transform3D, points: Array, colours: Array, uvs: Array, normal: Vector3) -> void:
	var verts: Array = into.v
	var norms: Array = into.n
	var cols: Array = into.c
	var tex: Array = into.uv
	var idx: Array = into.i
	var first := verts.size()
	var world_n := (xf.basis * normal).normalized()
	for k: int in points.size():
		verts.append(xf * (points[k] as Vector3))
		norms.append(world_n)
		cols.append(colours[k])
		tex.append(uvs[k])
	var a: Vector3 = points[0]
	var flip := ((points[1] as Vector3) - a).cross((points[2] as Vector3) - a).dot(normal) > 0.0
	for k: int in range(1, points.size() - 1):
		# Godot's front face is clockwise as seen from the front.
		if flip: idx.append_array([first, first + k + 1, first + k])
		else: idx.append_array([first, first + k, first + k + 1])


static func _add_board(into: Dictionary, board: Dictionary, xf: Transform3D) -> void:
	var half := float(board.length) * 0.5
	var w := float(board.wide) * 0.5
	var skew: Vector2 = board.skew
	var edge: Color = (board.edge as Color).srgb_to_linear()
	var mid: Color = (board.mid as Color).srgb_to_linear()
	var uv0: Vector2 = board.uv
	# The x of each end at a given y (each end sawn off square by its own skew).
	var x_at := func(end: float, y: float) -> float: return end * half + (skew.x if end < 0.0 else skew.y) * y
	# Dirt splashed up from the ground: house-space height of a point.
	var place: Transform3D = board.xf
	var dirt := func(p: Vector3, c: Color) -> Color:
		var h := (place * p).y
		var k := clampf(0.72 + 0.28 * h / 0.55, 0.72, 1.0)
		return Color(c.r * k, c.g * k * 0.98, c.b * k * 0.95, c.a)
	var uv_of := func(p: Vector3) -> Vector2: return Vector2(p.y / GRAIN_METRES, p.x / GRAIN_METRES) + uv0
	var t := THICK
	# Front face: two strips, sapwood at the edges and heartwood in the middle.
	for strip: Array in [[-w, 0.0], [0.0, w]]:
		var y0: float = strip[0]
		var y1: float = strip[1]
		var pts := [Vector3(x_at.call(-1.0, y0), y0, t), Vector3(x_at.call(1.0, y0), y0, t), Vector3(x_at.call(1.0, y1), y1, t), Vector3(x_at.call(-1.0, y1), y1, t)]
		var cols := []
		for p: Vector3 in pts:
			var c := mid if is_zero_approx(p.y) else edge
			cols.append(dirt.call(p, Color(c.r, c.g, c.b, 1.0)))
		_poly(into, xf, pts, cols, pts.map(uv_of), Vector3.BACK)
	# Back face (against the wall; seen only once the board is off).
	var back := [Vector3(x_at.call(-1.0, -w), -w, 0), Vector3(x_at.call(1.0, -w), -w, 0), Vector3(x_at.call(1.0, w), w, 0), Vector3(x_at.call(-1.0, w), w, 0)]
	var back_cols := []
	for p: Vector3 in back: back_cols.append(Color(edge.r * 0.9, edge.g * 0.9, edge.b * 0.9, 1.0))
	_poly(into, xf, back, back_cols, back.map(uv_of), Vector3.FORWARD)
	# The two long edges.
	for y: float in [-w, w]:
		var pts := [Vector3(x_at.call(-1.0, y), y, 0), Vector3(x_at.call(1.0, y), y, 0), Vector3(x_at.call(1.0, y), y, t), Vector3(x_at.call(-1.0, y), y, t)]
		var cols := []
		for p: Vector3 in pts: cols.append(dirt.call(p, Color(edge.r * 0.92, edge.g * 0.92, edge.b * 0.92, 1.0)))
		_poly(into, xf, pts, cols, pts.map(uv_of), Vector3(0, signf(y), 0))
	# The two sawn ends: end grain takes the light darker.
	for end: float in [-1.0, 1.0]:
		var pts := [Vector3(x_at.call(end, -w), -w, 0), Vector3(x_at.call(end, w), w, 0), Vector3(x_at.call(end, w), w, t), Vector3(x_at.call(end, -w), -w, t)]
		var n := Vector3(end, -(skew.x if end < 0.0 else skew.y) * end, 0).normalized()
		var cols := []
		for p: Vector3 in pts: cols.append(dirt.call(p, Color(mid.r * 0.70, mid.g * 0.68, mid.b * 0.66, 1.0)))
		_poly(into, xf, pts, cols, pts.map(func(p: Vector3) -> Vector2: return Vector2(p.y, p.z) / GRAIN_METRES + uv0), n)
	# Nail heads: small six-sided discs, standing just proud. COLOR.a 0: steel, no grain.
	var steel: Color = (RUST if bool(board.rust) else NAIL).srgb_to_linear()
	var turn := float(board.nail_turn)
	for nail: Vector3 in board.nails:
		var top: Array = []
		var top_cols: Array = []
		var top_uv: Array = []
		for k: int in 6:
			var a := turn + TAU * float(k) / 6.0
			top.append(nail + Vector3(cos(a) * NAIL_R, sin(a) * NAIL_R, NAIL_UP))
			top_cols.append(Color(steel.r, steel.g, steel.b, 0.0))
			top_uv.append(Vector2.ZERO)
		_poly(into, xf, top, top_cols, top_uv, Vector3.BACK)
		for k: int in 6:
			var a0 := turn + TAU * float(k) / 6.0
			var a1 := turn + TAU * float(k + 1) / 6.0
			var o0 := Vector3(cos(a0), sin(a0), 0) * NAIL_R
			var o1 := Vector3(cos(a1), sin(a1), 0) * NAIL_R
			var side := [nail + o0, nail + o1, nail + o1 + Vector3(0, 0, NAIL_UP), nail + o0 + Vector3(0, 0, NAIL_UP)]
			var dark := Color(steel.r * 0.7, steel.g * 0.7, steel.b * 0.7, 0.0)
			_poly(into, xf, side, [dark, dark, dark, dark], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], ((o0 + o1) * 0.5).normalized())
