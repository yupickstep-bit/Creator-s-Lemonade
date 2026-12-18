shader_type spatial;
render_mode cull_disabled;
// The original's weapon models (port of hwPatch): each vertex carries its part's colour and a material role in UV2.x;
// the role picks one cell of a 3×2 atlas (blade, dark metal, trim, wood, leather, gem), shaded by the vertex colour.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D natlas : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool use_normal = true;
varying float role;

void vertex() {
	role = UV2.x;
}

void fragment() {
	float t = role > 6.5 ? 5.0 : (role > 5.5 ? 4.0 : role);
	t = floor(t + 0.5);
	vec2 o = vec2(mod(t, 3.0), 1.0 - floor(t / 3.0));
	vec2 u = (o + 0.015 + fract(UV) * 0.97) / vec2(3.0, 2.0);
	u.y = 1.0 - u.y;
	vec4 c = textureLod(atlas, u, 0.0);
	vec3 vc = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = vc * c.rgb * 1.25;
	bool metal = role < 2.5 || (role > 4.5 && role < 5.5);
	METALLIC = metal ? 0.65 : 0.0;
	ROUGHNESS = clamp(1.0 - c.a * 0.9, 0.18, 0.95);
	SPECULAR = 0.5;
	if (use_normal) NORMAL_MAP = textureLod(natlas, u, 0.0).rgb;
}
