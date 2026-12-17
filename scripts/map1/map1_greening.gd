extends Node3D
## The green and worn half of the lived-in pass (map1_blockout.gd, LAYERS): real trees where the
## map's 9,776 placeholder ones stood, wooded hills, grass and weeds, litter in the gutters, damp
## at the foot of kerbs and walls, oil where cars stand; and the switch that gives the ground and
## the house shells their wear (`lived_in` in map1_ground and map1_garden_wall).
##
## Nothing here stands in anybody's way and nothing is solid: the trees' trunks keep the
## colliders the map gave them. No draw is taken from the map's own dice: a tree's size, turn and
## kind come from its place in the list. What grows on a house's own plot (hedge sprigs, shrubs,
## a garden pine, pots) is map1_green_plot.gd, hung on the house by map1_world.gd.
##
## Off (`--no-greening`, `--bare`) nothing here is made and no shader is switched.

const Forms := preload("res://scripts/map1/map1_green_forms.gd")
const Plot := preload("res://scripts/map1/map1_green_plot.gd")
const LEAVES := preload("res://scripts/map1/map1_green_leaves.gdshader")
const GRASS := preload("res://scripts/map1/map1_green_grass.gdshader")
const STAIN := preload("res://scripts/map1/map1_green_stain.gdshader")
const HILLS := preload("res://scripts/map1/map1_green_hills.gdshader")
const SHEETS := "res://assets/shinrai/map1/greening/"
const HOUSE_SKIN := "res://scripts/map1/map1_garden_wall.tres"
## Where one mesh of a tree hands over to the next, metres from the viewer.
const NEAR_TO_MIDDLE := Vector2(42.0, 62.0)
const MIDDLE_TO_FAR := Vector2(125.0, 170.0)
const CELL := 80.0          # near trees
const MIDDLE_CELL := 160.0
const FAR_CELL := 400.0
const STREET_CELL := 64.0   # weeds, litter and stains
const TUFTS := 9000         # the grass that goes with the viewer
const HAZE := 0.00022       # how much of a far hill the air hides, per metre
const GUTTER_LOW := 0.008   # map1_street.gd: the gutter's floor at the kerb's foot

static var _leaf_skins: Dictionary = {}
static var _cards: Texture2D
static var _stain_mesh: QuadMesh
static var _stain_skin: ShaderMaterial

var report: Dictionary = {}
## The open ground layer, installed at the end of this one (`--no-open-ground` turns it off).
var open_ground := true
const OPEN_GROUND := "res://scripts/map1/map1_open_ground.gd"


static func install(map: Node3D) -> Node3D:
	var made := new()
	made.name = "Greening"
	map.add_child(made)
	made._build(map)
	return made


func _build(map: Node3D) -> void:
	var at := Time.get_ticks_msec()
	var took := {}
	for step: String in ["_sky", "_trees", "_hills", "_ground", "_streets", "_plots"]:
		call(step, map)
		var now := Time.get_ticks_msec()
		took[step.trim_prefix("_")] = now - at
		at = now
	report["ms"] = took
	# The open ground (map1_open_ground.gd): car parks, lots, squares and parks given what they
	# are. Loaded, not preloaded, so that if its file is missing or broken the greening still stands.
	if open_ground and not "--no-open-ground" in OS.get_cmdline_user_args() and ResourceLoader.exists(OPEN_GROUND):
		var script := load(OPEN_GROUND) as GDScript
		if script != null and script.can_instantiate():
			var made: Node = script.install(map, self)
			report["open_ground"] = made.get("report")
			print("MAP1_OPEN_GROUND ", JSON.stringify(made.get("report")))


## The cloud dome, handed to the map's own sky.
func _sky(map: Node3D) -> void:
	var node := map.get_node_or_null("Sky") as WorldEnvironment
	if node == null or node.environment == null or node.environment.sky == null: return
	var skin := node.environment.sky.sky_material as ShaderMaterial
	if skin == null: return
	var dome := sheet("green_clouds.png")
	if dome == null: return
	skin.set_shader_parameter("cloud_dome", dome)
	skin.set_shader_parameter("cloud_dusk", 1.0 if bool(map.evening) else 0.0)
	skin.set_shader_parameter("cloud_dome_on", true)


