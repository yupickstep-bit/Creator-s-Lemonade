class_name UiTheme
## Part 52: the deep-blue theme (port of the original's v125 rthRGB/rthStr). Every menu, panel, button and HUD colour
## that was soot-brown, charcoal, ember orange or gold becomes a shade of deep blue, sky blue or ice. Colours that
## mean something stay: rarity, gems, elements, skills, health, and every picture (item icons, the map, monsters),
## since only flat colours and text are turned. The original does this to its HTML and canvas colours; here a small
## shader on the menus does the same rule per pixel. Settings: "Deep-blue theme" (off by default since 21 Dec 2026: the owner wants warm wood and gold; on as in the original before).

const SH := "shader_type canvas_item;
uniform bool on = true;
uniform vec3 prot[40];
uniform int nprot = 0;
vec3 hsl2rgb(float H, float S, float L) {
	float q = (1.0 - abs(2.0 * L - 1.0)) * S;
	float x = q * (1.0 - abs(mod(H / 60.0, 2.0) - 1.0));
	float m = L - q / 2.0;
	int i = int(floor(H / 60.0));
	vec3 a = i == 0 ? vec3(q, x, 0.0) : i == 1 ? vec3(x, q, 0.0) : i == 2 ? vec3(0.0, q, x) : i == 3 ? vec3(0.0, x, q) : i == 4 ? vec3(x, 0.0, q) : vec3(q, 0.0, x);
	return a + vec3(m);
}
vec3 turn(vec3 c) {
	for (int k = 0; k < nprot; k++) { if (distance(c, prot[k]) < 0.035) return c; }
	float mx = max(c.r, max(c.g, c.b)); float mn = min(c.r, min(c.g, c.b));
	float l = (mx + mn) / 2.0; float d = mx - mn;
	float s = d > 0.0 ? d / (1.0 - abs(2.0 * l - 1.0) + 1e-5) : 0.0;
	float h = 0.0;
	if (d > 0.0) {
		if (mx == c.r) h = mod((c.g - c.b) / d, 6.0); else if (mx == c.g) h = (c.b - c.r) / d + 2.0; else h = (c.r - c.g) / d + 4.0;
		h *= 60.0; if (h < 0.0) h += 360.0;
	}
	bool warm = h >= 8.0 && h <= 60.0 && s > 0.06;
	bool chr = s < 0.14 && l > 0.015 && l < 0.36;
	bool dark = l < 0.13 && s < 0.45 && !(h >= 90.0 && h <= 330.0 && s > 0.25);
	if (!(warm || chr || dark)) return c;
	float H; float S; float L = l;
	if (l < 0.3) { H = 222.0; S = min(0.78, max(0.5, s * 1.2 + 0.35)); L = l * 1.08; }
	else if (l < 0.56) { H = 217.0; S = min(0.72, max(0.42, s + 0.25)); }
	else if (s > 0.55) { H = 212.0 - clamp((h - 30.0) / 25.0, 0.0, 1.0) * 10.0; S = min(1.0, s * 0.9); L = min(0.86, l + 0.03); }
	else { H = 214.0; S = min(0.62, max(0.22, s + 0.12)); }
	return hsl2rgb(H, S, L);
}
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	if (on && max(abs(t.r - 1.0), max(abs(t.g - 1.0), abs(t.b - 1.0))) < 0.06) {
		vec3 base = COLOR.rgb / max(t.rgb, vec3(0.001));
		COLOR.rgb = turn(clamp(base, 0.0, 1.0)) * t.rgb;
	}
}"

static var mat: ShaderMaterial = null


static func material() -> ShaderMaterial:
	if mat != null: return mat
	var sh := Shader.new(); sh.code = SH
	mat = ShaderMaterial.new(); mat.shader = sh
	var P: Array = []
	for c in DB.RC: P.append(Color(c))
	for k in DB.EL: P.append(Color(DB.EL[k].c))
	for k in Skills.RSK: P.append(Color(Skills.RSK[k].c))
	for c in ["#b8ff8a", "#3ab03a", "#ffd84a", "#ff3a2a", "#7de07d", "#5fd35f", "#ff4d6d", "#e8344e", "#ff8a8a", "#ff6a7a", "#ff9ad8", "#ff6af0", "#c46bff", "#e8414f", "#d33a3a"]: P.append(Color(c))
	var V := PackedVector3Array()
	for c in P.slice(0, 40): V.append(Vector3(c.r, c.g, c.b))
	mat.set_shader_parameter("prot", V); mat.set_shader_parameter("nprot", V.size())
	return mat


## put the theme on the game's menus and HUD (or take it off)
## (the world map is left out: it is a picture, a dark atlas in warm inks, task #50)
static func apply(g) -> void:
	var on: bool = Settings.val("blueTheme") != false
	var m := material()
	m.set_shader_parameter("on", on)
	for n in [g.hud, g.inv, g.stations, g.book, g.settings_ui, g.talk_ui, g.forge_ui, g.craft, g.elev_ui, g.realm_ui, g.net_ui, g.lounge, g.title]:
		if n != null and is_instance_valid(n): _put(n, m)
	# Godot's own controls (talk, settings, multiplayer, admin, loading screen) wear the game's look too (task #30)
	var T := UIKit.theme()
	for n in [g.talk_ui, g.settings_ui, g.net_ui, g.final.lay if g.final != null else null]:
		if n != null and is_instance_valid(n): _dress(n, T)


## the game's theme on every top control under n, and the heading face on big labels
static func _dress(n: Node, T: Theme) -> void:
	if n is Control and n.theme != T and not (n.get_parent() is Control and n.get_parent().theme == T): n.theme = T
	if n is Label and n.has_theme_font_size_override("font_size") and n.get_theme_font_size("font_size") >= UIFont.TITLE_FROM and not n.has_theme_font_override("font"):
		n.add_theme_font_override("font", UIFont.title())
	for c in n.get_children(): _dress(c, T)


static func _put(n: Node, m: Material) -> void:
	if n is CanvasItem and (n.material == null or n.material == mat): n.material = m
	for c in n.get_children(): _put(c, m)
