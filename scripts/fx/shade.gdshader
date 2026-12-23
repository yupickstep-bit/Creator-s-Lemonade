shader_type spatial;
// A body made of smoke or of light: your shadow, the shape a roll leaves behind, a ghost wolf (scripts/power_shade.gd paints them)
render_mode blend_premul_alpha, depth_draw_always, cull_back, unshaded, shadows_disabled, fog_disabled, world_vertex_coords;
#include "res://scripts/fx/shade.gdshaderinc"

void fragment() {
	if (worn_over == 1) { discard; }
	vec3 out_n = normalize(NORMAL); float light = 1.0;
	if (fur > 0.0) {
		vec2 h = (texture(hairs, UV).rg * 2.0 - 1.0) * fur * 1.2;
		out_n = normalize(out_n + TANGENT * h.x + BINORMAL * h.y);
		light = mix(1.0, sqrt(dot(texture(coat, UV).rgb, vec3(3.6, 7.2, 1.2))), fur);   // (1 for a middling grey coat)
	}
	float up = (INV_VIEW_MATRIX * vec4(out_n, 0.0)).y;
	float f = 1.0 - clamp(dot(out_n, normalize(VIEW)), 0.0, 1.0);   // 0 where it faces you .. 1 at its edge
	float n = clouds();
	float a = mix(hide.x, hide.y, smoothstep(thin.x, thin.y, f + (n - 0.5) * 0.9)) * here(n, -VERTEX.z);
	float w = smoothstep(0.2, 0.62, f) * smoothstep(1.0, 0.62, f + n * 0.12) * (0.3 + 1.4 * n);   // (a soft light inside its outline, never a line round it)
	float l = legs(n);
	ALBEDO = (core * lit * light * (1.0 + day * up) * a + rim * mix(1.0, lit, 0.3) * (w + veins * smoothstep(0.52, 0.8, n) * (1.0 - f)) * smoothstep(0.0, 0.12, a)) * l;
	ALPHA = a * l;
}
