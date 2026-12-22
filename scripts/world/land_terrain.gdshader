// Land ground: four materials blended on any terrain mesh, no UVs needed (world-space triplanar).
//   ground   the main surface            ground2  patches of a second surface (noise)
//   path     roads and tracks            cliff    steep slopes
// Path is painted into the mesh's vertex colour RED channel (0 = no path, 1 = path), or leave it black.
// Extra patches can be forced with vertex colour GREEN (1 = ground2). On Low quality set `low_quality` = true and
// give only the albedo textures (low/albedo.png, shading painted in).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform bool low_quality = false;
uniform sampler2D ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ground_metres = 3.0;
uniform sampler2D ground2_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground2_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground2_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ground2_metres = 3.0;
uniform sampler2D path_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float path_metres = 3.0;
uniform sampler2D cliff_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cliff_metres = 6.0;
// the wet band at a shore (Creator's Lemonade, task 49): wet sand or mud, darker and glossier near the water.
// Albedo only (one more sampler), so the low tier stays cheap. Off unless use_vertex_masks (UV.y is the mask).
uniform bool has_shore = false;
uniform sampler2D shore_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float shore_metres = 3.0;
uniform float wet_dark : hint_range(0.0, 1.0) = 0.35;
uniform float wet_rough : hint_range(0.0, 1.0) = 0.22;
uniform sampler2D patch_noise : hint_default_white, repeat_enable;   // any tileable grey noise (a NoiseTexture2D works)
uniform float patch_metres = 40.0;
uniform float patch_amount : hint_range(0.0, 1.0) = 0.35;
uniform float cliff_start : hint_range(0.0, 1.0) = 0.55;            // 0 = flat, 1 = vertical
uniform float cliff_end : hint_range(0.0, 1.0) = 0.72;
uniform vec3 tint : source_color = vec3(1.0);
// Creator's Lemonade (scripts/wild.gd): masks come from the chunk mesh instead of the vertex colour:
// UV2.x path, UV2.y rock (mountains), UV.x snow (peaks); COLOR is the old land colour, used only for its
// brightness against base_col (shade, darker water beds). top_only samples ground layers from above (cheaper).
uniform bool use_vertex_masks = false;
uniform vec3 base_col = vec3(0.5);
uniform bool top_only = false;

varying vec3 wpos;
varying vec3 wnrm;
varying vec4 vmask;
varying float wet;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wet = use_vertex_masks ? clamp(UV.y, 0.0, 1.0) : 0.0;
	vmask = use_vertex_masks ? vec4(UV2.x, UV2.y, UV.x, dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)) / max(0.02, dot(base_col, vec3(0.3, 0.59, 0.11)))) : vec4(COLOR.r, 0.0, 0.0, 1.0);
}

// triplanar sample of one map
vec4 tri(sampler2D t, float metres, vec3 w, vec3 wp) {
	vec3 p = wp / metres;
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}
// triplanar normal (whiteout blend), returned in world space
vec3 tri_n(sampler2D t, float metres, vec3 w, vec3 wp, vec3 wn) {
	vec3 p = wp / metres;
	vec3 nx = texture(t, p.zy).xyz * 2.0 - 1.0;
	vec3 ny = texture(t, p.xz).xyz * 2.0 - 1.0;
	vec3 nz = texture(t, p.xy).xyz * 2.0 - 1.0;
	vec3 n = wn;
	vec3 a = vec3(nx.xy + n.zy, abs(nx.z) * n.x).zyx;
	vec3 b = vec3(ny.xy + n.xz, abs(ny.z) * n.y).xzy;
	vec3 c = vec3(nz.xy + n.xy, abs(nz.z) * n.z);
	return normalize(a * w.x + b * w.y + c * w.z);
}

void fragment() {
	vec3 wc = pow(abs(wnrm), vec3(4.0)); wc /= (wc.x + wc.y + wc.z);
	vec3 w = top_only ? vec3(0.0, 1.0, 0.0) : wc;          // ground, patches and paths
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
	float m_cliff = max(smoothstep(cliff_start, cliff_end, slope), use_vertex_masks ? clamp(vmask.y, 0.0, 1.0) : 0.0);
	float nz = texture(patch_noise, wpos.xz / patch_metres).r;
	float m_g2 = max(smoothstep(1.0 - patch_amount - 0.08, 1.0 - patch_amount + 0.08, nz), use_vertex_masks ? 0.0 : COLOR.g);
	float m_path = clamp(vmask.x, 0.0, 1.0) * (1.0 - m_cliff);

	vec3 col = mix(tri(ground_albedo, ground_metres, w, wpos).rgb, tri(ground2_albedo, ground2_metres, w, wpos).rgb, m_g2);
	col = mix(col, tri(path_albedo, path_metres, w, wpos).rgb, m_path);
	float m_shore = has_shore ? smoothstep(0.0, 0.6, wet) * (1.0 - m_cliff) : 0.0;
	if (m_shore > 0.0) { col = mix(col, tri(shore_albedo, shore_metres, w, wpos).rgb, m_shore); }
	col = mix(col, tri(cliff_albedo, cliff_metres, wc, wpos).rgb, m_cliff);
	float m_dark = smoothstep(0.45, 1.0, wet);   // the waterline darkens, rock included
	col *= 1.0 - wet_dark * m_dark;
	if (use_vertex_masks) {
		col *= clamp(1.0 + (vmask.w - 1.0) * 0.5, 0.55, 1.12);   // half the old shade, so the texture reads
		float lum = dot(col, vec3(0.3, 0.59, 0.11));
		col = mix(col, vec3(0.86, 0.9, 0.95) * (0.75 + lum * 0.6), clamp(vmask.z, 0.0, 1.0));
	}
	float m_snow = use_vertex_masks ? clamp(vmask.z, 0.0, 1.0) : 0.0;
	ALBEDO = col * mix(tint, vec3(1.0), max(m_path, max(m_cliff, m_snow)));   // a land's green tint is for its grass: it hid the plains' roads and made the snow on their peaks mint

	if (low_quality) {
		ROUGHNESS = mix(0.9, wet_rough, m_dark);
	} else {
		vec3 orm = mix(tri(ground_orm, ground_metres, w, wpos).rgb, tri(ground2_orm, ground2_metres, w, wpos).rgb, m_g2);
		orm = mix(orm, tri(path_orm, path_metres, w, wpos).rgb, m_path);
		orm = mix(orm, tri(cliff_orm, cliff_metres, wc, wpos).rgb, m_cliff);
		AO = orm.r; ROUGHNESS = mix(mix(orm.g, 0.6, m_shore), wet_rough, m_dark); METALLIC = orm.b;
		vec3 n = normalize(mix(tri_n(ground_normal, ground_metres, w, wpos, wnrm), tri_n(ground2_normal, ground2_metres, w, wpos, wnrm), m_g2));
		n = normalize(mix(n, tri_n(path_normal, path_metres, w, wpos, wnrm), m_path));
		n = normalize(mix(n, wnrm, m_shore * 0.7));   // sand and mud lie smoother than grass
		n = normalize(mix(n, tri_n(cliff_normal, cliff_metres, wc, wpos, wnrm), m_cliff));
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
}
