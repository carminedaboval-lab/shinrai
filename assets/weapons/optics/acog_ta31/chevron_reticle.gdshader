shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// TAKA / T4 4x32 prism reticle (real counterpart: Trijicon ACOG TA31F,
// .223 red chevron BAC). Copied from prism_reticle.gdshader (same uniforms,
// so the viewmodels and extraction_prism_scope_view.gd drive it unchanged)
// with the published reticle drawing, every size in true MOA at the target:
//   chevron 5.5 wide, tip = 100 m zero, legs to 4.4 below, 1.1 stroke
//   (inner notch 2.0 below the tip); 0.4 MOA post from 4.1 below the tip;
//   stadia 400-800 m at 7.8 / 12.6 / 18.7 / 26.4 / 35.8 MOA below the zero,
//   4.2 / 3.3 / 2.8 / 2.4 / 2.1 MOA wide; numerals 4 and 6 to the right.
// The fibre lights the chevron and the post down past the 4 bar; the rest
// of the post and stadia are black etched lines.
uniform vec3 sight_axis = vec3(0.0, 0.0, -1.0);
uniform vec3 sight_right = vec3(1.0, 0.0, 0.0);
uniform vec3 sight_up = vec3(0.0, 1.0, 0.0);
uniform vec3 sight_origin = vec3(0.0);
uniform float eye_relief_m = 0.038;
uniform float eye_relief_tolerance_m = 0.030;
uniform float eye_box_radius_m = 0.0045;
uniform float aperture_radius_m = 0.0095;
uniform float magnification = 4.0;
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

// Signed distance to a filled triangle (for the chevron's solid legs).
float tri_distance(vec2 p, vec2 a, vec2 b, vec2 c) {
	vec2 e0 = b - a, e1 = c - b, e2 = a - c;
	vec2 v0 = p - a, v1 = p - b, v2 = p - c;
	vec2 pq0 = v0 - e0 * clamp(dot(v0, e0) / dot(e0, e0), 0.0, 1.0);
	vec2 pq1 = v1 - e1 * clamp(dot(v1, e1) / dot(e1, e1), 0.0, 1.0);
	vec2 pq2 = v2 - e2 * clamp(dot(v2, e2) / dot(e2, e2), 0.0, 1.0);
	float s = sign(e0.x * e2.y - e0.y * e2.x);
	vec2 d = min(min(vec2(dot(pq0, pq0), s * (v0.x * e0.y - v0.y * e0.x)),
		vec2(dot(pq1, pq1), s * (v1.x * e1.y - v1.y * e1.x))),
		vec2(dot(pq2, pq2), s * (v2.x * e2.y - v2.y * e2.x)));
	return -sqrt(d.x) * sign(d.y);
}

// Numerals drawn as strokes, height h, centred at c (sans-serif like the drawing).
float digit4(vec2 p, vec2 c, float h, float w) {
	vec2 q = (p - c) / h;
	float d = segment_distance(q, vec2(0.12, 0.5), vec2(-0.30, -0.14));
	d = min(d, segment_distance(q, vec2(-0.30, -0.14), vec2(0.26, -0.14)));
	d = min(d, segment_distance(q, vec2(0.12, 0.5), vec2(0.12, -0.5)));
	return d * h - w;
}

float digit6(vec2 p, vec2 c, float h, float w) {
	vec2 q = (p - c) / h;
	float bowl = abs(length((q - vec2(0.0, -0.21)) / vec2(1.0, 0.95)) - 0.27);
	// Stem: an arc from the top right down into the bowl's left side.
	vec2 sc = vec2(0.30, -0.12);
	float ang = atan(q.y - sc.y, q.x - sc.x);
	float stem = abs(length(q - sc) - 0.57);
	stem = (ang > 1.45 && ang < 3.05) ? stem : 1e3;
	return min(bowl, stem) * h - w;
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
	// Eye-side tangent -> true angle at the target (the picture is magnified).
	vec2 p = tangent / max(magnification, 1.0) / MOA;
	float pix = max(length(dFdx(p)), length(dFdy(p)));
	float aa = max(pix * 0.5, 0.0005);
	float minw = pix * 0.6;
	// Chevron: solid outer triangle minus the inner notch (1.1 MOA stroke).
	float outer = tri_distance(p, vec2(0.0, 0.0), vec2(-2.75, -4.4), vec2(2.75, -4.4));
	float chevron = max(outer, -tri_distance(p, vec2(0.0, -2.0), vec2(-1.52, -4.45), vec2(1.52, -4.45)));
	chevron = max(chevron, -(p.y + 4.4));
	float post_half = max(0.2, minw);
	float post_lit = box_distance(p, vec2(0.0, -7.8), vec2(post_half, 3.7));      // 4.1 .. 11.5 below
	float post_dark = box_distance(p, vec2(0.0, -23.65), vec2(post_half, 12.15)); // 11.5 .. 35.8
	float bar_half = max(0.22, minw);
	float bar4 = box_distance(p, vec2(0.0, -7.8), vec2(2.1, bar_half));
	float bars = box_distance(p, vec2(0.0, -12.6), vec2(1.65, bar_half));
	bars = min(bars, box_distance(p, vec2(0.0, -18.7), vec2(1.4, bar_half)));
	bars = min(bars, box_distance(p, vec2(0.0, -26.4), vec2(1.2, bar_half)));
	bars = min(bars, box_distance(p, vec2(0.0, -35.8), vec2(1.05, bar_half)));
	float stroke = max(0.17, minw * 0.5);
	float n4 = digit4(p, vec2(4.7, -7.8), 2.4, stroke);
	float n6 = digit6(p, vec2(4.7, -18.6), 2.4, stroke);
	float lit_distance = min(min(chevron, post_lit), min(bar4, n4));
	float etched_distance = min(min(post_dark, bars), n6);
	float lit_pattern = 1.0 - smoothstep(-aa, aa, lit_distance);
	float etched = 1.0 - smoothstep(-aa, aa, min(lit_distance, etched_distance));
	// Eye box: the exit pupil is small at 4x, so the picture rings in black
	// when the eye is off axis or at the wrong distance (short eye relief).
	vec3 eye = CAMERA_POSITION_WORLD - sight_origin;
	float relief = -dot(eye, axis);
	vec2 offset = vec2(dot(eye, right), dot(eye, up)) / max(eye_box_radius_m, 0.0001);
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
	// Slight warm cast of the prism coatings on the picture.
	sight_picture *= vec3(1.0, 0.985, 0.95);
	vec3 etched_color = mix(vec3(0.006, 0.006, 0.007), vec3(0.95, 0.09, 0.03), lit);
	ALBEDO = scoped_view_ready ? mix(sight_picture, etched_color, max(shadow, etched)) : etched_color;
	EMISSION = vec3(1.0, 0.06, 0.012) * lit * 0.7;
	ALPHA = scoped_view_ready ? 1.0 : max(shadow, etched * pupil * step(0.0, forward));
}
