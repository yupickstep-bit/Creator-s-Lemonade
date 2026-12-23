extends Node
## Attacks that are more than a blow at arm's length (scripts/strike_kinds.gd): shots, charges, breath, what comes through the
## ground. Each one is seen first, hurts whoever stands still, only when its moment comes, misses whoever steps out of it in
## time, never goes through a wall, and leaves nothing behind when it is broken off. Run: -- --strikekindstest
var g
var p
var fails := 0
const DT := 1.0 / 60.0
const MID := Vector2(22, 22)   # the middle of an open hall 40 m wide, a wall 8 m east of it
const ROWS := {
	"shot": {"kind": "shot", "bolt": "fire", "windup": 0.6, "far": 5.0},
	"volley": {"kind": "shot", "bolt": "tx:dagger", "n": 3, "gap": 0.25, "windup": 0.6, "far": 5.0, "times": 3},
	"fan": {"kind": "shot", "bolt": "frost", "n": 3, "fan": 50, "windup": 0.6, "far": 5.0},
	"lob": {"kind": "lob", "bolt": "tx:rock", "windup": 0.7, "far": 6.0},
	"charge": {"kind": "charge", "windup": 0.8, "far": 6.0},
	"dive": {"kind": "dive", "windup": 0.8, "far": 5.0, "body": "bat"},
	"burrow": {"kind": "burrow", "windup": 0.5, "far": 6.0, "body": "worm"},
	"fire under you": {"kind": "zone", "what": "fire", "you": 1, "windup": 0.9, "far": 4.0, "times": 9},
	"beam": {"kind": "beam", "windup": 1.0, "far": 6.0},
	"sweep": {"kind": "beam", "windup": 1.0, "far": 5.0, "sweep": 70, "active": 0.7},
	"breath": {"kind": "breath", "windup": 0.8, "far": 3.0, "times": 9},
	"wave": {"kind": "wave", "windup": 0.8, "far": 4.5},
	"ring": {"kind": "ring", "windup": 0.9, "far": 3.0},
	"spikes": {"kind": "spikes", "windup": 0.9, "far": 4.0},
	"three rows": {"kind": "spikes", "pat": "fan", "windup": 0.9, "far": 4.0},
	"under you": {"kind": "spikes", "pat": "under", "n": 3, "gap": 0.6, "windup": 0.7, "far": 5.0, "times": 3},
	"falling": {"kind": "spikes", "pat": "under", "drop": "meteor", "n": 2, "gap": 0.8, "fuse": 0.9, "R": 1.2, "windup": 0.7, "far": 5.0, "times": 2}}


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func clear_foes() -> void:
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	for h in g.hazards.duplicate(): h.mesh.queue_free(); g.hazards.erase(h)
	for q in g.eshots.duplicate(): q.mesh.queue_free(); g.eshots.erase(q)
	g.strikes.kinds.clear(); g.strikes.force = ""
	p.x = MID.x; p.z = MID.y; p.yaw = 0.0; p.inv = 0.0; p.dash_t = -1.0; p.roll_t = -1.0; p.drink_t = 0.0; p.jy = 0.0
	p.max_hp = 1e6; p.hp = 1e6
	g.strikes.pv = Vector2.ZERO; g.strikes._lp = Vector2.INF
	g.feel.dodge_cd = 99.0


func row(nm: String) -> Dictionary: return {"name": nm, "range": [0.0, 12.0], "recovery": 0.8, "damage": 1.0, "poise": 20, "weight": 1.0}.merged(ROWS[nm], true)


## a monster dist metres before you (or at a spot), turned to you, that has only this one attack
func foe(q: Dictionary, at := Vector2.INF):
	var body := str(q.get("body", "knight"))
	var L: Array = DB.MONS.filter(func(x): return x.get("body", "") == body and not x.get("boss", false) and not x.get("elder", false))
	var c := at if at != Vector2.INF else Vector2(p.x, p.z - float(q.far))
	var e = g.spawn(L[0], c.x, c.y)
	e.x = c.x; e.z = c.y; e.dormant = false; e.yaw = atan2(p.x - e.x, p.z - e.z); e.yaw_v = 0.0; e.no_token = false
	e.max_hp = 1e5; e.hp = 1e5; e.sk_on = 1; e.sk_row = {"attacks": [q], "turn": 3.5}; e.pz_max = 45.0; e.pz = 45.0
	e.aggro = true; g.mind.sense(e, 0.0, float(q.far), true); e.cd = 99.0
	return e


