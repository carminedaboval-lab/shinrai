// Map 1's sky: the engine's scattering sky with fair-weather cloud in it (look pass, 2026-11-28).
//
// The clear part is Godot 4.7.2's PhysicalSkyMaterial shader, copied unchanged (MIT, from
// scene/resources/3d/sky_material.cpp), so with `clouds` off this is the same sky as before.
// A PhysicalSkyMaterial cannot carry cloud, and a sky with nothing in it is one of the things
// that made every street view read as a model: there was no scale overhead and nothing for
// the windows and wet-looking surfaces to mirror but a gradient.
//
// The cloud is one layer of cumulus, worked out from the direction looked in: no texture, no
// mesh, and it is in the sky's own light, so reflections and the bounce light get it too.
// It does not move. A sky that uses TIME is re-lit every frame, which costs far more than the
// clouds are worth; drifting them slowly from code is a later step.

shader_type sky;
render_mode use_debanding, use_half_res_pass;

uniform float rayleigh : hint_range(0, 64) = 2.0;
uniform vec4 rayleigh_color : source_color = vec4(0.3, 0.405, 0.6, 1.0);
uniform float mie : hint_range(0, 1) = 0.005;
uniform float mie_eccentricity : hint_range(-1, 1) = 0.8;
uniform vec4 mie_color : source_color = vec4(0.69, 0.729, 0.812, 1.0);

uniform float turbidity : hint_range(0, 1000) = 10.0;
uniform float sun_disk_scale : hint_range(0, 360) = 1.0;
uniform vec4 ground_color : source_color = vec4(0.1, 0.07, 0.034, 1.0);
uniform float exposure : hint_range(0, 128) = 1.0;

// ---- Cloud ----
uniform bool clouds = true;
// How much of the sky is cloud, roughly (0.46 is a fair morning with clear stretches).
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.46;
// Cloud widths per cloud-base height: 2 puts a 750 m cloud at a 1500 m base.
uniform float cloud_scale = 2.0;
// Where in the cloud field this sky sits; change it for a different sky.
uniform vec2 cloud_offset = vec2(4.0, 9.0);
// A cloud face in full sun, and its shaded base, before the sky's own exposure.
uniform vec3 cloud_sunlit = vec3(1.25, 1.22, 1.17);
uniform vec3 cloud_shaded = vec3(0.56, 0.61, 0.70);
// How tall the cloud stands over its base, in base heights.
uniform float cloud_deep = 0.34;
// The clear sky above a working morning is brighter and milkier than the scattering figures give
// it once the camera has settled on sunlit walls.
uniform float clear_lift = 2.15;
// The same kind of cloud worked out beforehand, every head of it shaded through its own depth
// (tools/ai/make_map1_green_clouds.py; map1_greening.gd hands it over). One look at a picture a
// pixel, where the march below is eighteen steps of noise. Off, the march draws the cloud.
uniform bool cloud_dome_on = false;
uniform sampler2D cloud_dome : filter_linear_mipmap, repeat_disable;
uniform float cloud_dusk = 0.0;

const vec3 UP = vec3( 0.0, 1.0, 0.0 );

// Optical length at zenith for molecules.
const float rayleigh_zenith_size = 8.4e3;
const float mie_zenith_size = 1.25e3;

