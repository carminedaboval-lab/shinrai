extends RefCounted

## One pair of first-person hands on every gun (2026-12-16).
##
## The owner, playing the M4, Glock and M40A5: "when I'm holding rifles I've got gloves, but when I
## pull my pistol out I see my hands". His call: bare hands by default on every gun; gloves come
## later as wearable loot, several kinds, that show on the hands when worn.
##
## So every viewmodel on the supplied UZI rig now wears the Glock's arms (assets/weapons/akane/
## akane_arms.glb, AKANE_ARMS_SOURCE.md): the same bare hands (MakeHuman donor palm and fingers,
## one skin texture, so the same tone, nails and knuckles) and the same washed-charcoal T-shirt
## sleeve with bare forearms. The rifles' glove and urban-explorer jacket sleeve are hidden, not
## deleted (urban_explorer_sleeves.gd stays as the fallback if the arms cannot be fitted).
##
## Those hands were fitted with the donor's own finger lengths: their finger bones sit at other
## offsets from the hand than the supplied rig's, and their rest axes run along the bone's X. The
## Glock poses them itself (akane_wardrobe_pose.gd). On every other gun FingerRetarget, the last
## skeleton modifier, carries each finger joint's animated bend over to the donor fingers, the same
## mapping the Glock uses while its support hand reloads, with each segment at its true length.
##
## The glove hook: the hands are their own surfaces of the arm mesh ("Hand.L", "Hand.R", split once
## by skin weight at the wrist). wear_gloves() puts a glove material on either or both, or hangs a
## skinned glove mesh on the rig and hides the bare hand under it; wear_gloves(root, null) is bare.

const BARE_ARMS_PATH := "res://assets/weapons/akane/akane_arms.glb"
const GRIP_POSE_DATA = preload("res://assets/weapons/akane/akane_grip_pose.gd")
const ARM_MESH := "BareArms"
const SURFACE_ARMS := "Arms"
const SURFACE_HAND := {"L": "Hand.L", "R": "Hand.R"}
static var _split_cache: Dictionary = {}

static func bare_arms() -> PackedScene:
	return load(BARE_ARMS_PATH) as PackedScene

## Every finger joint of both hands: name, rest offset and the two rest frames the retarget needs.
static func finger_joints() -> Array[Dictionary]:
	var joints: Array[Dictionary] = []
	for side: String in ["Right", "Left"]:
		for finger: Dictionary in GRIP_POSE_DATA.DATA.hands[side].fingers:
			for index: int in finger.bones.size():
				var bone: Dictionary = finger.bones[index]
				joints.append({"side": side, "finger": finger.name, "joint": index, "name": bone.name, "parent": bone.parent_name,
						"rest": _xform(bone.rest_local), "native": _xform(bone.native_rest_local)})
	return joints

static func _xform(value: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(value[0][0], value[0][1], value[0][2]), Vector3(value[1][0], value[1][1], value[1][2]),
			Vector3(value[2][0], value[2][1], value[2][2])), Vector3(value[3][0], value[3][1], value[3][2]))

## The arm mesh with each hand on its own surface (the glove slots). Same vertices, same material,
## so it looks exactly as before; split once per source mesh and shared.
static func split_hands(arms: MeshInstance3D) -> void:
	if arms == null or arms.mesh == null or arms.skin == null or arms.mesh.get_surface_count() != 1:
		return
	var source := arms.mesh as ArrayMesh
	if source == null:
		return
	var key := source.get_instance_id()
	if not _split_cache.has(key):
		_split_cache[key] = _split(source, arms.skin)
	var made: ArrayMesh = _split_cache[key]
	if made != null:
		arms.mesh = made

