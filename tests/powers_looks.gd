extends Node
## How the powers look (scripts/power_looks.gd), a part of --powerstest (PW=looks): every timed power begins and ends and leaves
## nothing, at each quality; every active power draws and is gone; a giant's eye rises and comes back; your hands burn as brightly as
## P.glow() says; every sound named exists; and what the first use of each costs. Pictures: tests/powershots.gd
var t
var g
var P: Powers
var X          # the looks
var was := 0   # how many nodes hung in its box before


func run(test) -> void:
	t = test; g = t.g; P = t.P; X = P.looks
	t.check(X != null, "power_looks.gd is there")
	if X == null: return
	sounds(); g.kit.clear()   # (what the parts before drew)
	var q0 := str(Settings.S.get("quality", "full"))
	for q in ["potato", "light", "full", "high"]:
		Settings.S["quality"] = q; Settings.apply(g)
		await lasting(q)
		await moment(q)
	Settings.S["quality"] = q0; Settings.apply(g)
	giant(); await glow()
	await cost()


## what is still drawn: everything the looks and the effects kit are still at work on
func left() -> String:
	var K: AttackFx = X.kit(); var A := []
	if not X._on.is_empty(): A.append("still on: %s" % str(X._on.keys()))
	if not X._bits.is_empty(): A.append("%d bits" % X._bits.size())
	for w in ["_live", "_trails", "_breath", "_marks", "_lights", "_airs", "_spikes", "_wait"]: if not K.get(w).is_empty(): A.append("%d %s" % [K.get(w).size(), w])
	var n: int = X._box.get_child_count() - (1 if X._lamp != null else 0)
	if n > 0: A.append("%d nodes" % n)
	return ", ".join(A)


func clean() -> String:
	P.moves.clear(); X.clear(); g.kit.clear()
	await get_tree().process_frame
	return left()


## each power that lasts: there while it runs, up again after you changed place, gone when it is over
func lasting(q: String) -> void:
	var bad := []
	for id in Powers.IDS.filter(func(i): return Powers.R[i].ty == "a" and Powers.R[i].get("do", []).any(func(d): return d.k in ["on", "veil"])):
		t.fresh(); t.wear([id]); t.foe(3.0)
		if not P.use(0): bad.append(id + " could not be used"); continue
		t.step(0.5)
		if not X._on.has(id) or X._on[id].k < 0.9: bad.append(id + " doesn't show"); continue
		if P.on.has(id):
			P.on_clear(); g.kit.clear(); await get_tree().process_frame   # (as Game._clear does)
			if left() != "": bad.append("%s leaves %s when you change place" % [id, left()])
			t.step(0.1)
			if not X._on.has(id): bad.append(id + " is not put up again")
			P.on[id].t = P.clock + 0.1
		else: g.spec.veil = g.spec.clock - 0.1
		t.step(1.0)
		if X._on.has(id): bad.append(id + " goes on when it is over")
		if g.view_model.transform != Transform3D.IDENTITY or X.rise != 0.0 or absf(g.env.adjustment_saturation - 1.0) > 0.001: bad.append(id + " leaves you or the world changed")
		var l: String = await clean()
		if l != "": bad.append("%s leaves %s" % [id, l])
	t.check(bad.is_empty(), "%s: each power that lasts shows, goes on after a change of place, ends and leaves nothing %s" % [q, str(bad)])


## every other active power: something is drawn, little on Low, and nothing of it stays
func moment(q: String) -> void:
	var bad := []; var many := ["", 0]
	for id in Powers.IDS.filter(func(i): return Powers.R[i].ty == "a" and not Powers.R[i].get("do", []).any(func(d): return d.k in ["on", "veil", "summon", "wild"])):
		t.fresh(); t.wear([id]); t.foe(1.4); t.foe(4.0, 0.8)
		t.step(0.4)
		var K: AttackFx = X.kit()
		if not P.use(0): bad.append(id + " could not be used"); continue
		var most := 0
		for i in 8: t.step(0.1); most = maxi(most, K._live.size() + X._bits.size() + K._spikes.size() + K._breath.size() + g.pshots.size())
		if most == 0: bad.append(id + " draws nothing")
		if most > many[1]: many = [id, most]
		P.on_clear(); g.kit.clear(); await get_tree().process_frame
		if left() != "": bad.append("%s leaves %s when you change place in the middle of it" % [id, left()])
		P.cd.clear(); P.use(0)
		t.step(4.8); t.no_foes()
		var l: String = await clean()
		if l != "": bad.append("%s leaves %s" % [id, l])
	t.check(bad.is_empty(), "%s: each active power draws something and leaves nothing %s" % [q, str(bad)])
	t.check(q != "potato" or many[1] <= 24, "%s: at most %d things drawn at once (%s)" % [q, many[1], many[0]])


