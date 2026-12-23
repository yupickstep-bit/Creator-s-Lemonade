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
var _hold := 0.0               # how long you've stood in a way out (layout.json exit_hold: a step or a roll through doesn't take you out)
var _hold_said := false

const DATA_R := "res://data/gates/ranks.json"
const DATA_T := "res://data/gates/themes.json"
const GEN := 4   # stamped on new gates: how their dungeon is built. Gates from before a change keep their old build.
# 4: the way out stands against the start room's back wall, off every corridor (GateGen.way_out)


func _ready() -> void:
	R = load_json(DATA_R); TH = load_json(DATA_T)
	RANKS = R.get("ranks", []).map(func(r): return r.id)
	rng.randomize()
	_ach.call_deferred()


## the gates' achievements join the list once the Guild exists (data: ranks.json "achievements")
func _ach() -> void:
	if g == null or g.get("quests") == null: return
	for a in R.get("achievements", []):
		if not g.quests.ACH.any(func(x): return x[0] == a[0]): g.quests.ACH.append([str(a[0]), str(a[1]), str(a[2]), str(a[3]), int(a[4])])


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


# --- combined gates (owner, 21 Dec 2026) --------------------------------------------------------------------------
# Two gates that tear open side by side run together into one mixed gate: `theme` (the older gate's) and `theme2`,
# `mix` (the version of this code that made it), `scape2` (the second theme's scene, blended in by GateScape.scene).
# Only gates made by `merge` carry these keys, so every other gate builds exactly as before. Numbers: ranks.json "mix".

func is_mix(q: Dictionary) -> bool:
	return int(q.get("mix", 0)) > 0 and str(q.get("theme2", "")) != ""


## the gate's name: its theme's, or both themes' for a mixed gate
func theme_name(q: Dictionary) -> String:
	var a: String = theme_info(str(q.get("theme", ""))).get("name", "?")
	if not is_mix(q): return a
	return str(R.get("mix", {}).get("name_fmt", "%s × %s")) % [a, theme_info(str(q.theme2)).get("name", "?")]


## the theme a monster in this gate comes from: the gate's own, or (mixed gate) either of its two by `second_share`.
## Plain gates throw no dice here, so their rooms fill exactly as before. `dice` null: the global dice (minions).
func mon_theme(q: Dictionary, dice: RandomNumberGenerator) -> Dictionary:
	if not is_mix(q): return theme_info(str(q.theme))
	var r := dice.randf() if dice != null else randf()
	return theme_info(str(q.theme2) if r < float(R.get("mix", {}).get("second_share", 0.5)) else str(q.theme))


## which theme's material a loot roll's "theme" entry gives: a mixed gate splits its sources between both themes
## (its own dice from the source, so the table's rolls stay in step); "first2" is the second theme's first clear
func mat_theme(q: Dictionary, table: String, src: String) -> String:
	if not is_mix(q): return str(q.theme)
	if src == "first2": return str(q.theme2)
	if src == "first": return str(q.theme)
	return str(q.theme2) if (hash([int(q.seed), table, src, "mix"]) & 1) == 1 else str(q.theme)


## an open gate a new gate could tear open beside and run into: nobody has been inside it yet, it isn't mixed already,
## and it stands within reach of you (so you see it happen). null when there is none.
func mix_partner(px: float, pz: float):
	var MX: Dictionary = R.get("mix", {})
	var best = null; var bd := INF
	for q in S().list:
		if q.state != "open" or is_mix(q) or int(q.get("runs", 0)) > 0 or not (q.get("dead", []) as Array).is_empty(): continue
		var d := Vector2(q.x - px, q.z - pz).length()
		if d < float(MX.get("within", 260.0)) and d < bd: best = q; bd = d
	return best


## two gates side by side run together: both close ("merged") and one mixed gate opens where the first stood. The
## higher rank and the stronger monsters win; red or double if either was; a fresh clock; a few more rooms. The first
## gate's theme leads (its landscape's style), the second's is blended in. {} if they can't mix (one theme only).
func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var MX: Dictionary = R.get("mix", {})
	var rank: String = a.rank if rank_index(a.rank) >= rank_index(b.rank) else b.rank
	var t1 := str(a.theme); var t2 := str(b.theme)
	var ok: Array = TH.get("themes", []).filter(func(t): return rank in t.ranks).map(func(t): return str(t.id))
	if not t1 in ok: t1 = t2; t2 = str(a.theme)
	if t2 == t1 or not t2 in ok:   # the same theme twice: the second takes another this rank allows
		var other: Array = ok.filter(func(id): return id != t1)
		if other.is_empty() or not t1 in ok: return {}
		t2 = other[rng.randi() % other.size()]
	var Q := make_gate(float(a.x), float(a.z), rank, t1, {"red": bool(a.get("red", false)) or bool(b.get("red", false)),
		"double": bool(a.get("double", false)) or bool(b.get("double", false)), "mismatch": false, "scape": ""})
	Q.theme2 = t2; Q.mix = 1; Q.from = [str(a.id), str(b.id)]
	var el: Array = rank_info(rank).get("enemy_level", [1, 10])
	Q.lv = clampi(maxi(int(a.get("lv", 1)), int(b.get("lv", 1))), int(el[0]), int(el[1]))
	var ri := rank_info(rank)
	Q.rooms = mini(int(Q.rooms) + int(MX.get("rooms_bonus", 2)), int(ri.rooms[1]) + int(MX.get("rooms_bonus", 2)))
	Q.scape = GateScape.pick(int(Q.seed), rank, t1)
	Q.scape2 = GateScape.pick_mix(int(Q.seed), str(Q.scape), t2)
	for q in [a, b]:
		if q.state == "open": close_gate(q, "merged")
	return Q


## a new gate tears open beside an old one and the two run together (the spawn's own chance; ranks.json mix.chance)
func _mix_spawn(p) -> Dictionary:
	var a = mix_partner(p.x, p.z)
	if a == null: return {}
	var ang := rng.randf() * TAU; var nd := float(R.get("mix", {}).get("near", 6.0))
	var b := make_gate(float(a.x) + cos(ang) * nd, float(a.z) + sin(ang) * nd)
	var Q := merge(a, b)
	if Q.is_empty():
		S().list.erase(b); return {}
	g.say("A second gate tears open beside a Rank %s gate, and the two run together: %s." % [a.shown, theme_name(Q)], Color(rank_info(Q.shown).get("colour", "#ffffff")), true)
	return Q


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
		"state": "open", "red": red, "double": dbl, "mismatch": mis, "gen": GEN,
		"scape": str(flags.scape) if flags.has("scape") else GateScape.pick(seed, rank, theme)}   # its landscape ("" = the built dungeon)
	G.list.append(Q)
	return Q


## gates still standing: open, or with a run going on inside ("inside")
func open_gates() -> Array:
	return S().list.filter(func(q): return q.state == "open" or q.state == "inside")


## a place for a new gate near (px, pz), or Vector2.INF: open ground, away from towns, kingdoms, other gates
func find_spot(px: float, pz: float) -> Vector2:
	var SP: Dictionary = R.get("spawn", {})
	for i in int(SP.get("tries", 40)):
		var s := _cast(px, pz, SP)
		if land_ok(s.x, s.y, SP): s = _settle(s, SP)
		else: continue
		if s != Vector2.INF: return s
	return Vector2.INF


## a throw of the dice: somewhere around you
func _cast(px: float, pz: float, SP: Dictionary) -> Vector2:
	var a := rng.randf() * TAU
	var d := rng.randf_range(float(SP.get("min_dist_player", 60.0)), float(SP.get("max_dist_player", 240.0)))
	return Vector2(floorf(px + cos(a) * d) + 0.5, floorf(pz + sin(a) * d) + 0.5)


## there, or a step or a few aside where nothing grows through its stone base and it is near level (close by, for the land there is laid out
## already); INF when a gate can't stand there
func _settle(s: Vector2, SP: Dictionary) -> Vector2:
	var ground: Array = SP.get("ground", [0, 4, 5]).map(func(v): return int(v))   # JSON numbers are floats; tiles are ints
	if not spot_ok(s.x, s.y, ground, SP): return Vector2.INF
	var best := s; var least := 1000; var seen := {}; var high := {}   # (each plant and height looked up once: 110 places share them)
	for k in 110:
		var q := s + (Vector2.from_angle(k * 2.4) * sqrt(k)).round()
		var hs := [[0, 0], [1, 0], [0, 1], [1, 1]].map(func(o):
			var at := Vector2i(int(q.x) / Wild.LAT + o[0], int(q.y) / Wild.LAT + o[1])
			if not high.has(at): var v := Wild.lat_raw(at.x, at.y); high[at] = v.x + v.y
			return high[at])
		var n := int((hs.max() - hs.min()) * 5.0)   # and where the ground is near level
		if n < least: n += plants_near(q.x, q.y, 3.3, 2.4, least - n, seen)
		if n < least and spot_ok(q.x, q.y, ground, SP): least = n; best = q
		if least == 0: break
	return best


var _more := 0              # gates still to open (tick)
var _looks := 0             # places tried for the next one
var _seek := Vector2.INF    # the place being tried, while the workers make its ground
## one look a frame at a place for the next gate: finding it all at once stopped the game for up to 0.4 s, most of it making
## ground nobody had walked on yet
func _open_next(SP: Dictionary) -> void:
	var G := S(); var p = g.player
	if open_gates().size() >= int(SP.get("max_active", 8)): _more = 0; return
	if _seek == Vector2.INF:
		if _looks == 0 and G.get("first_done", false) and rng.randf() < float(R.get("mix", {}).get("chance", 0.0)) and not _mix_spawn(p).is_empty(): _more -= 1; return
		_looks += 1
		if _looks > int(SP.get("tries", 40)): _more -= 1; _looks = 0; return
		var c := _cast(p.x, p.z, SP)
		if land_ok(c.x, c.y, SP): _seek = c
		else: return
	if not g.wild.has_ground(_seek.x - 17.0, _seek.y - 17.0, _seek.x + 17.0, _seek.y + 17.0): return
	var s := _settle(_seek, SP); _seek = Vector2.INF
	if s == Vector2.INF: return
	_more -= 1; _looks = 0
	var Q := make_gate(s.x, s.y)
	G.first_done = true
	if Vector2(s.x - p.x, s.y - p.z).length() < 200.0:
		g.say("A Rank %s gate tears open nearby." % Q.shown, Color(rank_info(Q.shown).get("colour", "#ffffff")), true)   # at the side: walking out of town put five lines on the screen at once


