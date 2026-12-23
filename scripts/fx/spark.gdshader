shader_type spatial;
// sparks, embers, drops and chips of ice: a hot streak drawn along the way it flies (the particle's own Y)
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, unshaded, world_vertex_coords;
#include "fx_common.gdshaderinc"
uniform float len = 6.0;      // how many times longer than wide
uniform float solid = 0.0;    // 1: a drop or a chip that hides what is behind it; 0: only light
uniform vec3 body : source_color = vec3(0.4);
varying vec2 q;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float w = length(MODEL_MATRIX[0].xyz);
	vec3 d = normalize(MODEL_MATRIX[1].xyz);
	vec3 to = normalize(CAMERA_POSITION_WORLD - c);
	vec3 s = cross(d, to); float k = length(s);
	s = k > 0.01 ? s / k : normalize(cross(vec3(0.0, 1.0, 0.0), to));
	q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	VERTEX = c + (s * q.x + cross(to, s) * q.y * (1.0 + (len - 1.0) * k)) * w * 0.5;
	NORMAL = to;
}

void fragment() {
	float y = 0.5 - q.y * 0.5;                                     // 0 the head, 1 the end
	float w = mix(1.0, 0.25, y);
	float h = clamp(1.0 - abs(q.x) / w, 0.0, 1.0) * smoothstep(1.0, 0.75, abs(q.y));
	float l = COLOR.a;                                             // its life ahead: it cools as it dies
	ALPHA = smoothstep(0.0, 0.5, h) * l * solid;
	ALBEDO = ramp(h * (0.35 + 0.65 * l)) * smoothstep(0.0, 0.25, l) * COLOR.rgb + body * ALPHA;
}
