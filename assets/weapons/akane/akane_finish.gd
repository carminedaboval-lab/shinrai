extends "res://scripts/weapon_real_finish.gd"

## AKANE finish: the shared real-counterpart materials (scripts/weapon_real_finish.gd),
## then the Akane's own shader, which reads its baked use maps
## (baked/<Part>_use.png: carbon, burnish, scratches) next to the wear masks.
## Built by tools/weapon_real/akane_wear.py; every mark is placed by a real cause.
const AKANE_SHADER := preload("res://assets/weapons/akane/akane_weapon_real_finish.gdshader")


func _ready() -> void:
	super._ready()
	var geometry := get_node_or_null("Geometry")
	if geometry == null or scene_file_path.is_empty():
		return
	swap(geometry, scene_file_path.get_base_dir().path_join("baked"))


static func swap(root: Node, baked_dir: String) -> int:
	var done := {}
	var count := 0
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var use_path := baked_dir.path_join(String(mesh.name) + "_use.png")
		var use_tex: Texture2D = load(use_path) as Texture2D if ResourceLoader.exists(use_path) else null
		for surface in mesh.get_surface_override_material_count():
			var m := mesh.get_surface_override_material(surface) as ShaderMaterial
			if m == null or m.shader != SHADER:
				continue
			if not done.has(m):
				var keep := {}
				for u: Dictionary in SHADER.get_shader_uniform_list():
					keep[u.name] = m.get_shader_parameter(u.name)
				m.shader = AKANE_SHADER
				for name: String in keep:
					if keep[name] != null:
						m.set_shader_parameter(name, keep[name])
				if use_tex != null:
					m.set_shader_parameter("use_use", true)
					m.set_shader_parameter("use_maps", use_tex)
				done[m] = true
			count += 1
	return count
