extends Node3D
class_name World2
## Part 49: the world and its towns, finishing what was left (ports of rme* (the map you uncover, waypoints and their
## beams), gFar* (the far view), rwx* (seeded rain that people react to), ww* (danger warnings, the signpost at the
## gate, land danger on the big map, the roads out of Aldmoor), SWING/addGate (Aldmoor's west gate swings open),
## fdFauna for the town (hens, cats, dogs, goats, pigs, sheep, a cow and a horse in Aldmoor), campFallTick/
## campOccupy/campRetakeCheck (warcamps that fall to the Voidbringers and can be won back) and compD/compTick
## (a guild member who travels with you)).

const FOG_C := 32
const WPC := ["#ff5a5a", "#5ab8ff", "#7de07d", "#ffd84a", "#c88aff", "#ff9a3a", "#4ae0d0", "#ffffff"]

var g
# the map you uncover
var fog_n := 0
var fog: PackedByteArray = PackedByteArray()
var fog_img: Image
var fog_tex: ImageTexture
var fog_dirty := true
var fog_save := false
var fog_t := 0.0
var wp: Array = []
var beams: Array = []
# the far view
var far_root: Node3D = null
var far_plane: MeshInstance3D = null
var far_trees: MultiMeshInstance3D = null
var far_boxes: MultiMeshInstance3D = null
var far_mat: ShaderMaterial = null
var tree_mat: ShaderMaterial = null
var far_c = null
# rain, warnings, the sign, the gate, animals, camps, companions
var rain_k := 0.0
var no_wx := false             # tests and pictures can hold the weather still
var warned := {}
var last_land := ""
var sign: Node3D = null
var gate_open := 0.0
var animals: Array = []
var amesh := {}
var amat: StandardMaterial3D
var camp_ra := {}
var comp = null              # the ally dictionary in roads.allies
var comp_t := 0.0
var cler_t := 0.0


func _ready() -> void: pass


# ================================================================ the map you uncover (rmeInit, rmeReveal, rmeSave)

func fog_init() -> void:
	if fog_n > 0: return
	fog_n = ceili(12672.0 / FOG_C)
	fog = PackedByteArray(); fog.resize(fog_n * fog_n)
	var P: Dictionary = g.prog
	if P.has("rmapE"):
		var b := Marshalls.base64_to_raw(str(P.rmapE)); var n0: int = int(P.get("rmapN", fog_n))
		for i in b.size():
			var v: int = b[i]
			if v == 0: continue
			for k in 8:
				if v & (1 << k):
					var q := i * 8 + k; var x := q % n0; var z := q / n0
					if x < fog_n and z < fog_n: fog[z * fog_n + x] = 1
	else:
		# an older save: what you have already found is known
		var RD: Dictionary = P.get("rstD", {})
		for id in RD:
			var sp = Structs.by.get(id)
			if sp != null and not RD[id].get("hint", false): reveal(sp.x, sp.z, 60.0)
		for h in Realms.homes:
			if g.places.home_owned(h.id): reveal(h.x, h.z, 60.0)
	reveal(Wild.KX + 24, Wild.KZ + 22, 140.0)   # Aldmoor and its gate are known from the start
	wp = (P.get("rwp", []) as Array).duplicate(true)
	fog_img = Image.create(fog_n, fog_n, false, Image.FORMAT_RGBA8)
	fog_dirty = true


func reveal(x: float, z: float, r: float) -> void:
	var n := fog_n; var C := FOG_C
	var c0 := maxi(0, floori((x - r) / C)); var c1 := mini(n - 1, floori((x + r) / C))
	var d0 := maxi(0, floori((z - r) / C)); var d1 := mini(n - 1, floori((z + r) / C))
	for j in range(d0, d1 + 1):
		for i in range(c0, c1 + 1):
			if fog[j * n + i]: continue
			if Vector2(i * C + C / 2.0 - x, j * C + C / 2.0 - z).length() <= r + C * 0.5: fog[j * n + i] = 1; fog_dirty = true; fog_save = true


func known(x: float, z: float) -> bool:
	if fog_n == 0: return true
	var i := floori(x / FOG_C); var j := floori(z / FOG_C)
	return i >= 0 and j >= 0 and i < fog_n and j < fog_n and fog[j * fog_n + i] != 0


func fog_store() -> void:
	if fog_n == 0: return
	var b := PackedByteArray(); b.resize(ceili(fog_n * fog_n / 8.0))
	for i in range(0, fog_n * fog_n, 8):
		var v := 0
		for k in 8:
			if i + k < fog.size() and fog[i + k]: v |= 1 << k
		b[i / 8] = v
	g.prog.rmapE = Marshalls.raw_to_base64(b); g.prog.rmapN = fog_n; g.prog.rwp = wp.duplicate(true)
	fog_save = false


func fog_texture() -> ImageTexture:
	if fog_dirty or fog_tex == null:
		var D := PackedByteArray(); D.resize(fog_n * fog_n * 4)
		var fc := Atlas.col("fog", "#1a140e"); var fa := int(Atlas.num("fog_a", 255))   # the atlas's dark stain (task #50)
		var r8 := fc.r8; var g8 := fc.g8; var b8 := fc.b8
		for k in fog_n * fog_n:
			D[k * 4] = r8; D[k * 4 + 1] = g8; D[k * 4 + 2] = b8; D[k * 4 + 3] = 0 if fog[k] else fa
		fog_img.set_data(fog_n, fog_n, false, Image.FORMAT_RGBA8, D)
		if fog_tex == null: fog_tex = ImageTexture.create_from_image(fog_img)
		else: fog_tex.update(fog_img)
		fog_dirty = false
	return fog_tex


## right-click on the big map: place a waypoint, or take one away (rmeClick)
func waypoint_at(x: float, z: float, pick_r: float) -> String:
	for i in wp.size():
		if Vector2(wp[i].x - x, wp[i].z - z).length() < pick_r:
			wp.remove_at(i); fog_save = true; beams_build(); return "Waypoint removed."
	if wp.size() >= 8: return "You can have 8 waypoints. Right-click one to remove it first."
	wp.append({"x": roundi(x), "z": roundi(z)}); fog_save = true; beams_build()
	return "Waypoint %d placed. A beam of light marks it out in the world." % wp.size()


func beams_build() -> void:
	for b in beams: if is_instance_valid(b): b.queue_free()
	beams = []
	if not g.in_wild or g.in_cave: return
	for i in wp.size():
		var m := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 3.0; cm.bottom_radius = 3.0; cm.height = 160.0; cm.cap_top = false; cm.cap_bottom = false; cm.radial_segments = 10
		var mt := StandardMaterial3D.new(); mt.albedo_color = Color(WPC[i % WPC.size()], 0.35); mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mt.cull_mode = BaseMaterial3D.CULL_DISABLED; mt.no_depth_test = false; mt.disable_fog = true
		m.mesh = cm; m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(float(wp[i].x) + 0.5, 80.0, float(wp[i].z) + 0.5); add_child(m); beams.append(m)