## how many bushes, logs, pebbles and trees stand within r of a point (a tree's crown reaches further), and tufts of grass within rt.
## seen: what grows on each tile, kept between calls round one place
func plants_near(x: float, z: float, r: float, rt := 0.0, enough := 1000, seen := {}) -> int:
	var n := 0; var R0 := ceili(r + 1.7)
	var tufts: bool = Wild.WBIO.get(Wild.land_at(x, z), {}).has("tuft")
	for j in range(floori(z) - R0, floori(z) + R0 + 1):
		for i in range(floori(x) - R0, floori(x) + R0 + 1):
			var d := Vector2(i + 0.5 - x, j + 0.5 - z).length()
			if d > r + 1.7: continue
			var c := Vector2i(i, j)
			if not seen.has(c):
				seen[c] = g.base.kind_at(i, j)
				if seen[c] == "" and tufts and Wild.wh2(i, j, 77) < 0.1 and g.wild.tile(i, j) == Wild.T_GRASS: seen[c] = "tuft"
			var k: String = seen[c]
			if k == "tuft": n += int(d < rt)
			elif k != "" and (d < r or k == "tree"): n += 1
			if n >= enough: return n
	return n


func spot_ok(x: float, z: float, ground: Array, SP: Dictionary) -> bool:
	if Wild.land_at(x, z) == "sea": return false
	var W = g.wild
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:   # the ring needs a little room
			if not (W.tile(floori(x) + dx, floori(z) + dz) in ground): return false
	return not W.is_wall(x, z) and land_ok(x, z, SP)


## as far as can be told without its ground
func land_ok(x: float, z: float, SP: Dictionary) -> bool:
	var W = g.wild
	if Wild.land_at(x, z) == "sea": return false
	if Vector2(x - W.gate.x, z - W.gate.y).length() < float(SP.get("town_gate_clear", 90.0)): return false
	if g.realm_world.safe(x, z): return false   # kingdoms, Titans' arenas, the great lairs
	if SafeZone.near(g, x, z): return false     # nor by any settlement: towns, villages, coach posts (scripts/safe_zone.gd)
	for q in S().list:   # not on top of another gate, or of a break
		if q.state in ["open", "inside", "broken"] and Vector2(x - q.x, z - q.z).length() < float(SP.get("min_gap", 120.0)): return false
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
	# gates whose time is up: one nobody beat breaks and spills its monsters (Phase 6; a setting turns that off)
	var breaks := bool(Settings.val("gateBreaks"))
	for q in G.list:
		if (q.state == "open" or q.state == "inside") and float(G.t) >= float(q.t1):
			if breaks: break_gate(q)
			else: close_gate(q, "gone")
		elif q.state == "broken" and (not breaks or (brk_near.get("id", "") != q.id and float(G.t) >= float(q.get("brk_t0", 0.0)) + float(R.get("break", {}).get("fade_s", 3600.0)))):
			q.state = "gone"; q.t_end = float(G.t)   # breaks switched off, or nobody answered it: its monsters scatter
			_break_clear(str(q.id))
	var keep := float(R.get("closed_keep_s", 600.0))
	G.list = G.list.filter(func(q): return q.state == "open" or q.state == "inside" or q.state == "broken" or float(G.t) < float(q.get("t_end", q.t1)) + keep)
	# underground (caves, the chasms) no gate opens and none is drawn; the clock still runs
	if g.in_cave or Wild.deep:
		near_gate = null
		for id in built.keys(): unbuild(id)
		brk_near = {}
		_break_clear("")   # a break's monsters don't follow you under ground; the count left is kept
		return
	_break_tick(dt)
	# a new gate now and then (a few at once in a world that has none yet)
	_spawn_t -= dt
	var n := open_gates().size()
	if _spawn_t <= 0.0 or (n == 0 and _more == 0 and not G.get("first_done", false)):
		_more = 1 if G.get("first_done", false) else int(SP.get("first", 3)); _looks = 0; _seek = Vector2.INF
		_spawn_t = float(SP.get("interval_s", 300.0))
	if _more > 0: _open_next(SP)
	# build or put away portals by distance, and find the one you stand at
	near_gate = null
	var p = g.player; var next = null; var nd := float(SP.get("ready_within", 14.0))   # the nearest gate, to have it ready
	for q in G.list:
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		var up: bool = q.state == "open" or q.state == "inside"
		if up and not built.has(q.id) and d < float(SP.get("build_within", 200.0)):
			if g.wild.has_ground(q.x - 12.0, q.z - 12.0, q.x + 12.0, q.z + 12.0) and g.turn(): build(q)
		elif built.has(q.id) and (not up or d > float(SP.get("unbuild_past", 300.0))): unbuild(q.id)
		if up and d < float(SP.get("use_range", 3.2)): near_gate = q
		if up and d < nd: nd = d; next = q
	if next != null and (ahead.is_empty() or (ahead.sig != _ready_sig(next) and WorkerThreadPool.is_task_completed(ahead.task))): get_ready(next)


func close_gate(q: Dictionary, why: String) -> void:
	q.state = why; q.t_end = float(S().t)
	if mats.has(q.id) and built.has(q.id):
		GatePortal.shatter(mats[q.id], self)
		var n: Node3D = built[q.id]; built.erase(q.id); mats.erase(q.id)
		get_tree().create_timer(1.3).timeout.connect(func(): if is_instance_valid(n): n.queue_free())


## the portal: an upright swirling ring coloured by its shown rank, a light, a stone threshold and a signpost
func build(q: Dictionary) -> void:
	var ri := rank_info(q.shown)
	var sz: float = float(ri.get("size", 1.0))
	var col := Color(ri.get("colour", "#ffffff"))
	var n := Node3D.new(); n.name = "gate_" + q.id
	n.position = Vector3(q.x, Wild.gy(q.x, q.z), q.z); var lo := n.position.y
	for i in 96:   # its stone base is level: the top as high as the highest ground under it, the foot below the lowest its second step reaches
		var r: float = [0.8, 1.6, 2.1][i % 3] * sz; var w := Vector2.from_angle(i / 3 * TAU / 32.0) * r; var y := Wild.gy(q.x + w.x, q.z + w.y)
		lo = minf(lo, y); if r < 2.0 * sz: n.position.y = maxf(n.position.y, y)
	g.wild.keep_bare(q.x, q.z, 2.2 * sz)
	var face := atan2(g.player.x - q.x, g.player.z - q.z)   # it opens facing the one who sees it first
	var side := 1.0; var least := 1000; var seen := {}   # the Guild's signpost beside it, on the side and at the turn with the fewest plants about
	for o: Array in [[0.0, 1.0], [0.0, -1.0], [0.35, 1.0], [-0.35, -1.0], [-0.35, 1.0], [0.35, -1.0], [0.7, 1.0], [-0.7, -1.0]]:
		var a := Vector2(o[1] * (1.9 * sz + 0.9), 0.7).rotated(-face - o[0]); var f := Vector2(0, 1.5).rotated(-face - o[0])
		var k := plants_near(q.x + a.x, q.z + a.y, 2.4, 0.0, 1000, seen) + plants_near(q.x + a.x + f.x, q.z + a.y + f.y, 2.0, 0.0, 1000, seen)
		if k < least: least = k; side = o[1]; n.rotation.y = face + o[0]
		if k == 0: break
	face = n.rotation.y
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
	for st: Array in ([[1.5, 0.07], [2.0, 0.07 - (n.position.y - lo) * 0.55]] if n.position.y - lo > 0.3 else [[1.5, 0.07]]):   # [radius, where its top is]: a second step below on a slope
		var stone := MeshInstance3D.new(); var cm := CylinderMesh.new()
		cm.top_radius = st[0] * sz; cm.bottom_radius = (st[0] + 0.12) * sz; cm.height = n.position.y - lo + st[1] + 0.3; stone.mesh = cm
		stone.material_override = Art.surface("rock", Color("#8a8478")); stone.position.y = st[1] - cm.height / 2.0
		n.add_child(stone)
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = float(PO.get("light", 1.0)) * (1.0 + sz); l.omni_range = 7.0 * sz; l.position.y = 1.9 * sz
	l.shadow_enabled = false; n.add_child(l)
	var at := Vector2(side * (1.9 * sz + 0.9), 0.7).rotated(-face)
	Signs.post(n, "Rank %s  ·  %s" % [q.shown, theme_name(q)], Vector3(side * (1.9 * sz + 0.9), Wild.gy(q.x + at.x, q.z + at.y) - n.position.y, 0.7), -0.25 * side, col.lightened(0.25), 2.0)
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


## the master stands above the gate's monsters, more so the deeper its hall lies
func master_lv(q: Dictionary, depth: int) -> int:
	var FO := foes(); var el: Array = rank_info(q.rank).get("enemy_level", [1, 10])
	return clampi(int(q.lv) + int(FO.get("boss_level_bonus", 2)) + floori(depth * float(FO.get("level_per_depth", 0.6))), int(el[0]), int(el[1]))


func draw(st, Rc: Rect2, x: float, y: float) -> void:
	var q: Dictionary = ui
	if q.is_empty(): return
	var W: float = Rc.size.x - 48
	var ri := rank_info(q.shown); var T := theme_info(q.theme)
	var col := Color(ri.get("colour", "#ffffff"))
	st._txt(Vector2(x, y), "Rank %s Gate: %s" % [q.shown, theme_name(q)], 26 if not is_mix(q) else 22, col)
	y += 34
	var rl: Array = ri.get("rec_level", [1, 10])
	var lvtxt := ("%d+" % rl[0]) if int(rl[1]) >= 999 else ("%d to %d" % [rl[0], rl[1]])
	var lines := [
		"Recommended level: %s  (you are level %d)" % [lvtxt, int(Skills.sk(g).L)],
		"Monster level: about %d, its master%s about %d  ·  Rooms: %d" % [q.lv, "s'" if is_mix(q) else "'s", master_lv(q, int(q.rooms) / 2), q.rooms],
		("Its masters: %s and %s" % [T.get("boss", "?"), theme_info(str(q.theme2)).get("boss", "?")]) if is_mix(q) else "Its master: %s" % T.get("boss", "?"),
		"Your Hunter rank (Guild rank): %s  ·  clearing it pays %d Guild points" % [Quests.GR[g.quests.rank()], int(rank_info(q.shown).get("guild_pts", 0))],
		"It closes in %d minute%s." % [minutes_left(q), "" if minutes_left(q) == 1 else "s"],
	]
	for t in lines:
		st._txt(Vector2(x, y), t, 15, Color("#e8dcc0")); y += 24
	var SC := GateScape.scene(q)
	if not SC.is_empty(): st._txt(Vector2(x, y), str(SC.get("blurb", "")), 15, Color("#b8d0e0")); y += 24
	if is_mix(q):
		y = st._wrap(Vector2(x, y + 6), str(R.get("mix", {}).get("blurb", "Two gates ran together here. Both sides' monsters and both masters wait beyond it.")), 15, Color("#d8b0ff"), W)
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
	if not flags.has("scape"): flags = flags.duplicate(); flags.scape = ""   # the built dungeon unless a landscape is asked for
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


