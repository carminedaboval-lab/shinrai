shader_type spatial;
// The Map 1 blockout's ground: a flat grid lifted to the generated heights, with the
// generated ground picture (1 pixel = 1 metre) laid over it.
//
// Look pass, 2026-11-28: the picture gives one flat colour per metre, and four-fifths of the
// city is this one surface, so every plot, verge and park was a sheet of paint. The picture
// still decides WHAT the ground is and what colour; photographs the project already owns now
// give it a surface, laid in world metres:
//   green ground   leaf-littered grass (midori park's leafy_grass), its own colour variation
//                  kept, so a verge has dead leaves and bare patches in it;
//   other ground   a worn mineral face (near_city's plastered_wall_03) for gravel, hard
//                  standing and old asphalt: brightness only, the colour stays the map's.
// Each is used at a walking scale and again far larger and offset, so the eye does not find the
// repeat across an open plot. `ground_detail = false` is the flat picture again.

uniform sampler2D height_map : filter_nearest, repeat_disable;
uniform sampler2D ground_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 grid = vec2(2.0, 2.0);
uniform float cell = 2.5;

uniform bool ground_detail = false;
uniform sampler2D mineral_tone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mineral_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mineral_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float mineral_metres = 3.1;
uniform float grass_metres = 2.7;

// Means measured from the files (mineral: encoded brightness; grass: linear colour).
const float MINERAL_MEAN = 0.4959;
const vec3 GRASS_MEAN = vec3(0.309, 0.228, 0.100);
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

varying vec3 ground_world;
varying vec3 ground_world_normal;

float height_at(ivec2 point) {
	return texelFetch(height_map, clamp(point, ivec2(0), ivec2(grid) - ivec2(1)), 0).r;
}

// Distance cost, 2026-11-28: the ground was one 1.6-million-triangle sheet, so the whole map was
// drawn every frame and again into each of the sun's four shadow maps, wherever the camera
// looked. It is now laid as tiles (map1_blockout.gd, ground_tiles), each of which the engine
// can leave out when it is out of view or out of a shadow map's reach. A tile says which
// stretch of the grid it is: its first point and how many squares it spans. Left at zero, the
// mesh is the whole sheet, exactly as before.
instance uniform vec2 tile_from = vec2(0.0, 0.0);
instance uniform vec2 tile_quads = vec2(0.0, 0.0);

void vertex() {
	ivec2 point = ivec2(round(UV * (grid - vec2(1.0))));
	if (tile_quads.x > 0.5) {
		point = ivec2(round(tile_from + UV * tile_quads));
		// The ground picture is read by the whole map's coordinates, not the tile's own.
		UV = vec2(point) / (grid - vec2(1.0));
	}
	VERTEX.y = height_at(point);
	NORMAL = normalize(vec3(
		height_at(point - ivec2(1, 0)) - height_at(point + ivec2(1, 0)),
		2.0 * cell,
		height_at(point - ivec2(0, 1)) - height_at(point + ivec2(0, 1))));
	ground_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ground_world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 base = texture(ground_map, UV).rgb;
	ALBEDO = base;
	ROUGHNESS = 0.95;
	if (ground_detail) {
		vec2 at = ground_world.xz;
		// The map paints planted ground with less blue than red or green; hard ground is grey.
		float planted = smoothstep(0.76, 0.68, base.b / max(max(base.r, base.g), 0.001));

		vec2 mineral_uv = at / mineral_metres;
		float fine = dot(texture(mineral_tone, mineral_uv).rgb, LUMA) / MINERAL_MEAN;
		float broad = dot(texture(mineral_tone, at / (mineral_metres * 7.3) + vec2(0.37, 0.61)).rgb, LUMA) / MINERAL_MEAN;
		vec3 mineral = base * clamp(1.0 + 0.75 * (fine - 1.0), 0.74, 1.16) * clamp(1.0 + 0.55 * (broad - 1.0), 0.80, 1.12);
		vec3 mineral_bump = texture(mineral_normal, mineral_uv).rgb * 2.0 - 1.0;
		float mineral_roughness = mix(0.84, 0.98, texture(mineral_rough, mineral_uv).g);

		vec2 grass_uv = at / grass_metres;
		vec3 blade = texture(grass_colour, grass_uv).rgb / GRASS_MEAN;
		vec3 patch = texture(grass_colour, at / (grass_metres * 9.1) + vec2(0.19, 0.83)).rgb / GRASS_MEAN;
		vec3 grass = base * clamp(mix(vec3(1.0), blade, 0.85), 0.45, 1.9) * clamp(mix(vec3(1.0), patch, 0.45), 0.7, 1.35);
		vec3 grass_bump = texture(grass_normal, grass_uv).rgb * 2.0 - 1.0;

		ALBEDO = mix(mineral, grass, planted);
		ROUGHNESS = mix(mineral_roughness, 1.0, planted);
		vec2 bump = mix(mineral_bump.xy * 1.1, grass_bump.xy * 1.4, planted);
		vec3 bent = normalize(normalize(ground_world_normal) + vec3(bump.x, 0.0, bump.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	}
}
