extends RefCounted

## First-person arm surfaces (2026-12-16, owner: the left arm "looks plasticky").
##
## What made them read as plastic, measured on the imported materials:
## - Rifle sleeves (urban_explorer_detailed_sleeves_overlay): a scanned atlas with the scan's light
##   baked into its colour (white glints along every fold) and a roughness map down to 0.25: vinyl.
##   Now arms_fabric.gdshader: glints pulled back to the cloth's local tone, roughness 0.80-0.96,
##   reflectance 0.28 (was 0.5), sheen at grazing angles, wrapped diffuse.
## - Rifle gloves (assets/uzi Gloves): metallic 1.0 times the texture's blue channel, which is up to
##   0.75 on the printed panels, so parts of a cloth glove shone like metal. Now no metal, a
##   reflectance of 0.35 and a little sheen.
## - Glock bare arms (akane_arms.glb "Arms and hands"): plain opaque surface, reflectance 0.5, no
##   light under the skin. Now skin-mode subsurface scattering (light spreads under the skin and
##   reddens the shadow side, strongest where it is thin: fingers, knuckles, the web of the thumb),
##   reflectance 0.35 (skin's real ~2.8 %), and the texture's own normal detail back up from 0.2 to
##   0.45 so knuckle creases and tendons catch light.
## - Glock T-shirt sleeves (jersey): a soft sheen at grazing angles.
## Every tone still comes from the existing textures and meshes; nothing is painted on.
## Materials are made once and shared by every viewmodel.

const FabricShader = preload("res://assets/characters/arms_fabric.gdshader")
static var _cache: Dictionary = {}

## Applies the arm materials to every arm surface under `root` (the viewmodel's imported rig).
static func apply(root: Node) -> void:
	if root == null:
		return
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		var kind := ""
		match str(mesh_node.name):
			"ExplorerDetailedSleeves": kind = "sleeve"
			"Object_13": kind = "glove"
			"BareArms": kind = "skin"
			"ShortSleeves": kind = "jersey"
		if kind.is_empty():
			continue
		for surface: int in mesh_node.mesh.get_surface_count():
			var source := mesh_node.get_active_material(surface)
			var made := _made(kind, source)
			if made != null:
				mesh_node.set_surface_override_material(surface, made)

static func _made(kind: String, source: Material) -> Material:
	if not source is StandardMaterial3D:
		return null
	var key := kind + ":" + str(source.get_instance_id())
	if _cache.has(key):
		return _cache[key]
	var base := source as StandardMaterial3D
	var made: Material
	match kind:
		"sleeve":
			var cloth := ShaderMaterial.new()
			cloth.shader = FabricShader
			cloth.set_shader_parameter("albedo_tex", base.albedo_texture)
			cloth.set_shader_parameter("rough_tex", base.roughness_texture)
			cloth.set_shader_parameter("normal_tex", base.normal_texture)
			made = cloth
		"glove":
			var glove := base.duplicate() as StandardMaterial3D
			glove.metallic = 0.0
			glove.metallic_specular = 0.35
			glove.rim_enabled = true
			glove.rim = 0.25
			glove.rim_tint = 0.6
			made = glove
		"skin":
			var skin := base.duplicate() as StandardMaterial3D
			skin.metallic_specular = 0.35
			skin.subsurf_scatter_enabled = true
			skin.subsurf_scatter_skin_mode = true
			skin.subsurf_scatter_strength = 0.35
			skin.normal_scale = maxf(skin.normal_scale, 0.45)
			skin.rim_enabled = true
			skin.rim = 0.12
			skin.rim_tint = 0.85
			made = skin
		"jersey":
			var jersey := base.duplicate() as StandardMaterial3D
			jersey.metallic_specular = 0.3
			jersey.rim_enabled = true
			jersey.rim = 0.4
			jersey.rim_tint = 0.6
			made = jersey
	_cache[key] = made
	return made
