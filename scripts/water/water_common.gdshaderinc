// Creator's Lemonade water (task 49): lakes, the sea, the well and flooded places.
// Included by water_low / water (medium) / water_high, which set TIER (0 low, 1 medium, 2 high) first.
//   mesh: COLOR.rgb the land's water colour, COLOR.a 1 at the waterline (fading a tile out),
//         UV.x the water's depth in metres (from the shore field), UV.y how much open-water swell there is (0..1).
//   baked_depth false (pools): no UV, the depth is pool_depth everywhere and there is no shore.
// Colour runs from the clear shallows (you see the bed, with sunlight caustics on Medium/High) to the land's deep
// colour; foam laps along the waterline; two scrolling ripple maps (three on High); small swells out at sea whose
// heights scripts/wild.gd Wild.wave_y() repeats for boats and swimmers (same terms, same global water_time).
// High adds foam where things stand in the water (scene depth) and rings round you while you wade or swim.

#if TIER == 0
#define WAVES 0
#elif TIER == 1
#define WAVES 2
#else
#define WAVES 4
#endif

uniform sampler2D normal_a : hint_normal, repeat_enable, filter_linear_mipmap;   // assets/textures/water/normal_a.png
uniform sampler2D normal_b : hint_normal, repeat_enable, filter_linear_mipmap;   // assets/textures/water/normal_b.png
uniform sampler2D foam_tex : repeat_enable, filter_linear_mipmap;               // assets/textures/water/foam.png
#if TIER > 0
uniform sampler2D caustics_tex : repeat_enable, filter_linear_mipmap;           // assets/textures/water/caustics.png
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;             // no screen mips (cheaper)
#endif
#if TIER > 1
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
global uniform vec4 water_player;   // xyz where you are, w how much you stir the water (wading/swimming)
#endif
global uniform float water_time;    // the swells' clock (Wild.wtime, so boats and swimmers ride the same waves)

uniform bool vertex_tint = true;    // each land's water colour in the vertex colour
uniform bool baked_depth = true;    // false for pools: no shore field
uniform float pool_depth = 0.4;
uniform vec3 shallow : source_color = vec3(0.12, 0.26, 0.30);   // pools' colour
uniform float deep_k = 0.3;          // the deep colour = the land's water colour x deep_k
uniform float depth_fade = 0.9;      // metres of water until the bed is mostly hidden
uniform float clear_alpha = 0.3;     // Low: how see-through the shallows are
uniform float foam_depth = 0.12;     // foam along the waterline, out to this depth
uniform float normal_scale = 0.22;   // 1 / metres of the first ripple map
uniform float ripple = 0.55;         // how strongly the ripples bend the surface
uniform float refract = 0.03;
uniform float caustics = 0.7;
uniform float caustics_metres = 2.2;
uniform float contact_w = 0.18;      // High: metres of foam round things standing in the water
uniform float wave_amp = 0.0;        // metres; 0 = no swells
uniform vec4 waves[4];               // each swell: direction x, direction z, wave number (rad/m), share
uniform float wave_w[4];             // and its speed (rad/s)

varying vec3 wpos;
varying vec3 wn;
varying float vdepth;
varying float vswell;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vdepth = baked_depth ? UV.x : pool_depth;
	float open = baked_depth ? UV.y : 0.0;
	wn = vec3(0.0, 1.0, 0.0);
	vswell = 0.0;
#if WAVES > 0
	if (open > 0.001 && wave_amp > 0.0) {
		float h = 0.0; vec2 dh = vec2(0.0); float tot = 0.0;
		for (int i = 0; i < WAVES; i++) {
			vec4 w = waves[i];
			float ph = w.z * dot(w.xy, wpos.xz) - wave_w[i] * water_time;
			h += w.w * sin(ph);
			dh += w.w * w.z * cos(ph) * w.xy;
			tot += w.w;
		}
		float a = wave_amp * open;
		VERTEX.y += h * a;
		wpos.y += h * a;
		wn = normalize(vec3(-dh.x * a, 1.0, -dh.y * a));
		vswell = open * h / max(tot, 0.001);
	}
#endif
}

#if TIER > 1
// view-space z of a depth-buffer value at uv (the texture is read in fragment(): the Compatibility renderer only
// declares the depth buffer there)
float scene_z(vec2 uv, float zs, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, zs * 2.0 - 1.0, 1.0);
#else
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, zs, 1.0);
#endif
	return v.z / v.w;
}
#endif

