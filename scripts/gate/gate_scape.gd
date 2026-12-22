class_name GateScape
## A gate's landscape: what the place behind it is made of. The built brick dungeon is one answer; the others are
## natural: caves under a rock roof, sunken valleys under an open sky, and islands adrift in another dimension.
## The gate rolls its scene from its own seed when it opens (`pick`) and keeps the id on itself (`scape`), so the
## same gate is always the same place. Scenes, weights and every number: data/gates/landscapes.json.
## Rock walls, stalagmites, mushrooms, floating rocks and ruins are this project's own models (assets/models/gate/land,
## built by tools/art_kit/scripts/gate_land_props.py); trees, bushes and crystals come from the world pack.

const DATA := "res://data/gates/landscapes.json"
const VOID_SKY := preload("res://scripts/gate/gate_void_sky.gdshader")

static var _D := {}
static var _mats := {}
static var _on := false        # a landscape has its hands on the environment
static var _sky: Sky
const LAND := "res://assets/models/gate/land/"
static var _land := {}         # model name -> Mesh as imported (null if it didn't load)
static var _dressed := {}      # model + its materials -> Mesh wearing them


static func data() -> Dictionary:
	if _D.is_empty(): _D = Gates.load_json(DATA)
	return _D


static func scene_by_id(id: String) -> Dictionary:
	for s in data().get("scenes", []):
		if s.id == id: return s
	return {}


## the gate's scene, or {} for the built dungeon (gates from before landscapes have none). A mixed gate (Gates.merge)
## blends its second scene into the first (`blend`).
static func scene(q: Dictionary) -> Dictionary:
	var id := str(q.get("scape", ""))
	if id == "": return {}
	var id2 := str(q.get("scape2", ""))
	if id2 == "" or int(q.get("mix", 0)) <= 0: return scene_by_id(id)
	return blend(scene_by_id(id), scene_by_id(id2))


static var _blends := {}
## two scenes run together, for a mixed gate. The first gives the style, the shape and the rock walls; the second the
## ground underfoot; sky, fog, light and sun lie between them; growing and lying things come from both (each list's
## chances halved, so the place is as full as either alone); motes from the first that has any. Numbers: ranks.json mix.
static func blend(A: Dictionary, B: Dictionary) -> Dictionary:
	if B.is_empty() or A.is_empty() or str(A.get("id", "")) == str(B.get("id", "")): return A
	var key := "%s+%s" % [A.id, B.id]
	if _blends.has(key): return _blends[key]
	var k := float(Gates.load_json("res://data/gates/ranks.json").get("mix", {}).get("blend", 0.5))
	var O: Dictionary = A.duplicate(true)
	O.id = key; O.mixed = [str(A.id), str(B.id)]
	O.name = "%s and %s" % [str(A.get("name", "")), str(B.get("name", ""))]
	O.blurb = "Beyond it: two places torn into one, %s and %s." % [str(A.get("name", "")), str(B.get("name", ""))]
	for f in ["floor", "floor_tint"]:
		if B.has(f): O[f] = B[f]
		else: O.erase(f)
	var mix_c := func(a, b) -> String: return Color(str(a)).lerp(Color(str(b)), k).to_html(false)
	for f in ["fog", "ambient"]:
		if A.has(f) and B.has(f): O[f] = mix_c.call(A[f], B[f])
	if A.has("ambient_energy") and B.has("ambient_energy"): O.ambient_energy = lerpf(float(A.ambient_energy), float(B.ambient_energy), k)
	if A.has("fog_range") and B.has("fog_range"): O.fog_range = [lerpf(float(A.fog_range[0]), float(B.fog_range[0]), k), lerpf(float(A.fog_range[1]), float(B.fog_range[1]), k)]
	for grp in ["sky", "void", "sun", "lights"]:   # colours between the two, other numbers between the two
		if not (A.get(grp) is Dictionary and B.get(grp) is Dictionary): continue
		var G: Dictionary = O[grp]
		for f in G.keys():
			if not B[grp].has(f): continue
			var va = A[grp][f]; var vb = B[grp][f]
			if va is String and str(va).begins_with("#"): G[f] = mix_c.call(va, vb)
			elif (va is float or va is int) and (vb is float or vb is int): G[f] = lerpf(float(va), float(vb), k)
	if not O.has("lights") and B.has("lights"): O.lights = B.lights.duplicate(true)
	if not O.has("motes") and B.has("motes"): O.motes = B.motes.duplicate(true)
	var both := func(la: Array, lb: Array) -> Array:   # each list's chances halved, the two lists taking turns
		var out: Array = []
		for i in maxi(la.size(), lb.size()):
			for L in [la, lb]:
				if i >= L.size(): continue
				var sp: Dictionary = L[i].duplicate(true)
				sp.chance = float(sp.get("chance", 0.1)) * 0.5
				out.append(sp)
		return out
	for f in ["edge", "ground", "rim", "islet"]:
		if A.has(f) or B.has(f): O[f] = both.call(A.get(f, []), B.get(f, []))
	var LA: Dictionary = A.get("land", {}); var LB: Dictionary = B.get("land", {})
	var LO := {}
	for f in ["edge", "ground", "roof"]:
		if LA.has(f) or LB.has(f): LO[f] = both.call(LA.get(f, []), LB.get(f, []))
	O.land = LO
	_blends[key] = O
	return O


