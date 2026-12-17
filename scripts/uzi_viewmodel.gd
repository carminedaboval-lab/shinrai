extends Node3D

signal status_changed(text: String)

@export var wardrobe_arms: PackedScene

const WeaponHandling = preload("./extraction_weapon_handling.gd")
var _handling := WeaponHandling.new()
var _handling_position := Vector3.ZERO
var _handling_rotation := Quaternion.IDENTITY

# The complete authored asset is bundled with the project. Loading is local and
# synchronous from Godot's imported resource cache; gameplay never depends on a
# network request or a user:// download.
const MODEL_PATH: String = "res://assets/uzi/scene.gltf"
# v6: compensate for the authored arms sitting above the model origin.
# Increasing MODEL_SCALE also raises them; recheck this Y offset after scaling.
const MODEL_POSITION: Vector3 = Vector3(0.0, -2.16, -0.25)
const MODEL_ROTATION: Vector3 = Vector3(0.0, PI, 0.0)
const MODEL_SCALE: float = 1.48
const VIEWMODEL_LAYER: int = 1 << 19
# v10.6 visual recoil overlay. Hip fire keeps the authored UZI Fire clip and
# full visual kick. In ADS, the physical rear peep must remain readable while
# the camera itself climbs, so only a small fraction of this outer-root kick is
# retained. This prevents sustained automatic fire from sweeping the iron sight
# across the target while still giving visible weapon response.
const SHOT_RECOIL_BACK_OFFSET: float = 0.028
const SHOT_RECOIL_PITCH_RADIANS: float = 0.018
const ADS_FIRE_ANIMATION_CUTOFF: float = 0.55
# Aimed, the gun comes straight back along the sight line and twists about it:
# a real kick that never takes the sights off the target (weapon_aim_feel.gd).
const AIMED_RECOIL_BACK: float = 0.024
const AIMED_RECOIL_TWIST: float = 0.016
const AimFeel = preload("res://scripts/weapon_aim_feel.gd")
const Hands = preload("res://scripts/viewmodel_hands.gd")
var _raise := AimFeel.Raise.new()
var _shown_blend := 0.0
var _blend_rate := 4.0
var _blend_way := 0.0
var _bob := Vector3.ZERO
var _kick_back := AimFeel.Blow.new(26.0)
var _kick_up := AimFeel.Blow.new(24.0)
var _kick_twist := AimFeel.Blow.new(20.0)
var _seat := AimFeel.Blow.new(17.0)
var _seated := false
var _punch := 0.5
var _heft := 1.0
var _aim_step := 0.0
var _aim_walk := 0.0
var _kick := Transform3D.IDENTITY

var _uzi_magazine_exchange=preload("./extraction_magazine_exchange.gd").new()
var _uzi_magazine_inserted := true
var imported_root: Node3D
var animation_player: AnimationPlayer
var loaded: bool = false
var failed: bool = false
var ads_blend: float = 0.0
var shot_kick: float = 0.0
var move_speed: float = 0.0
var bob_phase: float = 0.0
var _ads_idle_held: bool = false

var equip_anim_name: String = ""
var idle_anim_name: String = ""
var walk_anim_name: String = ""
var run_anim_name: String = ""
var fire_anim_name: String = ""
var reload_anim_name: String = ""
var empty_reload_anim_name: String = ""
var aim_anim_name: String = ""

# Rear aperture reconstructed by intersecting view rays from two native
# captures at known ADS transforms. The old point was 10.3 cm ahead of the
# visible aperture and aimed above it; marker-only tests could not detect this.
const REAR_SIGHT_LOCAL: Vector3 = Vector3(0.074406, -0.000397, -0.640542)
const FRONT_SIGHT_LOCAL: Vector3 = Vector3(0.05452, 0.02204, -1.18766)
const ADS_REAR_DEPTH: float = 0.16
# Conservative barrel endpoint in the same viewmodel frame as the sight markers.
# This is used for short-range obstruction, never as an extra aiming offset.
const MUZZLE_LOCAL: Vector3 = Vector3(0.051, -0.038, -1.255)

var rear_sight_point: Node3D
var front_sight_point: Node3D

