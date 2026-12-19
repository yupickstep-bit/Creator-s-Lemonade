class_name Gates
extends Node3D
## Ranked gates (Dungeon Rework, Phase 2: docs/Dungeon_Rework_Plan.md section 5). Portals open in the wild over time,
## each with a rank (E..S), a theme and a seed that will rebuild the same dungeon every time (Phase 3). This owns
## every open gate: spawning, the portal you see, map markers, the prompt when you walk up, expiry and saving.
## All numbers come from data/gates/ranks.json and data/gates/themes.json (TUNE).
## Phase 3: stepping through builds the gate's dungeon from its seed (scripts/gate_gen.gd) as a cave-style instance
## (g.in_cave with g.cave.gate = id). Kills and opened chests are kept on the gate, so leaving and coming back
## rebuilds the same dungeon without them. Killing its master clears the gate.
## Saved in g.prog.gate (a world key: every character in the slot shares the same open gates). Not prog.gates:
## that key already holds Aldmoor's own gates (deep.gd).

var g
var R: Dictionary = {}          # ranks.json
var TH: Dictionary = {}         # themes.json
var RANKS: Array = []           # ["E", "D", ...]
var built := {}                 # gate id -> its portal node
var mats := {}                  # gate id -> its portal material
var near_gate = null            # the gate you stand at (its prompt shows), or null
var ui: Dictionary = {}         # the gate the panel is showing
var rng := RandomNumberGenerator.new()   # its own dice: spawning never touches the global randf() other systems use
var _spawn_t := 0.0
var inside: Dictionary = {}     # the gate you're inside, or {}
var D: Dictionary = {}          # its layout (GateGen.layout)
var exits: Array = []           # cells (Vector2i) that take you back out
var _exit_cd := 0.0

const DATA_R := "res://data/gates/ranks.json"
const DATA_T := "res://data/gates/themes.json"


func _ready() -> void:
	R = load_json(DATA_R); TH = load_json(DATA_T)
	RANKS = R.get("ranks", []).map(func(r): return r.id)
	rng.randomize()


