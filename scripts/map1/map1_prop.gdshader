shader_type spatial;
// Every street prop that is not a car (map1_prop_street.gd and the rest): one material, so that
// a whole cell of them is one thing to draw.
#include "res://scripts/map1/map1_prop.gdshaderinc"

void vertex() {
	kind = kind_of(COLOR.a);
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 colour = as_light(COLOR.rgb);
	vec3 s = stuff(kind);
	float broad = soft(here * 3.1);
	float fine = soft(here * 27.0);
	float worn = 0.86 + 0.16 * broad + 0.08 * fine;
	vec3 glow = vec3(0.0);
	if (kind == 9 || kind == 18) colour *= texture(prints, UV).rgb;
	if (kind == 8 || kind == 18) glow = colour * (0.10 + after_dark * 3.2);
	if (kind == 20) {
		// A works lamp on its own battery, each on its own beat: a quick flash a little under once a
		// second. By day the lens is only seen to flash; after dark it lights what is round it.
		// (Its beat is in the lamp's own UV, set when it was hung, so a lens is one lamp.)
		float beat = fract(TIME * 0.92 + UV.x * 7.0);
		float on = smoothstep(0.0, 0.03, beat) * (1.0 - smoothstep(0.16, 0.30, beat));
		glow = colour * on * (1.6 + after_dark * 9.0);
		colour *= 0.55 + 0.45 * on;
	}
	if (kind == 19) {
		float rust = smoothstep(0.42, 0.70, broad * 0.6 + fine * 0.5);
		colour = mix(colour, vec3(0.17, 0.075, 0.035) * (0.7 + 0.5 * fine), rust);
		s.y *= 1.0 - rust;
	}
	if (kind == 14 || kind == 16) worn = 0.74 + 0.30 * broad + 0.14 * fine;
	if (kind == 3 || kind == 5) worn = 1.0;
	float lie = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
	float dust = (0.05 + 0.20 * lie * lie) * (0.4 + broad);
	if (kind == 15 || kind == 11) dust *= 0.4;
	ALBEDO = mix(colour * worn, vec3(0.235, 0.215, 0.185), dust);
	ROUGHNESS = clamp(s.x + 0.12 * (fine - 0.5) + dust * 0.6, 0.04, 1.0);
	METALLIC = s.y * (1.0 - dust);
	SPECULAR = s.z;
	EMISSION = glow;
}