## the big map: every land's name and its starting danger, and the roads from Aldmoor (wwLandCells, the map hook)
func map_extra(M) -> void:
	var a0: Vector2 = M.to_screen(Vector2(Wild.WC, Wild.WC))
	for id in Realms.K:
		var k: Dictionary = Realms.K[id]
		_dash(M, a0, M.to_screen(Vector2(k.x, k.z)), Color(Atlas.col("ink"), 0.55))
	var done := {}
	for j in 4:
		for i in 4:
			var bk: String = Wild.LANDK[Wild.LGRID[j][i]]
			if bk == "sea" or done.has(bk): continue
			done[bk] = true
			var c := Vector2(Wild.LOFS + (i + 0.5) * Wild.WB, Wild.LOFS + (j + 0.5) * Wild.WB)
			if bk == "shattered": c = Vector2(Wild.LOFS + 3.0 * Wild.WB, Wild.LOFS + 3.0 * Wild.WB)
			if bk == "wyrm": c = Vector2(Wild.LOFS + 3.5 * Wild.WB, Wild.LOFS + 1.0 * Wild.WB)
			_lv(M, bk, M.to_screen(c))
	for bk in Wild.NEWC:
		var q: Array = Wild.NEWC[bk]
		_lv(M, bk, M.to_screen(Vector2(Wild.LOFS + (q[0] + 0.25 + q[2] * 0.5) * Wild.WB, Wild.LOFS + (q[1] + 0.5) * Wild.WB)))


func _lv(M, bk: String, s: Vector2) -> void:
	var lv := land_lv(bk)
	M._txt(s + Vector2(0, -64), Wild.WNAME.get(bk, g.story.land_name(bk)), 17, Color(1, 1, 1, 0.8), true, true)   # above the kingdom's own name
	# the danger keeps its colours (light lettering: it often sits on the dark stain, where dark ink would lose them)
	M._ui_txt(s + Vector2(0, -48), "up to 20" if bk == "plains" else "danger %d+" % lv, 13, Color("#b8f0a0") if bk == "plains" else (Color("#ff9a7a") if lv >= 60 else (Color("#f0d080") if lv >= 40 else Color("#e8e0c8"))))


func _dash(M, a: Vector2, b: Vector2, c: Color) -> void:
	var L := (b - a).length(); var d := (b - a) / maxf(1.0, L); var t := 0.0
	while t < L:
		M.draw_line(a + d * t, a + d * minf(L, t + 7.0), c, 2.0); t += 12.0


func land_lv(bk: String) -> int:
	if g.craft.WBASE.has(bk): return int(g.craft.WBASE[bk].lv)
	return int(Lands.L(bk).get("lv", 1))


# ================================================================ the far view (gFarBuild, gFarRing, gFarTick, gFarFog)

const FAR_SH := "shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D map : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_map = true;
uniform vec4 hole = vec4(1e9, 1e9, -1e9, -1e9);
varying vec3 wp;
varying vec3 col;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; col = COLOR.rgb; }
void fragment() {
	if (wp.x > hole.x && wp.x < hole.z && wp.z > hole.y && wp.z < hole.w) discard;
	ALBEDO = use_map ? texture(map, UV).rgb * 0.92 : col;
	ROUGHNESS = 1.0;
}"


func far_d() -> float:
	var d := 2200.0 * clampf(float(g.view_k), 0.5, 1.6)
	if g.sky and g.sky.weather in ["rain", "snow", "dust", "ash"]: d *= lerpf(1.0, 0.35, float(g.sky.wx_k))
	return d


func far_on() -> bool:
	return g.in_wild and not g.in_cave and not Wild.deep and g.realm_world.in_dun == "" and Settings.val("farview") != false


func far_build() -> void:
	if far_root != null: return
	if not g.worldmap.ready_map(): return
	far_root = Node3D.new(); add_child(far_root)
	var sh := Shader.new(); sh.code = FAR_SH
	far_mat = ShaderMaterial.new(); far_mat.shader = sh
	var img: Image = g.worldmap.img.duplicate(); img.generate_mipmaps()
	far_mat.set_shader_parameter("map", ImageTexture.create_from_image(img))
	var S := float(g.worldmap.SZ * g.worldmap.TPP)
	far_plane = MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(S, S); pm.subdivide_width = 0; pm.subdivide_depth = 0
	far_plane.mesh = pm; far_plane.material_override = far_mat; far_plane.position = Vector3(S / 2.0, -0.7, S / 2.0)
	far_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; far_plane.extra_cull_margin = 16384.0
	far_root.add_child(far_plane)
	tree_mat = ShaderMaterial.new(); tree_mat.shader = sh; tree_mat.set_shader_parameter("use_map", false)
	var cone := CylinderMesh.new(); cone.top_radius = 0.0; cone.bottom_radius = 1.0; cone.height = 1.0; cone.radial_segments = 6
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = cone; mm.instance_count = 7000; mm.visible_instance_count = 0
	far_trees = MultiMeshInstance3D.new(); far_trees.multimesh = mm; far_trees.material_override = tree_mat; far_trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far_trees.extra_cull_margin = 4096.0; far_root.add_child(far_trees)
	_far_boxes()


## castles, kingdoms and towns as plain blocks you can see from far away (gFarBoxes)
func _far_boxes() -> void:
	var T: Array = []
	var put := func(x: float, y: float, z: float, w: float, h: float, d: float, c: String) -> void: T.append([Transform3D(Basis.from_scale(Vector3(w, h, d)), Vector3(x, y + h / 2.0, z)), Color(c)])
	var castle := func(cx: float, cz: float, s: float, wall: String, roof: String) -> void:
		var h := s / 2.0
		for q in [[cx, cz - h, s, 1.4], [cx, cz + h, s, 1.4], [cx - h, cz, 1.4, s], [cx + h, cz, 1.4, s]]: put.call(q[0], 0.0, q[1], q[2], 4.5, q[3], wall)
		for sx in [-1, 1]:
			for sz in [-1, 1]: put.call(cx + sx * h, 0.0, cz + sz * h, 3.4, 9.0, 3.4, wall); put.call(cx + sx * h, 9.0, cz + sz * h, 3.8, 2.6, 3.8, roof)
		put.call(cx, 0.0, cz - h * 0.35, 10.0, 13.0, 8.0, wall); put.call(cx, 13.0, cz - h * 0.35, 10.6, 4.0, 8.6, roof)
	castle.call(Wild.KX + 40.0, Wild.KZ + 40.0, 78.0, "#e0dad0", "#3a4a6a")
	for id in Realms.K:
		var k: Dictionary = Realms.K[id]
		castle.call(float(k.x), float(k.z), 46.0, "#9a9286", {"thornwood": "#3a6a2a", "frosthelm": "#6a90b8", "cindergate": "#8a2a1a", "lumenspire": "#d8c890", "sandhaven": "#c08a40"}.get(id, "#5a4a3a"))
	for t in Realms.towns:
		for i in 5:
			var a: float = i * 1.26 + fmod(float(t.x), 7.0); var r := 7.0 + i * 2.0
			put.call(t.x + cos(a) * r, 0.0, t.z + sin(a) * r, 4.0, 2.8, 4.0, "#c8b8a0"); put.call(t.x + cos(a) * r, 2.8, t.z + sin(a) * r, 4.4, 1.5, 4.4, "#8a3a2a")
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = BoxMesh.new(); mm.instance_count = T.size()
	for i in T.size(): mm.set_instance_transform(i, T[i][0]); mm.set_instance_color(i, T[i][1])
	far_boxes = MultiMeshInstance3D.new(); far_boxes.multimesh = mm; far_boxes.material_override = tree_mat; far_boxes.extra_cull_margin = 16384.0
	far_boxes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; far_root.add_child(far_boxes)


