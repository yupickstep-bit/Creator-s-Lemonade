// People: skin, clothing, hair and armour on the pack's skinned bodies.
// Every people/armour mesh stores its REST-POSE position in UV (x, y) and UV2.x (z), so detail textures are
// projected triplanar in rest space: they stick to the cloth and skin while the body animates (no UV unwrap needed).
// Mode 0 = skin, 1 = cloth/leather/hair (one material, tinted), 2 = armour (three materials blended by vertex colour).
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform int mode = 1;
uniform bool low_quality = false;
// up to three surfaces: main (vertex colour R), secondary (G), trim (B)
uniform sampler2D albedo_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_a : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint_a : source_color = vec3(0.5);
uniform float metres_a = 0.4;
uniform float gain_a = 2.0;   // 2 for the grey, tintable sets; 1 for sets with their own colour (metals, bone)
uniform float metal_a = 0.0;
uniform sampler2D albedo_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_b : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint_b : source_color = vec3(0.3, 0.2, 0.12);
uniform float metres_b = 0.5;
uniform float gain_b = 2.0;   // 2 for the grey, tintable sets; 1 for sets with their own colour (metals, bone)
uniform float metal_b = 0.0;
uniform sampler2D albedo_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_c : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_c : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint_c : source_color = vec3(0.8, 0.65, 0.35);
uniform float metres_c = 0.5;
uniform float gain_c = 2.0;   // 2 for the grey, tintable sets; 1 for sets with their own colour (metals, bone)
uniform float metal_c = 1.0;
// skin
uniform vec3 skin_tone : source_color = vec3(0.78, 0.6, 0.48);
uniform vec3 lip_tone : source_color = vec3(0.6, 0.36, 0.34);
uniform vec3 brow_colour : source_color = vec3(0.12, 0.08, 0.05);
uniform vec4 face = vec4(1.6635, 1.6, 0.0215, 1.0);   // the head at rest, in metres: height of the eyes and of the mouth, half the mouth; how thick the brows are (people.gd FACE)
uniform float stubble : hint_range(0.0, 1.0) = 0.0;   // beard shadow on men's jaw (region 5)
uniform float scalp_shadow : hint_range(0.0, 1.0) = 0.0; // shaved-hair shadow (region 4)
uniform float wear : hint_range(0.0, 1.0) = 0.3;      // dirt and scuffs on clothes and armour
uniform vec3 eye_colour : source_color = vec3(0.03, 0.02, 0.015);   // creature eyes (mode 2)
uniform vec3 eye_emission : source_color = vec3(0.0);              // glowing creature eyes
uniform vec3 aura : source_color = vec3(0.0);   // gods: a faint glow and a bright rim
uniform float subsurface : hint_range(0.0, 1.0) = 0.35;
// skin only: body zones under clothes. bit n = zone n (0 head, 1 torso, 2 upper arms, 3 forearms, 4 hands, 5 hips, 6 thighs, 7 shins, 8 feet)
uniform int tuck_mask = 0;   // pulled 8 mm in, so skin never pokes through what is worn over it
uniform int hide_mask = 0;   // not drawn at all (legs under long robes and dresses, where walking would push them through)
uniform float skirt_y = 0.0;  // armour: the height its skirt of plates starts at (0: none). The rings were modelled inside the seat, so what is worn under them came through in patches: they are drawn in front only, from where they are no wider than the hips, or they stood out beside them from behind
uniform float top_y = 999.0;  // a loincloth under a coat: drawn from this height down, the coat's hem. A coat follows the body in between the legs, where the cloth hangs straight: it stood out through the coat's front

uniform float boot_y = 0.0;   // legs and trousers: what is inside the boots, below this height, isn't drawn. Toes stood out through the caps, and in another build than the boots' own the trousers through their sides

varying vec3 rpos;     // rest-pose position
varying vec3 rnrm;
varying vec4 part;     // how much of this skin is round the mouth, scalp, jaw, eyelashes. Never the code itself: blended across a
                       // triangle from skin (0) to jaw (5) it passes 1 and 3, and every face had dark lines on it
varying flat int zone;

void vertex() {
	rpos = vec3(UV.x, UV.y, UV2.x);
	// body: the code is region + 10 x zone. The glTF import stores every UV's V as 1 - v, so UV2.y holds 1 - code:
	// read straight, all bare skin took the lip tint (region 1, so the chosen skin tone barely showed) and the zones went
	// negative (no tuck or hide). The rest height in UV.y is flipped the same way; it only moves textures and wear.
	int code = int(round(1.0 - UV2.y));
	int r = code % 10;
	zone = code / 10;
	if (abs(UV.x) > 0.3 && zone != 2 && zone != 3) { zone = 4; }   // past the arm it is the hand: hanging at hip height, his fingers carry the hips' code and her thumbs the torso's, so a loincloth or a shift pulled them in to sticks
	part = vec4(float(r == 1), float(r == 4), float(r == 5), float(r == 6));
	rnrm = NORMAL;      // good enough for the triplanar weights (rest-ish orientation)
	if (mode == 0 && ((tuck_mask >> zone) & 1) == 1) { VERTEX -= NORMAL * 0.008; }
}

