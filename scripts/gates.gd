class_name Gates
extends Node3D
## Ranked gates (Dungeon Rework, Phase 2: docs/Dungeon_Rework_Plan.md section 5). Portals open in the wild over time,
## each with a rank (E..S), a theme and a seed that will rebuild the same dungeon every time (Phase 3). This owns
## every open gate: spawning, the portal you see, map markers, the prompt when you walk up, expiry and saving.
## All numbers come from data/gates/ranks.json and data/gates/themes.json (TUNE).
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


func open_gates() -> Array:
	return S().list.filter(func(q): return q.state == "open")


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
	var G := S()
	G.t = float(G.t) + dt
	var SP: Dictionary = R.get("spawn", {})
	# gates whose time is up close (they break instead once Phase 6 exists)
	for q in G.list:
		if q.state == "open" and float(G.t) >= float(q.t1): close_gate(q, "gone")
	var keep := float(R.get("closed_keep_s", 600.0))
	G.list = G.list.filter(func(q): return q.state == "open" or float(G.t) < float(q.get("t_end", q.t1)) + keep)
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
		if q.state == "open" and not built.has(q.id) and d < float(SP.get("build_within", 200.0)): build(q)
		elif built.has(q.id) and (q.state != "open" or d > float(SP.get("unbuild_past", 300.0))): unbuild(q.id)
		if q.state == "open" and d < float(SP.get("use_range", 3.2)): near_gate = q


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
			# Phase 3 builds the dungeon behind the gate from its seed; until then the way in isn't open
			g.stations.say("The gate's far side won't hold yet. (Gate dungeons come in the next update.)", Color("#c9c4d4"))
		"gateleave":
			g.stations.close()


## a gate of any rank, theme and variant right beside you (for tests; not reachable from the game's menus)
func debug_spawn(rank: String, theme := "", flags := {}) -> Dictionary:
	var p = g.player
	var Q := make_gate(p.x + 4.0, p.z, rank, theme, flags)
	return Q
