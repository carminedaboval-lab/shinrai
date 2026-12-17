extends RefCounted

## The hold of a gun when NOT aiming (2026-12-16, owner: "bring the gun a bit closer, I can't see
## much of the detail" and "it holds it straight ahead, it looks unnatural").
##
## Works on the hip pose only (hip_pos / hip_rot of uzi_viewmodel.gd). The aimed pose (ads_pos /
## ads_rot), the sights and the shot line are not read for position and not written.
##
## Anchored on the firing grip: the grip is moved toward the eye along its own sight ray, so it
## stays on the same spot of the screen while the whole gun reads `closer_scale` times larger
## (size on screen goes as 1 / distance). `screen_shift` then nudges it, as a fraction of its
## distance (+x right, -y down). The turn is measured from the gun's own sight line (ads_rot), in
## camera axes: x < 0 muzzle down, y > 0 muzzle in toward screen centre, z > 0 top cants in.
## Returns [hip_pos, hip_rot]; returns the inputs untouched if the grip is not where expected.
static func reframe(hip_pos: Vector3, hip_rot: Vector3, ads_rot: Vector3, grip_local: Vector3,
		closer_scale: float, screen_shift: Vector2, turn_deg: Vector3) -> Array:
	var grip_seen: Vector3 = hip_pos + Basis.from_euler(hip_rot) * grip_local
	var depth: float = -grip_seen.z
	if depth < 0.25 or depth > 2.0 or closer_scale < 1.0 or closer_scale > 1.5:
		return [hip_pos, hip_rot]
	var new_depth: float = depth / closer_scale
	var grip_target := Vector3(
		(grip_seen.x / depth + screen_shift.x) * new_depth,
		(grip_seen.y / depth + screen_shift.y) * new_depth,
		-new_depth)
	var turn := Basis.from_euler(Vector3(deg_to_rad(turn_deg.x), deg_to_rad(turn_deg.y), deg_to_rad(turn_deg.z)))
	var hold_basis: Basis = (turn * Basis.from_euler(ads_rot)).orthonormalized()
	return [grip_target - hold_basis * grip_local, hold_basis.get_euler()]

## Vertical field of view of the gameplay camera when not aiming (player.gd: camera.fov = 73,
## Camera3D keeps the height, so 73 deg is VERTICAL; at 16:9 that is ~105.5 deg across).
const HIP_FOV_V_DEG := 58.7   # = player.gd HIP_FOV (was 73; now BF6 default, 90 across at 16:9)

## Battlefield 6 style hold (2026-12-16, owner: "I like Battlefield 6, how they have their guns").
## Measured on BF6 first-person idle screenshots (notes: scratchpad guns/bfhold/bf6_hold.md): the
## bore runs parallel to the view, so the whole gun converges on the crosshair, with almost no
## cant, and the gun sits low-right of centre with its sight in a fixed spot of the screen.
##
## Same depth rule as reframe(): the firing grip ends up `closer_scale` times nearer than in the
## original hold, so the gun reads the same size as with reframe() at that scale. Then the gun is
## turned so its sight line is parallel to the camera's forward (plus `turn_deg`, same axes as
## reframe) and slid sideways at that depth until its rear sight lands on `rear_screen` (fraction
## of the screen, 0,0 top-left, 1,1 bottom-right). `aspect` = screen width / height.
## Aimed pose untouched. Returns the inputs untouched if anything is out of the expected range.
static func frame_like_reference(hip_pos: Vector3, hip_rot: Vector3, ads_rot: Vector3, grip_local: Vector3,
		rear_local: Vector3, closer_scale: float, rear_screen: Vector2, turn_deg: Vector3, aspect: float) -> Array:
	var grip_seen: Vector3 = hip_pos + Basis.from_euler(hip_rot) * grip_local
	var depth: float = -grip_seen.z
	if depth < 0.25 or depth > 2.0 or closer_scale < 1.0 or closer_scale > 1.5:
		return [hip_pos, hip_rot]
	if rear_screen.x < 0.5 or rear_screen.x > 0.95 or rear_screen.y < 0.5 or rear_screen.y > 0.95:
		return [hip_pos, hip_rot]
	var turn := Basis.from_euler(Vector3(deg_to_rad(turn_deg.x), deg_to_rad(turn_deg.y), deg_to_rad(turn_deg.z)))
	var hold_basis: Basis = (turn * Basis.from_euler(ads_rot)).orthonormalized()
	# Depth of the rear sight that puts the grip at depth / closer_scale.
	var rear_depth: float = depth / closer_scale + (hold_basis * (grip_local - rear_local)).z
	if rear_depth < 0.15 or rear_depth > 2.0:
		return [hip_pos, hip_rot]
	# The player's field-of-view setting (HIP_FOV_V_DEG is its default), for this screen shape.
	var tan_v: float = tan(deg_to_rad(preload("res://scripts/shinrai_settings.gd").hip_fov_v(clampf(aspect, 1.25, 2.4))) * 0.5)
	var tan_h: float = tan_v * clampf(aspect, 1.25, 2.4)
	var rear_target := Vector3(
		(rear_screen.x - 0.5) * 2.0 * tan_h * rear_depth,
		(0.5 - rear_screen.y) * 2.0 * tan_v * rear_depth,
		-rear_depth)
	return [rear_target - hold_basis * rear_local, hold_basis.get_euler()]

## Width / height of the node's viewport, 16:9 if it cannot be read.
static func screen_aspect(node: Node) -> float:
	if node == null or not node.is_inside_tree():
		return 16.0 / 9.0
	var size: Vector2 = node.get_viewport().get_visible_rect().size
	return size.x / size.y if size.y > 1.0 else 16.0 / 9.0