func _exit_tree() -> void:
	# (The house skin is one resource shared by every map in the run.)
	(load(HOUSE_SKIN) as ShaderMaterial).set_shader_parameter("lived_in", false)
	Plot.end()


## A sheet made by tools/ai/make_map1_green_sheets.py, read as the ground picture is.
static func sheet(file: String) -> Texture2D:
	var path := SHEETS + file
	if ResourceLoader.exists(path): return load(path)
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null:
		push_warning("Map 1 greening: no sheet %s" % path)
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## The leaf material for one stretch of distances, shared by everything that uses that stretch.
static func leaf_skin(grow: Vector2, shrink: Vector2, facing := false) -> ShaderMaterial:
	var key := "%s%s%s" % [grow, shrink, facing]
	if not _leaf_skins.has(key):
		if _cards == null: _cards = sheet("green_cards.png")
		var skin := ShaderMaterial.new()
		skin.shader = LEAVES
		skin.set_shader_parameter("cards", _cards)
		skin.set_shader_parameter("grow", grow)
		skin.set_shader_parameter("shrink", shrink)
		skin.set_shader_parameter("facing", 1.0 if facing else 0.0)
		skin.set_shader_parameter("wind", 0.0 if facing else 1.0)
		_leaf_skins[key] = skin
	return _leaf_skins[key]


## A number from 0 to 1 that belongs to `index`: another for each `which`.
static func own(index: int, which: int) -> float:
	var n := sin(float(index) * 12.9898 + float(which) * 78.233) * 43758.5453
	return n - floorf(n)


## One instance for a MultiMesh: its place, tint and the shader's four numbers.
static func row(t: Transform3D, tint: Color, custom: Color) -> Array:
	return [t, tint, custom]


static func pack(rows: Array, middle: Vector3 = Vector3.ZERO, frame: Transform3D = Transform3D.IDENTITY) -> PackedFloat32Array:
	var buffer := PackedFloat32Array()
	for one: Array in rows:
		var t: Transform3D = frame * (one[0] as Transform3D)
		var b := t.basis
		var o := t.origin - middle
		var tint: Color = one[1]
		var custom: Color = one[2]
		buffer.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z,
			tint.r, tint.g, tint.b, tint.a, custom.r, custom.g, custom.b, custom.a])
	return buffer


static func many(mesh: Mesh, buffer: PackedFloat32Array) -> MultiMesh:
	var made := MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_colors = true
	made.use_custom_data = true
	made.mesh = mesh
	made.instance_count = buffer.size() / 20
	made.buffer = buffer
	return made


func _stand(named: String, what: MultiMesh, skin: Material, where: Vector3, reach: float, shadow: bool) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = named
	node.multimesh = what
	node.material_override = skin
	node.position = where
	node.visibility_range_end = reach
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (Leaves are cut-outs: the bounce light would take each card for a solid board.)
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(node)
	return node


# ---- trees ---------------------------------------------------------------------------------

