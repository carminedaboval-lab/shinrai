shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// AKANE (Glock 17 Gen 5) finish: scripts/weapon_real_finish.gdshader with the
// wear read entirely from baked use maps (tools/weapon_real/akane_wear.py)
// instead of noise. Same uniforms as the shared shader, so the material table in
// scripts/weapon_real_finish.gd drives it; assets/weapons/akane/akane_finish.gd
// swaps it in. Every mark here has a cause and a place:
//   wear_masks  R wear through the finish, G grime in recesses, B AO
//   use_masks   R carbon, G burnish (holster / hand polish), B scratches
// pattern: 0 moulded polymer, 1 Gen 5 grip texture, 4 blued / nitrided steel,
// 6 nDLC (bead blast, satin), 8 plain.
uniform vec4 albedo_color : source_color = vec4(0.05, 0.05, 0.05, 1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.6;
uniform int pattern = 0;
uniform float pitch = 0.0016;
uniform float bump = 1.0;
uniform float grain = 1.0;
uniform float edge_wear : hint_range(0.0, 1.0) = 0.0;
uniform vec3 wear_color : source_color = vec3(0.32, 0.33, 0.34);
uniform vec3 grain_axis = vec3(1.0, 0.0, 0.0);
uniform vec3 ply_axis = vec3(0.0, 0.0, 1.0);
uniform float ply_mm = 0.0;
uniform float mottle = 1.0;
uniform float dust = 0.5;
uniform float polish = 0.5;
uniform bool use_masks = false;
uniform sampler2D wear_masks : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool use_use = false;
uniform sampler2D use_maps : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 p_obj;
varying vec3 n_obj;

float h3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm2(vec3 p) {
	return noise3(p) * 0.65 + noise3(p * 2.03 + vec3(1.7)) * 0.35;
}

float stretched(vec3 p, vec3 a, float along, float across) {
	float t = dot(p, a);
	return noise3((p - a * t) * across + a * (t * along));
}

// Gen 5 grip texture: small raised truncated pyramids moulded on a square grid
// (the real frame's texture is a regular grid, so this one pattern is true).
float pyramids(vec2 uv) {
	vec2 c = fract(uv) - 0.5;
	float d = max(abs(c.x), abs(c.y));
	return 1.0 - smoothstep(0.16, 0.40, d);
}

void vertex() {
	p_obj = VERTEX;
	n_obj = NORMAL;
}

void fragment() {
	vec3 p = p_obj;
	vec3 dpx = dFdx(p);
	vec3 dpy = dFdy(p);
	float d2 = dot(dpx, dpx) + dot(dpy, dpy);
	float span = sqrt(max(dot(dpx, dpx), dot(dpy, dpy)));
	float vis_fine = 1.0 - smoothstep(0.00006, 0.00025, span);

	// Baked facts (the part has no masks only if it is a loose small part).
	float worn = 0.0;
	float concave = 0.0;
	float baked_ao = 1.0;
	float carbon = 0.0;
	float burnish = 0.0;
	float scratch = 0.0;
	if (use_masks) {
		vec3 mk = texture(wear_masks, UV).rgb;
		worn = mk.r;
		concave = mk.g;
		baked_ao = mk.b;
	} else {
		// Loose parts: screen-space curvature, as in the shared shader.
		float k = (dot(dFdx(n_obj), dpx) + dot(dFdy(n_obj), dpy)) / max(d2, 1e-14);
		float vis_edge = 1.0 - smoothstep(0.0007, 0.0018, span);
		worn = edge_wear * 0.45 * smoothstep(150.0, 700.0, k) * vis_edge;
		concave = smoothstep(180.0, 700.0, -k) * vis_edge;
	}
	if (use_use) {
		vec3 us = texture(use_maps, UV).rgb;
		carbon = us.r;
		burnish = us.g;
		scratch = us.b;
	}

	// The coating's own tone drift is broad and faint (one batch, one coat).
	float broad = fbm2(p * 45.0);
	vec3 colour = albedo_color.rgb * (1.0 + (broad - 0.5) * 0.08 * grain);
	float rough = roughness + (broad - 0.5) * 0.06 * grain;
	float metal = metallic;
	float height = 0.0;
	float amp = 0.0;

	if (pattern == 0) {
		height = noise3(p * 5500.0);
		amp = 0.000010 * bump;
		rough += (height - 0.5) * 0.06 * vis_fine;
	} else if (pattern == 1) {
		vec3 w = abs(normalize(n_obj));
		// A narrow hand-over between projections: a broad blend overlays two
		// grids into a smeared lattice that no mould makes.
		w = pow(w, vec3(10.0));
		w /= (w.x + w.y + w.z);
		float hx = pyramids(p.yz / pitch);
		float hy = pyramids(p.xz / pitch);
		float hz = pyramids(p.xy / pitch);
		float vis = 1.0 - smoothstep(pitch * 0.15, pitch * 0.45, span);
		float tops = hx * w.x + hy * w.y + hz * w.z;
		height = (tops * 0.88 + noise3(p * 9000.0) * 0.12) * vis;
		amp = 0.00022 * bump;
		// Where a hand holds it, the tops of the texture are rubbed smooth and
		// a little paler; skin oil and dust sit in the valleys between.
		rough -= tops * (0.06 + burnish * 0.22) * vis;
		colour *= 1.0 + tops * (0.04 + burnish * 0.14) * vis;
		colour = mix(colour, vec3(0.20, 0.19, 0.17), (1.0 - tops) * burnish * 0.10 * vis);
		// Fully resolved texture reads as a soft matte at arm's length.
		rough += (1.0 - vis) * 0.04;
	} else if (pattern == 4) {
		vec3 a = normalize(grain_axis);
		height = stretched(p, a, 260.0, 7000.0);
		amp = 0.000004 * bump * grain;
		rough += (height - 0.5) * 0.06 * grain * vis_fine;
		colour *= 1.0 + (fbm2(p * 90.0) - 0.5) * 0.05;
	} else if (pattern == 6) {
		// nDLC over a bead-blasted slide: an even satin with a very fine grain.
		height = noise3(p * 8000.0);
		amp = 0.000005 * bump;
		rough += (height - 0.5) * 0.07 * vis_fine;
	}

	bool coated_metal = pattern == 4 || pattern == 6 || (pattern == 8 && metallic > 0.5);
	// Burnish: holster and hand polish on faces. On nDLC it rubs the coating
	// thin and glossy (the steel starts to tint through); on polymer it is a
	// smoother, slightly paler sheen.
	if (coated_metal) {
		rough -= burnish * 0.20;
		colour *= 1.0 + burnish * 0.16;
		metal = mix(metal, 0.85, burnish * 0.35);
	} else {
		// Hand-rubbed polymer goes noticeably satin against the matte moulding.
		rough -= burnish * 0.30;
		colour *= 1.0 + burnish * 0.13;
	}

	// Wear through the finish. A feathered band of thinned coating surrounds a
	// hard-edged core of bare material where it is through.
	float thin = smoothstep(0.12, 0.42, worn);
	float bare = smoothstep(0.45, 0.68, worn);
	if (coated_metal) {
		vec3 thinned = colour * 1.55 + vec3(0.025);
		colour = mix(colour, thinned, thin * (1.0 - bare));
		colour = mix(colour, wear_color, bare);
		metal = mix(metal, 1.0, bare);
		rough = mix(rough - thin * 0.08, 0.26, bare);
	} else {
		// Polymer scuffs pale (stress-whitened) and rubs glossy at the arris.
		colour = mix(colour, colour * 1.55 + vec3(0.028), thin * 0.75);
		colour = mix(colour, colour * 1.25 + vec3(0.02), bare * 0.6);
		rough -= thin * 0.14;
	}

	// Scratches: on nDLC each one is a bright line of steel; on polymer a pale
	// raised furrow that is rougher than the moulded skin.
	if (coated_metal) {
		float s_bare = smoothstep(0.55, 0.9, scratch);
		colour = mix(colour, mix(colour * 1.8 + vec3(0.03), wear_color * 0.92, s_bare), min(scratch * 1.1, 1.0));
		metal = mix(metal, 1.0, s_bare);
		rough = mix(rough, 0.24, s_bare);
	} else {
		colour = mix(colour, colour * 1.7 + vec3(0.035), scratch * 0.8);
		rough = mix(rough, rough + 0.12, scratch);
	}

	// Dust and old oil in recesses.
	float dusty = dust * concave * (use_masks ? 1.0 : 0.75);
	colour = mix(colour, vec3(0.30, 0.285, 0.25), dusty * 0.26);
	rough = mix(rough, 0.86, dusty * 0.5);
	metal *= 1.0 - dusty * 0.5;

	// Carbon: matte soot over everything at the crown, port and breech.
	colour = mix(colour, vec3(0.038, 0.036, 0.034), carbon * 0.82);
	rough = mix(rough, 0.82, carbon * 0.85);
	metal *= 1.0 - carbon * 0.75;

	AO = mix(1.0, baked_ao, use_masks ? 0.65 : 0.0) * (1.0 - (use_masks ? 0.0 : concave * 0.35));
	AO_LIGHT_AFFECT = 0.25;

	ALBEDO = colour;
	METALLIC = clamp(metal, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.08, 0.98);

	if (pattern == 0 || pattern == 4 || pattern == 6) {
		amp *= vis_fine;
	}
	// Scratches are furrows: a hair of relief so they glint at an angle.
	float hh = height * amp - scratch * 0.000012 * vis_fine;
	vec3 nn = normalize(NORMAL);
	vec3 sx = dFdx(VERTEX);
	vec3 sy = dFdy(VERTEX);
	vec3 cy = cross(sy, nn);
	vec3 cx = cross(nn, sx);
	float det = dot(sx, cy);
	vec3 grad = dFdx(hh) * cy + dFdy(hh) * cx;
	NORMAL = normalize(nn - sign(det) * grad / max(abs(det), 1e-12));
}
