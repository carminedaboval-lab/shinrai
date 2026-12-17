// What a street prop's vertex says it is made of (the list in map1_prop_kit.gd), shared by the
// props' shader and the cars'. The colour is as seen; the mark is in its alpha, eight steps a kind.

uniform sampler2D prints : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float after_dark = 0.0;

varying flat int kind;
varying vec3 here;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float soft(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

vec3 as_light(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

int kind_of(float alpha) {
	return int(floor(alpha * 255.0 / 8.0));
}

// rough, metal, shine for each kind.
vec3 stuff(int k) {
	if (k == 0) return vec3(0.88, 0.0, 0.35);
	if (k == 1) return vec3(0.38, 0.0, 0.5);
	if (k == 2) return vec3(0.82, 0.0, 0.35);
	if (k == 3) return vec3(0.06, 1.0, 0.5);
	if (k == 4) return vec3(0.46, 0.75, 0.5);
	if (k == 5) return vec3(0.05, 0.0, 0.6);
	if (k == 6) return vec3(0.07, 0.15, 0.7);
	if (k == 7) return vec3(0.58, 0.0, 0.45);
	if (k == 8) return vec3(0.40, 0.0, 0.5);
	if (k == 9) return vec3(0.62, 0.0, 0.4);
	if (k == 10) return vec3(0.42, 0.0, 0.5);
	if (k == 11) return vec3(0.96, 0.0, 0.2);
	if (k == 12) return vec3(0.90, 0.0, 0.3);
	if (k == 13) return vec3(0.80, 0.0, 0.35);
	if (k == 14) return vec3(0.93, 0.0, 0.35);
	if (k == 15) return vec3(0.62, 0.0, 0.4);
	if (k == 16) return vec3(0.86, 0.0, 0.35);
	if (k == 17) return vec3(0.30, 0.0, 0.5);
	if (k == 18) return vec3(0.35, 0.0, 0.5);
	if (k == 20) return vec3(0.25, 0.0, 0.5);
	return vec3(0.80, 0.25, 0.4);
}