## Every placeholder tree becomes a real one in the same place, the same way round and as big.
func _trees(map: Node3D) -> void:
	var list: Array = map.data.trees
	var poses: Array[Transform3D] = map.tree_source_poses
	if poses.size() != list.size(): return
	var image: Image = map.ground_image
	var frame: Rect2 = map.frame
	var near := {}          # "cell x, cell z, form": the near and middle trees there
	var between := {}
	var far := {}
	var counts := {}
	for i: int in list.size():
		var pose := poses[i]
		var at := pose.origin
		var scale := float(list[i][2])
		# What grows where: a stand is mostly one kind. Cedar in the woods and a few in the parks;
		# oak, pagoda tree and zelkova in the town.
		var woods := false
		if image != null:
			var pixel := image.get_pixel(clampi(int(at.x - frame.position.x), 0, image.get_width() - 1), clampi(int(at.z - frame.position.y), 0, image.get_height() - 1))
			woods = pixel.get_luminance() < 0.30
		var stand := own(floori(at.x / 70.0) * 31 + floori(at.z / 70.0) * 17 + 5, 3)
		if own(i, 4) < 0.16: stand = own(i, 5)
		var form := "broad_a"
		var sheet_cell := 0.0
		if stand < (0.42 if woods else 0.08):
			form = "cedar"
			sheet_cell = 2.0
		elif stand < 0.62:
			form = "broad_a" if own(i, 6) < 0.6 else "broad_b"
			# (Oak in the woods; a street tree here is zelkova or camphor, with a leaf half the size.)
			if not woods: sheet_cell = 1.0
		elif stand < 0.84:
			form = "broad_b" if own(i, 6) < 0.6 else "broad_a"
			sheet_cell = 1.0
		else:
			form = "vase"
			sheet_cell = 0.0 if woods and own(i, 7) < 0.6 else 1.0
		var wide := lerpf(0.88, 1.14, own(i, 8))
		var tall := lerpf(0.90, 1.14, own(i, 9))
		# Beside a building the crown is cut back off the wall, as it would be.
		if not woods and map.world != null:
			for side: Vector2 in [Vector2(2.0, 0), Vector2(-2.0, 0), Vector2(0, 2.0), Vector2(0, -2.0)]:
				if map.world.solid_at(at.x + side.x * scale, at.z + side.y * scale):
					wide *= 0.74
					break
		var light := lerpf(0.80, 1.20, own(i, 10)) * lerpf(0.9, 1.1, stand)
		var warm := lerpf(-0.10, 0.14, own(i, 11))
		var one := row(Transform3D(pose.basis * Basis.from_scale(Vector3(wide, tall, wide)), at),
			Color(light * (1.0 + warm), light, light * (1.0 - warm * 0.8)), Color(sheet_cell, own(i, 12), 0.0, 0.0))
		_add(near, at, CELL, one, form)
		_add(between, at, MIDDLE_CELL, one, form)
		_add(far, at, FAR_CELL, one, "cedar" if form == "cedar" else "broad_a")
		counts[form] = int(counts.get(form, 0)) + 1
	for key: Array in near:
		var middle := _middle(key, CELL)
		# (Reach is measured from the middle of what is in the cell: half its diagonal and a crown.)
		_stand("Trees_near", many(Forms.mesh(key[2], 0), pack(near[key], middle)), leaf_skin(Vector2.ZERO, NEAR_TO_MIDDLE), middle, NEAR_TO_MIDDLE.y + 64.0, true)
	for key: Array in between:
		var middle := _middle(key, MIDDLE_CELL)
		_stand("Trees_middle", many(Forms.mesh(key[2], 1), pack(between[key], middle)), leaf_skin(NEAR_TO_MIDDLE, MIDDLE_TO_FAR), middle, MIDDLE_TO_FAR.y + 121.0, true)
	for key: Array in far:
		var middle := _middle(key, FAR_CELL)
		_stand("Trees_far", many(Forms.mesh(key[2], 2), pack(far[key], middle)), leaf_skin(MIDDLE_TO_FAR, Vector2.ZERO, true), middle, 0.0, false)
	# The placeholders go out of the picture; their nodes, rows and colliders stay.
	for child: Node in map.get_children():
		if child is MultiMeshInstance3D and (str(child.name).begins_with("TreeCrowns") or str(child.name).begins_with("TreeTrunks")): (child as Node3D).visible = false
	# The shop row's 24 earlier models too: one street, one kind of leaf.
	var earlier := map.get_node_or_null("OriginalStreetTrees") as Node3D
	if earlier != null: earlier.visible = false
	report["trees"] = counts
	report["tree_cells"] = [near.size(), between.size(), far.size()]
	var sizes: Array = []
	for level: int in 3: sizes.append(Forms.mesh("broad_a", level).surface_get_array_len(0) / 3)
	report["tree_triangles"] = sizes


## Puts `one` in the cell it stands in, with others of its form.
static func _add(cells: Dictionary, at: Vector3, wide: float, one: Array, form := "") -> void:
	var key := [floori(at.x / wide), floori(at.z / wide), form]
	if not cells.has(key): cells[key] = []
	(cells[key] as Array).append(one)


