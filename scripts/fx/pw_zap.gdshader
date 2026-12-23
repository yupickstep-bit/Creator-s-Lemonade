shader_type spatial;
// a stroke of lightning along the node's Y, from its middle to its tip, always turned to you (PowerLooks.zap)
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, unshaded, world_vertex_coords;
#include "fx_common.gdshaderinc"
uniform sampler2D bolts : repeat_disable, filter_linear_mipmap;   // eight strips of lightning (in its blue)
uniform float width = 0.4;    // how far it strays to each side, metres
uniform float power = 1.0;
uniform float seed = 0.0;
varying vec2 q;

void vertex() {
	vec3 d = MODEL_MATRIX[1].xyz;
	vec3 p = MODEL_MATRIX[3].xyz + d * UV.y;
	vec3 to = CAMERA_POSITION_WORLD - p;
	vec3 s = cross(d, to);
	q = vec2(UV.x * 2.0 - 1.0, UV.y);
	VERTEX = p + s / max(length(s), 0.0001) * q.x * width * (0.3 + 0.7 * sqrt(max(sin(PI * UV.y), 0.0)));   // it runs to a point at both ends
	NORMAL = normalize(to);
}

void fragment() {
	float row = floor(hash1(floor(TIME * 16.0) + seed) * 8.0);
	vec2 u = vec2(q.y, (clamp(q.x * 0.5 + 0.5, 0.02, 0.98) + row) / 8.0);
	float h = texture(bolts, u).b * 1.05 + textureLod(bolts, u, 3.0).b * 0.6 + exp(-q.x * q.x * 9.0) * 0.08 * smoothstep(1.0, 0.7, abs(q.x));
	h *= power * smoothstep(0.15, 0.7, -VERTEX.z) * smoothstep(0.0, 0.08, q.y) * smoothstep(1.0, 0.94, q.y);
	ALPHA = clamp(h, 0.0, 1.0) * 0.3;
	ALBEDO = ramp(clamp(h, 0.0, 1.15));
}