func giant() -> void:
	t.fresh(); t.wear(["giant_form"]); P.use(0); t.step(1.5)
	var eye := Powers.tn("giant_eye", 0.42)
	g.player.tick(t.DT, g)
	t.check(absf(X.rise - eye) < 0.01 and absf(g.player.position.y - Player.EYE - eye) < 0.05, "a giant's eye stands %.2f m higher, and so does the camera" % X.rise)
	var roof := [g.dun.roofed, g.dun.WH]
	g.dun.roofed = true; g.dun.WH = 1.75; t.step(0.2)
	t.check(Player.EYE + X.rise < 1.75 - 0.15 and X.rise > 0.05, "never through a ceiling: %.2f m under a low one" % X.rise)
	g.dun.roofed = roof[0]; g.dun.WH = roof[1]
	P.on.giant_form.t = P.clock; t.step(1.5)
	t.check(X.rise == 0.0, "and comes down again")


func glow() -> void:
	t.fresh(); t.step(1.0)
	t.check(X._k == 0.0, "no powers, no glow")
	var L := []
	for id in ["stonebreaker", "second_fist", "golden_fist", "titans_might"]:
		if Powers.R.has(id): L.append(id)
	var last := 0.0; var ok := true; var said := []
	for i in L.size():
		t.wear(L.slice(0, i + 1)); t.step(1.0)
		said.append("%.2f" % X._k); ok = ok and absf(X._k - maxf(P.glow(), 0.16)) < 0.02 and X._k >= last; last = X._k
	t.check(ok, "your hands burn as P.glow() says, and more with each power: %s" % str(said))


func sounds() -> void:
	var L := {}
	for id in Powers.IDS: for d in Powers.R[id].get("do", []): if d.has("snd"): L[d.snd] = id
	for id in X.L.timed: if X.L.timed[id].has("off"): L[X.L.timed[id].off[0]] = id
	for id in X.L.plays: if X.L.plays[id] is Dictionary and X.L.plays[id].has("snd"): L[X.L.plays[id].snd[0]] = id
	var re := RegEx.create_from_string("(?:_snd\\(\\[|sound\\()\"(\\w+)\"")
	for f in ["power_looks", "power_moves"]: for m in re.search_all(FileAccess.get_file_as_string("res://scripts/%s.gd" % f)): L[m.get_string(1)] = f
	var none := L.keys().filter(func(s): return not SoundBank.has("fight", s))
	t.check(none.is_empty() and L.size() > 15, "all %d sounds the powers name exist %s" % [L.size(), str(none)])


## what this thread has worked so far, in µs: the waits on a busy machine don't count (where the system doesn't tell, the clock)
static func us() -> int:
	var f := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	return int(f.get_line().get_slice(" ", 0)) / 1000 if f != null else Time.get_ticks_usec()


## what the first use costs against the second
func cost() -> void:
	var said := []; var dear := []
	for id in Powers.IDS.filter(func(i): return Powers.R[i].ty == "a"):
		t.fresh(); t.wear([id]); t.foe(1.6); t.foe(3.5, 0.7); t.step(1.5)
		var a := []
		for n in 2:
			P.cd.clear(); var t0 := us(); var used: bool = P.use(0); var most := us() - t0
			for i in 60: t0 = us(); P.tick(t.DT); most = maxi(most, us() - t0)
			a.append(most / 1000.0 if used else -1.0)
			t.step(1.0)
		said.append("%s %.1f/%.1f" % [id, a[0], a[1]])
		if a[0] > 12.0: dear.append(id)
		P.moves.clear(); X.clear(); await get_tree().process_frame
	print("first/second use, the worst frame in ms: " + ", ".join(said))
	t.check(dear.is_empty(), "no first use takes more than 12 ms %s" % [dear])
