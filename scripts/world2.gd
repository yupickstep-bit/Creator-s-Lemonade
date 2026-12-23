extends Node3D
class_name World2
## Part 49: the world and its towns, finishing what was left (ports of rme* (the map you uncover, waypoints and their
## beams), gFar* (the far view), rwx* (seeded rain that people react to), ww* (danger warnings, the signpost at the
## gate, land danger on the big map, the roads out of Aldmoor), SWING/addGate (Aldmoor's west gate swings open),
## fdFauna for the town (hens, cats, dogs, goats, pigs, sheep, a cow and a horse in Aldmoor), campFallTick/
## campOccupy/campRetakeCheck (warcamps that fall to the Chasmborn and can be won back) and compD/compTick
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
var far_trees := {}   # shape (far_trees.glb: oak1, oak3, oak3_far, pine1 ...) -> the MultiMeshInstance3D of its groves
var far_land: MeshInstance3D = null   # the hills round you, out to FAR_R
var far_paint := -1   # the worker colouring its land
var far_job := -1   # the worker laying out the next ring of them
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


## the big map: the roads from Aldmoor, over the dark stain (the map letters the lands and their danger itself)
func map_extra(M) -> void:
	var a0: Vector2 = M.to_screen(Vector2(Wild.WC, Wild.WC))
	for id in Realms.K:
		var k: Dictionary = Realms.K[id]
		_dash(M, a0, M.to_screen(Vector2(k.x, k.z)), Color(Atlas.col("ink"), 0.55))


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
uniform sampler2D dry : source_color, filter_linear_mipmap, repeat_disable;   // the same without its lakes
uniform bool use_map = true;
uniform vec4 hole = vec4(1e9, 1e9, -1e9, -1e9);
instance uniform bool leafy = false;
varying vec3 wp;
varying vec3 col;
varying vec3 lp;
varying float crown;
void vertex() { lp = VERTEX; crown = COLOR.a; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; col = mix(vec3(0.045, 0.032, 0.022), COLOR.rgb, COLOR.a); }
void fragment() {
	if (wp.x > hole.x && wp.x < hole.z && wp.z > hole.y && wp.z < hole.w) discard;
	if (use_map) {
		vec3 c = mix(texture(map, UV).rgb, texture(dry, UV).rgb, smoothstep(-0.1, 0.9, wp.y)) * 0.92;   // a pixel of lake is 32 m wide: its colour climbed the hills beside it
		ALBEDO = mix(c, vec3(0.62, 0.72, 0.82), smoothstep(0.12, 0.35, c.b - c.g) * pow(1.0 - abs(dot(NORMAL, VIEW)), 4.0));   // water far off lies at a low angle and shows the bright sky, like the water by you
	} else {
		ALBEDO = col;
		if (leafy && crown > 0.5) {   // leaves: light and dark, and gaps at the nearer ones
			float n = fract(sin(dot(floor(lp * 3.2), vec3(12.99, 78.23, 37.72))) * 4375.85); float k = smoothstep(260.0, 110.0, -VERTEX.z);
			if (n > 1.0 - 0.22 * k) discard;
			ALBEDO *= 1.0 + (n - 0.4) * 0.9 * k;
		}
	}
	ROUGHNESS = 1.0;
}"

