extends RefCounted

# Provisional game balance. These are fictional designs, not firearm specifications.
const WEAPONS := {
  "uzi": {
    "handling_mass_kg": 3.25,
    "recoil_pattern": [-0.15, 0.12, 0.38, 0.52, 0.24, -0.18, -0.46, -0.34, 0.08, 0.31, 0.18, -0.20],
    "category": "smg",
    "recoil_horizontal": 0.17,
    "recoil_growth": 0.035,
    "first_shot_multiplier": 1.12,
    "recoil_recovery": 20.0,
    "visual_recoil_impulse": 0.5,
    "burst_reset": 0.27,
    "sprint_to_fire": 0.2,
    "spread_growth": 0.00012,
    "range": 180.0,
    "title": "UZI",
    "mode": "auto",
    "rpm": 631.578947,
    "damage_min": 32.0,
    "damage_max": 43.0,
    "magazine": 30,
    "reserve": 90,
    "reload_partial": 3.1,
    "reload_empty": 3.75,
    "recoil_hip": 0.62,
    "recoil_ads": 0.4,
    "ads_fov": 50.0,
    "ads_speed": 4.7,
    "spread_hip": 0.008,
    "spread_ads": 0.00025,
    "optic_mount": "",
    "scene": "res://assets/uzi/scene.gltf"
  },
  "shigure": {
    "handling_mass_kg": 2.65,
    "recoil_pattern": [0.08, 0.16, 0.28, 0.12, -0.15, -0.32, -0.22, 0.06, 0.24, 0.37, 0.18, -0.08, -0.27, -0.16, 0.05, 0.20],
    "category": "smg",
    "recoil_horizontal": 0.13,
    "recoil_growth": 0.045,
    "first_shot_multiplier": 1.08,
    "recoil_recovery": 22.0,
    "visual_recoil_impulse": 0.44,
    "burst_reset": 0.26,
    "sprint_to_fire": 0.22,
    "spread_growth": 0.0001,
    "range": 180.0,
    "title": "SHIGURE / S-9",
    "mode": "auto",
    "rpm": 780.0,
    "damage_min": 28.0,
    "damage_max": 28.0,
    "magazine": 30,
    "reserve": 120,
    "reload_partial": 2.2,
    "reload_empty": 2.9,
    "recoil_hip": 0.52,
    "recoil_ads": 0.33,
    "ads_fov": 65.5,
    # Peep sight: eye ~9.5 cm behind the aperture, so the ring frames the front post.
    "iron_eye_relief_m": 0.095,
    "ads_speed": 5.2,
    "spread_hip": 0.007,
    "spread_ads": 0.0007,
    "optic_mount": "optic_mount_v1",
    "scene": "res://assets/weapons/shigure/shigure_viewmodel.tscn"
  },
  "kite": {
    "handling_mass_kg": 4.10,
    "recoil_pattern": [0.18, 0.32, -0.24, -0.35, 0.15, 0.28, -0.18, -0.26],
    "category": "dmr",
    "recoil_horizontal": 0.28,
    "recoil_growth": 0.025,
    "first_shot_multiplier": 1.0,
    "recoil_recovery": 16.0,
    "visual_recoil_impulse": 0.85,
    "burst_reset": 0.36,
    "sprint_to_fire": 0.3,
    "spread_growth": 0.00016,
    "range": 350.0,
    "title": "KITE / K-12",
    "mode": "semi",
    "rpm": 360.0,
    "damage_min": 46.0,
    "damage_max": 46.0,
    "magazine": 20,
    "reserve": 80,
    "reload_partial": 2.6,
    "reload_empty": 3.3,
    "recoil_hip": 1.55,
    "recoil_ads": 1.05,
    "ads_fov": 63.0,
    # Peep sight: eye ~9.5 cm behind the aperture, so the ring frames the front post.
    "iron_eye_relief_m": 0.095,
    "ads_speed": 3.5,
    "spread_hip": 0.01,
    "spread_ads": 0.00035,
    "optic_mount": "optic_mount_v1",
    "scene": "res://assets/weapons/kite/kite_viewmodel.tscn"
  },
  "raiden_r56": {
    "handling_mass_kg": 3.65,
    "recoil_pattern": [0.10, 0.18, 0.30, 0.42, 0.48, 0.24, -0.12, -0.30, -0.42, -0.18, 0.16, 0.34, 0.46, 0.22, -0.14, -0.28],
    "id": "raiden_r56",
    "title": "RAIDEN / R-56",
    "category": "assault_rifle",
    "mode": "auto",
    "rpm": 720,
    "magazine": 30,
    "reserve": 120,
    "ammo_type": "5.56x45 mm",
    "closed_bolt": true,
    "reload_partial": 2.5,
    "reload_empty": 3.2,
    "damage_min": 34,
    "damage_max": 34,
    "recoil_hip": 0.88,
    "recoil_ads": 0.57,
    "ads_fov": 63.0,
    # Peep sight: eye ~9.5 cm behind the aperture, so the ring frames the front post.
    "iron_eye_relief_m": 0.095,
    "ads_speed": 3.8,
    "spread_hip": 0.009,
    "spread_ads": 0.00055,
    "optic_mount": "optic_mount_v1",
    # Sights (docs/SIGHTS.md). The old AME reflex and TOBI prism still mount (saved
    # loadouts) but are no longer offered: the new ones replace them.
    "compatible_optics": ["eotech_exps3", "aimpoint_t2", "acog_ta31", "lpvo_1_6", "reflex_01", "prism_01"],
    # Cheek weld: the eye sits 195.5 mm behind the OpticSocket (the iron eye, 95 mm behind
    # the rear aperture). A 1x sight is seen from there; a magnified one is mounted so its
    # eyepiece comes as close to it as the rail allows, and seen at its published eye relief.
    "optic_eye_behind_socket_m": 0.1955,
    # Along the flat-top from the OpticSocket, forward +, metres (the socket is mid-receiver).
    # Each puts the mount's recoil lug in a rail slot (slot centres 3 mm + n x 10 mm ahead of
    # the socket); tests/probe_sights.gd checks it.
    "optic_rail_offset_m": {"eotech_exps3": -0.006, "aimpoint_t2": -0.0465, "acog_ta31": -0.0345, "lpvo_1_6": -0.0166},
    "scene": "res://assets/weapons/raiden_r56/raiden_r56_viewmodel.tscn",
    "assembly_scene": "res://assets/weapons/raiden_r56/raiden_r56_weapon.tscn",
    "world_scene": "res://assets/weapons/raiden_r56/raiden_r56_world.tscn",
    "role": "Controllable general-purpose service rifle with long sight radius",
    "provisional_fictional_balance": true,
    "presentation_profile": "kite",
    "geometry_status": "original finished candidate geometry; staged, not production accepted",
    "range_m": 250.0,
    "action_travel_m": 0.032,
    "action_duration_s": 0.1,
    "case_length_m": 0.045,
    "recoil_horizontal": 0.19,
    "recoil_growth": 0.04,
    "first_shot_multiplier": 1.12,
    "recoil_recovery": 18.0,
    "visual_recoil_impulse": 0.62,
    "burst_reset": 0.29,
    "sprint_to_fire": 0.27,
    "spread_growth": 0.00013,
    "range": 250.0,
    "readiness": "installed_four_rifle_integration"
  },
  "tobikage": {
    "handling_mass_kg": 4.40,
    "recoil_pattern": [-0.14, -0.26, 0.20, 0.30, -0.18, 0.14, 0.24, -0.22],
    "title": "TOBIKAGE / T-65",
    "category": "dmr",
    "mode": "semi",
    "rpm": 270.0,
    "damage_min": 52.0,
    "damage_max": 52.0,
    "magazine": 10,
    "reserve": 40,
    "reload_partial": 2.85,
    "reload_empty": 3.65,
    "recoil_hip": 1.35,
    "recoil_ads": 0.88,
    "ads_fov": 61.0,
    "ads_speed": 3.1,
    "spread_hip": 0.01,
    "spread_ads": 0.00022,
    "optic_mount": "optic_mount_v1",
    "scene": "res://assets/weapons/tobikage/tobikage_viewmodel.tscn",
    "world_scene": "res://assets/weapons/tobikage/tobikage_world.tscn",
    "assembly_scene": "res://assets/weapons/tobikage/tobikage_weapon.tscn",
    "ammo_type": "6.5Ã—48 mm fictional",
    "closed_bolt": true,
    # SVD-pattern tangent rear sight sits on the trunnion, well ahead of the eye.
    "iron_eye_relief_m": 0.34,
    "presentation_profile": "kite",
    "action_travel_m": 0.032,
    "action_duration_s": 0.1,
    "case_length_m": 0.048,
    "range_m": 400.0,
    "recoil_horizontal": 0.22,
    "recoil_growth": 0.018,
    "first_shot_multiplier": 1.0,
    "recoil_recovery": 15.0,
    "visual_recoil_impulse": 0.75,
    "burst_reset": 0.38,
    "sprint_to_fire": 0.34,
    "spread_growth": 0.00012,
    "range": 400.0,
    "provisional_fictional_balance": true,
    "readiness": "installed_four_rifle_integration"
  },
  "hayate": {
    "handling_mass_kg": 5.20,
    "recoil_pattern": [0.15, -0.20, 0.18, -0.16],
    "title": "HAYATE / H-7",
    "category": "sniper_rifle",
    "mode": "bolt",
    "ammo_type": "7.62Ã—51 mm NATO",
    "rpm": 44.44444444444444,
    "bolt_cycle": 1.35,
    "bolt_lift_degrees": 55.0,
    "action_travel_m": 0.075,
    "damage_min": 95,
    "damage_max": 95,
    "magazine": 5,
    "reserve": 25,
    "reload_partial": 3.2,
    "reload_empty": 4.1,
    "recoil_hip": 2.1,
    "recoil_ads": 1.45,
    "ads_fov": 61.0,
    # Peep sight: eye ~9.5 cm behind the aperture, so the ring frames the front post.
    "iron_eye_relief_m": 0.095,
    "ads_speed": 2.6,
    "spread_hip": 0.018,
    "spread_ads": 0.00015,
    "range": 500.0,
    "optic_mount": "optic_mount_v1",
    # The TSURUGI T-12 (the M40A5's own scope) replaces the old KASUMI; the rings sit on the
    # 30 MOA base as far forward as it goes (docs/SIGHTS.md).
    "compatible_optics": ["sb_pm2_3_12", "scope_01", "reflex_01", "prism_01"],
    "optic_eye_behind_socket_m": 0.191,
    "optic_rail_offset_m": {"sb_pm2_3_12": 0.007},
    "scene": "res://assets/weapons/hayate/hayate_viewmodel.tscn",
    "closed_bolt": true,
    "presentation_profile": "kite",
    "recoil_horizontal": 0.34,
    "recoil_growth": 0.0,
    "first_shot_multiplier": 1.0,
    "recoil_recovery": 12.0,
    "visual_recoil_impulse": 1.05,
    "burst_reset": 1.35,
    "sprint_to_fire": 0.42,
    "spread_growth": 0.0,
    "range_m": 500.0,
    "provisional_fictional_balance": true,
    "readiness": "installed_four_rifle_integration"
  },
  "yuzuru": {
    "handling_mass_kg": 6.40,
    "recoil_pattern": [-0.16, 0.24, -0.20, 0.18],
    "title": "YUZURU / YZ-10",
    "category": "sniper_rifle",
    "mode": "bolt",
    "ammo_type": "7.62Ã—51 mm NATO",
    "rpm": 36.36363636363637,
    "bolt_cycle": 1.65,
    "bolt_lift_degrees": 55.0,
    "action_travel_m": 0.075,
    "damage_min": 100,
    "damage_max": 100,
    "magazine": 10,
    "reserve": 50,
    "reload_partial": 3.6,
    "reload_empty": 4.8,
    "recoil_hip": 2.5,
    "recoil_ads": 1.7,
    "ads_fov": 61.0,
    # Peep sight: eye ~9.5 cm behind the aperture, so the ring frames the front post.
    "iron_eye_relief_m": 0.095,
    "ads_speed": 2.2,
    "spread_hip": 0.021,
    "spread_ads": 0.00012,
    "range": 600.0,
    "optic_mount": "optic_mount_v1",
    "scene": "res://assets/weapons/yuzuru/yuzuru_viewmodel.tscn",
    "closed_bolt": true,
    "presentation_profile": "kite",
    "recoil_horizontal": 0.4,
    "recoil_growth": 0.0,
    "first_shot_multiplier": 1.0,
    "recoil_recovery": 10.5,
    "visual_recoil_impulse": 1.2,
    "burst_reset": 1.65,
    "sprint_to_fire": 0.5,
    "spread_growth": 0.0,
    "range_m": 600.0,
    "provisional_fictional_balance": true,
    "readiness": "installed_four_rifle_integration"
  },
  "akane": {
    "title": "AKANE / A-9",
    "category": "pistol",
    "mode": "semi",
    "rpm": 420.0,
    "damage_min": 29.0,
    "damage_max": 29.0,
    "magazine": 17,
    "reserve": 51,
    "reload_partial": 1.95,
    "reload_empty": 2.5,
    "recoil_hip": 0.54,
    "recoil_ads": 0.33,
    "ads_fov": 68.0,
    "ads_speed": 6.7,
    "spread_hip": 0.009,
    "spread_ads": 0.00065,
    "optic_mount": "optic_mount_v1",
    "scene": "res://assets/weapons/akane/akane_viewmodel.tscn",
    "ammo_type": "9Ã—19 mm",
    "closed_bolt": true,
    "recoil_horizontal": 0.075,
    "recoil_growth": 0.018,
    "first_shot_multiplier": 1.0,
    "recoil_recovery": 13.0,
    "visual_recoil_impulse": 0.44,
    "burst_reset": 0.28,
    "sprint_to_fire": 0.2,
    "spread_growth": 9e-05,
    "range": 120.0,
    "handling_mass_kg": 0.79,
    "assembly_scene": "res://assets/weapons/akane/akane_weapon.tscn",
    "world_scene": "res://assets/weapons/akane/akane_world.tscn",
    "compatible_optics": [
      "rmr",
      "reflex_01"
    ],
    # The TAKA R3 sits on the MOS plate in front of the rear sight; the eye is where the
    # irons are seen from (230 mm behind the rear sight, arms out).
    "optic_eye_behind_socket_m": 0.2534,
    "optic_rail_offset_m": {"rmr": 0.0089},
    "readiness": "akane_native_rig_and_gameplay_reviewed_20261028"
  }
}
const OPTICS := {
  "reflex_01": {
    "handling_mass_kg": 0.14,
    "title": "AME / R1 REFLEX",
    "mount": "optic_mount_v1",
    "ads_fov": 48.0,
    "ads_speed_multiplier": 1.06,
    "scene": "res://assets/weapons/optics/ame_reflex.tscn"
  },
  "prism_01": {
    "handling_mass_kg": 0.34,
    "title": "TOBI / P2 PRISM",
    "mount": "optic_mount_v1",
    "ads_fov": 48.0,
    "ads_speed_multiplier": 0.88,
    "scene": "res://assets/weapons/optics/tobi_prism.tscn",
    "magnification": 3.0
  },
  "scope_01": {
    "handling_mass_kg": 0.72,
    "title": "KASUMI / 6Ã— SCOPE",
    "mount": "optic_mount_v1",
    "weapons": [
      "hayate",
      "yuzuru"
    ],
    "ads_fov": 48.0,
    "ads_speed_multiplier": 0.78,
    "magnification": 6.0,
    "scene": "res://assets/weapons/kasumi_scope/kasumi_scope.tscn",
    "eye_relief_m": 0.115,
    "aperture_radius_m": 0.0177
  },
  # Real-counterpart sights (docs/SIGHTS.md). In-game names only; the real model is in
  # real_counterpart. Each scene carries its own reticle_shader and sizes as metadata.
  # "replaces": older sights no longer offered on a gun that takes this one.
  # Variable power: "zoom_steps" are the marked powers on the ring, "magnification" the
  # power it is picked up at; "focal_plane" first = reticle grows with zoom.
  "rmr": {
    "handling_mass_kg": 0.05,
    "title": "TAKA / R3 MINI DOT",
    "real_counterpart": "Trijicon RMR Type 2 RM06, 3.25 MOA",
    "mount": "optic_mount_v1",
    "weapons": ["akane"],
    "replaces": ["reflex_01"],
    "ads_fov": 48.0,
    "ads_speed_multiplier": 1.04,
    "magnification": 1.0,
    "scene": "res://assets/weapons/optics/rmr/rmr_optic.tscn"
  },
  "aimpoint_t2": {
    "handling_mass_kg": 0.17,
    "title": "AKARI / A2 MICRO DOT",
    "real_counterpart": "Aimpoint Micro T-2, 2 MOA, LRP mount on 39 mm lower-1/3 spacer",
    "mount": "optic_mount_v1",
    "weapons": ["raiden_r56"],
    "replaces": ["reflex_01"],
    "ads_fov": 48.0,
    "ads_speed_multiplier": 1.05,
    "magnification": 1.0,
    "scene": "res://assets/weapons/optics/aimpoint_t2/aimpoint_t2_optic.tscn"
  },
  "eotech_exps3": {
    "handling_mass_kg": 0.32,
    "title": "HOTARU / HX3 HOLO",
    "real_counterpart": "EOTech EXPS3-0, 68 MOA ring and 1 MOA dot",
    "mount": "optic_mount_v1",
    "weapons": ["raiden_r56"],
    "replaces": ["reflex_01"],
    "ads_fov": 48.0,
    "ads_speed_multiplier": 1.0,
    "magnification": 1.0,
    "scene": "res://assets/weapons/optics/eotech_exps3/hotaru_hx3.tscn"
  },
  "acog_ta31": {
    "handling_mass_kg": 0.42,
    "title": "TAKA / T4 PRISM",
    "real_counterpart": "Trijicon ACOG TA31F 4x32 on TA51 mount",
    "mount": "optic_mount_v1",
    "weapons": ["raiden_r56"],
    "replaces": ["prism_01"],
    "ads_fov": 48.0,
    "ads_speed_multiplier": 0.88,
    "magnification": 4.0,
    "eye_relief_m": 0.038,
    "aperture_radius_m": 0.0095,
    "scene": "res://assets/weapons/optics/acog_ta31/taka_t4.tscn"
  },
  "lpvo_1_6": {
    "handling_mass_kg": 0.71,
    "title": "KAGEROU / K6 LPVO",
    "real_counterpart": "1-6x24 LPVO (Nightforce NX8 body, Vortex Razor Gen II 1-6 power and SFP), cantilever mount",
    "mount": "optic_mount_v1",
    "weapons": ["raiden_r56"],
    "replaces": ["prism_01"],
    "ads_fov": 48.0,
    "ads_speed_multiplier": 0.84,
    "magnification": 1.0,
    "zoom_steps": [1.0, 2.0, 3.0, 4.0, 5.0, 6.0],
    "focal_plane": "second",
    "eye_relief_m": 0.095,
    "aperture_radius_m": 0.0156,
    "scene": "res://assets/weapons/optics/lpvo_1_6/kagerou_k6.tscn"
  },
  "sb_pm2_3_12": {
    "handling_mass_kg": 1.0,
    "title": "TSURUGI / T-12 SCOPE",
    "real_counterpart": "Schmidt & Bender PM II 3-12x50 (M40A5), first focal plane, in 34 mm rings",
    "mount": "optic_mount_v1",
    "weapons": ["hayate"],
    "replaces": ["scope_01"],
    "ads_fov": 48.0,
    "ads_speed_multiplier": 0.76,
    "magnification": 3.0,
    "zoom_steps": [3.0, 4.0, 5.0, 6.0, 8.0, 10.0, 12.0],
    "focal_plane": "first",
    "eye_relief_m": 0.090,
    "aperture_radius_m": 0.0168,
    "scene": "res://assets/weapons/optics/sb_pm2_3_12/tsurugi_t12.tscn"
  }
}
const READY_WEAPONS := ["uzi", "shigure", "kite", "raiden_r56", "tobikage", "hayate", "yuzuru", "akane"]