static func _middle(key: Array, wide: float) -> Vector3:
	return Vector3((int(key[0]) + 0.5) * wide, 0.0, (int(key[1]) + 0.5) * wide)


# ---- hills ---------------------------------------------------------------------------------

## The hill mesh again at twice the points, with spurs and gullies on it, each point knowing
## whether it lies on a ridge or in a fold; woods on it; and crowns standing up out of the woods,
## so a skyline is treetops and not a ruled curve.
func _hills(map: Node3D) -> void:
	var node := map.get_node_or_null("Mountains") as MeshInstance3D
	if node == null or node.mesh == null or node.mesh.get_surface_count() == 0: return
	var old: PackedVector3Array = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	const STEP := 60.0
	var origin := Vector2(INF, INF)
	for v: Vector3 in old: origin = Vector2(minf(origin.x, v.x), minf(origin.y, v.z))
	var tops := {}
	for v: Vector3 in old: tops[Vector2i(roundi((v.x - origin.x) / STEP), roundi((v.z - origin.y) / STEP))] = v.y
	var frame: Rect2 = map.frame
	var noise := FastNoiseLite.new()
	noise.seed = 31
	noise.frequency = 0.0062
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 3
	# Heights on the finer grid: between the old points, and the relief the old ones could not hold,
	# which starts from nothing at the map's edge so the two grounds still meet.
	var fine := {}
	var cells: Array[Vector2i] = []
	# (Only the squares the old mesh had: its first corner is each square's own.)
	for n: int in range(0, old.size(), 6): cells.append(Vector2i(roundi((old[n].x - origin.x) / STEP), roundi((old[n].z - origin.y) / STEP)))
	# And the squares lying across the map's edge, which the old mesh left out: the sky showed through
	# under the hills there. Their corners inside the map lie a little under the ground.
	var have := {}
	for key: Vector2i in cells: have[key] = true
	for key: Vector2i in have.keys():
		for j: int in range(-1, 2):
			for i: int in range(-1, 2):
				var by := key + Vector2i(i, j)
				if have.has(by): continue
				var whole := true
				for corner: Vector2i in [by, by + Vector2i(1, 0), by + Vector2i(0, 1), by + Vector2i(1, 1)]:
					if tops.has(corner): continue
					var at := origin + Vector2(corner) * STEP
					if not frame.has_point(at):
						whole = false
						break
					tops[corner] = float(map.ground_height(at.x, at.y)) - 3.0
				if not whole: continue
				have[by] = true
				cells.append(by)
	for key: Vector2i in cells:
		var a := float(tops[key])
		var b := float(tops[key + Vector2i(1, 0)])
		var c := float(tops[key + Vector2i(0, 1)])
		var d := float(tops[key + Vector2i(1, 1)])
		for j: int in 3:
			for i: int in 3:
				var k := key * 2 + Vector2i(i, j)
				if fine.has(k): continue
				var x := origin.x + k.x * STEP * 0.5
				var z := origin.y + k.y * STEP * 0.5
				var out := maxf(maxf(frame.position.x - x, x - frame.end.x), maxf(frame.position.y - z, z - frame.end.y))
				var high := lerpf(lerpf(a, b, i * 0.5), lerpf(c, d, i * 0.5), j * 0.5)
				fine[k] = high + noise.get_noise_2d(x, z) * 15.0 * smoothstep(20.0, 260.0, out) * smoothstep(4.0, 70.0, high)
	var index := {}
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	for k: Vector2i in fine:
		index[k] = points.size()
		var here := float(fine[k])
		var l := float(fine.get(k + Vector2i(-1, 0), here))
		var r := float(fine.get(k + Vector2i(1, 0), here))
		var u := float(fine.get(k + Vector2i(0, -1), here))
		var w := float(fine.get(k + Vector2i(0, 1), here))
		points.append(Vector3(origin.x + k.x * STEP * 0.5, here, origin.y + k.y * STEP * 0.5))
		normals.append(Vector3(l - r, STEP, u - w).normalized())
		colours.append(Color(clampf(0.5 + (here - (l + r + u + w) * 0.25) * 0.11, 0.0, 1.0), 0, 0))
	var faces := PackedInt32Array()
	for key: Vector2i in cells:
		for j: int in 2:
			for i: int in 2:
				var k := key * 2 + Vector2i(i, j)
				var a: int = index[k]
				var b: int = index[k + Vector2i(1, 0)]
				var c: int = index[k + Vector2i(0, 1)]
				var d: int = index[k + Vector2i(1, 1)]
				faces.append_array([a, b, c, b, d, c])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	node.mesh = mesh
	var skin := ShaderMaterial.new()
	skin.shader = HILLS
	var wood := leaf_skin(Vector2.ZERO, Vector2.ZERO, true).duplicate() as ShaderMaterial
	for one: ShaderMaterial in [skin, wood]:
		one.set_shader_parameter("haze_per_metre", HAZE)
		one.set_shader_parameter("haze_colour", Vector3(0.03, 0.04, 0.065) if bool(map.evening) else Vector3(0.22, 0.275, 0.33))
	node.material_override = skin
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The crowns on the skyline: single clumps turned to the viewer, thickest along the ridges.
	var dice := RandomNumberGenerator.new()
	dice.seed = 20261215
	var groups := {}
	var total := 0
	for k: Vector2i in fine:
		var n: int = index[k]
		var ridge := colours[n].r
		if points[n].y < 14.0: continue
		for tree: int in (5 if ridge > 0.62 else (2 if ridge > 0.45 else 1)):
			var spot := points[n] + Vector3(dice.randf_range(-15, 15), 0, dice.randf_range(-15, 15))
			spot.y -= (normals[n].x * (spot.x - points[n].x) + normals[n].z * (spot.z - points[n].z)) / normals[n].y
			if frame.grow(6.0).has_point(Vector2(spot.x, spot.z)): continue
			var cedar := dice.randf() < 0.45
			var big := dice.randf_range(9.0, 15.0)
			var light := dice.randf_range(0.50, 0.85) * lerpf(0.75, 1.0, ridge)
			var tint := Color(light * 0.62, light * 0.70, light * 0.66) if cedar else Color(light, light, light)
			_add(groups, spot, 700.0, row(Transform3D(Basis.from_scale(Vector3(big, big, big)), spot + Vector3(0, big * 0.22, 0)), tint, Color(2.0 if cedar else float(dice.randi_range(0, 1)), dice.randf(), 0, 0)))
			total += 1
	for key: Array in groups:
		var middle := _middle(key, 700.0)
		_stand("HillCrowns", many(Forms.mesh("sprig"), pack(groups[key], middle)), wood, middle, 0.0, false)
	report["hills"] = {"triangles": faces.size() / 3, "crowns": total}