const FAR_R := 512.0   # how far out the far land has its hills and trees
const FAR_G := 16.0    # metres between the points of its hills
const FAR_TREE := {"oak": "oak", "bigoak": "oak", "pale": "oak", "pine": "pine", "dead": "bare", "crystal": "crystal"}   # Wild's tree kinds -> far_trees.glb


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
	var img: Image = g.worldmap.img.duplicate()
	_far_painted(img, img)
	var from := {}; var to := {}
	for k in Wild.WBIO: from[k] = Color(Wild.WBIO[k].grass[0]); to[k] = Color(str(WorldArt.land(k).get("far", Wild.WBIO[k].grass[0])))
	far_paint = WorkerThreadPool.add_task(_far_paint.bind(img, from, to, g.worldmap.TPP, g.worldmap.X0))
	var S := float(g.worldmap.SZ * g.worldmap.TPP)
	far_plane = MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(S, S); pm.subdivide_width = 0; pm.subdivide_depth = 0
	far_plane.mesh = pm; far_plane.material_override = far_mat; far_plane.position = Vector3(S / 2.0, -0.7, S / 2.0)
	far_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; far_plane.extra_cull_margin = 16384.0
	far_root.add_child(far_plane)
	tree_mat = ShaderMaterial.new(); tree_mat.shader = sh; tree_mat.set_shader_parameter("use_map", false)
	far_land = MeshInstance3D.new(); far_land.material_override = far_mat; far_land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; far_root.add_child(far_land)
	var shapes: Node = (load("res://assets/models/nature/far_trees.glb") as PackedScene).instantiate()
	for mi: MeshInstance3D in shapes.find_children("*", "MeshInstance3D", true, false):
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mi.mesh
		var ft := MultiMeshInstance3D.new(); ft.multimesh = mm; ft.material_override = tree_mat; ft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		far_trees[str(mi.name)] = ft; far_root.add_child(ft); ft.set_instance_shader_parameter("leafy", not str(mi.name).begins_with("crystal"))
	shapes.free()
	_far_boxes()


## the kingdoms and road towns seen from far off (gFarBoxes): each real building as a plain shape in its own place, size and
## colours (data/arch.json `far`), a little smaller, so it lies hidden inside the real one once that is built near you. They
## were blocks with bright lids. Aldmoor isn't here: Wild._build_castle always stands out there
func _far_boxes() -> void:
	var S := {}   # shape -> [[its place and size, its colour]]
	var put := func(shape: String, at: Vector3, size: Vector3, c: String, ry := 0.0) -> void:
		if not S.has(shape): S[shape] = []
		S[shape].append([Transform3D(Basis(Vector3.UP, ry) * Basis.from_scale(size), at), Color(c).srgb_to_linear()])
	var box := func(x: float, z: float, w: float, h: float, d: float, c: String) -> void: put.call("box", Vector3(x, h / 2.0 - 1.0, z), Vector3(w, h + 2.0, d), c)   # (down into the far land, which lies a little lower)
	var house := func(P: Dictionary, st: Dictionary, wall: String, o := {}) -> void:   # as HouseKit builds it
		var r: Rect2 = P.rect; var c := r.get_center(); var q: Vector2 = r.position - P.pivot
		var long := maxf(r.size.x, r.size.y); var short := minf(r.size.x, r.size.y)
		var RL := ArchKit.roofline(q.x, q.y, r.size.x, r.size.y, o.get("h", 3.0), clampf(short * 0.34, 1.3, 2.4), o, st); var up: float = o.get("rise", RL.rise)
		box.call(c.x, c.y, r.size.x - 0.3, RL.h, r.size.y - 0.3, wall)
		put.call("roof", Vector3(c.x, RL.h + up / 2.0 - 0.1, c.y), Vector3(short, up - 0.1, long), st.far.roof, PI / 2.0 if r.size.x >= r.size.y else 0.0)
	var cap := func(x: float, y: float, z: float, k: float, st: Dictionary, ry := 0.0) -> void:
		if st.cap != "battlement": put.call("cap_" + st.cap, Vector3(x, y, z), Vector3.ONE * k, st.far.cap, ry)
	for id in Realms.K:
		var K: Dictionary = Realms.K[id]; var st := ArchKit.style(id); var F: Dictionary = st.far
		if K.get("home", false): continue
		for P in Roads.plans.get("m:" + id, []): house.call(P, st, F.shop)
		var L: Array = RealmWorld.plans.get(id, [])
		for i in L.size(): house.call(L[i], st, F.house if i > 0 else F.stone, {} if i > 0 else {"h": 4.2, "rise": 2.8, "stone": true})
		var x0: float = K.x0; var z0: float = K.z0
		for e in [0.5, 43.5]:   # the town wall, open at its four gates
			for h in [[x0, K.x - 1.0], [K.x + 2.0, x0 + 44.0]]: box.call((h[0] + h[1]) / 2.0, z0 + e, h[1] - h[0], 4.0, 1.0, F.wall)
			for h in [[z0, K.z - 1.0], [K.z + 2.0, z0 + 44.0]]: box.call(x0 + e, (h[0] + h[1]) / 2.0, 1.0, 4.0, h[1] - h[0], F.wall)
		var r := RealmWorld.tower_r() * 0.91; var th := RealmWorld.tower_h()   # (Low's real towers have eight sides)
		for t: Vector2 in RealmWorld.tower_at(K): put.call("drum", Vector3(t.x, th / 2.0 - 1.0, t.y), Vector3(r, th + 2.0, r), F.stone); cap.call(t.x, th, t.y, r * 1.05, st)
		for x in [K.x - 7.5, K.x + 7.5]: box.call(x, z0 + 7.5, 2.8, 7.5, 2.8, F.stone); cap.call(x, 7.5, z0 + 7.5, 1.4 * (1.42 if st.cap == "pyramid" else 1.05), st, PI / 4.0)
	for T in Realms.towns:
		var st := ArchKit.style(str(T.k))
		for P in Roads.plans.get(T.id, []): house.call(P, st, st.far.shop)
	var drum := CylinderMesh.new(); drum.top_radius = 1.0; drum.bottom_radius = 1.08; drum.height = 1.0; drum.radial_segments = 12; drum.rings = 1
	for shape: String in S:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
		mm.mesh = {"box": BoxMesh.new(), "roof": PrismMesh.new(), "drum": drum}.get(shape) if not shape.begins_with("cap_") else ArchKit.raw_mesh(shape)
		mm.instance_count = S[shape].size()
		for i in mm.instance_count: mm.set_instance_transform(i, S[shape][i][0]); mm.set_instance_color(i, S[shape][i][1])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = tree_mat; mi.extra_cull_margin = 16384.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; far_root.add_child(mi)
		if shape == "box": far_boxes = mi