## the ring of tree clumps around you, rebuilt in steps as you walk (gFarRing)
func _far_ring(cx: float, cz: float) -> void:
	far_c = Vector2(cx, cz)
	var mm := far_trees.multimesh; var n := 0; var GC := 10.0; var GN := 100
	var ox := cx - GN * GC / 2.0; var oz := cz - GN * GC / 2.0
	for j in GN:
		for i in GN:
			if n >= mm.instance_count: break
			var x := ox + i * GC + 5.0; var z := oz + j * GC + 5.0
			var k := Wild.land_at(x, z)
			if k == "" or k == "sea" or k == "desert": continue
			var B: Dictionary = Wild.WBIO.get(k, Wild.WBIO.plains)
			var h := float(abs(hash(Vector2i(int(x), int(z)))) % 100000) / 100000.0
			if h > minf(0.85, float(B.get("trees", 1.0)) * (0.36 if k == "forest" else 0.16)): continue
			var s := 3.0 + h * 7.0; var ht := (7.0 if k == "frost" else (4.0 if k == "hell" else 5.5)) + h * 7.0
			ht *= 1.6
			mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(s, ht, s)), Vector3(x + (h - 0.5) * 6.0, ht / 2.0 - 0.6, z + (fmod(h * 7.0, 1.0) - 0.5) * 6.0)))
			var tc: String = {"pine": "#2e5a46", "dead": "#3a2a20", "crystal": "#8ab8d8"}.get(str(B.get("tree", "")), "#24521f" if k == "forest" else "#2f6a28")
			mm.set_instance_color(n, Color(tc) * (0.85 + h * 0.3)); n += 1
	mm.visible_instance_count = n


func far_tick() -> void:
	var on := far_on()
	if not on:
		if far_root: far_root.visible = false
		return
	if far_root == null: far_build()
	if far_root == null: return
	far_root.visible = true
	var p = g.player
	if far_c == null or Vector2(p.x - far_c.x, p.z - far_c.y).length() > 160.0: _far_ring(roundf(p.x / 10.0) * 10.0, roundf(p.z / 10.0) * 10.0)
	# the hole where the detailed ground is
	var ci := floori(p.x / Wild.CH); var cj := floori(p.z / Wild.CH); var r := Wild.RADIUS
	var hole := Vector4((ci - r) * Wild.CH, (cj - r) * Wild.CH, (ci + r + 1) * Wild.CH, (cj + r + 1) * Wild.CH)
	far_mat.set_shader_parameter("hole", hole); tree_mat.set_shader_parameter("hole", hole)


## fog pushed far out while the far view shows (gFarFog); game._view_fog calls this
func far_fog(env: Environment) -> void:
	if not far_on() or far_root == null: return
	var D := far_d()
	env.fog_depth_begin = maxf(env.fog_depth_begin, 60.0 + D * 0.05)
	env.fog_depth_end = maxf(env.fog_depth_end, D)


# ================================================================ seeded rain that people react to (rwxPlan, rwxWant, rwxLine)

func rain_plan(day: int):
	var h: int = Talk.h32("rain:" + str(day))
	return {"a": 9 + (h >> 8) % 9} if h % 100 < 28 else null


func rain_want() -> bool:
	var day: int = g.people.day(); var hr: float = g.people.hour()
	var p = rain_plan(day)
	if p == null: return false
	var ln: int = 3 + ((Talk.h32("rl:" + str(day)) >> 4) % 4)
	return hr >= p.a and hr < p.a + ln


func raining() -> bool: return rain_k > 0.4


## the weather the sky should have where you are, or "" to let the land choose
func weather_for(bk: String) -> String:
	if g.in_town or bk in ["plains", "forest", "verdant", "thunder", "drowned", "battle"]:
		return "rain" if rain_want() else ("clear" if g.in_town else "")
	return ""


func rain_line(sty: String) -> String:
	if raining(): return Talk.p(["Raining. Obviously.", "Wet. Like always."] if sty == "gruff" else ["It's pouring! Best stay under a roof.", "Rain again. The market will be empty.", "Listen to that rain. Good day for the tavern."])
	var p = rain_plan(g.people.day())
	if p != null and g.people.hour() < p.a: return Talk.p(["Clouds coming in. It will rain later, I think.", "Smells like rain this afternoon."])
	return Talk.p(["A fine dry day.", "Clear skies today.", "Not a cloud, nearly."])


## plans follow the weather and danger: rain sends people under a roof; monsters in town send them home
func plan_hook(f: Dictionary, p: Dictionary) -> Dictionary:
	if raining() and not p.get("k", "") in ["home", "away", "goal"]:
		var R := RandomNumberGenerator.new(); R.seed = Talk.h32(f.fid + ":rain")
		return {"k": "shelter", "at": ["tavern", "chapel", "tavern", "castle"][R.randi() % 4]}
	return p


func danger_tick() -> void:
	if not g.in_town: return
	for f in g.people.list:
		if not f.vis or f.plan.get("k", "") in ["home", "away"]: continue
		for e in g.enemies:
			if e.hp > 0.0 and not e.dormant and Vector2(e.x - f.x, e.z - f.z).length() < 12.0:
				f.plan = {"k": "home", "at": "home", "flee": true}; f.path = []
				if not f.get("fled", false): f.fled = true; g.say("%s runs for home!" % f.name, Color("#ffb070"))
				break


# ================================================================ danger warnings and the signpost (wwTick, wwSign)

func warn_tick() -> void:
	if not g.in_wild or g.in_cave: last_land = ""; return
	var b := Wild.land_at(g.player.x, g.player.z)
	if b == last_land: return
	last_land = b
	if b == "" or b == "sea" or warned.has(b): return
	var lv := int(Skills.sk(g).get("L", 1)); var dz := roundi(Wild.level_at(g.player.x, g.player.z))
	if dz > lv + 12:
		warned[b] = 1
		g.say("Danger %d: %s. Most creatures here are far above your level (%d). The Grassy Plains around Aldmoor are the safest ground; the Whispering Forest is the next step up." % [dz, g.story.land_name(b), lv], Color("#ff7a5a"))
		Sfx.play("hurt", -12.0, 0.7)