## does this gate's layout get a forced secret room? (double dungeons made since the hidden master exists)
func _hidden_room(q: Dictionary) -> bool:
	return bool(q.get("double", false)) and int(q.get("gen", 0)) >= 2


var ahead := {}   # the gate you're coming up to, what lies behind it being worked out on a worker thread (get_ready)
## work out what stands behind a gate, up to half a second of arithmetic, while you walk up to it: stepping through (enter)
## then only puts it up. {sig, SC, B, dun, out (the worker's: L and what it adds to B), task}
func get_ready(q: Dictionary) -> void:
	drop_ready()
	var SC := GateScape.scene(q)   # {} for the built dungeon (and for every gate from before landscapes)
	var LK: Dictionary = layout_data().get("looks", {}).get(q.theme, {})
	var B := {"n": theme_name(q), "wall": "#6a6258", "floor": "#8a8070", "ceil": "#4a4440",
		"fog": LK.get("fog", "#080808"), "hemi": LK.get("hemi", "#706860"), "bodies": theme_info(q.theme).get("enemies", []),
		"wall_mat": GateTex.wall(q.theme, 1 + int(q.seed) % 3), "floor_mat": GateTex.floor(q.theme), "ceil_mat": GateTex.ceil(q.theme), "no_stairs": true}
	if is_mix(q): _mix_built(B, q)
	var dun := {"WH": 2.6}
	if not SC.is_empty(): GateScape.biome(B, SC, q, dun, g.quality)
	elif g.quality != "potato" and layout_data().get("vaults", {}).has(q.theme): B.vault = layout_data().vaults[q.theme]   # what is over your head (GateVault)
	ahead = {"sig": _ready_sig(q), "SC": SC, "B": B, "dun": dun, "out": {}}
	ahead.task = WorkerThreadPool.add_task(_make_ready.bind(q.duplicate(), SC, B.duplicate(), dun.duplicate(), ahead.out))


## (on a worker: only what the gate's own record says, nothing in the scene, and it writes only what it was given)
func _make_ready(q: Dictionary, SC: Dictionary, B: Dictionary, dun: Dictionary, out: Dictionary) -> void:
	var L := _layout(q, SC); var made := {}
	out.L = L; out.add = {"made": made}
	if not L.get("ok", false): return
	if not SC.is_empty() and not L.secret.is_empty(): B.plain_cell = Vector2i(int(L.secret.x), int(L.secret.z)); out.add.plain_cell = B.plain_cell
	dun.merge({"N": int(L.N), "map": L.map, "rooms": L.rooms})
	if B.has("rock_face"): made.rock = RockFace.make(dun, B)
	if B.has("rock_face") and not B.get("no_ceil", false): made.roof = RockFace.make_roof(dun, B)
	if B.has("vault"): made.vault = GateVault.make(dun, B.vault)


## everything that decides what is built behind a gate
func _ready_sig(q: Dictionary) -> int:
	return hash([q.id, q.seed, q.rank, q.theme, q.get("theme2"), q.get("scape"), q.get("scape2"), q.get("mix"), q.get("rooms"), q.get("double"), q.get("gen"), g.quality, Art.tier()])


## (it must be waited for before it can be let go)
func drop_ready() -> void:
	if ahead.has("task"): WorkerThreadPool.wait_for_task_completion(ahead.task)
	ahead = {}


func _exit_tree() -> void: drop_ready()


## step through: build the dungeon from the gate's seed and put you in its start room, by the way out
func enter(q: Dictionary) -> void:
	if ahead.get("sig", 0) != _ready_sig(q): get_ready(q)
	var A := ahead; drop_ready()
	var SC: Dictionary = A.SC; var L: Dictionary = A.out.L; var B: Dictionary = A.B; B.merge(A.out.add)
	if not L.get("ok", false):
		g.stations.say("The gate's far side won't hold together. (It couldn't be built from seed %d.)" % int(q.seed), Color("#ff8a7a")); return
	if g.stations.visible: g.stations.visible = false; g.stations.mouse_filter = Control.MOUSE_FILTER_IGNORE; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var px: float = g.player.x; var pz: float = g.player.z
	g._clear()
	g.veil_on()
	g.leave_wild()
	if str(SC.get("style", "cave")) == "cave": g.sky.roofed()
	g.in_cave = true
	# the cave record: x/z are set so the save and a death sack both use the spot you stood on (cave.x+0.5, cave.z+7.5)
	g.cave = {"gate": q.id, "x": px - 0.5, "z": pz - 7.5, "bk": q.land if Wild.WBIO.has(q.land) else "plains", "lv": int(q.lv)}
	g.floor_n = int(q.lv)
	if not q.has("dead"): q.dead = []
	if not q.has("opened"): q.opened = []
	if not (q.get("mined") is Dictionary): q.mined = {}
	stats(q)
	q.state = "inside"; q.runs = int(q.get("runs", 0)) + 1
	inside = q; D = L
	g.env.background_color = Color(B.fog); g.env.fog_light_color = Color(B.fog)
	g.env.ambient_light_color = Color(B.hemi); g.env.ambient_light_energy = 0.55
	g.env.fog_depth_end = 15.0
	g.player.jy = 0.0; g.player.vy = 0.0; g.stairs_sealed = false
	g.dun.WH = A.dun.WH
	g.dun.load_layout(L)
	if SC.is_empty(): g.dun.compute_doors()   # natural ground has no doorways
	g.dun.build(B)
	g.dun.stairs = {"cx": -1, "cz": -1, "x": -1, "z": -1, "w": 1, "h": 1, "big": false}   # the way out is ours (inside_tick: a short hold), not the game's stairs, which go on the moment you touch them
	# rock drawn fatter than its tiles: monsters keep a little further off it (movement only)
	var WP: Dictionary = GateScape.data().get("wall_pad", {})
	Enemy.set_walls(false, 0.0 if SC.is_empty() else float(WP.get(str(SC.get("style", "")), 0.0)))
	if not SC.is_empty(): GateScape.dress(g, q, L, SC)
	var S0: Dictionary = L.rooms[0]
	var dd := GateGen.door_dir(L)
	g.player.x = S0.cx + 0.5; g.player.z = S0.cz + 0.5; g.player.pitch = 0.0
	g.player.yaw = atan2(-float(dd.x), -float(dd.y))   # facing the start room's door, into the dungeon
	exits = [Vector2i(L.exit.cx, L.exit.cz)]
	_hold = 0.0; _hold_said = false
	_portal_at(exits[0], q, 0.0)
	_fill(q, L)
	g.say("You step through into %s. The way back is the gate behind you%s." % [B.n if SC.is_empty() else "%s, in %s" % [B.n, SC.get("name", "a strange place")], ", but a red gate holds until its master falls" if q.red else ""], Color(rank_info(q.shown).get("colour", "#e8d8b0")))
	g.play_music("scary_2_crypt")
	Sfx.play("stairs")
	g.save_now()


## a mixed gate's built dungeon: the first theme's walls and roof, the second's floor, both themes' monsters, the air between
func _mix_built(B: Dictionary, q: Dictionary) -> void:
	var t2 := str(q.theme2)
	var k := float(R.get("mix", {}).get("blend", 0.5))
	var LK2: Dictionary = layout_data().get("looks", {}).get(t2, {})
	B.floor_mat = GateTex.floor(t2)
	B.fog = Color(B.fog).lerp(Color(LK2.get("fog", B.fog)), k).to_html(false)
	B.hemi = Color(B.hemi).lerp(Color(LK2.get("hemi", B.hemi)), k).to_html(false)
	B.bodies = (B.bodies as Array) + theme_info(t2).get("enemies", [])


static var _FO := {}
static func foes() -> Dictionary:
	if _FO.is_empty(): _FO = load_json("res://data/gates/foes.json")
	return _FO


## how much of your armour a void blow still meets behind a gate (foes.json blows; 0 out in the world: none of it)
func void_def() -> float:
	return 0.0 if inside.is_empty() else float(foes().get("blows", {}).get("void_def", 0.0))


## what each room holds. Its own dice from the gate's seed, so the same gate always fills the same way; anything
## already killed or opened on an earlier run stays gone (q.dead / q.opened). Who: data/gates/foes.json (Phase 4).
## Mining rooms hold ore seams (Phase 5); a double dungeon's secret room holds its hidden second master.
func _fill(q: Dictionary, L: Dictionary) -> void:
	var dice := RandomNumberGenerator.new(); dice.seed = (int(q.seed) * 31 + 7) & 0x7FFFFFFF
	_spots = {}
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
					var m := _pick_mon(mon_theme(q, dice), lv, dice, elders and dice.randf() < float(FO.get("elder_chance", 0.15)))
					var c := _cell_in(r, dice)
					_mon(q, "e%d_%d" % [r.i, k], m, c, lv)
			"elite":
				var m := _pick_mon(mon_theme(q, dice), lv, dice, false)
				var c := _cell_in(r, dice)
				var mods := _roll_mods(FR, dice)   # rolled even if it's dead, so the dice stay in step
				var e = _mon(q, "e%d_0" % r.i, m, c, lv)
				if e != null: make_elite(e, mods)
			"treasure", "secret":
				var c := Vector2(r.cx + 0.5, r.cz + 0.5)
				if not ("c%d_0" % r.i) in q.opened:
					g.add_chest(c.x, c.y, 1); g.pickups.back().gchest = "c%d_0" % r.i
				if r.kind == "secret" and q.get("double", false):   # a double dungeon: its hidden master waits here
					var HB: Dictionary = loot_data().get("hidden_boss", {})
					var hm := echo_def(q.theme)
					var hlv := clampi(int(q.lv) + int(HB.get("level_bonus", 3)), int(el[0]), int(el[1]))
					var he = _mon(q, "hid", hm, c + Vector2(0.0, 1.2), hlv)
					if he != null:
						master_cap(he, q, hlv)
						var hk := float(HB.get("hp", 0.7))
						he.hp *= hk; he.max_hp *= hk; he.set_meta("ghid", true)
						if he.look and he.look.model: EchoMaster.ghost(he.look.model, EchoMaster.TINTS.get(str(he.look.id), Color("#a8dcff")))   # the master's own shape, pale and see-through
			"mining":
				var ND: Dictionary = loot_data().get("node", {})
				var per: Array = ND.get("per_room", [2, 3])
				var od := _dice(q, "seams:%d" % r.i)   # their own dice: the monsters' rolls stay as they were before seams existed
				var nn := od.randi_range(int(per[0]), int(per[1]))
				for k in nn:
					var c := _cell_in(r, od)
					var ore := _weighted(loot_data().get("by_rank", {}).get(q.rank, {}).get("ore", []), od)
					var key := "m%d_%d" % [r.i, k]
					if int(q.mined.get(key, 0)) < int(ND.get("strikes", 3)) and g.craft.MATI.has(ore): _ore_node(c, ore, key)
			"preboss":
				var l := OmniLight3D.new(); l.light_color = Color("#ffb070"); l.light_energy = 1.4; l.omni_range = 6.0
				l.position = Vector3(r.cx + 0.5, 1.2, r.cz + 0.5); g.dun.add_child(l)
			"boss":
				var blv := master_lv(q, int(r.get("depth", 0)))
				var e = _mon(q, "boss", boss_def(q.theme), Vector2(r.cx + 0.5, r.cz + 0.5), blv)
				if e != null:
					master_cap(e, q, blv)
					e.dormant = true; e.set_meta("gboss", true); e.set_meta("gph", 0); e.set_meta("gmin_t", 3.0); g.guard = e
				if is_mix(q):   # a mixed gate: the second theme's master stands at the first's side; both must fall
					var e2 = _mon(q, "boss2", boss_def(str(q.theme2)), Vector2(r.cx + 0.5 + float(R.get("mix", {}).get("twin_gap", 2.0)), r.cz + 0.5), blv)
					if e2 != null: master_cap(e2, q, blv, str(q.theme2))
					var tk := float(R.get("mix", {}).get("twin_hp", 0.65)); var tdk := float(R.get("mix", {}).get("twin_dmg", 1.0))
					for b in [e, e2]:
						if b == null: continue
						b.hp *= tk; b.max_hp *= tk; b.dmg *= tdk   # two at once: each a little less
					if e2 != null:
						e2.dormant = true; e2.set_meta("gboss", true); e2.set_meta("gtwin", true); e2.set_meta("gph", 0); e2.set_meta("gmin_t", 6.0)
						if g.guard == null or not is_instance_valid(g.guard) or g.guard.hp <= 0.0 or e == null: g.guard = e2
	g.floor_n = int(q.lv)
	# the secret room's cracked wall (no loot of its own: the room's chest is above)
	var SC: Dictionary = L.get("secret", {})
	if not SC.is_empty():
		if q.get("secret_open", false):
			g.dun.break_wall(int(SC.x), int(SC.z))
		else:
			g.extras.secret = {"cx": int(SC.x), "cz": int(SC.z), "nx": int(SC.nx), "nz": int(SC.nz), "sx": 0, "sz": 0, "open": false}
			g.extras.secret_stuff(false)


