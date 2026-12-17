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

// ---- Wear (the greening layer, 2026-12-15). Off, the ground is drawn exactly as above. On, what
// the picture calls one grey is told apart by its tone: old asphalt with cuts patched into it,
// slabs on a pavement or a square, and on the plots earth, crushed stone and old concrete by
// turns; with dirt gathered against whatever stands on it.
#include "res://scripts/map1/map1_green_noise.gdshaderinc"
uniform bool lived_in = false;
uniform sampler2D built : filter_linear_mipmap, repeat_disable;
uniform sampler2D earth_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_normal : filter_linear_mipmap_anisotropic, repeat_enable;
// ---- Open ground (map1_open_ground.gd, 2026-12-16). The plots the plan paints in its own
// colours are drawn as what they are: car-park grey as dark asphalt, the empty-lot brown as
// rubbly earth with weeds, the plan's gravel as gravel, sand as sand, and plaza paving as square
// flags. Off, everything is as above.
uniform bool open_ground = false;

// 1 where the picture is `rgb` (0-255, as painted), fading out over a few steps of 255.
float painted_as(vec3 seen, vec3 rgb) {
	return 1.0 - smoothstep(2.2, 4.6, distance(seen, rgb));
}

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
		if (lived_in) {
			float pixel = max(length(dFdx(at)), length(dFdy(at)));
			float light = dot(base, LUMA);
			float hard = 1.0 - planted;
			float road = hard * smoothstep(0.125, 0.095, light);
			float pale = hard * smoothstep(0.235, 0.265, light);
			float plot = smoothstep(0.55, 0.95, clamp(hard - road - pale, 0.0, 1.0));
			vec2 wide = textureLod(built, UV, 2.3).rg;
			vec2 close = textureLod(built, UV, 0.8).rg;
			float cloud = green_noise(at * 0.37) * 0.5 + green_noise(at * 1.1 + 4.0) * 0.3 + green_noise(at * 3.9 + 9.0) * 0.2;
			vec2 earth_uv = at / 2.3;
			vec3 earth = texture(earth_colour, earth_uv).rgb;
			earth = mix(earth, vec3(dot(earth, LUMA)) * vec3(1.06, 1.0, 0.90), 0.60);      // city earth: grey, with stone dust in it
			vec2 earth_bump = texture(earth_normal, earth_uv).xy * 2.0 - 1.0;
			// The finish of a plot.
			float finish = green_finish(at);
			float is_earth = smoothstep(0.445, 0.425, finish + (cloud - 0.5) * 0.10 + (open_ground ? (fine - 1.0) * 0.05 + (green_noise(at * 2.3) - 0.5) * 0.05 : 0.0)) * plot;
			float is_stone = smoothstep(0.565, 0.580, finish + (cloud - 0.5) * 0.07) * plot;
			float is_slab = plot - is_earth - is_stone;
			// What the plan painted, in its own 0-255 (the picture is read as linear light).
			vec3 painted = pow(max(base, vec3(0.0)), vec3(1.0 / 2.2)) * 255.0;
			float asphalt = 0.0;
			float lot = 0.0;
			float flags = 0.0;
			float sand = 0.0;
			float gravel = 0.0;
			if (open_ground) {
				asphalt = max(max(painted_as(painted, vec3(112.0, 112.0, 114.0)), painted_as(painted, vec3(104.0, 104.0, 106.0))), painted_as(painted, vec3(100.0, 100.0, 102.0)));
				lot = max(painted_as(painted, vec3(132.0, 128.0, 108.0)), painted_as(painted, vec3(140.0, 134.0, 112.0)));
				gravel = painted_as(painted, vec3(152.0, 146.0, 130.0));
				flags = painted_as(painted, vec3(164.0, 160.0, 150.0));
				sand = painted_as(painted, vec3(176.0, 164.0, 132.0));
				// (Gravel is the plots' crushed stone, all of it; a lot is earth with stone in it.)
				float own = clamp(asphalt + lot + gravel + sand, 0.0, 1.0);
				is_earth *= 1.0 - own;
				is_slab *= 1.0 - own;
				is_stone = max(is_stone * (1.0 - own), gravel + lot * smoothstep(0.50, 0.66, finish + (cloud - 0.5) * 0.3));
				is_earth = max(is_earth, lot * (1.0 - smoothstep(0.50, 0.66, finish + (cloud - 0.5) * 0.3)));
				pale *= 1.0 - clamp(sand + gravel, 0.0, 1.0);
			}
			if (is_earth > 0.01) {
				// Trodden earth, greener where nobody walks.
				vec3 trodden = earth * 1.35;
				vec3 mossy = mix(trodden, vec3(0.085, 0.092, 0.040) * (0.6 + 0.8 * fine), 0.75);
				ALBEDO = mix(ALBEDO, mix(trodden, mossy, smoothstep(0.45, 0.68, cloud)), is_earth);
				bump = mix(bump, earth_bump * 1.2, is_earth);
			}
			if (is_stone > 0.01) {
				// Crushed stone, 3 to 4 cm, with the earth it lies on showing between. Too far off to
				// see a stone, it is their mean.
				float seen = 1.0 - smoothstep(0.006, 0.022, pixel);
				vec3 stone = vec3(0.158, 0.154, 0.143) * mix(0.80, 1.15, cloud);
				if (seen > 0.01) {
					vec2 lie = at + (texture(earth_normal, at / 0.31).xy - 0.5) * 0.02;
					vec4 s = green_cells(lie / mix(0.021, 0.034, step(0.5, green_noise(at * 5.0 + 60.0))));
					float gap = smoothstep(0.06, 0.40, s.y) * smoothstep(0.70, 0.34, s.x);
					vec3 one = mix(vec3(0.112, 0.110, 0.104), vec3(0.198, 0.192, 0.178), s.z * s.z) * mix(0.86, 1.14, fine - 0.5);
					one = mix(one, vec3(0.175, 0.150, 0.120), step(0.88, s.w) * 0.6);
					stone = mix(stone, mix(vec3(0.078, 0.073, 0.064), one * mix(0.8, 1.15, cloud), gap), seen);
					bump = mix(bump, (s.zw - 0.5) * 1.3 * gap * seen, is_stone);
				}
				ALBEDO = mix(ALBEDO, stone, is_stone);
			}
			if (asphalt > 0.01) {
				// A car park's asphalt: black where it was relaid, gone grey where it is old, the
				// aggregate showing through where the tyres turn, and oil where engines stood.
				float age = green_noise(at / 13.0 + 21.0);
				vec3 tar = mix(vec3(0.040, 0.041, 0.043), vec3(0.082, 0.081, 0.079), smoothstep(0.15, 0.85, age * 0.7 + cloud * 0.45));
				tar *= clamp(1.0 + 0.9 * (fine - 1.0), 0.70, 1.25);
				vec4 drip = green_cells(at / 2.6 + 3.3);
				float oil = smoothstep(0.55, 0.15, drip.x) * step(0.45, drip.z) * smoothstep(0.35, 0.7, green_noise(at * 1.3 + 17.0));
				tar *= 1.0 - 0.35 * oil;
				ALBEDO = mix(ALBEDO, tar, asphalt);
				ROUGHNESS = mix(ROUGHNESS, mix(0.86, 0.62, oil), asphalt);
				bump = mix(bump, mineral_bump.xy * 0.55, asphalt);
				road = max(road, asphalt * 0.85);
			}
			if (sand > 0.01) {
				// A playground's sand: raked by nobody for weeks, dark where the rain sat.
				float grain = green_noise(at * 23.0) * 0.5 + green_noise(at * 71.0 + 3.0) * 0.5;
				vec3 dry = vec3(0.235, 0.205, 0.150) * mix(0.88, 1.10, grain) * mix(0.82, 1.06, cloud);
				ALBEDO = mix(ALBEDO, dry, sand);
				bump = mix(bump, earth_bump * 0.6, sand);
			}
			if (lot > 0.01) {
				// An empty lot: weeds come up thickest along its edges and over the old footings,
				// and rain stands in the ruts the last lorry left.
				float rank = smoothstep(0.42, 0.70, green_noise(at / 3.3 + 81.0) * 0.55 + cloud * 0.25 + wide.r * 0.6);
				vec3 weed = vec3(0.072, 0.083, 0.036) * mix(0.75, 1.3, fine - 0.5 + green_noise(at * 2.7));
				weed = mix(weed, vec3(0.135, 0.118, 0.070), smoothstep(0.62, 0.8, green_noise(at * 0.9 + 4.0)) * 0.6);
				ALBEDO = mix(ALBEDO, weed, rank * lot * 0.9);
				float wet = smoothstep(0.73, 0.80, green_noise(at / 4.1 + 140.0)) * (1.0 - rank) * lot;
				ALBEDO *= 1.0 - 0.45 * wet;
				ROUGHNESS = mix(ROUGHNESS, 0.30, wet);
			}
			if (is_slab + road > 0.01) {
				// Cracks, where concrete or asphalt has shrunk or a root has lifted it: here and there.
				vec2 bent = at + vec2(green_noise(at * 1.7), green_noise(at * 1.7 + 40.0)) * 0.8 + vec2(green_noise(at * 9.0), green_noise(at * 9.0 + 40.0)) * 0.14;
				vec4 c = green_cells(bent / 3.1);
				float line = 1.0 - smoothstep(0.0012, 0.0030 + pixel * 0.30, c.y);
				line *= smoothstep(0.50, 0.60, green_noise(at * 0.21 + 70.0)) * smoothstep(0.38, 0.52, green_noise(at * 0.9 + 33.0));
				line *= 1.0 - smoothstep(0.004, 0.016, pixel);
				ALBEDO *= 1.0 - 0.45 * line * (is_slab + road);
				// And cuts dug through the road for a pipe and filled again, each in its own asphalt.
				vec2 bay = floor(at / vec2(17.0, 23.0));
				vec2 in_bay = (at / vec2(17.0, 23.0) - bay) * vec2(17.0, 23.0);
				vec2 dice = green_hash2(bay + 13.0);
				vec2 cut_size = dice.x < 0.5 ? vec2(0.65, 2.0 + 3.0 * dice.y) : vec2(1.6 + 2.2 * dice.y, 0.55);
				vec2 from_cut = abs(in_bay - vec2(5.0, 6.0) - dice * vec2(6.0, 9.0)) - cut_size;
				float cut = max(from_cut.x, from_cut.y);
				float has_cut = step(0.42, green_hash(bay + 2.0));
				float inside = smoothstep(pixel, -pixel, cut) * has_cut * max(road, is_slab * 0.8);
				ALBEDO *= mix(1.0, mix(0.62, 0.84, dice.y), inside);
				ALBEDO *= 1.0 - 0.4 * has_cut * (1.0 - smoothstep(0.012, 0.03 + pixel, abs(cut))) * max(road, is_slab * 0.8);
				// Old concrete is darker where water stands on it.
				ALBEDO *= mix(1.0, 0.72, smoothstep(0.50, 0.74, cloud) * is_slab);
			}
			if (pale > 0.01) {
				// 600 x 300 slabs, laid half a slab along from course to course; a few darker, from a
				// later batch or a wet bed, and the joints full of dirt and moss.
				float seen = 1.0 - smoothstep(0.02, 0.09, pixel);
				// (A square's paving, open_ground: 600 square flags laid joint to joint.)
				float square = step(0.5, flags);
				float slab_deep = mix(0.30, 0.60, square);
				float course = at.y / slab_deep;
				float row = floor(course);
				float slab = at.x / 0.60 + mod(row, 2.0) * 0.5 * (1.0 - square);
				vec2 edge = min(fract(vec2(slab, course)), 1.0 - fract(vec2(slab, course))) * vec2(0.60, slab_deep);
				float joint = 1.0 - smoothstep(0.002, 0.005 + pixel * 0.7, min(edge.x, edge.y));
				float own = green_hash(vec2(floor(slab), row) + 3.0);
				ALBEDO *= mix(1.0, mix(0.90, 1.05, own) * mix(1.0, 0.84, step(0.955, own)), pale * seen);
				// (A square's flags: a broader spread of batches, and the whole a shade down from new.)
				ALBEDO *= mix(1.0, mix(0.84, 1.02, own) * mix(0.86, 1.0, green_noise(at / 7.0 + 2.0)) * 0.86, square * pale);
				ALBEDO = mix(ALBEDO, mix(vec3(0.085, 0.078, 0.062), vec3(0.060, 0.072, 0.028), smoothstep(0.45, 0.6, cloud)), joint * mix(0.72, 0.42, square) * seen * pale);
				ALBEDO *= mix(1.0, 0.70, smoothstep(0.40, 0.76, cloud) * pale);
			}
			// Dirt blown and washed up against a building, and moss where it stays wet.
			float against = hard * smoothstep(0.02, 0.45, wide.r) * smoothstep(0.25, 0.60, cloud + 0.3 * close.r);
			ALBEDO *= mix(vec3(1.0), vec3(0.60, 0.58, 0.50), against);
			ALBEDO = mix(ALBEDO, vec3(0.062, 0.075, 0.030), hard * smoothstep(0.10, 0.5, close.r) * smoothstep(0.52, 0.70, cloud) * 0.55);
			// Grass is worn through to the earth in places.
			float worn = planted * smoothstep(0.60, 0.74, green_noise(at / 6.3 + 14.0) * 0.6 + cloud * 0.4);
			ALBEDO = mix(ALBEDO, earth * 1.35, worn * 0.85);
			ALBEDO *= mix(1.0, mix(0.74, 1.12, green_noise(at / 11.0 + 50.0)), planted);
			// Town grass is a dull olive, not a lawn.
			vec3 dull = vec3(dot(ALBEDO, LUMA)) * vec3(1.06, 1.02, 0.66);
			ALBEDO = mix(ALBEDO, dull * 0.86, planted * 0.62) * mix(1.0, 0.84, planted);
		}
		vec3 bent = normalize(normalize(ground_world_normal) + vec3(bump.x, 0.0, bump.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	}
}
