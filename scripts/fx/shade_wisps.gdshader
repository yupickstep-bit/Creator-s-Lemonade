shader_type spatial;
// The wisps that rise from a smoke body's shoulders: a handful of puffs in one mesh, moved by the shader alone (scripts/power_shade.gd)
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;   // the attack effects' smoke, 4 x 4 frames: R how much it covers
uniform vec3 core : source_color = vec3(0.03, 0.02, 0.05);
uniform vec3 rim = vec3(0.4, 0.12, 0.8);
uniform float rise = 0.62;     // how far a wisp climbs before it is gone, and how wide it is by then, in metres
uniform float size = 0.17;
instance uniform float there = 1.0;
instance uniform vec3 drag = vec3(0.0);   // how far the body has just moved, the other way round: what it lets go stays behind
varying flat vec4 cell;
varying flat vec2 k;           // between two frames; how strong

void vertex() {   // each puff's four corners stand at the place it leaves from; COLOR: R when, G how fast, B how wide
	float t = fract(TIME * (0.3 + 0.25 * COLOR.g) + COLOR.r);
	float a = COLOR.r * 40.0 + t * 1.5;
	vec3 c = VERTEX + vec3(sin(a + TIME * 0.6) * 0.07 * t, rise * t * (0.6 + 0.6 * COLOR.g), cos(a) * 0.05 * t) + drag * t * (1.0 + COLOR.b);
	vec2 q = (UV * 2.0 - 1.0) * size * (0.35 + 0.65 * t) * (0.6 + 0.8 * COLOR.b);
	vec3 r = INV_VIEW_MATRIX[0].xyz; vec3 u = INV_VIEW_MATRIX[1].xyz;
	VERTEX = c + r * (q.x * cos(a) - q.y * sin(a)) + u * (q.x * sin(a) + q.y * cos(a));
	NORMAL = INV_VIEW_MATRIX[2].xyz;
	float f = t * 14.99; float f0 = floor(f);
	cell = vec4(mod(f0, 4.0), floor(f0 / 4.0), mod(f0 + 1.0, 4.0), floor((f0 + 1.0) / 4.0));
	k = vec2(f - f0, smoothstep(0.0, 0.18, t) * smoothstep(1.0, 0.45, t) * there);
}

void fragment() {
	vec2 uv = clamp(UV, 0.004, 0.996);
	float c = mix(texture(sheet, (uv + cell.xy) / 4.0).r, texture(sheet, (uv + cell.zw) / 4.0).r, k.x);
	float a = c * k.y * smoothstep(0.25, 0.7, -VERTEX.z);
	ALBEDO = core * a * 0.6 + rim * 0.2 * a * (1.0 - c);
	ALPHA = a * 0.6;
}