static func _split(source: ArrayMesh, skin: Skin) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var vertex_count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	if bones.is_empty() or indices.is_empty() or vertex_count == 0:
		return null
	var per := bones.size() / vertex_count
	# Which side's hand each skin bind belongs to: the hand bone and every finger bone.
	var bind_side: Array[String] = []
	for bind: int in skin.get_bind_count():
		var bone_name := skin.get_bind_name(bind)
		var side := ""
		if bone_name.contains("hand.") or bone_name.contains("f_") or bone_name.contains("thumb") or bone_name.contains("palm"):
			side = "L" if bone_name.contains(".L") else ("R" if bone_name.contains(".R") else "")
		bind_side.append(side)
	# Packed arrays are values: keep them in locals, not in a dictionary.
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	left.resize(vertex_count)
	right.resize(vertex_count)
	for v: int in vertex_count:
		for k: int in per:
			var w := weights[v * per + k]
			var b := bones[v * per + k]
			if w > 0.0 and b >= 0 and b < bind_side.size():
				if bind_side[b] == "L":
					left[v] += w
				elif bind_side[b] == "R":
					right[v] += w
	var arms_part := PackedInt32Array()
	var left_part := PackedInt32Array()
	var right_part := PackedInt32Array()
	for t: int in range(0, indices.size(), 3):
		var a := indices[t]
		var b := indices[t + 1]
		var c := indices[t + 2]
		if left[a] + left[b] + left[c] > 1.5:
			left_part.append_array([a, b, c])
		elif right[a] + right[b] + right[c] > 1.5:
			right_part.append_array([a, b, c])
		else:
			arms_part.append_array([a, b, c])
	var parts := {SURFACE_ARMS: arms_part, SURFACE_HAND.L: left_part, SURFACE_HAND.R: right_part}
	var flags := source.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var material := source.surface_get_material(0)
	var made := ArrayMesh.new()
	made.resource_name = source.resource_name + " (hands split)"
	for part: String in [SURFACE_ARMS, SURFACE_HAND.L, SURFACE_HAND.R]:
		if (parts[part] as PackedInt32Array).is_empty():
			continue
		var copy := arrays.duplicate()
		copy[Mesh.ARRAY_INDEX] = parts[part]
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, copy, [], {}, flags)
		var surface := made.get_surface_count() - 1
		made.surface_set_name(surface, part)
		made.surface_set_material(surface, material)
	return made

## The glove hook. `glove` null: bare hands. A Material: that material on the hand surfaces of
## `sides` ("L", "R"). A PackedScene: a skinned glove mesh whose skin binds are named after the
## rig's bones (fitted to the bare hands, like akane_arms.glb), hung on the rig with the bare hand
## surfaces under it hidden. Returns false if this viewmodel has no split arm mesh.
static func wear_gloves(root: Node, glove: Resource, sides: Array = ["L", "R"]) -> bool:
	if root == null:
		return false
	var arms := root.find_child(ARM_MESH, true, false) as MeshInstance3D
	if arms == null or arms.mesh == null:
		return false
	var old := arms.get_parent().get_node_or_null("WornGloves")
	if old != null:
		old.queue_free()
	var worn_mesh: PackedScene = glove as PackedScene
	if worn_mesh != null:
		var gloves := worn_mesh.instantiate()
		var piece := gloves as MeshInstance3D if gloves is MeshInstance3D else gloves.find_child("*", true, false) as MeshInstance3D
		if piece == null or piece.skin == null:
			gloves.free()
			return false
		if piece != gloves:
			piece.owner = null
			piece.get_parent().remove_child(piece)
			gloves.free()
		piece.name = "WornGloves"
		arms.get_parent().add_child(piece)
		piece.skeleton = NodePath("..")
		piece.layers = arms.layers
		piece.cast_shadow = arms.cast_shadow
		piece.extra_cull_margin = arms.extra_cull_margin
	for surface: int in arms.mesh.get_surface_count():
		var surface_name := (arms.mesh as ArrayMesh).surface_get_name(surface) if arms.mesh is ArrayMesh else ""
		for s: String in ["L", "R"]:
			if surface_name != SURFACE_HAND[s]:
				continue
			var on := glove != null and sides.has(s)
			var skin_material: Material = arms.get_meta("bare_hand_material_" + s, arms.get_active_material(surface))
			arms.set_meta("bare_hand_material_" + s, skin_material)
			# A glove mesh covers the hand: draw nothing under it. A material is the glove itself.
			var cover: Material = glove as Material
			if worn_mesh != null:
				var hidden := ShaderMaterial.new()
				hidden.shader = Shader.new()
				hidden.shader.code = "shader_type spatial;\nrender_mode unshaded;\nvoid fragment() { discard; }\n"
				cover = hidden
			arms.set_surface_override_material(surface, cover if on else skin_material)
	return true