float henyey_greenstein(float cos_theta, float g) {
	const float k = 0.0795774715459;
	return k * (1.0 - g * g) / (pow(1.0 + g * g - 2.0 * g * cos_theta, 1.5));
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

// How thick the cloud stands at a point of the layer: below 0 none, 1 a full tower.
float cloud_at(vec2 p) {
	// Bend the field first, so edges curl instead of following the noise's own blobs.
	p += (vec2(value_noise(p * 0.9 + 3.1), value_noise(p * 0.9 + 17.7)) - 0.5) * 0.7;
	// Clouds gather in banks and leave clear stretches between them.
	float bank = value_noise(p * 0.23 + vec2(11.0, 5.0));
	float cover = cloud_cover + (bank - 0.5) * 0.30;
	float body = value_noise(p) * 0.56 + value_noise(p * 2.1 + 5.2) * 0.28 + value_noise(p * 4.3 + 1.3) * 0.16;
	return (body - (1.0 - cover)) * 3.2;
}

// A bank of cumulus between its flat base and its tops, walked through along the line of sight:
// [colour, how much of the sky it hides]. A cloud's base is level and grey, its sides are heaped
// and its tops are in the sun; the sheet this replaces had no sides at all.
vec4 cumulus(vec3 eye, vec3 sun, vec3 lit, vec3 shade) {
	const int STEPS = 18;
	float reach = 1.0 / (eye.y + 0.085);
	vec2 sunward = sun.xz / max(length(sun.xz), 0.0001);
	// (The first step starts a little off from pixel to pixel: enough to hide the steps, not enough
	// to show as grain.)
	float start = 0.35 + 0.3 * hash12(eye.xz * 917.0 + eye.y * 331.0);
	vec3 sum = vec3(0.0);
	float clear = 1.0;
	for (int i = 0; i < STEPS; i++) {
		float high = (float(i) + start) / float(STEPS);
		vec2 p = eye.xz * reach * (1.0 + high * cloud_deep) * cloud_scale + cloud_offset;
		float body = cloud_at(p);
		if (body < 0.02) continue;
		// Heads of cloud: rounder and smaller the higher they are.
		float heap = value_noise(p * 6.5 + high * 5.0) * 0.6 + value_noise(p * 14.0 - high * 7.0) * 0.4;
		float here = body * 1.25 - high * high * 1.15 - (heap - 0.35) * (0.28 + 0.55 * high);
		here = smoothstep(0.0, 0.55, here);
		if (here < 0.01) continue;
		// In the sun if the cloud towards the sun stands lower than this point does.
		float over = cloud_at(p + sunward * 0.20) * 1.15 - high * high;
		float light = clamp(0.20 + high * 0.75 - over * 0.42 + (0.5 - heap) * 0.25, 0.0, 1.0);
		float gone = clear * here * 0.34;
		sum += mix(shade, lit, light) * gone;
		clear *= 1.0 - here * 0.34;
		if (clear < 0.03) break;
	}
	return vec4(sum / max(1.0 - clear, 0.001), 1.0 - clear);
}

// ==== NIGHT (night pass, 2026-12-16; `night_on`, set by map1_blockout.gd for -- --night) ====
// Owned by the night work: everything between this line and "==== END NIGHT ====", plus the
// `else if (night_on)` branch at the bottom of sky(). It only reads the cloud code above.
// There is no sun and no moon at night, so LIGHT0 is off and the scattering sky draws nothing:
// this is the whole sky then. A town's night sky is not black. Its own light comes back off the
// air and off the underside of low cloud: dark blue overhead, a dull warm grey dome low down,
// brightest towards the busiest part of town, and a few dozen stars wherever the sky is clear.
uniform bool night_on = false;
// Clear sky overhead and at the horizon, away from the town's glow (linear, before exposure).
uniform vec3 night_zenith = vec3(0.0052, 0.0080, 0.0175);
uniform vec3 night_horizon = vec3(0.0140, 0.0165, 0.0245);
// The town's light scattered back down: a mix of old sodium and newer white LED.
uniform vec3 night_glow = vec3(0.0420, 0.0330, 0.0245);
// Which way the brightest part of town lies (x, z of a direction).
uniform vec2 night_glow_toward = vec2(0.55, -0.83);
// A cloud base lit from below by the streets, and its thicker, darker middle.
uniform vec3 night_cloud_base = vec3(0.0500, 0.0450, 0.0430);
uniform vec3 night_cloud_dark = vec3(0.0150, 0.0160, 0.0200);
// How bright the brightest star is; 0 for none.
uniform float night_stars = 1.0;

float night_hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

// The glow of the town in the air, by direction: strongest at the horizon, and stronger towards
// the busier side, but never even: it is the light of real streets, not a gradient.
float night_glow_at(vec3 eye) {
	float up = max(eye.y, 0.0);
	vec2 level_dir = eye.xz / max(length(eye.xz), 0.0001);
	float side = 0.55 + 0.45 * max(dot(level_dir, normalize(night_glow_toward)), 0.0);
	return side * exp(-up * 4.2);
}

vec3 night_clear(vec3 eye) {
	float up = max(eye.y, 0.0);
	vec3 colour = mix(night_horizon, night_zenith, smoothstep(0.0, 0.55, up));
	colour += night_glow * night_glow_at(eye);
	// Below the horizon: the dark land and its haze.
	return eye.y < 0.0 ? mix(colour, night_glow * 0.25, smoothstep(0.0, -0.08, eye.y)) : colour;
}

// Stars: one chance a cell on a sphere round the eye, at a random spot inside its cell, so they
// fall in no pattern. Only the few bright enough to show through the town's glow: very few
// low down, where the air is thickest and the glow strongest.
vec3 night_star_field(vec3 eye) {
	if (eye.y <= 0.02 || night_stars <= 0.0) return vec3(0.0);
	const float R = 260.0;
	vec3 p = eye * R;
	vec3 cell = floor(p);
	float pick = night_hash3(cell);
	if (pick < 0.9993) return vec3(0.0);
	vec3 spot = cell + 0.25 + 0.5 * vec3(night_hash3(cell + 7.1), night_hash3(cell + 3.7), night_hash3(cell + 9.3));
	vec3 star = normalize(spot);
	float off = acos(clamp(dot(eye, star), -1.0, 1.0));
	// About a pixel and a half across: a point, not a disc, softened so it does not crawl.
	float point = exp(-off * off / (0.00085 * 0.00085));
	// Most are faint, a handful bright: brightness falls steeply with the pick.
	float strength = pow((pick - 0.9993) / 0.0007, 6.0) * 0.85 + 0.15;
	float through = smoothstep(0.02, 0.35, eye.y) * (1.0 - 0.7 * night_glow_at(eye));
	float warm = night_hash3(cell + 1.9);
	vec3 tint = mix(vec3(0.80, 0.88, 1.0), vec3(1.0, 0.90, 0.78), warm);
	return tint * point * strength * through * night_stars;
}

// Low cloud at night: lit from below by the town, so a cloud is lighter than the clear sky beside
// it, its thin edges lighter than its thick middle, and the clouds over the town lighter still.
vec4 night_cloud(vec3 eye, float thick, float cover) {
	float glow = night_glow_at(eye);
	vec3 base = night_cloud_base * (0.35 + 0.65 * glow) * 1.6;
	return vec4(mix(base, night_cloud_dark, clamp(thick, 0.0, 1.0) * 0.55), cover);
}
// Dusk (-- --evening), on the clear sky only, before any cloud goes over it. The scattering
// model with the sun 3 degrees up gives one even slate colour all round, which read as a grey
// day turned down, not as the end of one. At real dusk the sky is still bright and warm low over
// where the sun went, deep blue overhead and on the far side, with a faint pink band low in the
// east above the earth's own shadow.
uniform float dusk_grade = 0.0;

vec3 night_dusk_grade(vec3 c, vec3 eye, vec3 sun) {
	if (dusk_grade <= 0.0) return c;
	float up = max(eye.y, 0.0);
	vec2 e = eye.xz / max(length(eye.xz), 0.0001);
	vec2 s = sun.xz / max(length(sun.xz), 0.0001);
	float toward = dot(e, s) * 0.5 + 0.5;
	float low = exp(-up * 5.0);
	vec3 grade = mix(vec3(0.78, 0.88, 1.16), vec3(1.55, 1.02, 0.70), low * toward * toward);
	grade += vec3(0.16, 0.04, 0.10) * exp(-up * 11.0) * (1.0 - toward) * (1.0 - toward);
	return c * mix(vec3(1.0), grade, dusk_grade);
}
// ==== END NIGHT ====

void sky() {
	if (LIGHT0_ENABLED) {
		float zenith_angle = clamp( dot(UP, normalize(LIGHT0_DIRECTION)), -1.0, 1.0 );
		float sun_energy = max(0.0, 0.757 * zenith_angle) * LIGHT0_ENERGY;
		float sun_fade = 1.0 - clamp(1.0 - exp(LIGHT0_DIRECTION.y), 0.0, 1.0);

		// Rayleigh coefficients.
		float rayleigh_coefficient = rayleigh - ( 1.0 * ( 1.0 - sun_fade ) );
		vec3 rayleigh_beta = rayleigh_coefficient * rayleigh_color.rgb * 0.0001;
		// mie coefficients from Preetham
		vec3 mie_beta = turbidity * mie * mie_color.rgb * 0.000434;

		// Optical length.
		float zenith = max(0.0, dot(UP, EYEDIR));
		float optical_mass = 1.0 / (zenith + 0.15 * pow(3.885 + 54.5 * zenith, -1.253));
		float rayleigh_scatter = rayleigh_zenith_size * optical_mass;
		float mie_scatter = mie_zenith_size * optical_mass;

		// Light extinction based on thickness of atmosphere.
		vec3 extinction = exp(-(rayleigh_beta * rayleigh_scatter + mie_beta * mie_scatter));

		// In scattering.
		float cos_theta = dot(EYEDIR, normalize(LIGHT0_DIRECTION));

		float rayleigh_phase = (3.0 / (16.0 * PI)) * (1.0 + pow(cos_theta * 0.5 + 0.5, 2.0));
		vec3 betaRTheta = rayleigh_beta * rayleigh_phase;

		float mie_phase = henyey_greenstein(cos_theta, mie_eccentricity);
		vec3 betaMTheta = mie_beta * mie_phase;

		vec3 Lin = pow(sun_energy * ((betaRTheta + betaMTheta) / (rayleigh_beta + mie_beta)) * (1.0 - extinction), vec3(1.5));
		// Hack from https://github.com/mrdoob/three.js/blob/master/examples/jsm/objects/Sky.js
		Lin *= mix(vec3(1.0), pow(sun_energy * ((betaRTheta + betaMTheta) / (rayleigh_beta + mie_beta)) * extinction, vec3(0.5)), clamp(pow(1.0 - zenith_angle, 5.0), 0.0, 1.0));

		// Hack in the ground color.
		Lin  *= mix(ground_color.rgb, vec3(1.0), smoothstep(-0.1, 0.1, dot(UP, EYEDIR)));

		// Solar disk and out-scattering.
		float sunAngularDiameterCos = cos(LIGHT0_SIZE * sun_disk_scale);
		float sunAngularDiameterCos2 = cos(LIGHT0_SIZE * sun_disk_scale * 0.5);
		float sundisk = smoothstep(sunAngularDiameterCos, sunAngularDiameterCos2, cos_theta);
		vec3 L0 = (sun_energy * extinction) * sundisk * LIGHT0_COLOR;

		vec3 color = Lin + L0;
		COLOR = pow(color, vec3(1.0 / (1.2 + (1.2 * sun_fade))));

		// Morning haze: paler low down, and the whole dome lifted to where an eye sees it.
		float day = smoothstep(0.02, 0.35, zenith_angle);
		float low = exp(-max(EYEDIR.y, 0.0) * 5.5);
		COLOR = mix(COLOR, vec3(dot(COLOR, vec3(0.2126, 0.7152, 0.0722))) * vec3(0.93, 1.0, 1.08), day * (0.04 + 0.38 * low));
		COLOR *= mix(vec3(1.0), clear_lift * mix(vec3(0.84, 1.0, 1.16), vec3(1.0), low), day);
		COLOR = night_dusk_grade(COLOR, EYEDIR, normalize(LIGHT0_DIRECTION));   // (NIGHT block: dusk only)

		// ---- Cloud, over the clear sky: worked out at half size, since it has no hard edge ----
		float up = EYEDIR.y;
		vec4 cloud = vec4(0.0);
		if (cloud_dome_on) {
			if (clouds && up > 0.0 && !AT_HALF_RES_PASS) {
				vec3 seen = textureLod(cloud_dome, EYEDIR.xz / (1.0 + up) * 0.5 + 0.5, 0.0).rgb;
				// Thin edges near the sun glow: light scattered forwards through them.
				vec3 lit = cloud_sunlit * LIGHT0_COLOR * clamp(sun_energy, 0.0, 1.4) * (1.0 + 0.35 * pow(max(cos_theta, 0.0), 8.0));
				cloud = vec4(mix(cloud_shaded * clamp(sun_energy, 0.2, 1.0), lit, mix(seen.r, seen.b, cloud_dusk)), seen.g);
			}
		} else if (clouds && up > 0.0) {
			if (AT_HALF_RES_PASS || AT_CUBEMAP_PASS) {
				vec3 sun = normalize(LIGHT0_DIRECTION);
				// Thin edges near the sun glow: light scattered forwards through them.
				vec3 lit = cloud_sunlit * LIGHT0_COLOR * clamp(sun_energy, 0.0, 1.4) * (1.0 + 0.5 * pow(max(cos_theta, 0.0), 8.0));
				cloud = cumulus(EYEDIR, sun, lit, cloud_shaded * clamp(sun_energy, 0.2, 1.0));
			} else {
				cloud = HALF_RES_COLOR;
			}
		}
		if (AT_HALF_RES_PASS) {
			COLOR = cloud.rgb;
			ALPHA = cloud.a;
		} else {
			// Air between here and a far cloud: it sinks into the sky's own colour towards the
			// horizon, which is also where the layer is too fine to draw.
			float clear_air = 1.0 - exp(-max(up, 0.0) * 8.0);
			COLOR = mix(COLOR, cloud.rgb, cloud.a * clear_air);
			COLOR *= exposure;
		}
	} else if (night_on) {
		// ==== NIGHT branch (night pass; see the NIGHT block above) ====
		float up = EYEDIR.y;
		vec4 cloud = vec4(0.0);
		if (clouds && up > 0.0) {
			if (cloud_dome_on) {
				if (!AT_HALF_RES_PASS) {
					// The same cloud as by day: only how much of the sky it hides (g), and how much
					// of a head stood in the sun (r), which at night is how thick it is.
					vec3 seen = textureLod(cloud_dome, EYEDIR.xz / (1.0 + up) * 0.5 + 0.5, 0.0).rgb;
					cloud = night_cloud(EYEDIR, seen.r, seen.g);
				}
			} else if (AT_HALF_RES_PASS || AT_CUBEMAP_PASS) {
				// The marched cloud, lit from straight below: its own shading turned over, so the
				// base is the lit part and the tops the dark part.
				vec4 marched = cumulus(EYEDIR, vec3(0.0, -1.0, 0.0), vec3(0.0), vec3(1.0));
				cloud = night_cloud(EYEDIR, 1.0 - dot(marched.rgb, vec3(0.3333)), marched.a);
			} else {
				cloud = HALF_RES_COLOR;
			}
		}
		if (AT_HALF_RES_PASS) {
			COLOR = cloud.rgb;
			ALPHA = cloud.a;
		} else {
			vec3 clear_sky = night_clear(EYEDIR);
			if (!AT_CUBEMAP_PASS) clear_sky += night_star_field(EYEDIR) * (1.0 - cloud.a);
			float clear_air = 1.0 - exp(-max(up, 0.0) * 8.0);
			COLOR = mix(clear_sky, cloud.rgb, cloud.a * clear_air) * exposure;
		}
	} else {
		// There is no sun and night is off.
		COLOR = vec3(0.0);
	}
}
