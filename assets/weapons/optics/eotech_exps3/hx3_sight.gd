extends "res://scripts/weapon_real_finish.gd"

# HOTARU / HX3 (EOTech EXPS3-0) scene script. Everything the shared finish script does, plus
# real glass on the front window (2026-12-16): hx3_window_glass.gdshader (multiply: coating
# cast and rim) with hx3_window_reflect.gdshader as its next pass (additive mirror image).
# The rear window is untouched: the viewmodels put the holo reticle on it.
# Undo: in hotaru_hx3.tscn point the script back at res://scripts/weapon_real_finish.gd
# (the glb's own glass, albedo linear (0.035, 0.045, 0.05) at 8 % alpha, then shows again).

const WINDOW_GLASS_SHADER := preload("res://assets/weapons/optics/eotech_exps3/hx3_window_glass.gdshader")
const WINDOW_REFLECT_SHADER := preload("res://assets/weapons/optics/eotech_exps3/hx3_window_reflect.gdshader")
# eotech_exps3.py: the plate is the window plus 0.8 mm on every side, sunk in the frame.
const PANE_W_MM := 32.5
const PANE_H_MM := 24.0
const FRAME_LAP_MM := 0.8
const WINDOW_CORNER_MM := 3.0

func _ready() -> void:
	super._ready()
	_dress_window_glass()

func _dress_window_glass() -> void:
	var geometry := get_node_or_null("Geometry")
	if geometry == null:
		return
	for mesh: MeshInstance3D in geometry.find_children("*", "MeshInstance3D", true, false):
		var mesh_name := String(mesh.name)
		if not mesh_name.contains("OpticGlass") or mesh_name.contains("Rear") or mesh.mesh == null:
			continue
		var box: AABB = mesh.mesh.get_aabb()
		# Plate axes from its own bounds: widest = across, middle = up, thinnest = through.
		var order: Array[int] = [0, 1, 2]
		order.sort_custom(func(a: int, b: int) -> bool: return box.size[a] > box.size[b])
		var u := Vector3.ZERO
		u[order[0]] = 1.0
		var v := Vector3.ZERO
		v[order[1]] = 1.0
		var units_per_mm: float = box.size[order[0]] / PANE_W_MM
		# Not the plate we expect (rebuilt geometry): keep the glb's own glass.
		if units_per_mm <= 0.0 or absf(box.size[order[1]] / units_per_mm - PANE_H_MM) > 2.0:
			push_warning("HX3: front window bounds unexpected, glass left as imported")
			continue
		var half := Vector2(PANE_W_MM * 0.5 - FRAME_LAP_MM, PANE_H_MM * 0.5 - FRAME_LAP_MM)
		var tint := ShaderMaterial.new()
		tint.shader = WINDOW_GLASS_SHADER
		var mirror := ShaderMaterial.new()
		mirror.shader = WINDOW_REFLECT_SHADER
		for m: ShaderMaterial in [tint, mirror]:
			m.set_shader_parameter("pane_center", box.get_center())
			m.set_shader_parameter("axis_u", u)
			m.set_shader_parameter("axis_v", v)
			m.set_shader_parameter("units_per_mm", units_per_mm)
		tint.set_shader_parameter("window_half_mm", half)
		tint.set_shader_parameter("window_corner_mm", WINDOW_CORNER_MM)
		tint.next_pass = mirror
		mesh.material_override = tint