## a mixed gate's second scene: one of the second theme's scenes in the first scene's style (so the ground keeps
## one shape), its own dice off the gate's seed. "" when the first is the built dungeon.
static func pick_mix(seed: int, first: String, theme2: String) -> String:
	var A := scene_by_id(first)
	if A.is_empty(): return ""
	var dice := RandomNumberGenerator.new(); dice.seed = hash([seed, "scape2"]) & 0x7FFFFFFF
	var pool: Array = []
	for s in data().get("scenes", []):
		if s.get("style", "") == A.get("style", "") and (not s.has("themes") or theme2 in s.themes): pool.append(s.id)
	var own: Array = pool.filter(func(id): return id != first)   # another scene than the first when there is one
	if not own.is_empty(): pool = own
	return "" if pool.is_empty() else str(pool[dice.randi() % pool.size()])


static func shape(SC: Dictionary) -> Dictionary:
	return {} if SC.is_empty() else data().get("shape", {}).get(SC.get("style", ""), {})


## which landscape a new gate gets: a style by its rank's weights, then one of the scenes its theme allows.
## Its own dice off the gate's seed, so nothing else the gate rolls moves.
static func pick(seed: int, rank: String, theme: String) -> String:
	var dice := RandomNumberGenerator.new(); dice.seed = hash([seed, "scape"]) & 0x7FFFFFFF
	var W: Dictionary = data().get("weights", {}).get(rank, {})
	var tot := 0.0
	for k in W: tot += float(W[k])
	if tot <= 0.0: return ""
	var a := dice.randf() * tot
	var style := "built"
	for k in W:
		a -= float(W[k])
		if a <= 0.0: style = k; break
	if style == "built": return ""
	var pool: Array = []
	for s in data().get("scenes", []):
		if s.get("style", "") == style and (not s.has("themes") or theme in s.themes): pool.append(s.id)
	return "" if pool.is_empty() else str(pool[dice.randi() % pool.size()])


static func _mat(set_path: String, tint := Color.WHITE) -> Material:
	var key := "%s|%s|%s" % [set_path, tint.to_html(), Art.tier()]
	if not _mats.has(key):
		var m: Material = Art.pack_material(set_path, tint)
		if m == null:   # the set didn't load: plain colour, so the place still stands
			var f := StandardMaterial3D.new(); f.albedo_color = Color("#6a6a6a") * tint; f.roughness = 0.9; m = f
		elif m is StandardMaterial3D and (m as StandardMaterial3D).emission_enabled:   # fire in the rock is molten orange: its pale yellow read as holes in the wall
			m = m.duplicate(); (m as StandardMaterial3D).emission = Color("#ff8a40")
		_mats[key] = m
	return _mats[key]


## one of the landscape models as it was imported; null if it isn't there
static func land_mesh(name: String) -> Mesh:
	if not _land.has(name):
		var path := LAND + name + ".glb"
		var out: Mesh = null
		var ps: PackedScene = load(path) if ResourceLoader.exists(path) else null
		if ps != null:
			var root := ps.instantiate()
			var mis: Array = [root] if root is MeshInstance3D else []
			mis.append_array(root.find_children("*", "MeshInstance3D", true, false))
			if not mis.is_empty(): out = (mis[0] as MeshInstance3D).mesh
			root.free()
		_land[name] = out
	return _land[name]


