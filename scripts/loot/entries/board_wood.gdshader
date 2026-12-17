shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Sawn timber for the boards nailed over a house's ground-floor openings (part C of the loot slice,
// scripts/loot/entries/board_set.gd), and the flooring of the open top-floor rooms.
//
// The colour of each board is in its vertex colours, worked out from real causes in board_set.gd:
// the pale sapwood at a board's edges and the pinker heartwood in its middle (a cedar board sawn near
// the heart of the log), darker end grain, a weathered grey on a reused board, and splashed dirt low
// down. This shader only lays the photograph of wood grain already in the repo over it, as brightness
// and relief, with the grain running along the board (UVs from board_set.gd, each board starting
// somewhere else in the photograph, so no two show the same patch).
//
// COLOR.a is how much of the grain a face takes: 1 wood, 0 a nail head (steel: no grain, smooth).

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// The photograph's mean brightness (linear), measured from the file when the material is made.
uniform float grain_mean = 0.05;
// How strongly the photograph's light and dark show: rough-sawn cedar is paler and flatter in tone
// than the dark worn hardwood photographed, so only part of its contrast is used.
uniform float grain_strength = 0.55;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

void fragment() {
	float wood = COLOR.a;
	float g = dot(texture(grain, UV).rgb, LUMA) / max(grain_mean, 0.0001);
	float tone = clamp(1.0 + grain_strength * (g - 1.0), 0.62, 1.30);
	ALBEDO = COLOR.rgb * mix(1.0, tone, wood);
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(grain_normal, UV).rgb, wood * 0.8);
	ROUGHNESS = mix(0.42, 0.86, wood);
	METALLIC = (1.0 - wood) * 0.55;
	SPECULAR = 0.5;
}
