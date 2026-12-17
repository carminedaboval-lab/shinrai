shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// Red-dot reticle for the real-counterpart mini/micro dots (TAKA R3 = RMR
// 3.25 MOA, AKARI A2 = Aimpoint T-2 2 MOA). Extends reflex_reticle.gdshader:
// the dot is collimated (drawn by ray angle to the sight axis, so it stays
// on target as the eye moves), sized from the published MOA, and below the
// pixel size it keeps a visible floor but loses brightness in proportion to
// its true size, so a 2 MOA dot reads smaller and dimmer than a 3.25 MOA one
// as it does through the real sights. A faint LED bloom surrounds it.
// Collimated on the physical rear glass: never disable depth testing.
uniform vec3 sight_axis = vec3(0.0, 0.0, -1.0);
uniform float dot_diameter_moa : hint_range(0.5, 12.0) = 3.25;
uniform float illumination : hint_range(0.0, 1.0) = 0.95;
// LED colour: the RMR's red LED reads a little orange; the T-2's 655 nm dot
// is a deeper red.
uniform vec3 dot_color : source_color = vec3(1.0, 0.035, 0.012);
uniform float bloom : hint_range(0.0, 1.0) = 0.16;
varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ray = normalize(world_point - CAMERA_POSITION_WORLD);
	vec3 axis = normalize(sight_axis);
	float radial_angle = length(cross(ray, axis));
	float pixel_angle = max(length(dFdx(ray)), length(dFdy(ray)));
	float true_radius = tan(dot_diameter_moa * 0.000290888209 * 0.5);
	// Floor of a 3 px wide core so the dot never vanishes between pixels.
	float radius = max(true_radius, pixel_angle * 1.5);
	float energy = clamp(pow(true_radius / radius, 0.6), 0.45, 1.0);
	float aa = max(pixel_angle * 0.45, 0.000001);
	float facing = step(0.0, dot(ray, axis));
	float core = (1.0 - smoothstep(radius - aa, radius + aa, radial_angle)) * facing;
	// LED bloom: a soft Gaussian a little over twice the core, never a ring.
	float halo_radius = max(radius * 2.3, pixel_angle * 3.8);
	float hd = radial_angle / max(halo_radius, 0.000001);
	float halo = exp(-4.5 * hd * hd) * (1.0 - smoothstep(halo_radius * 0.9, halo_radius, radial_angle)) * facing;
	float core_alpha = core * illumination * mix(0.75, 1.0, energy);
	float halo_alpha = halo * illumination * bloom * energy * (1.0 - core);
	float coverage = clamp(core_alpha + halo_alpha, 0.0, 1.0);
	float core_weight = core_alpha / max(coverage, 0.000001);
	// A bright LED core saturates toward a hot centre; the bloom stays red.
	vec3 hot = mix(dot_color, vec3(1.0, 0.35, 0.25), 0.25 * core_weight * illumination);
	ALBEDO = hot;
	EMISSION = hot * illumination * energy * mix(1.4, 5.5, core_weight);
	ALPHA = coverage;
}
