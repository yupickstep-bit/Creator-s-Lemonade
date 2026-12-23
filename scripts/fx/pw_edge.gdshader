shader_type canvas_item;
// the edge of your sight while a power is at work in you: a glow, or smoke that hangs there. Nothing in the middle, ever
render_mode blend_premul_alpha, unshaded;
uniform sampler2D flow : repeat_enable, filter_linear;
uniform vec3 tint = vec3(1.0);
uniform float power = 0.0;
uniform float mist = 0.0;     // 0 light, 1 smoke
uniform float still = 0.0;    // 1: nothing moves in it (Low)

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p * vec2(0.82, 0.88));
	float n = 0.5;
	if (still < 0.5) n = texture(flow, p * 0.33 + vec2(TIME * 0.021, -TIME * 0.05)).r * 0.6 + texture(flow, p * 0.71 - vec2(TIME * 0.03, TIME * 0.02)).r * 0.4;
	float light = pow(smoothstep(0.62, 1.42, r), 1.6) * (0.75 + 0.5 * n);
	float smoke = smoothstep(0.7, 1.22, r + (n - 0.5) * 0.9);
	float k = mix(light, smoke, mist) * power;
	COLOR = vec4(tint * k * mix(1.0, 0.55 + 0.6 * n, mist), k * mix(0.06, 0.75, mist));
}
