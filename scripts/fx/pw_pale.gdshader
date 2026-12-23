shader_type spatial;
// broken time: the world loses its colour, you and the ground close round you don't. One sheet before the eye, drawn before
// anything see-through (flames keep their light)
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float power = 0.0;
uniform vec3 me;              // where you stand
uniform float reach = 40.0;   // how far the ring of it has run out

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	vec3 w = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float d = min(length(w.xz - me.xz), 200.0);
	float k = power * smoothstep(0.7, 1.9, length(w - me - vec3(0.0, 0.9, 0.0))) * smoothstep(reach, reach - 1.2, d);
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.32, 0.55, 0.13));
	float wave = exp(-pow((d - reach) / 0.5, 2.0)) * power;
	ALBEDO = mix(c, l * vec3(0.86, 0.97, 1.12) * 1.04, k * 0.86) + vec3(0.35, 0.42, 0.6) * wave * (0.05 + l);
}
