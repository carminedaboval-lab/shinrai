shader_type spatial;
render_mode blend_mul, unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

// HOTARU / HX3 front window, pass 1 of 2: what the coated plate takes away from the view.
// (Pass 2, hx3_window_reflect.gdshader, adds what it mirrors.) Used only by the HX3
// (hx3_sight.gd sets it on OpticGlass_Front); no other sight loads this file.
//
// History of this window:
//   - first an olive / green-gold pane that turned the whole view khaki (owner disliked it);
//   - then the glb's own material: albedo linear (0.035, 0.045, 0.05) at 8 % alpha, i.e. a
//     neutral ~8 % loss and nothing else; aimed, the owner saw "a dot out of thin air".
// Now: a multiply (light can only be taken away, never a milky veil laid on top), a faint
// blue-green coating cast and a thin darker rim where the plate meets the frame.

// Window-local frame, set per mesh by hx3_sight.gd from the pane's own bounds.
uniform vec3 pane_center = vec3(0.0);
uniform vec3 axis_u = vec3(1.0, 0.0, 0.0);
uniform vec3 axis_v = vec3(0.0, 1.0, 0.0);
uniform float units_per_mm = 0.001;
// The clear opening (eotech_exps3.py: WIN_W 30.9 x WIN_H 22.4 mm, corner radius 3.0 mm).
uniform vec2 window_half_mm = vec2(15.45, 11.2);
uniform float window_corner_mm = 3.0;
// Linear transmission of the whole plate, square on. Luminance 0.927 (was ~0.92 neutral).
// Red 3.2 % and blue 1.1 % below green: a faint cool green cast, far under the old khaki.
uniform vec3 transmission = vec3(0.905, 0.935, 0.925);
// The rim: the plate's ground edge and the frame's shadow, seen through the opening.
// 0.6 mm is ~2.5 px at 1600 x 900 (front plate ~199 mm from the eye, ~4.1 px/mm).
uniform float rim_mm = 0.6;
uniform float rim_loss = 0.30;
uniform vec3 rim_tint = vec3(0.84, 0.94, 0.89);
// A wider, very soft fall-off toward the frame (oblique look through the plate's edge zone).
uniform float edge_zone_mm = 2.5;
uniform float edge_zone_loss = 0.05;

varying vec2 win_mm;

void vertex() {
	vec3 d = VERTEX - pane_center;
	win_mm = vec2(dot(d, axis_u), dot(d, axis_v)) / max(units_per_mm, 0.000001);
}

// Distance inside the rounded-rectangle opening, in mm (negative under the frame).
float inset_mm(vec2 p) {
	vec2 q = abs(p) - (window_half_mm - vec2(window_corner_mm));
	return -(length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - window_corner_mm);
}

void fragment() {
	float inset = inset_mm(win_mm);
	float rim = 1.0 - smoothstep(0.0, rim_mm, inset);
	float zone = 1.0 - smoothstep(0.0, edge_zone_mm, inset);
	vec3 t = transmission * mix(vec3(1.0), rim_tint * (1.0 - rim_loss), rim);
	t *= 1.0 - edge_zone_loss * zone;
	ALBEDO = clamp(t, vec3(0.0), vec3(1.0));
}
