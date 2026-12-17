shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// HOTARU / HX3 holographic reticle (real counterpart: EOTech EXPS3-0).
// Copied from reflex_reticle.gdshader and given the published pattern: a
// 68 MOA ring with four short outward ticks at 12, 3, 6 and 9 o'clock and a
// 1 MOA centre dot, all in true angle about the sight axis, so the ring frames
// the same patch of the world at any eye position (unlimited eye relief).
// Collimated on the physical rear window: never disable depth testing.
uniform vec3 sight_axis = vec3(0.0, 0.0, -1.0);
uniform float ring_diameter_moa = 68.0;
uniform float line_width_moa = 1.0;
uniform float tick_length_moa = 10.5;
uniform float dot_diameter_moa = 1.0;
uniform bool show_ring = true;
uniform float illumination : hint_range(0.0, 1.0) = 0.9;
varying vec3 world_point;
varying vec3 model_up;

const float MOA = 0.000290888209;

float segment_distance(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The window is upright in the optic: its local +Y is the reticle's up.
	model_up = normalize((MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	vec3 ray = normalize(world_point - CAMERA_POSITION_WORLD);
	vec3 axis = normalize(sight_axis);
	vec3 up = normalize(model_up - axis * dot(model_up, axis));
	vec3 right = normalize(cross(axis, up));
	float forward = dot(ray, axis);
	float facing = step(0.0, forward);
	// Angle off the axis in MOA, laid out right/up like the reticle drawing.
	vec2 p = vec2(dot(ray, right), dot(ray, up)) / max(forward, 0.001) / MOA;
	// Keep every line at least ~1.6 px wide at the resolution floor, as the
	// reflex dot does; derivatives set coverage, never the aim point.
	float pixel_moa = max(length(dFdx(p)), length(dFdy(p)));
	float half_line = max(line_width_moa * 0.5, pixel_moa * 0.8);
	float aa = max(pixel_moa * 0.5, 0.0001);
	float r = ring_diameter_moa * 0.5;
	float d = abs(length(p) - r) - half_line;
	for (int i = 0; i < 4; i++) {
		float a = float(i) * 1.5707963;
		vec2 dir = vec2(cos(a), sin(a));
		d = min(d, segment_distance(p, dir * r, dir * (r + tick_length_moa)) - half_line);
	}
	if (!show_ring) {
		d = 1e6;
	}
	float dot_radius = max(dot_diameter_moa * 0.5, pixel_moa * 0.9);
	float dot_d = length(p) - dot_radius;
	float shape = 1.0 - smoothstep(-aa, aa, min(d, dot_d));
	// A holographic line is a little brighter at its core than its edge.
	float core = 1.0 - smoothstep(-aa, aa, min(d, dot_d) + half_line * 0.45);
	float halo_d = min(d, dot_d);
	float halo = exp(-halo_d * halo_d / max(pixel_moa * pixel_moa * 4.0, 0.0004)) * (1.0 - shape);
	float coverage = (shape * 0.92 + halo * 0.08) * illumination * facing;
	ALBEDO = vec3(1.0, 0.02, 0.012);
	EMISSION = vec3(1.0, 0.03, 0.01) * illumination * mix(1.6, 4.2, core) * facing;
	ALPHA = clamp(coverage, 0.0, 1.0);
}
