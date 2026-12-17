shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// TSURUGI / T-12 3-12x50 reticle (real counterpart's pattern: Schmidt &
// Bender P4FL, measured off S&B's drawing
// tools/weapon_real/refs/photos/sb_pm2_3_12/reticle_sb_P4FL.png at 75 px per
// mrad). Copied from prism_reticle.gdshader (same uniforms, so the viewmodels
// and extraction_prism_scope_view.gd drive it unchanged).
//
// FIRST FOCAL PLANE: the reticle grows with the picture, so every value is
// true mrad at the target at any power from 3x to 12x.
//   illuminated fine cross to 0.87 mrad; black fine cross from 1.0 mrad,
//   0.04 mrad lines; hashes at every 1 mrad (0.4 long) and 0.5 mrad (0.2
//   long) to 4 mrad, five fine ticks between 4 and 5; bold 0.4 mrad posts
//   from 5 mrad left, right and up; down the post: hashes to the field stop,
//   0.8 mrad bar at 5, full-width ranging line at 10; stepped range bars
//   (3 mrad long, 0.08 thick) at 8.97 / 8.72 / 8.31 / 7.48 mrad below.
uniform vec3 sight_axis = vec3(0.0, 0.0, -1.0);
uniform vec3 sight_right = vec3(1.0, 0.0, 0.0);
uniform vec3 sight_up = vec3(0.0, 1.0, 0.0);
uniform vec3 sight_origin = vec3(0.0);
uniform float eye_relief_m = 0.090;
uniform float eye_relief_tolerance_m = 0.030;
uniform float eye_box_radius_m = 0.005;
uniform float aperture_radius_m = 0.0168;
uniform float magnification = 3.0;
uniform float reticle_scale = 0.008; // kept for the shared material setup; unused
uniform float illumination : hint_range(0.0, 1.0) = 0.6;
uniform sampler2D scoped_view : source_color, filter_linear, repeat_disable;
uniform bool scoped_view_ready = false;
uniform vec2 outside_half_tangent = vec2(0.35, 0.23);
varying vec3 world_point;

const float MRAD = 0.001;

float box_distance(vec2 p, vec2 centre, vec2 half_size) {
	vec2 d = abs(p - centre) - half_size;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// One arm of the fine cross along +x (q.y across), from 1 to `end` mrad,
// with hashes; `fine` adds the five ticks between 4 and 5.
float arm(vec2 q, float end, float lw, bool fine) {
	float d = box_distance(q, vec2((1.0 + end) * 0.5, 0.0), vec2((end - 1.0) * 0.5, lw));
	float k = clamp(floor(q.x * 2.0 + 0.5) * 0.5, 1.0, min(end, 4.0));
	float len = fract(k) < 0.25 ? 0.2 : 0.1;
	d = min(d, box_distance(q, vec2(k, 0.0), vec2(lw, len)));
	if (fine) {
		float j = clamp(floor((q.x - 4.0) * 6.0 + 0.5), 1.0, 5.0);
		d = min(d, box_distance(q, vec2(4.0 + j / 6.0, 0.0), vec2(lw, 0.05)));
	}
	return d;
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
	// First focal plane: true mrad at the target at every power.
	vec2 p = tangent / max(magnification, 1.0) / MRAD;
	float pix = max(length(dFdx(p)), length(dFdy(p)));
	float aa = max(pix * 0.5, 0.0002);
	float lw = max(0.02, pix * 0.6);
	// Illuminated centre cross.
	float lit_distance = min(box_distance(p, vec2(0.0), vec2(0.87, max(0.0175, pix * 0.6))),
		box_distance(p, vec2(0.0), vec2(max(0.0175, pix * 0.6), 0.87)));
	// Fine arms with hashes: left, right, up (to the posts at 5), down (long).
	float d = arm(vec2(p.x, p.y), 5.0, lw, true);
	d = min(d, arm(vec2(-p.x, p.y), 5.0, lw, true));
	d = min(d, arm(vec2(p.y, p.x), 5.0, lw, true));
	vec2 dn = vec2(-p.y, p.x);
	d = min(d, box_distance(dn, vec2(100.5, 0.0), vec2(99.5, lw)));
	float kd = clamp(floor(dn.x * 2.0 + 0.5) * 0.5, 1.0, 100.0);
	float ld = fract(kd) < 0.25 ? 0.2 : 0.1;
	ld = abs(kd - 5.0) < 0.1 ? 0.4 : ld;
	d = min(d, box_distance(dn, vec2(kd, 0.0), vec2(lw, ld)));
	// Bold posts.
	float post_w = 0.2;
	d = min(d, box_distance(vec2(abs(p.x), p.y), vec2(102.5, 0.0), vec2(97.5, post_w)));
	d = min(d, box_distance(p, vec2(0.0, 102.5), vec2(post_w, 97.5)));
	// Ranging line at 10 below and the four stepped bars.
	float bw = max(0.04, pix * 0.6);
	d = min(d, box_distance(p, vec2(0.0, -10.0), vec2(100.0, bw)));
	d = min(d, box_distance(p, vec2(-6.485, -8.97), vec2(1.485, bw)));
	d = min(d, box_distance(p, vec2(-2.495, -8.72), vec2(1.495, bw)));
	d = min(d, box_distance(p, vec2(2.485, -8.31), vec2(1.485, bw)));
	d = min(d, box_distance(p, vec2(6.485, -7.48), vec2(1.485, bw)));
	float lit_pattern = 1.0 - smoothstep(-aa, aa, lit_distance);
	float etched = 1.0 - smoothstep(-aa, aa, min(lit_distance, d));
	// Eye box: exit pupil 14.3 mm at 3x, 4.3 mm at 12x, 90 mm eye relief.
	vec3 eye = CAMERA_POSITION_WORLD - sight_origin;
	float relief = -dot(eye, axis);
	float box_r = eye_box_radius_m * mix(1.4, 0.45, clamp((magnification - 3.0) / 9.0, 0.0, 1.0));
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
	vec3 etched_color = mix(vec3(0.005, 0.005, 0.006), vec3(0.95, 0.08, 0.02), lit);
	ALBEDO = scoped_view_ready ? mix(sight_picture, etched_color, max(shadow, etched)) : etched_color;
	EMISSION = vec3(1.0, 0.05, 0.01) * lit * 0.7;
	ALPHA = scoped_view_ready ? 1.0 : max(shadow, etched * pupil * step(0.0, forward));
}