# ---- the ground ----------------------------------------------------------------------------

## One pixel a metre: red where a building stands, green where the ground is paved over.
static func built_picture(map: Node3D) -> Image:
	var ground: Image = map.ground_image
	var frame: Rect2 = map.frame
	var picture := Image.create(ground.get_width(), ground.get_height(), false, Image.FORMAT_RG8)
	for street: Node3D in map.street_edges:
		var far := float(street.half) + float(street.footway_wide) + float(street.forecourt)
		for run: Vector2 in street.runs:
			var s := run.x - 1.0
			while s < run.y + 1.0:
				var out := 0.0
				while out <= far + 0.4:
					var p: Vector3 = street.at(s, out)
					picture.fill_rect(Rect2i(int(p.x - frame.position.x), int(p.z - frame.position.y), 1, 1), Color(0, 1, 0))
					out += 0.8
				s += 0.8
	for space: Dictionary in map.data.get("spaces", []):
		if str(space.kind) in ["coin car park", "petrol station", "plaza", "station square", "square", "charging station"]:
			picture.fill_rect(Rect2i(int(float(space.x) - float(space.w) * 0.5 - frame.position.x), int(float(space.z) - float(space.d) * 0.5 - frame.position.y), ceili(float(space.w)), ceili(float(space.d))), Color(0, 1, 0))
	var kinds: Array = map.data.kinds
	for box: Array in map.data.boxes:
		var kind: String = kinds[int(box[7])]
		if kind in ["deck", "signal", "mast", "vehicle"] or kind.begins_with("charger"): continue
		var x := float(box[0]) - frame.position.x
		var z := float(box[2]) - frame.position.y
		var turn := deg_to_rad(float(box[6]))
		var hw := float(box[3]) * 0.5
		var hd := float(box[5]) * 0.5
		var c := cos(turn)
		var s := sin(turn)
		if absf(c * s) < 0.02:
			var half := Vector2(hw, hd) if absf(c) > 0.5 else Vector2(hd, hw)
			picture.fill_rect(Rect2i(floori(x - half.x), floori(z - half.y), maxi(1, roundi(half.x * 2.0)), maxi(1, roundi(half.y * 2.0))), Color(1, 1, 0))
			continue
		var deep := absf(s) * hw + absf(c) * hd
		for line: int in range(floori(z - deep), ceili(z + deep)):
			var dz := float(line) + 0.5 - z
			# The stretch of this row inside the turned box: both its width and its depth hold.
			var lo := -INF
			var hi := INF
			for side: Array in [[c, -s * dz, hw], [s, c * dz, hd]]:
				var one := (-float(side[2]) - float(side[1])) / float(side[0])
				var two := (float(side[2]) - float(side[1])) / float(side[0])
				lo = maxf(lo, minf(one, two))
				hi = minf(hi, maxf(one, two))
			if hi > lo: picture.fill_rect(Rect2i(floori(x + lo), line, maxi(1, roundi(hi - lo)), 1), Color(1, 1, 0))
	picture.generate_mipmaps()
	return picture


