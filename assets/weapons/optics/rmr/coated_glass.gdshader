shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

// Thin coated optical glass for the red-dot optics. Near-clear when looked
// through square on; the anti-reflection / dichroic coating shows as a tinted
// reflection that grows toward grazing angles (Fresnel), like the gold-green
// of an Aimpoint objective. A faint body tint is what the glass does to the
// view through it.
// iridescence > 0 adds the thin-film hue shift of a dichroic reflector (the
// RMR lens: amber-gold square on, sliding through violet to blue toward
// grazing). The hue follows the optical path through the film, which grows
// as the view tilts, so it changes across a curved lens and as the gun moves.
uniform vec3 coat_color : source_color = vec3(0.35, 0.85, 0.9);
uniform vec3 body_tint : source_color = vec3(0.9, 0.97, 0.97);
uniform float base_alpha : hint_range(0.0, 0.5) = 0.06;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.55;
uniform float coat_strength : hint_range(0.0, 2.0) = 0.6;
uniform float iridescence : hint_range(0.0, 1.0) = 0.0;
// Film phase square on (0..1 of one hue cycle) and how far it travels at grazing.
uniform float film_phase = 0.9;   // 0.9: amber-gold square on
uniform float film_sweep = 0.55;

vec3 thin_film(float ndv) {
	// cos(theta_t) inside a film of index ~1.45: the path difference shrinks
	// with the refracted angle, shifting the reflected band toward blue.
	float sin_t2 = (1.0 - ndv * ndv) / (1.45 * 1.45);
	float cos_t = sqrt(max(1.0 - sin_t2, 0.0));
	float phase = film_phase + film_sweep * (1.0 - cos_t) * 8.0;
	vec3 band = 0.5 + 0.5 * cos(6.2831853 * (phase + vec3(0.0, 0.33, 0.67)));
	return band * band;
}

void fragment() {
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 4.0);
	vec3 coat = mix(coat_color, coat_color * 0.35 + thin_film(ndv) * 0.9, iridescence);
	ALBEDO = mix(body_tint * 0.08, coat * 0.35, clamp(fres * 1.5 + 0.15, 0.0, 1.0));
	METALLIC = 0.0;
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	// The coating reflects its colour faintly even square on.
	EMISSION = coat * coat_strength * (0.025 + 0.25 * fres);
	ALPHA = clamp(base_alpha + rim_alpha * fres, 0.0, 0.92);
}