## a landscape model wearing the scene's own surfaces: `rock` is the scene's wall rock, `stone` its dressed stone,
## a mushroom's `stem` is pale and its `cap` glows in the given colour
static func land_dressed(name: String, SC: Dictionary, glow := "") -> Mesh:
	var src := land_mesh(name)
	if src == null: return null
	var key := "%s|%s|%s|%s|%s|%s" % [name, SC.get("wall", ""), SC.get("wall_tint", ""), SC.get("stone", ""), glow, Art.tier()]
	if not _dressed.has(key):
		var m: Mesh = src.duplicate()
		for i in m.get_surface_count():
			var mt := m.surface_get_material(i)
			var nm: String = mt.resource_name if mt != null else "rock"
			var use: Material
			match nm:
				"stone": use = _mat(str(SC.get("stone", data().get("ruin_stone", "world/castle_stone"))), Color(SC.get("stone_tint", "#ffffff")))
				"cap": use = _cap(Color(glow if glow != "" else "#c8b8a0"))
				"stem": use = _plain(Color("#d8d0bc"))
				_: use = _mat(str(SC.get("wall", "world/cave_rock")), Color(SC.get("wall_tint", "#ffffff")))
			m.surface_set_material(i, use)
		_dressed[key] = m
	return _dressed[key]


## a mushroom cap: its own colour with a soft glow, no white rim (a cap right in front of you mustn't white the view out)
static func _cap(c: Color) -> Material:
	var key := "cap|" + c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c.darkened(0.15); m.roughness = 0.6
		m.emission_enabled = true; m.emission = c.darkened(0.45); m.emission_energy_multiplier = 0.5
		_mats[key] = m
	return _mats[key]


static func _plain(c: Color) -> Material:
	var key := "plain|" + c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.85
		_mats[key] = m
	return _mats[key]


## what Dungeon.build needs to know to raise this landscape instead of brick
static func biome(B: Dictionary, SC: Dictionary, q: Dictionary, dun, quality := "full") -> void:
	var style := str(SC.get("style", ""))
	B.seed = int(q.seed)
	B.sky_h = float(data().get("open_sky_h", 60.0))
	B.no_torches = true
	B.wall_mat = _mat(str(SC.get("wall", "world/cave_rock")), Color(SC.get("wall_tint", "#ffffff")))
	B.floor_mat = _mat(str(SC.get("floor", "world/gravel")), Color(SC.get("floor_tint", "#ffffff")))
	B.fog = SC.get("fog", B.fog); B.hemi = SC.get("ambient", B.hemi)
	var wh: Array = SC.get("wall_h", [2.6, 3.2])
	if quality != "potato" and style != "dimension": B.rock_face = int(data().get("rock", {}).get("per_m", {}).get(quality, 3))   # one rock face (RockFace); the weakest machines keep plain blocks
	match style:
		"cave":
			B.wall_h = wh
			B.ceil_mat = _mat(str(SC.get("ceil", SC.get("wall", "world/cave_rock"))), Color(SC.get("ceil_tint", "#808080")))
			dun.WH = float(wh[0])   # the roof sits on the lowest rock
		"outdoor":
			B.wall_h = wh; B.no_ceil = true
			dun.WH = float(wh[0])
		"dimension":
			B.no_walls = true; B.no_ceil = true
			B.floor_depth = float(data().get("dimension", {}).get("floor_depth", 5.0))


