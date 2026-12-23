extends Node
## --powerstest's checks of what fights beside you (scripts/power_allies.gd): probe is what each of the four does at a rank, in
## numbers, fusion_ok the two fusions. The rest (they leave, nothing stays behind, no walls, bosses) is checked along the way.

var t        # the test (tests/powerstest.gd)
var A        # what fights beside you


func _now(test) -> void: t = test; A = t.P.allies


## shadow_twin: the share of your blow it adds. afterimage: how long a foe goes for the copy, in seconds. wolf_pack and
## stone_sentinels: what two foes lose to them, in blows of yours
func probe(test, id: String, r: int) -> float:
	_now(test); t.fresh(); t.wear([id], r)
	var out: float = call("_" + id, r)
	t.no_foes()
	return out


func _shadow_twin(r: int) -> float:
	var e = t.foe()
	t.P.use(0); t.step(0.6)
	var hp: float = e.hp; var d: float = t.blow(e); t.step(0.5)
	var more: float = (hp - e.hp - d) / d
	hp = e.hp; t.P.spark(e, 100.0); t.step(0.5)
	t.check(is_equal_approx(hp - e.hp, 100.0), "    a spark is never repeated")
	if r == 5:
		var s = A.mine[0]; var side: float = Vector2(s.x - t.p.x, s.z - t.p.z).dot(Vector2(cos(t.p.yaw), -sin(t.p.yaw)))
		t.check(absf(side) > 0.5, "    it stands beside you, not before your eyes (%.2f m to the side)" % side)
		var i := int(t.p.x); var j := int(t.p.z); t.p.x = i + 0.4   # (its side is the left one)
		t.g.dun.custom(44, Rect2i(2, 2, 40, 40), [Vector2i(i - 1, j - 1), Vector2i(i - 1, j), Vector2i(i - 1, j + 1)], Vector2i(41, 41)); t.step(1.5)
		var at := Vector2(s.x - t.p.x, s.z - t.p.z); var ahead: float = at.dot(Vector2(-sin(t.p.yaw), -cos(t.p.yaw)))
		t.check(at.length() > 0.55 and ahead < -0.4 and not t.g.dun.collide(s.x, s.z, 0.2), "    with a wall at your side it stands behind you (%.2f m), not in you" % -ahead)
		t.g.dun.custom(44, Rect2i(2, 2, 40, 40), [], Vector2i(41, 41))
		_leaves(12.0, "shadow_twin")
	return more


func _afterimage(r: int) -> float:
	var e = t.foe(3.0); var b = t.foe(3.0, 2.0, 1e8, 0.0, true); var far = t.foe(9.0); var calm = t.foe(2.0, -2.0)
	for f in [e, b, far]: f.aggro = true
	var at := Vector2(t.p.x, t.p.z)
	t.P.on_roll(); t.p.z += 4.0   # (you rolled away)
	var T := {e: 0.0, b: 0.0, far: 0.0, calm: 0.0}; var there := true
	for i in 240:
		t.step(t.DT)
		for f in T: if A.fools(f): T[f] += t.DT; there = there and A.copy_at() == at
	t.check(there and T[far] == 0.0 and T[calm] == 0.0, "    only foes that are after you and near go for it, and it stands where the roll began")
	t.check(absf(T[b] / T[e] - 0.5) < 0.06, "    a boss is fooled half as long (%.2f s)" % T[b])
	t.check(A.mine.is_empty(), "    then it is gone")
	if r == 5:
		t.no_foes(); t.p.x = at.x; t.p.z = at.y; e = t.foe(3.0); e.aggro = true; e.gear = "sword"   # (one that comes close)
		var hp: float = t.p.hp
		t.P.on_roll(); t.p.z += 5.0
		var d := INF   # (at its nearest: between its blows it steps back again)
		for i in 29: t.step(0.1, true); d = minf(d, Vector2(e.x, e.z).distance_to(at))
		t.check(d < 2.0 and t.p.hp == hp, "    a foe that is fooled goes to it and does not hurt you (%.1f m from it, %.1f from you)" % [d, Vector2(e.x - t.p.x, e.z - t.p.z).length()])
		_leaves(3.0, "afterimage"); e = null
	return T.values()[0]


