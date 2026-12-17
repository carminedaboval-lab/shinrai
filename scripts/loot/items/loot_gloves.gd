extends Node
## Gloves on the hands, first person (part B of the loot slice, 2026-12-16).
##
## The hands job left one hook for this: viewmodel_hands.gd wear_gloves(root, glove, sides), with
## each hand its own surface of the shared bare arms ("Hand.L", "Hand.R"), and set_gloves() on the
## UZI viewmodel. This node only calls it: set_gloves() where a viewmodel has it, wear_gloves() on
## the viewmodel's tree otherwise, again after every gun change (a new viewmodel comes with bare
## hands), and on the arms that hold the crowbar.
##
## It uses the hook's skinned-mesh route, not a plain material on the hand surfaces: a material
## stops where the hand surface stops, which is a zig-zag of whole triangles across the wrist,
## and nothing has a thickness. So each glove is a shell built from the arm mesh itself: every
## triangle the hand and finger bones move, pushed out along its normal by the glove's real
## thickness, skinned to the same bones, and cut at the cuff by how much the hand bones move each
## point (carried in the vertex alpha and cut by alpha scissor), so the cuff is a smooth line round
## the wrist wherever the triangles fall. The bare hand's own normal map is kept, so the knuckle
## and joint creases show through as creases in the glove. No pattern is drawn on any of them.

const Hands = preload("res://scripts/viewmodel_hands.gd")

## (default) The looks: colour, roughness, fibre fuzz at the edge (rim), thickness (m), and how far
## up the wrist the cuff reaches (the share of the hand bones' pull where it is cut: lower is
## longer).
const LOOKS := {
	"gloves_work_thin": {"colour": Color(0.40, 0.39, 0.36), "rough": 1.0, "rim": 0.15, "thick": 0.0012, "cuff": 0.10},
	"gloves_leather": {"colour": Color(0.38, 0.24, 0.13), "rough": 0.55, "rim": 0.0, "thick": 0.0015, "cuff": 0.16},
	"gloves_tactical": {"colour": Color(0.055, 0.056, 0.060), "rough": 0.74, "rim": 0.05, "thick": 0.0020, "cuff": 0.12},
	"gloves_winter": {"colour": Color(0.08, 0.10, 0.17), "rough": 0.95, "rim": 0.15, "thick": 0.0032, "cuff": 0.06},
}

var player: Node3D
var inventory: Node
var hold: Node
var worn := ""
var _materials := {}
var _shells := {}
var _applied_to := 0          # instance id of the viewmodel last dressed
var _applied_id := "-"
var _retry := 0.0
## For the probe: how the last dressing went ("set_gloves", "wear_gloves", "no arms yet", "bare").
var last_route := ""


func material_for(id: String, skin_material: Material = null) -> Material:
	if id.is_empty() or not LOOKS.has(id): return null
	if _materials.has(id): return _materials[id]
	var look: Dictionary = LOOKS[id]
	var made := StandardMaterial3D.new()
	made.resource_name = "Glove_" + id
	made.albedo_color = look.colour
	made.vertex_color_use_as_albedo = true          # rgb is white; alpha carries the cuff
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	made.alpha_scissor_threshold = 0.5
	made.metallic = 0.0
	made.roughness = float(look.rough)
	if float(look.rim) > 0.0:
		made.rim_enabled = true
		made.rim = float(look.rim)
		made.rim_tint = 0.6
	if skin_material is StandardMaterial3D and (skin_material as StandardMaterial3D).normal_enabled:
		made.normal_enabled = true
		made.normal_texture = (skin_material as StandardMaterial3D).normal_texture
		made.normal_scale = (skin_material as StandardMaterial3D).normal_scale * 0.8
	_materials[id] = made
	return made


