shader_type spatial;
// the slabs of old stone a Guardian Shell stands round you, a ward of light cut into each; a blow shows on them (PowerLooks).
// UV: across and up a slab, UV2.x: which one
render_mode blend_mix, cull_disabled, depth_draw_always, diffuse_burley, specular_schlick_ggx, shadows_disabled;
#include "fx_common.gdshaderinc"
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
uniform vec3 body : source_color = vec3(0.4);
uniform float power = 0.0;    // 0 not there, 1 whole
uniform float hit = 0.0;      // 1 as a blow lands, dying away
uniform float struck = 0.0;   // on which slab
uniform float open = 1.0;     // 1: seen from inside, nothing stands in the middle of your view
varying float v_i;

float band(float d, float w) { return exp(-d * d / (w * w)); }

void vertex() {
	v_i = UV2.x;
	VERTEX.y += sin(TIME * 0.9 + v_i * 2.4) * 0.03 - (1.0 - power) * 0.5;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 g = texture(flow, vec2(p.x * 0.22 + v_i * 0.37, p.y * 0.55 + v_i * 0.61)).rgb;
	float fine = texture(flow, vec2(p.x * 0.9 + v_i * 0.13, p.y * 2.2)).b;
	float d = max(abs(p.x) * 1.06, abs(p.y) * 0.92 + abs(p.x) * 0.22) + (g.r - 0.5) * 0.14 * smoothstep(0.5, 1.0, abs(p.y));   // blunt above and below, worn
	float inside = smoothstep(1.0, 0.985, d);
	float bevel = smoothstep(0.84, 0.95, d);
	float cut = band(d - 0.72, 0.022) + band(length(p * vec2(0.62, 1.55) - vec2(0.0, 0.35)) - 0.36, 0.028) + band(p.x, 0.05) * smoothstep(0.02, -0.06, p.y) * smoothstep(0.68, 0.6, -p.y);
	cut = min(cut, 1.0) * smoothstep(0.12, 0.4, g.r);
	float away = abs(mod(v_i - struck + 12.0, 8.0) - 4.0) / 4.0;                 // 1 at the slab that was struck, 0 across from it
	float blow = hit * hit * pow(away, 4.0);
	float crack = smoothstep(0.35, 0.8, texture(flow, vec2(p.x * 0.3 + v_i * 0.21, p.y * 0.75)).g);
	float side = abs(SCREEN_UV.x - 0.5);
	float fade = smoothstep(0.0, 0.6, power) * mix(1.0, smoothstep(0.3, 0.45, side) * 0.92, open);
	ALBEDO = body * (0.35 + 0.75 * g.r) * (0.75 + 0.4 * fine) * mix(1.0, 1.5, bevel) * (1.0 - 0.6 * cut);
	ROUGHNESS = 0.92; SPECULAR = 0.25;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, (g.r - 0.5) * 1.2 + bevel * sign(p.y) * 0.5, 0.0, 0.0)).xyz);
	EMISSION = ramp(clamp(cut * (0.42 + 0.1 * sin(TIME * 1.7 + v_i) + 0.6 * blow + 0.25 * hit) + blow * (0.25 + crack * 0.7) , 0.0, 1.0)) * inside;
	ALPHA = inside * fade * 0.97;
	if (open < 0.5 && FRONT_FACING) {   // a slab between you and the third-person camera: only its ward stands there
		ALPHA *= clamp(cut + blow, 0.0, 1.0) * 0.85;
		if (ALPHA < 0.06) discard;      // (it writes depth: else it would hide the slabs behind you)
	}
}