func step() -> void:
	g.time += DT
	p.inv = maxf(0.0, p.inv - DT); p.dash_t -= DT
	g.strikes._ask_t = 9.0   # (or it would give them their own tables back)
	g.strikes.tick(DT); g.mind.tick(DT)
	for e in g.enemies.duplicate(): e.tick(DT, g)
	g._tick_eshots(DT); g._tick_hazards(DT); g.kit.tick(DT)


## one such attack from its beginning, for so long. meddle(t, e) each step. When you were hurt, when its moment came, how near it came
func run(e, q: Dictionary, secs: float, meddle := Callable()) -> Dictionary:
	var R := {"at": [], "T": 0.0, "near": 99.0, "far": 0.0, "begun": g.strikes.begin(e, q)}
	R.T = e.sk_T; e.cd = 99.0
	var t := 0.0; var x0 := Vector2(e.x, e.z)
	while t < secs:
		if meddle.is_valid(): meddle.call(t, e)
		var h0: float = p.hp
		step(); t += DT
		if is_instance_valid(e):
			e.cd = 99.0
			if e.sk_ph == 1: R.T = maxf(R.T, e.sk_T)
			R.near = minf(R.near, Vector2(e.x - p.x, e.z - p.z).length()); R.far = maxf(R.far, Vector2(e.x, e.z).distance_to(x0))
		if p.hp < h0 - 0.0001:
			R.at.append(t)
			if OS.has_environment("KN_LOG"): print("   hurt at %.2f: phase %d, %.2f of %.2f, wst %s, shots %d, marks %d, live %s" % [t, e.sk_ph, e.sk_t, e.sk_T, e.wst, g.eshots.size(), g.hazards.size(), g.strikes.kinds.live.map(func(x): return x.k)])
	return R