## The glove `id` as a skinned shell over `arms` (a BareArms mesh), packed for wear_gloves().
func shell_for(arms: MeshInstance3D, id: String) -> PackedScene:
	if arms == null or arms.mesh == null or arms.skin == null or not LOOKS.has(id): return null
	var key := "%d:%s" % [arms.mesh.get_instance_id(), id]
	if _shells.has(key): return _shells[key]
	var look: Dictionary = LOOKS[id]
	var source := arms.mesh as ArrayMesh
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count := points.size()
	if bones.is_empty() or normals.size() != count: return null
	var per := bones.size() / count
	var hand_bind := PackedByteArray()
	hand_bind.resize(arms.skin.get_bind_count())
	for bind: int in arms.skin.get_bind_count():
		var bone_name := arms.skin.get_bind_name(bind)
		hand_bind[bind] = 1 if (bone_name.contains("hand.") or bone_name.contains("f_") or bone_name.contains("thumb") or bone_name.contains("palm")) else 0
	var pull := PackedFloat32Array()
	pull.resize(count)
	for v: int in count:
		for k: int in per:
			var b := bones[v * per + k]
			if b >= 0 and b < hand_bind.size() and hand_bind[b] == 1: pull[v] += weights[v * per + k]
	var cuff := float(look.cuff)
	var colours := PackedColorArray()
	colours.resize(count)
	var grown := PackedVector3Array()
	grown.resize(count)
	for v: int in count:
		# Alpha 0.5 (the scissor) falls where the hands' pull is `cuff`.
		colours[v] = Color(1, 1, 1, clampf(pull[v] / (2.0 * cuff), 0.0, 1.0))
		grown[v] = points[v] + normals[v] * float(look.thick)
	var kept := PackedInt32Array()
	for s: int in source.get_surface_count():
		var indices: PackedInt32Array = source.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
		for t: int in range(0, indices.size(), 3):
			var a := indices[t]; var b := indices[t + 1]; var c := indices[t + 2]
			if maxf(pull[a], maxf(pull[b], pull[c])) >= cuff * 0.5:
				kept.append_array([a, b, c])
	if kept.is_empty(): return null
	var copy := arrays.duplicate()
	copy[Mesh.ARRAY_VERTEX] = grown
	copy[Mesh.ARRAY_COLOR] = colours
	copy[Mesh.ARRAY_INDEX] = kept
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Glove_" + id
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, copy, [], {}, source.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	mesh.surface_set_material(0, material_for(id, arms.get_meta("bare_hand_material_R", source.surface_get_material(0))))
	var piece := MeshInstance3D.new()
	piece.name = "Glove"
	piece.mesh = mesh
	piece.skin = arms.skin
	var scene := PackedScene.new()
	scene.pack(piece)
	piece.free()
	_shells[key] = scene
	return scene


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or inventory == null: return
	var want := str((inventory.worn_gloves as Dictionary).get("id", ""))
	var vm: Node = player.get("uzi_viewmodel")
	var vm_id := vm.get_instance_id() if vm != null and is_instance_valid(vm) else 0
	if want != worn:
		worn = want
		_retry = 0.0
		_dress_bar(want)
	if vm_id == _applied_to and _applied_id == want: return
	# A new gun's arms are built a moment after it is: try again a few times a second until they are.
	_retry -= delta
	if _retry > 0.0: return
	_retry = 0.25
	if vm_id == 0: return
	if _dress(vm, want):
		_applied_to = vm_id
		_applied_id = want


func _dress_bar(id: String) -> void:
	if hold == null: return
	var arms_root: Node = hold.get("_arms")
	if arms_root == null: return
	var arms := arms_root.find_child(Hands.ARM_MESH, true, false) as MeshInstance3D
	hold.set_glove(shell_for(arms, id) if not id.is_empty() else null)


## Puts the gloves `id` ("" bare) on a gun's hands. True once it took.
func _dress(vm: Node, id: String) -> bool:
	var arms := vm.find_child(Hands.ARM_MESH, true, false) as MeshInstance3D
	if arms == null:
		last_route = "no arms yet"
		return false
	var glove: Resource = shell_for(arms, id) if not id.is_empty() else null
	if not id.is_empty() and glove == null:
		last_route = "no shell for these arms"
		return false
	strip(arms.get_parent())
	if vm.has_method("set_gloves"):
		var done := bool(vm.call("set_gloves", glove))
		last_route = ("set_gloves" if glove != null else "bare") if done else "set_gloves refused"
		if done: return true
	var ok := Hands.wear_gloves(arms.get_parent(), glove)
	last_route = ("wear_gloves" if glove != null else "bare") if ok else "wear_gloves refused"
	return ok


## Takes every glove shell off a rig at once. wear_gloves() frees the old "WornGloves" with
## queue_free, so a new pair hung in the same frame is renamed by the engine and the next change
## would not find it; removing ours first keeps one pair on the hands.
static func strip(rig: Node) -> void:
	if rig == null: return
	for child: Node in rig.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null and str((child as MeshInstance3D).mesh.resource_name).begins_with("Glove_"):
			rig.remove_child(child)
			child.queue_free()


## The glove the gun in his hands wears now ("" bare), read off its rig.
func gun_glove() -> String:
	var vm: Node = player.get("uzi_viewmodel") if player != null else null
	if vm == null: return ""
	for found: Node in vm.find_children("*", "MeshInstance3D", true, false):
		var piece := found as MeshInstance3D
		if piece.is_queued_for_deletion() or piece.mesh == null or not piece.visible: continue
		if str(piece.mesh.resource_name).begins_with("Glove_"): return str(piece.mesh.resource_name).trim_prefix("Glove_")
	return ""