func _ground(map: Node3D) -> void:
	var ground := map.get_node_or_null("Ground")
	if ground == null or map.ground_image == null: return
	var piece := (ground.get_child(0) if ground.get_child_count() > 0 else ground) as GeometryInstance3D
	var skin := piece.material_override as ShaderMaterial
	var built := ImageTexture.create_from_image(built_picture(map))
	skin.set_shader_parameter("built", built)
	var earth := "res://assets/shinrai/parks/midori_park/materials/vostok_environment_20261028/dirt/"
	skin.set_shader_parameter("earth_colour", load(earth + "dirt_diff_2k.jpg"))
	skin.set_shader_parameter("earth_normal", load(earth + "dirt_nor_gl_1k.jpg"))
	skin.set_shader_parameter("lived_in", true)
	# The grass that goes with the viewer.
	var grass := ShaderMaterial.new()
	grass.shader = GRASS
	grass.set_shader_parameter("follow", true)
	for key: String in ["ground_map", "height_map", "grid", "cell"]: grass.set_shader_parameter(key, skin.get_shader_parameter(key))
	grass.set_shader_parameter("built", built)
	grass.set_shader_parameter("corner", map.frame.position)
	grass.set_shader_parameter("patch_metres", 42.0)
	grass.set_shader_parameter("fade_from", 12.0)
	grass.set_shader_parameter("fade_to", 20.5)
	var tufts := MultiMesh.new()
	tufts.transform_format = MultiMesh.TRANSFORM_3D
	tufts.mesh = tuft_mesh()
	tufts.instance_count = TUFTS
	var still := PackedFloat32Array()
	still.resize(TUFTS * 12)
	for i: int in TUFTS:
		still[i * 12] = 1.0
		still[i * 12 + 5] = 1.0
		still[i * 12 + 10] = 1.0
	tufts.buffer = still
	var node := _stand("Grass", tufts, grass, Vector3.ZERO, 0.0, false)
	node.custom_aabb = AABB(Vector3(-4000, -100, -4000), Vector3(8000, 900, 8000))
	report["grass"] = {"tufts": TUFTS, "triangles": TUFTS * tufts.mesh.surface_get_array_len(0) / 3}