func sign_build() -> void:
	if sign != null and is_instance_valid(sign): return
	if not g.in_wild: return
	sign = Node3D.new(); add_child(sign)
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color("#5a3a22")
	var post := MeshInstance3D.new(); var pb := BoxMesh.new(); pb.size = Vector3(0.16, 2.6, 0.16); post.mesh = pb; post.material_override = wood; post.position.y = 1.3; sign.add_child(post)
	var brd := MeshInstance3D.new(); var bb := BoxMesh.new(); bb.size = Vector3(0.08, 1.5, 2.6); brd.mesh = bb; brd.material_override = wood; brd.position = Vector3(0, 2.05, 0); sign.add_child(brd)
	var lines: Array = [["THE ROAD WEST", "#f6cf4e"], ["Lower Aldmoor. The Depths: the Stair-Keep, inside", "#efe6d6"]]
	var me := Vector2(Wild.KX + 40, Wild.KZ + 40)
	var cands: Array = []
	for j in 4:
		for i in 4:
			var bk: String = Wild.LANDK[Wild.LGRID[j][i]]
			if bk in ["sea", "plains"] or cands.any(func(c): return c[0] == bk): continue
			cands.append([bk, Vector2(Wild.LOFS + (i + 0.5) * Wild.WB, Wild.LOFS + (j + 0.5) * Wild.WB)])
	cands.sort_custom(func(a, b): return a[1].distance_to(me) < b[1].distance_to(me))
	for c in cands.slice(0, 4):
		var v: Vector2 = c[1] - me
		var dir: String = ("EAST" if v.x > 0 else "WEST") if absf(v.x) > absf(v.y) else ("SOUTH" if v.y > 0 else "NORTH")
		var lv := land_lv(c[0])
		lines.append(["%s  %s · danger %d" % [dir, g.story.land_name(c[0]), lv], "#b8e0a0" if lv < 30 else ("#f0d8a0" if lv < 50 else "#f0a090")])
	for i in lines.size():
		for side in [-1.0, 1.0]:
			var l := Label3D.new(); l.text = lines[i][0]; l.modulate = Color(lines[i][1]); l.outline_size = 6; l.font_size = 40 if i == 0 else 26; l.pixel_size = 0.0045 if i else 0.006
			l.width = 560.0; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.double_sided = false
			l.position = Vector3(side * 0.11, 2.62 - i * 0.22 - (0.0 if i < 2 else 0.12), 0); l.rotation.y = side * PI / 2.0; sign.add_child(l)
	sign.position = Vector3(Wild.KX - 3.2, Wild.gy(Wild.KX - 3.2, Wild.KZ + 20.3), Wild.KZ + 20.3)


# ================================================================ Aldmoor's west gate swings open (SWING, addGate, swingTick)

func gate_tick(dt: float) -> void:
	var L: Array = g.wild.gate_leaves if g.wild and "gate_leaves" in g.wild else []
	if L.is_empty() or not g.in_wild: return
	var near := Vector2(g.player.x - (Wild.KX + 2.95), g.player.z - (Wild.KZ + 22.5)).length() < 5.0
	gate_open = minf(1.0, gate_open + dt * 2.2) if near else maxf(0.0, gate_open - dt * 1.6)
	var e := gate_open * gate_open * (3.0 - 2.0 * gate_open)
	for i in L.size():
		if is_instance_valid(L[i]): L[i].rotation.y = (1.0 if i == 0 else -1.0) * e * 1.45
	# walk on through the open gate and you're back in town: no key to press (owner, 20 Dec 2026)
	# (on the ground, in the gateway itself: not flying over it or standing beside it on arrival)
	var p = g.player
	if gate_open > 0.6 and not g.transport.busy() and p.jy < 0.5 and p.x > g.wild.gate.x - 0.6 and absf(p.z - g.wild.gate.y) < 1.2:
		gate_open = 0.0; g.enter_town(false, true)


# ================================================================ animals in Aldmoor (fdFauna for the town)

const TOWN_AN := [["hen", 4], ["rooster", 1], ["cat", 2], ["dog", 2], ["horse", 1], ["goat", 1], ["pig", 1], ["sheep", 1], ["cow", 0.7]]


func _amesh(k: String) -> Mesh:
	if amesh.has(k): return amesh[k]
	var P := {"hen": [[Vector3(0.22, 0.2, 0.3), Vector3(0, 0.22, 0), "#f0ece0"], [Vector3(0.12, 0.14, 0.12), Vector3(0, 0.38, -0.16), "#f4f0e4"], [Vector3(0.06, 0.06, 0.05), Vector3(0, 0.47, -0.17), "#d02020"], [Vector3(0.04, 0.03, 0.06), Vector3(0, 0.38, -0.24), "#e8a020"], [Vector3(0.03, 0.12, 0.03), Vector3(0, 0.06, 0), "#e8a020"]],
		"rooster": [[Vector3(0.24, 0.24, 0.34), Vector3(0, 0.26, 0), "#a04020"], [Vector3(0.12, 0.16, 0.12), Vector3(0, 0.46, -0.18), "#c86030"], [Vector3(0.04, 0.1, 0.1), Vector3(0, 0.58, -0.18), "#e02020"], [Vector3(0.06, 0.24, 0.16), Vector3(0, 0.4, 0.2), "#2a4a3a"], [Vector3(0.03, 0.14, 0.03), Vector3(0, 0.07, 0), "#e8a020"]],
		"cat": [[Vector3(0.16, 0.16, 0.42), Vector3(0, 0.22, 0), "#d08a40"], [Vector3(0.16, 0.14, 0.14), Vector3(0, 0.34, -0.26), "#d89a50"], [Vector3(0.04, 0.06, 0.03), Vector3(-0.05, 0.43, -0.26), "#c07a30"], [Vector3(0.04, 0.06, 0.03), Vector3(0.05, 0.43, -0.26), "#c07a30"], [Vector3(0.04, 0.04, 0.3), Vector3(0, 0.3, 0.32), "#c07a30"], [Vector3(0.1, 0.14, 0.32), Vector3(0, 0.07, 0), "#b06a28"]],
		"dog": [[Vector3(0.24, 0.24, 0.6), Vector3(0, 0.38, 0), "#7a5232"], [Vector3(0.22, 0.2, 0.24), Vector3(0, 0.56, -0.38), "#8a6040"], [Vector3(0.1, 0.1, 0.12), Vector3(0, 0.5, -0.54), "#5a3a22"], [Vector3(0.18, 0.26, 0.5), Vector3(0, 0.13, 0), "#6a4428"], [Vector3(0.05, 0.05, 0.22), Vector3(0, 0.5, 0.38), "#7a5232"]],
		"horse": [[Vector3(0.5, 0.55, 1.5), Vector3(0, 1.15, 0), "#7a4a2a"], [Vector3(0.4, 0.9, 1.3), Vector3(0, 0.45, 0), "#5a3420"], [Vector3(0.26, 0.7, 0.3), Vector3(0, 1.6, -0.7), "#7a4a2a"], [Vector3(0.24, 0.26, 0.56), Vector3(0, 1.88, -0.95), "#7a4a2a"], [Vector3(0.08, 0.6, 0.4), Vector3(0, 1.75, -0.55), "#2a1a10"], [Vector3(0.1, 0.6, 0.1), Vector3(0, 1.0, 0.8), "#2a1a10"]],
		"goat": [[Vector3(0.3, 0.32, 0.62), Vector3(0, 0.55, 0), "#8a6a48"], [Vector3(0.2, 0.4, 0.5), Vector3(0, 0.2, 0), "#6a4a30"], [Vector3(0.16, 0.2, 0.26), Vector3(0, 0.82, -0.36), "#8a6a48"], [Vector3(0.04, 0.16, 0.04), Vector3(-0.05, 1.0, -0.32), "#d8c8a8"], [Vector3(0.04, 0.16, 0.04), Vector3(0.05, 1.0, -0.32), "#d8c8a8"]],
		"pig": [[Vector3(0.42, 0.4, 0.72), Vector3(0, 0.42, 0), "#e8a8a0"], [Vector3(0.3, 0.26, 0.6), Vector3(0, 0.12, 0), "#d89890"], [Vector3(0.28, 0.26, 0.22), Vector3(0, 0.48, -0.44), "#f0b0a8"], [Vector3(0.14, 0.12, 0.06), Vector3(0, 0.44, -0.57), "#d08880"]],
		"sheep": [[Vector3(0.5, 0.46, 0.72), Vector3(0, 0.52, 0), "#f0ece4"], [Vector3(0.24, 0.3, 0.5), Vector3(0, 0.15, 0), "#2a2420"], [Vector3(0.18, 0.2, 0.24), Vector3(0, 0.66, -0.44), "#2a2420"]],
		"cow": [[Vector3(0.6, 0.6, 1.3), Vector3(0, 0.95, 0), "#f0ece4"], [Vector3(0.3, 0.3, 0.3), Vector3(-0.1, 1.05, 0.2), "#2a2420"], [Vector3(0.46, 0.65, 1.1), Vector3(0, 0.32, 0), "#2a2420"], [Vector3(0.34, 0.34, 0.4), Vector3(0, 1.1, -0.8), "#f0ece4"], [Vector3(0.05, 0.14, 0.05), Vector3(-0.14, 1.34, -0.76), "#d8c8a8"], [Vector3(0.05, 0.14, 0.05), Vector3(0.14, 1.34, -0.76), "#d8c8a8"]]}
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in P[k]: Wild._box(st, q[0], q[1], Color(q[2]))
	st.generate_normals()
	amesh[k] = st.commit()
	return amesh[k]