static func load_json(path: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


## the saved gate state, made or repaired: {v, n (next id), seed (this world's gate seed), t (play-time clock), list}
func S() -> Dictionary:
	var G = g.prog.get("gate")
	if not (G is Dictionary): G = {}; g.prog.gate = G
	if not G.has("v"): G.v = 1
	if not G.has("n"): G.n = 0
	if not G.has("seed"): G.seed = rng.randi() & 0x7FFFFFFF
	if not G.has("t"): G.t = 0.0
	if not (G.get("list") is Array): G.list = []
	G.list = G.list.filter(func(q): return q is Dictionary and q.has("id") and q.has("x") and q.has("z"))
	return G


func rank_info(r: String) -> Dictionary:
	for q in R.get("ranks", []):
		if q.id == r: return q
	return {}


func theme_info(id: String) -> Dictionary:
	for q in TH.get("themes", []):
		if q.id == id: return q
	return {}


func rank_index(r: String) -> int: return RANKS.find(r)


## the rank of the land: the one whose monster levels hold this land's level (anything past the top is S)
func land_rank(level: int) -> String:
	for q in R.get("ranks", []):
		if level <= int(q.enemy_level[1]): return q.id
	return RANKS.back()


## each rank's spawn weight on land of rank `lr`: base weight, raised for the land's own rank and its neighbours
func weights(lr: String) -> Array:
	var sp: Dictionary = R.get("spread", {})
	var li := rank_index(lr); var out := []
	for q in R.get("ranks", []):
		var d: int = abs(rank_index(q.id) - li)
		var k: float = float(sp.get("own", 12.0)) if d == 0 else (float(sp.get("near", 4.0)) if d == 1 else pow(float(sp.get("far_base", 0.5)), d - 1))
		out.append(float(q.weight) * k)
	return out


func pick_rank(lr: String, dice: RandomNumberGenerator) -> String:
	var w := weights(lr); var tot := 0.0
	for v in w: tot += v
	var r := dice.randf() * tot
	for i in w.size():
		r -= w[i]
		if r <= 0.0: return RANKS[i]
	return RANKS.back()


## a theme that allows this rank: the land's home theme most of the time, otherwise any that fits
func pick_theme(rank: String, land: String, dice: RandomNumberGenerator) -> String:
	var ok: Array = TH.get("themes", []).filter(func(t): return rank in t.ranks)
	if ok.is_empty(): return ""
	var home: Array = ok.filter(func(t): return land in t.home)
	if not home.is_empty() and dice.randf() < float(TH.get("home_chance", 0.6)):
		return home[dice.randi() % home.size()].id
	return ok[dice.randi() % ok.size()].id


## make a gate's record (no checks on the place): used by spawning and by tests
func make_gate(x: float, z: float, rank := "", theme := "", flags := {}) -> Dictionary:
	var G := S()
	G.n = int(G.n) + 1
	var id := "g%d" % G.n
	var land := Wild.land_at(x, z)
	var lv := Wild.level_at(x, z)
	if rank == "": rank = pick_rank(land_rank(lv), rng)
	if theme == "": theme = pick_theme(rank, land, rng)
	var V: Dictionary = R.get("variants", {})
	var red: bool = flags.get("red", rng.randf() < float(V.get("red", 0.0)))
	var dbl: bool = flags.get("double", rng.randf() < float(V.get("double", 0.0)))
	var mis: bool = flags.get("mismatch", rank_index(rank) > 0 and rng.randf() < float(V.get("mismatch", 0.0)))
	var ri := rank_info(rank)
	var seed: int = hash([int(G.seed), id]) & 0x7FFFFFFF   # the dungeon behind it is rebuilt from this (Phase 3)
	var dice := RandomNumberGenerator.new(); dice.seed = seed
	var el: Array = ri.get("enemy_level", [1, 10])
	var Q := {"id": id, "rank": rank, "shown": RANKS[rank_index(rank) - 1] if mis else rank, "theme": theme, "seed": seed,
		"x": x, "z": z, "land": land, "lv": lv if lv >= int(el[0]) and lv <= int(el[1]) else dice.randi_range(int(el[0]), int(el[1])),
		"rooms": dice.randi_range(int(ri.rooms[0]), int(ri.rooms[1])), "t0": float(G.t), "t1": float(G.t) + float(ri.get("life_min", 30)) * 60.0,
		"state": "open", "red": red, "double": dbl, "mismatch": mis}
	G.list.append(Q)
	return Q


## gates still standing: open, or with a run going on inside ("inside")
func open_gates() -> Array:
	return S().list.filter(func(q): return q.state == "open" or q.state == "inside")


## a place for a new gate near (px, pz), or Vector2.INF: open ground, away from towns, kingdoms, other gates
func find_spot(px: float, pz: float) -> Vector2:
	var SP: Dictionary = R.get("spawn", {})
	var ground: Array = SP.get("ground", [0, 4, 5]).map(func(v): return int(v))   # JSON numbers are floats; tiles are ints
	for i in int(SP.get("tries", 40)):
		var a := rng.randf() * TAU
		var d := rng.randf_range(float(SP.get("min_dist_player", 60.0)), float(SP.get("max_dist_player", 240.0)))
		var x := floorf(px + cos(a) * d) + 0.5; var z := floorf(pz + sin(a) * d) + 0.5
		if spot_ok(x, z, ground, SP): return Vector2(x, z)
	return Vector2.INF


func spot_ok(x: float, z: float, ground: Array, SP: Dictionary) -> bool:
	if Wild.land_at(x, z) == "sea": return false
	var W = g.wild
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:   # the ring needs a little room
			if not (W.tile(floori(x) + dx, floori(z) + dz) in ground): return false
	if W.is_wall(x, z): return false
	if Vector2(x - W.gate.x, z - W.gate.y).length() < float(SP.get("town_gate_clear", 90.0)): return false
	if g.realm_world.safe(x, z): return false   # kingdoms, Titans' arenas, the great lairs
	for q in open_gates():
		if Vector2(x - q.x, z - q.z).length() < float(SP.get("min_gap", 120.0)): return false
	return true


## out in the wild: the clock runs, gates open and close, portals near you are built
func tick(dt: float) -> void:
	if not inside.is_empty(): _left_behind()   # out in the wild without walking out: you died in there, or loaded a save
	var G := S()
	if inside.is_empty():
		for q in G.list:
			if q.state == "inside": q.state = "open"   # a save made inside a gate: you're back outside it
	G.t = float(G.t) + dt
	var SP: Dictionary = R.get("spawn", {})
	# gates whose time is up close (they break instead once Phase 6 exists)
	for q in G.list:
		if (q.state == "open" or q.state == "inside") and float(G.t) >= float(q.t1): close_gate(q, "gone")
	var keep := float(R.get("closed_keep_s", 600.0))
	G.list = G.list.filter(func(q): return q.state == "open" or q.state == "inside" or float(G.t) < float(q.get("t_end", q.t1)) + keep)
	# underground (caves, the chasms) no gate opens and none is drawn; the clock still runs
	if g.in_cave or Wild.deep:
		near_gate = null
		for id in built.keys(): unbuild(id)
		return
	# a new gate now and then (a few at once in a world that has none yet)
	_spawn_t -= dt
	var n := open_gates().size()
	if _spawn_t <= 0.0 or (n == 0 and not G.get("first_done", false)):
		var want := 1 if G.get("first_done", false) else int(SP.get("first", 3))
		for i in want:
			if open_gates().size() >= int(SP.get("max_active", 8)): break
			var s := find_spot(g.player.x, g.player.z)
			if s != Vector2.INF:
				var Q := make_gate(s.x, s.y)
				G.first_done = true
				if Vector2(s.x - g.player.x, s.y - g.player.z).length() < 200.0:
					g.say("A Rank %s gate tears open nearby." % Q.shown, Color(rank_info(Q.shown).get("colour", "#ffffff")))
		_spawn_t = float(SP.get("interval_s", 300.0))
	# build or put away portals by distance, and find the one you stand at
	near_gate = null
	var p = g.player
	for q in G.list:
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		var up: bool = q.state == "open" or q.state == "inside"
		if up and not built.has(q.id) and d < float(SP.get("build_within", 200.0)): build(q)
		elif built.has(q.id) and (not up or d > float(SP.get("unbuild_past", 300.0))): unbuild(q.id)
		if up and d < float(SP.get("use_range", 3.2)): near_gate = q


func close_gate(q: Dictionary, why: String) -> void:
	q.state = why; q.t_end = float(S().t)
	if mats.has(q.id) and built.has(q.id):
		GatePortal.shatter(mats[q.id], self)
		var n: Node3D = built[q.id]; built.erase(q.id); mats.erase(q.id)
		get_tree().create_timer(1.3).timeout.connect(func(): if is_instance_valid(n): n.queue_free())


## the portal: an upright swirling ring coloured by its shown rank, a light, a stone threshold and its name
func build(q: Dictionary) -> void:
	var ri := rank_info(q.shown)
	var sz: float = float(ri.get("size", 1.0))
	var col := Color(ri.get("colour", "#ffffff"))
	var n := Node3D.new(); n.name = "gate_" + q.id
	n.position = Vector3(q.x, Wild.gy(q.x, q.z), q.z)
	var face := atan2(g.player.x - q.x, g.player.z - q.z)   # it opens facing the one who sees it first
	n.rotation.y = face
	var m: ShaderMaterial = GatePortal.material("red" if q.red else q.shown)
	var PO: Dictionary = R.get("portal", {})
	if Quality.p("texture_tier") != "potato": m.set_shader_parameter("intensity", float(PO.get("intensity_by", {}).get("red" if q.red else q.shown, PO.get("intensity", 3.0))))
	if q.mismatch: m.set_shader_parameter("swirl_speed", 0.9)   # a gate that lies about its rank churns too fast
	var disc := MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(2.6, 3.6) * sz; disc.mesh = qm
	disc.material_override = m; disc.position.y = 1.9 * sz
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(disc)
	var back := disc.duplicate(); back.rotation.y = PI; n.add_child(back)   # seen from both sides
	var stone := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = 1.5 * sz; cm.bottom_radius = 1.7 * sz; cm.height = 0.3; stone.mesh = cm
	stone.material_override = Art.surface("rock", Color("#8a8478")); stone.position.y = -0.08
	n.add_child(stone)
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = float(PO.get("light", 1.0)) * (1.0 + sz); l.omni_range = 7.0 * sz; l.position.y = 1.9 * sz
	l.shadow_enabled = false; n.add_child(l)
	var lab := Label3D.new(); lab.text = "Rank %s Gate\n%s" % [q.shown, theme_info(q.theme).get("name", "")]
	lab.modulate = col; lab.outline_size = 10; lab.font_size = 52; lab.pixel_size = 0.004
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.position.y = 4.1 * sz; n.add_child(lab)
	add_child(n)
	GatePortal.open(m, n)
	built[q.id] = n; mats[q.id] = m


func unbuild(id: String) -> void:
	if built.has(id): built[id].queue_free(); built.erase(id); mats.erase(id)


## leaving the wild puts every portal away (the gates stay in the save)
func clear() -> void:
	for id in built.keys(): unbuild(id)
	near_gate = null


## G at a gate: its page
func use(q: Dictionary) -> void:
	ui = q
	g.stations.open("gate")


## should the prompt warn you? (owner's answer: only when the gate is 2+ ranks above your Guild rank)
func warn(q: Dictionary) -> bool:
	var mine: int = g.quests.rank()   # Guild ranks F,E,D,C,B,A,S = 0..6; gate ranks E..S = 1..6
	return rank_index(q.shown) + 1 - mine >= int(R.get("warn_ranks_above", 2))


func minutes_left(q: Dictionary) -> int:
	return maxi(0, ceili((float(q.t1) - float(S().t)) / 60.0))


func draw(st, Rc: Rect2, x: float, y: float) -> void:
	var q: Dictionary = ui
	if q.is_empty(): return
	var W: float = Rc.size.x - 48
	var ri := rank_info(q.shown); var T := theme_info(q.theme)
	var col := Color(ri.get("colour", "#ffffff"))
	st._txt(Vector2(x, y), "Rank %s Gate: %s" % [q.shown, T.get("name", "?")], 26, col)
	y += 34
	var rl: Array = ri.get("rec_level", [1, 10])
	var lvtxt := ("%d+" % rl[0]) if int(rl[1]) >= 999 else ("%d to %d" % [rl[0], rl[1]])
	var lines := [
		"Recommended level: %s  (you are level %d)" % [lvtxt, int(Skills.sk(g).L)],
		"Monster level: about %d  ·  Rooms: %d  ·  Its master: %s" % [q.lv, q.rooms, T.get("boss", "?")],
		"Your Hunter rank (Guild rank): %s" % Quests.GR[g.quests.rank()],
		"It closes in %d minute%s." % [minutes_left(q), "" if minutes_left(q) == 1 else "s"],
	]
	for t in lines:
		st._txt(Vector2(x, y), t, 15, Color("#e8dcc0")); y += 24
	if warn(q):
		y = st._wrap(Vector2(x, y + 6), "Warning: this gate is far above your rank. Hunters of your standing don't come back from these.", 15, Color("#ff8a7a"), W)
	if q.red:
		y = st._wrap(Vector2(x, y + 6), "Its light is red. Red gates don't let you out until their master is dead.", 15, Color("#ff6a5a"), W)
	if q.mismatch:
		y = st._wrap(Vector2(x, y + 6), "The portal churns too fast for its colour. Something about it is wrong.", 15, Color("#ffb070"), W)
	y += 20
	st._btn(Rect2(x, y, 240, 30), "Step through the gate", "gatego", q.id, true, true)
	st._btn(Rect2(x + 256, y, 180, 30), "Leave it be", "gateleave", q.id)


func act(a: String, arg) -> void:
	match a:
		"gatego":
			var q = _by_id(str(arg))
			if q != null: enter(q)
		"gateleave":
			g.stations.close()


## a gate of any rank, theme and variant right beside you (for tests; not reachable from the game's menus)
func debug_spawn(rank: String, theme := "", flags := {}) -> Dictionary:
	var p = g.player
	var Q := make_gate(p.x + 4.0, p.z, rank, theme, flags)
	return Q


func _by_id(id: String):
	for q in S().list:
		if q.id == id: return q
	return null


# --- inside a gate (Phase 3) -------------------------------------------------------------------------------------

static var _LT := {}
static func layout_data() -> Dictionary:
	if _LT.is_empty(): _LT = GateGen.data()
	return _LT


## step through: build the dungeon from the gate's seed and put you in its start room, by the way out
func enter(q: Dictionary) -> void:
	var L := GateGen.layout(int(q.seed), str(q.rank), rank_info(q.rank), int(q.get("rooms", 0)))
	if not L.get("ok", false):
		g.stations.say("The gate's far side won't hold together. (It couldn't be built from seed %d.)" % int(q.seed), Color("#ff8a7a")); return
	if g.stations.visible: g.stations.visible = false; g.stations.mouse_filter = Control.MOUSE_FILTER_IGNORE; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var px: float = g.player.x; var pz: float = g.player.z
	g._clear()
	g.leave_wild()
	g.in_cave = true
	# the cave record: x/z are set so the save and a death sack both use the spot you stood on (cave.x+0.5, cave.z+7.5)
	g.cave = {"gate": q.id, "x": px - 0.5, "z": pz - 7.5, "bk": q.land if Wild.WBIO.has(q.land) else "plains", "lv": int(q.lv)}
	g.floor_n = int(q.lv)
	if not q.has("dead"): q.dead = []
	if not q.has("opened"): q.opened = []
	q.state = "inside"; q.runs = int(q.get("runs", 0)) + 1
	inside = q; D = L
	var LK: Dictionary = layout_data().get("looks", {}).get(q.theme, {})
	var B := {"n": theme_info(q.theme).get("name", "a gate"), "wall": "#6a6258", "floor": "#8a8070", "ceil": "#4a4440",
		"fog": LK.get("fog", "#080808"), "hemi": LK.get("hemi", "#706860"), "bodies": theme_info(q.theme).get("enemies", []),
		"wall_mat": GateTex.wall(q.theme, 1 + int(q.seed) % 3), "floor_mat": GateTex.floor(q.theme), "ceil_mat": GateTex.ceil(q.theme), "no_stairs": true}
	g.env.background_color = Color(B.fog); g.env.fog_light_color = Color(B.fog)
	g.env.ambient_light_color = Color(B.hemi); g.env.ambient_light_energy = 0.55
	g.env.fog_depth_end = 15.0
	g.player.jy = 0.0; g.player.vy = 0.0; g.stairs_sealed = false
	g.dun.WH = 2.6
	g.dun.load_layout(L)
	g.dun.compute_doors()
	g.dun.build(B)
	var S0: Dictionary = L.rooms[0]
	g.player.x = S0.cx + 0.5; g.player.z = S0.cz + 0.5; g.player.pitch = 0.0
	g.player.yaw = PI   # facing into the dungeon, the way out at your back
	exits = [Vector2i(L.exit.cx, L.exit.cz)]
	_portal_at(Vector2i(L.exit.cx, L.exit.cz), q, 0.0)
	_fill(q, L)
	if q.state == "cleared": _boss_exit()
	g.say("You step through into %s. The way back is the gate behind you%s." % [B.n, ", but a red gate holds until its master falls" if q.red else ""], Color(rank_info(q.shown).get("colour", "#e8d8b0")))
	g.play_music("scary_2_crypt")
	Sfx.play("stairs")
	g.save_now()


static var _FO := {}
static func foes() -> Dictionary:
	if _FO.is_empty(): _FO = load_json("res://data/gates/foes.json")
	return _FO


## what each room holds. Its own dice from the gate's seed, so the same gate always fills the same way; anything
## already killed or opened on an earlier run stays gone (q.dead / q.opened). Who: data/gates/foes.json (Phase 4).
## Phase 5 brings the mining nodes and gate materials.
func _fill(q: Dictionary, L: Dictionary) -> void:
	var dice := RandomNumberGenerator.new(); dice.seed = (int(q.seed) * 31 + 7) & 0x7FFFFFFF
	var BRK: Dictionary = layout_data().get("by_rank", {}).get(q.rank, {})
	var FO := foes()
	var FR: Dictionary = FO.get("by_rank", {}).get(q.rank, {})
	var T := theme_info(q.theme)
	var el: Array = rank_info(q.rank).get("enemy_level", [1, 10])
	var lv_at := func(depth: int) -> int:   # deeper rooms, a little stronger (never past the rank's range)
		return clampi(int(q.lv) + floori(depth * float(FO.get("level_per_depth", 0.6))), int(el[0]), int(el[1]))
	var elders: bool = rank_index(q.rank) >= rank_index(str(FO.get("elder_in_packs_from", "A")))
	for r in L.rooms:
		var lv: int = lv_at.call(int(r.get("depth", 0)))
		match r.kind:
			"combat":
				var n := dice.randi_range(int(BRK.get("pack", [2, 4])[0]), int(BRK.get("pack", [2, 4])[1]))
				for k in n:
					var m := _pick_mon(T, lv, dice, elders and dice.randf() < float(FO.get("elder_chance", 0.15)))
					var c := _cell_in(r, dice)
					_mon(q, "e%d_%d" % [r.i, k], m, c, lv)
			"elite":
				var m := _pick_mon(T, lv, dice, false)
				var c := _cell_in(r, dice)
				var mods := _roll_mods(FR, dice)   # rolled even if it's dead, so the dice stay in step
				var e = _mon(q, "e%d_0" % r.i, m, c, lv)
				if e != null: make_elite(e, mods)
			"treasure", "secret":
				var c := Vector2(r.cx + 0.5, r.cz + 0.5)
				if not ("c%d_0" % r.i) in q.opened:
					g.add_chest(c.x, c.y, 1); g.pickups.back().gchest = "c%d_0" % r.i
			"preboss":
				var l := OmniLight3D.new(); l.light_color = Color("#ffb070"); l.light_energy = 1.4; l.omni_range = 6.0
				l.position = Vector3(r.cx + 0.5, 1.2, r.cz + 0.5); g.dun.add_child(l)
			"boss":
				var blv := clampi(int(q.lv) + int(FO.get("boss_level_bonus", 2)) + floori(int(r.get("depth", 0)) * float(FO.get("level_per_depth", 0.6))), int(el[0]), int(el[1]))
				var e = _mon(q, "boss", boss_def(q.theme), Vector2(r.cx + 0.5, r.cz + 0.5), blv)
				if e != null:
					var k := float(FR.get("boss_hp", 1.0))
					e.hp *= k; e.max_hp *= k
					e.dormant = true; e.set_meta("gboss", true); e.set_meta("gph", 0); e.set_meta("gmin_t", 3.0); g.guard = e
	g.floor_n = int(q.lv)
	# the secret room's cracked wall (no loot of its own: the room's chest is above)
	var SC: Dictionary = L.get("secret", {})
	if not SC.is_empty():
		if q.get("secret_open", false):
			g.dun.break_wall(int(SC.x), int(SC.z))
		else:
			g.extras.secret = {"cx": int(SC.x), "cz": int(SC.z), "nx": int(SC.nx), "nz": int(SC.nz), "sx": 0, "sz": 0, "open": false}
			g.extras.secret_stuff(false)


## one of the theme's kinds of monster for a room of this level (an elder now and then from rank A up)
func _pick_mon(T: Dictionary, lv: int, dice: RandomNumberGenerator, elder: bool) -> Dictionary:
	var bodies: Array = T.get("enemies", [])
	var body: String = bodies[dice.randi() % bodies.size()] if not bodies.is_empty() else ""
	var pool: Array = DB.MONS.filter(func(m): return not m.boss and m.body == body and m.get("elder", false) == elder and m.minF <= maxi(lv, 1))
	if pool.is_empty(): pool = DB.MONS.filter(func(m): return not m.boss and m.body == body and not m.get("elder", false))
	if pool.is_empty(): pool = DB.MONS.filter(func(m): return not m.boss and not m.get("elder", false) and m.minF <= maxi(lv, 1))
	# the strongest few that fit the level, so a level-60 room isn't full of plain rats
	pool.sort_custom(func(a, b): return int(a.minF) > int(b.minF))
	var top: Array = pool.slice(0, mini(3, pool.size()))
	return top[dice.randi() % top.size()]


## the elite's modifiers: 1..3 different ones (count by rank)
func _roll_mods(FR: Dictionary, dice: RandomNumberGenerator) -> Array:
	var all: Array = foes().get("modifiers", {}).keys().filter(func(k): return not str(k).begins_with("_"))
	all.sort()
	var n := clampi(dice.randi_range(int(FR.get("mods", [1, 1])[0]), int(FR.get("mods", [1, 1])[1])), 1, all.size())
	var out: Array = []
	for i in n:
		out.append(all.pop_at(dice.randi() % all.size()))
	return out


## a normal monster made elite: bigger, tougher, golden-eyed, with its modifiers (game.hit reads "taken")
func make_elite(e, mods: Array) -> void:
	var FO := foes(); var EL: Dictionary = FO.get("elite", {}); var MD: Dictionary = FO.get("modifiers", {})
	e.set_meta("elite", true); e.set_meta("mods", mods)
	e.m = e.m.duplicate()
	var names: Array = []
	var k := float(EL.get("hp", 1.5))
	e.hp *= k; e.max_hp *= k
	for id in mods:
		var M: Dictionary = MD.get(id, {})
		names.append(M.get("name", id))
		if M.has("hp"): e.hp *= float(M.hp); e.max_hp *= float(M.hp)
		if M.has("spd"): e.spd *= float(M.spd)
		if M.has("dmg"): e.dmg *= float(M.dmg)
		if M.has("taken"): e.set_meta("taken", float(e.get_meta("taken", 1.0)) * float(M.taken))
		if M.has("regen"): e.set_meta("regen", float(M.regen))
		if M.has("explode"): e.set_meta("explode", M.explode)
	e.m.name = "%s %s" % [" ".join(names), e.m.name]
	var sz := float(EL.get("size", 1.2))
	e.cr *= sz
	if e.body_mesh: e.body_mesh.scale *= sz
	if e.look: e.look.alpha_eyes()


## a theme's master: its own name (which picks its model in data/enemy_models.json) on the fighting style of an
## existing boss (themes.json boss_base), in the theme's element
func boss_def(theme: String) -> Dictionary:
	var T := theme_info(theme)
	var base: Dictionary = {}
	for m in DB.MONS:
		if m.boss and m.name == T.get("boss_base", ""): base = m; break
	if base.is_empty():
		for m in DB.MONS:
			if m.boss: base = m; break
	var m := base.duplicate()
	m.name = T.get("boss", m.name)
	var elt: String = T.get("element", "")
	if DB.EL.has(elt): m.el = elt; m.c = DB.EL[elt].c
	m.gate = theme
	return m


func _cell_in(r: Dictionary, dice: RandomNumberGenerator) -> Vector2:
	return Vector2(r.x + 0.8 + dice.randf() * (r.w - 1.6), r.z + 0.8 + dice.randf() * (r.h - 1.6))


func _mon(q: Dictionary, key: String, m: Dictionary, c: Vector2, lv: int):
	if key in q.dead: return null
	g.floor_n = lv   # Enemy.setup scales by the floor level
	var e = g.spawn(m, c.x, c.y)
	e.set_meta("lv", lv); e.set_meta("gkey", key)
	return e


## a gate portal standing in the dungeon (the way out); seen from both sides
func _portal_at(c: Vector2i, q: Dictionary, wait: float) -> void:
	var m: ShaderMaterial = GatePortal.material("red" if q.red else q.shown)
	var PO: Dictionary = R.get("portal", {})
	if Quality.p("texture_tier") != "potato": m.set_shader_parameter("intensity", float(PO.get("intensity_by", {}).get("red" if q.red else q.shown, PO.get("intensity", 3.0))))
	var n := Node3D.new(); n.position = Vector3(c.x + 0.5, 0.0, c.y + 0.5)
	for k in 2:
		var mi := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(1.6, 2.3); mi.mesh = qm
		mi.material_override = m; mi.position.y = 1.2; mi.rotation.y = PI * k
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(mi)
	var l := OmniLight3D.new(); l.light_color = Color(rank_info(q.shown).get("colour", "#ffffff")); l.light_energy = 1.2; l.omni_range = 5.0
	l.position.y = 1.2; n.add_child(l)
	g.dun.add_child(n)
	GatePortal.open(m, n, 1.2 if wait <= 0.0 else wait)


## inside, every frame: the rest by the pre-boss fire, and the way out that opens where the master fell
func inside_tick(dt: float) -> void:
	if inside.is_empty(): return
	_exit_cd -= dt
	var p = g.player
	var r = g.dun.room_at(p.x, p.z)
	if r != null and r.get("kind", "") == "preboss" and p.hp > 0.0:
		p.hp = minf(p.max_hp, p.hp + p.max_hp * float(layout_data().get("rest_heal_per_s", 0.08)) * dt)
	banner_t -= dt
	# elites that heal, and the master's phases and minions
	for e in g.enemies:
		if e.has_meta("regen") and e.hp > 0.0 and e.aggro:
			e.hp = minf(e.max_hp, e.hp + e.max_hp * float(e.get_meta("regen")) * dt)
		if e.has_meta("gboss") and e.hp > 0.0 and not e.dormant: _boss_tick(e, dt)
	var at := Vector2i(int(p.x), int(p.z))
	if exits.size() > 1 and at == exits[1]: leave()


## the master's fight by rank: minions now and then (B up), new phases at health marks (A: one, S: two), each with
## a roar, more anger and a wave of adds
func _boss_tick(e, dt: float) -> void:
	var FO := foes(); var FR: Dictionary = FO.get("by_rank", {}).get(inside.rank, {})
	var MN = FR.get("minions")
	var bodies: Array = theme_info(inside.theme).get("enemies", ["rat"])
	if MN is Dictionary:
		e.set_meta("gmin_t", float(e.get_meta("gmin_t", 0.0)) - dt)
		if float(e.get_meta("gmin_t")) <= 0.0:
			e.set_meta("gmin_t", float(MN.get("every_s", 12)))
			var have: int = g.enemies.filter(func(x): return x.minion and x.has_meta("gadd")).size()
			if have < int(MN.get("max", 6)): _adds(e, bodies, int(MN.get("n", 2)))
	var PH: Array = FR.get("phases", [])
	var ph := int(e.get_meta("gph", 0))
	if ph < PH.size() and e.hp <= e.max_hp * float(PH[ph]):
		e.set_meta("gph", ph + 1)
		var EN: Dictionary = FO.get("enrage", {})
		e.dmg *= float(EN.get("dmg", 1.25)); e.spd *= float(EN.get("spd", 1.15))
		if e.look:
			e.look.play_once("roar")
		g.shake(0.5); Sfx.play("kill", -2.0, 0.5)
		g.fx_ring(Vector3(e.x, 0.05, e.z), 3.0, Color(e.m.c))
		show_banner("%s rises again! (phase %d)" % [e.m.name, ph + 2], Color("#ff6a5a"))
		_adds(e, bodies, int(FR.get("adds", 0)))


## the master's minions: the theme's kinds, in a ring around it. Its own spawn, not Game.summon, which stops at 60
## monsters alive: a big gate holds more than that before the fight starts (the cap here is foes.json minions.max)
func _adds(e, bodies: Array, n: int) -> void:
	var lv := int(e.get_meta("lv", inside.lv))
	var made := 0; var tries := 0
	while made < n and tries < n * 6:
		tries += 1
		var a := randf() * TAU
		var x: float = e.x + cos(a) * (e.cr + 1.0); var z: float = e.z + sin(a) * (e.cr + 1.0)
		if g.dun.is_wall(x, z): continue
		var body: String = bodies[randi() % bodies.size()]
		var pool: Array = DB.MONS.filter(func(m): return m.body == body and not m.boss and not m.get("elder", false) and m.minF <= maxi(lv, 1))
		if pool.is_empty(): pool = DB.MONS.filter(func(m): return m.body == body and not m.boss and not m.get("elder", false))
		if pool.is_empty(): continue
		g.floor_n = lv
		var s = g.spawn(pool[randi() % pool.size()], x, z)
		s.aggro = true; s.minion = true; s.set_meta("gadd", true); s.set_meta("lv", lv)
		made += 1
	g.floor_n = int(inside.lv)


var banner := ""
var banner_c := Color.WHITE
var banner_t := 0.0
func show_banner(t: String, c: Color) -> void:
	banner = t; banner_c = c; banner_t = float(foes().get("banner_s", 4.0))


## standing on the way out by the start
func at_exit() -> void:
	if inside.is_empty(): return
	if inside.red and inside.state != "cleared":
		if _exit_cd <= 0.0:
			_exit_cd = 3.0
			g.say("The red gate won't let you through. Its master must fall first.", Color("#ff6a5a"))
		return
	leave()


## back out into the wild, where you stood; a cleared gate closes behind you
func leave() -> void:
	var q := inside
	var c: Dictionary = g.cave
	g.in_cave = false; g.cave = {}
	inside = {}; D = {}; exits = []
	Sfx.play("stairs")
	if q.get("state", "") == "cleared": close_gate(q, "cleared")
	elif q.get("state", "") == "inside": q.state = "open"
	g.enter_wild(Vector2(float(c.get("x", 0.0)) + 0.5, float(c.get("z", 0.0)) + 7.5))
	if q.get("state", "") == "cleared": g.say("The gate folds shut behind you.", Color("#e8d8b0"))


## you died in there, or a save from inside was loaded: the gate keeps what you did and stays open
func _left_behind() -> void:
	if inside.get("state", "") == "inside": inside.state = "open"
	inside = {}; D = {}; exits = []


## a monster inside died: remember it, and the master's death clears the gate
func on_kill(e) -> void:
	if inside.is_empty(): return
	if e.has_meta("explode"):   # an Explosive elite goes off as it dies
		var X: Array = e.get_meta("explode")
		g.fx_ring(Vector3(e.x, 0.05, e.z), float(X[0]), Color("#ff8a3a")); g.shake(0.35); Sfx.play("kill", -2.0, 0.7)
		if Vector2(g.player.x - e.x, g.player.z - e.z).length() < float(X[0]):
			g.player.hurt_by(e.dmg * float(X[1]), "fire", null)
	if not e.has_meta("gkey"): return
	var k: String = e.get_meta("gkey")
	if not k in inside.dead: inside.dead.append(k)
	if e.has_meta("gboss"):
		inside.state = "cleared"
		if not inside.has("first_clear"): inside.first_clear = str(Chars.me().get("name", "you"))   # first_clear_by in the plan
		S().cleared = int(S().get("cleared", 0)) + 1
		g.say("A way out opens where its master fell.", Color(rank_info(inside.shown).get("colour", "#f6cf4e")))
		show_banner("GATE CLEARED", Color(rank_info(inside.rank).get("colour", "#f6cf4e")))
		for x in g.enemies.filter(func(x): return x.has_meta("gadd")): x.hp = 0.0   # its minions fall with it
		_boss_exit()


func _boss_exit() -> void:
	var BR: Dictionary = D.rooms[D.boss]
	var c := Vector2i(BR.cx, BR.z + 1)
	if exits.size() < 2: exits.append(c)
	_portal_at(c, inside, 1.6)
	# the master's hoard: chests by rank, in a row across the hall (each remembered once opened)
	var n := int(foes().get("by_rank", {}).get(inside.rank, {}).get("reward_chests", 1))
	for k in n:
		var key := "rw_%d" % k
		if key in inside.opened: continue
		g.add_chest(BR.cx + 0.5 + (k - (n - 1) / 2.0) * 1.4, BR.cz + 1.5, 1); g.pickups.back().gchest = key


func chest_opened(key: String) -> void:
	if not inside.is_empty() and not key in inside.opened: inside.opened.append(key)


func secret_opened() -> void:
	if not inside.is_empty(): inside.secret_open = true


## the HUD's top line inside a gate
func title() -> String:
	if inside.is_empty(): return ""
	var r = g.dun.room_at(g.player.x, g.player.z)
	var K := {"start": "the threshold", "combat": "", "elite": "an elite's lair", "treasure": "a treasure room", "mining": "a seam of ore",
		"secret": "a secret room", "preboss": "a quiet fire: rest here", "boss": "the master's hall"}
	var where: String = K.get(r.get("kind", ""), "") if r != null else ""
	return "Rank %s Gate · %s · level %d%s%s" % [inside.shown, theme_info(inside.theme).get("name", "?"), int(inside.lv),
		("  ·  " + where) if where != "" else "", "  ·  CLEARED" if inside.state == "cleared" else ""]


## tests only: go straight to the master's hall
func debug_to_boss() -> void:
	if inside.is_empty(): return
	var BR: Dictionary = D.rooms[D.boss]
	g.player.x = BR.cx + 0.5; g.player.z = BR.z + 2.5
