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
// No windows, courses or panel lines are drawn: a stand-in has none to draw, and inventing
// them would be faking detail. It is a plain rendered, boarded or cast wall until it is built.
//
// A box face is flat, so the photograph is laid along the face in the BOX's own axes, in
// metres (the unit box times the scale found in its transform): no stretch on a turned
// building and one sample per map. Each box starts its photograph somewhere else, so two
// neighbours never show the same patch.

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
// How many metres one repeat of each photograph covers (the house shell's own figures).
uniform float render_grain_metres = 1.5;
uniform float weather_metres = 6.5;
uniform float concrete_metres = 2.6;
uniform float board_metres = 1.9;
// Mean encoded brightness of each photograph, measured from the files (as map1_garden_wall).
const float RENDER_GRAIN_MEAN = 0.8299;
const float WEATHER_MEAN = 0.4959;
const float BOARD_MEAN = 0.4199;
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

varying vec3 box_metres;
varying vec3 box_normal;
varying vec2 box_shift;
// The box's own three directions in the world, unit length. (A box is stretched differently
// along each, so the engine's normal matrix would tilt a bent normal towards the long side.)
varying vec3 box_x;
varying vec3 box_y;
varying vec3 box_z;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	box_metres = VERTEX * size;
	box_x = MODEL_MATRIX[0].xyz / max(size.x, 0.0001);
	box_y = MODEL_MATRIX[1].xyz / max(size.y, 0.0001);
	box_z = MODEL_MATRIX[2].xyz / max(size.z, 0.0001);
	box_normal = NORMAL;
	vec2 at = MODEL_MATRIX[3].xz;
	box_shift = fract(vec2(dot(at, vec2(0.173, 0.291)), dot(at, vec2(0.419, 0.137)))) * 41.0;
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
	if (top || wall_kind == 4) {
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