var hip_pos: Vector3 = Vector3(0.190, -0.100, 0.100)
# Fallback values are the marker-derived endpoint. _derive_ads_transform_from_sights()
# recomputes them at startup so the relationship stays explicit in the project.
var ads_pos: Vector3 = Vector3(-0.09506, 0.00956, 0.48109)
var hip_rot: Vector3 = Vector3(deg_to_rad(-1.0), deg_to_rad(-7.0), deg_to_rad(-3.8))
var ads_rot: Vector3 = Vector3(deg_to_rad(-1.5245), deg_to_rad(-1.9572), 0.0)

func _ready() -> void:
    name = "UZI_Viewmodel_CC_BY_4"
    visible = false
    _build_sight_markers()
    _derive_ads_transform_from_sights()
    call_deferred("_load_bundled_model")

func _build_sight_markers() -> void:
    rear_sight_point = Node3D.new()
    rear_sight_point.name = "RearSightPoint"
    rear_sight_point.position = REAR_SIGHT_LOCAL
    add_child(rear_sight_point)

    front_sight_point = Node3D.new()
    front_sight_point.name = "FrontSightPoint"
    front_sight_point.position = FRONT_SIGHT_LOCAL
    add_child(front_sight_point)

func _derive_ads_transform_from_sights() -> void:
    if not is_instance_valid(rear_sight_point) or not is_instance_valid(front_sight_point):
        return

    var sight_axis: Vector3 = front_sight_point.position - rear_sight_point.position
    if sight_axis.length_squared() <= 0.000001:
        return
    sight_axis = sight_axis.normalized()

    # Default Godot Euler order is Y-X-Z. First remove the vertical component
    # with pitch, then the horizontal component with yaw. The resulting basis
    # maps the real rear->front sight line exactly onto camera forward (-Z).
    var pitch: float = -atan2(sight_axis.y, -sight_axis.z)
    var pitch_basis: Basis = Basis(Vector3.RIGHT, pitch)
    var pitched_axis: Vector3 = pitch_basis * sight_axis
    var yaw: float = atan2(pitched_axis.x, -pitched_axis.z)
    ads_rot = Vector3(pitch, yaw, 0.0)

    var ads_basis: Basis = Basis.from_euler(ads_rot)
    var rear_target: Vector3 = Vector3(0.0, 0.0, -get_ads_eye_relief())
    ads_pos = rear_target - ads_basis * rear_sight_point.position

func get_ads_eye_relief() -> float:
    return ADS_REAR_DEPTH

func get_muzzle_world_position() -> Vector3:
    return to_global(MUZZLE_LOCAL)

func get_sight_world_points() -> PackedVector3Array:
    if not is_instance_valid(rear_sight_point) or not is_instance_valid(front_sight_point):
        return PackedVector3Array()
    return PackedVector3Array([rear_sight_point.global_position, front_sight_point.global_position])

func is_sight_aligned() -> bool:
    if ads_blend < 0.95 or not loaded or failed or _hands_busy():
        return false
    var ancestor := get_parent()
    while ancestor != null and not ancestor is Camera3D:
        ancestor = ancestor.get_parent()
    if not ancestor is Camera3D:
        return false
    var aim_camera := ancestor as Camera3D
    var points := get_sight_world_points()
    if points.size() != 2:
        return false
    var rear := aim_camera.to_local(points[0])
    var axis := (points[1] - points[0]).normalized()
    return rear.z < 0.0 and Vector2(rear.x,rear.y).length() < 0.001 and axis.angle_to(-aim_camera.global_basis.z) < deg_to_rad(0.15)

func _hold_settled_ads_pose() -> void:
    if animation_player == null or not loaded:
        return
    var hold_idle: bool = ads_blend >= 0.95 and not _hands_busy()
    if hold_idle and not _ads_idle_held and not idle_anim_name.is_empty():
        # The sight calibration is measured at idle 0.2 s. Authored idle drift
        # previously moved the physical reticle away from the camera shot ray.
        animation_player.play(idle_anim_name, 0.0)
        animation_player.seek(0.2, true)
        animation_player.pause()
        _ads_idle_held = true
    elif not hold_idle and _ads_idle_held:
        _ads_idle_held = false
        _play_locomotion_or_idle()

# Anything the hands must finish before the sights mean something. Not the hip
# fire clip: raising the gun cuts that short.
func _hands_busy() -> bool:
    return _is_action_animation_playing() and not String(animation_player.current_animation).to_lower().contains("fire")