## Eleven blades from one root, each bent its own way: 24 cm at the tallest.
static func tuft_mesh() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 11:
		var a := k * 2.399963
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * dice.randf_range(0.0045, 0.0075)
		var foot := out * dice.randf_range(0.005, 0.085)
		var high := dice.randf_range(0.06, 0.19) * (1.25 if k < 3 else 1.0)
		var mid := foot + out * high * 0.22 + Vector3(0, high * 0.62, 0)
		var tip := foot + out * high * dice.randf_range(0.45, 0.9) + Vector3(0, high, 0)
		var n := (out * 0.5 + Vector3.UP * 0.5).normalized()
		for p: Array in [[foot - side, 0.0], [foot + side, 0.0], [mid + side * 0.8, 0.6], [foot - side, 0.0], [mid + side * 0.8, 0.6], [mid - side * 0.8, 0.6], [mid - side * 0.8, 0.6], [mid + side * 0.8, 0.6], [tip, 1.0]]:
			tool.set_normal(n)
			tool.set_uv(Vector2(0, p[1]))
			tool.add_vertex(p[0])
	return tool.commit()


## A dozen dead leaves lying about a point, each tilted and curled its own way.
static func litter_mesh() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 23
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 11:
		var long := dice.randf_range(0.022, 0.045)
		var turn := Basis(Vector3.UP, dice.randf() * TAU) * Basis(Vector3.RIGHT, dice.randf_range(-0.35, 0.35))
		var at := Vector3(dice.randfn(0.0, 0.16), 0.008 + dice.randf() * 0.012, dice.randfn(0.0, 0.045))
		var lift := dice.randf_range(0.2, 0.7)
		var p: Array = [Vector3(0, 0, -long), Vector3(long * 0.5, long * 0.28, 0), Vector3(0, long * lift * 0.4, long), Vector3(-long * 0.5, long * 0.28, 0)]
		for n: int in [0, 1, 2, 0, 2, 3]:
			tool.set_normal(turn * Vector3(0.3 if n == 1 else -0.3, 1, 0).normalized())
			tool.set_uv(Vector2(0, dice.randf_range(0.5, 0.9)))
			tool.add_vertex(at + turn * (p[n] as Vector3))
	return tool.commit()


# ---- kerbs, walls and parked cars ------------------------------------------------------------