## after the ground is built: the sky, light, air, and everything growing or lying about
static func dress(g, q: Dictionary, L: Dictionary, SC: Dictionary) -> void:
	var style := str(SC.get("style", ""))
	var dun = g.dun
	var env: Environment = g.env
	_on = true
	g.sky.sun.visible = false; g.sky.moon.visible = false   # the world's own sun and moon don't shine in here
	var fr: Array = SC.get("fog_range", [3, 18])
	env.fog_light_color = Color(SC.get("fog", "#080808")); env.background_color = env.fog_light_color
	env.fog_depth_begin = float(fr[0]); env.fog_depth_end = float(fr[1])
	env.ambient_light_color = Color(SC.get("ambient", "#707070")); env.ambient_light_energy = float(SC.get("ambient_energy", 0.6))
	if style != "cave":
		if _sky == null: _sky = Sky.new()
		if style == "outdoor":
			var K: Dictionary = SC.get("sky", {})
			var pm := ProceduralSkyMaterial.new()
			pm.sky_top_color = Color(K.get("top", "#3a6aa0")); pm.sky_horizon_color = Color(K.get("horizon", "#b8c8d8"))
			pm.ground_horizon_color = pm.sky_horizon_color; pm.ground_bottom_color = Color(SC.get("fog", "#808080"))
			pm.sun_angle_max = 12.0
			_sky.sky_material = pm
		else:
			var V: Dictionary = SC.get("void", {})
			var sm := ShaderMaterial.new(); sm.shader = VOID_SKY
			sm.set_shader_parameter("col_a", Color(V.get("a", "#05020c"))); sm.set_shader_parameter("col_b", Color(V.get("b", "#2a1250")))
			sm.set_shader_parameter("col_c", Color(V.get("c", "#8a4ad8")))
			sm.set_shader_parameter("stars", float(V.get("stars", 0.5))); sm.set_shader_parameter("swirl", float(V.get("swirl", 0.6)))
			_sky.sky_material = sm
		env.sky = _sky; env.background_mode = Environment.BG_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.fog_sky_affect = 0.25 if style == "outdoor" else 0.0
		var SU: Dictionary = SC.get("sun", {})
		var sun := DirectionalLight3D.new()
		sun.light_color = Color(SU.get("colour", "#ffffff")); sun.light_energy = float(SU.get("energy", 1.0))
		sun.rotation_degrees = Vector3(float(SU.get("pitch", -45)), float(SU.get("yaw", 30)), 0.0)
		sun.shadow_enabled = g.quality in ["full", "high"]
		sun.directional_shadow_max_distance = 40.0
		dun.add_child(sun)
	var N: int = L.N; var map: PackedByteArray = L.map
	var dice := RandomNumberGenerator.new(); dice.seed = hash([int(q.seed), "dress"]) & 0x7FFFFFFF
	var gdice := RandomNumberGenerator.new(); gdice.seed = hash([int(q.seed), "dress_ground"]) & 0x7FFFFFFF   # small ground cover: thinned by quality without moving anything else
	var dens: float = clampf(float(Quality.p("foliage_density")), 0.25, 1.0) if Quality.p("foliage_density") != null else 1.0
	# sort the tiles: open ground, open ground against rock ("edge"), and the rock ring round it ("rim")
	var ground: Array = []; var edge: Array = []; var rim: Array = []
	var ex := Vector2i(int(L.exit.cx), int(L.exit.cz))
	var keep := {}   # tiles to leave bare: the way out, the middle of each room (chests, the master), the secret's wall
	for r in L.rooms:
		for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: keep[Vector2i(r.cx, r.cz) + d] = true
	keep[ex] = true; keep[ex + Vector2i(0, 1)] = true
	if int(q.get("gen", 0)) >= 4:   # the way out stands against any wall now (GateGen.way_out): keep its ground clear all round
		for d in GateGen.DIRS: keep[ex + d] = true
	var SE: Dictionary = L.get("secret", {})
	for z in N:
		for x in N:
			var c := Vector2i(x, z)
			var open := map[z * N + x] == 0
			var touch := Vector2i.ZERO; var any := false
			for d in GateGen.DIRS:
				var n: Vector2i = c + d
				if n.x < 0 or n.y < 0 or n.x >= N or n.y >= N: continue
				if (map[n.y * N + n.x] == 0) != open: touch = d; any = true
			if not SE.is_empty() and maxi(absi(x - int(SE.x)), absi(z - int(SE.z))) <= 1: continue
			if open:
				if keep.has(c): continue
				if any: edge.append([c, touch])
				else: ground.append(c)
			elif any: rim.append([c, touch])
	var DC: Array = [dice]   # which dice the two helpers below throw
	var bag := {}   # "model|leaves|glow" -> [[Transform3D, Color]]
	var put := func(spec: Dictionary, pos: Vector3, big: float, show: bool) -> void:
		var vs: Array = WorldArt.variants(str(spec.tree), str(spec.get("leaves", "summer"))) if spec.has("tree") else WorldArt.variants(str(spec.get("prop", "rock")), str(spec.get("leaves", "summer")), true)
		if vs.is_empty(): return
		var v: Array = WorldArt.pick(vs, DC[0].randf())
		var sc: float = float(v[2]) * big * DC[0].randf_range(0.8, 1.2)
		var t := Transform3D(Basis(Vector3.UP, DC[0].randf() * TAU).scaled(Vector3(sc, sc, sc)), pos)
		if not show: return   # the dice are thrown either way, so a lower quality shows the same things, fewer
		var key := "%s|%s|%s" % [v[0], spec.get("leaves", "summer"), spec.get("glow", "")]
		if not bag.has(key): bag[key] = []
		bag[key].append([t, Color(spec.get("colour", "#ffffff"))])
	var roll := func(specs: Array, pos: Vector3, big: float, show: bool) -> void:
		for spec in specs:
			if DC[0].randf() < float(spec.get("chance", 0.1)):
				put.call(spec, pos, big, show); return
	DC[0] = gdice
	for c in ground:
		var show := gdice.randf() < dens
		roll.call(SC.get("ground", []), Vector3(c.x + gdice.randf_range(0.2, 0.8), 0.0, c.y + gdice.randf_range(0.2, 0.8)), 0.8, show)
	DC[0] = dice
	for e in edge:   # tucked against the rock, out of the way of feet
		var c: Vector2i = e[0]; var d: Vector2i = e[1]
		roll.call(SC.get("edge", []), Vector3(c.x + 0.5 + d.x * 0.38, 0.0, c.y + 0.5 + d.y * 0.38), 0.7, true)
	_land_props(dun, q, L, SC, ground, edge, style)
	var wh: Array = SC.get("wall_h", [2.6, 3.2])
	if style == "outdoor":
		for e in rim:   # trees along the clifftop, leaning over the valley
			var c: Vector2i = e[0]
			var h := Dungeon.cell_h(c.x, c.y, int(q.seed), float(wh[0]), float(wh[1]))
			var at := Vector2(c) + Vector2(0.5, 0.5); var b: Vector2i = c - e[1]
			if g.quality != "potato" and dun.wall_raw(b.x, b.y): at -= Vector2(e[1]) * 0.7   # a step back from the brow, where the hill climbs over its roots
			roll.call(SC.get("rim", []), Vector3(at.x, h, at.y), 1.0, true)
	elif style == "dimension":
		_islets(dun, q, L, SC, rim, dice, roll, g.quality == "potato")
	for key in bag:
		var P: PackedStringArray = str(key).split("|")
		var mesh: Mesh = WorldArt.model(P[0], P[1])
		if mesh == null: continue
		var items: Array = bag[key]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		var col := WorldArt.coloured(P[0])
		mm.use_colors = col; mm.mesh = mesh; mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i, items[i][0])
			if col: mm.set_instance_color(i, items[i][1])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
		if P[2] != "": mi.material_override = WorldArt.crystal_mat(Color(P[2]), 1.0)
		elif P[0].begins_with("rock") or P[0].begins_with("boulder"): mi.material_override = _mat(str(SC.get("wall", "world/cave_rock")), Color(SC.get("wall_tint", "#ffffff")))   # fallen from the walls round it
		if P[0].begins_with("grass") or P[0].begins_with("pebbles"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dun.add_child(mi)
	# light where there is no sun to speak of: one glow in every room
	if SC.has("lights"):
		var LI: Dictionary = SC.lights
		for r in L.rooms:
			var l := OmniLight3D.new(); l.light_color = Color(LI.get("colour", "#ffffff")); l.light_energy = float(LI.get("energy", 1.0))
			l.omni_range = float(LI.get("range", 7.0)) * (1.4 if r.kind == "boss" else 1.0); l.shadow_enabled = false
			l.position = Vector3(r.cx + 0.5, 2.0, r.cz + 0.5); dun.add_child(l)
	if SC.has("motes") and g.quality != "potato": _motes(dun, N, SC.motes, style)


## this project's own models about the place: stalagmites and mushrooms against the rock, stalactites from a cave's
## roof, fallen ruins. Lists in the scene's `land` ({edge, ground, roof}: [{model, chance, size?, glow?}]). Own dice,
## so adding to these never moves the pack's trees and rocks.
static func _land_props(dun, q: Dictionary, L: Dictionary, SC: Dictionary, ground: Array, edge: Array, style: String) -> void:
	var LP: Dictionary = SC.get("land", {})
	if LP.is_empty(): return
	var dice := RandomNumberGenerator.new(); dice.seed = hash([int(q.seed), "land"]) & 0x7FFFFFFF
	var bag := {}   # "model|glow" -> [Transform3D]
	var throw := func(specs: Array, pos: Vector3, flip: bool) -> void:
		for spec in specs:
			if dice.randf() >= float(spec.get("chance", 0.1)): continue
			var sz: Array = spec.get("size", [0.8, 1.3])
			var s := dice.randf_range(float(sz[0]), float(sz[1]))
			var b := Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(s, s, s))
			if flip: b = Basis(Vector3.RIGHT, PI) * b   # turned over to hang, not mirrored (a mirror would show its inside)
			var key := "%s|%s" % [spec.get("model", ""), spec.get("glow", "")]
			if not bag.has(key): bag[key] = []
			bag[key].append(Transform3D(b, pos))
			return
	var N: int = L.N; var map: PackedByteArray = L.map
	var pull := -0.12 if style == "dimension" else 0.3   # against the rock; on an island, back from the drop
	for e in edge:
		var c: Vector2i = e[0]; var d: Vector2i = e[1]
		var side := dice.randf_range(-0.3, 0.3)
		var o: Vector2i = c - d   # rock on the other side too: a narrow way, kept clear
		var narrow := o.x >= 0 and o.y >= 0 and o.x < N and o.y < N and map[o.y * N + o.x] != 0
		var pos := Vector3(c.x + 0.5 + d.x * pull + absf(d.y) * side, 0.0, c.y + 0.5 + d.y * pull + absf(d.x) * side)
		if narrow: continue
		throw.call(LP.get("edge", []), pos, false)
	for c in ground:
		throw.call(LP.get("ground", []), Vector3(c.x + dice.randf_range(0.2, 0.8), 0.0, c.y + dice.randf_range(0.2, 0.8)), false)
	if style == "cave" and LP.has("roof"):
		var tiles: Array = ground + edge.map(func(e): return e[0])
		for c: Vector2i in tiles:   # each hangs from the rock right over it
			var at := Vector2(c.x + dice.randf_range(0.15, 0.85), c.y + dice.randf_range(0.15, 0.85)); var up := 0.0
			for r: Vector2 in [Vector2.ZERO, Vector2(0.35, 0), Vector2(-0.35, 0), Vector2(0, 0.35), Vector2(0, -0.35)]: up = maxf(up, RockFace.roof_at(dun, at.x + r.x, at.y + r.y))
			throw.call(LP.roof, Vector3(at.x, up + 0.05, at.y), true)   # its broad root inside the rock all round
	for key in bag:
		var P: PackedStringArray = str(key).split("|")
		var mesh := land_dressed(P[0], SC, P[1])
		if mesh == null: continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = bag[key].size()
		for i in bag[key].size(): mm.set_instance_transform(i, bag[key][i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
		dun.add_child(mi)


## a dimension's loose pieces: small islets hanging off the island's edge, and rubble adrift farther out
static func _islets(dun, q: Dictionary, L: Dictionary, SC: Dictionary, rim: Array, dice: RandomNumberGenerator, roll: Callable, potato := false) -> void:
	var DM: Dictionary = data().get("dimension", {})
	var N: int = L.N; var map: PackedByteArray = L.map
	var xf: Array = []
	var rocks: Array = [[], []]   # the same pieces as modelled rocks (flat top at y 0, a point below), two shapes turn about
	for e in rim:
		if dice.randf() >= float(DM.get("islet_chance", 0.3)): continue
		var c: Vector2i = e[0]
		var top := dice.randf_range(-1.4, 0.45); var w := dice.randf_range(0.55, 0.95); var h := dice.randf_range(0.8, 2.6)
		xf.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(w, h, w)), Vector3(c.x + 0.5, top - h / 2.0, c.y + 0.5)))
		rocks[xf.size() % 2].append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(w * 1.15, h / 1.2, w * 1.15)), Vector3(c.x + 0.5, top, c.y + 0.5)))
		roll.call(SC.get("islet", []), Vector3(c.x + 0.5, top - 0.05, c.y + 0.5), 0.8, true)
	var reach := int(DM.get("far_reach", 9))
	for z in range(-reach, N + reach):
		for x in range(-reach, N + reach):
			if dice.randf() >= float(DM.get("far_chance", 0.03)): continue
			var clear := true   # not over, under or right beside the ground you walk on
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					var a := x + dx; var b := z + dz
					if a >= 0 and b >= 0 and a < N and b < N and map[b * N + a] == 0: clear = false
			if not clear: continue
			var s := dice.randf_range(0.6, 2.4)
			xf.append(Transform3D(Basis.from_euler(Vector3(dice.randf() * 0.6, dice.randf() * TAU, dice.randf() * 0.6)).scaled(Vector3(s, s * dice.randf_range(0.6, 1.6), s)),
				Vector3(x + 0.5, dice.randf_range(-9.0, 7.0), z + 0.5)))
			var far: Transform3D = xf[-1]
			rocks[xf.size() % 2].append(Transform3D(far.basis.scaled_local(Vector3(1.3, 0.8, 1.3)), far.origin + far.basis.y * 0.4))
	if xf.is_empty(): return
	var ia := land_dressed("islet_a", SC); var ib := land_dressed("islet_b", SC)
	if ia != null and ib != null and not potato:
		for k in 2:
			if rocks[k].is_empty(): continue
			var rm := MultiMesh.new(); rm.transform_format = MultiMesh.TRANSFORM_3D; rm.mesh = [ia, ib][k]; rm.instance_count = rocks[k].size()
			for i in rocks[k].size(): rm.set_instance_transform(i, rocks[k][i])
			var ri := MultiMeshInstance3D.new(); ri.multimesh = rm
			ri.material_override = _mat(str(SC.get("wall", "lands/celestial_stone")), Color(SC.get("islet_tint", "#ffffff")))
			dun.add_child(ri)
		return
	var box := BoxMesh.new(); box.size = Vector3.ONE
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = box; mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
	mi.material_override = _mat(str(SC.get("wall", "lands/celestial_stone")), Color(SC.get("islet_tint", "#ffffff")))
	dun.add_child(mi)