## a master's health and blows: the rank's boss_hp on its boss base, held to boss_cap [health, damage] times an ordinary
## monster of the gate at its level (P3#17: the base is an end-game boss, so masters had 100-300x a monster's health and
## hit like it; the length of the fight is its phases' job, not a wall of health)
func master_cap(e, q: Dictionary, lv: int, theme := "") -> void:
	var FR: Dictionary = foes().get("by_rank", {}).get(str(q.rank), {})
	var k := float(FR.get("boss_hp", 1.0))
	e.hp *= k; e.max_hp *= k
	var BC: Array = FR.get("boss_cap", [])
	if BC.size() < 2: return
	var rf := ref_mon(theme_info(theme if theme != "" else str(q.theme)), lv)
	e.max_hp = minf(e.max_hp, rf.x * float(BC[0])); e.hp = minf(e.hp, e.max_hp)
	e.dmg = minf(e.dmg, rf.y * float(BC[1]))


## an ordinary monster of this theme at this level: Vector2(health, damage), the mean of what _pick_mon draws from
static func ref_mon(T: Dictionary, lv: int) -> Vector2:
	var hp := 0.0; var dm := 0.0; var n := 0
	for body in T.get("enemies", []):
		var pool: Array = DB.MONS.filter(func(m): return not m.boss and m.body == body and not m.get("elder", false) and m.minF <= maxi(lv, 1))
		if pool.is_empty(): pool = DB.MONS.filter(func(m): return not m.boss and m.body == body and not m.get("elder", false))
		pool.sort_custom(func(a, b): return int(a.minF) > int(b.minF))
		for m in pool.slice(0, mini(3, pool.size())):
			hp += float(m.hp); dm += float(m.dmg); n += 1
	if n == 0: return Vector2(60.0, 6.0) * Vector2(DB.diff(lv), DB.diffd(lv))
	return Vector2(hp / n * DB.diff(lv), dm / n * DB.diffd(lv))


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
	return gate_look(T, top[dice.randi() % top.size()])


## the theme's own look and name on a monster (themes.json `models`); it keeps its fighting style and numbers
func gate_look(T: Dictionary, m: Dictionary) -> Dictionary:
	var GM = T.get("models", {}).get(str(m.get("body", "")))
	if not (GM is Array) or GM.size() < 2: return m
	var o := m.duplicate()
	var eld: bool = m.get("elder", false)
	o.gmodel = str(GM[0]) + ("_elder" if eld else "")
	o.name = ("Elder " if eld else "") + str(GM[1])
	return o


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
	if EL.has("dmg_cap") and not inside.is_empty():   # held to dmg_cap times an ordinary monster of the gate at its level (P3#17)
		e.dmg = minf(e.dmg, ref_mon(theme_info(str(inside.theme)), int(e.get_meta("lv", inside.get("lv", 1)))).y * float(EL.dmg_cap))
	var sz := float(EL.get("size", 1.2))
	e.cr *= sz
	if e.body_mesh: e.body_mesh.scale *= sz
	if e.look: e.look.alpha_eyes()
	# the marks just above its head: the model's real height (EnemyLook.half_h, now scaled by sz), not a guess from its size
	var hh: float = float(e.look.half_h) * 2.0 * sz if e.look and float(e.look.half_h) > 0.0 else float(e.m.get("s", 1.0)) * 0.5 * sz
	EliteMarks.attach(e, mods, hh, false)   # no aura: the hit flash uses that layer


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


## a double gate's second master: the theme's own again. Its shape (and with it its attacks) is found by the master's name, so it is kept before the name changes
func echo_def(theme: String) -> Dictionary:
	var m := boss_def(theme)
	m.gmodel = EnemyLook.resolve(m)
	m.name = str(loot_data().get("hidden_boss", {}).get("name", "The Echo of %s")) % m.name
	return m


var _spots := {}   # tiles already given out in a natural room (cleared each fill)
func _cell_in(r: Dictionary, dice: RandomNumberGenerator) -> Vector2:
	var c := Vector2(r.x + 0.8 + dice.randf() * (r.w - 1.6), r.z + 0.8 + dice.randf() * (r.h - 1.6))
	if not D.get("organic", false): return c
	var N := int(D.N); var map: PackedByteArray = D.map
	for t in 24:   # a natural room isn't a rectangle: roll again until the spot is open ground with room to move, not taken
		var i := int(c.y) * N + int(c.x)
		if map[i] == 0 and map[i - 1] == 0 and map[i + 1] == 0 and map[i - N] == 0 and map[i + N] == 0 and not _spots.has(i):
			_spots[i] = true
			return Vector2(floorf(c.x) + 0.5, floorf(c.y) + 0.5)
		c = Vector2(r.x + 0.8 + dice.randf() * (r.w - 1.6), r.z + 0.8 + dice.randf() * (r.h - 1.6))
	_spots[r.i] = int(_spots.get(r.i, 0)) + 1   # nowhere better: round the middle of the room, each a step apart
	var a := float(_spots[r.i]) * 2.4
	return Vector2(r.cx + 0.5 + cos(a) * 0.35, r.cz + 0.5 + sin(a) * 0.35)


## the gate's layout, from its seed and its landscape
func _layout(q: Dictionary, SC = null) -> Dictionary:   # SC: its scene, if you have it
	var L := GateGen.layout(int(q.seed), str(q.rank), rank_info(q.rank), int(q.get("rooms", 0)), _hidden_room(q), GateScape.shape(GateScape.scene(q) if SC == null else SC))
	if L.get("ok", false) and int(q.get("gen", 0)) >= 4: L.exit = GateGen.way_out(L)
	return L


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
	for d: Vector2i in GateGen.DIRS:   # its face toward the room, its back to the rock beside it
		var b: Vector2i = c + d
		if not D.is_empty() and b.x >= 0 and b.y >= 0 and b.x < int(D.N) and b.y < int(D.N) and g.dun.map[b.y * int(D.N) + b.x] != 0:
			n.rotation.y = atan2(-float(d.x), -float(d.y)); break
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
		p.mend(p.max_hp * float(layout_data().get("rest_heal_per_s", 0.08)) * dt)
	if inside.state != "cleared": stats(inside).t += dt
	if r != null and r.has("i"):   # rooms you've set foot in (the HUD's room count)
		if not (inside.get("been") is Array): inside.been = []
		if not int(r.i) in inside.been.map(func(v): return int(v)): inside.been.append(int(r.i))
	# elites that heal, and the master's phases and minions; elite marks kept small and out of your face up close
	var cam: Camera3D = g.get_viewport().get_camera_3d()
	for e in g.enemies:
		if cam and e.has_meta("elite") and is_instance_valid(e): EliteMarks.tick(e, cam.global_position, float(foes().get("elite", {}).get("mark_cap_m", 6.0)), float(foes().get("elite", {}).get("mark_fade_m", 4.0)))
		if e.has_meta("regen") and e.hp > 0.0 and e.aggro:
			e.hp = minf(e.max_hp, e.hp + e.max_hp * float(e.get_meta("regen")) * dt * g.powers.time_k(e))
		if e.has_meta("gboss") and e.hp > 0.0 and not e.dormant: _boss_tick(e, dt * g.powers.time_k(e))
	# a way out takes you only once you've stood in it a moment (a step or a roll through it doesn't)
	var on := exits.find(Vector2i(int(p.x), int(p.z)))
	if p.hp <= 0.0: on = -1   # (you go down where you are, not out in the wild)
	_hold = _hold + dt if on >= 0 else 0.0
	if on < 0: return
	if not _hold_said:
		_hold_said = true
		g.say("The way out: stand in it a moment to step through.", Color("#e8d8b0"))
	if _hold < float(layout_data().get("exit_hold", 0.6)): return
	_hold = 0.0
	if on == 0: at_exit()
	else: leave()


