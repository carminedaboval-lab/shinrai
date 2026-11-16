extends Node3D
## Original Midori prototypes on existing Map1 anchors; no generated art/collision.
const Landscape = preload("res://scripts/midori_south_street_landscape.gd")
const MeshArrays = preload("res://scripts/midori_south_street_mesh_arrays.gd")
const Kit = preload("res://scripts/biomes/biome_kit.gd")
const MODELS := ["Tree EZTree0.Medium011", "Tree EZTree0.Medium010"]
const LIMIT := 24
const NEAR_METRES := 25.0
const CELL := 32.0
const HEIGHT := 6.4

static func install(map: Node3D, rows: Array, source_poses: Array[Transform3D], trunks: MultiMesh, crowns: MultiMesh) -> Dictionary:
	if map == null or not map.has_method("on_ground") or trunks == null or crowns == null:
		return _fail("missing Map1 ground sampler or native MultiMeshes")
	var existing := map.get_node_or_null("OriginalStreetTrees")
	if existing != null:
		return existing.get_meta("installation_report", {"ok":false,"error":"name occupied"})
	if rows.size() != source_poses.size() or rows.size() != trunks.instance_count or rows.size() != crowns.instance_count:
		return _fail("rows, cached source poses and native instance counts differ")
	var data: Variant = map.get("data")
	if not data is Dictionary: return _fail("Map1 data absent")
	var points: Array[Vector2] = []
	for edge: Dictionary in data.get("street_edges", []):
		if str(edge.get("name", "")) != "shop row": continue
		for p: Array in edge.get("points", []):
			if p.size() < 2: return _fail("invalid shop-row point")
			points.append(Vector2(float(p[0]), float(p[1])))
		break
	if points.size() < 2: return _fail("shop-row polyline absent")
	var selected: Array = _select(rows, points)
	if selected.is_empty(): return _fail("no existing tree anchors within 25m of shop row")
	var models: Array = []
	for model: String in MODELS:
		var info := _measure(model)
		if not bool(info.get("ok", false)): return _fail(str(info.get("error", model)))
		models.append(info)
	var group := Node3D.new()
	group.name = "OriginalStreetTrees"
	var cells := [{}, {}]
	var records: Array = []
	var total_triangles := 0
	for rank: int in selected.size():
		var id: int = int(selected[rank].id)
		var row: Array = rows[id]
		var scale := float(row[2])
		var native: Transform3D = source_poses[id]
		var lengths := Vector3(native.basis.x.length(), native.basis.y.length(), native.basis.z.length())
		if not native.origin.is_finite() or not lengths.is_finite() or scale <= 0.0 or not is_finite(scale) or not lengths.is_equal_approx(Vector3.ONE * scale):
			group.free(); return _fail("cached native pose is not finite/uniform for tree " + str(id))
		if absf(native.basis.determinant() - scale * scale * scale) > 0.0001 * maxf(1.0, scale * scale * scale):
			group.free(); return _fail("cached native pose is not a proper uniform rotation for tree " + str(id))
		var ground: Variant = map.call("on_ground", float(row[0]), float(row[1]), 0.0)
		if not ground is Vector3 or not (ground as Vector3).is_finite():
			group.free(); return _fail("invalid physical ground for tree " + str(id))
		var variant := 1 if (rank + 1) % 5 == 0 else 0
		var info: Dictionary = models[variant]
		var basis := native.basis * Basis.from_scale(Vector3.ONE * (HEIGHT / float(info.height)))
		var anchor: Vector3 = info.anchor
		var pose := Transform3D(basis, (ground as Vector3) - basis * anchor)
		var key := Vector2i(floori(ground.x / CELL), floori(ground.z / CELL))
		if not cells[variant].has(key): cells[variant][key] = []
		(cells[variant][key] as Array).append(pose)
		total_triangles += int(info.triangles)
		records.append({"id":id,"model":MODELS[variant],"cell":[key.x,key.y],"row":row.duplicate(),"distance_to_line":selected[rank].distance,
			"distance_to_midpoint":selected[rank].middle,"ground":_v(ground),"native_source_pose":_t(native),
			"root_pose":_t(pose),"target_height":HEIGHT * scale,"source_anchor":_v(anchor),
			"placed_bark_anchor":_v(pose * anchor),"conservative_placed_bounds":_box(pose * (info.bounds as AABB))})
	var batch_records: Array = []
	for variant: int in models.size():
		var info: Dictionary = models[variant]
		var keys: Array = cells[variant].keys()
		keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
		for key: Vector2i in keys:
			var list: Array = cells[variant][key]
			var ids: Array = []
			for record: Dictionary in records:
				if record.model == MODELS[variant] and record.cell == [key.x, key.y]: ids.append(int(record.id))
			var centre := Vector3((key.x + 0.5) * CELL, 0.0, (key.y + 0.5) * CELL)
			for part: Dictionary in info.parts:
				var packed: PackedFloat32Array = Kit.pack_transforms(list, part.relative, centre)
				if packed.size() != list.size() * 12:
					group.free(); return _fail("native transform pack length differs")
				for value: float in packed:
					if not is_finite(value): group.free(); return _fail("nonfinite packed tree transform")
				var many := MultiMesh.new()
				many.transform_format = MultiMesh.TRANSFORM_3D
				many.mesh = part.mesh
				many.instance_count = list.size()
				many.buffer = packed
				var node := MultiMeshInstance3D.new()
				node.name = "OriginalTree_%d_%d_%d_%s" % [variant, key.x, key.y, part.name]
				node.multimesh = many
				node.material_override = part.material
				node.cast_shadow = part.cast_shadow
				node.layers = part.layers
				node.lod_bias = part.lod_bias
				node.visibility_range_begin = 0.0
				node.visibility_range_end = 0.0
				node.position = centre
				group.add_child(node)
				if node.multimesh.mesh != part.mesh or node.material_override != part.material:
					group.free(); return _fail("authored mesh/material sharing failed")
				batch_records.append({"name":node.name,"model":MODELS[variant],"cell":[key.x,key.y],"tree_ids":ids.duplicate(),"instances":list.size(),
					"base_triangles":int(part.triangles) * list.size(),"mesh":_ref(part.mesh),"material":_ref(part.material),
					"relative_transform":_t(part.relative),"shadow_mesh":_ref(part.shadow_mesh),"lods_shared_via_original_mesh":true,"lod_bias":part.lod_bias})
	if batch_records.is_empty(): group.free(); return _fail("no reusable batches built")
	var report := {"ok":true,"installed":true,"scope":"up to 24 existing shop-row tree IDs; original Midori assets; no collision or FPS claim",
		"source_pack":Landscape.TREE_PACK,"selection":"distance to polyline, then arclength-midpoint distance, then original ID",
		"radius_metres":NEAR_METRES,"cell_metres":CELL,"target_height_per_row_scale":HEIGHT,
		"native_tree_count":rows.size(),"selected_count":selected.size(),"base_triangles":total_triangles,
		"batch_count":batch_records.size(),"trees":records,"batches":batch_records,"models":[]}
	for info: Dictionary in models:
		(report.models as Array).append({"name":info.name,"base_triangles":info.triangles,"referenced_bounds":_box(info.bounds),
			"referenced_height":info.height,"bark_ring_vertices":info.ring_count,"bark_anchor":_v(info.anchor)})
	group.set_meta("installation_report", report)
	# Transaction commit: fallback instances remain intact until every part/buffer passes.
	map.add_child(group)
	var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	for item: Dictionary in selected:
		trunks.set_instance_transform(int(item.id), hidden)
		crowns.set_instance_transform(int(item.id), hidden)
	return report

