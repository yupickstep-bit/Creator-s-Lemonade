shader_type spatial;
// a searing lance of light from the node's origin along its Y (its length is the lance's): while it is being aimed a hair-thin line
// with light running down it, when it fires a white core in its element's sheath
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, unshaded, world_vertex_coords;
#include "fx_common.gdshaderinc"
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
uniform float fire = 0.0;    // 0 being aimed, 1 firing
uniform float power = 1.0;   // how strong it is now
uniform float width = 0.3;
varying vec2 q;

void vertex() {
	vec3 d = MODEL_MATRIX[1].xyz; float L = max(length(d), 0.001); d /= L;
	vec3 p = MODEL_MATRIX[3].xyz + d * L * UV.y;
	vec3 to = CAMERA_POSITION_WORLD - p;
	vec3 s = cross(d, to); float k = length(s);
	s = k > 0.0001 ? s / k : vec3(1.0, 0.0, 0.0);
	q = vec2(UV.x * 2.0 - 1.0, UV.y * L);
	VERTEX = p + s * q.x * width * mix(0.4, 1.0, fire);
	NORMAL = normalize(to);
}

void fragment() {
	float n = texture(flow, vec2(q.x * 0.22 + 0.1, q.y * 0.22 - TIME * 2.6)).g;
	float c = texture(flow, vec2(q.x * 0.3 + 0.6, q.y * 0.12 - TIME * 1.7)).r;
	float x = abs(q.x + (c - 0.5) * 0.16 * fire);
	float shot = exp(-pow(x / 0.17, 2.0)) * 1.15 + exp(-x * 3.4) * (0.35 + 0.65 * n) * smoothstep(1.0, 0.6, x);
	float runs = fract(q.y * 0.45 - TIME * 2.2);
	float aim = exp(-pow(x / 0.14, 2.0)) * (0.32 + 0.75 * pow(runs, 6.0));
	float h = mix(aim, shot, fire) * power * smoothstep(0.0, 0.12, q.y) * smoothstep(0.08, 0.5, -VERTEX.z);
	ALPHA = clamp(h, 0.0, 1.0) * mix(0.1, 0.3, fire);
	ALBEDO = ramp(clamp(h, 0.0, 1.15));
}