func animals_clear() -> void:
	for a in animals: if is_instance_valid(a.node): a.node.queue_free()
	animals = []


func animals_spawn() -> void:
	animals_clear()
	if amat == null: amat = StandardMaterial3D.new(); amat.vertex_color_use_as_albedo = true; amat.roughness = 1.0
	var R := RandomNumberGenerator.new(); R.seed = 4242
	var homes := [Vector2(18.5, 30.0), Vector2(6.5, 30.0), Vector2(33.5, 22.0), Vector2(12.5, 20.0), Vector2(26.0, 33.0), Vector2(8.0, 35.0)]
	var n := 0
	while n < 12:
		var t := 0.0
		for e in TOWN_AN: t += float(e[1])
		var r := R.randf() * t; var k: String = TOWN_AN[0][0]
		for e in TOWN_AN:
			r -= float(e[1])
			if r <= 0.0: k = e[0]; break
		var h: Vector2 = homes[R.randi() % homes.size()]
		var herd := 3 if k == "hen" else (2 if k in ["goat", "sheep", "pig"] else 1)
		for i in herd:
			var x := h.x + R.randf_range(-2.0, 2.0); var z := h.y + R.randf_range(-2.0, 2.0)
			if g.dun.is_wall(x, z): continue
			var node := Node3D.new(); g.town.add_child(node)
			var pk := PackBeast.make("town:" + k)   # the art-pack animal; the old block one if it has none
			if pk != null: pk.auto = false; pk.rotation.y = PI; node.add_child(pk)   # these face -Z, pack models +Z
			else:
				var mi := MeshInstance3D.new(); mi.mesh = _amesh(k); mi.material_override = amat; node.add_child(mi)
				mi.scale = Vector3.ONE * Player._stat("beast_k", 1.0)   # as big as the art-pack animals (data/stature.json)
			var young := R.randf() < 0.25 and not k in ["rooster", "horse"]
			if young: node.scale = Vector3.ONE * 0.6
			if young and pk != null: pk.parent_k = 0.6
			node.position = Vector3(x, 0, z)
			animals.append({"k": k, "node": node, "pk": pk, "x": x, "z": z, "hx": h.x, "hz": h.y, "tx": x, "tz": z, "t": R.randf() * 3.0, "ph": R.randf() * TAU})
			n += 1


func animals_tick(dt: float) -> void:
	if not g.in_town or g.town.inside != "":
		return
	var p = g.player
	for a in animals:
		if not is_instance_valid(a.node): continue
		a.t -= dt; a.ph += dt
		if a.t <= 0.0:
			a.t = 2.0 + randf() * 5.0
			var ang := randf() * TAU; var r := randf() * (4.0 if a.k in ["cat", "dog"] else 2.6)
			var tx: float = a.hx + cos(ang) * r; var tz: float = a.hz + sin(ang) * r
			if not g.dun.is_wall(tx, tz): a.tx = tx; a.tz = tz
		# cats keep away from you; dogs come to say hello
		var dp := Vector2(a.x - p.x, a.z - p.z)
		if a.k == "cat" and dp.length() < 2.0: a.tx = a.x + dp.normalized().x * 2.5; a.tz = a.z + dp.normalized().y * 2.5
		if a.k == "dog" and dp.length() < 6.0 and dp.length() > 1.4: a.tx = p.x; a.tz = p.z
		var v := Vector2(a.tx - a.x, a.tz - a.z)
		var sp: float = {"hen": 0.8, "rooster": 0.8, "cat": 1.4, "dog": 2.2, "horse": 1.0, "cow": 0.5}.get(a.k, 0.7)
		if v.length() > 0.15:
			var m := v.normalized() * minf(v.length(), sp * dt)
			if not g.dun.is_wall(a.x + m.x, a.z + m.y): a.x += m.x; a.z += m.y
			a.node.rotation.y = lerp_angle(a.node.rotation.y, atan2(-m.x, -m.y), minf(1.0, dt * 6.0))
			if a.get("pk") != null: a.pk.speed = sp; a.pk.state = ""; a.node.position = Vector3(a.x, 0, a.z)
			else: a.node.position = Vector3(a.x, absf(sin(a.ph * 9.0)) * 0.03, a.z)
		elif a.get("pk") != null:
			# standing: grazers and hens put their heads down now and then
			a.pk.speed = 0.0
			a.pk.state = "eat" if a.k in ["hen", "goat", "sheep", "cow", "horse", "pig"] and fmod(a.ph, 9.0) < 4.0 else ""
		else:
			a.node.position = Vector3(a.x, 0, a.z)
			a.node.get_child(0).rotation.x = (sin(a.ph * 0.8) * 0.2 + 0.15) if a.k in ["hen", "goat", "sheep", "cow", "horse", "pig"] else 0.0   # grazing, pecking


# ================================================================ warcamps that can fall (campFallTick, campOccupy, campRetakeCheck)

