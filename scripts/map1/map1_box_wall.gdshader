shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// The surface of a stand-in building (look pass, surfaces, 2026-11-28).
//
// A building nobody has built yet is one box in a MultiMesh, and it was one flat colour: the
// tallest thing in most street views was a sheet of paint, so the houses beside it, which now
// have real render and boards, stood next to a diagram. This draws the same box in the same
// colour with a surface on it, from the photographs the house shell already uses
// (assets/shinrai/near_city/textures). Only brightness, relief and roughness come from the
// photographs; the colour stays the map's.
//
// No windows, courses or panel lines are drawn on an undressed box: it has none to draw, and
// inventing them would be faking detail. (A dressed building cast in concrete does get its precast
// panel joints, 2026-12-16, because they follow its own floors and window bays.)
//
// A box face is flat, so the photograph is laid along the face in the BOX's own axes, in
// metres (the unit box times the scale found in its transform): no stretch on a turned
// building and one sample per map. Each box starts its photograph somewhere else, so two
// neighbours never show the same patch.
//
// A building that map1_facades.gd has dressed has its own finish as well (2026-12-15): the colour
// rides in its instance colour and what the wall is made of in its custom data, so one street is
// tile, render, siding and cast concrete, as a real one is. The balconies, roof edges and plant of
// map1_facade_fittings.gd are drawn with this shader too, in the building's own finish.
//   custom.x  what it is: 1 render, 2 small tile, 3 long glazed tile, 4 cast concrete,
//             5 siding boards, 6 milky sheet, 7 painted metal; 10 more where the ground storey
//             is faced in a darker tile. 0 is a box nobody has dressed: the map's own colour.
//   custom.y  how far the ground stands above the bottom of the box
//   custom.z  the distance from one window to the next, 10 more where the windows are wide ones;
//             on a part, 1 says it is the roof's edge, which has a metal coping on top
//   custom.w  floor to floor, or 0 for a part that is not a whole building
// The weathering has causes: the rain splashes dirt up the foot of a wall, runs off the ends of
// the sills, and soaks in under the roof edge. It is soft patches, never streaks.

// 1 with round 2 of the fittings (precast joints, shallower long tile, frosted glass that lets the
// light through), 0 for the wall as it was before, for a same-camera picture.
uniform float round2 = 1.0;
// The map's colour for this kind of building.
uniform vec3 tint : source_color = vec3(0.6, 0.6, 0.6);
// What the walls are: 1 render, 3 boards, 4 cast concrete. The top is always a flat roof.
uniform int wall_kind = 1;
uniform sampler2D render_grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D render_grain_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weather_tone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weather_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weather_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D board_tone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D board_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile_tone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D long_tone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D long_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D siding_tone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D siding_normal : filter_linear_mipmap_anisotropic, repeat_enable;
// How many metres one repeat of each photograph covers (the house shell's own figures).
uniform float render_grain_metres = 1.5;
uniform float weather_metres = 6.5;
uniform float concrete_metres = 2.6;
uniform float board_metres = 1.9;
// Mean encoded brightness of each photograph, measured from the files (as map1_garden_wall).
const float RENDER_GRAIN_MEAN = 0.8299;
const float WEATHER_MEAN = 0.4959;
const float BOARD_MEAN = 0.4199;
const float TILE_MEAN = 0.337;
const float LONG_MEAN = 0.781;
const float SIDING_MEAN = 0.458;
// A tile is laid on its side: thirteen of them lie along one repeat of the small tile's
// photograph and ten along the long one's, so these make a tile 125 and 150 mm long.
const float TILE_METRES = 1.62;
const float LONG_METRES = 1.5;
const float SIDING_METRES = 2.4;
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

