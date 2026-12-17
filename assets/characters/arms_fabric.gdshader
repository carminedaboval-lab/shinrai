shader_type spatial;
// First-person sleeve cloth (2026-12-16, owner: the left arm "looks plasticky").
// The source sleeve texture is a scanned atlas with the scan's own light baked in: thin white
// glints run along every fold, and its roughness map goes down to 0.25, so the cloth shone like
// vinyl. Here the baked glints, where a texel is well above the local brightness of the cloth
// around it (a blurrier mip of the same texture), lose most of their excess; the folds' own shadow
// and the weave below that line stay, and the cloth gets what woven
// fabric does: a high roughness, a low reflectance and a soft sheen at grazing angles where
// the loose fibres catch the light. Nothing is painted on: every tone comes from the texture and
// the mesh's normals.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float normal_depth = 0.9;
// Mip level of the local average (2048 atlas: 5 = 64 px cells, inside one atlas island).
uniform float glint_blur_mip = 5.0;
// How far above the local average a texel may be before it counts as a baked glint.
uniform float glint_headroom = 1.3;
// What is left of a glint above that line (0 = cut flat, 1 = as scanned).
uniform float glint_keep = 0.3;
uniform float rough_low = 0.80;
uniform float rough_high = 0.96;
uniform float reflectance = 0.28;
uniform float sheen = 0.3;
uniform float sheen_tint = 0.55;

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	vec3 local_avg = textureLod(albedo_tex, UV, glint_blur_mip).rgb;
	float l = luma(base);
	float cap = luma(local_avg) * glint_headroom + 0.004;
	// Well above its surroundings a texel is the scan's highlight, not the cloth's colour: most of
	// the excess goes; the cloth's own light and dark weave below the line is untouched.
	base *= l > cap ? (cap + (l - cap) * glint_keep) / max(l, 0.0001) : 1.0;
	ALBEDO = base;
	float r = texture(rough_tex, UV).g;
	ROUGHNESS = mix(rough_low, rough_high, r);
	METALLIC = 0.0;
	SPECULAR = reflectance;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	RIM = sheen;
	RIM_TINT = sheen_tint;
}