## the master's fight by rank: minions now and then (B up), new phases at health marks (A: one, S: two), each with
## a roar, more anger and a wave of adds
func _boss_tick(e, dt: float) -> void:
	var FO := foes(); var FR: Dictionary = FO.get("by_rank", {}).get(inside.rank, {})
	var MN = FR.get("minions")
	var bodies: Array = theme_info(inside.theme).get("enemies", ["rat"])
	for o in g.enemies:   # a mixed gate's two masters wake together
		if o != e and o.has_meta("gboss") and o.dormant and o.hp > 0.0:
			o.dormant = false; o.aggro = true
			if o == g.guard: g.on_boss_wake(o)   # the hall's bar, its doors and its music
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
			if not e.sk_row.has("phase"): e.look.play_once("roar")   # (one with a table draws itself up: FoeMind._phase)
			BossEnrage.start(e.look, inside.rank, 1.6, BossEnrage.GLOW.get(str(e.look.id), Color("#ff4020")), false)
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
		if g.dun.is_wall(x, z) or not g.dun.los(e.x, e.z, x, z) or g.dun.collide(x, z, 0.3): continue   # never beyond a wall
		var MT := mon_theme(inside, null)   # a mixed gate's minions come from either side
		var bl: Array = MT.get("enemies", bodies) if is_mix(inside) else bodies
		var body: String = bl[randi() % bl.size()]
		var pool: Array = DB.MONS.filter(func(m): return m.body == body and not m.boss and not m.get("elder", false) and m.minF <= maxi(lv, 1))
		if pool.is_empty(): pool = DB.MONS.filter(func(m): return m.body == body and not m.boss and not m.get("elder", false))
		if pool.is_empty(): continue
		g.floor_n = lv
		var s = g.spawn(gate_look(MT, pool[randi() % pool.size()]), x, z)
		s.aggro = true; s.minion = true; s.set_meta("gadd", true); s.set_meta("lv", lv)
		made += 1
	g.floor_n = int(inside.lv)


var banner := ""
var banner_c := Color.WHITE
var banner_t := 0.0
var banner_art := false   # the banner is on screen as art (GateBanner), so the HUD doesn't also write it
func show_banner(t: String, c: Color) -> void:
	banner_art = false
	banner = t; banner_c = c; banner_t = float(foes().get("banner_s", 4.0))


## standing on the way out by the start
func at_exit() -> void:
	if inside.is_empty(): return
	if inside.red and inside.state != "cleared":
		if _exit_cd <= 0.0:
			_exit_cd = 3.0
			g.say_now("The red gate won't let you through. Its master must fall first.", Color("#ff6a5a"))
		return
	leave()


## back out into the wild, where you stood; a cleared gate closes behind you
func leave() -> void:
	var q := inside
	var c: Dictionary = g.cave
	if GateScape._on: g.depths.clear_geometry()   # its sun, lights and drifting motes go with it
	GateScape.restore(g)
	g.in_cave = false; g.cave = {}
	inside = {}; D = {}; exits = []
	Sfx.play("stairs")
	if q.get("state", "") == "cleared":
		close_gate(q, "cleared")
		_keep_last(q)
	elif q.get("state", "") == "inside": q.state = "open"
	g.enter_wild(Vector2(float(c.get("x", 0.0)) + 0.5, float(c.get("z", 0.0)) + 7.5))
	if q.get("state", "") == "cleared": g.say("The gate folds shut behind you.", Color("#e8d8b0"))


## you died in there, or a save from inside was loaded: the gate keeps what you did and stays open
func _left_behind() -> void:
	if inside.get("state", "") == "cleared": _keep_last(inside)
	if inside.get("state", "") == "inside": inside.state = "open"
	GateScape.restore(g)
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
	if k in inside.dead: return
	inside.dead.append(k)
	stats(inside).kills += 1
	# its loot, from the gate's own tables and the gate's seed (data/gates/materials.json)
	var table := "hidden" if e.has_meta("ghid") else ("boss" if e.has_meta("gboss") else ("elite" if e.has_meta("elite") else "normal"))
	_pay(roll_loot(inside, table, k), e.x, e.z, k)
	if e.has_meta("elite"): EliteMarks.clear(e)
	if e.has_meta("gboss") and e.look and is_instance_valid(e.look): BossEnrage.stop(e.look)
	if e.has_meta("ghid"): show_banner("%s is unmade" % e.m.name, Color("#c8a0ff"))
	if e.has_meta("gboss"):
		if inside.state == "cleared": return   # both masters fell together: the gate is already cleared
		var twin: Array = g.enemies.filter(func(x): return x != e and x.has_meta("gboss") and x.hp > 0.0 and not str(x.get_meta("gkey", "")) in inside.dead)
		if not twin.is_empty():   # a mixed gate: one master down, the other fights on (and takes the boss bar)
			if g.guard == e or g.guard == null or not is_instance_valid(g.guard): g.guard = twin[0]; g.boss_fight = true
			twin[0].dormant = false; twin[0].aggro = true
			show_banner("%s falls. %s fights on!" % [e.m.name, twin[0].m.name], Color("#ffb070"))
			return
		inside.state = "cleared"
		if not inside.has("first_clear"): inside.first_clear = str(Chars.me().get("name", "you"))   # first_clear_by in the plan
		if g.powers.mis: g.powers.mis.gate_clear(inside)
		# the first clear of this rank, and of this theme, in the save: a bonus on top of the clear's coins and EXP
		var G := S()
		if not (G.get("firsts") is Dictionary): G.firsts = {"rank": [], "theme": []}
		var F: Dictionary = G.firsts
		inside.first = {"rank": not inside.rank in F.rank, "theme": not inside.theme in F.theme}
		if is_mix(inside): inside.first.theme2 = not str(inside.theme2) in F.theme
		if inside.first.rank: F.rank.append(inside.rank)
		# Guild points: the rank's, doubled the first time this theme falls at this rank
		if not (F.get("pair") is Array): F.pair = []
		var pair := "%s:%s" % [inside.rank, inside.theme]
		var pairs: Array = [pair]
		if is_mix(inside): pairs.append("%s:%s" % [inside.rank, inside.theme2])
		var gpts := guild_pts(inside, pairs.any(func(x): return not x in F.pair))
		for x in pairs:
			if not x in F.pair: F.pair.append(x)
		stats(inside).pts = gpts
		g.quests.add_pts(gpts, "Rank %s gate cleared" % inside.rank)
		if inside.first.theme: F.theme.append(inside.theme)
		if inside.first.get("theme2", false): F.theme.append(str(inside.theme2))
		if inside.first.rank: g.say("First Rank %s gate cleared: a bonus." % inside.rank, Color("#f6cf4e"), true)
		if inside.first.theme: g.say("First time through %s: a bonus." % theme_info(inside.theme).get("name", "this place"), Color("#f6cf4e"), true)
		if inside.first.get("theme2", false): g.say("First time through %s: a bonus." % theme_info(str(inside.theme2)).get("name", "this place"), Color("#f6cf4e"), true)
		_pay(roll_clear(inside), e.x, e.z, "clear")   # paid here and now, so walking out past the hoard can't lose it
		g.quests.life_add("gates")
		if inside.rank == RANKS.back(): g.quests.life_set("gateS", 1)
		card = inside; card_t = float(R.get("clear_card_s", 14.0))
		G.last = {"rank": inside.rank, "theme": inside.theme, "theme2": str(inside.get("theme2", "")), "mix": int(inside.get("mix", 0)), "lv": int(inside.lv), "red": bool(inside.red), "first": inside.first.duplicate(),
			"rooms": D.rooms.size(), "by": str(inside.first_clear)}   # the Journal keeps the last clear (its tally is brought up to date as you leave)
		_keep_last(inside)
		S().cleared = int(S().get("cleared", 0)) + 1
		g.say("A way out opens where its master fell.", Color(rank_info(inside.shown).get("colour", "#f6cf4e")))
		show_banner("GATE CLEARED", Color(rank_info(inside.rank).get("colour", "#f6cf4e")))
		if g.hud and ResourceLoader.exists(GateBanner.DIR % str(inside.shown)):   # the painted banner stands in for the plain words
			banner_art = true; GateBanner.show(g.hud, str(inside.shown), float(foes().get("banner_s", 4.0)) - 1.2)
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


# --- rewards (Phase 5) -------------------------------------------------------------------------------------------

static var _MT := {}
static func loot_data() -> Dictionary:
	if _MT.is_empty(): _MT = load_json("res://data/gates/materials.json")
	return _MT


## the gate materials join the Pouch's list (called from Craft._ready, before any save is read: saves drop
## materials this build doesn't know). Each copies its crafting behaviour from an existing material ("like").
static func setup_mats(craft) -> void:
	for M in loot_data().get("mats", []):
		if craft.MATI.has(M.id): continue
		var like: Dictionary = craft.MATI.get(M.get("like", ""), {})
		var m := {"id": M.id, "n": M.n, "b": "gate", "line": M.line, "role": M.role, "t": int(M.t), "rar": int(M.rar), "lv": int(M.lv), "c": M.c,
			"pats": like.get("pats", []).duplicate(), "mods": like.get("mods", []).duplicate(), "fx": like.get("fx", []).duplicate(),
			"el": M.get("el", like.get("el")), "no": craft.MATS.size() + 1}
		craft.MATS.append(m); craft.MATI[M.id] = m


## Guild points a gate's clear pays (ranks.json guild_pts; `first`: this theme's first clear at this rank)
func guild_pts(q: Dictionary, first: bool) -> int:
	return roundi(int(rank_info(str(q.rank)).get("guild_pts", 0)) * (float(R.get("guild", {}).get("first_pair_mul", 2.0)) if first else 1.0))


## the run's tally on the gate: kills, seconds inside, and what it has paid (the clear screen reads it)
func stats(q: Dictionary) -> Dictionary:
	if not (q.get("stats") is Dictionary): q.stats = {}
	var T: Dictionary = q.stats
	for k in ["kills", "coins", "gear"]:
		if not T.has(k): T[k] = 0
	if not T.has("t"): T.t = 0.0
	if not T.has("xp"): T.xp = 0.0
	if not (T.get("mats") is Dictionary): T.mats = {}
	return T


## dice for one source of loot: the gate's seed plus the source's id, so the same chest in the same gate always
## rolls the same
func _dice(q: Dictionary, src: String) -> RandomNumberGenerator:
	var d := RandomNumberGenerator.new(); d.seed = hash([int(q.seed), src]) & 0x7FFFFFFF
	return d


## one of [[what, weight], ...]
func _weighted(L: Array, dice: RandomNumberGenerator) -> String:
	var tot := 0.0
	for w in L: tot += float(w[1])
	var r := dice.randf() * tot
	for w in L:
		r -= float(w[1])
		if r <= 0.0: return str(w[0])
	return str(L.back()[0]) if not L.is_empty() else ""


## a rarity for gear from this rank's weights (0 Common .. 4 Legendary); `up` lifts it one step, never past the
## best this rank can drop
func _gear_rar(BR: Dictionary, dice: RandomNumberGenerator, up: bool) -> int:
	var W: Array = BR.get("gear", [1])
	var tot := 0.0; var top := 0
	for i in W.size():
		tot += float(W[i])
		if float(W[i]) > 0.0: top = i
	var r := dice.randf() * tot; var out := top
	for i in W.size():
		r -= float(W[i])
		if r <= 0.0 and float(W[i]) > 0.0: out = i; break
	return mini(top, out + 1) if up else out