varying vec3 box_metres;
varying vec3 box_normal;
varying vec2 box_shift;
// The box's own three directions in the world, unit length. (A box is stretched differently
// along each, so the engine's normal matrix would tilt a bent normal towards the long side.)
varying vec3 box_x;
varying vec3 box_y;
varying vec3 box_z;
varying flat vec3 box_size;
varying flat vec4 dressed;
varying flat vec3 finish_colour;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	box_metres = VERTEX * size;
	box_size = size;
	dressed = INSTANCE_CUSTOM;
	finish_colour = COLOR.rgb;
	box_x = MODEL_MATRIX[0].xyz / max(size.x, 0.0001);
	box_y = MODEL_MATRIX[1].xyz / max(size.y, 0.0001);
	box_z = MODEL_MATRIX[2].xyz / max(size.z, 0.0001);
	box_normal = NORMAL;
	vec2 at = MODEL_MATRIX[3].xz;
	box_shift = fract(vec2(dot(at, vec2(0.173, 0.291)), dot(at, vec2(0.419, 0.137)))) * 41.0;
}

// The surface of a dressed building or of a part of one. Gives back the relief.
vec3 finish(vec3 n, bool top, vec2 plane, vec2 plane_dx, vec2 plane_dy, vec3 across, inout vec3 colour, out float rough) {
	int made_of = int(mod(dressed.x + 0.5, 10.0));
	bool building = dressed.w > 0.0;
	float up = box_metres.y + box_size.y * 0.5;
	float over_ground = up - dressed.y;
	vec3 bump = vec3(0.0, 0.0, 1.0);
	vec2 broad_uv = plane / weather_metres;
	float broad = dot(textureGrad(weather_tone, broad_uv, plane_dx / weather_metres, plane_dy / weather_metres).rgb, LUMA) / WEATHER_MEAN;
	if (top && building) {
		// A flat roof is sealed with a grey or grey-green coat whatever the walls are.
		float pick = fract(box_shift.x * 7.31);
		colour = mix(vec3(0.150, 0.155, 0.150), vec3(0.105, 0.135, 0.115), step(0.62, pick)) * mix(0.85, 1.2, fract(box_shift.y * 3.7));
		made_of = 4;
	} else if (building && dressed.x > 9.5 && up < dressed.w + dressed.y * 0.5) {
		colour *= 0.42;
		made_of = 2;
	}
	rough = 0.9;
	float tone = 1.0;
	float soft = 0.4;
	if (made_of == 2 || made_of == 3) {
		bool small = made_of == 2;
		float metres = small ? TILE_METRES : LONG_METRES;
		vec2 uv = plane.yx / metres;
		vec2 dx = plane_dx.yx / metres;
		vec2 dy = plane_dy.yx / metres;
		float grain = small ? dot(textureGrad(tile_tone, uv, dx, dy).rgb, LUMA) / TILE_MEAN : dot(textureGrad(long_tone, uv, dx, dy).rgb, LUMA) / LONG_MEAN;
		// (The joints are a few millimetres wide: past a few metres they are no longer lines, and
		// left at full strength the courses of a dark wall read as ribs.)
		float joints = 1.0 - smoothstep(0.003, 0.014, max(length(plane_dx), length(plane_dy)));
		// (The long tile's photograph has deep grooves between its courses; at full strength a wall of
		// it read as ridged close up. A glazed tile wall is flat with fine joints: kept shallow.)
		bool shallow = round2 > 0.5;
		tone = clamp(1.0 + (small ? mix(0.45, 1.3, joints) : (shallow ? mix(0.3, 0.62, joints) : mix(0.4, 1.0, joints))) * (grain - 1.0), 0.5, 1.25);
		vec3 lump = (small ? textureGrad(tile_normal, uv, dx, dy).rgb : textureGrad(long_normal, uv, dx, dy).rgb) * 2.0 - 1.0;
		bump = vec3(lump.yx * (small ? mix(0.10, 0.65, joints) : (shallow ? mix(0.06, 0.14, joints) : mix(0.10, 0.40, joints))), lump.z);
		rough = mix(small ? 0.44 : 0.30, 0.8, clamp((1.0 - grain) * 2.5, 0.0, 1.0));
		soft = 0.28;
	} else if (made_of == 4) {
		float metres = top ? weather_metres * 0.55 : concrete_metres;
		float grain = dot(textureGrad(weather_tone, plane / metres, plane_dx / metres, plane_dy / metres).rgb, LUMA) / WEATHER_MEAN;
		tone = clamp(1.0 + 0.6 * (grain - 1.0), 0.76, 1.14);
		bump = textureGrad(weather_normal, plane / metres, plane_dx / metres, plane_dy / metres).rgb * 2.0 - 1.0;
		rough = 0.88;
		soft = 0.5;
		if (building && !top && round2 > 0.5) {
			// A cast wall of a building is precast panels: one a floor high and a bay wide, so a joint
			// runs at each floor just under the slab and one midway between two columns of windows.
			// Each panel was cast on its own day and is a shade off the next. The joints are sealant a
			// centimetre wide: only near by are they lines at all.
			float bay = mod(dressed.z, 10.0);
			float wide_face = abs(dot(box_size, across));
			float pane = dressed.z > 9.5 ? (wide_face < 5.0 ? 1.65 : 2.4) : (wide_face < 5.0 ? 0.8 : 1.65);
			float count = max(floor((wide_face - 1.1 - pane) / bay) + 1.0, 1.0);
			float column = dot(box_metres, across) / bay + (count - 1.0) * 0.5;
			float lift = up + 0.06;
			float floor_no = floor(lift / dressed.w);
			float panel = floor(column + 0.5);
			float shade = fract(sin(dot(vec2(panel, floor_no) + box_shift, vec2(12.9898, 78.233))) * 43758.5453);
			tone *= 0.965 + 0.07 * shade;
			float foot = max(length(plane_dx), length(plane_dy));
			float seen = 1.0 - smoothstep(0.008, 0.03, foot);
			float to_v = abs(fract(column) - 0.5) * bay;
			float to_h = min(mod(lift, dressed.w), dressed.w - mod(lift, dressed.w));
			float joint = max(1.0 - smoothstep(0.006, 0.006 + foot * 1.5, to_v), 1.0 - smoothstep(0.006, 0.006 + foot * 1.5, to_h)) * seen;
			tone *= 1.0 - 0.34 * joint;
			bump.xy *= 1.0 - joint;
		}
	} else if (made_of == 5) {
		float grain = dot(textureGrad(siding_tone, plane / SIDING_METRES, plane_dx / SIDING_METRES, plane_dy / SIDING_METRES).rgb, LUMA) / SIDING_MEAN;
		tone = clamp(1.0 + 0.9 * (grain - 1.0), 0.6, 1.12);
		bump = textureGrad(siding_normal, plane / SIDING_METRES, plane_dx / SIDING_METRES, plane_dy / SIDING_METRES).rgb * 2.0 - 1.0;
		bump.xy *= 0.45;
		rough = 0.74;
		soft = 0.25;
	} else if (made_of == 6) {
		// Frosted glass: smooth, and lighter where the sky is behind it than low down, where the
		// balcony floor and what stands on it show through as a shadow. It lets the light through
		// (BACKLIGHT, below).
		float up01 = clamp(up / max(box_size.y, 0.01), 0.0, 1.0);
		colour *= mix(1.0, mix(0.80, 1.16, smoothstep(0.05, 0.6, up01)), round2);
		rough = round2 > 0.5 ? 0.22 : 0.16;
		soft = round2 > 0.5 ? 0.06 : 0.12;
	} else if (made_of == 7) {
		rough = 0.5;
		soft = 0.22;
	} else {
		float grain = dot(textureGrad(render_grain, plane / render_grain_metres, plane_dx / render_grain_metres, plane_dy / render_grain_metres).rgb, LUMA) / RENDER_GRAIN_MEAN;
		tone = clamp(1.0 + 2.0 * (grain - 1.0), 0.86, 1.07);
		bump = textureGrad(render_grain_normal, plane / render_grain_metres, plane_dx / render_grain_metres, plane_dy / render_grain_metres).rgb * 2.0 - 1.0;
		bump.xy *= 2.2;
		rough = 0.92;
		soft = 0.62;
	}
	colour *= tone * clamp(1.0 + soft * (broad - 1.0), 0.78, 1.10);
	if (!building) {
		// Rain dries last on the underside of a slab, and that is where it goes grey.
		if (n.y < -0.5) { colour *= 0.82 + 0.16 * clamp(broad, 0.4, 1.4); }
		if (dressed.z > 0.5 && (top || box_size.y - up < 0.05)) {
			colour = vec3(0.30, 0.31, 0.31) * clamp(0.6 + 0.4 * broad, 0.7, 1.1);
			rough = 0.5;
			return vec3(0.0, 0.0, 1.0);
		}
		return bump;
	}
	if (top) { return bump; }
	// The same photograph far larger says where the dirt took hold and where it did not.
	float patches = dot(textureGrad(weather_tone, broad_uv * 0.46 + vec2(0.31, 0.77), plane_dx / weather_metres * 0.46, plane_dy / weather_metres * 0.46).rgb, LUMA) / WEATHER_MEAN;
	float take = clamp(1.6 - patches, 0.25, 1.2);
	if ((made_of == 1 || made_of == 5) && over_ground < 0.28) {
		// Render and boards stop short of the ground, on the concrete of the footing.
		colour = min(vec3(0.235, 0.235, 0.228), colour * 0.2 + vec3(0.14)) * clamp(0.5 + 0.5 * broad, 0.7, 1.15);
		bump = vec3(0.0, 0.0, 1.0);
	}
	colour *= clamp(1.0 + 0.22 * (patches - 1.0), 0.86, 1.06);
	float dirt = smoothstep(0.95, 0.0, over_ground - 0.3 * take) * 0.44 * take;
	dirt += smoothstep(1.3, 0.0, box_size.y - up - 0.4 * take) * 0.30 * take;
	// Under the windows, whose places follow the same rule map1_facades.gd sets them out by.
	float wide = abs(dot(box_size, across));
	float pane = dressed.z > 9.5 ? (wide < 5.0 ? 1.65 : 2.4) : (wide < 5.0 ? 0.8 : 1.65);
	float bay = mod(dressed.z, 10.0);
	float room = wide - 1.1;
	if (room >= pane) {
		float count = floor((room - pane) / bay) + 1.0;
		float column = dot(box_metres, across) / bay + (count - 1.0) * 0.5;
		float nearest = clamp(floor(column + 0.5), 0.0, count - 1.0);
		float aside = abs(column - nearest) * bay;
		float below = (dressed.z > 9.5 && wide >= 5.0 ? 0.85 : (pane < 1.0 ? 1.0 : 0.9)) - mod(up, dressed.w);
		float ends = smoothstep(pane * 0.5 + 0.16, pane * 0.5 - 0.22, aside);
		dirt += step(0.0, below) * exp(-below * 2.6) * ends * 0.36 * take;
	}
	dirt = clamp(dirt, 0.0, 0.55);
	colour = mix(colour, colour * vec3(0.40, 0.37, 0.33) + vec3(0.012, 0.011, 0.009), dirt);
	rough = mix(rough, 0.93, dirt);
	return bump;
}

