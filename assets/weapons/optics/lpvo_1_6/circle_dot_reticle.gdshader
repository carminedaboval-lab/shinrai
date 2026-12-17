shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// KAGEROU / K6 1-6x24 LPVO reticle: segmented circle-dot (real counterpart's
// pattern: Nightforce FC-MOA, published subtension sheet
// tools/weapon_real/refs/photos/lpvo_1_6/reticle_nightforce_FC-MIL_FC-MOA.pdf).
// Copied from prism_reticle.gdshader (same uniforms, so the viewmodels and
// extraction_prism_scope_view.gd drive it unchanged).
//
// SECOND FOCAL PLANE: the reticle keeps its size in the eye while the picture
// zooms, so its MOA values are true only at calibration_magnification (6x).
// At 1x the circle covers 6 x 8 = 48 MOA of the target: the big fast ring a
// 1x LPVO is used with. Sizes in MOA at 6x (sheet letter in brackets):
//   dot 1.25 [A]; circle 8 across [B], 0.5 stroke, broken at 12/3/6/9 o'clock
//   (both illuminated); 0.25 fine line [K]; hash ladder 1 MOA pitch [G] to
//   20 each side [C = 40] and 30 down, hashes 1 long [I], every 5th 1.5,
//   every 10th 2 [D]; bold tapered posts at 3, 6 and 9 o'clock, tip 3 past
//   the ladder [E], reaching their full 8 MOA [F] at 35 (sides) / 45 (down),
//   with cross marks at 35 / 50 (sides) and 45 / 60 (down).
uniform vec3 sight_axis = vec3(0.0, 0.0, -1.0);
uniform vec3 sight_right = vec3(1.0, 0.0, 0.0);
uniform vec3 sight_up = vec3(0.0, 1.0, 0.0);
uniform vec3 sight_origin = vec3(0.0);
uniform float eye_relief_m = 0.095;
uniform float eye_relief_tolerance_m = 0.040;
uniform float eye_box_radius_m = 0.006;
uniform float aperture_radius_m = 0.0156;
uniform float magnification = 1.0;
uniform float calibration_magnification = 6.0;
uniform float reticle_scale = 0.008; // kept for the shared material setup; unused
uniform float illumination : hint_range(0.0, 1.0) = 0.8;
uniform sampler2D scoped_view : source_color, filter_linear, repeat_disable;
uniform bool scoped_view_ready = false;
uniform vec2 outside_half_tangent = vec2(0.35, 0.23);
varying vec3 world_point;

const float MOA = 0.000290888209;

float segment_distance(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
}

