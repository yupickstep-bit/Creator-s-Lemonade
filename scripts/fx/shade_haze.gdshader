shader_type spatial;
// The haze round a smoke body: the same shape a little wider, drawn before it, so that its outline is torn and drifts upward
render_mode blend_premul_alpha, depth_draw_never, cull_back, unshaded, shadows_disabled, fog_disabled, world_vertex_coords;
#include "res://scripts/fx/shade.gdshaderinc"

void fragment() {
	if (worn_over == 1) { discard; }
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float n = clouds();
	float a = pow(1.0 - f, 1.2) * smoothstep(0.4, 0.78, n) * hide.x * 0.75 * here(n, -VERTEX.z) * legs(n) * smoothstep(0.7, 2.0, -VERTEX.z);   // (close to your eye you would see its corners)
	ALBEDO = core * lit * a + rim * a * 0.12;
	ALPHA = a;
}
