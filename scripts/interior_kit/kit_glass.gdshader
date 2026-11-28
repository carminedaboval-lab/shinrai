shader_type spatial;
render_mode blend_premul_alpha, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// A pane of clear float glass in a sealed double unit, for every kit window.
//
// The pane used to be a pale blue-green colour at 24 % opacity, drawn on both sides of a box:
// four layers of tint between the eye and the room, so a window read as a flat turquoise card.
// Glass has almost no colour of its own. What a window looks like from the street is two things
// added together: the room behind it, a little darker, and a mirror image of the street and sky
// in front of it — faint when looked at square on, strong when looked along.
//
// So this pane is nearly black, takes away only `head_on_loss` of what is behind it, and leaves
// the mirror image to the renderer's own reflection (sky, reflection probes), which already
// follows the angle. Premultiplied blending is what lets the reflection stay at full strength
// on a pane that is otherwise four-fifths clear. One face is drawn per side (cull_back).

// The faint green of the glass body, seen only where nothing is reflected or shows through.
uniform vec3 body : source_color = vec3(0.030, 0.045, 0.040);
// How much of the room a pane takes away when looked at square on (two sheets and a coating).
uniform float head_on_loss : hint_range(0.0, 1.0) = 0.22;
// Mirror strength square on. 0.9 is about 13 % — the four faces of a double unit together.
uniform float mirror : hint_range(0.0, 1.0) = 0.9;

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	// Looked along, a pane stops showing the room at all and shows only the reflection.
	float glance = pow(1.0 - facing, 5.0);
	ALBEDO = body;
	ROUGHNESS = 0.03;
	METALLIC = 0.0;
	SPECULAR = mirror;
	ALPHA = clamp(head_on_loss + (1.0 - head_on_loss) * glance, 0.0, 1.0);
	PREMUL_ALPHA_FACTOR = 1.0;
}
