shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Creatures and pieces mark their pixels with 1: a line may win over the soil, never over them.
stencil_mode read, compare_not_equal, 1;
// Lines that lie on the ground. Pulled a little towards the camera, so bumps,
// tufts and the lip of a slope cannot swallow them.
uniform vec3 tint = vec3(1.0);
uniform float strength = 1.0;
uniform float lift = 0.42;
void vertex() {
	vec4 eye = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 near = PROJECTION_MATRIX * vec4(eye.xyz * (1.0 - lift / max(length(eye.xyz), 1.0)), 1.0);
	POSITION = PROJECTION_MATRIX * eye;
	POSITION.z = near.z / near.w * POSITION.w;
}
void fragment() {
	// UV.y runs across the line; both rims are softened by a pixel.
	float across = min(UV.y, 1.0 - UV.y);
	ALBEDO = tint;
	ALPHA = strength * smoothstep(0.0, fwidth(UV.y) * 1.2, across);
}