static func _select(rows: Array, points: Array[Vector2]) -> Array:
	var lengths: Array[float] = [0.0]
	for i: int in range(1, points.size()): lengths.append(lengths[-1] + points[i-1].distance_to(points[i]))
	var middle := points[0]
	for i: int in range(1, points.size()):
		if lengths[i] >= lengths[-1] * 0.5:
			middle = points[i-1].lerp(points[i], (lengths[-1] * 0.5 - lengths[i-1]) / maxf(lengths[i] - lengths[i-1], 0.000001))
			break
	var found: Array = []
	for id: int in rows.size():
		if not rows[id] is Array or rows[id].size() < 3: continue
		var row: Array = rows[id]
		var at := Vector2(float(row[0]), float(row[1]))
		if not at.is_finite(): continue
		var distance := INF
		for i: int in range(1, points.size()):
			distance = minf(distance, at.distance_to(Geometry2D.get_closest_point_to_segment(at, points[i-1], points[i])))
		if distance <= NEAR_METRES: found.append({"id":id,"distance":distance,"middle":at.distance_to(middle)})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.distance != b.distance: return a.distance < b.distance
		if a.middle != b.middle: return a.middle < b.middle
		return a.id < b.id)
	if found.size() > LIMIT: found.resize(LIMIT)
	return found

