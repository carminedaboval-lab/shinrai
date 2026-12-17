shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The light a lamp on a stand-in building throws on the wall behind it and the floor in front
// (map1_facade_fittings.gd, round 2). Drawn only at dusk: by day the fittings put none down.
// Each is one square laid on the surface, added to what is there, brightest where the lamp is
// and falling away with the square of the distance as light does, to nothing at the square's edge.
//   custom.x  which pool: 0 a wall under a bracket lamp (the lamp at 0.65 up the square),
//             1 the floor before it (the wall at the near edge), 2 a corridor floor under a
//             ceiling lamp (a band across the corridor), 3 the wall under a ceiling lamp (the
//             lamp at the top edge)
//   custom.y  how bright, 0 to 1
// The instance colour is the lamp's.

uniform float after_dark = 0.0;

varying flat vec2 pool;

void vertex() {
	pool = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec2 p = UV;
	int which = int(pool.x + 0.5);
	float r;
	if (which == 0) {
		vec2 d = (p - vec2(0.5, 0.65)) * vec2(2.0, p.y > 0.65 ? 7.0 : 1.75);
		r = length(d);
	} else if (which == 1) {
		r = length((p - vec2(0.5, 0.0)) * vec2(2.0, 1.0));
	} else if (which == 2) {
		r = max(abs(p.x - 0.5) * 2.0, smoothstep(0.35, 0.5, abs(p.y - 0.5)));
	} else {
		r = length((p - vec2(0.5, 1.0)) * vec2(2.0, 1.0));
	}
	float fall = clamp(1.0 - r, 0.0, 1.0);
	fall *= fall;
	ALBEDO = COLOR.rgb * fall * pool.y * after_dark * 0.20;
}