vec4 tri(sampler2D t, float m, vec3 w, vec3 rp) {
	vec3 p = rp / m;
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}

void fragment() {
	vec3 w = pow(abs(rnrm), vec3(3.0)); w /= (w.x + w.y + w.z);
	vec3 alb; vec3 nm = vec3(0.5, 0.5, 1.0); vec3 orm = vec3(1.0, 0.8, 0.0); float metal = 0.0;
	if (mode == 0) {
		if (((hide_mask >> zone) & 1) == 1) { discard; }
		if (zone >= 7 && 1.0 - rpos.y < boot_y) { discard; }
		vec3 d = tri(albedo_a, metres_a, w, rpos).rgb * 2.0;
		vec3 tone = skin_tone * mix(COLOR.rgb, vec3(1.0), min(part.x * 2.0, 1.0));   // the red baked in round the mouth is a square too
		tone = mix(tone, brow_colour, scalp_shadow * part.y);
		tone = mix(tone, brow_colour * 1.3, stubble * 0.55 * part.z);
		if (zone == 0 && rpos.z > 0.06) {
			// lips and brows by where they lie on the face: the codes mark a square round the mouth (1) and the eyelids (3)
			float h = 1.0 - rpos.y; float u = rpos.x / face.z;
			tone = mix(tone, lip_tone, 0.6 * part.x * (1.0 - smoothstep(0.8, 1.15, abs(h - face.y) / (0.0125 * max(1.0 - u * u, 0.0) + 0.0005))));
			float t = (abs(rpos.x) - 0.012) / 0.041; float thick = 0.0042 * face.w * (1.0 - 0.7 * t * t);
			float brow = 1.0 - smoothstep(thick - 0.0012, thick + 0.0012, abs(h - face.x - 0.0195 - 0.01625 * t + 0.01875 * t * t));
			tone = mix(tone, brow_colour * 0.8, 0.85 * brow * smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.85, 1.0, t)));
			if (part.w > 0.5) tone = mix(tone, brow_colour * 0.5, h > face.x ? 1.0 : 0.45);       // eyelashes, fainter below
		}
		alb = tone * d;
		if (!low_quality) { nm = tri(normal_a, metres_a, w, rpos).rgb; orm = tri(orm_a, metres_a, w, rpos).rgb; }
		SSS_STRENGTH = subsurface;
	} else {
		float below = skirt_y - 1.0 + rpos.y;
		if (1.0 - rpos.y > top_y || 1.0 - rpos.y < boot_y || (skirt_y > 0.0 && below > 0.0 && rpos.z < min(below * 4.0, 0.09))) { discard; }
		vec3 k = mode == 2 ? COLOR.rgb : vec3(1.0, 0.0, 0.0);
		k /= max(k.r + k.g + k.b, 0.001);
		vec3 a = tri(albedo_a, metres_a, w, rpos).rgb * gain_a * tint_a;
		alb = a * k.r; metal = metal_a * k.r;
		if (k.g > 0.001) { alb += tri(albedo_b, metres_b, w, rpos).rgb * gain_b * tint_b * k.g; metal += metal_b * k.g; }
		if (k.b > 0.001) { alb += tri(albedo_c, metres_c, w, rpos).rgb * gain_c * tint_c * k.b; metal += metal_c * k.b; }
		if (!low_quality) {
			nm = tri(normal_a, metres_a, w, rpos).rgb * k.r + tri(normal_b, metres_b, w, rpos).rgb * k.g + tri(normal_c, metres_c, w, rpos).rgb * k.b;
			orm = tri(orm_a, metres_a, w, rpos).rgb * k.r + tri(orm_b, metres_b, w, rpos).rgb * k.g + tri(orm_c, metres_c, w, rpos).rgb * k.b;
		}
		// wear: darker and rougher low down and in the folds
		float grime = wear * clamp(1.0 - rpos.y * 0.9, 0.0, 1.0);
		alb *= 1.0 - grime * 0.35;
		orm.g = clamp(orm.g + grime * 0.2, 0.0, 1.0);
	}
	if (mode == 2 && COLOR.a < 0.5) { alb = eye_colour; orm = vec3(1.0, 0.08, 0.0); metal = 0.0; }   // creature eyes
	ALBEDO = alb;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION = aura * (0.06 + 0.5 * rim);
	if (mode == 2 && COLOR.a < 0.5) EMISSION += eye_emission;
	if (!low_quality) { NORMAL_MAP = nm; AO = orm.r; }
	ROUGHNESS = orm.g;
	METALLIC = clamp(metal * max(orm.b, 0.6), 0.0, 1.0);
}