void fragment() {
	float t = TIME;
	float d = max(vdepth, 0.0);
	float trans = exp(-d / depth_fade);   // 1 in the clear shallows, toward 0 where it's deep
	vec3 wc = vertex_tint ? COLOR.rgb : shallow;
	vec3 body = mix(wc * deep_k, wc, trans * 0.6);
	// ripples: scrolling maps, calmer right at the edge
	vec2 uv1 = wpos.xz * normal_scale + vec2(t * 0.021, t * 0.013);
	vec3 r1 = texture(normal_a, uv1).rgb * 2.0 - 1.0;
	vec3 tn = r1;
#if TIER > 0
	vec2 uv2 = wpos.xz * normal_scale * 2.3 + vec2(-t * 0.017, t * 0.029);
	tn += (texture(normal_b, uv2).rgb * 2.0 - 1.0) * 0.8;
#endif
#if TIER > 1
	vec2 uv3 = (wpos.xz * normal_scale * 0.43) * mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) + vec2(t * 0.009, -t * 0.012);
	tn += (texture(normal_a, uv3).rgb * 2.0 - 1.0) * 0.6;
#endif
	float calm = baked_depth ? 0.35 + 0.65 * smoothstep(0.0, 0.35, d) : 0.5;
	vec3 n = normalize(wn + vec3(tn.x, 0.0, -tn.y) * ripple * calm);
#if TIER > 1
	vec2 dp = wpos.xz - water_player.xz;
	float pr = length(dp);
	if (water_player.w > 0.0 && pr < 4.0) {
		float ring = sin(pr * 9.0 - t * 5.0) * exp(-pr * 0.9) * water_player.w * smoothstep(0.1, 0.4, pr);
		n = normalize(n + vec3(dp.x, 0.0, dp.y) / max(pr, 0.001) * ring * 0.35);
	}
#endif
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float fres = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 4.0);
	// foam: along the waterline (it laps in and out), whitecaps on the swell's crests, and (High) round anything in the water
	float ft = texture(foam_tex, wpos.xz * 0.3 + vec2(t * 0.011, -t * 0.007)).r;
	float lap = sin(t * 1.25 + wpos.x * 0.61 + wpos.z * 0.43) * 0.5 + 0.5;
	float foam = 0.0;
	if (baked_depth && foam_depth > 0.0) {
		float band = 1.0 - smoothstep(0.0, foam_depth * (0.55 + 0.45 * lap), d);
		foam = band * (0.3 + ft * 1.2) + COLOR.a * 0.18 * ft;
	}
#if WAVES > 0
	foam += smoothstep(0.7, 1.0, vswell) * smoothstep(0.35, 0.8, ft) * 0.45;   // a few whitecaps
#endif
#if TIER > 1
	float vz = scene_z(SCREEN_UV, texture(depth_tex, SCREEN_UV).r, INV_PROJECTION_MATRIX);
	float thick = VERTEX.z - vz;
	if (FRONT_FACING && d > foam_depth) foam += (1.0 - smoothstep(0.0, contact_w, thick)) * (0.4 + ft);
#endif
	foam = clamp(foam, 0.0, 1.0);
#if TIER == 0
	// Low: no screen read; the shallows are see-through by alpha
	ALBEDO = body;
	ALPHA = mix(clear_alpha, 0.95, 1.0 - trans);
	ALPHA = mix(ALPHA, 1.0, fres * 0.5);
	if (baked_depth) ALPHA *= smoothstep(0.0, 0.05, vdepth);
	ALBEDO = mix(ALBEDO, vec3(0.88, 0.92, 0.94), foam);
	ALPHA = max(ALPHA, foam * smoothstep(0.0, 0.03, vdepth));
#else
	// Medium/High: the bed seen through the surface, bent by the ripples, tinted by the water as it deepens
	vec2 ruv = SCREEN_UV + tn.xy * refract * smoothstep(0.0, 0.3, d) * (FRONT_FACING ? 1.0 : 0.4);
#if TIER > 1
	if (scene_z(ruv, texture(depth_tex, ruv).r, INV_PROJECTION_MATRIX) > VERTEX.z) ruv = SCREEN_UV;   // never show what stands in front of the water
#endif
	vec3 under = texture(screen_tex, ruv).rgb;
	// sunlight caustics on the shallow bed (where the view ray meets it)
	vec3 vw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec2 bed = wpos.xz - vw.xz * (d / max(vw.y, 0.25));
	float ca = min(texture(caustics_tex, bed / caustics_metres + vec2(t * 0.031, t * 0.019)).r,
		texture(caustics_tex, bed / (caustics_metres * 1.27) + vec2(-t * 0.023, t * 0.027)).r);
	float cf = baked_depth ? smoothstep(0.02, 0.12, d) * (1.0 - smoothstep(0.5, 1.5, d)) : 0.4;
	under *= 1.0 + ca * caustics * cf * (FRONT_FACING ? 1.0 : 0.3);
	vec3 tint = mix(vec3(1.0), clamp(wc * 2.4, 0.0, 1.0), 1.0 - trans);
	ALBEDO = body * (1.0 - trans) * (1.0 - foam) + vec3(0.88, 0.92, 0.94) * foam;
	EMISSION = under * tint * trans * (1.0 - fres * 0.85) * (1.0 - foam);
	ALPHA = baked_depth ? smoothstep(0.0, 0.04, vdepth) : 1.0;
#endif
	ROUGHNESS = mix(0.04, 0.65, foam);
	METALLIC = 0.0;
	SPECULAR = 0.5;
}