## the ring of tree clumps around you, rebuilt in steps as you walk (gFarRing)
## (worked out on a worker thread: 200 ms, felt every 160 m)
func _far_ring(cx: float, cz: float) -> void:
	if far_job >= 0:
		if not WorkerThreadPool.is_task_completed(far_job) and far_c != null: return   # still on the last one: asked again next frame
		WorkerThreadPool.wait_for_task_completion(far_job)
	far_c = Vector2(cx, cz)
	far_job = WorkerThreadPool.add_task(_far_plant.bind(cx, cz), true)   # in the fast lane: the slow one has a single worker on four cores, and the ground at your feet is made there


## the map's own bright colours, turned to those of the ground textures seen from far off (land_art.json `far`): the far
## land met the ground at your feet as pale yellow and lime. Water keeps the map's colour. On a worker thread
func _far_paint(img: Image, from: Dictionary, to: Dictionary, tpp: int, x0: int) -> void:
	var dry: Image = img.duplicate()
	for j in img.get_height():
		for i in img.get_width():
			var k := Wild.land_at(x0 + i * tpp + tpp / 2, x0 + j * tpp + tpp / 2)
			if not from.has(k): continue
			var c := img.get_pixel(i, j); var a: Color = from[k]; var l := c.get_luminance() / a.get_luminance()
			if absf(c.r - a.r * l) + absf(c.g - a.g * l) + absf(c.b - a.b * l) < 0.09: c = to[k] * l; img.set_pixel(i, j, c)
			else: c = to[k]
			dry.set_pixel(i, j, c)
	img.generate_mipmaps(); dry.generate_mipmaps()
	_far_painted.call_deferred(img, dry)


func _far_painted(img: Image, dry: Image) -> void:
	far_mat.set_shader_parameter("map", ImageTexture.create_from_image(img)); far_mat.set_shader_parameter("dry", ImageTexture.create_from_image(dry))


func _exit_tree() -> void:
	if far_paint >= 0: WorkerThreadPool.wait_for_task_completion(far_paint); far_paint = -1
	if far_job >= 0: WorkerThreadPool.wait_for_task_completion(far_job); far_job = -1


