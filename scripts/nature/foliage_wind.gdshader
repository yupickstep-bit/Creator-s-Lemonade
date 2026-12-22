// Foliage and bark with wind, for every model in assets/models/nature.
// The models carry wind data in their vertex colours: R = sway (0 at the root, 1 at the twig tips),
// G = leaf flutter (1 on leaf cards), B = phase (a random number per branch so they do not move together).
// Global wind comes from shader globals (Project Settings > Shader Globals, or Nature.gd sets them):
//   wind_dir (vec2), wind_strength (float, 0 calm .. 1 storm .. 2 highstorm), season_mix unused here.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

global uniform vec2 wind_dir;
global uniform float wind_strength;

uniform bool is_leaf = false;                       // leaf / grass cards: alpha scissor and backlight
uniform bool low_quality = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic;
uniform float uv_scale = 1.0;                       // bark: 1 / uv_metres along the trunk
uniform vec3 tint : source_color = vec3(1.0);       // per-instance colour variation is added on top (INSTANCE_CUSTOM.rgb)
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;
uniform float sway_amount = 0.35;                   // metres at the tips in a moderate wind
uniform float flutter_amount = 0.06;
uniform float backlight : hint_range(0.0, 1.0) = 0.35;
uniform float near_fade = 0.0;                      // metres: leaves nearer the camera thin out (0 = off; trees only)

void vertex() {
	float sway = COLOR.r;
	float flutter = COLOR.g;
	float phase = COLOR.b * 6.2831;
	vec3 wpos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = TIME + dot(wpos.xz, vec2(0.13, 0.07)) + phase;
	vec2 dir = normalize(wind_dir + vec2(0.0001));
	float gust = 0.6 + 0.4 * sin(t * 0.37) * sin(t * 0.23 + 1.3);
	float s = wind_strength * gust;
	// whole-tree lean and branch sway (bigger at the tips, grows with height)
	float bend = sway * sway * sway_amount * s;
	vec3 off = vec3(dir.x, 0.0, dir.y) * bend * (1.0 + 0.35 * sin(t * 1.7));
	off.y -= bend * bend * 0.15;
	// leaf flutter: fast, small, in all directions
	off += flutter * flutter_amount * s * vec3(sin(t * 7.3 + VERTEX.y * 3.0), sin(t * 9.1 + VERTEX.x * 2.0) * 0.6, cos(t * 8.2 + VERTEX.z * 3.0));
	// turn the world-space offset into local space
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
}

void fragment() {
	vec4 a = texture(albedo_tex, UV * uv_scale);
	if (is_leaf && a.a < alpha_cut) { discard; }
	if (is_leaf && near_fade > 0.0) {
		// close to the camera the crown thins out leaf by leaf, so a canopy at eye height never fills the view (shadows keep
		// it all): each leaf's own shade against the leaves round it says when it goes, and each branch goes a little sooner
		// or later, so what is left is whole leaves; the dither only softens their edges
		float k = clamp((length(VERTEX) - near_fade * 0.35) / (near_fade * 0.65), 0.0, 1.0);
		if (k < 1.0) {
			float leaf = dot(textureLod(albedo_tex, UV * uv_scale, 3.0).rgb, vec3(0.333));
			float round_it = dot(textureLod(albedo_tex, UV * uv_scale, 6.0).rgb, vec3(0.333));
			float goes = mix(clamp(0.5 - 0.9 * (leaf / max(round_it, 0.001) - 1.0), 0.0, 1.0), COLOR.b, 0.35);
			float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
			if (k * 1.1 < goes + 0.1 * ign) { discard; }
		}
	}
	ALBEDO = a.rgb * tint;
	if (low_quality) {
		ROUGHNESS = 0.85;
	} else {
		NORMAL_MAP = texture(normal_tex, UV * uv_scale).rgb;
		vec3 orm = texture(orm_tex, UV * uv_scale).rgb;
		AO = orm.r; ROUGHNESS = orm.g; METALLIC = 0.0;
	}
	if (is_leaf) {
		BACKLIGHT = a.rgb * backlight;              // light coming through the leaves
	}
}