static func weapon(id: String) -> Dictionary:
	var spec: Dictionary = WEAPONS.get(id, {}).duplicate(true)
	if not spec.is_empty():
		spec.ammo_type = str(spec.get("ammo_type", "7.62Ã—51 mm NATO" if id == "kite" else "9Ã—19 mm"))
		spec.closed_bolt = bool(spec.get("closed_bolt", id != "uzi"))
	return spec

static func optic(id: String) -> Dictionary:
	return OPTICS.get(id, {}).duplicate(true)

static func compatible(weapon_id: String, optic_id: String) -> bool:
	if not WEAPONS.has(weapon_id) or not OPTICS.has(optic_id): return false
	var attachment: Dictionary = OPTICS[optic_id]
	# Some assemblies support a subset of the common mounting standard.
	if WEAPONS[weapon_id].has("compatible_optics") and optic_id not in WEAPONS[weapon_id].compatible_optics: return false
	return not str(WEAPONS[weapon_id].optic_mount).is_empty() and WEAPONS[weapon_id].optic_mount == attachment.mount and (not attachment.has("weapons") or weapon_id in attachment.weapons)

## The sights a gun is offered (sight swap, new loadouts): every compatible one, in the gun's
## own order, minus older ones a compatible newer sight "replaces". Those still mount.
static func offered_optics(weapon_id: String) -> Array[String]:
	var ids: Array[String] = []
	var order: Array = WEAPONS.get(weapon_id, {}).get("compatible_optics", OPTICS.keys())
	for id: String in order:
		if compatible(weapon_id, id) and not ids.has(id): ids.append(id)
	var offered: Array[String] = []
	for id: String in ids:
		var replaced := false
		for other: String in ids:
			if id in OPTICS[other].get("replaces", []): replaced = true
		if not replaced: offered.append(id)
	return offered