func camp_tick(dt: float) -> void:
	var S = g.shattered
	if S == null: return
	for C in Realms.camps:
		var st: Dictionary = S.camp_state(C.id)
		if float(st.get("fall", 0.0)) > 0.0:
			if Time.get_unix_time_from_system() - float(st.fall) > 1500.0 and not g.enemies.any(func(e): return e.get_meta("occ", "") == C.id and e.hp > 0.0):
				st.fall = 0.0; st.g = 40; S.unbuild(C.id)
				if Vector2(g.player.x - C.x, g.player.z - C.z).length() < 400.0: g.say("%s's soldiers have retaken their warcamp." % C.name, Color(C.c).lightened(0.3))
			continue
		if S.built.has(C.id): continue   # you're there: the raids are the ones you can see
		camp_ra[C.id] = float(camp_ra.get(C.id, 240.0 + randf() * 120.0)) - dt
		if float(camp_ra[C.id]) > 0.0: continue
		camp_ra[C.id] = 240.0 + randf() * 120.0
		var storm: bool = g.roads.storm.get("ph", "none") != "none"
		var stren := (40.0 + randf() * 100.0) * (1.7 if storm else 1.0)
		if float(st.g) < stren:
			st.fall = Time.get_unix_time_from_system(); st.g = 0
			if g.in_wild: g.say("Word comes: the warcamp of %s has fallen to the Voidbringers!" % C.name, Color("#ff7a5a"))
		else: st.g = maxi(0, int(st.g) - roundi(stren * 0.6))


## a fallen camp is ash and Voidbringers when you get there (campRuin, campOccupy); shattered.build calls this
func camp_fallen_build(C: Dictionary, n: Node3D) -> void:
	var ash := StandardMaterial3D.new(); ash.albedo_color = Color("#2a2420")
	var bl := StandardMaterial3D.new(); bl.albedo_color = Color("#14100e")
	for k in 12:
		var a := k / 12.0 * TAU + 0.26; var r := 14.0 if k % 2 else 10.0
		var cn := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 1.5; cm.height = 0.8; cm.radial_segments = 4
		cn.mesh = cm; cn.material_override = bl; cn.position = Vector3(cos(a) * r, 0.4, sin(a) * r); cn.rotation.y = a; n.add_child(cn)
	for q in [Vector2(-4, -4), Vector2(4, -4), Vector2(-4, 4), Vector2(4, 4)]:
		var pole := MeshInstance3D.new(); var pb := BoxMesh.new(); pb.size = Vector3(0.18, 2.2, 0.18); pole.mesh = pb; pole.material_override = ash
		pole.position = Vector3(q.x, 1.1, q.y); pole.rotation.z = 0.3; n.add_child(pole)
	var lab := Label3D.new(); lab.text = ("The fallen warcamp of " + C.name).to_upper(); lab.modulate = Color("#ff7a5a"); lab.outline_size = 12; lab.font_size = 56; lab.pixel_size = 0.008
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.position = Vector3(0, 5.0, 23.0); n.add_child(lab)
	if g.enemies.any(func(e): return e.get_meta("occ", "") == C.id): return
	var lv: int = Wild.level_at(C.x, C.z) + 4
	for i in 10:
		var q = g.shattered.spot(C.x + 0.5, C.z + 0.5, 2.0, 14.0, true)
		if q != null:
			var e = g.shattered.vb_spawn(["soldier", "soldier", "caller", "brute", "wraith", "crawler"].pick_random(), q.x, q.y, lv)
			if e != null: e.set_meta("occ", C.id)
	var q2 = g.shattered.spot(C.x + 0.5, C.z + 0.5, 1.0, 6.0, true)
	if q2 != null:
		var L = g.shattered.vb_spawn("lord", q2.x, q2.y, lv + 2)
		if L != null: L.set_meta("occ", C.id)
	g.say("The warcamp of %s is in Voidbringer hands. Clear them out to win it back!" % C.name, Color("#ff7a5a"))


func on_kill(e) -> void:
	if not e.has_meta("occ"): return
	var id: String = e.get_meta("occ")
	if g.enemies.any(func(o): return o != e and o.get_meta("occ", "") == id and o.hp > 0.0): return
	var S = g.shattered; var st: Dictionary = S.camp_state(id)
	if float(st.get("fall", 0.0)) <= 0.0: return
	st.fall = 0.0; st.g = 80
	var C: Dictionary = S.camp_of(id)
	S.pr_add(id, 40)
	g.say("You drive the Voidbringers out. %s's banner flies again over the warcamp." % C.get("name", "The prince"), Color("#ffd84a")); Sfx.play("level", -4.0)
	S.unbuild(id)


# ================================================================ a guild member who travels with you (GMEM, compD, compTick)

const GMFIRST := ["Lyra", "Bram", "Kestrel", "Odo", "Mirabel", "Tavish", "Sera", "Garrick", "Wren", "Ilse", "Corin", "Nadia", "Fenn", "Rosalind", "Hugo", "Elspeth", "Dax", "Marigold", "Torvin", "Yuna", "Bastien", "Pip", "Greta", "Soren", "Isolde", "Jory", "Tamsin", "Rook", "Vesna", "Ambrose"]
const GMEPI := ["the Swift", "Ironjaw", "the Lucky", "of the Long Road", "Half-Elf", "the Quiet", "Stormborn", "the Bold", "Ashfoot", "the Kind", "Ravenhair", "Two-Swords", "the Patient", "Brightshield", "the Wanderer", "Oakheart", "the Sly", "Goldtooth", "the Unbroken", "Moonsong", "the Tall", "Quickfingers", "the Grey", "Thornfist", "Dawnbringer", "the Lost", "Red Cloak", "Frostbeard", "the Merry", "Lionmane"]
const GMCLS := [["Swordsman", "sword", "#c0c8d8"], ["Archer", "bow", "#7ac060"], ["Lancer", "spear", "#d0a040"], ["Mage", "bow", "#a070ff"], ["Cleric", "sword", "#f0e0a0"], ["Rogue", "sword", "#5a5a6a"], ["Berserker", "spear", "#d04030"], ["Ranger", "bow", "#3a8a5a"]]
const GMLINE := ["Another day, another goblin.", "I hear the Titans are restless.", "Pay me well and I fight better.", "The S-ranks never buy their own drinks.", "I once saw a Chasm Leviathan. Once.", "Bandits again on the Sandhaven road.", "Need a hand? I have two.", "I am saving up for a Shardblade.", "Ranks are just letters. Courage is not.", "My last party ran away. I did not."]
const HIRE := [60, 120, 250, 500, 1000, 2200, 5000]
static var GMEM: Array = []


static func members() -> Array:
	if not GMEM.is_empty(): return GMEM
	var R := RandomNumberGenerator.new(); R.seed = 9091
	for i in 30:
		var c: Array = GMCLS[i % 8]; var rk := mini(6, floori(pow(R.randf(), 1.6) * 7.0))
		GMEM.append({"id": "gm%d" % i, "n": GMFIRST[i] + " " + GMEPI[(i * 7) % 30], "cls": c[0], "kind": c[1], "c": c[2], "r": rk, "line": GMLINE[i % 10]})
	return GMEM


func hired():
	var id = g.prog.get("guild", {}).get("hire")
	if id == null: return null
	for m in members(): if m.id == id: return m
	return null


