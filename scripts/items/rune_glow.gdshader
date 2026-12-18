// Rune glow: rune-powered guns, Runed weapon parts, rune stones and Anelse Blades (Batch 5).
// A normal PBR surface (albedo / normal / ORM from a texture set) plus an emissive rune channel that pulses.
// Where the runes are:
//   mask_source 0 = rune_mask texture read with UV2 (white = glowing cut)
//   mask_source 1 = vertex colour red (paint the cuts in Blender, export with "Use vertex colour")
//   mask_source 2 = the whole surface glows (for a surface that is only rune strokes, the "rune" material slot)
// element (set from script; WeaponBuilder does it):
//   0 none (cold arcane), 1 fire, 2 frost, 3 poison, 4 shock, 5 holy, 6 void, 7 anelse (slow travelling glint)
// Guns: set "charge" 0..1 to run a bright band from charge_axis_min to charge_axis_max (local Y, metres)
// when firing, and "flare" for the muzzle flash moment (WeaponBuilder.fire_pulse does both).
// Low quality: low_quality = true drops the noise, normal map and rim and keeps a cheap sine pulse.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform bool use_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform bool use_normal_tex = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform bool use_orm_tex = false;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float roughness_base : hint_range(0.0, 1.0) = 0.45;
uniform float metallic_base : hint_range(0.0, 1.0) = 0.85;
uniform vec2 uv_scale = vec2(1.0, 1.0);

uniform int mask_source = 0;
uniform sampler2D rune_mask : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec4 rune_color : source_color = vec4(0.62, 0.78, 1.0, 1.0);
uniform float rune_energy : hint_range(0.0, 16.0) = 2.5;
uniform float pulse_speed = 0.35;                       // pulses per second
uniform float pulse_depth : hint_range(0.0, 1.0) = 0.45;
uniform int element = 0;
uniform float seed = 0.0;                              // per item, so two weapons do not pulse in step

uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float charge_axis_min = 0.0;
uniform float charge_axis_max = 0.5;
uniform float charge_width = 0.08;
uniform float flare : hint_range(0.0, 4.0) = 0.0;

uniform float rim_strength : hint_range(0.0, 2.0) = 0.25;   // faint rune-coloured rim on the whole item
uniform float void_absorb : hint_range(0.0, 1.0) = 0.6;     // void darkens the metal around the runes
uniform bool low_quality = false;

varying vec3 local_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
			mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	local_pos = VERTEX;
}

float rune_amount(vec2 uv2, vec4 col) {
	if (mask_source == 1) {
		return col.r;
	} else if (mask_source == 2) {
		return 1.0;
	}
	return texture(rune_mask, uv2).r;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 base = albedo_tint.rgb;
	if (use_albedo_tex) {
		base *= texture(albedo_tex, uv).rgb;
	}
	float ao = 1.0;
	float rough = roughness_base;
	float metal = metallic_base;
	if (use_orm_tex && !low_quality) {
		vec3 orm = texture(orm_tex, uv).rgb;
		ao = orm.r;
		rough = orm.g;
		metal = orm.b;
	}
	if (use_normal_tex && !low_quality) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}

	float m = clamp(rune_amount(UV2, COLOR), 0.0, 1.0);
	float t = TIME + seed * 7.31;
	float pulse = 1.0 - pulse_depth + pulse_depth * (0.5 + 0.5 * sin(6.2831853 * pulse_speed * t));
	vec3 col = rune_color.rgb;

	if (!low_quality) {
		vec2 q = local_pos.xy * 12.0 + vec2(seed * 3.1, 0.0);
		if (element == 1) {            // fire: flicker, embers climbing the runes, hotter (yellower) at the peaks
			float fl = vnoise(q + vec2(0.0, -t * 3.5));
			pulse *= 0.65 + 0.7 * fl;
			col = mix(col, vec3(1.0, 0.85, 0.4), smoothstep(0.7, 1.0, fl) * 0.6);
		} else if (element == 2) {     // frost: steady, small cold glints
			float g = step(0.985, hash12(floor(UV2 * 160.0) + floor(t * 2.0)));
			pulse = mix(pulse, 1.0, 0.5) + g * 1.5;
		} else if (element == 3) {     // poison: slow bubbles drifting down the runes
			float b = vnoise(q * 0.6 + vec2(0.0, t * 0.8));
			pulse *= 0.55 + 0.9 * smoothstep(0.35, 0.8, b);
		} else if (element == 4) {     // shock: crawling sparks and sharp strobes
			float s = step(0.86, vnoise(vec2(t * 18.0, seed)));
			float crawl = smoothstep(0.75, 1.0, vnoise(q * 2.0 + vec2(t * 9.0, -t * 5.0)));
			pulse = 0.55 + crawl * 1.4 + s * 2.0;
			col = mix(col, vec3(1.0), s * 0.6);
		} else if (element == 5) {     // holy: wide calm breathing, white at the top
			pulse = 0.8 + 0.35 * sin(6.2831853 * pulse_speed * 0.6 * t);
			col = mix(col, vec3(1.0, 0.98, 0.9), 0.35 * pulse);
		} else if (element == 6) {     // void: inverted, the runes swallow light between beats
			pulse = 1.15 - pulse;
			base *= 1.0 - void_absorb * m * (0.5 + 0.5 * pulse);
		} else if (element == 7) {     // anelse: a glint travels from guard to point
			float glint = exp(-pow((local_pos.y - mod(t * 0.45, 2.2) + 0.2) * 6.0, 2.0));
			pulse = pulse + glint * 2.5;
		}
	}

	// gun charge: a bright band runs breech -> muzzle along local Y
	float band = 0.0;
	if (charge > 0.0) {
		float y = mix(charge_axis_min, charge_axis_max, charge);
		band = (1.0 - smoothstep(0.0, charge_width, abs(local_pos.y - y))) * 3.0;
		band += step(local_pos.y, y) * 0.5;   // rings already passed stay lit
	}

	vec3 glow = col * rune_energy * m * (pulse + band + flare);
	if (!low_quality && rim_strength > 0.0) {
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		glow += col * rim * rim_strength * (0.5 + 0.5 * pulse) * min(rune_energy, 2.0);
	}

	ALBEDO = base * (1.0 - m * 0.6);   // cut runes are darker grooves when not glowing
	AO = ao;
	ROUGHNESS = rough;
	METALLIC = metal * (1.0 - m);
	EMISSION = glow;
}