## Carries the supplied rig's animated finger bends over to the donor fingers of the bare hands,
## after every other modifier. `viewmodel.get_finger_extra()` may add a bend per joint.
class FingerRetarget extends SkeletonModifier3D:
	var viewmodel: Node
	var _ids: Array[int] = []
	var _parents: Array[int] = []
	var _joints: Array[Dictionary] = []

	func _process(_delta: float) -> void:
		# Run last: the gun's own pose modifier is added after this one.
		var parent := get_parent()
		if parent != null and get_index() != parent.get_child_count() - 1:
			parent.move_child(self, -1)

	# Each donor bone's frame differs from the rig's by a fixed turn: the rig's fingers run along
	# their Y, the donor's along X, and the frames drift apart from the hand outward. `offset` is
	# that turn per joint, from the two bind chains measured from the hand (akane_grip_pose.gd:
	# native_rest_local, rest_local), so a bend the rig's animation makes about its own axes lands
	# as the same bend of the donor finger, measured in the hand's frame.
	func _prepare(rig: Skeleton3D) -> void:
		_joints = preload("res://scripts/viewmodel_hands.gd").finger_joints()
		var native_chain := Basis.IDENTITY
		var donor_chain := Basis.IDENTITY
		var parent_offset := Basis.IDENTITY
		for joint: Dictionary in _joints:
			_ids.append(rig.find_bone(joint.name))
			_parents.append(rig.find_bone(joint.parent))
			if joint.joint == 0:
				native_chain = Basis.IDENTITY
				donor_chain = Basis.IDENTITY
				parent_offset = Basis.IDENTITY
			native_chain = native_chain * (joint.native as Transform3D).basis.orthonormalized()
			donor_chain = donor_chain * (joint.rest as Transform3D).basis.orthonormalized()
			var offset := native_chain.inverse() * donor_chain
			joint["parent_offset_inverse"] = parent_offset.inverse()
			joint["offset"] = offset
			parent_offset = offset

	func _process_modification_with_delta(_delta: float) -> void:
		var rig := get_skeleton()
		if rig == null:
			return
		if _joints.is_empty():
			_prepare(rig)
		var extra: Dictionary = viewmodel.call("get_finger_extra") if is_instance_valid(viewmodel) and viewmodel.has_method("get_finger_extra") else {}
		# The animated bend of every joint relative to its finger parent, before any is changed.
		var animated: Array[Basis] = []
		for i: int in _joints.size():
			if _ids[i] < 0 or _parents[i] < 0:
				animated.append(Basis.IDENTITY)
				continue
			animated.append((rig.get_bone_global_pose(_parents[i]).basis.orthonormalized().inverse() * rig.get_bone_global_pose(_ids[i]).basis.orthonormalized()))
		var parent_global := Transform3D.IDENTITY
		for i: int in _joints.size():
			var id := _ids[i]
			if id < 0 or _parents[i] < 0:
				continue
			var joint: Dictionary = _joints[i]
			var local := Transform3D((joint.parent_offset_inverse as Basis) * animated[i] * (joint.offset as Basis), (joint.rest as Transform3D).origin)
			var bend: Array = (extra.get(joint.side, {}) as Dictionary).get(joint.finger, [])
			if joint.joint < bend.size():
				var e: Vector3 = bend[joint.joint]
				if e != Vector3.ZERO:
					# Donor bones run along local X; Y is the finger's hinge (akane_wardrobe_pose.gd).
					local.basis = local.basis * Basis.from_euler(e * (PI / 180.0))
			if joint.joint == 0:
				parent_global = rig.get_bone_global_pose(_parents[i])
			parent_global = parent_global * local
			rig.set_bone_global_pose(id, parent_global)
		# Tests read the final finger joints here (the rig restores its poses after drawing).
		if is_instance_valid(viewmodel) and viewmodel.has_meta("finger_probe"):
			var seen := {}
			for i: int in _joints.size():
				if _ids[i] >= 0:
					var g := rig.global_transform * rig.get_bone_global_pose(_ids[i])
					seen[_joints[i].name] = g.origin
					if _joints[i].joint == 2:
						seen[_joints[i].name + ":tip"] = g.origin + g.basis.x.normalized() * 0.022 * g.basis.get_scale().x
			viewmodel.set_meta("finger_probe", seen)