shader_type spatial;
// air that has been struck: a ring that bends what is behind it as it runs outward (a shriek in flight, a heavy blow on the ground)
render_mode blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;   // no mipmaps: asking for them blurs the whole screen each frame
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
uniform float rings = 1.0;     // how many, one behind the other
uniform float power = 1.0;
uniform float bend = 0.05;
uniform float light = 0.05;
uniform vec3 dust = vec3(0.55, 0.52, 0.48);
varying vec2 q;

void vertex() { q = UV * 2.0 - 1.0; }

void fragment() {
	float r = length(q);
	float n = textureLod(flow, vec2(atan(q.y, q.x) / TAU * 3.0, r * 0.3 - TIME * 0.5), 1.0).r;
	float x = fract(r * rings - TIME * 1.7 * step(1.5, rings));
	if (rings < 1.5) x = r;
	float w = rings < 1.5 ? smoothstep(0.55, 0.92, r) * smoothstep(1.0, 0.92, r) : pow(0.5 - 0.5 * cos(x * TAU), 5.0) * smoothstep(1.0, 0.75, r) * smoothstep(0.08, 0.3, r);
	w *= (0.55 + 0.8 * n) * power;
	vec2 dir = r > 0.001 ? normalize(q) : vec2(0.0);
	vec3 bg = textureLod(screen, SCREEN_UV - dir * vec2(1.0, -1.0) * w * bend, 0.0).rgb;
	ALBEDO = bg + dust * w * light;
	ALPHA = clamp(w * 2.2, 0.0, 1.0);
}