## Along every built street: weeds in the joint at the back of the footway, dead leaves where the
## gutter's fall leaves them, damp at the footway's back. And oil under wherever a car stands.
func _streets(map: Node3D) -> void:
	var weeds := {}
	var litter := {}
	var stains := {}
	var dice := RandomNumberGenerator.new()
	dice.seed = 5150
	for street: Node3D in map.street_edges:
		if street.is_round: continue
		var doors: Array[Vector3] = []
		if map.world != null:
			for index: int in map._houses_near(street.get_meta("edge")):
				var site: Dictionary = map.world.site(index)
				if bool(site.ok): doors.append((site.frame as Transform3D) * Vector3(float(site.spec.doors[0].at), 0.0, 0.0))
		var half := float(street.half)
		var back := half + float(street.footway_wide)
		for run: Vector2 in street.runs:
			var s := run.x + dice.randf() * 0.6
			# How tended this stretch is wanders along the street: weeds and leaves come in company.
			var mood := dice.randf()
			while s < run.y - 0.2:
				mood = clampf(mood + dice.randf_range(-0.28, 0.28), 0.0, 1.0)
				var out_way: Vector3 = (street.at(s, 1.0) - street.at(s, 0.0))
				out_way.y = 0.0
				out_way = out_way.normalized()
				var along := Vector3(-out_way.z, 0, out_way.x)
				var tended := false
				for drop: Vector2 in street.drops:
					if s > drop.x - 0.4 and s < drop.y + 0.4: tended = true
				var back_edge: Vector3 = street.at(s, back)
				for door: Vector3 in doors:
					if absf((door - back_edge).dot(along)) < 1.1 and absf((door - back_edge).dot(out_way)) < 7.0: tended = true
				if back - half > 0.5 and not tended and mood > 0.42:
					for n: int in dice.randi_range(1, 4 if mood > 0.75 else 2):
						var p: Vector3 = street.at(s + dice.randf_range(-0.3, 0.3), back - dice.randf_range(0.0, 0.035))
						p.y = street.top(s) - 0.005
						var big := dice.randf_range(0.2, 0.55)
						_add(weeds, p, STREET_CELL, row(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(big * 1.1, big, big * 1.1)), p), weed_tone(dice), Color(0, 0, 0, 0)))
				if mood > 0.50:
					# In the gutter, against the kerb's foot.
					var p: Vector3 = street.at(s, half - dice.randf_range(0.03, 0.12), GUTTER_LOW + 0.002)
					var tone := Color(0.16, 0.10, 0.045).lerp(Color(0.21, 0.165, 0.07), dice.randf()) * dice.randf_range(0.6, 1.1)
					_add(litter, p, STREET_CELL, row(Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)) * Basis.from_scale(Vector3.ONE * dice.randf_range(0.75, 1.2)), p), tone, Color(0, 0, 0, 0)))
				if mood < 0.62 and back - half > 0.5:
					# Wet and green on the footway's back edge, where the wall keeps the sun off it.
					var deep := dice.randf_range(0.14, 0.34)
					var p: Vector3 = street.at(s, back - deep * 0.5)
					p.y = street.top(s) + 0.006
					_add(stains, p, STREET_CELL, row(flat(p, along, out_way, dice.randf_range(1.1, 2.6), deep), Color.WHITE, Color(2, dice.randf(), dice.randf_range(0.45, 0.9), 0)))
				s += dice.randf_range(0.7, 1.7)
	var oil := 0
	for entry: Array in map.taken:
		if float(entry[1]) < 1.7 or float(entry[1]) > 4.0 or oil > 400: continue
		var p: Vector3 = entry[0]
		p.y = maxf(p.y, map.ground_height(p.x, p.z)) + 0.022
		var turn := dice.randf() * TAU
		_add(stains, p, STREET_CELL, row(flat(p, Vector3(cos(turn), 0, sin(turn)), Vector3(-sin(turn), 0, cos(turn)), 1.5, 1.3), Color.WHITE, Color(1, dice.randf(), 0.85, 0)))
		oil += 1
	var grass := ShaderMaterial.new()
	grass.shader = GRASS
	grass.set_shader_parameter("fade_from", 32.0)
	grass.set_shader_parameter("fade_to", 50.0)
	var counts := {}
	for group: Array in [["Weeds", weeds, tuft_mesh(), grass, 96.0], ["Litter", litter, litter_mesh(), grass, 96.0], ["Stains", stains, stain_mesh(), stain_skin(), 116.0]]:
		var cells: Dictionary = group[1]
		var n := 0
		for key: Array in cells:
			var middle := _middle(key, STREET_CELL)
			n += (cells[key] as Array).size()
			_stand(group[0], many(group[2], pack(cells[key], middle)), group[3], middle, float(group[4]), false)
		counts[str(group[0]).to_lower()] = n
	counts["oil"] = oil
	report["streets"] = counts


static func weed_tone(dice: RandomNumberGenerator) -> Color:
	var tone := Color(0.085, 0.10, 0.040).lerp(Color(0.15, 0.145, 0.065), dice.randf())
	return tone.lerp(Color(0.21, 0.17, 0.09), 0.6) if dice.randf() < 0.2 else tone


## A patch lying flat: `up_side` is the way its top edge lies.
static func flat(at: Vector3, along: Vector3, up_side: Vector3, long: float, deep: float) -> Transform3D:
	var x := along if along.cross(up_side).y > 0.0 else -along
	return Transform3D(Basis(x * long, up_side * deep, Vector3.UP), at)


static func stain_mesh() -> QuadMesh:
	if _stain_mesh == null: _stain_mesh = QuadMesh.new()
	return _stain_mesh


static func stain_skin() -> ShaderMaterial:
	if _stain_skin == null:
		_stain_skin = ShaderMaterial.new()
		_stain_skin.shader = STAIN
	return _stain_skin


## What map1_green_plot.gd needs to know of the map before the first house is made, and the
## house shells' own wear switched on.
func _plots(map: Node3D) -> void:
	Plot.begin(map, self)
	var skin := load(HOUSE_SKIN) as ShaderMaterial
	skin.set_shader_parameter("hedge_leaf", sheet("green_hedge.png"))
	skin.set_shader_parameter("hedge_leaf_normal", sheet("green_hedge_n.png"))
	skin.set_shader_parameter("lived_in", true)
