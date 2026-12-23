shader_type spatial;
// what a power puts on your hands and on what they hold (scripts/power_looks.gd): light that runs over them, flames, rime, a green
// slick, little arcs, gold, cracked stone. And a fist made of nothing else: Thousand Hands, Second Fist, Sky Uppercut
render_mode blend_premul_alpha, cull_back, depth_draw_never, fog_disabled, shadows_disabled;
#include "fx_common.gdshaderinc"
uniform sampler2D flow : repeat_enable, filter_linear_mipmap;   // R clouds, G threads, B grain
uniform float power = 0.0;               // 0 nothing, .3 a warm rim, .7 light running over it, 1 ablaze
uniform int kind = 0;                    // 0 light, 1 flames, 2 rime, 3 slick, 4 arcs, 5 gold, 6 cracked stone, 7 smoke
uniform vec3 body : source_color = vec3(0.5);
uniform vec2 span = vec2(0.015, 0.085);  // along its own Y: where it begins and where it is full (a hand: past the wrist, the knuckles)
uniform float ghost = 0.0;               // how much of a body it has where there is no hand under it
uniform float grow = 0.0004;
uniform vec4 heel = vec4(0.0);           // a blade: where the light on it begins (w 1: use this, not span) and its tip, in the world
uniform vec3 tip;
varying vec3 at;
varying float v_y;
varying float v_far;
varying float shine;                     // what it wears glints in the light round you, by so much and so sharply
varying float sharp;

void vertex() {
	at = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	if (ghost > 0.0) at = VERTEX;
	v_y = VERTEX.y;
	vec3 d = tip - heel.xyz;
	v_far = dot((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - heel.xyz, d) / max(dot(d, d), 0.0001);
	VERTEX += NORMAL * grow;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float edge = 1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float rim = edge * edge;
	float k = heel.w > 0.5 ? smoothstep(-0.35, 0.6, v_far) : max(smoothstep(span.x, span.y, v_y), ghost * smoothstep(-0.02, 0.05, v_y));
	vec2 u = vec2(at.z + at.x * 0.7, at.y + at.x * 0.4);
	float cloud = texture(flow, u * 6.0 - vec2(0.0, TIME * 0.2)).r;
	float a = smoothstep(0.02, 0.35, power); float b = smoothstep(0.38, 0.75, power); float c = smoothstep(0.7, 1.0, power);
	float h = rim * a * (0.5 + 0.35 * c) + 0.12 * a * k;
	float cov = 0.0; vec3 skin = vec3(0.0); shine = 0.0; sharp = 30.0;
	if (kind == 0 || kind == 5) {        // light that runs to the knuckles
		float run = texture(flow, u * 8.0 + vec2((cloud - 0.5) * 0.25, -TIME * 0.4)).g;
		h += run * smoothstep(0.3, 0.75, cloud) * b * 0.65 + smoothstep(0.35, 0.8, cloud) * (0.12 * b + 0.3 * c);
	} else if (kind == 1) {              // flames that lick over them
		float f = texture(flow, u * vec2(13.0, 6.5) - vec2((cloud - 0.5) * 0.3, TIME * 1.5)).r;
		h += smoothstep(0.5, 0.85, f * 0.75 + cloud * 0.3) * (0.25 * a + 0.35 * b + 0.25 * c);
	} else if (kind == 4) {              // small arcs that leap from one spot to the next
		float beat = floor(TIME * 12.0);
		float arc = texture(flow, u * 7.0 + vec2(hash1(beat), hash1(beat + 3.7))).g;
		h += arc * smoothstep(0.42, 0.62, texture(flow, u * 5.0 + vec2(hash1(beat + 1.3), 0.0)).r) * (0.45 * a + 0.5 * b);
	}
	if (kind == 2) {                     // rime that grows from the knuckles
		float g = texture(flow, u * 26.0).b;
		cov = smoothstep(0.5, 0.72, k * 0.5 + cloud * 0.25 + g * 0.35 - (1.0 - power) * 0.32) * a;
		skin = body * (0.55 + 0.6 * g); shine = cov * 0.25 * g;
		h += cov * smoothstep(0.74, 0.86, g) * (0.35 + 0.4 * sin(TIME * 2.0 + g * 40.0)) + rim * b * 0.25;
	} else if (kind == 3) {              // a slick that creeps and shines
		cov = smoothstep(0.42, 0.6, k * 0.45 + cloud * 0.55 - (1.0 - power) * 0.25) * a * 0.72;
		skin = body * 0.7; shine = cov * 0.7; sharp = 60.0;
		h += cov * (0.1 * a + 0.16 * b + 0.16 * c) * (0.6 + 0.8 * cloud);
	} else if (kind == 5) {              // beaten gold
		cov = smoothstep(0.1, 0.5, k + (cloud - 0.5) * 0.6) * a * 0.9;
		skin = body * (0.6 + 0.5 * rim); shine = cov * 0.9; sharp = 16.0;
	} else if (kind == 6) {              // stone with a fire under it
		cov = smoothstep(0.12, 0.45, k + (cloud - 0.5) * 0.5) * a * 0.86;
		skin = body * (0.6 + 0.6 * cloud);
		h = rim * (0.12 + 0.5 * c) + texture(flow, u * 7.0 + 0.31).g * (0.55 + 0.45 * b) * (0.8 + 0.2 * sin(TIME * 2.4)) + smoothstep(0.5, 0.9, cloud) * c * 0.35;
	}
	if (kind == 7) {                     // smoke: the hand itself is no more than that
		float f = texture(flow, u * vec2(7.0, 4.0) - vec2((cloud - 0.5) * 0.4, TIME * 0.5)).r;
		cov = (0.6 + 0.3 * smoothstep(0.35, 0.75, f)) * a; skin = body * (0.55 + 0.9 * smoothstep(0.3, 0.8, f * 0.6 + cloud * 0.4)); h = 0.06 * a;   // (no rim: through a hand you can see through, every finger's would show)
	}
	if (ghost > 0.0) { float lit = clamp(dot(n, vec3(0.32, 0.78, 0.54)), 0.0, 1.0); h = ghost * (0.16 + 0.3 * lit * lit + 0.5 * rim + 0.2 * smoothstep(0.4, 0.8, cloud)); cov = ghost * (0.4 + 0.4 * rim); }
	ALPHA = clamp(cov * k, 0.0, 1.0);
	ALBEDO = skin * cov * k; ROUGHNESS = 1.0; SPECULAR = 0.0; shine *= k;
	EMISSION = ramp(clamp(h, 0.0, 1.15)) * k;
}

void light() {
	vec3 l = ATTENUATION * LIGHT_COLOR;
	DIFFUSE_LIGHT += (0.15 + 0.85 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0)) * l / PI;
	SPECULAR_LIGHT += shine * pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), sharp) * l * mix(vec3(0.3), body, 0.5);
}
