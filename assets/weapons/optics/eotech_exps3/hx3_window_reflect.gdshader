shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, fog_disabled, diffuse_burley, specular_schlick_ggx;

// HOTARU / HX3 front window, pass 2 of 2 (next_pass of hx3_window_glass.gdshader): the mirror
// image the coated plate adds on top of the view. Black body, so only the renderer's own
// specular is drawn: the sky / reflection probes in the mirrored direction and glints of the
// sun and lamps. Fresnel comes from the renderer: about coating_reflectance square on, rising
// toward 1 at grazing angles; the mirrored direction moves as the gun sways.
// Additive, so it can never hide what is behind it, only lay a faint image over it.
// Old: the glb glass at 8 % alpha mix, which scaled its reflections down to almost nothing.

uniform vec3 pane_center = vec3(0.0);
uniform vec3 axis_u = vec3(1.0, 0.0, 0.0);
uniform vec3 axis_v = vec3(0.0, 1.0, 0.0);
uniform float units_per_mm = 0.001;
// Linear F0 of the coated plate (both faces), square on: luminance ~1.8 %, gold-green as the
// EXPS3 window reads in reflection. Bare glass would be ~8 % for two faces; coating cuts it.
uniform vec3 coating_reflectance = vec3(0.016, 0.019, 0.010);
uniform float roughness_clean = 0.06;
// One thumb wipe low on the shooter's left, ~10 mm off the window centre, clear of the 68 MOA
// ring (~2 mm radius on this plate). Grease only roughens the surface: it shows as a soft haze
// when a light or the sun is mirrored across it, and is invisible otherwise. 0 turns it off.
uniform float smudge_amount : hint_range(0.0, 1.0) = 0.6;
uniform float smudge_roughness = 0.28;

varying vec2 win_mm;

void vertex() {
	vec3 d = VERTEX - pane_center;
	win_mm = vec2(dot(d, axis_u), dot(d, axis_v)) / max(units_per_mm, 0.000001);
}

float blob(vec2 p, vec2 c, vec2 sigma, float angle) {
	vec2 d = p - c;
	float cs = cos(angle);
	float sn = sin(angle);
	vec2 r = vec2(cs * d.x + sn * d.y, -sn * d.x + cs * d.y) / sigma;
	return exp(-0.5 * dot(r, r));
}

void fragment() {
	// Whichever way the exported faces wind, light the side the eye sees.
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
	// A main smear and a lighter lift-off at its end: two unequal soft ellipses, no pattern.
	float s = blob(win_mm, vec2(-8.0, -5.5), vec2(5.0, 2.2), 0.52) * 0.75
			+ blob(win_mm, vec2(-3.2, -7.6), vec2(2.4, 1.3), 0.30) * 0.45;
	s = clamp(s, 0.0, 1.0) * smudge_amount;
	ALBEDO = coating_reflectance * (1.0 + 0.35 * s);
	METALLIC = 1.0;
	SPECULAR = 0.5;
	ROUGHNESS = mix(roughness_clean, smudge_roughness, s);
}