## The marked powers of a sight's zoom ring; one entry for a fixed-power sight.
static func zoom_steps(optic_id: String) -> Array[float]:
	var steps: Array[float] = []
	for step: Variant in OPTICS.get(optic_id, {}).get("zoom_steps", []): steps.append(float(step))
	if steps.is_empty(): steps.append(float(OPTICS.get(optic_id, {}).get("magnification", 1.0)))
	return steps

## Forward offset of a sight along the gun's rail from its OpticSocket, metres.
static func rail_offset(weapon_id: String, optic_id: String) -> float:
	return float(WEAPONS.get(weapon_id, {}).get("optic_rail_offset_m", {}).get(optic_id, 0.0))

## Where the eye is behind the sight's rear glass. `rear_z` is the rear sight marker's
## forward position on the socket (offset included). Magnified sights: the published eye
## relief. 1x sights: from the gun's cheek-weld eye, so changing sight never moves the head.
static func sight_eye_relief(weapon_id: String, optic_id: String, rear_z: float) -> float:
	var attachment: Dictionary = OPTICS.get(optic_id, {})
	if attachment.has("eye_relief_m"): return float(attachment.eye_relief_m)
	var spec: Dictionary = WEAPONS.get(weapon_id, {})
	if spec.has("optic_eye_behind_socket_m"): return clampf(rear_z + float(spec.optic_eye_behind_socket_m), 0.08, 0.40)
	return 0.17

static func available(id: String) -> bool:
	# A new gun is enabled only by its reviewed assembled scene, never a proxy.
	return READY_WEAPONS.has(id) and WEAPONS.has(id) and ResourceLoader.exists(WEAPONS[id].scene)

static func effective(id: String, optic_id: String) -> Dictionary:
	var spec := weapon(id)
	if spec.is_empty(): return spec
	# Original gameplay mass estimates. Existing optic ergonomics remain, while
	# total weapon mass adds a modest raising-speed and visual inertia tradeoff.
	# These are neither inventory weight changes nor measured GZW statistics.
	spec.handling_total_mass_kg = float(spec.handling_mass_kg)
	if compatible(id, optic_id):
		var attachment := optic(optic_id)
		spec.ads_fov = attachment.ads_fov
		spec.ads_speed *= attachment.ads_speed_multiplier
		spec.handling_total_mass_kg += float(attachment.handling_mass_kg)
	spec.handling_ads_multiplier = clampf(pow(3.25 / float(spec.handling_total_mass_kg), 0.18), 0.86, 1.06)
	spec.ads_speed *= spec.handling_ads_multiplier
	return spec