# Blend to the calibrated idle frame on the way up, so that holding it at the
# top is not a jump.
func _ease_into_aim_idle() -> void:
    if animation_player == null or not loaded or _ads_idle_held or idle_anim_name.is_empty() or _hands_busy():
        return
    animation_player.play(idle_anim_name, clampf(0.34 / _blend_rate, 0.03, 0.12), 0.0)
    animation_player.seek(0.2, true)

# Let the idle frame held for aiming run again.
func _free_aim_idle() -> void:
    if animation_player != null and String(animation_player.current_animation) == idle_anim_name:
        animation_player.pause()

func _process(delta: float) -> void:
    # Keep the calibrated base transform separate so neither settling nor ADS
    # can accumulate the previous frame's visual handling offset.
    _clear_handling_transform()
    _hold_settled_ads_pose()
    if _uzi_magazine_exchange.holder!=null and animation_player!=null:
        var clip := str(animation_player.assigned_animation).to_lower()
        var is_reload := clip.contains("reload")
        var ratio := animation_player.current_animation_position/maxf(.001,animation_player.current_animation_length)
        _uzi_magazine_exchange.update(ratio,is_reload,_uzi_magazine_inserted,clip.contains("empty"))
    shot_kick = move_toward(shot_kick, 0.0, delta * 8.0)
    bob_phase += move_speed * delta * 1.65
    # A steady follow of the aim between physics ticks: a sudden change of the
    # blend (a stun, a swap) is still carried over a few frames.
    _shown_blend = move_toward(_shown_blend, ads_blend, delta * _blend_rate)
    var aimed: float = _raise.follow(_shown_blend)
    var bob_weight: float = clampf(move_speed / 8.0, 0.0, 1.0) * (1.0 - aimed)
    var bob: Vector3 = Vector3(
        sin(bob_phase * 5.2) * 0.008,
        abs(cos(bob_phase * 5.2)) * 0.006,
        0.0
    ) * bob_weight
    _bob = _bob.lerp(bob, 1.0 - exp(-24.0 * delta))
    # The gun is where the raise says, with nothing trailing behind it: it meets
    # the eye as the zoom ends. On the way it swings a little low and wide.
    var swing: float = _raise.arc() * _heft
    position = hip_pos.lerp(ads_pos, aimed) + _bob + Vector3(0.012, -0.016, 0.018) * swing
    quaternion = Quaternion.from_euler(hip_rot).slerp(Quaternion.from_euler(ads_rot), aimed) * Quaternion.from_euler(Vector3(0.026, -0.020, -0.050) * swing)
    _handling.advance(delta, ads_blend, _handling_allowed())
    _handling_position = _handling.position_offset
    _handling_rotation = Quaternion.from_euler(_handling.rotation_offset)
    position += _handling_position
    quaternion = quaternion * _handling_rotation
    _advance_kick(delta, aimed)

# What the gun does by itself, along the sight line and about it.
func _advance_kick(delta: float, aimed: float) -> void:
    if aimed >= 0.97 and not _seated:
        _seated = true
        _seat.hit(0.0045 * _heft)      # it comes home against the shoulder
    elif aimed < 0.5:
        _seated = false
    _aim_walk = lerpf(_aim_walk, clampf(move_speed / 2.8, 0.0, 1.3), 1.0 - exp(-8.0 * delta))
    _aim_step = fposmod(_aim_step + delta * 1.9 * clampf(_aim_walk, 0.6, 1.2), 2.0)
    var walking: float = _aim_walk * aimed
    # Never so far back that the rear sight meets the eye.
    var back: float = minf(_kick_back.step(delta) + _seat.step(delta), maxf(get_ads_eye_relief() - 0.045, 0.02))
    back -= cos(_aim_step * TAU) * 0.0012 * walking
    var twist: float = _kick_twist.step(delta) + sin(_aim_step * PI) * 0.0075 * walking
    var up: float = _kick_up.step(delta) * (1.0 - aimed)
    _kick = Transform3D(Basis.from_euler(Vector3(up, 0.0, twist)), Vector3(0.0, 0.0, back))
    transform = _kick * transform

func configure_handling(spec: Dictionary) -> void:
    reset_handling()
    _punch = clampf(float(spec.get("visual_recoil_impulse", 0.5)), 0.1, 2.0)
    _heft = clampf(sqrt(float(spec.get("handling_total_mass_kg", spec.get("handling_mass_kg", 3.25))) / 3.25), 0.7, 1.4)
    _handling.configure(spec)