## things in the air: snow, ash, embers, drifting light. One emitter over the whole place.
static func _motes(dun, N: int, M: Dictionary, style: String) -> void:
	var mat: Material = WorldArt.weather_mat(str(M.get("kind", "dust")), Color(M.get("colour", "#ffffff")), false, bool(M.get("glow", false)))
	if mat == null: return
	var top := 2.6 if style == "cave" else 7.0
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(N / 2.0, top / 2.0, N / 2.0)
	var fall := float(M.get("fall", 0.1))
	pm.gravity = Vector3(0.0, -fall, 0.0); pm.direction = Vector3(0.3, -signf(fall), 0.1); pm.spread = 40.0
	pm.initial_velocity_min = 0.05; pm.initial_velocity_max = 0.25
	pm.scale_min = 0.6; pm.scale_max = 1.3
	p.process_material = pm
	var qm := QuadMesh.new(); qm.size = Vector2(0.07, 0.07); qm.material = mat
	p.draw_pass_1 = qm
	var pa = Quality.p("particle_amount")
	p.amount = clampi(int(N * N * float(M.get("per_tile", 0.1)) * (float(pa) if pa != null else 1.0)), 30, 4000)
	p.lifetime = 7.0; p.preprocess = 7.0
	p.position = Vector3(N / 2.0, top / 2.0, N / 2.0)
	p.visibility_aabb = AABB(Vector3(-N / 2.0 - 2, -top, -N / 2.0 - 2), Vector3(N + 4, top * 2.0 + 2, N + 4))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dun.add_child(p)


## give the environment back: the real sky (or the plain dark of a dungeon) and the fog it had
static func restore(g) -> void:
	if not _on: return
	_on = false
	var env: Environment = g.env
	# fog distances are left alone: wherever you go next sets its own
	g.sky.sun.visible = g.sky.on; g.sky.moon.visible = g.sky.on
	if g.sky.on:
		env.sky = g.sky.sky; env.background_mode = Environment.BG_SKY; env.fog_sky_affect = 0.15
	else:
		env.background_mode = Environment.BG_COLOR; env.fog_sky_affect = 1.0
