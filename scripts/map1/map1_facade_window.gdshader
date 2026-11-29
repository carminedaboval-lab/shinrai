shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// The solid parts of a stand-in building's window (map1_facades.gd): the sash frame and sill,
// the dark of the room behind the glass, and a pair of curtains. One mesh, drawn thousands of
// times; what differs from window to window rides in the instance's custom data:
//   rgb  the colour of this building's sash (anodised silver, bronze, white, black)
//   a    how far the curtains are drawn back: 0 shut, 1 gone
// A vertex says which part it is in its colour's alpha: under 0.5 is sash, the rest is drawn in
// the vertex colour as it stands. A curtain's free edge carries in its UV which way it slides
// (x, +1 or -1) and how far it can go (y, metres).

varying vec3 sash_colour;

void vertex() {
	sash_colour = INSTANCE_CUSTOM.rgb;
	VERTEX.x += UV.x * UV.y * INSTANCE_CUSTOM.a;
}

void fragment() {
	if (COLOR.a < 0.5) {
		// Anodised or painted aluminium: smooth, a soft highlight, never chrome.
		ALBEDO = sash_colour;
		ROUGHNESS = 0.42;
	} else {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.92;
	}
	METALLIC = 0.0;
	SPECULAR = 0.5;
}
