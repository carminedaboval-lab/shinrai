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
render_mode use_debanding;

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

// Five sizes of the same noise, each turned so no grid shows through.
float fbm(vec2 p) {
	float amount = 0.5;
	float sum = 0.0;
	for (int i = 0; i < 5; i++) {
		sum += amount * value_noise(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + vec2(17.3, 9.1);
		amount *= 0.5;
	}
	return sum;
}

// How much cloud there is at a point of the layer, 0..1.
float cloud_at(vec2 p) {
	// Bend the field first, so edges curl instead of following the noise's own blobs.
	vec2 bend = vec2(fbm(p * 0.5 + vec2(3.1, 0.0)), fbm(p * 0.5 + vec2(0.0, 7.7))) - 0.5;
	float body = fbm(p + bend * 0.55);
	// Small turrets eat into the edge, so a cloud ends in lumps and not in a soft smear.
	body -= (fbm(p * 4.0 + vec2(21.0, 13.0)) - 0.5) * 0.11;
	// Clouds gather in banks and leave clear stretches between them.
	float bank = value_noise(p * 0.23 + vec2(11.0, 5.0));
	float cover = cloud_cover + (bank - 0.5) * 0.25;
	return smoothstep(1.0 - cover, 1.0 - cover + 0.13, body);
}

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

		// ---- Cloud, over the clear sky ----
		float up = EYEDIR.y;
		if (clouds && up > 0.0) {
			// Where this line of sight meets the layer, in cloud-base heights. The 0.10
			// stands in for the curve of the earth: the layer meets the horizon about ten
			// base-heights away instead of at infinity.
			float reach = 1.0 / (up + 0.10);
			vec2 p = EYEDIR.xz * reach * cloud_scale + cloud_offset;
			float cloud = cloud_at(p);
			if (cloud > 0.001) {
				vec3 sun = normalize(LIGHT0_DIRECTION);
				vec2 sunward = sun.xz / max(length(sun.xz), 0.0001);
				// How much more cloud the light crossed to get here: the side of a cloud
				// away from the sun, and the middle of a thick one, are in its own shade.
				float crossed = cloud_at(p + sunward * 0.16);
				float core = smoothstep(0.45, 1.0, cloud);
				float light = clamp(0.30 + 0.70 * (1.0 - crossed), 0.0, 1.0) * mix(1.0, 0.70, core);
				// Thin edges near the sun glow: light scattered forwards through them.
				light += 0.35 * pow(max(cos_theta, 0.0), 6.0) * (1.0 - core);
				vec3 lit = cloud_sunlit * LIGHT0_COLOR * clamp(sun_energy, 0.0, 1.4);
				vec3 cloud_colour = mix(cloud_shaded * clamp(sun_energy, 0.2, 1.0), lit, clamp(light, 0.0, 1.2));
				// Air between here and a far cloud: it sinks into the sky's own colour
				// towards the horizon, which is also where the layer is too fine to draw.
				float clear_air = 1.0 - exp(-up * 9.0);
				COLOR = mix(COLOR, cloud_colour, cloud * 0.96 * clear_air);
			}
		}
		COLOR *= exposure;
	} else {
		// There is no sun: Map 1 has no night sky yet.
		COLOR = vec3(0.0);
	}
}
