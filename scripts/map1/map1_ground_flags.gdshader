shader_type spatial;
// A square's paving laid as flags (map1_open_ground.gd puts it on the plazas' paving, which
// carries world metres in its UV): 600 x 300 precast concrete flags in courses along the road,
// each course broken half a flag from the last, as they are laid. Each flag is from its batch:
// a shade lighter or darker, now and then one replaced in a newer, paler mix. The joints are
// sand-filled and hold dirt; far off, where a joint is thinner than a pixel, only the faint
// darkening they give the whole stays. The concrete itself is the photograph the forecourts use.
#include "res://scripts/map1/map1_green_noise.gdshaderinc"

uniform sampler2D surface_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_orm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float sample_metres = 1.35;
uniform vec3 color_gain = vec3(1.17, 1.08, 0.96);
uniform vec2 flag = vec2(0.60, 0.30);

void fragment() {
	vec2 at = UV;
	vec3 grain = texture(surface_color, at / sample_metres).rgb * color_gain;
	vec3 orm = texture(surface_orm, at / sample_metres).rgb;
	float pixel = max(length(dFdx(at)), length(dFdy(at)));
	float course = at.y / flag.y;
	float row = floor(course);
	float across = at.x / flag.x + mod(row, 2.0) * 0.5;
	vec2 id = vec2(floor(across), row);
	vec2 f = fract(vec2(across, course));
	vec2 edge = min(f, 1.0 - f) * flag;
	float own = green_hash(id + 5.0);
	float batch = green_noise(at / 9.0 + 3.0);
	float tone = mix(0.92, 1.06, own) * mix(0.94, 1.04, batch);
	if (green_hash(id + 17.0) > 0.975) tone *= 1.10;
	float cloud = green_noise(at * 0.31) * 0.6 + green_noise(at * 1.3 + 7.0) * 0.4;
	vec3 colour = grain * tone;
	// Grime where feet do not go and water sits: broad and soft.
	colour *= mix(1.0, 0.80, smoothstep(0.52, 0.78, cloud));
	// The joint: 4 mm of sand gone dark, its arris a little worn.
	float joint = 1.0 - smoothstep(0.0018, 0.0042 + pixel * 0.6, min(edge.x, edge.y));
	float seen = 1.0 - smoothstep(0.012, 0.05, pixel);
	colour = mix(colour, vec3(0.075, 0.070, 0.058) * mix(0.8, 1.2, cloud), joint * 0.75 * seen);
	colour *= 1.0 - 0.05 * (1.0 - seen);
	ALBEDO = colour;
	ROUGHNESS = clamp(0.45 + 0.5 * orm.g + 0.1 * joint, 0.6, 0.98);
	AO = mix(1.0, orm.r, 0.35);
	// A flag a hair proud of the next shows its edge in a low sun.
	vec2 tilt = (green_hash2(id + 31.0) - 0.5) * 0.04;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz);
}
