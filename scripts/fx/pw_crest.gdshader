shader_type spatial;
// Tidal Wave's wall of water: a strip bent into a breaking wave (PowerLooks._crest_mesh). UV.x across it, UV.y metres from its back
// foot over the crest to the lip and down its hollow front
render_mode blend_mix, cull_disabled, depth_draw_always, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
uniform float power = 1.0;    // 1 whole, 0 it has run out
uniform float wide = 6.4;
uniform vec3 deep : source_color = vec3(0.04, 0.16, 0.22);
uniform vec3 thin : source_color = vec3(0.16, 0.52, 0.56);
varying float v_h;

void vertex() {
	float x = UV.x * wide;
	float swell = sin(x * 1.3 + TIME * 2.1) * 0.55 + sin(x * 2.9 - TIME * 3.3 + 1.0) * 0.3 + sin(x * 5.3 + TIME * 4.7) * 0.15;
	float up = smoothstep(0.0, 0.8, VERTEX.y);
	v_h = VERTEX.y;
	VERTEX.y *= (0.92 + 0.1 * swell) * power;
	VERTEX.z += swell * 0.14 * up;
}

void fragment() {
	float x = UV.x * wide * 0.42;
	float a = texture(flow, vec2(x, UV.y * 0.22 - TIME * 0.55)).r;
	float b = texture(flow, vec2(x * 2.6 + 0.13, UV.y * 0.7 - TIME * 1.2)).r;
	float lines = texture(flow, vec2(x * 1.9, UV.y * 0.09 - TIME * 0.4)).g;         // foam drawn out into streaks up its back
	float up = clamp(v_h, 0.0, 1.0);
	float ends = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	float foam = smoothstep(0.78, 1.02, up * 0.62 + b * 0.38 + a * 0.16) + smoothstep(0.25, 0.8, lines) * (0.12 + 0.4 * up) + smoothstep(0.75, 0.0, UV.y) * (0.5 + 0.5 * smoothstep(0.3, 0.7, b));
	foam = clamp(foam + (1.0 - ends) * 0.7 * b, 0.0, 1.0);
	vec3 n = normalize(NORMAL + (VIEW_MATRIX * vec4(a - 0.5, (b - 0.5) * 0.6, b - 0.5, 0.0)).xyz * 0.8);
	float edge = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 water = mix(deep, thin, smoothstep(0.25, 0.95, up + (a - 0.5) * 0.3));
	ALBEDO = mix(water, vec3(0.78, 0.88, 0.92), foam);
	EMISSION = water * (0.12 + 0.55 * up * up) + vec3(0.16, 0.24, 0.28) * foam * 0.55 + thin * edge * 0.35;   // light comes through where it is thin
	ROUGHNESS = mix(0.08, 0.75, foam); SPECULAR = 0.6;
	NORMAL = n;
	ALPHA = mix(0.88, 0.97, foam) * smoothstep(0.0, 0.25, power) * smoothstep(0.0, 0.35, ends + b * 0.25 - 0.08) * smoothstep(0.0, 0.3, UV.y - b * 0.35);
}
