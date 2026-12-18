// Gate portal: a swirling ring of light, tinted by rank. Put it on a QuadMesh (or a disc) facing the player,
// or on the old emissive torus (it uses UV). state: 0..1 opening, 1 idle, 1..2 breaking (cracks, flicker, collapse).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform sampler2D noise_tex : hint_default_white, repeat_enable, filter_linear_mipmap;  // R,G swirl noise, B crack cells
uniform vec3 rank_colour : source_color = vec3(0.6, 0.6, 0.65);
uniform vec3 core_colour : source_color = vec3(0.05, 0.03, 0.08);
uniform float state : hint_range(0.0, 2.0) = 1.0;
uniform float intensity = 3.0;
uniform float swirl_speed = 0.35;
uniform bool red_gate = false;    // red gates: darker core, pulsing veins, tighter swirl

void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float a = atan(p.y, p.x);
	float open = clamp(state, 0.0, 1.0); float brk = clamp(state - 1.0, 0.0, 1.0);
	float rad = mix(0.05, 0.78, smoothstep(0.0, 1.0, open)) * (1.0 - 0.6 * brk * brk);
	float tw = TIME * swirl_speed * (red_gate ? 1.8 : 1.0);
	vec2 sp = vec2(a / 6.2831 + tw + r * (red_gate ? 1.6 : 0.9), r * 0.8 - tw * 0.5);
	vec3 n = texture(noise_tex, sp).rgb; vec3 n2 = texture(noise_tex, sp * 2.3 + vec2(0.31, 0.7)).rgb;
	float ring = smoothstep(0.16, 0.0, abs(r - rad) - 0.04 * n.r) ;                 // bright rim
	float inner = smoothstep(rad, rad * 0.2, r);                                      // swirling interior
	float swirl = inner * (0.35 + 0.65 * n.g * n2.r);
	float crack = brk * smoothstep(0.6, 1.0, n2.b) * inner * 2.0;                     // breaking: cracks of light
	float flick = 1.0 - brk * 0.6 * step(0.7, fract(sin(floor(TIME * 18.0)) * 43758.5));
	vec3 col = rank_colour * (ring * 2.2 + swirl * 0.9 + crack * 2.5) * flick;
	if (red_gate) col += vec3(1.0, 0.05, 0.02) * inner * pow(n2.r, 4.0) * 2.0;
	col = mix(col, core_colour, inner * (1.0 - n.g) * 0.35);
	ALBEDO = col * intensity; ALPHA = clamp(ring + swirl + crack, 0.0, 1.0) * smoothstep(1.0, 0.92, r);
}