float box_distance(vec2 p, vec2 centre, vec2 half_size) {
	vec2 d = abs(p - centre) - half_size;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// Bold post along +x in its own frame: point at `tip`, widening straight to
// `half_w` at `full`, then parallel out past the field stop.
float post_distance(vec2 q, float tip, float full, float half_w) {
	float t = clamp((q.x - tip) / (full - tip), 0.0, 1.0);
	float w = half_w * t;
	float side = abs(q.y) - w;
	// Distance across a thin taper is close enough when scaled by the slope.
	float slope = half_w / (full - tip);
	side /= sqrt(1.0 + slope * slope * step(q.x, full));
	return max(side, tip - q.x);
}

float ladder(vec2 q, float last, float minw) {
	// q.x runs along the line (both directions), q.y across it.
	float d = abs(q.y) - max(0.125, minw);
	d = max(d, abs(q.x) - last);
	float k = clamp(floor(abs(q.x) + 0.5), 1.0, last);
	float len = mod(k, 10.0) < 0.5 ? 1.0 : (mod(k, 5.0) < 0.5 ? 0.75 : 0.5);
	float hash = box_distance(vec2(abs(q.x), q.y), vec2(k, 0.0), vec2(max(0.125, minw), len));
	return min(d, hash);
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 axis = normalize(sight_axis);
	vec3 right = normalize(sight_right);
	vec3 up = normalize(sight_up);
	vec3 ray = normalize(world_point - CAMERA_POSITION_WORLD);
	float forward = dot(ray, axis);
	vec2 tangent = vec2(dot(ray, right), dot(ray, up)) / max(forward, 0.001);
	// Second focal plane: fixed size in the eye, true MOA at the calibration power.
	vec2 p = tangent / max(calibration_magnification, 1.0) / MOA;
	float pix = max(length(dFdx(p)), length(dFdy(p)));
	float aa = max(pix * 0.5, 0.0005);
	float minw = pix * 0.6;
	// Illuminated centre: dot and the broken 8 MOA circle.
	float dot_d = length(p) - 0.625;
	float ang = abs(atan(p.y, p.x));
	float a90 = mod(ang + PI * 0.25, PI * 0.5) - PI * 0.25; // angle from the nearest diagonal
	float ring = abs(length(p) - 3.75) - max(0.25, minw);
	ring = max(ring, (abs(a90) - 0.48) * 3.75); // ~35 degree gaps on the cardinal lines
	float lit_distance = min(dot_d, ring);
	// Black etched: fine ladders and the bold posts.
	float lad = min(ladder(vec2(p.x, p.y), 20.0, minw), ladder(vec2(-p.y, p.x), 30.0, minw) + step(0.0, p.y) * 1e3);
	lad = max(lad, 4.4 - length(p)); // the fine lines stop at the circle
	float posts = post_distance(vec2(p.x, p.y), 23.0, 35.0, 4.0);
	posts = min(posts, post_distance(vec2(-p.x, p.y), 23.0, 35.0, 4.0));
	posts = min(posts, post_distance(vec2(-p.y, p.x), 33.0, 45.0, 4.0));
	// Thin cross marks on the posts, read as light gaps against the black.
	float cross_mark = min(min(box_distance(vec2(abs(p.x), p.y), vec2(35.0, 0.0), vec2(max(0.125, minw), 5.0)),
		box_distance(vec2(abs(p.x), p.y), vec2(50.0, 0.0), vec2(max(0.125, minw), 5.0))),
		min(box_distance(p, vec2(0.0, -45.0), vec2(5.0, max(0.125, minw))),
		box_distance(p, vec2(0.0, -60.0), vec2(5.0, max(0.125, minw)))));
	float etched_distance = min(lad, max(posts, -(cross_mark - 0.0)));
	etched_distance = min(etched_distance, max(cross_mark, -posts));
	float lit_pattern = 1.0 - smoothstep(-aa, aa, lit_distance);
	float etched = 1.0 - smoothstep(-aa, aa, min(lit_distance, etched_distance));
	// Eye box: big exit pupil at 1x (forgiving), small at 6x.
	vec3 eye = CAMERA_POSITION_WORLD - sight_origin;
	float relief = -dot(eye, axis);
	float box_r = eye_box_radius_m * mix(1.6, 0.6, clamp((magnification - 1.0) / 5.0, 0.0, 1.0));
	vec2 offset = vec2(dot(eye, right), dot(eye, up)) / max(box_r, 0.0001);
	vec3 surface = world_point - sight_origin;
	vec2 aperture = vec2(dot(surface, right), dot(surface, up)) / aperture_radius_m;
	float relief_error = abs(relief - eye_relief_m) / max(eye_relief_tolerance_m, 0.0001);
	float pupil_radius = 1.14 - max(0.0, relief_error - 0.45) * 0.4;
	float pupil = (1.0 - smoothstep(pupil_radius - 0.12, pupil_radius, length(aperture + offset))) * step(0.0, relief);
	float shadow = 1.0 - pupil;
	float lit = lit_pattern * illumination * pupil * step(0.0, forward);
	vec2 image_uv = vec2(0.5) + tangent / (2.0 * outside_half_tangent) * vec2(1.0, -1.0);
	float image_valid = step(0.0, image_uv.x) * step(image_uv.x, 1.0) * step(0.0, image_uv.y) * step(image_uv.y, 1.0);
	vec3 sight_picture = texture(scoped_view, image_uv).rgb * pupil * image_valid;
	sight_picture *= vec3(0.99, 1.0, 0.985);
	vec3 etched_color = mix(vec3(0.006, 0.006, 0.007), vec3(0.98, 0.12, 0.03), lit);
	ALBEDO = scoped_view_ready ? mix(sight_picture, etched_color, max(shadow, etched)) : etched_color;
	EMISSION = vec3(1.0, 0.07, 0.015) * lit * 0.9;
	ALPHA = scoped_view_ready ? 1.0 : max(shadow, etched * pupil * step(0.0, forward));
}
