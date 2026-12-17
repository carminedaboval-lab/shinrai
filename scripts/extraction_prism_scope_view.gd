extends Node

# One world-only view per equipped prism. Source camera must view the gameplay world.
# Call sync AFTER the optic/weapon pose settles, in the same frame.
var viewport: SubViewport
var camera: Camera3D
var material: ShaderMaterial

## Widest view tangent the eyepiece shows (aperture / eye relief, plus margin); 10 = whole screen.
var field_half_tangent := 10.0

const REFLEX_RETICLE := "res://assets/weapons/optics/reflex_reticle.gdshader"
const PRISM_RETICLE := "res://assets/weapons/optics/prism_reticle.gdshader"

## The rear-glass material for any sight: the reticle the optic scene names in its
## reticle_shader metadata (docs/SIGHTS.md), else the old reflex dot or etched prism.
static func reticle_material_for(optic: Node, magnified: bool) -> ShaderMaterial:
	var material_out := ShaderMaterial.new()
	var path := str(optic.get_meta("reticle_shader", "")) if optic != null else ""
	var shader: Shader = null
	if not path.is_empty() and ResourceLoader.exists(path): shader = load(path) as Shader
	if shader == null: shader = load(PRISM_RETICLE if magnified else REFLEX_RETICLE) as Shader
	material_out.shader = shader
	return material_out

## A real-counterpart sight brings its own coated glass; only the old ones get a stock pane.
static func owns_glass(optic: Node) -> bool:
	return optic != null and optic.has_meta("window_tint")

func configure(source: Camera3D, lens_material: ShaderMaterial, excluded_layers: int = 1 << 19) -> void:
	material = lens_material
	viewport = SubViewport.new()
	viewport.size = Vector2i(768, 768)
	viewport.world_3d = source.get_world_3d()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.gui_disable_input = true
	add_child(viewport)
	camera = Camera3D.new()
	camera.cull_mask = source.cull_mask & ~excluded_layers
	camera.near = source.near
	camera.far = source.far
	# The picture is drawn on the eyepiece glass in the main view, which exposes and tone-maps
	# it again. So it is rendered as plain scene light: linear, no exposure of its own, no glow,
	# in a float buffer. Otherwise it was graded twice: too dark by day, washed out at night.
	viewport.use_hdr_2d = true
	var base: Environment = source.environment if source.environment != null else source.get_world_3d().environment
	if base != null:
		var plain := base.duplicate() as Environment
		plain.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		plain.tonemap_exposure = 1.0
		plain.glow_enabled = false
		plain.adjustment_enabled = false
		camera.environment = plain
	var flat := CameraAttributesPractical.new()
	flat.auto_exposure_enabled = false
	camera.attributes = flat
	viewport.add_child(camera)
	camera.current = true
	material.set_shader_parameter('scoped_view', viewport.get_texture())

func sync(source: Camera3D, rear: Vector3, forward: Vector3, up: Vector3, active: bool, magnification: float = 3.0) -> void:
	if not is_instance_valid(viewport):
		return
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	material.set_shader_parameter('scoped_view_ready', active)
	if not active:
		return
	var axis := forward.normalized()
	var right := axis.cross(up).normalized()
	var vertical := right.cross(axis).normalized()
	var dimensions := source.get_viewport().get_visible_rect().size
	var aspect := dimensions.x / maxf(dimensions.y, 1.0)
	var half_y := tan(deg_to_rad(source.fov) * 0.5)
	if source.keep_aspect == Camera3D.KEEP_WIDTH:
		half_y /= aspect
	# Render only the field the eyepiece can show (with a margin for the eye moving), so the
	# picture keeps its sharpness at high power instead of spreading the texture over the screen.
	half_y = minf(half_y, field_half_tangent)
	# Square texture renders a square angular field; shader samples the corresponding
	# vertical field in both directions, avoiding texture aspect stretching.
	camera.fov = rad_to_deg(2.0 * atan(half_y / maxf(magnification, 1.0)))
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.global_position = source.global_position
	camera.look_at(camera.global_position + axis, vertical)
	material.set_shader_parameter('outside_half_tangent', Vector2(half_y, half_y))
	material.set_shader_parameter('sight_axis', axis)
	material.set_shader_parameter('sight_right', right)
	material.set_shader_parameter('sight_up', vertical)
	material.set_shader_parameter('sight_origin', rear)

func _exit_tree() -> void:
	if is_instance_valid(material):
		material.set_shader_parameter('scoped_view_ready', false)