## the ring as the worker laid it out: the hills, and a grove's places by shape
func _far_set(land: Array, bufs: Dictionary) -> void:
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, land); far_land.mesh = am
	for k in far_trees:
		var mm: MultiMesh = far_trees[k].multimesh; var buf: PackedFloat32Array = bufs.get(k, PackedFloat32Array())
		mm.instance_count = buf.size() / 16
		if not buf.is_empty(): mm.buffer = buf


## the land from the edge of the ground at your feet out to FAR_R: its hills, as Wild makes them (every FAR_G metres, easing down
## to the flat far land at the rim), and its trees, thick and thin in the same places as Wild grows them (one grove for each
## 8 m; none in water, on roads or in a settlement)
func _far_plant(cx: float, cz: float) -> void:
	var gn := int(FAR_R * 2.0 / FAR_G) + 1; var ox := cx - FAR_R; var oz := cz - FAR_R; var S := float(g.worldmap.SZ * g.worldmap.TPP)
	var near: Array = Realms.spots.filter(func(sp) -> bool: return absf(sp[0] - cx) < FAR_R + sp[3] and absf(sp[1] - cz) < FAR_R + sp[3])   # asked of every one in the world this took seconds
	var H := PackedFloat32Array(); H.resize(gn * gn)
	var V := PackedVector3Array(); V.resize(gn * gn); var N := PackedVector3Array(); N.resize(gn * gn); var U := PackedVector2Array(); U.resize(gn * gn)
	for j in gn:
		for i in gn:
			var x := ox + i * FAR_G; var z := oz + j * FAR_G
			var v := Wild.lat_raw(int(x) / Wild.LAT, int(z) / Wild.LAT, near)
			H[j * gn + i] = (v.x + v.y) * smoothstep(FAR_R, FAR_R * 0.85, maxf(absf(x - cx), absf(z - cz)))
			V[j * gn + i] = Vector3(x, H[j * gn + i] - 0.4, z); U[j * gn + i] = Vector2(x, z) / S
	var I := PackedInt32Array()
	for j in gn:
		for i in gn:
			N[j * gn + i] = Vector3(H[j * gn + maxi(i - 1, 0)] - H[j * gn + mini(i + 1, gn - 1)], FAR_G * 2.0, H[maxi(j - 1, 0) * gn + i] - H[mini(j + 1, gn - 1) * gn + i]).normalized()
			if i < gn - 1 and j < gn - 1: var o := j * gn + i; I.append_array([o, o + 1, o + gn, o + 1, o + gn + 1, o + gn])
	var land := []; land.resize(Mesh.ARRAY_MAX); land[Mesh.ARRAY_VERTEX] = V; land[Mesh.ARRAY_NORMAL] = N; land[Mesh.ARRAY_TEX_UV] = U; land[Mesh.ARRAY_INDEX] = I
	var bufs := {}
	for j in int(FAR_R / 4.0):
		for i in int(FAR_R / 4.0):
			var x := ox + i * 8.0 + 4.0; var z := oz + j * 8.0 + 4.0; var bi := int(x) >> 2; var bj := int(z) >> 2
			var li := Wild.land_of_block(bi, bj); var k: String = Wild.LANDK[li]
			if li == 0 or k == "desert" or (li == 7 and Wild.sp_f(bi, bj) != 0): continue
			var B: Dictionary = Wild.WBIO[k]; var tk: String = FAR_TREE.get(str(WorldArt.land(k).get("trees", B.get("tree", "oak"))), "oak")
			if Wild.fbm(bi / 22.0, bj / 22.0, B.seed) < float(B.wet): continue
			var t := Wild.fbm(bi / 11.0 + 40.0, bj / 11.0, int(B.seed) + 1)
			var td := minf(0.95, (0.04 if t < 0.5 else minf(0.95, (t - 0.5) * 3.2)) * float(B.trees) + (0.06 if float(B.trees) > 1.0 else 0.0))   # Wild.gen_data's own
			var h := Wild.wh2(bi, bj, 977); var wood := td > 0.3
			if h > td * (1.7 if wood else 4.0): continue
			if Vector2(x - Wild.KX - 40.0, z - Wild.KZ - 40.0).length() < 64.0 or Realms.flat(x, z, int(x) / Wild.LAT, int(z) / Wild.LAT, near) < 0.15: continue
			var h2 := Wild.wh2(bi, bj, 978); x += (h2 - 0.5) * 5.0; z += (fmod(h2 * 7.0, 1.0) - 0.5) * 5.0
			var u := (x - ox) / FAR_G; var w := (z - oz) / FAR_G; var a := clampi(int(u), 0, gn - 2); var b := clampi(int(w), 0, gn - 2); u -= a; w -= b
			var y := lerpf(lerpf(H[b * gn + a], H[b * gn + a + 1], u), lerpf(H[(b + 1) * gn + a], H[(b + 1) * gn + a + 1], u), w) - 0.5
			var s := 0.85 + fmod(h2 * 13.0, 1.0) * 0.4; var rc := cos(h2 * TAU) * s; var rs := sin(h2 * TAU) * s
			var key: String = tk + ("1" if not wood else "3" if maxf(absf(x - cx), absf(z - cz)) < 280.0 else "3_far")
			var c := Color(str(WorldArt.cfg().get("far_trees", {}).get(tk if tk != "oak" else str(WorldArt.land(k).get("leaves", "summer")), "#566b3c"))).srgb_to_linear() * (0.85 + h2 * 0.3)
			if not bufs.has(key): bufs[key] = PackedFloat32Array()
			bufs[key].append_array([rc, 0.0, rs, x, 0.0, s, 0.0, y, -rs, 0.0, rc, z, c.r, c.g, c.b, 1.0])   # a MultiMesh's own layout: the transform's three rows, then the colour
	_far_set.call_deferred(land, bufs)


