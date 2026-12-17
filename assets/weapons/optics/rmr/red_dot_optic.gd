extends "res://scripts/weapon_real_finish.gd"

# Root of a real-counterpart red-dot optic scene (TAKA R3 = RMR Type 2,
# AKARI A2 = Aimpoint T-2). On top of the shared finishes (anodising, baked
# wear masks in ./baked) it gives the optic its own glass and reticle:
# - meshes named Lens* get coated glass (coat colour per optic; LensOcular*
#   gets the plain eye-side multicoat);
# - CoverWindow* gets clear polycarbonate (the T-2's see-through flip cover);
# - the *OpticGlass*Rear* mesh carries the red dot. The viewmodels put their
#   own reticle material there right after adding the optic; one frame later
#   this script swaps that same material's shader for red_dot_reticle and sets
#   the published dot size, so the viewmodel's per-frame sight_axis updates
#   keep working. With no viewmodel (previews, captures) it makes its own.
const DOT_SHADER = preload("res://assets/weapons/optics/rmr/red_dot_reticle.gdshader")
const STOCK_RETICLE = preload("res://assets/weapons/optics/reflex_reticle.gdshader")
const GLASS_SHADER = preload("res://assets/weapons/optics/rmr/coated_glass.gdshader")

@export var dot_moa := 3.25
@export var dot_color := Color(1.0, 0.035, 0.012)
@export var dot_bloom := 0.16
@export var coat_color := Color(0.35, 0.85, 0.9)
@export var body_tint := Color(0.9, 0.97, 0.97)
@export var coat_strength := 0.6
# Thin-film hue shift of a dichroic lens (RMR: amber-gold to violet-blue). 0 = plain tint.
@export var iridescence := 0.0
# Eye-side lens of a tube sight (T-2): plain multicoat, a faint violet sheen.
@export var ocular_coat := Color(0.55, 0.5, 0.85)

func _ready() -> void:
	super._ready()
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var n := String(mesh.name)
		if n.begins_with("LensOcular"):
			mesh.material_override = _glass(ocular_coat, Color(0.97, 0.97, 0.98), 0.04, 0.45, 0.3)
		elif n.begins_with("Lens"):
			mesh.material_override = _glass(coat_color, body_tint, 0.06, 0.55, coat_strength)
			(mesh.material_override as ShaderMaterial).set_shader_parameter("iridescence", iridescence)
		elif n.begins_with("CoverWindow"):
			mesh.material_override = _glass(Color(0.8, 0.82, 0.85), Color(0.95, 0.95, 0.95), 0.08, 0.5, 0.15)
	_fit_reticle.call_deferred()

func _glass(coat: Color, tint: Color, alpha: float, rim: float, strength: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLASS_SHADER
	m.set_shader_parameter("coat_color", coat)
	m.set_shader_parameter("body_tint", tint)
	m.set_shader_parameter("base_alpha", alpha)
	m.set_shader_parameter("rim_alpha", rim)
	m.set_shader_parameter("coat_strength", strength)
	return m

func _fit_reticle() -> void:
	if not is_inside_tree():
		return
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var n := String(mesh.name)
		if not (n.contains("OpticGlass") and n.contains("Rear")):
			continue
		var m := mesh.material_override as ShaderMaterial
		if m == null:
			if mesh.material_override != null:
				continue  # a tool chose plain glass for this view; leave it
			m = ShaderMaterial.new()
			m.shader = DOT_SHADER
			m.set_shader_parameter("sight_axis", global_basis.z.normalized())
			mesh.material_override = m
		elif m.shader != STOCK_RETICLE and m.shader != DOT_SHADER:
			continue  # a magnified reticle or something else: not ours to change
		var axis: Variant = m.get_shader_parameter("sight_axis")
		m.shader = DOT_SHADER
		if axis != null:
			m.set_shader_parameter("sight_axis", axis)
		m.set_shader_parameter("dot_diameter_moa", dot_moa)
		m.set_shader_parameter("dot_color", Vector3(dot_color.r, dot_color.g, dot_color.b))
		m.set_shader_parameter("bloom", dot_bloom)
