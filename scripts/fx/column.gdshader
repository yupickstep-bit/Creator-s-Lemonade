shader_type spatial;
// something that stands on the ground and faces you: light or void rushing upward out of a circle, or lightning coming down
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, unshaded, world_vertex_coords;
#include "fx_common.gdshaderinc"
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
uniform sampler2D bolts : repeat_disable, filter_linear_mipmap;
uniform int kind = 0;        // 0 rising, 1 lightning
uniform float wide = 0.3;    // half its width, as a share of its height
varying vec2 q;
varying flat float v_t;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float H = length(MODEL_MATRIX[0].xyz);
	vec3 to = CAMERA_POSITION_WORLD - c; to.y = 0.0;
	vec3 s = normalize(vec3(to.z, 0.0, -to.x) + vec3(0.00001, 0.0, 0.0));
	q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	v_t = INSTANCE_CUSTOM.y;
	VERTEX = c + s * q.x * H * wide + vec3(0.0, q.y * H, 0.0);
	NORMAL = normalize(to);
}

void fragment() {
	float h = 0.0; float cov = 0.0;
	if (kind == 0) {
		float up = 1.0 - pow(1.0 - v_t, 2.5);                                     // it shoots up, then thins from below
		float w = mix(0.75, 0.35, q.y) * (1.0 - 0.6 * v_t);
		float n = texture(flow, vec2(q.x * 0.35 + 0.2, q.y * 0.45 - TIME * 1.9)).g * 0.6 + texture(flow, vec2(q.x * 0.6, q.y * 0.3 - TIME * 1.2)).r * 0.4;
		float x = abs(q.x + (n - 0.5) * 0.35) / w;
		float tall = smoothstep(up, up - 0.55, q.y) * smoothstep(v_t * 1.4 - 0.75, v_t * 1.4 - 0.1, q.y + 0.25);
		h = (exp(-x * x * 3.5) * (0.35 + 0.9 * n) + exp(-x * x * 40.0) * 0.5) * tall * (1.0 - v_t * v_t);
		cov = clamp(h, 0.0, 1.0) * 0.35;
	} else {
		float beat = floor(TIME * 24.0);
		float row = floor(hash1(beat) * 8.0);
		vec2 uv = vec2(1.0 - q.y, (clamp(q.x * 0.5 + 0.5, 0.02, 0.98) + row) / 8.0);
		h = texture(bolts, uv).b * 1.3 + exp(-abs(q.x) * 7.0) * 0.18;
		h *= (1.0 - v_t) * (0.6 + 0.6 * hash1(beat + 3.3));
		cov = clamp(h, 0.0, 1.0) * 0.3;
	}
	float near = mix(0.12, 1.0, smoothstep(0.3, 1.8, -VERTEX.z));   // you stand in it: never a wall of light on your eye
	h *= COLOR.a * near; cov *= COLOR.a * near;
	ALPHA = clamp(cov, 0.0, 1.0);
	ALBEDO = ramp(clamp(h, 0.0, 1.15));
}