func hire(id: String) -> String:
	var m = null
	for x in members(): if x.id == id: m = x
	if m == null: return ""
	var c: int = HIRE[int(m.r)]
	if g.player.coins < c: return "You need %d coins to hire %s." % [c, m.n]
	g.player.coins -= c; dismiss(true)
	g.quests.gd().hire = id; g.quests.gd().ko = 0.0
	Sfx.play("coin", -6.0)
	return "%s joins you. \"%s\" They walk with you out in the world." % [m.n, m.line]


func dismiss(quiet := false) -> String:
	if comp != null and is_instance_valid(comp.node): comp.node.queue_free()
	if comp != null: g.roads.allies.erase(comp)
	comp = null
	if g.prog.has("guild"): g.prog.guild.hire = null
	return "" if quiet else "You part ways."


func comp_tick(dt: float) -> void:
	var m = hired()
	if m == null: return
	var p = g.player
	if not g.in_wild or g.in_cave or Wild.deep:
		if comp != null: dismiss_body()
		return
	if comp != null and (not g.roads.allies.has(comp) or float(comp.hp) <= 0.0):
		comp = null; g.quests.gd().ko = Time.get_unix_time_from_system()
		g.say("%s is knocked out and limps back to the guild. They can rejoin you in 2 minutes." % m.n, Color("#ffb070"))
	if comp == null:
		if Time.get_unix_time_from_system() - float(g.quests.gd().get("ko", 0.0)) < 120.0: return
		comp_t -= dt
		if comp_t > 0.0: return
		comp_t = 3.0
		var x: float = p.x + 1.2; var z: float = p.z + 1.2
		if g.wild.is_wall(x, z): return
		comp = g.roads.ally(m.c, m.kind, x, z)
		comp.comp = m.id; comp.hp *= 3.0 + int(m.r); comp.max = comp.hp; comp.dm = 1.2 + int(m.r) * 0.45
		return
	if Vector2(comp.x - p.x, comp.z - p.z).length() > 30.0: comp.x = p.x + 1.0; comp.z = p.z + 1.0
	comp.goal = Vector2(p.x + sin(p.yaw) * 1.5, p.z + cos(p.yaw) * 1.5)   # 1.5 tiles behind you
	if g.tactics: comp.goal = g.tactics.ally_spot(comp.goal)   # and off the danger marks
	if m.cls == "Cleric":
		cler_t -= dt
		if cler_t <= 0.0 and p.hp < p.max_hp * 0.75:
			cler_t = 4.0; p.hp = minf(p.max_hp, p.hp + p.max_hp * 0.08)


func dismiss_body() -> void:
	if comp != null and is_instance_valid(comp.node): comp.node.queue_free()
	if comp != null: g.roads.allies.erase(comp)
	comp = null


## the hire page (part of guildUI)
func draw_hire(s0, R: Rect2, x: float, y: float) -> void:
	var m0 = hired()
	s0._txt(Vector2(x, y), "Hire a companion", 26, Color("#ffe8b0"))
	s0._txt(Vector2(x + 260, y), "One guild member at a time walks with you out in the world. A Cleric heals you; the others fight.", 13, Color("#a8a2b4"))
	y += 22
	if m0 != null:
		s0._txt(Vector2(x, y + 14), "With you: %s, %s (rank %s)" % [m0.n, m0.cls, g.quests.GR[int(m0.r)]], 16, Color(m0.c))
		s0._btn(Rect2(x + 520, y - 4, 140, 26), "Part ways", "w2fire"); y += 30
	var L: Array = members().duplicate()
	L.sort_custom(func(a, b): return int(a.r) < int(b.r))
	for i in L.size():
		var m: Dictionary = L[i]
		var cx := x + (i % 2) * 560; var cy := y + 8 + (i / 2) * 34
		if cy > R.end.y - 40: break
		s0.draw_rect(Rect2(cx, cy, 548, 30), Color(1, 1, 1, 0.04))
		s0._txt(Vector2(cx + 14, cy + 21), g.quests.GR[int(m.r)], 18, Color(g.quests.GRC[int(m.r)]), true)
		s0._txt(Vector2(cx + 34, cy + 20), "%s · %s" % [m.n, m.cls], 14, Color(m.c))
		s0._btn(Rect2(cx + 400, cy + 2, 140, 26), "Hire: %d" % HIRE[int(m.r)], "w2hire", m.id, g.player.coins >= HIRE[int(m.r)] and (m0 == null or m0.id != m.id), true)


func act(s0, a: String, arg) -> void:
	match a:
		"w2hire": s0.msg = hire(str(arg)); g.say(s0.msg, Color("#ffe8a0"))
		"w2fire": g.say(dismiss(), Color("#cbb898"))


# ================================================================ the houses of the other kingdoms (roomStamp, roomBuild)

const HOUSEN := [["Inn", "bard", "the Innkeeper"], ["Weaver's Home", "villager", "the Weaver"], ["Hunter's Lodge", "villager", "the Hunter"], ["Healer's House", "robe", "the Healer"], ["Miller's Home", "villager", "the Miller"], ["Old Cottage", "robe", "the Elder"]]
const HOUSEL := {"Inn": ["Rooms are cheap and the stew is hot. The stew is also mostly turnip.", "Travellers come through all day. I hear everything, sooner or later."],
	"Weaver's Home": ["Mind the loom. That cloth is for the keep.", "Every colour in this kingdom passes through my hands first."],
	"Hunter's Lodge": ["The deer have gone quiet near the walls. Something bigger is out there.", "Wipe your boots. I just swept."],
	"Healer's House": ["Sit, if you're bleeding. Stand, if you're not.", "Most of what I do is tell people to drink water and sleep."],
	"Miller's Home": ["The wheel turns whether I'm there or not. I like to be there.", "Flour gets everywhere. Everywhere."],
	"Old Cottage": ["I remember when these walls were new. They were not much better then.", "Sit with me a while. The young never do."]}
var room_node: Node3D = null
var room_res: Array = []


