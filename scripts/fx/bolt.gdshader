shader_type spatial;
// magic in flight, one picture for each shot: a head with a tail drawn out behind it along its flight (the node's own Y), and seen
// from the front (how most of them come at you) a ball whose flames stream outward from its middle
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, unshaded, world_vertex_coords;
#include "fx_common.gdshaderinc"
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;      // R clouds, G threads, B grain
uniform sampler2D bolts : repeat_disable, filter_linear_mipmap;    // eight strips of lightning
uniform sampler2D wail : repeat_disable, filter_linear_mipmap;     // the ghost's face, 4 x 4 frames
uniform int style = 0;      // attack_fx.gd STYLES: 0 fire, 1 void, 2 light, 3 storm, 4 mist, 5 soul, 6 face, 7 halo
uniform float tail = 3.0;   // the tail's length in half-widths of the head
uniform float spd = 1.0;
uniform float fade = 1.0;
varying vec2 q;
varying float v_l;
varying float v_side;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float w = length(MODEL_MATRIX[0].xyz);
	vec3 d = normalize(MODEL_MATRIX[1].xyz);
	vec3 to = normalize(CAMERA_POSITION_WORLD - c);
	vec3 s = cross(d, to); float k = length(s);
	if (style >= 6) { s = cross(vec3(0.0, 1.0, 0.0), to); k = 0.0; s = normalize(s); }
	else s = k > 0.03 ? s / k : normalize(cross(vec3(0.0, 1.0, 0.0), to));
	v_side = k; v_l = tail * k;
	q = vec2(UV.x * 2.0 - 1.0, UV.y < 0.5 ? 1.0 : -1.0 - v_l);
	VERTEX = c + (s * q.x + cross(to, s) * q.y) * w;
	NORMAL = to;
}