static func _measure(model: String) -> Dictionary:
	var prototype: Node3D = Landscape._prototype(Landscape.TREE_PACK, model)
	if prototype == null: return {"ok":false,"error":"missing original prototype " + model}
	var info := {"ok":false,"name":model,"parts":[],"triangles":0}
	var bounds := AABB()
	var first := true
	var bark: MeshInstance3D = null
	var bark_vertices: Array[Vector3] = []
	for child: Node in prototype.get_children():
		if not child is MeshInstance3D: continue
		var part := child as MeshInstance3D
		if part.mesh == null or part.mesh.get_surface_count() != 1 or part.mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
			prototype.free(); return {"ok":false,"error":model + " requires one triangle surface per part"}
		var material: Material = part.get_active_material(0)
		if material == null: prototype.free(); return {"ok":false,"error":model + " has no active material"}
		var arrays: Array = MeshArrays.read(part.mesh, 0)
		if arrays.size() != Mesh.ARRAY_MAX or arrays[Mesh.ARRAY_VERTEX] == null:
			prototype.free(); return {"ok":false,"error":model + " referenced arrays unavailable"}
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count: int = indices.size() if not indices.is_empty() else vertices.size()
		if count == 0 or count % 3 != 0: prototype.free(); return {"ok":false,"error":model + " invalid triangle count"}
		var unique := {}
		for i: int in count:
			var index: int = indices[i] if not indices.is_empty() else i
			if index < 0 or index >= vertices.size(): prototype.free(); return {"ok":false,"error":model + " invalid index"}
			var vertex: Vector3 = vertices[index]
			var point: Vector3 = part.transform * vertex
			if not point.is_finite(): prototype.free(); return {"ok":false,"error":model + " nonfinite source vertex"}
			bounds = AABB(point, Vector3.ZERO) if first else bounds.expand(point)
			first = false
			unique[vertex] = true
		if str(part.name).to_lower().contains("branches"):
			if bark != null: prototype.free(); return {"ok":false,"error":model + " ambiguous bark part"}
			bark = part
			for vertex: Vector3 in unique: bark_vertices.append(vertex)
		var shadow: Mesh = (part.mesh as ArrayMesh).shadow_mesh if part.mesh is ArrayMesh else null
		(info.parts as Array).append({"name":str(part.name),"mesh":part.mesh,"relative":part.transform,"material":material,
			"triangles":count / 3,"cast_shadow":part.cast_shadow,"layers":part.layers,"lod_bias":part.lod_bias,"shadow_mesh":shadow})
		info.triangles += count / 3
	if first or bounds.size.y <= 0.001 or bark == null or bark_vertices.is_empty():
		prototype.free(); return {"ok":false,"error":model + " lacks referenced bounds/bark"}
	var low := INF
	for vertex: Vector3 in bark_vertices: low = minf(low, vertex.y)
	var ring: Array[Vector3] = []
	for vertex: Vector3 in bark_vertices:
		if absf(vertex.y - low) <= 0.0001: ring.append(bark.transform * vertex)
	if ring.size() != 7: prototype.free(); return {"ok":false,"error":model + " lowest authored bark ring is not seven unique vertices: " + str(ring.size())}
	var anchor := Vector3.ZERO
	low = INF
	for point: Vector3 in ring:
		anchor += point
		low = minf(low, point.y)
	anchor /= float(ring.size())
	anchor.y = low
	info.merge({"ok":true,"bounds":bounds,"height":bounds.size.y,"anchor":anchor,"ring_count":ring.size()}, true)
	prototype.free()
	return info

static func _fail(message: String) -> Dictionary:
	push_error("Original Midori street trees: " + message + "; native fallback retained")
	return {"ok":false,"installed":false,"error":message,"native_fallback_retained":true}

static func _v(v: Vector3) -> Array: return [v.x, v.y, v.z]
static func _t(t: Transform3D) -> Array: return [_v(t.basis.x), _v(t.basis.y), _v(t.basis.z), _v(t.origin)]
static func _box(b: AABB) -> Dictionary: return {"position":_v(b.position),"size":_v(b.size)}
static func _ref(resource: Resource) -> Dictionary:
	return {} if resource == null else {"path":resource.resource_path,"id":resource.get_instance_id(),"name":resource.resource_name}