## what one source pays, rolled and nothing else: {mats: {id: n}, gear: [rarity, ...], coins, xp}. `table` is a
## list in materials.json "drops"; the gate's real rank decides (a gate that lied about its rank pays the truth);
## red gates multiply the amounts. `ore` fixes which ore an "ore" entry gives (a seam's own).
func roll_loot(q: Dictionary, table: String, src: String, ore := "") -> Dictionary:
	var LD := loot_data()
	var BR: Dictionary = LD.get("by_rank", {}).get(q.rank, {})
	var dice := _dice(q, table + ":" + src)
	var red: float = float(LD.get("red_mul", 1.5)) if q.get("red", false) else 1.0
	var ri := rank_index(q.rank)
	var out := {"mats": {}, "gear": [], "coins": 0, "xp": 0.0}
	for E in LD.get("drops", {}).get(table, []):
		var hit := dice.randf() < float(E.get("chance", 1.0))
		var n := dice.randi_range(int(E.n[0]), int(E.n[1]))
		var pick := _weighted(BR.get("ore", []), dice)   # every entry takes the same four rolls, so tables stay in step
		var half := dice.randf()
		if not hit: continue
		if E.get("plus_rank", false): n += ri
		match str(E.what):
			"gear", "gear_up":
				for i in n: out.gear.append(_gear_rar(BR, dice, E.what == "gear_up"))
			_:
				var id := ""
				match str(E.what):
					"core": id = str(BR.get("core", ""))
					"rare": id = str(BR.get("rare", ""))
					"theme": id = str(LD.get("theme", {}).get(mat_theme(q, table, src), ""))
					"ore": id = ore if ore != "" else pick
				var f := n * red   # a red gate's half left over (1 x 1.5) is one more, half the time
				if id != "": out.mats[id] = int(out.mats.get(id, 0)) + floori(f) + (1 if half < f - floorf(f) else 0)
	return out


## what clearing the gate pays as its master falls: coins and EXP by rank, and the first-clear bonuses it earned
func roll_clear(q: Dictionary) -> Dictionary:
	var LD := loot_data()
	var BR: Dictionary = LD.get("by_rank", {}).get(q.rank, {})
	var dice := _dice(q, "clear")
	var red: float = float(LD.get("red_mul", 1.5)) if q.get("red", false) else 1.0
	var gold: Array = BR.get("gold", [0, 0])
	var coins := dice.randi_range(int(gold[0]), int(gold[1]))
	var out := {"mats": {}, "gear": [], "coins": roundi(coins * red), "xp": Skills.xp_at(int(q.lv)) * float(BR.get("xp", 0.0)) * red}
	var F: Dictionary = q.get("first", {})
	if F.get("rank", false):
		_merge(out, roll_loot(q, "first_rank", "first"))
		out.coins += roundi(coins * float(LD.get("first", {}).get("gold_mul", 1.0)))
	if F.get("theme", false): _merge(out, roll_loot(q, "first_theme", "first"))
	if F.get("theme2", false): _merge(out, roll_loot(q, "first_theme", "first2"))
	return out


func _merge(a: Dictionary, b: Dictionary) -> void:
	for id in b.mats: a.mats[id] = int(a.mats.get(id, 0)) + int(b.mats[id])
	a.gear.append_array(b.gear)
	a.coins += int(b.coins); a.xp += float(b.xp)


## hand a rolled bundle over at (x, z): materials into the Pouch, gear on the floor, coins scattered, EXP given.
## Items are built by the game's own item makers, with the global dice set from the gate's seed for that moment.
func _pay(B: Dictionary, x: float, z: float, src := "", q: Dictionary = {}) -> void:
	if q.is_empty(): q = inside
	var T := stats(q) if not q.is_empty() else {}
	for id in B.mats:
		if not g.craft.MATI.has(id): continue
		var m: Dictionary = g.craft.MATI[id]
		var got: int = g.craft.add_mat(id, int(B.mats[id]))
		if got > 0:
			g.got(m.n, Color(DB.RC[mini(int(m.rar), 9)]), got)
			if not T.is_empty(): T.mats[id] = int(T.mats.get(id, 0)) + got
	var k := 0
	for rar in B.gear:
		seed(hash([int(q.get("seed", 0)), src, "gear", k]))
		var cats: Array = loot_data().get("gear_cats", ["atk"])
		var cat: String = cats[randi() % cats.size()]
		var it: Dictionary = DB.make_item(int(rar), int(q.get("lv", g.floor_n)), cat)
		randomize()
		var a := k * 2.4
		g.add_pickup("item", x + cos(a) * 0.45, z + sin(a) * 0.45, {"it": it})
		k += 1
		if not T.is_empty(): T.gear += 1
	if int(B.coins) > 0:
		g.drop_coins(float(B.coins), x, z)
		if not T.is_empty(): T.coins += int(B.coins)
	if float(B.xp) > 0.0:
		Skills.give_xp(g, float(B.xp)); g.xp_up(roundi(float(B.xp)))
		if not T.is_empty(): T.xp += float(B.xp)


## G at a gate's chest (game.gd has already taken the chest away). Treasure and secret chests pay the "chest"
## table; the master's hoard pays "reward". (The clear's coins, EXP and first-clear bonus are paid as the master falls.)
func open_chest(p: Dictionary) -> void:
	if inside.is_empty(): return
	var key: String = p.gchest
	if key in inside.opened: return
	chest_opened(key)
	var B := roll_loot(inside, "reward" if key.begins_with("rw_") else "chest", key)
	_pay(B, p.x, p.z, key)
	g.myth.on_chest(p.x, p.z); g.blades.on_chest(p.x, p.z)
	g.save_now()


## a seam of ore in a mining room: a rock with bright veins in the ore's colour (placeholder until its art comes)
func _ore_node(c: Vector2, ore: String, key: String) -> void:
	var m: Dictionary = g.craft.MATI[ore]
	var col := Color(str(m.c))
	var n := Node3D.new(); n.position = Vector3(c.x, 0.0, c.y)
	var SM: Dictionary = loot_data().get("seam_models", {})
	var kind := str(SM.get(ore, SM.get("_other", "iron")))
	var total := int(loot_data().get("node", {}).get("strikes", 3))
	var left := total - int(inside.get("mined", {}).get(key, 0))
	if ResourceLoader.exists(OreSeam.path(kind, "full")):   # the pack's seam: it wears down as you work it
		var seam := OreSeam.make(kind, OreSeam.state_for(left, total))
		seam.scale = Vector3.ONE * float(SM.get("scale", 0.8)); seam.rotation.y = c.x * 2.3 + c.y
		n.add_child(seam); n.set_meta("seam", seam)
	else:   # no model: the old stand-in rock with bright flecks
		var rock := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.55; sm.height = 0.9; sm.radial_segments = 8; sm.rings = 4
		rock.mesh = sm; rock.material_override = Art.surface("rock", Color("#6a645c")); rock.position.y = 0.32; n.add_child(rock)
		var vm := StandardMaterial3D.new(); vm.albedo_color = col; vm.emission_enabled = true; vm.emission = col; vm.emission_energy_multiplier = 1.6
		for i in 4:
			var v := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.16, 0.16, 0.16)
			v.mesh = bm; v.material_override = vm
			var a := i * 1.7 + c.x
			v.position = Vector3(cos(a) * 0.4, 0.35 + 0.18 * (i % 2), sin(a) * 0.4); v.rotation = Vector3(a, a * 0.7, 0.4); n.add_child(v)
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 0.7; l.omni_range = 3.0; l.position.y = 0.9; l.shadow_enabled = false; n.add_child(l)
	g.add_child(n)
	g.pickups.append({"kind": "ore", "node": n, "x": c.x, "z": c.y, "ph": 0.0, "gore": key, "mat": ore, "n": m.n})


## G at a seam: one swing of your Pickaxe (it wears as it does in the wild). Each seam takes a few swings; what is
## left of it is kept on the gate.
func mine(p: Dictionary) -> void:
	if inside.is_empty(): return
	var LD := loot_data(); var ND: Dictionary = LD.get("node", {})
	var b: Dictionary = g.base.B()
	var tool = b.t.get("pick")
	if tool == null:
		g.say("You need a Pickaxe to work the seam. (Build page: {key:build})", Color("#ff9a7a")); return
	var need := int(LD.get("by_rank", {}).get(inside.rank, {}).get("pick", 0))
	if int(tool.l) < need:
		g.say("This seam needs a %s Pickaxe or better." % Base.BTIER[mini(need, Base.BTIER.size() - 1)], Color("#ff9a7a")); return
	if g.craft.pouch_room(str(p.mat)) < 1:
		g.say("Your Pouch has no room for %s. The seam will keep." % str(p.n), Color("#ff9a7a")); return
	var used := int(inside.mined.get(p.gore, 0))
	inside.mined[p.gore] = used + 1
	var B := roll_loot(inside, "node", "%s#%d" % [p.gore, used], str(p.mat))
	_pay(B, p.x, p.z, p.gore)
	Sfx.play("coin", -10.0, 0.8)
	b.x.g = float(b.x.get("g", 0.0)) + float(ND.get("gather_xp", 6.0))
	tool.d = int(tool.d) - 1
	if int(tool.d) <= 0:
		b.t.erase("pick"); g.say("Your %s Pickaxe broke. Make a new one on the Build page ({key:build})." % Base.BTIER[int(tool.l)], Color("#ff9a7a")); Sfx.play("hurt", -10.0, 1.4)
	if p.node.has_meta("seam"): OreSeam.set_state(p.node.get_meta("seam"), OreSeam.state_for(int(ND.get("strikes", 3)) - used - 1, int(ND.get("strikes", 3))))
	if used + 1 >= int(ND.get("strikes", 3)):
		g.pickups.erase(p); p.node.queue_free()
		if g.near_pick == p: g.near_pick = null
	g.save_now()