## the doors of every kingdom's houses and its keep, outside
func house_doors() -> Array:
	var L: Array = []
	for id in Realms.K:
		var k: Dictionary = Realms.K[id]
		if k.get("home", false) or not k.has("houses"): continue
		for i in k.houses.size():
			var h: Array = k.houses[i]
			var keep: bool = h[4] == "keep"
			var dir: String = "s" if keep else h[4]
			var c := Vector2(h[0] + h[2] / 2.0, h[1] + h[3] / 2.0)
			var nv: Vector2 = {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[dir]
			var half: float = float(h[3] if dir in ["s", "n"] else h[2]) / 2.0
			var dp: Vector2 = c + nv * (half + 0.6)
			L.append({"realm": id, "i": i, "x": dp.x, "z": dp.y, "nx": nv.x, "nz": nv.y, "keep": keep, "name": ("the great hall of " + k.name) if keep else HOUSEN[(i - 1) % HOUSEN.size()][0]})
	return L


func near_house():
	if not g.in_wild or g.in_cave: return null
	var p = g.player
	for d in house_doors():
		if Vector2(d.x - p.x, d.z - p.z).length() < 1.6: return d
	return null


func enter_house(d: Dictionary) -> void:
	var k: Dictionary = Realms.K[d.realm]
	g._clear()
	if g.in_wild: g.leave_wild()
	g.in_cave = true
	g.cave = {"room": "%s:%d" % [d.realm, d.i], "x": d.x + d.nx * 0.6 - 0.5, "z": d.z + d.nz * 0.6 - 7.5, "bk": Wild.land_at(d.x, d.z)}
	g.sky.enable(false)
	var env: Environment = g.env
	env.background_color = Color("#140e0a"); env.fog_light_color = Color("#140e0a"); env.ambient_light_color = Color("#d8c0a0"); env.ambient_light_energy = 0.7
	env.fog_depth_begin = 8.0; env.fog_depth_end = 30.0
	var W := 9; var D := 8
	g.dun.WH = 3.0
	g.dun.custom(14, Rect2i(2, 2, W, D), [], Vector2i(6, 2 + D))
	g.dun.build({"n": d.name, "wall": "#b8a888", "floor": "#7a5a3a", "ceil": "#5a3a22", "fog": "#140e0a", "hemi": "#d8c0a0", "bodies": []})
	g.player.x = 6.5; g.player.z = 2.0 + D - 1.2; g.player.yaw = 0.0; g.player.pitch = 0.0; g.player.jy = 0.0; g.player.vy = 0.0
	room_node = Node3D.new(); add_child(room_node)
	var box := func(sz: Vector3, at: Vector3, c: String) -> void:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = sz; mi.mesh = bm
		var m := StandardMaterial3D.new(); m.albedo_color = Color(c); mi.material_override = m; mi.position = at; room_node.add_child(mi)
	var cx := 2.0 + W / 2.0
	room_res = []
	if d.keep:
		box.call(Vector3(2.6, 0.05, D - 1.0), Vector3(cx, 0.03, 2.0 + D / 2.0), "#8a1a22")
		box.call(Vector3(1.6, 1.2, 0.9), Vector3(cx, 0.6, 2.8), "#d4a030"); box.call(Vector3(1.8, 0.25, 1.1), Vector3(cx, 1.25, 2.8), "#8a1a22")
		for sd in [-1.0, 1.0]: box.call(Vector3(0.3, 2.6, 0.3), Vector3(cx + sd * 3.0, 1.3, 2.5), k.wall)
		_resident(k.ruler + "'s steward", "noble", Vector2(cx + 1.6, 4.0), ["%s holds court in the plaza. The hall is for feasts and for bad news." % k.ruler, "Welcome to %s. Please don't touch the throne." % k.name])
	else:
		var H: Array = HOUSEN[(int(d.i) - 1) % HOUSEN.size()]
		box.call(Vector3(1.1, 0.45, 2.0), Vector3(2.8, 0.22, 3.3), "#6a4a2a"); box.call(Vector3(1.0, 0.12, 1.4), Vector3(2.8, 0.5, 3.5), "#a83a3a")   # a bed
		box.call(Vector3(1.4, 0.75, 0.9), Vector3(2.0 + W - 1.4, 0.38, 2.0 + D / 2.0), "#6a4a2a")   # a table
		box.call(Vector3(0.5, 0.45, 0.5), Vector3(2.0 + W - 2.5, 0.22, 2.0 + D / 2.0), "#6a4a2a")
		box.call(Vector3(0.8, 1.5, 0.5), Vector3(2.0 + W - 0.5, 0.75, 2.5), "#5a3a22")   # a cupboard
		var lamp := OmniLight3D.new(); lamp.light_color = Color("#ffc080"); lamp.light_energy = 1.0; lamp.omni_range = 9.0; lamp.position = Vector3(cx, 2.4, 2.0 + D / 2.0); room_node.add_child(lamp)
		var who: String = Talk.p(["Ada", "Bren", "Cosma", "Dunstan", "Edda", "Fulk", "Gisla", "Hobb"]) + ", " + H[2]
		_resident(who, H[1], Vector2(cx + 0.6, 2.0 + D / 2.0 - 0.4), HOUSEL[H[0]])
	var lamp2 := OmniLight3D.new(); lamp2.light_color = Color("#ffc080"); lamp2.light_energy = 0.7; lamp2.omni_range = 12.0; lamp2.position = Vector3(cx, 2.6, 4.0); room_node.add_child(lamp2)
	g.say("You go into %s in %s." % [d.name, k.name], Color("#e8dcc0")); Sfx.play("stairs", -10.0)


func _resident(name: String, kind: String, at: Vector2, lines: Array) -> void:
	var f := Folk.make(kind, "", "", 1.0, hash(name), name)
	f.position = Vector3(at.x, 0, at.y); f.player_ref = g.player; room_node.add_child(f)
	Signs.tag(f, name, Vector3(0, 2.15, 0))
	room_res.append({"name": name, "x": at.x, "z": at.y, "lines": lines, "i": 0})


func room_title() -> String:
	var pr: PackedStringArray = str(g.cave.get("room", ":")).split(":")
	var k: Dictionary = Realms.K.get(pr[0], {})
	var i := int(pr[1]) if pr.size() > 1 else 0
	if k.is_empty(): return "A house"
	return ("The great hall of " + k.name) if i == 0 else ("%s, %s" % [HOUSEN[(i - 1) % HOUSEN.size()][0], k.name])


func near_resident():
	if not g.in_cave or not g.cave.has("room"): return null
	for r in room_res:
		if Vector2(r.x - g.player.x, r.z - g.player.z).length() < 2.0: return r
	return null


func talk_resident(r: Dictionary) -> void:
	g.say("%s: \"%s\"" % [r.name, r.lines[int(r.i) % r.lines.size()]], Color("#e8dcc0")); r.i = int(r.i) + 1


func room_clear() -> void:
	if room_node != null and is_instance_valid(room_node): room_node.queue_free()
	room_node = null; room_res = []


# ================================================================ the tick

func tick(dt: float) -> void:
	if g.prog == null or not (g.prog is Dictionary): return
	fog_init()
	var p = g.player
	# the map uncovers as you walk
	if g.in_wild and not g.in_cave:
		fog_t -= dt
		if fog_t <= 0.0: fog_t = 0.5; reveal(p.x, p.z, 80.0)
	if fog_save: fog_store()
	if g.in_wild and not g.in_cave and beams.size() != wp.size(): beams_build()
	if (not g.in_wild or g.in_cave) and not beams.is_empty(): beams_build()
	far_tick()
	# rain
	var want := 1.0 if rain_want() else 0.0
	rain_k += (want - rain_k) * minf(1.0, dt * 0.25)
	danger_tick()
	warn_tick()
	if g.in_wild: sign_build()
	gate_tick(dt)
	animals_tick(dt)
	camp_tick(dt)
	if room_node != null and not (g.in_cave and g.cave.has("room")): room_clear()
	comp_tick(dt)


func clear() -> void:
	for b in beams: if is_instance_valid(b): b.queue_free()
	beams = []
	if sign != null and is_instance_valid(sign): sign.queue_free()
	sign = null
	dismiss_body()
	animals_clear()