void fragment() {
	float t = TIME * spd; float sd = COLOR.r * 13.0;
	float r = length(q);
	float back = clamp(-q.y / (1.0 + v_l), 0.0, 1.0);                    // 0 at the head, 1 at the end of the tail
	float side = smoothstep(0.12, 0.55, v_side);
	float ang = atan(q.y, q.x) / TAU;
	vec2 na = vec2(q.x * 0.34 + sd, q.y * 0.16 + t * 1.1);               // from the side the noise runs back along the tail,
	vec2 nb = vec2(ang * 2.0 + sd, r * 0.28 - t * 0.8);                  // from the front it runs outward
	vec3 n1 = mix(textureLod(flow, nb, 1.0).rgb, texture(flow, na).rgb, side);
	vec3 n2 = mix(textureLod(flow, nb * 2.0 + 0.37, 1.0).rgb, texture(flow, na * 2.3 + 0.37).rgb, side);
	float nz = n1.r * 0.65 + n2.r * 0.35;
	float h = 0.0; float cov = 0.0; vec3 dark = vec3(0.0);
	if (style == 0 || style == 5) {                                       // fire; and soul fire, narrower and calmer
		float soul = style == 5 ? 1.0 : 0.0;
		float x = q.x + (n1.r - 0.5) * (0.2 + 1.25 * back) * (1.0 - 0.45 * soul);
		float d = q.y > 0.0 ? length(vec2(x, q.y * mix(1.0, 1.12, side))) : mix(r, abs(x), side);
		float w = mix(0.62, 0.05, pow(back, 0.75)) * (0.55 + 0.95 * nz) * (1.0 - 0.18 * soul);
		h = clamp(1.25 - d / max(w, 0.02), 0.0, 1.0) * (1.0 - 0.6 * back * back);
		h = pow(h, 0.85) * (0.72 + 0.5 * n2.g);
		cov = smoothstep(0.02, 0.4, h) * (0.62 - 0.3 * soul);
		h = max(h, 0.95 * exp(-r * r * 9.0));
		h += 0.13 * exp(-r * r * 2.2);
	} else if (style == 1) {                                              // void: a hole in the air with a burning rim, dark wisps behind
		float x = q.x + (n1.r - 0.5) * (0.12 + 1.1 * back);
		float d = q.y > 0.0 ? r : mix(r, abs(x), side);
		float w = mix(0.5, 0.06, pow(back, 0.7)) * (0.82 + 0.4 * nz);
		float e = d / max(w, 0.02);
		cov = smoothstep(1.25, 0.85, e) * (1.0 - 0.75 * back);
		h = exp(-pow((e - 1.0) / 0.2, 2.0)) * (0.35 + 0.9 * n2.g) * (1.0 - 0.6 * back);
		h += smoothstep(0.62, 0.95, n2.g) * smoothstep(1.2, 0.5, e) * 0.5 * (1.0 - back);
		h += 0.2 * exp(-r * r * 2.6);
		dark = vec3(0.012, 0.0, 0.025) * cov;
	} else if (style == 2) {                                              // light: a thin lance, a star at its point
		float w = mix(0.13, 0.015, back);
		h = exp(-pow(q.x / w, 2.0)) * (q.y > 0.0 ? exp(-q.y * q.y * 7.0) : 1.0) * (1.0 - back) * side;
		float star = max(exp(-abs(q.x) * 15.0) * exp(-abs(q.y) * 2.6), exp(-abs(q.y) * 15.0) * exp(-abs(q.x) * 2.6));
		h += star * 0.8 + exp(-r * r * 16.0) + 0.2 * exp(-r * r * 2.6) * (0.7 + 0.6 * n2.g);
		cov = clamp(h, 0.0, 1.0) * 0.25;
	} else if (style == 3) {                                              // storm: lightning that never lies still
		float beat = floor(TIME * 19.0 + sd);
		float row = floor(hash1(beat) * 8.0); float row2 = floor(hash1(beat + 5.7) * 8.0);
		vec2 u1 = vec2(clamp(back * 1.02, 0.0, 1.0), (clamp(q.x * 0.55 * (0.6 + back) + 0.5, 0.02, 0.98) + row) / 8.0);
		float s1 = texture(bolts, u1).b * step(q.y, 0.05) * side * smoothstep(1.0, 0.8, back);
		float pa = fract(ang * 3.0 + hash1(beat) * 3.0) - 0.5;              // three arcs leaping off the ball
		float s2 = texture(bolts, vec2(clamp(r * 0.95, 0.0, 1.0), (clamp(pa * (0.5 + r * 1.6) + 0.5, 0.02, 0.98) + row2) / 8.0)).b * smoothstep(1.0, 0.55, r);
		h = s1 * 1.1 + s2 * 1.0 + exp(-r * r * 60.0) * 1.0 + 0.13 * exp(-r * r * 3.0) * (0.75 + 0.5 * hash1(beat + 2.1));
		cov = clamp(h, 0.0, 1.0) * 0.3;
	} else if (style == 4) {                                              // mist: the cold breath round a splinter of ice, the haze round poison
		float x = q.x + (n1.r - 0.5) * (0.15 + 0.7 * back);
		float d = q.y > 0.0 ? r : mix(r, abs(x), side);
		float w = mix(0.72, 0.16, pow(back, 0.8)) * (0.7 + 0.6 * nz);
		cov = smoothstep(w, w * 0.1, d) * smoothstep(0.18, 0.7, nz + 0.35 * (1.0 - back)) * pow(1.0 - back, 1.3) * 0.62;
		h = cov * 0.5 + smoothstep(0.86, 0.97, n2.b) * cov * 1.4 + 0.1 * exp(-r * r * 3.0);
	} else if (style == 6) {                                              // a wailing face
		float f = 6.0 + 3.5 * sin(TIME * 2.6 + sd);
		float f0 = floor(f);
		vec2 uv = vec2(q.x, -q.y) * 0.5 + 0.5 + (n2.rg - 0.5) * 0.02;
		vec3 a = texture(wail, (clamp(uv, 0.004, 0.996) + vec2(mod(f0, 4.0), floor(f0 / 4.0))) / 4.0).rgb;
		vec3 b = texture(wail, (clamp(uv, 0.004, 0.996) + vec2(mod(f0 + 1.0, 4.0), floor((f0 + 1.0) / 4.0))) / 4.0).rgb;
		vec3 m = mix(a, b, f - f0);
		cov = m.r * 0.72; h = m.g * 0.62 + m.b * 1.1;
	} else {                                                              // a glow: light gathering, a flash
		float rays = 0.65 + 0.7 * textureLod(flow, vec2(ang * 3.0 + sd, t * 0.25), 1.0).g;
		h = exp(-r * r * 60.0) * 1.05 + exp(-r * 5.2) * 0.62 * rays * smoothstep(1.0, 0.5, r);
		cov = clamp(h, 0.0, 1.0) * 0.15;
	}
	float near = smoothstep(0.1, 0.5, -VERTEX.z) * fade * COLOR.a;
	float rim = smoothstep(1.0, 0.86, abs(q.x)) * smoothstep(1.0, 0.86, q.y);   // nothing is cut off at the quad's sides
	ALPHA = clamp(cov, 0.0, 1.0) * near * rim;
	ALBEDO = (ramp(clamp(h, 0.0, 1.15)) + dark) * near * rim;
}
