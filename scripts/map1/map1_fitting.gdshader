shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// The small things fixed to the stand-in buildings (map1_facade_fittings.gd): air-con units,
// pipes, vents, meters, tanks. The instance colour is the paint. custom.x is what it is made of:
// 0 painted sheet or plastic, 1 galvanised or stainless steel, 2 concrete, 3 dark glass.
// custom.y is how long it has been out there, 0 to 1: grime settles on what faces up and
// gathers towards the bottom, in soft patches.

// custom.z (round 2) is a lamp's lens: 0 none, up to 1 a warm lamp that bright, 2 a cool one.
// It shines only at dusk (`after_dark`, set by the map).

uniform sampler2D tone : filter_linear_mipmap, repeat_enable;
uniform float after_dark = 0.0;

varying flat vec3 made;
varying vec3 here;
varying vec3 facing;

void vertex() {
	made = INSTANCE_CUSTOM.xyz;
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 plane = abs(facing.y) > 0.6 ? here.xz : vec2(here.x + here.z, here.y);
	float worn = dot(texture(tone, plane / 1.9).rgb, vec3(0.3333)) / 0.49;
	float dirt = made.y * clamp(1.5 - worn, 0.1, 1.0) * mix(0.35, 0.65, clamp(facing.y, 0.0, 1.0));
	vec3 colour = COLOR.rgb * clamp(1.0 + 0.16 * (worn - 1.0), 0.88, 1.08);
	ALBEDO = mix(colour, colour * vec3(0.46, 0.42, 0.36), dirt);
	int what = int(made.x + 0.5);
	ROUGHNESS = mix(what == 1 ? 0.42 : (what == 2 ? 0.92 : (what == 3 ? 0.10 : 0.56)), 0.9, dirt);
	METALLIC = what == 1 ? 0.55 * (1.0 - dirt) : 0.0;
	SPECULAR = 0.5;
	if (made.z > 0.0 && after_dark > 0.0) {
		vec3 hue = made.z > 1.5 ? vec3(0.80, 0.90, 1.0) : vec3(1.0, 0.80, 0.55);
		EMISSION = hue * min(made.z, 1.0) * after_dark * 6.0;
	}
}