## a whole clear, rolled and not played: every room's sources through the same tables (tests and tuning; the
## plan's loot test). Pack sizes are rolled here from the same range the dungeon uses.
func sim_clear(q: Dictionary) -> Dictionary:
	var out := {"mats": {}, "gear": [], "coins": 0, "xp": 0.0}
	var L := _layout(q)
	if not L.get("ok", false): return out
	var dice := _dice(q, "sim")
	var LD := loot_data(); var ND: Dictionary = LD.get("node", {})
	var pack: Array = layout_data().get("by_rank", {}).get(q.rank, {}).get("pack", [2, 4])
	for r in L.rooms:
		match r.kind:
			"combat":
				for k in dice.randi_range(int(pack[0]), int(pack[1])): _merge(out, roll_loot(q, "normal", "e%d_%d" % [r.i, k]))
			"elite": _merge(out, roll_loot(q, "elite", "e%d_0" % r.i))
			"treasure", "secret":
				_merge(out, roll_loot(q, "chest", "c%d_0" % r.i))
				if r.kind == "secret" and q.get("double", false): _merge(out, roll_loot(q, "hidden", "hid"))
			"mining":
				var per: Array = ND.get("per_room", [2, 3])
				for k in dice.randi_range(int(per[0]), int(per[1])):
					var ore := _weighted(LD.get("by_rank", {}).get(q.rank, {}).get("ore", []), dice)
					for u in int(ND.get("strikes", 3)): _merge(out, roll_loot(q, "node", "m%d_%d#%d" % [r.i, k, u], ore))
			"boss":
				_merge(out, roll_loot(q, "boss", "boss"))
				if is_mix(q): _merge(out, roll_loot(q, "boss", "boss2"))
				for k in int(foes().get("by_rank", {}).get(q.rank, {}).get("reward_chests", 1)): _merge(out, roll_loot(q, "reward", "rw_%d" % k))
				_merge(out, roll_clear(q))
	return out


func secret_opened() -> void:
	if not inside.is_empty(): inside.secret_open = true


## the HUD's top line inside a gate
func title() -> String:
	if inside.is_empty(): return ""
	var r = g.dun.room_at(g.player.x, g.player.z)
	var K := {"start": "the threshold", "combat": "", "elite": "an elite's lair", "treasure": "a treasure room", "mining": "a seam of ore",
		"secret": "a secret room", "preboss": "a quiet fire: rest here", "boss": "the master's hall"}
	var where: String = K.get(r.get("kind", ""), "") if r != null else ""
	var SC := GateScape.scene(inside)
	return "Rank %s Gate · %s%s · level %d  ·  rooms %d/%d%s%s" % [inside.shown, theme_name(inside), (" · " + str(SC.name).capitalize()) if SC.has("name") else "", int(inside.lv),
		inside.get("been", []).size(), D.get("rooms", []).size(), ("  ·  " + where) if where != "" else "", "  ·  CLEARED" if inside.state == "cleared" else ""]


## tests only: go straight to the master's hall
func debug_to_boss() -> void:
	if inside.is_empty(): return
	var BR: Dictionary = D.rooms[D.boss]
	g.player.x = BR.cx + 0.5; g.player.z = BR.z + 2.5


# --- gate breaks (Phase 6) ---------------------------------------------------------------------------------------

var brk_near: Dictionary = {}   # the broken gate whose monsters are around you (the HUD counts them down), or {}
var _brk_t := 0.0
var tears := {}                 # broken gate id -> the tear standing where it broke


func broken_gates() -> Array:
	return S().list.filter(func(q): return q.state == "broken")


static func compass(dx: float, dz: float) -> String:
	return ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][posmod(roundi(atan2(dx, -dz) / (PI / 4.0)), 8)]


## a gate nobody beat in time tears open for good: its monsters come through into the wild around it
## (numbers: ranks.json "break"). The count left to kill is kept on the gate; the monsters themselves aren't saved.
func break_gate(q: Dictionary) -> void:
	var BK: Dictionary = R.get("break", {})
	close_gate(q, "broken")
	q.brk_total = int(BK.get("count", {}).get(q.rank, 8)); q.brk_left = q.brk_total; q.brk_t0 = float(S().t)
	var col := Color(rank_info(q.rank).get("colour", "#ff6a5a"))
	var p = g.player
	var d := Vector2(q.x - p.x, q.z - p.z).length()
	g.say("A Rank %s gate has broken %s! Its monsters are loose in the wild. (It is marked on your map.)" % [q.rank,
		("to the %s" % compass(q.x - p.x, q.z - p.z)) if d > 12.0 else "right beside you"], Color("#ff6a5a"))
	show_banner("GATE BREAK", col)
	Sfx.play("hurt", -2.0, 0.3); g.shake(0.4)
	g.save_now()


## near a break its monsters are brought out, a few at a time, until the count left is alive; far from it they are
## put away again (only kills lower the count)
func _break_tick(dt: float) -> void:
	var BK: Dictionary = R.get("break", {})
	_brk_t -= dt
	var p = g.player
	brk_near = {}
	var best := INF
	for q in S().list:
		if q.state != "broken": continue
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		var alive: Array = g.enemies.filter(func(e): return str(e.get_meta("gbreak", "")) == q.id)
		if d > float(BK.get("far", 120.0)):
			_break_clear(str(q.id))
			continue
		if (d <= float(BK.get("near", 70.0)) or not alive.is_empty()) and d < best: best = d; brk_near = q   # the HUD counts while any are out
		if not tears.has(q.id) or not is_instance_valid(tears[q.id]):   # the rip it left in the air
			var tear := GateTear.make(str(q.rank), float(BK.get("tear_h", 4.0)))
			tear.position = Vector3(q.x, Wild.gy(q.x, q.z), q.z); add_child(tear); tears[q.id] = tear
		if d > float(BK.get("near", 70.0)): continue
		if _brk_t <= 0.0 and alive.size() < mini(int(BK.get("alive", 8)), int(q.get("brk_left", 0))): _break_spawn(q, BK)
		if _brk_t <= 0.0 and not alive.is_empty() and not town_of(q).is_empty(): g.roads.muster(q, town_of(q), alive)   # its guards come out
	if _brk_t <= 0.0: _brk_t = float(BK.get("spawn_every_s", 0.4))


func _break_spawn(q: Dictionary, BK: Dictionary) -> void:
	var ring: Array = BK.get("ring", [4.0, 11.0])
	var el: Array = rank_info(q.rank).get("enemy_level", [1, 10])
	var lv := clampi(int(q.lv) + int(BK.get("level_bonus", 0)), int(el[0]), int(el[1]))
	for i in 8:
		var a := rng.randf() * TAU; var r := rng.randf_range(float(ring[0]), float(ring[1]))
		var x: float = q.x + cos(a) * r; var z: float = q.z + sin(a) * r
		if g.wild.is_wall(x, z) or g.wild.in_water(x, z) or g.realm_world.safe(x, z): continue
		var f0: int = g.floor_n
		g.floor_n = maxi(1, lv)   # Enemy.setup scales by the floor level; put it back for the wild's own spawns
		var e = g.spawn(_pick_mon(mon_theme(q, rng), lv, rng, false), x, z)
		g.floor_n = f0
		e.set_meta("gbreak", q.id); e.set_meta("lv", lv)
		g.fx_ring(Vector3(x, 0.05, z), 1.1, Color(rank_info(q.rank).get("colour", "#ff6a5a")))
		return


## put a break's monsters away (every break's, with ""). Only kills lower the count, so they come back later.
func _break_clear(id: String) -> void:
	for k in tears.keys():
		if id == "" or k == id:
			if is_instance_valid(tears[k]): tears[k].queue_free()
			tears.erase(k)
	for e in g.enemies.filter(func(x): return x.has_meta("gbreak") and (id == "" or str(x.get_meta("gbreak")) == id)):
		g.enemies.erase(e); e.queue_free()


## a save was left or another is being loaded: nothing of the last session's gate run carries over
func reset() -> void:
	_break_clear("")
	GateScape.restore(g)
	drop_ready(); _more = 0; _seek = Vector2.INF
	inside = {}; D = {}; exits = []; card = {}; card_t = 0.0; banner_t = 0.0; brk_near = {}; near_gate = null; ui = {}


## the settlement a broken gate tore open beside (SafeZone, within break.defend.r of its edge), or {}. Only breaks
## that happen there: monsters never march on a town (owner's call, not built).
var _brk_town := {}
func town_of(q: Dictionary) -> Dictionary:
	var id := str(q.get("id", ""))
	if not _brk_town.has(id):
		var DF: Dictionary = R.get("break", {}).get("defend", {})
		_brk_town[id] = SafeZone.at(g, float(q.x), float(q.z), float(DF.get("r", 35.0)) - SafeZone.pad()) if DF.get("on", true) else {}
	return _brk_town[id]


## is this break still loose (its monsters about)? The militia go home once it isn't
func break_live(id: String) -> bool:
	var q = _by_id(id)
	return q != null and q.state == "broken" and g.enemies.any(func(e): return str(e.get_meta("gbreak", "")) == id)


## the last of a break beside a settlement fell: its guard thanks you, the town's purse, a deed for your Chronicle
## (story counter `tdefend`, the deed in data/chronicle.json), and a while of lower prices there (prog.gate.thanks)
func _defended(q: Dictionary, Z: Dictionary) -> void:
	var DF: Dictionary = R.get("break", {}).get("defend", {})
	var nm := Roads.zone_name(Z)
	var purse := roundi(float((DF.get("purse", {}) as Dictionary).get(str(q.rank), 0)))
	g.player.coins += purse
	g.story.add("tdefend")
	if not (S().get("thanks") is Dictionary): S().thanks = {}
	S().thanks[str(Z.id)] = float(S().t) + float(DF.get("disc_s", 1800.0))
	var L: Array = DF.get("lines", ["You kept the tear from our doors. {town} won't forget it."])
	var ln := str(L[_dice(q, "thanks").randi() % L.size()]).replace("{town}", nm)
	g.say("A guard of %s: \"%s\"" % [nm, ln], Color("#e8d8b0"))
	g.say("%s's purse: %d coins, and %d%% off in its shops for a while." % [nm, purse, roundi(float(DF.get("disc", 0.1)) * 100.0)], Color("#f6cf4e"))


## one of a break's monsters died; the last one seals the tear and pays the reward where it fell
func break_kill(e) -> void:
	var q = _by_id(str(e.get_meta("gbreak", "")))
	if q == null or q.state != "broken": return
	q.brk_left = int(q.get("brk_left", 1)) - 1
	if int(q.brk_left) > 0: return
	q.state = "quelled"; q.t_end = float(S().t)
	if tears.has(q.id) and is_instance_valid(tears[q.id]): GateTear.seal(tears[q.id])   # it stitches shut, then is gone
	tears.erase(q.id)
	S().quelled = int(S().get("quelled", 0)) + 1
	g.quests.life_add("breaks")
	g.quests.add_pts(roundi(int(rank_info(str(q.rank)).get("guild_pts", 0)) * float(R.get("guild", {}).get("break_mul", 0.5))), "Rank %s break quelled" % q.rank)
	var LD := loot_data()
	var B := roll_loot(q, "break", "break")
	var gold: Array = LD.get("by_rank", {}).get(q.rank, {}).get("gold", [0, 0])
	B.coins += roundi(_dice(q, "breakgold").randi_range(int(gold[0]), int(gold[1])) * float(R.get("break", {}).get("gold", 0.5)))
	_pay(B, e.x, e.z, "break", q)
	g.say("The last of them falls. The Rank %s break is quelled." % q.rank, Color("#f6cf4e"))
	show_banner("BREAK QUELLED", Color(rank_info(q.rank).get("colour", "#f6cf4e")))
	if not town_of(q).is_empty(): _defended(q, town_of(q))
	Sfx.play("stairs")
	if brk_near.get("id", "") == q.id: brk_near = {}
	g.save_now()