func far_tick() -> void:
	var on := far_on()
	if not on:
		if far_root: far_root.visible = false
		return
	if far_root == null and g.worldmap.ready_map() and g.turn(): far_build()
	if far_root == null: return
	far_root.visible = true
	var p = g.player
	if far_c == null or Vector2(p.x - far_c.x, p.z - far_c.y).length() > 160.0: _far_ring(roundf(p.x / FAR_G) * FAR_G, roundf(p.z / FAR_G) * FAR_G)   # on its own points, so the hills stay put as the ring moves
	# the hole where the detailed ground is
	var ci := floori(p.x / Wild.CH); var cj := floori(p.z / Wild.CH); var r := Wild.RADIUS
	var hole := Vector4((ci - r) * Wild.CH, (cj - r) * Wild.CH, (ci + r + 1) * Wild.CH, (cj + r + 1) * Wild.CH)
	for d in range(-r, r + 1):   # the outermost pieces of it still being made: the far land fills in, or you saw the sky through the ground
		if not g.wild.built.has(Wild.chunk_key(ci - r, cj + d)): hole.x = (ci - r + 1) * Wild.CH
		if not g.wild.built.has(Wild.chunk_key(ci + r, cj + d)): hole.z = (ci + r) * Wild.CH
		if not g.wild.built.has(Wild.chunk_key(ci + d, cj - r)): hole.y = (cj - r + 1) * Wild.CH
		if not g.wild.built.has(Wild.chunk_key(ci + d, cj + r)): hole.w = (cj + r) * Wild.CH
	far_mat.set_shader_parameter("hole", hole); tree_mat.set_shader_parameter("hole", hole)