func add_handling_look_delta(radians: Vector2) -> void:
    _handling.add_look_delta(radians)

func reset_handling() -> void:
    _clear_handling_transform()
    _handling.reset()

func _clear_handling_transform() -> void:
    transform = _kick.affine_inverse() * transform
    _kick = Transform3D.IDENTITY
    position -= _handling_position
    quaternion = quaternion * _handling_rotation.inverse()
    _handling_position = Vector3.ZERO
    _handling_rotation = Quaternion.IDENTITY

func _handling_allowed() -> bool:
    if not loaded or failed or not is_visible_in_tree():
        return false
    if has_method("is_cycle_active") and bool(call("is_cycle_active")):
        return false
    if animation_player != null:
        var current := str(animation_player.current_animation).to_lower()
        if current.contains("equip") or current.contains("reload") or current.contains("inspect"):
            return false
    return true

func _load_bundled_model() -> void:
    if loaded or failed:
        return
    status_changed.emit("Loading bundled UZI hands + weapon…")

    var model_resource: Resource = ResourceLoader.load(MODEL_PATH)
    if model_resource == null or not (model_resource is PackedScene):
        _fail("Bundled UZI scene could not be loaded")
        return

    var packed_scene: PackedScene = model_resource as PackedScene
    var generated: Node = packed_scene.instantiate()
    if generated == null or not (generated is Node3D):
        if generated != null:
            generated.queue_free()
        _fail("Bundled UZI scene generated no 3D root")
        return

    imported_root = generated as Node3D
    imported_root.name = "UZI_Ultimate_FPS_Animations"
    imported_root.position = MODEL_POSITION
    imported_root.rotation = MODEL_ROTATION
    imported_root.scale = Vector3.ONE * MODEL_SCALE
    add_child(imported_root)

    _prepare_imported_nodes(imported_root)
    # Bare hands and the T-shirt sleeve on every gun (2026-12-16, owner): see viewmodel_hands.gd.
    if wardrobe_arms == null:
        wardrobe_arms = Hands.bare_arms()
    if wardrobe_arms != null and preload("res://assets/characters/player_wardrobe/pistol_arms.gd").attach(imported_root, wardrobe_arms):
        Hands.split_hands(imported_root.find_child(Hands.ARM_MESH, true, false) as MeshInstance3D)
        if not _poses_own_fingers():
            var skeletons := imported_root.find_children("*", "Skeleton3D", true, false)
            if not skeletons.is_empty():
                var retarget := Hands.FingerRetarget.new()
                retarget.name = "BareHandsFingerRetarget"
                retarget.viewmodel = self
                skeletons[0].add_child(retarget)
                retarget.active = true
    else:
        preload("res://scripts/urban_explorer_sleeves.gd").apply_to(imported_root)
    # Cloth that reads as cloth, skin as skin (2026-12-16): see viewmodel_arm_materials.gd.
    preload("res://scripts/viewmodel_arm_materials.gd").apply(imported_root)
    _build_viewmodel_light()
    animation_player = _find_first_animation_player(imported_root)
    if animation_player != null:
        _discover_animations()
        animation_player.animation_finished.connect(_on_animation_finished)
        _configure_looping_clips()

    if get_script().resource_path.get_file()=="uzi_viewmodel.gd":
        var source := imported_root.find_child("Object_1085",true,false) as Node3D
        if source!=null:_uzi_magazine_exchange.wrap(source)
    loaded = true
    visible = true
    if animation_player != null and equip_anim_name != "":
        animation_player.play(equip_anim_name, 0.0)
    else:
        _play_locomotion_or_idle()
    status_changed.emit("UZI ready · bundled locally · RMB ADS · R reload")

## True where the viewmodel poses the bare hands' donor fingers itself (the Glock).
func _poses_own_fingers() -> bool:
    return false

## Extra bend per finger joint on top of the animated grip, for FingerRetarget:
## {"Left": {"Index": [Vector3 deg per joint, ...]}}. Y is the hinge (+ closes).
func get_finger_extra() -> Dictionary:
    return {}