# --- the clear screen, the HUD's marks and the Journal's page (Phase 7) -----------------------------------------

var card: Dictionary = {}   # the gate whose clear screen is up
var card_t := 0.0


## the last clear's tally, kept for the Journal once you are out of the gate
func _keep_last(q: Dictionary) -> void:
	var G := S()
	if not (G.get("last") is Dictionary): return
	G.last.stats = stats(q).duplicate(true)
	G.last.been = q.get("been", []).size()


static func clock(sec: float) -> String:
	var t := int(sec)
	return "%d:%02d" % [t / 60, t % 60]


## the lines of a clear's summary: [text, colour] (the HUD's clear screen and the Journal share them)
func card_lines(q: Dictionary, T: Dictionary, rooms: int, been: int) -> Array:
	var col := Color(rank_info(str(q.rank)).get("colour", "#f6cf4e"))
	var out := [["Rank %s Gate · %s%s" % [q.rank, theme_name(q), " · red gate" if q.get("red", false) else ""], col],
		["Time %s   ·   Kills %d   ·   Rooms %d of %d" % [clock(float(T.get("t", 0.0))), int(T.get("kills", 0)), been, rooms], Color("#e8dcc0")],
		["Coins +%d   ·   EXP +%d   ·   Gear found: %d%s" % [int(T.get("coins", 0)), roundi(float(T.get("xp", 0.0))), int(T.get("gear", 0)),
			("   ·   Guild points +%d" % int(T.pts)) if int(T.get("pts", 0)) > 0 else ""], Color("#f6cf4e")]]
	var M: Dictionary = T.get("mats", {})
	var ids: Array = M.keys().filter(func(id): return g.craft.MATI.has(id))
	ids.sort_custom(func(a, b): return int(g.craft.MATI[a].rar) > int(g.craft.MATI[b].rar))
	var row := []
	for id in ids:
		row.append("%s × %d" % [g.craft.MATI[id].n, int(M[id])])
		if row.size() == 3: out.append(["   ".join(row), Color("#c8b8ff")]); row = []
	if not row.is_empty(): out.append(["   ".join(row), Color("#c8b8ff")])
	var F: Dictionary = q.get("first", {})
	if F.get("rank", false): out.append(["First Rank %s clear in this world" % q.rank, Color("#7de07d")])
	if F.get("theme", false): out.append(["First time through %s" % theme_info(str(q.theme)).get("name", "?"), Color("#7de07d")])
	if F.get("theme2", false): out.append(["First time through %s" % theme_info(str(q.get("theme2", ""))).get("name", "?"), Color("#7de07d")])
	return out


## the clear screen: a card under the GATE CLEARED banner for a while (it keeps counting as you open the hoard)
func draw_card(h, V: Vector2) -> void:
	if card_t <= 0.0 or card.is_empty(): return
	var L := card_lines(card, stats(card), D.get("rooms", []).size() if not D.is_empty() and is_same(inside, card) else int((S().get("last", {}) as Dictionary).get("rooms", 0)), card.get("been", []).size())
	var a := clampf(card_t, 0.0, 1.0)
	var w := 560.0; var y0: float = V.y * 0.56   # below the message feed, above your bars
	for i in L.size(): w = maxf(w, UIKit.measure(str(L[i][0]), 19 if i == 0 else 16) + 48.0)   # wide enough for its lines
	w = minf(w, V.x - 40.0)
	var rk := str(card.get("shown", card.get("rank", "E")))
	if ResourceLoader.exists(GateUI.DIR + "gate_card_%s.png" % rk):   # the pack's plate: header strip in the rank's colour, parchment under it
		var hh := 70.0 + (L.size() - 1) * 22.0 + 40.0
		var top: float = minf(y0, V.y - hh - 110.0)
		h.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		h.draw_style_box(_card_style(rk, a), Rect2(V.x / 2 - w / 2, top, w, hh))
		var hc := Color(1, 1, 1, a)
		h._txt(Vector2(V.x / 2, top + 45.0), L[0][0], 19, hc, HORIZONTAL_ALIGNMENT_CENTER, 0)
		for i in range(1, L.size()):
			var ink := Color(L[i][1]); ink.a = a   # light ink: the plate under the header is dark leather
			h._txt(Vector2(V.x / 2, top + 70.0 + i * 22.0), L[i][0], 15, ink, HORIZONTAL_ALIGNMENT_CENTER, 0)
		return
	var cr := Rect2(V.x / 2 - w / 2, y0, w, 22.0 + L.size() * 24.0)
	UIKit.panel(h, cr, "plate", false, a * float(UIKit.C().get("plate_alpha", 0.85)))   # the game's smoky plate (task #30)
	h.draw_rect(cr.grow(-3.0), Color(Color(L[0][1]), 0.45 * a), false, 1.0)   # a thin line in the rank's colour
	for i in L.size():
		var c: Color = L[i][1]; c.a = a
		h._txt(Vector2(V.x / 2, y0 + 28.0 + i * 24.0), L[i][0], 19 if i == 0 else 16, c, HORIZONTAL_ALIGNMENT_CENTER, 0)


var _styles := {}
func _card_style(rk: String, a: float) -> StyleBoxTexture:
	if not _styles.has(rk): _styles[rk] = GateUI.card_style(rk)
	var st: StyleBoxTexture = _styles[rk]
	st.modulate_color = Color(1, 1, 1, a)
	return st


## the masters still standing behind this gate, in hall order (two in a combined gate): the HUD draws a bar for each
func masters() -> Array:
	return g.enemies.filter(func(e): return e.has_meta("gboss") and e.hp > 0.0)


## the master's health marks: where its next phases begin (0..1 along its bar), for the HUD's boss bar
func phase_marks() -> Array:
	if inside.is_empty() or g.guard == null or not is_instance_valid(g.guard) or not g.guard.has_meta("gboss"): return []
	return foes().get("by_rank", {}).get(inside.rank, {}).get("phases", [])


## the Journal's Gates page: your Hunter rank, the tally, the last clear, and every gate standing or broken
func draw_list(b, x: float, y: float, R: Rect2, clip: Rect2) -> float:
	var G := S(); var y0 := y; var p = g.player
	var vis := func(yy: float) -> bool: return yy > clip.position.y and yy < clip.end.y - 20
	if vis.call(y): b._txt(Vector2(x, y + 10), "Gates  ·  Hunter rank (Guild rank): %s" % Quests.GR[g.quests.rank()], 18, Color("#f6cf4e"))
	y += 30
	var F: Dictionary = G.get("firsts", {})
	var fr: Array = RANKS.filter(func(r): return r in F.get("rank", []))
	if vis.call(y): b._txt(Vector2(x, y + 8), "Gates cleared: %d   ·   Breaks quelled: %d   ·   Ranks cleared: %s   ·   Themes cleared: %d of %d" % [int(G.get("cleared", 0)),
		int(G.get("quelled", 0)), " ".join(fr) if not fr.is_empty() else "none yet", F.get("theme", []).size(), TH.get("themes", []).size()], 14, Color("#e8dcc0"))
	y += 30
	var LS = G.get("last")
	if LS is Dictionary and LS.has("rank"):
		if vis.call(y): b._txt(Vector2(x, y + 8), "The last gate cleared (by %s)" % str(LS.get("by", "you")), 15, Color("#e8c070"))
		y += 22
		var live: bool = is_same(card, inside) and not inside.is_empty() and inside.get("state", "") == "cleared"
		var T: Dictionary = stats(inside) if live else LS.get("stats", {})
		for l in card_lines(LS, T, int(LS.get("rooms", 0)), inside.get("been", []).size() if live else int(LS.get("been", 0))):
			if vis.call(y): b._txt(Vector2(x + 14, y + 8), l[0], 14, l[1])
			y += 20
		y += 10
	var rows: Array = G.list.filter(func(q): return q.state in ["open", "inside", "broken"])
	rows.sort_custom(func(a, c): return Vector2(a.x - p.x, a.z - p.z).length() < Vector2(c.x - p.x, c.z - p.z).length())
	if vis.call(y): b._txt(Vector2(x, y + 8), "Gates standing now: %d" % rows.size() if not rows.is_empty() else "No gates stand open right now. They tear open in the wild as you travel.", 15, Color("#e8c070"))
	y += 26
	for q in rows:
		if vis.call(y + 10):
			var broken: bool = q.state == "broken"
			var col := Color("#ff6a5a") if broken else Color(rank_info(q.shown).get("colour", "#ffffff"))
			if ResourceLoader.exists(GateUI.DIR + "gate_row.png"):
				if not _styles.has("row"): _styles["row"] = GateUI.row_style(false); _styles["row_on"] = GateUI.row_style(true)
				b.draw_style_box(_styles["row_on" if (q.state == "inside") else "row"], Rect2(x - 46, y - 2, R.size.x - 14, 40))
				b.draw_texture(GateUI.pip("red" if (q.red or broken) else str(q.shown)), Vector2(x - 30, y + 4))
			else:
				b.draw_rect(Rect2(x, y, R.size.x - 60, 36), Color(col, 0.10))
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			var where := ("%d paces %s" % [roundi(d), compass(q.x - p.x, q.z - p.z)]) if g.in_wild and not g.in_cave else "out in the wild"
			if q.state == "inside" and not inside.is_empty() and inside.id == q.id: where = "you are inside it"
			b._txt(Vector2(x + 10, y + 16), ("Rank %s BREAK" % q.rank) if broken else ("Rank %s Gate%s" % [q.shown, "  (red)" if q.red else ""]), 15, col)
			b._txt(Vector2(x + 170, y + 16), "%s  ·  monster level about %d" % [theme_name(q), int(q.lv)], 14, Color("#e8dcc0"))
			b._txt(Vector2(x + 10, y + 32), ("%d of its monsters still loose" % int(q.get("brk_left", 0))) if broken else ("closes in %d min%s" % [minutes_left(q), "  ·  WARNING: far above your rank" if warn(q) else ""]), 12, Color("#ff9a7a") if broken or warn(q) else Color("#a8a2b4"))
			b._txt(Vector2(x + 520, y + 24), where, 13, Color("#c9c4d4"))
		y += 40
	return y - y0
