shader_type spatial;
// what an attack does to the ground: cracks that run, a circle that burns itself in, frost that creeps, a pool, a scorch. The picture's
// alpha says when each part of it shows, so it grows until the blow lands; a thin uneven line stands at the very edge of the danger.
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, specular_disabled, shadows_disabled;
#include "fx_common.gdshaderinc"
uniform sampler2D marks : repeat_disable, filter_linear_mipmap_anisotropic;   // 4 x 2: crack, scorch, rune, frost / pool, void, web, splat
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
uniform int cell = 0;
uniform vec3 body : source_color = vec3(0.3);
uniform float show = 1.0;     // how much of it has come (0..1)
uniform float heat = 1.0;     // how hot it is now
uniform float cover = 1.0;    // how much of it there is (it fades away with this)
uniform float edge = 0.0;     // the line at the edge
uniform float fill = 0.0;     // light over the whole of it, up to where it has grown
uniform float R = 1.0;        // its size in metres (UV 1 = the edge)
uniform float spin = 0.0;     // turns a second
uniform float turn = 0.0;
varying vec2 v_p;
varying vec2 v_w;

void vertex() {
	v_p = UV;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float r = length(v_p);
	float a = turn + TIME * spin * TAU;
	vec2 p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v_p;
	vec2 uv = (clamp(p * 0.5 + 0.5, 0.006, 0.994) + vec2(float(cell % 4), float(cell / 4))) / vec2(4.0, 2.0);
	vec4 m = texture(marks, uv) * step(r, 1.04);
	float on = smoothstep(m.a - 0.1, m.a, show * 1.1);
	float fresh = on * smoothstep(0.22, 0.0, show * 1.1 - m.a);                   // what has only just come burns brightest
	float nz = texture(flow, v_w * 0.33 + vec2(0.031, -0.047) * TIME).r;
	float gr = texture(flow, v_w * 0.9 - vec2(0.05, 0.02) * TIME).g;
	float w = 0.035 / R;
	float line = smoothstep(w * 2.2, w * 0.4, abs(r - 1.0 + (nz - 0.5) * 0.05)) * smoothstep(0.2, 0.55, nz + 0.25);
	float inside = smoothstep(show + 0.02, show - 0.3, r) * step(r, 1.0);
	float sweep = smoothstep(0.12, 0.0, abs(r - show)) * step(r, 1.0);           // the front as it runs out to the edge
	float light = (inside * (0.2 + 0.55 * nz) + sweep * (0.25 + 0.5 * gr)) * fill + line * edge;
	float h = (m.b * heat + fresh * m.r * 0.55 * step(0.02, heat)) * on * cover;
	ALPHA = clamp(m.r * on * cover + line * edge * 0.35, 0.0, 1.0);
	ALBEDO = body * m.g * m.r * on * cover * 1.6;
	EMISSION = ramp(clamp(h, 0.0, 1.1)) + ramp(clamp(light * 0.62, 0.0, 0.8));
	ROUGHNESS = 0.9;
}