## fog pushed far out while the far view shows (gFarFog); game._view_fog calls this
func far_fog(env: Environment) -> void:
	if not far_on() or far_root == null: return
	var D := far_d()
	var st: float = g.sky.storm_k if g.sky else 0.0   # a highstorm closes it in again
	env.fog_depth_begin = maxf(env.fog_depth_begin, lerpf(60.0 + D * 0.05, 0.0, st))
	env.fog_depth_end = maxf(env.fog_depth_end, lerpf(D, 0.0, st))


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
		if f.d.work == "tavern": return {"k": "work", "at": "tavern"}   # Rosa has a roof, and guests coming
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
	if SafeZone.near(g, g.player.x, g.player.z): return   # no warning in a town's quiet ground; it comes when you step out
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
	var wood := Signs._board_mat()   # the same dark planks as every other sign (it was flat brown)
	var post := MeshInstance3D.new(); var pb := BoxMesh.new(); pb.size = Vector3(0.16, 2.6, 0.16); post.mesh = pb; post.material_override = wood; post.position.y = 1.3; HouseKit.stand(post); sign.add_child(post)
	var brd := MeshInstance3D.new(); var bb := BoxMesh.new(); bb.size = Vector3(0.08, 1.74, 2.6); brd.mesh = bb; brd.material_override = wood; brd.position = Vector3(0, 1.97, 0); sign.add_child(brd)
	var lines: Array = [["THE ROAD WEST", "#f6cf4e"], ["Lower Aldmoor", "#efe6d6"], ["The Depths: the Stair-Keep, in town", "#efe6d6"]]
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
			l.font = UIFont.body() if i else UIFont.title()
			l.width = 560.0; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.double_sided = false
			l.position = Vector3(side * 0.11, 2.64 - i * 0.21 - (0.0 if i == 0 else (0.04 if i < 3 else 0.12)), 0); l.rotation.y = side * PI / 2.0; sign.add_child(l)
	# a few steps down the road and off to its side: at the gate it filled a corner of the screen as you came out
	var at := Vector2(Wild.KX - 9.0, Wild.KZ + 18.8)
	sign.position = Vector3(at.x, Wild.gy(at.x, at.y), at.y)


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
	var homes: Array = AldmoorMap.ANIMALS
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
			if not _an_ok(x, z): continue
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


## a town animal may stand here: not in a wall, not in any building (they kept wandering in through the doorways)
func _an_ok(x: float, z: float) -> bool:
	return not g.dun.is_wall(x, z) and g.town.room_at(x, z) == ""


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
			if _an_ok(tx, tz): a.tx = tx; a.tz = tz
		# cats keep away from you; dogs come to say hello
		var dp := Vector2(a.x - p.x, a.z - p.z)
		if a.k == "cat" and dp.length() < 2.0: a.tx = a.x + dp.normalized().x * 2.5; a.tz = a.z + dp.normalized().y * 2.5
		if a.k == "dog" and dp.length() < 6.0 and dp.length() > 1.4 and _an_ok(p.x, p.z): a.tx = p.x; a.tz = p.z
		var v := Vector2(a.tx - a.x, a.tz - a.z)
		var sp: float = {"hen": 0.8, "rooster": 0.8, "cat": 1.4, "dog": 2.2, "horse": 1.0, "cow": 0.5}.get(a.k, 0.7)
		if v.length() > 0.15:
			var m := v.normalized() * minf(v.length(), sp * dt)
			if _an_ok(a.x + m.x, a.z + m.y): a.x += m.x; a.z += m.y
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
			if g.in_wild: g.say("Word comes: %s's camp has fallen to the Chasmborn!" % C.name, Color("#ff7a5a"))
		else: st.g = maxi(0, int(st.g) - roundi(stren * 0.6))


