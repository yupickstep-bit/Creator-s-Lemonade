// Water for lakes, rivers and the sea: two scrolling wave normal maps, depth colour from the scene depth,
// shore foam, Fresnel reflection of the sky, gentle vertex waves on Medium/High.
// Put it on a subdivided PlaneMesh (Low: 4x4, Medium: 32x32, High: 128x128 subdivisions).
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

uniform sampler2D normal_a : hint_normal, repeat_enable, filter_linear_mipmap;   // assets/textures/water/normal_a.png
uniform sampler2D normal_b : hint_normal, repeat_enable, filter_linear_mipmap;   // assets/textures/water/normal_b.png
uniform sampler2D foam_tex : repeat_enable, filter_linear_mipmap;              // assets/textures/water/foam.png
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.12, 0.26, 0.26);
uniform vec3 deep : source_color = vec3(0.01, 0.04, 0.06);
uniform float depth_fade = 3.0;            // metres until the water is fully the deep colour
uniform float foam_width = 0.6;            // metres of foam at the shore
uniform float wave_height = 0.12;          // vertex waves (0 on Low)
uniform float wave_speed = 0.6;
uniform float normal_scale = 0.12;         // 1 / metres for normal_a
uniform bool refraction = true;            // off on Low
uniform bool vertex_tint = false;          // Creator's Lemonade: each land's water colour comes in the vertex colour (shallow; deep = shallow * deep_k)
uniform float deep_k = 0.3;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	float w = sin(wpos.x * 0.35 + t) * 0.5 + sin(wpos.z * 0.27 + t * 1.3) * 0.35 + sin((wpos.x + wpos.z) * 0.6 + t * 1.9) * 0.15;
	VERTEX.y += w * wave_height;
}

void fragment() {
	float t = TIME * wave_speed;
	vec2 uv1 = wpos.xz * normal_scale + vec2(t * 0.02, t * 0.013);
	vec2 uv2 = wpos.xz * normal_scale * 2.7 - vec2(t * 0.031, -t * 0.017);
	vec3 n = mix(texture(normal_a, uv1).rgb, texture(normal_b, uv2).rgb, 0.5);   // NORMAL_MAP takes the 0..1 encoded value, so no normalize
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 0.8;
	// how deep the water is here: scene depth behind the surface minus the surface depth
	float zs = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, zs, 1.0);
	behind.xyz /= behind.w;
	float thickness = max(0.0, VERTEX.z - behind.z);
	float k = clamp(thickness / depth_fade, 0.0, 1.0);
	if (vertex_tint) { k = max(k, 1.0 - COLOR.a); thickness = mix(foam_width * 3.0, 0.0, COLOR.a); }   // the game marks the shore in the vertex alpha
	vec3 sh = vertex_tint ? COLOR.rgb : shallow;
	vec3 water = mix(sh, vertex_tint ? COLOR.rgb * deep_k : deep, k);
	if (refraction) {
		vec2 off = (n.xy - 0.5) * 0.03 * (1.0 - k);
		vec3 under = texture(screen_tex, SCREEN_UV + off).rgb;
		water = mix(under * sh * 2.2, water, clamp(k * 1.4, 0.0, 1.0));
	}
	float foam = (1.0 - smoothstep(0.0, foam_width, thickness)) * texture(foam_tex, uv1 * 3.0).r;
	ALBEDO = mix(water, vec3(0.85, 0.9, 0.9), clamp(foam * 1.6, 0.0, 1.0));
	ROUGHNESS = mix(0.04, 0.6, foam);
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
