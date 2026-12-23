shader_type spatial;
// Black Sun: a round hole in the air. A thin burning rim, brighter on one side, light winding in to it, and the dark it spreads
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, unshaded;
#include "fx_common.gdshaderinc"
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
uniform float power = 1.0;
uniform vec2 room = vec2(-99.0, 99.0);   // the floor and the ceiling it hangs between: what it spreads is gone before it meets them
varying float v_y;
const float R = 0.3;          // the hole, as a share of the sheet's half

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz; float w = length(MODEL_MATRIX[0].xyz);
	v_y = c.y + w * dot(vec3(INV_VIEW_MATRIX[0].y, INV_VIEW_MATRIX[1].y, INV_VIEW_MATRIX[2].y), VERTEX);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * w, INV_VIEW_MATRIX[1] * w, INV_VIEW_MATRIX[2] * w, vec4(c, 1.0));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q); float ang = atan(q.y, q.x) / TAU;
	float e = r / R;
	float turn = ang + 0.42 / max(e, 0.7) + TIME * 0.09;                          // it winds as it falls in
	vec3 n = textureLod(flow, vec2(turn * 3.0, r * 0.45 + TIME * 0.3), 1.0).rgb;
	vec3 m = textureLod(flow, vec2(turn * 8.0 + 0.4, r * 0.8 + TIME * 0.65), 1.0).rgb;
	float side = 0.5 + 0.5 * sin((ang + TIME * 0.05) * TAU);
	float far = max(e - 1.0, 0.0);
	float free = smoothstep(room.y, room.y - 0.55, v_y) * smoothstep(room.x, room.x + 0.4, v_y);
	float sheet = smoothstep(1.0, 0.62, r) * free;
	float cor = exp(-far * 1.25) * smoothstep(0.98, 1.05, e) * sheet;
	float rim = exp(-pow((e - 1.02) / (0.03 + 0.03 * side), 2.0));
	float h = rim * (0.3 + 0.6 * side + 0.25 * m.r) + cor * (0.1 + 0.95 * n.r * n.r * m.r + 0.45 * m.g * n.r) * (0.6 + 0.5 * side);
	float dark = smoothstep(1.05, 0.98, e) + exp(-far * 0.5) * step(1.0, e) * pow(smoothstep(1.0, 0.2, r), 1.6) * 0.85 * free;
	ALPHA = clamp(dark, 0.0, 1.0) * power;
	ALBEDO = ramp(clamp(h, 0.0, 1.0)) * power;
}