## a fallen camp is ash and Chasmborn when you get there (campRuin, campOccupy); shattered.build calls this
func camp_fallen_build(C: Dictionary, n: Node3D) -> void:
	var ash := HouseKit.mat("world/old_timber", Color(0.34, 0.31, 0.29)); var bl := Art.cloth("burlap", Color("#2c2622"))   # charred poles, scorched cloth
	var cm := CylinderMesh.new(); cm.top_radius = 0.25; cm.bottom_radius = 1.6; cm.height = 0.8; cm.radial_segments = 28; cm.rings = 7
	var heap := WorldArt.rumple(cm, 0.75, 0.55)   # a tent's cloth, down in a heap over its poles
	for k in Shattered.tents():
		var q := Shattered.tent_at(k)
		var cn := MeshInstance3D.new(); cn.mesh = heap; cn.material_override = bl; cn.position = Vector3(q.x, 0.32, q.z); cn.rotation.y = q.y + k * 1.9; n.add_child(cn)
		for i in 3: HouseKit._box(cn, Vector3(0.08, 1.9, 0.08), Vector3(cos(i * 2.1), 0.2, sin(i * 2.1)) * 0.55, ash).rotation = Vector3(0.5 + i * 0.25, i * 2.1, 0.4)
	var P: Dictionary = Shattered.plans.get("c:" + str(C.id), {})   # the pavilion burnt down to its low cloth walls (still in the way)
	if not P.is_empty(): Shattered.draw_pavilion(n, P, 0.0, bl, true)
	for q in [Vector2(-4, -4), Vector2(4, -4), Vector2(-4, 4), Vector2(4, 4)]:
		HouseKit._box(n, Vector3(0.18, 2.2, 0.18), Vector3(q.x, 1.1, q.y), ash).rotation.z = 0.3
	Signs.posted(n, "The fallen warcamp of " + str(C.name).trim_prefix("Warlord "), Vector3(0, 0, 23.0), 0.0, Color("#ff7a5a"), 4.4)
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
	g.say("%s's camp is in the hands of the Chasmborn. Clear them out to win it back!" % C.name, Color("#ff7a5a"))


func on_kill(e) -> void:
	if not e.has_meta("occ"): return
	var id: String = e.get_meta("occ")
	if g.enemies.any(func(o): return o != e and o.get_meta("occ", "") == id and o.hp > 0.0): return
	var S = g.shattered; var st: Dictionary = S.camp_state(id)
	if float(st.get("fall", 0.0)) <= 0.0: return
	st.fall = 0.0; st.g = 80
	var C: Dictionary = S.camp_of(id)
	S.pr_add(id, 40)
	g.say("You drive the Chasmborn out. %s's banner flies over the camp again." % C.get("name", "The warlord"), Color("#ffd84a")); Sfx.play("level", -4.0)
	S.unbuild(id)


# ================================================================ a guild member who travels with you (GMEM, compD, compTick)

const GMFIRST := ["Lyra", "Bram", "Kestrel", "Odo", "Mirabel", "Tavish", "Sera", "Garrick", "Wren", "Ilse", "Corin", "Nadia", "Fenn", "Rosalind", "Hugo", "Elspeth", "Dax", "Marigold", "Torvin", "Yuna", "Bastien", "Pip", "Greta", "Soren", "Isolde", "Jory", "Tamsin", "Rook", "Vesna", "Ambrose"]
const GMEPI := ["the Swift", "Ironjaw", "the Lucky", "of the Long Road", "Half-Elf", "the Quiet", "Stormborn", "the Bold", "Ashfoot", "the Kind", "Ravenhair", "Two-Swords", "the Patient", "Brightshield", "the Wanderer", "Oakheart", "the Sly", "Goldtooth", "the Unbroken", "Moonsong", "the Tall", "Quickfingers", "the Grey", "Thornfist", "Dawnbringer", "the Lost", "Red Cloak", "Frostbeard", "the Merry", "Lionmane"]
const GMCLS := [["Swordsman", "sword", "#c0c8d8"], ["Archer", "bow", "#7ac060"], ["Lancer", "spear", "#d0a040"], ["Mage", "bow", "#a070ff"], ["Cleric", "sword", "#f0e0a0"], ["Rogue", "sword", "#5a5a6a"], ["Berserker", "spear", "#d04030"], ["Ranger", "bow", "#3a8a5a"]]
const GMLINE := ["Another day, another goblin.", "I hear the Titans are restless.", "Pay me well and I fight better.", "The S-ranks never buy their own drinks.", "I once saw a Chasm Leviathan. Once.", "Bandits again on the Sandhaven road.", "Need a hand? I have two.", "I am saving up for an Anelse Blade.", "Ranks are just letters. Courage is not.", "My last party ran away. I did not."]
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
			cler_t = 4.0; p.mend(p.max_hp * 0.08)


func dismiss_body() -> void:
	if comp != null and is_instance_valid(comp.node): comp.node.queue_free()
	if comp != null: g.roads.allies.erase(comp)
	comp = null


