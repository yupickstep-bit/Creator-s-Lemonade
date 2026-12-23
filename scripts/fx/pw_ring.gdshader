shader_type spatial;
// a ring that runs out from where a power struck: light, or dust, or both (PowerLooks.ring). Lying on the ground (UV 1 = its reach),
// or standing up from it (tall > 0; UV.x round it, UV.y up): from your own eyes only what stands up is seen well
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, specular_disabled;
#include "fx_common.gdshaderinc"
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
uniform vec3 body : source_color = vec3(0.5);
uniform float dust = 0.0;
uniform float t = 0.0;       // 0 it starts, 1 it is over
uniform float seed = 0.0;
uniform float tall = 0.0;    // how high it stands, metres
uniform float reach = 1.0;   // and how far it runs

float front(float x) { return mix(0.12, 1.0, 1.0 - pow(1.0 - x, 2.2)); }

void vertex() {
	if (tall > 0.0) {
		float r = front(t) * reach - UV.y * 0.25 * tall;            // it leans in as it runs
		VERTEX = vec3(VERTEX.x * r, (UV.y * 1.08 - 0.08) * tall * (0.45 + 0.55 * smoothstep(0.0, 0.35, t)), VERTEX.z * r);
	}
}

void fragment() {
	float live = pow(1.0 - t, 1.1);
	float h; float cov; float shade;
	if (tall > 0.0) {
		vec2 u = vec2(UV.x * max(2.0, floor(reach * 1.6)), UV.y * tall / 2.2);
		float n = texture(flow, u + vec2(seed, -TIME * 0.25 - t * 0.3)).r;
		vec2 m = texture(flow, u * 2.0 + vec2(-seed, -TIME * 0.9)).rg;
		float up = UV.y / (0.3 + 0.75 * smoothstep(0.3, 0.72, n * 0.7 + m.x * 0.3));     // how high it licks here
		float mass = smoothstep(1.0, 0.25, up) * smoothstep(0.1, 0.45, m.x * 0.6 + n * 0.6);
		float near = smoothstep(0.35, 1.3, -VERTEX.z);
		h = mass * (0.2 + 0.7 * m.x + 0.25 * m.y) * (1.1 - 0.7 * up) * (1.0 - 0.8 * dust) * live * near;
		cov = mass * (0.4 + 0.7 * n) * dust * live * near; shade = 0.5 + 0.7 * m.x;
	} else {
		float r = length(UV); float ang = atan(UV.y, UV.x) / TAU; float go = 1.0 - pow(1.0 - t, 2.2);
		vec2 n = textureLod(flow, vec2(ang * 4.0 + seed, go * 0.7), 1.0).rg;
		vec2 m = textureLod(flow, vec2(ang * 9.0 - seed, r * 1.6 - go * 1.9), 1.0).rg;
		float d = front(t) - r + (n.r - 0.5) * 0.11;                 // how far the front has gone past here
		float wide = 0.05 + 0.05 * go;
		float line = exp(-pow(d / wide, 2.0)) * (0.35 + 0.8 * m.r);
		float core = exp(-pow((d - 0.008) / (wide * 0.3), 2.0)) * smoothstep(0.25, 0.7, n.r + m.r * 0.5);
		float wake = exp(-max(d, 0.0) / 0.13) * smoothstep(-0.02, 0.03, d) * smoothstep(0.08, 0.3, r);
		live *= smoothstep(1.06, 0.92, r);
		h = (line * 0.42 + core * 0.42 + wake * (0.1 + 0.3 * m.r * m.r + 0.2 * m.g)) * live;
		cov = (wake * (0.45 + 0.7 * m.r) + line * 0.5) * dust * live; shade = 0.5 + 0.7 * n.r;
	}
	cov = clamp(cov, 0.0, 0.85); h = clamp(h, 0.0, 1.0);
	NORMAL = normalize(VIEW);
	ALPHA = max(cov, h * 0.2);
	ALBEDO = body * cov * shade;
	EMISSION = ramp(h);
	ROUGHNESS = 1.0; SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.2;   // the dust is lit as the kit's smoke is
}