## what is still there of any attack: its own things, what goes on by itself, marks that wait for a blow
func left() -> Array:
	var K = g.strikes.kinds; var L: Array = []
	if not K.own.is_empty(): L.append("own %s" % [K.own.values()])
	if not K.live.is_empty(): L.append("live %s" % [K.live.map(func(x): return x.k)])
	for n in K.get_children(): if not n.is_queued_for_deletion(): L.append("a node")
	var held: Array = g.kit._marks.map(func(m): return m.n)
	for h in g.hazards: held.append(h.mesh)
	for n in g.kit.get_children():
		if n is MeshInstance3D and n.has_meta("stay") and not n.is_queued_for_deletion() and not n in held: L.append("a mark")
	return L


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	for i in 2: await get_tree().process_frame
	p = g.player
	if g.talk_ui: g.talk_ui.no_intros = true
	g.leave_town(3)
	for i in 3: await get_tree().process_frame
	g.set_process(false); g.set_physics_process(false)
	var wall: Array = []
	for z in range(12, 34): wall.append(Vector2i(30, z))
	g.dun.custom(44, Rect2i(2, 2, 40, 40), wall, Vector2i(41, 41))
	clear_foes()
	seed(7)
	var only := OS.get_environment("KN_ONLY")   # names, or "" for all
	for nm in ROWS: if only == "" or nm in only.split(","): each(nm)
	into_a_wall(); called(); blinked(); lying(); orphans(); jumped(); follow_up(); held()
	print("STRIKEKINDSTEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)


func each(nm: String) -> void:
	var q := row(nm)
	# whoever stands still is hurt, when its moment has come and not before, as often as it should
	clear_foes()
	var R := run(foe(q), q, 5.0)
	check(R.at.size() >= 1 and R.at.size() <= int(q.get("times", 1)), "%s: finds whoever stands still (%d times)" % [nm, R.at.size()])
	if not R.at.is_empty(): check(R.at[0] > R.T - 0.03 and R.T >= 0.5, "... after a wind-up you see: %.2f s, the blow at %.2f" % [R.T, R.at[0]])
	for i in range(1, R.at.size()): if R.at[i] - R.at[i - 1] < 0.24: check(false, "... never twice in a breath (%.2f s)" % (R.at[i] - R.at[i - 1]))
	check(left().is_empty() or nm == "fire under you", "... and it is gone after that %s" % [left()])
	# whoever walks (or runs, from a cone and a sweep) from the moment its line is set is not
	clear_foes()
	var fast: float = 4.96 if nm in ["breath", "sweep", "burrow"] else 3.2
	var e = foe(q); var side := [1.0]
	var from := [99.0]
	R = run(e, q, 5.0, func(t, ee):
		if ee.sk_ph == 2: from[0] = minf(from[0], t)
		if t < from[0] or t > from[0] + 2.4: return
		if nm == "sweep" and g.strikes.kinds.own.has(ee.get_instance_id()): side[0] = signf(g.strikes.kinds.own[ee.get_instance_id()].get("side", 1.0))
		var r := Vector2(p.x - ee.x, p.z - ee.z)
		if nm in ["ring"]: p.jy = 0.6
		elif nm in ["breath", "sweep"] and r.length() > 0.5: r = r.rotated(side[0] * fast * DT / r.length()); p.x = ee.x + r.x; p.z = ee.z + r.y   # round it
		elif nm != "three rows" or p.x < MID.x + 1.0: p.x += fast * DT)   # (between two of the rows)
	check(R.at.is_empty(), "... and misses whoever is out of its way in time %s" % [R.at])
	# behind a wall
	clear_foes()
	p.x = 31.9; p.z = 22.0; p.yaw = PI / 2.0
	e = foe(q, Vector2(28.4, 22.0))
	R = run(e, q, 5.0)
	check(R.at.is_empty() and e.x < 30.0, "... never through a wall")
	# broken off
	clear_foes()
	e = foe(q)
	R = run(e, q, 4.0, func(t, ee): if t > 0.4 and t < 0.42: g.feel.stagger(ee, 1.0))
	check(R.at.is_empty() and left().is_empty() and not e.under and not e.sk_run, "... staggered while it draws back: nothing comes, nothing is left %s" % [left()])


func into_a_wall() -> void:
	clear_foes()
	var q := row("charge"); p.x = 27.0; p.yaw = PI / 2.0
	var e = foe(q, Vector2(22.0, 22.0)); var stag := [0.0]
	run(e, q, 4.0, func(_t, ee):
		if ee.sk_ph == 2: p.z = 25.0   # you step aside, it can't stop
		stag[0] = maxf(stag[0], ee.stag))
	check(stag[0] > 0.8 and e.x < 30.0 and e.x > 28.0, "a charge into the wall leaves it reeling (%.1f s, at %.1f)" % [stag[0], e.x])


func called() -> void:
	clear_foes()
	var q := {"name": "call", "kind": "call", "body": "skull", "n": 3, "windup": 0.8, "recovery": 0.8, "range": [0, 9], "far": 5.0, "damage": 1.0}
	q.erase("far"); q["gather"] = 0.6
	var e = foe(q.merged({"far": 5.0})); var under := [0]
	run(e, q, 1.0, func(_t, _e): under[0] = maxi(under[0], g.enemies.filter(func(o): return o.under).size()))
	check(g.enemies.size() == 4 and under[0] == 3, "three answer a call, out of the ground (%d there, %d under it)" % [g.enemies.size() - 1, under[0]])
	for i in 240: step()
	check(g.enemies.all(func(o): return not o.under and not g.dun.is_wall(o.x, o.z)) and g.strikes.kinds.live.is_empty(), "... and stand there a little later")


func blinked() -> void:
	clear_foes()
	for i in 6:
		clear_foes()
		var q := {"name": "blink", "kind": "blink", "windup": 0.5, "recovery": 0.5, "range": [0, 9], "damage": 0.0}
		var e = foe(q.merged({"far": 6.0}))
		run(e, q, 1.6)
		var d := Vector2(e.x - p.x, e.z - p.z).length()
		if not (d < 3.2 and d > 1.0 and not e.under and e.sink < 0.1 and not g.dun.is_wall(e.x, e.z) and left().is_empty()): check(false, "a blink ends near you, seen, on open ground (%.1f m, %s)" % [d, left()]); return
	check(true, "a blink ends near you, seen, on open ground")


## what it leaves lying: a pool where a shot lands, a mine you walk onto, a web that only holds you
func lying() -> void:
	clear_foes()
	var q := row("shot").merged({"land": {"what": "pool", "R": 0.9, "life": 2.0, "damage": 0.4}}, true)
	var e = foe(q)
	run(e, q, 1.2, func(_t, ee): if ee.sk_ph >= 2: p.x = MID.x + 4.0)
	var n := 0; for i in 90: step(); n = maxi(n, g.hazards.size())
	check(n <= 1, "a shot leaves at most one pool (%d)" % n)
	clear_foes()
	q = {"name": "mine", "kind": "zone", "what": "mine", "R": 0.5, "life": 20.0, "windup": 0.6, "recovery": 0.5, "range": [0, 9], "damage": 1.5}
	e = foe(q.merged({"far": 4.0}))
	run(e, q, 2.0)
	check(g.hazards.size() == 1 and e.mines == 1, "a mine lies where it stood")
	if g.hazards.size() == 1: p.x = g.hazards[0].x; p.z = g.hazards[0].z
	var h0: float = p.hp; step()
	check(p.hp == h0, "... stepping on it clicks first")
	for i in 40: step()
	check(p.hp < h0 and e.mines == 0 and g.hazards.is_empty(), "... then it goes off (%d left)" % g.hazards.size())
	clear_foes()
	q = {"name": "web", "kind": "zone", "what": "web", "you": 1, "R": 1.2, "life": 3.0, "windup": 0.8, "recovery": 0.5, "range": [0, 9], "damage": 0.0}
	e = foe(q.merged({"far": 4.0}))
	h0 = p.hp; run(e, q, 1.4)
	check(p.hp == h0 and p.slow_t > 0.2, "a web under you holds you and doesn't hurt")
	p.slow_t = 0.0


## shots still in the air when their thrower is gone
func orphans() -> void:
	for nm in ["shot", "lob", "volley", "wave", "under you"]:
		clear_foes()
		var q := row(nm); var e = foe(q)
		var t := 0.0
		g.strikes.begin(e, q)
		while t < 5.0:
			step(); t += DT
			if is_instance_valid(e) and e.sk_let and e.sk_t > e.sk_T + 0.05 and e in g.enemies: e.hp = 0.0; g.enemies.erase(e); e.queue_free(); await get_tree().process_frame
		check(left().is_empty() and g.eshots.is_empty(), "%s: its thrower falls, the rest comes to its end %s" % [nm, left()])


func jumped() -> void:
	for nm in ["wave", "ring", "spikes", "lob"]:
		clear_foes()
		var q := row(nm); p.jy = 0.6
		var R := run(foe(q), q, 5.0, func(_t, _e): p.jy = 0.6 if nm != "lob" else 0.0)
		check(R.at.is_empty() == (nm != "lob"), "%s: %s" % [nm, "you can jump over it" if nm != "lob" else "it finds you where you stand"])


## a combination goes on after one of these
func follow_up() -> void:
	clear_foes()
	var q := {"name": "blink", "kind": "blink", "windup": 0.5, "recovery": 0.9, "range": [0, 9], "damage": 0.0, "next": [["cut", 1.0]]}
	var cut := {"name": "cut", "range": [0, 9], "windup": 0.5, "active": 0.12, "recovery": 0.6, "damage": 1.0, "poise": 20, "weight": 0, "clip": "fight/swipe_r", "reach": 2.2, "arc": 70, "lunge": 1.5, "end": 1.1}
	var e = foe(q.merged({"far": 6.0})); e.sk_row = {"attacks": [q, cut], "turn": 3.5}
	var R := run(e, q, 3.0)
	check(R.at.size() == 1 and R.at[0] > 1.0, "out of a blink it cuts (%s)" % [R.at])


## three great shots a third of a second apart: whatever one monster lands within tune.half's time takes no more than its share
func held() -> void:
	clear_foes(); p.max_hp = 1000.0; p.hp = 1000.0
	var q := row("volley").merged({"gap": 0.32}, true); var e = foe(q); e.dmg = 1e6
	var hp: Array = []; var most := 0.0
	run(e, q, 4.0, func(_t, _e): hp.append(p.hp))
	for i in hp.size(): most = maxf(most, hp[i] - hp[mini(i + int(0.5 / DT) - 1, hp.size() - 1)])
	check(most > 250.0 and most <= 401.0, "a volley of great shots takes %.0f of 1000 within half a second, never more than two fifths" % most)