## The glove hook (later wearable loot): null for bare hands, a Material for the glove's look on
## the hand surfaces, or a PackedScene with a skinned glove mesh. See viewmodel_hands.gd.
func set_gloves(glove: Resource, sides: Array = ["L", "R"]) -> bool:
    return imported_root != null and Hands.wear_gloves(imported_root, glove, sides)

func _prepare_imported_nodes(node: Node) -> void:
    var lower_name: String = String(node.name).to_lower()
    if node is Camera3D:
        (node as Camera3D).current = false
        (node as Camera3D).visible = false
    elif node is Light3D:
        (node as Light3D).visible = false
    elif node is MeshInstance3D:
        var mesh_node: MeshInstance3D = node as MeshInstance3D
        mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mesh_node.layers = VIEWMODEL_LAYER
        # The source's bind-pose bounds do not contain every animated vertex.
        # A generous cull margin prevents the complete skinned rig from being
        # discarded while its authored animation is visibly in front of camera.
        mesh_node.extra_cull_margin = 2.0
        if lower_name in ["object_1084", "object_1085"]:
            preload("res://scripts/weapon_surface_detail.gd").apply_baked_materials(mesh_node)
        # The Sketchfab source includes presentation-only sky and aim-card
        # geometry. Neither belongs in Blacksite's first-person view.
        if lower_name.contains("sky") or lower_name.contains("dome") or lower_name.begins_with("aim"):
            mesh_node.visible = false
    for child: Node in node.get_children():
        _prepare_imported_nodes(child)

func _build_viewmodel_light() -> void:
    var fill_light: OmniLight3D = OmniLight3D.new()
    fill_light.name = "ViewmodelFillLight"
    fill_light.position = Vector3(0.35, 0.28, 0.18)
    fill_light.light_color = Color(0.88, 0.93, 1.0)
    # Keep the weapon readable without washing skin and gloves to white in the
    # park's daylight environment.
    fill_light.light_energy = 0.85
    fill_light.light_specular = 0.22
    fill_light.omni_range = 4.0
    fill_light.shadow_enabled = false
    fill_light.light_cull_mask = VIEWMODEL_LAYER
    add_child(fill_light)

func _find_first_animation_player(node: Node) -> AnimationPlayer:
    if node is AnimationPlayer:
        return node as AnimationPlayer
    for child: Node in node.get_children():
        var found: AnimationPlayer = _find_first_animation_player(child)
        if found != null:
            return found
    return null

func _discover_animations() -> void:
    if animation_player == null:
        return
    var names: PackedStringArray = animation_player.get_animation_list()
    equip_anim_name = _find_animation_name(names, ["equip"], ["unequip"])
    idle_anim_name = _find_animation_name(names, ["idle"], [])
    walk_anim_name = _find_animation_name(names, ["walk"], [])
    run_anim_name = _find_animation_name(names, ["run"], [])
    fire_anim_name = _find_animation_name(names, ["fire"], ["firemode"])
    if fire_anim_name == "":
        fire_anim_name = _find_animation_name(names, ["shoot"], [])
    reload_anim_name = _find_animation_name(names, ["reload"], ["empty"])
    empty_reload_anim_name = _find_animation_name(names, ["reload", "empty"], [])
    aim_anim_name = _find_animation_name(names, ["aim"], [])
    if aim_anim_name == "":
        aim_anim_name = _find_animation_name(names, ["ads"], [])

func _find_animation_name(names: PackedStringArray, required: Array[String], excluded: Array[String]) -> String:
    for animation_name: String in names:
        var lower: String = animation_name.to_lower()
        var matches: bool = true
        for word: String in required:
            if not lower.contains(word):
                matches = false
                break
        if not matches:
            continue
        for word: String in excluded:
            if lower.contains(word):
                matches = false
                break
        if matches:
            return animation_name
    return ""

func _configure_looping_clips() -> void:
    _set_animation_loop(idle_anim_name)
    _set_animation_loop(walk_anim_name)
    _set_animation_loop(run_anim_name)

func _set_animation_loop(animation_name: String) -> void:
    if animation_player == null or animation_name == "" or not animation_player.has_animation(animation_name):
        return
    var animation: Animation = animation_player.get_animation(animation_name)
    if animation != null:
        animation.loop_mode = Animation.LOOP_LINEAR