func _wolf_pack(r: int) -> float: return _pack(r, "wolf_pack", 12.0, 3 if r == 1 else 6)
func _stone_sentinels(r: int) -> float: return _pack(r, "stone_sentinels", 10.0 if r == 1 else 20.0, 2)


func _pack(r: int, id: String, T: float, n: int) -> float:
	if r == 5: t.g.dun.custom(44, Rect2i(2, 2, 40, 40), [Vector2i(20, 19), Vector2i(24, 19), Vector2i(22, 17)], Vector2i(41, 41))
	var L := [t.foe(4.0, 1.2), t.foe(6.0, -2.0)]
	t.P.use(0); t.step(t.DT)
	t.check(A.mine.size() == n, "    %d of them come" % A.mine.size())
	var wall := false; var fooled := 0; var bites := 0; var between := 0; var blows := []; var was := []
	for a in A.mine: blows.append(0); was.append(0.0)
	for e in L: e.aggro = true
	for i in ceili((T + 1.5) / 0.1):
		t.step(0.1)
		for a in A.mine:
			wall = wall or t.g.dun.is_wall(a.x, a.z)
			if a.act > was[a.i]: blows[a.i] += 1
			was[a.i] = a.act
			if id != "wolf_pack" or a.act <= 0.0 or a.foe == null: continue
			var F := Vector2(a.foe.x, a.foe.z); bites += 1
			if absf((Vector2(t.p.x, t.p.z) - F).angle_to(Vector2(a.x, a.z) - F)) < 0.6: between += 1
		if L.any(func(e): return A.fools(e)): fooled += 1
	t.check(not wall, "    never in a wall")
	t.check(blows.min() > T / (6.0 if id == "stone_sentinels" else 2.5), "    each of them strikes, and goes on: %s blows" % [blows])
	t.check(A.mine.is_empty() and not t.P.on.has(id), "    and they leave when their time is over")
	if id == "stone_sentinels": t.check(fooled > 20, "    foes near them turn to them (%.1f s)" % (fooled * 0.1))
	else:
		t.check(fooled == 0, "    nobody is fooled by a wolf")
		t.check(bites > 20 and between < bites * 0.12, "    they bite from the sides and from behind, not between you and the foe (%d of %d)" % [between, bites])
	var out: float = t.lost(L) / t.base()
	if r == 5: _leaves(T, id); t.g.dun.custom(44, Rect2i(2, 2, 40, 40), [], Vector2i(41, 41))
	return out


## called again, and again: nothing new is built. You change place, or die: they are gone at once. Taken out of its slot: so are
## the bodies
func _leaves(T: float, id: String) -> void:
	var call_it := func():
		t.P.cd.clear()
		if id == "afterimage": t.P.on_roll()
		else: t.P.use(0)
		t.step(0.5)
	call_it.call()
	var kept: int = A.get_child_count()
	t.step(T + 1.5); call_it.call()
	t.check(A.get_child_count() == kept and kept > 0, "    called again, nothing new is built (%d)" % kept)
	t.P.on_clear()
	t.check(A.mine.is_empty() and not t.P.on.has(id) and A.get_children().all(func(n): return not n.visible), "    you change place: gone")
	call_it.call(); t.P.on_die()
	t.check(A.mine.is_empty() and not t.P.on.has(id), "    you die: gone")
	t.wear([]); t.step(1.2)
	t.check(A.get_children().all(func(n): return n.is_queued_for_deletion()), "    out of its slot, nothing of it is left")


func fusion_ok(test, f: String) -> bool:
	_now(test)
	var i: int = t.P.S().eq.find("shadow_twin")
	if f == "lingering_night": t.g.sky.tod = 0.75
	var e = t.foe()
	t.P.use(i); t.step(0.6)
	if f == "army_of_one":
		var S: Array = A.mine.filter(func(a): return a.who == "shadow")
		if S.size() != 2 or signf(S[0].x - t.p.x) == signf(S[1].x - t.p.x): return false
		var hp: float = e.hp; var d: float = t.blow(e); t.step(0.5)
		return absf((hp - e.hp - d) / d - 2.0) < 0.01   # (each strikes as hard as you at rank 5)
	t.step(22.0); var late: bool = A.mine.size() == 1
	t.step(2.0); if not A.mine.is_empty(): return false
	t.g.sky.tod = 0.25; t.P.cd.clear(); t.P.use(i); t.step(12.6)
	return late and A.mine.is_empty()
