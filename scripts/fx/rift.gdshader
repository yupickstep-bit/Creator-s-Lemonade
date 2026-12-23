shader_type spatial;
// a crack running through the ground from one end (UV.y 0) to the other: broken black stone, slabs pushed up at its lips, and what
// burns below it. While it is still a warning only its light runs ahead.
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, specular_disabled, shadows_disabled;
#include "fx_common.gdshaderinc"
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
uniform vec2 size = vec2(0.8, 6.0);    // metres across and along
uniform float seed = 0.0;
uniform vec3 body : source_color = vec3(0.4);
uniform float show = 1.0;
uniform float heat = 1.0;
uniform float cover = 1.0;
uniform float edge = 0.0;              // over 0: it hasn't broken open yet, only shows where it will
uniform float fill = 0.0;
varying vec2 q;

void vertex() { q = UV; }

void fragment() {
	float y = q.y * size.y;
	vec4 a = texture(flow, vec2(seed, y * 0.17 + seed));
	vec4 b = texture(flow, vec2(seed + 0.4, y * 0.71 + seed));
	vec4 c = texture(flow, vec2(q.x * size.x * 0.9 + seed, y * 0.9));
	float mid = (a.r - 0.5) * 1.1 + (b.r - 0.5) * 0.55 + (c.b - 0.5) * 0.06;            // it wanders and jags
	float d = abs(q.x - mid);
	float ends = smoothstep(0.0, 0.06, q.y) * smoothstep(1.0, 0.8, q.y);
	float on = smoothstep(show + 0.001, show - 0.04, q.y);
	float w = (0.10 + 0.13 * c.r + 0.1 * b.g) * ends;                                    // the gap itself
	float side = smoothstep(0.55, 0.92, c.g + 0.25 * b.g) * smoothstep(0.62, 0.12, d) * ends;   // small cracks off it
	float gap = max(smoothstep(w, w * 0.55, d), side * 0.85);
	float lip = smoothstep(w * 2.6, w * 1.1, d) * (1.0 - gap) * smoothstep(0.35, 0.7, c.r) * ends;
	float open = edge > 0.0 ? 0.35 : 1.0;
	float tip = smoothstep(0.09, 0.0, abs(q.y - show)) * smoothstep(0.5, 0.0, d);        // where it is running now
	float glowing = gap * smoothstep(w, 0.0, d) * (0.4 + 0.9 * c.g) * heat + tip * 0.55 * step(show, 0.995) + edge * smoothstep(w * 1.2, 0.0, d) * (0.25 + 0.4 * c.g);
	float al = clamp((gap * 0.92 + lip * 0.55) * open, 0.0, 1.0) * on * cover;
	ALPHA = al;
	ALBEDO = body * lip * 1.5 * open * on * cover;
	EMISSION = ramp(clamp(glowing, 0.0, 1.05)) * on * cover * ends;
	ROUGHNESS = 0.95; SPECULAR = 0.0;
}