void fragment() {
	vec3 n = normalize(box_normal);
	bool top = abs(n.y) > 0.5;
	// Two directions that lie in the face, right-handed with its normal.
	vec3 across = vec3(1.0, 0.0, 0.0);
	vec3 rise = vec3(0.0, 1.0, 0.0);
	if (top) {
		rise = vec3(0.0, 0.0, -sign(n.y));
	} else if (abs(n.x) > 0.5) {
		across = vec3(0.0, 0.0, -sign(n.x));
	} else {
		across = vec3(sign(n.z), 0.0, 0.0);
	}
	vec2 plane = vec2(dot(box_metres, across), dot(box_metres, rise)) + box_shift;
	vec2 plane_dx = dFdx(plane);
	vec2 plane_dy = dFdy(plane);

	ALBEDO = tint;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	vec3 bump = vec3(0.0, 0.0, 1.0);
	if (dressed.x > 0.5) {
		vec3 colour = finish_colour;
		float rough;
		bump = finish(n, top, plane, plane_dx, plane_dy, across, colour, rough);
		ALBEDO = colour;
		ROUGHNESS = rough;
		if (dressed.w <= 0.0 && int(mod(dressed.x + 0.5, 10.0)) == 6) { BACKLIGHT = colour * 0.55 * round2; }
	} else if (top || wall_kind == 4) {
		// A flat roof and cast concrete: the same weathered mineral face at two scales.
		float metres = top ? weather_metres * 0.55 : concrete_metres;
		vec2 uv = plane / metres;
		vec2 dx = plane_dx / metres;
		vec2 dy = plane_dy / metres;
		float tone = dot(textureGrad(weather_tone, uv, dx, dy).rgb, LUMA) / WEATHER_MEAN;
		// A second, far larger reading of the same photograph, so a long wall is not one tone.
		float broad = dot(textureGrad(weather_tone, uv / 6.3 + vec2(0.37, 0.61), dx / 6.3, dy / 6.3).rgb, LUMA) / WEATHER_MEAN;
		ALBEDO = tint * clamp(1.0 + (top ? 0.55 : 0.85) * (tone - 1.0), 0.72, 1.16) * clamp(1.0 + 0.5 * (broad - 1.0), 0.82, 1.10);
		bump = textureGrad(weather_normal, uv, dx, dy).rgb * 2.0 - 1.0;
		bump.xy *= top ? 0.8 : 1.2;
		float rough = textureGrad(weather_rough, uv, dx, dy).g;
		ROUGHNESS = top ? mix(0.70, 0.86, rough) : mix(0.78, 0.97, rough);
	} else if (wall_kind == 3) {
		// Boards: real cedar, its grain running up the wall, weathered across it.
		vec2 uv = plane / board_metres;
		vec2 dx = plane_dx / board_metres;
		vec2 dy = plane_dy / board_metres;
		float tone = dot(textureGrad(board_tone, uv, dx, dy).rgb, LUMA) / BOARD_MEAN;
		float broad = dot(textureGrad(weather_tone, plane / weather_metres, plane_dx / weather_metres, plane_dy / weather_metres).rgb, LUMA) / WEATHER_MEAN;
		ALBEDO = tint * clamp(1.0 + 0.75 * (tone - 1.0), 0.62, 1.22) * clamp(1.0 + 0.45 * (broad - 1.0), 0.82, 1.08);
		bump = textureGrad(board_normal, uv, dx, dy).rgb * 2.0 - 1.0;
		ROUGHNESS = 0.74;
	} else {
		// Sprayed render: fine grain close to, broad weathering across the whole wall.
		vec2 grain_uv = plane / render_grain_metres;
		vec2 grain_dx = plane_dx / render_grain_metres;
		vec2 grain_dy = plane_dy / render_grain_metres;
		float grain = dot(textureGrad(render_grain, grain_uv, grain_dx, grain_dy).rgb, LUMA) / RENDER_GRAIN_MEAN;
		float broad = dot(textureGrad(weather_tone, plane / weather_metres, plane_dx / weather_metres, plane_dy / weather_metres).rgb, LUMA) / WEATHER_MEAN;
		ALBEDO = tint * clamp(1.0 + 2.4 * (grain - 1.0), 0.84, 1.08) * clamp(1.0 + 0.62 * (broad - 1.0), 0.78, 1.09);
		bump = textureGrad(render_grain_normal, grain_uv, grain_dx, grain_dy).rgb * 2.0 - 1.0;
		bump.xy *= 3.0;
		ROUGHNESS = 0.92;
	}
	vec3 bent = normalize(across * bump.x + rise * bump.y + n * max(bump.z, 0.05));
	vec3 bent_world = box_x * bent.x + box_y * bent.y + box_z * bent.z;
	NORMAL = normalize((VIEW_MATRIX * vec4(bent_world, 0.0)).xyz);
}
