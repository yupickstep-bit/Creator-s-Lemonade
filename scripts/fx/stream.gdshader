shader_type spatial;
// the body of a breath: one rolling jet from a mouth along the node's Y (its length is the jet's), narrow where it leaves, torn and
// wide where it ends. Puffs (AttackFx "breath" plays) break up its edges and carry it when it comes straight at you
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, unshaded, world_vertex_coords;
#include "fx_common.gdshaderinc"
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
uniform vec3 body : source_color = vec3(0.3);
uniform float width = 0.8;    // half its width at the far end, metres
uniform float warmth = 1.0;   // how much of it burns, how much is only mist
uniform float front = 1.0;    // how far it has got
uniform float back = 0.0;     // how far it has left the mouth again
varying vec2 q;
varying float v_L;

void vertex() {
	vec3 d = MODEL_MATRIX[1].xyz; float L = max(length(d), 0.001); d /= L;
	vec3 p = MODEL_MATRIX[3].xyz + d * L * UV.y;
	vec3 to = CAMERA_POSITION_WORLD - p;
	vec3 s = cross(d, to); float k = length(s);
	s = k > 0.0001 ? s / k : vec3(1.0, 0.0, 0.0);
	q = vec2(UV.x * 2.0 - 1.0, UV.y); v_L = L;
	VERTEX = p + s * q.x * width * mix(0.1, 1.0, pow(UV.y, 0.75)) * 1.35;
	NORMAL = normalize(to);
}

void fragment() {
	float t = q.y; float y = t * v_L; float w = width * mix(0.1, 1.0, pow(max(t, 0.001), 0.75));
	vec3 a = texture(flow, vec2(q.x * w * 0.42 + 0.2, y * 0.16 - TIME * 1.55)).rgb;
	vec3 b = texture(flow, vec2(q.x * w * 0.95 - 0.3, y * 0.42 - TIME * 3.1)).rgb;
	float x = abs(q.x * 1.35 + (a.r - 0.5) * (0.5 + 0.7 * t));
	float n = a.r * 0.6 + b.r * 0.4;
	float ends = smoothstep(front, front - 0.16, t) * smoothstep(back - 0.02, back + 0.1, t) * smoothstep(1.0, 0.62, t);
	float mass = smoothstep(1.0, 0.25, x + (0.55 - n) * (0.7 + 0.7 * t)) * ends;
	float hot = mass * mix(1.15, 0.4, smoothstep(0.05, 0.85, t)) * (0.5 + 0.55 * b.g + 0.35 * n) * smoothstep(1.05, 0.0, x * 0.8);
	hot += exp(-x * x * 7.0) * smoothstep(0.5, 0.0, t) * ends * 0.5;
	float near = smoothstep(0.15, 0.9, -VERTEX.z);
	ALPHA = clamp(mass * mix(0.55, 0.75, smoothstep(0.3, 0.9, t)), 0.0, 1.0) * near;
	ALBEDO = (ramp(clamp(hot * mix(0.45, 1.0, warmth), 0.0, 1.1)) + body * 0.22 * mass * mix(1.0, 0.35, warmth)) * near;
}