## the hire page (part of guildUI)
func draw_hire(s0, R: Rect2, x: float, y: float) -> void:
	var m0 = hired()
	y = s0.title(R, x, y, "Hire a companion", 26, Color("#ffe8b0"), "One guild member at a time walks with you out in the world. A Cleric heals you; the others fight.") + 22
	if m0 != null:
		s0._txt(Vector2(x, y + 14), "With you: %s, %s (rank %s)" % [m0.n, m0.cls, g.quests.GR[int(m0.r)]], 16, Color(m0.c))
		s0._btn(Rect2(x + 520, y - 4, 140, 26), "Part ways", "w2fire"); y += 30
	var L: Array = members().duplicate()
	L.sort_custom(func(a, b): return int(a.r) < int(b.r))
	var cw := (R.size.x - 60.0) / 2.0
	for i in L.size():
		var m: Dictionary = L[i]
		var cx := x + (i % 2) * (cw + 12.0); var cy := y + 8 + (i / 2) * 34
		if cy > R.end.y - 40: break
		UIKit.card(s0, Rect2(cx, cy, cw, 30), Color(1, 1, 1, 0.04))
		s0._txt(Vector2(cx + 14, cy + 21), g.quests.GR[int(m.r)], 18, Color(g.quests.GRC[int(m.r)]), true)
		s0._txt(Vector2(cx + 34, cy + 20), "%s · %s" % [m.n, m.cls], 14, Color(m.c))
		s0._btn(Rect2(cx + cw - 148, cy + 2, 140, 26), "Hire: %d" % HIRE[int(m.r)], "w2hire", m.id, g.player.coins >= HIRE[int(m.r)] and (m0 == null or m0.id != m.id), true)


func act(s0, a: String, arg) -> void:
	match a:
		"w2hire": s0.msg = hire(str(arg)); g.say(s0.msg, Color("#ffe8a0"))
		"w2fire": g.say(dismiss(), Color("#cbb898"))


# ================================================================ the houses of the other kingdoms (roomStamp, roomBuild)
## Who lives in each kingdom house and what they say (HOUSEN by house index after the keep: house name, look, role).
## Since task 59 (package D) the houses are walk-in (RealmWorld.lay_kingdom): the residents live in them (Roads.town_crowd,
## keys home:<realm>:<i>) and HOUSEL's lines are their greetings. The [G] swap rooms are gone.

const HOUSEN := [["Inn", "bard", "the Innkeeper"], ["Weaver's Home", "villager", "the Weaver"], ["Hunter's Lodge", "villager", "the Hunter"], ["Healer's House", "robe", "the Healer"], ["Miller's Home", "villager", "the Miller"], ["Old Cottage", "robe", "the Elder"]]
const HOUSEL := {"Inn": ["Rooms are cheap and the stew is hot. The stew is also mostly turnip.", "Travellers come through all day. I hear everything, sooner or later."],
	"Weaver's Home": ["Mind the loom. That cloth is for the keep.", "Every colour in this kingdom passes through my hands first."],
	"Hunter's Lodge": ["The deer have gone quiet near the walls. Something bigger is out there.", "Wipe your boots. I just swept."],
	"Healer's House": ["Sit, if you're bleeding. Stand, if you're not.", "Most of what I do is tell people to drink water and sleep."],
	"Miller's Home": ["The wheel turns whether I'm there or not. I like to be there.", "Flour gets everywhere. Everywhere."],
	"Old Cottage": ["I remember when these walls were new. They were not much better then.", "Sit with me a while. The young never do."]}
## the ruler's steward in the great hall (formatted with the ruler's name, then the kingdom's)
const STEWARDL := ["{r} holds court in the plaza. The hall is for feasts and for bad news.", "Welcome to {k}. Please don't touch the throne."]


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
	if g.in_wild and not (sign != null and is_instance_valid(sign)) and g.turn(): sign_build()
	gate_tick(dt)
	animals_tick(dt)
	camp_tick(dt)
	comp_tick(dt)


func clear() -> void:
	for b in beams: if is_instance_valid(b): b.queue_free()
	beams = []
	if sign != null and is_instance_valid(sign): sign.queue_free()
	sign = null
	dismiss_body()
	animals_clear()