func _play_locomotion_or_idle() -> void:
    if animation_player == null or not loaded:
        return
    if _ads_idle_held:
        return
    if _is_action_animation_playing():
        return

    var desired: String = idle_anim_name
    if ads_blend < 0.55:
        if move_speed > 6.1 and run_anim_name != "":
            desired = run_anim_name
        elif move_speed > 0.2 and walk_anim_name != "":
            desired = walk_anim_name
    if desired != "" and animation_player.current_animation != desired:
        animation_player.play(desired, 0.12)

func _is_action_animation_playing() -> bool:
    if animation_player == null or not animation_player.is_playing():
        return false
    var current: String = String(animation_player.current_animation).to_lower()
    return (
        current.contains("equip")
        or current.contains("fire")
        or current.contains("reload")
        or current.contains("inspect")
    )

func _on_animation_finished(_animation_name: StringName) -> void:
    _play_locomotion_or_idle()

func set_ads_blend(value: float) -> void:
    var previous: float = ads_blend
    ads_blend = clampf(value, 0.0, 1.0)
    var change: float = ads_blend - previous
    if absf(change) > 0.0001:
        # How fast the player is raising it; the last part of a tick does not slow it.
        var rate: float = clampf(absf(change) / maxf(get_physics_process_delta_time(), 0.001) * 1.15, 1.5, 14.0)
        _blend_rate = rate if signf(change) != _blend_way else maxf(rate, _blend_rate)
        _blend_way = signf(change)
    if animation_player == null:
        return

    # This asset has no dedicated ADS clip in its authored animation set. The
    # complete rig is centered with the transforms above. If a compatible
    # future revision adds an Aim/ADS clip, it is picked up automatically.
    if aim_anim_name != "" and previous < 0.55 and ads_blend >= 0.55 and not _is_action_animation_playing():
        animation_player.play(aim_anim_name, 0.12)
    elif previous < 0.55 and ads_blend >= 0.55:
        _ease_into_aim_idle()
    elif previous >= 0.55 and ads_blend < 0.55:
        _free_aim_idle()
        _play_locomotion_or_idle()

func set_move_speed(value: float) -> void:
    move_speed = maxf(value, 0.0)
    _play_locomotion_or_idle()

func play_fire() -> void:
    if not loaded:
        return
    shot_kick = 1.0
    var aimed: float = _raise.weight
    _kick_back.hit(lerpf(SHOT_RECOIL_BACK_OFFSET * (0.4 + 0.4 * _punch), AIMED_RECOIL_BACK * _punch, aimed))
    _kick_up.hit(SHOT_RECOIL_PITCH_RADIANS * (0.6 + 0.8 * _punch))
    _kick_twist.hit(AIMED_RECOIL_TWIST * _punch * (1.0 if randf() < 0.6 else -0.7) * lerpf(0.6, 1.0, aimed))
    # The authored Fire clip moves the UZI body substantially. That looks good
    # from hip fire, but at full ADS it physically sweeps the tiny rear sight
    # across the target on every automatic shot. Keep the authored clip for hip
    # fire / ADS transition, while full ADS uses camera climb plus the restrained
    # procedural viewmodel impulse above so the real iron sight remains usable.
    if animation_player != null and fire_anim_name != "" and ads_blend < ADS_FIRE_ANIMATION_CUTOFF:
        animation_player.play(fire_anim_name, 0.035)

func play_reload(empty: bool) -> void:
    _ads_idle_held = false
    _uzi_magazine_exchange.begin(_uzi_magazine_inserted)
    if animation_player == null:
        return
    var chosen: String = empty_reload_anim_name if empty and empty_reload_anim_name != "" else reload_anim_name
    if chosen != "":
        animation_player.play(chosen, 0.08)

func get_reload_duration(empty: bool) -> float:
    if animation_player == null:
        return 3.75 if empty else 3.10
    var chosen: String = empty_reload_anim_name if empty and empty_reload_anim_name != "" else reload_anim_name
    if chosen == "" or not animation_player.has_animation(chosen):
        return 3.75 if empty else 3.10
    var animation: Animation = animation_player.get_animation(chosen)
    if animation == null:
        return 3.75 if empty else 3.10
    return maxf(animation.length, 1.0)

func _fail(message: String) -> void:
    failed = true
    visible = false
    status_changed.emit(message)

func set_magazine_inserted(value: bool) -> void:
    _uzi_magazine_inserted=value
