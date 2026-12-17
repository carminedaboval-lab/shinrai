shader_type spatial;
// Cars (map1_prop_vehicle.gd): paint under clear lacquer, and the dust a car gathers standing
// for weeks in an empty street: thick on what faces up, thin on what stands, road dirt low down.
#include "res://scripts/map1/map1_prop.gdshaderinc"

instance uniform vec3 paint : source_color = vec3(0.8, 0.8, 0.79);
instance uniform float dust = 0.5;
instance uniform float plate_number = 0.0;
// 0 off; 1 left with its lamps on (sidelights, the light guides, tail lamps); 2 hazards going.
instance uniform float lamps = 0.0;

varying vec3 up;

void vertex() {
	kind = kind_of(COLOR.a);
	here = VERTEX;
	up = NORMAL;
}

void fragment() {
	vec3 colour = as_light(COLOR.rgb);
	vec3 s = stuff(kind);
	float coat = 0.0;
	float broad = soft(here * 2.3 + plate_number * 3.1);
	float fine = soft(here * 19.0);
	if (kind == 1) {
		colour = paint * COLOR.r;
		coat = 0.85;
	}
	if (kind == 10) {
		// Sixteen plates on the print sheet, four across.
		float which = floor(mod(plate_number, 16.0));
		vec2 cell = vec2(mod(which, 4.0), floor(which / 4.0));
		colour = textureGrad(prints, vec2(0.0, 1536.0 / 2048.0) + (cell + UV) * vec2(256.0, 128.0) / 2048.0, dFdx(UV) * 0.125, dFdy(UV) * 0.0625).rgb;
	}
	float level = clamp(normalize(up).y, 0.0, 1.0);
	float layer = dust * (0.10 + 0.62 * level * level) * (0.55 + 0.6 * broad) * (0.75 + 0.4 * fine);
	float low = dust * (1.0 - smoothstep(0.18, 0.62 + 0.18 * broad, here.y)) * (kind == 2 || kind == 7 ? 0.22 : 0.42);
	if (kind == 5 || kind == 6) layer *= 0.5;
	float all = clamp(layer + low, 0.0, 0.85);
	// The lamps of a car left on. Which lens is which is told by its colour as cut: the white
	// light guide and the projector in front, the red of the tail lamps, the clear part of the
	// cluster behind (where the indicator is), the amber of a truck's side lamps.
	vec3 glow = vec3(0.0);
	if (lamps > 0.5) {
		vec3 raw = COLOR.rgb;
		bool white_guide = kind == 17 && raw.r > 0.9 && raw.b > 0.9 && here.x > 0.0 && here.y > 0.4;
		// (Above the wheels and behind: the calipers are red too and are no lamp.)
		bool red = (kind == 6 || kind == 17) && raw.r > 0.3 && raw.g < 0.08 && here.y > 0.5 && here.x < 0.0;
		bool clear_back = kind == 6 && raw.r > 0.5 && raw.r < 0.6 && here.x < 0.0;
		bool amber = kind == 6 && raw.r > 0.6 && raw.g > 0.2 && raw.g < 0.35;
		bool projector = kind == 5 && raw.r > 0.28 && raw.r < 0.32 && here.x > 0.0 && here.y < 1.3;
		float lit_by = 0.35 + 0.65 * after_dark;
		if (lamps < 1.5) {
			if (white_guide) glow = vec3(1.0, 0.97, 0.92) * 6.0 * lit_by;
			if (projector) glow = vec3(1.0, 0.95, 0.86) * 9.0 * lit_by;
			if (red) glow = vec3(0.9, 0.03, 0.02) * 2.4 * lit_by;
		} else {
			// Hazards: on a little over half of each beat, 85 a minute, with the bulb's soft rise.
			float beat = fract(TIME * 1.42 + plate_number * 0.137);
			float on = smoothstep(0.0, 0.06, beat) * (1.0 - smoothstep(0.52, 0.6, beat));
			vec3 orange = vec3(1.0, 0.42, 0.05) * 7.0 * lit_by * on;
			if (white_guide || clear_back || amber) glow = orange;
			if (red) glow = vec3(0.9, 0.03, 0.02) * 0.9 * lit_by;
		}
		if (dot(glow, glow) > 0.0) all *= 0.3;
	}
	ALBEDO = mix(colour, vec3(0.235, 0.215, 0.185), all);
	ROUGHNESS = mix(s.x, 0.95, clamp(all * 1.5, 0.0, 1.0));
	METALLIC = s.y * (1.0 - all);
	SPECULAR = s.z;
	CLEARCOAT = coat * (1.0 - clamp(all * 1.7, 0.0, 1.0));
	CLEARCOAT_ROUGHNESS = 0.06;
	EMISSION = glow;
}
