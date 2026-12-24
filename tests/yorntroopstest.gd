extends Node
## The two crowns' soldiers near you (scripts/yorn/yorn_troops.gd): a garrison at its posts, blows that land when their clip does,
## a raid fought out without you, war bands and strongholds that change hands (by theirs, by yours, by beasts), a crown that is
## your enemy and forgives you, its hunters, the two who walk with you, whoever stands round a cocoon, the cap, and nothing left
## behind when you leave in the middle of it. Run: -- --yorntroopstest (YT=<parts> runs only those)
var g
var y: Yornlands
var t: YornTroops
var p
var Y: Dictionary
var W: Vector2   # the middle of Cinderwatch, an outpost
var fails := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## a level gained in the middle of it would give you an ordinary body again, and a dozen beasts would kill it
func _process(_dt: float) -> void: whole()
func whole() -> void:
	if p != null and p.max_hp < 1e9: p.max_hp = 1e9; p.hp = 1e9


## the game goes on for so many seconds, a twentieth at a time, or until something is so (then true)
func run(secs: float, until := Callable()) -> bool:
	for i in ceili(secs / 0.05):
		if until.is_valid() and until.call(): return true
		whole(); g._process(0.05)
		if i % 16 == 15: await get_tree().process_frame
	return until.is_valid() and until.call()


## a new day at Cinderwatch: its garrison at its posts, nobody else about, nothing on its way. You stand at `at`
func fresh(own: String, at: Vector2, gar := 100.0) -> void:
	nobody()
	Y.c.clear(); Y.b = null; YornWar.beast_live = false; Y.sworn = ""; Y.st = {"varrowmark": 0, "saelith": 0}
	Y.last = Time.get_unix_time_from_system() + 9000.0
	Y.o.thal.own = own; Y.o.thal.gar = gar; Y.o.thal.dmg = 0.0; Y.o.thal.until = 0
	if y.holds.built.has("thal"): y.holds.unbuild("thal")
	t.clear(); hush()
	p.x = at.x; p.z = at.y; p.jy = 0.0; p.swing = 0.0; p.max_hp = 1e9; p.hp = 1e9; look_at_(W)
	g.wild.stream(at.x, at.y, true)
	await frames(8)
	hush()
	await run(3.0, func(): return y.holds.built.has("thal") and t.units.all(func(u): return u.node != null))
	await frames(2)


func nobody() -> void:
	for e in g.enemies.duplicate(): g.strikes.stop(e); g.enemies.erase(e); e.queue_free()


## nothing comes by itself: what a part of this test wants it sends for
func hush() -> void:
	g.wild_spawn_t = 1e9; g.shattered.T.raid = 1e9; g.shattered.T.lev = 1e9; t._band_t = 1e9; t._hunt_t = 1e9; t._esc_t = 1e9; g.realm_t = 1e9


func look_at_(q: Vector2) -> void: p.yaw = atan2(p.x - q.x, p.z - q.y); p.pitch = 0.0


func at(u) -> Vector2: return Vector2(u.x, u.z)
func you() -> Vector2: return Vector2(p.x, p.z)
func men(job: String) -> Array: return t.units.filter(func(u): return u.job == job)
func foes(k := "ysol") -> Array: return g.enemies.filter(func(e): return is_instance_valid(e) and e.has_meta(k) and e.hp > 0.0)
## a band on its way: asked for again while there is no way out of your sight just now, as the game does by its clock
func sent() -> bool: return range(10).any(func(_i): return t.band("thal"))
func told(s: String) -> bool: return g.msgs.any(func(m): return s in str(m.t))


## open ground out of the stronghold, from r0 to r1 off its middle
func off(r0: float, r1: float) -> Vector2:
	var q = null
	while q == null: q = g.shattered.spot(W.x, W.y, r0, r1, true)
	return q


func beast(q: Vector2, body: String, after := true):
	var e = g.shattered.native(q.x, q.y, Wild.level_at(q.x, q.y), [body]); e.aggro = after
	return e


## your sword finds it
func strike(e) -> void: g.feel.src_player = true; g.hit(e, 10.0, p.weapons[0]); g.feel.src_player = false


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5); g.new_game(5)
	var dice := int(OS.get_environment("YS")) if OS.has_environment("YS") else 4711   # (YS=<n>: other dice)
	seed(dice); YornWar.rng.seed = dice
	y = g.yorn; t = y.troops; p = g.player; Y = y.war(); W = YornWar.at("thal")
	p.max_hp = 1e9; p.hp = 1e9
	g.enter_wild(W + Vector2(0, 12)); y.clock()
	await frames(8)
	var only := OS.get_environment("YT").split(",", false)
	for k in ["garrison", "ride", "blow", "beast", "raid", "back", "overrun", "band", "yours", "hostile", "hunt", "escort", "claim", "leave", "cost", "quit"]:
		if only.is_empty() or k in only:
			var t0 := Time.get_ticks_msec()
			await call("_" + k)
			print("  (%s: %.1f s)" % [k, (Time.get_ticks_msec() - t0) / 1000.0])
	Saves.delete_slot(5)
	print("YORNTROOPSTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


# ---------------------------------------------------------------- the garrison

func _garrison() -> void:
	for own in ["varrowmark", "saelith"]:
		await fresh(own, W + Vector2(0, 14))
		var L: Array = t.units
		check(L.size() == 6 and L.all(func(u): return u.job == "post" and u.hold == "thal" and u.side == own), "%s: six soldiers at Cinderwatch (%d)" % [own, L.size()])
		check(L.all(func(u): return u.node is Folk and u.node.model != null and u.node.is_visible_in_tree()), "each with a real body")
		check(L.all(func(u): return armed(u.node.model)), "and his weapon in his hand")
		var G := YornHolds.guards("thal")
		check(range(6).all(func(i): return L.any(func(u): return u.post == i and at(u).distance_to(G[i]) < 0.8)), "each at a post of his own")
		var K := {}; var F := {}
		for u in L: K[u.kind] = int(K.get(u.kind, 0)) + 1; F[u.look] = true
		check(K.size() == 2 and K.keys().all(func(k): return k in (["shield", "hammer"] if own == "varrowmark" else ["lancer", "bow"])) and F.size() >= 4, "%s, no two in the same clothes side by side %s" % [K, F.keys()])
		check(t.marks().size() == 6 and y.mini_marks().size() >= 6, "the small map shows them")
	# he keeps out of your swing, and not only because you look at him
	var u: Dictionary = t.units[0]; var q := at(u) + (W - at(u)).normalized() * 1.7
	p.x = q.x; p.z = q.y; look_at_(at(u)); await run(1.0)
	check(g.tactics.in_aim(at(u)), "a guard you look at stays where he is")
	for i in 40: p.swing = 0.3; g._process(0.05)
	check(not g.tactics.in_aim(at(u)) and u.hp == u.max, "swing, and he steps out of the way of it")
	p.swing = 0.0
	# half as many on the lower qualities
	t.gather(7, W.x + 34.0, W.y, 3); t.gather(8, W.x - 34.0, W.y, 3); t.gather(9, W.x, W.y - 34.0, 3)
	look_at_(W + Vector2(0, 90)); p.x = W.x; p.z = W.y + 20.0
	await run(12.0)
	check(t._men(func(_u): return true).size() <= t.cap() and t.units.size() >= 20, "never more than %d (%d with three cocoons about)" % [t.cap(), t.units.size()])
	var q0: String = g.quality; g.quality = "light"
	check(t.cap() == 12, "twelve on Light and Potato")
	var seen := false
	for i in 400:
		var was := {}
		for v in t.units: was[v.id] = at(v)
		g._process(0.05)
		for id in was: if not t.by.has(id) and t._seen(was[id].x, was[id].y): seen = true
		if t.units.size() <= 12: break
		if i % 10 == 9: await frames(1)
	check(t.units.size() <= 12 and not seen, "turn it down and the rest go, none before your eyes (%d)" % t.units.size())
	g.quality = q0


func armed(m: Node3D) -> bool:
	var S: Array = m.find_children("*", "Skeleton3D", true, false)
	return not S.is_empty() and S[0].find_child("gear", false, false) != null and S[0].find_child("gear", false, false).get_child_count() > 0


# ---------------------------------------------------------------- riders

func _ride() -> void:
	await fresh("saelith", W + Vector2(0, 14))
	var R: Array = t.units.filter(func(u): return u.horse != null)
	check(R.size() == int(t.T.ride.post) and R.all(func(u): return u.kind == "lancer" and u.node.sit and u.node.motion.cur == "rider_idle" and at(u).distance_to(u.home) < 0.8), "%d of Saelith's lancers sit their horses at their posts (%s)" % [R.size(), R.map(func(u): return u.node.motion.cur)])
	var u: Dictionary = R[0]; var S: Skeleton3D = u.node.model.find_children("*", "Skeleton3D", true, false)[0]
	u.node.anim.play("rider_idle", 0.0); u.node.anim.seek(0.3, true); await frames(2)
	var H: Transform3D = u.horse.global_transform.affine_inverse(); var B := {}
	for b in ["hips", "foot.L", "foot.R"]: B[b] = (H * S.global_transform * S.get_bone_global_pose(S.find_bone(b))).origin
	check(B.hips.distance_to(u.horse.seat()) < 0.15 and B["foot.L"].x > 0.2 and B["foot.R"].x < -0.2 and B["foot.L"].y > 0.4, "astride: his hips on its back, a foot on either side of it (%s)" % B)
	check(S.find_child("gear", false, false).get_child(0).global_basis.y.normalized().y > 0.95 and u.horse.has_node("reins"), "his lance upright, the reins in the other hand")
	# somebody to fight: he gets down first
	var c: Vector2 = at(u) + (at(u) - W).normalized() * 7.0; var e = beast(c, "golem"); var way := {"most": 0.0, "last": u.node.position, "gone": false}; var h: PackBeast = u.horse
	await run(20.0, func():
		way.most = maxf(way.most, u.node.position.distance_to(way.last)); way.last = u.node.position
		return u.horse == null and u.hop <= 0.0)
	check(u.horse == null and not u.node.sit and way.most < 0.4 and not t._strays.is_empty(), "somebody to fight, and he gets down, with no jump (%.2f m at most in a twentieth of a second)" % way.most)
	look_at_(h_at(h)); await run(3.0, func(): look_at_(h_at(h)); return false)
	check(t._strays.any(func(L): return L.horse == h) and h.visible, "his horse makes off (%.0f m), and stays as long as you look at it" % h_at(h).distance_to(at(u)))
	await run(30.0, func(): look_at_(you() * 2.0 - h_at(h)); return not h.visible)
	check(not h.visible, "then it is gone")
	nobody()


func h_at(h: Node3D) -> Vector2: return Vector2(h.position.x, h.position.z)


# ---------------------------------------------------------------- one blow

func _blow() -> void:
	for own in ["varrowmark", "saelith"]:
		await fresh(own, off(26.0, 30.0))
		var C := YornHolds.guards("thal")
		var e = beast(C[0] * 0.55 + W * 0.45, "golem", false); e.stunT = 1e9
		var kinds := {}
		for i in 900:
			var u0 := {}
			for u in t.units: u0[u.id] = u.hit
			if i % 12 == 11: await frames(1)
			else: g._process(0.02)
			e.stunT = 1e9
			for u in t.units:
				if u.hit > 0.0 and float(u0[u.id]) <= 0.0 and not kinds.has(u.kind): kinds[u.kind] = {"id": u.id, "t": g.time, "want": u.hit, "clip": u.node._atk_clip, "v": u.node.motion.spread}
			for k in kinds:
				var K: Dictionary = kinds[k]; var u: Dictionary = t.by[K.id]
				if not K.has("at") and u.hit <= 0.0: K.at = g.time - K.t
			if kinds.size() == 2 and kinds.values().all(func(k): return k.has("at")): break
		for k in kinds:
			var K: Dictionary = kinds[k]; var h := float(FolkClips.fight_def(K.clip).get("hit", t.T.kinds[k].get("hit", 0.0)))
			# (read once a step: 0.02 s, or a real frame, 0.05 s at most)
			check(K.has("at") and absf(K.want - h / K.v) < 0.03 and absf(K.at - K.want) < 0.071, "%s: %s strikes %.2f s in, as its clip does (%.2f s)" % [k, K.clip, K.get("at", -1.0), h / K.v])
		check(kinds.size() == 2, "both kinds of them fight")
		await run(20.0, func(): return e.hp < e.max_hp * 0.9)
		check(e.hp < e.max_hp * 0.9 and e.hp > 0.0, "their blows wear a beast down (%.0f %%)" % (100.0 * e.hp / e.max_hp))
		# nothing is struck before the moment, nor after it has gone
		var worst := 0.0; var moved := false
		for i in 600:
			var hp0: float = e.hp; var landing: bool = t.units.any(func(u): return u.hit > 0.0 and u.hit <= 0.05) or not t._arrows.is_empty()
			g._process(0.05); e.stunT = 1e9
			if e.hp < hp0 and not landing: worst = hp0 - e.hp
			if i % 12 == 11: await frames(1)
			if e.hp < e.max_hp * 0.5: break
		check(worst == 0.0, "it loses nothing at any other moment")
		e.hp = e.max_hp; e.x = W.x + 200.0; var h1: float = e.hp
		await run(2.0)
		check(e.hp == h1, "whoever is gone when the blow lands is not struck")
		nobody()


# ---------------------------------------------------------------- a beast and a soldier

func _beast() -> void:
	await fresh("varrowmark", off(36.0, 42.0))
	look_at_(W); var hp0: float = p.hp
	for body in ["golem", "spider", "beetle", "skull", "worm"]:
		for u in t.units: u.hp = u.max
		var G := YornHolds.guards("thal"); var c: Vector2 = G[2] + (G[2] - W).normalized() * 3.0
		var e = beast(c, body); var hurt := {}
		await run(25.0, func():
			for u in t.units: if u.hp < u.max and not hurt.has("by"): hurt.by = e.sk_last; hurt.ph = e.sk_ph; hurt.war = t.at_war(e)
			e.hp = e.max_hp
			return hurt.has("by"))
		var names: Array = e.sk_row.get("attacks", []).map(func(q): return str(q.name))
		check(hurt.has("by") and hurt.by in names and hurt.war, "a %s strikes a soldier with an attack of its own (%s)" % [body, hurt])
		nobody()
	check(p.hp == hp0, "none of it hurts you")
	# from 20 metres off it is not your fight
	var e2 = beast(YornHolds.guards("thal")[2] * 1.2 - W * 0.2, "golem")
	await run(6.0, func(): return t.at_war(e2))
	var d := at(e2) - you(); p.x += d.normalized().x * (d.length() - 20.0); p.z += d.normalized().y * (d.length() - 20.0)
	g.mind.fight_t = 0.0; await run(0.6)
	check(t.at_war(e2) and e2.aggro and g.mind.fight_t <= 0.0, "a fight you watch from %.0f m does not count as yours" % at(e2).distance_to(you()))
	check(g.powers.why_not() == "", "and your powers can be changed")
	# whoever you strike turns on you
	e2.hp = e2.max_hp; strike(e2); await run(0.5)
	check(not t.at_war(e2) and g.powers.why_not() != "", "strike it, and it is after you")
	e2.pz_t = 99.0; var near = t.units[0]; near.x = e2.x + 1.4; near.z = e2.z
	await run(1.5, func(): return t.at_war(e2))
	check(t.at_war(e2), "leave it alone for a while, and it fights whoever is nearer")
	var hz0: float = p.hp; await run(4.0, func(): e2.hp = maxf(e2.hp, e2.max_hp * 0.5); return false)
	check(p.hp == hz0, "again you are not hurt by it")
	# one you had a part in is paid for; one you never touched is not
	var n0: int = p.kills; e2.hp = 1.0
	await run(20.0, func(): return p.kills > n0)
	check(p.kills == n0 + 1, "one you had a part in is your kill, whoever strikes last")
	var e3 = beast(YornHolds.guards("thal")[2] * 1.1 - W * 0.1, "golem"); e3.hp = 1.0; n0 = p.kills
	await run(20.0, func(): return not is_instance_valid(e3) or not e3 in g.enemies)
	check(not (is_instance_valid(e3) and e3 in g.enemies) and p.kills == n0, "one you never touched is not")
	# two fights side by side: those at the soldiers take nobody's turn at you
	nobody(); look_at_(W); var ahead := (W - you()).normalized(); var L: Array = []
	for i in 3: L.append(beast(you() + ahead.rotated(i - 1.0) * 4.0, "beetle"))
	for i in 2: L[i * 2].sk_ph = 1; L[i * 2].set_meta("yw", {"u": 0, "by": 0, "by_t": -99.0, "t": g.time + 99.0, "ok": true, "side": ""})
	var wait: bool = not g.strikes.my_turn(L[1])
	for i in 2: L[i * 2].get_meta("yw").u = t.units[i].id
	check(wait and g.strikes.my_turn(L[1]), "two that strike at soldiers don't hold up the one that is after you")
	# a Great Beast is worn down to a point, and the rest is yours
	nobody(); var b = beast(you() + ahead * 5.0, "golem", false); b.m = b.m.duplicate(); b.m.boss = true
	t._strike(t.units[0].id, "varrowmark", b, 16.0); var one: float = 1.0 - b.hp / b.max_hp
	for i in 400: t._strike(t.units[0].id, "varrowmark", b, 16.0)
	check(absf(one - 0.0015) < 0.0002 and absf(b.hp / b.max_hp - 0.6) < 0.001, "a blow takes %.2f %% off a Great Beast, and all of them together leave it %.0f %%" % [one * 100.0, 100.0 * b.hp / b.max_hp])
	nobody()


# ---------------------------------------------------------------- a raid, without you

func _raid() -> void:
	for own in ["varrowmark", "saelith"]:
		await fresh(own, off(48.0, 54.0))
		var six: Array = t.units.map(func(u): return u.id); var k: int = g.shattered.raid(W.x, W.y, 8, Wild.level_at(W.x, W.y))
		var RB: Array = foes("goals"); var hp0: float = p.hp; var low := {}; var bled := {}; var first := {"t": 0.0}
		var over: bool = await run(220.0, func():
			t._back.thal = 1e9   # (nobody comes after them)
			for u in t.units: if u.hp < u.max: low[u.id] = true
			for e in RB: if is_instance_valid(e): bled[e.get_instance_id()] = minf(e.hp / e.max_hp, bled.get(e.get_instance_id(), 1.0))
			if first.t == 0.0 and bled.values().any(func(q): return q < 1.0): first.t = g.time
			return foes("goals").is_empty() or t.units.is_empty())
		var dead: int = six.filter(func(i): return not t.by.has(i)).size()
		var gone: int = RB.filter(func(e): return not is_instance_valid(e) or not e in g.enemies).size()
		var lost := 0.0
		for q in bled.values(): lost += 1.0 - q
		var how := "%d s of fighting, %d of %d beasts and %d of 6 soldiers fell, the beasts lost %.1f lives in all" % [roundi(g.time - first.t), gone, k, dead, lost]
		check(k >= 5 and over and g.time - first.t > 20.0, "%s, six soldiers against a raid: %s" % [own, how])
		check(not low.is_empty() and lost > 0.5, "both sides bleed")
		check(is_equal_approx(float(Y.o.thal.gar), 100.0 - 10.0 * dead), "the garrison number falls by ten for each who fell (%d for %d)" % [Y.o.thal.gar, dead])
		check(p.hp == hp0, "and you, %d m off, are not touched" % W.distance_to(you()))


# ---------------------------------------------------------------- those who come after

func _back() -> void:
	await fresh("varrowmark", W + Vector2(0, 12))
	var u: Dictionary = t.units[0]; var n: Folk = u.node
	t._wound(u, 9999.0)
	check(t.units.size() == 5 and n.down and is_equal_approx(float(Y.o.thal.gar), 90.0), "a soldier falls, and lies there")
	var born := {}
	var t0: float = g.time
	await run(40.0, func():
		for v in t.units: if v.id > u.id + 5 and not born.has("t"): born.t = g.time - t0; born.at = at(v); born.seen = t._seen(v.x, v.z)
		return born.has("t"))
	check(born.has("t") and born.t > 15.0 and born.t < 30.0 and not born.seen, "%.0f s later another comes, where you don't see him (%s)" % [born.get("t", -1.0), born])
	var D: Array = YornHolds.gates("thal")
	for k in Shattered.tents(): var q := Shattered.tent_at(k); D.append(W + Vector2(q.x, q.z))
	check(D.any(func(q): return q.distance_to(born.get("at", Vector2.INF)) < 2.5), "out of a tent, or in at a gate")
	await run(20.0, func(): return t.units.all(func(v): return at(v).distance_to(v.home) < 0.8))
	check(t.units.size() == 6 and t.units.all(func(v): return at(v).distance_to(v.home) < 0.8), "and takes the empty post")
	p.yaw += PI; await run(1.0)
	check(t._fallen.is_empty(), "the dead man is taken away once you don't look")
	Y.o.thal.gar = 31.0
	for i in 3: t._wound(t.units[0], 9999.0)
	Y.o.thal.gar = 31.0; t._back.thal = g.time + 1.0; await run(14.0)
	check(t.units.size() == 4, "a garrison of 31 puts up four (%d)" % t.units.size())


# ---------------------------------------------------------------- nobody left

func _overrun() -> void:
	await fresh("varrowmark", W + Vector2(0, 30), 0.0)
	check(t.units.is_empty(), "a garrison of 0: nobody stands there")
	var e = beast(W + Vector2(2, 3), "golem", false); e.stunT = 1e9
	await run(6.0, func(): e.stunT = 1e9; return Y.o.thal.own == "")
	check(Y.o.thal.own == "" and int(Y.o.thal.until) > int(Y.n), "beasts in it and nobody left: it is overrun")
	await run(1.0)
	check(y.holds.built.has("thal") and y.holds.built.thal.own == "" and t.units.is_empty(), "and stands empty")


# ---------------------------------------------------------------- a war band

func _band() -> void:
	await fresh("varrowmark", W + Vector2(0, 14), 0.0)
	check(not t.band(YornWar.KS.map(func(k): return YornWar.kd(k).cap)[0]) and not t.band("reyne"), "no band at a capital, nor at a stronghold you are far from")
	Y.b = {"id": "thornmaw", "x": W.x + 100.0, "z": W.y, "hx": W.x, "hz": W.y, "tx": W.x, "tz": W.y, "at": Y.n}
	check(not t.band("thal"), "none while a Great Beast is near")
	Y.b = null
	var us := Time.get_ticks_usec(); var ok: bool = t.band("thal"); us = Time.get_ticks_usec() - us
	for i in 60:   # one that has a bridge to cross, and its corners to get round
		if ok and Array(t.units[0].way).any(func(q): return g.wild.tile(floori(q.x), floori(q.y)) == Wild.T_BRIDGE): break
		t.clear(); hush(); ok = t.band("thal")
	var B := men("band"); var way: PackedVector2Array = B[0].way if ok else PackedVector2Array()
	check(ok and B.size() >= 4 and B.size() <= 6 and B.all(func(u): return u.side == "saelith"), "a war band of the rival crown (%d, sent in %.1f ms)" % [B.size(), us / 1000.0])
	check(B.all(func(u): return not t._seen(u.x, u.z)), "from out of your sight (%.0f m off)" % (at(B[0]).distance_to(you()) if not B.is_empty() else -1.0))
	check(told("is marching on Cinderwatch") and SoundBank.has("fight", "horn_saelith") and SoundBank.has("fight", "horn_varrowmark"), "a horn, and a line about it")
	check(B.all(func(u): return u.ride == (u.kind == "lancer")), "its lancers ride")
	check(not t.band("thal"), "one at a time")
	# at the engine's own pace, as you would see them come
	await run(3.0, func(): return t._band.go)
	var clips := {}; var foot := 0; var ride := 0
	for i in 90:
		await frames(1); hush()
		if i < 20: continue
		for u in B: clips[u.node.motion.cur] = int(clips.get(u.node.motion.cur, 0)) + 1
		ride += B.filter(func(u): return u.horse != null).size(); foot += B.filter(func(u): return u.horse == null).size()
	check(foot > 0 and ride > 0 and clips.get("folk/walk_march", 0) > foot * 0.9 and clips.get("rider_idle", 0) > ride * 0.9, "they come marching, the riders at a walk (%s)" % clips)
	var ids: Array = B.map(func(u): return u.id)
	var seen := {"new": 0, "still": 0, "t": 0.0}; var known := {}; var was := {}
	for u in t.units: known[u.id] = true
	var taken: bool = await run(90.0, func():
		for u in t.units:
			if not known.has(u.id): known[u.id] = true; if t._seen(u.x, u.z): seen.new += 1
		if g.time > seen.t:
			seen.t = g.time + 2.0
			for u in B: if was.has(u.id) and at(u).distance_to(was[u.id]) < 0.5 and at(u).distance_to(u.home) > 6.0: seen.still += 1
			for u in B: was[u.id] = at(u)
		return Y.o.thal.own == "saelith")
	check(seen.still == 0, "%d m and a bridge, and nobody hangs at a corner of it (%d)" % [way.size(), seen.still])
	check(taken, "nobody left to stop them: Cinderwatch changes hands while you watch")
	await run(1.0, func(): return y.holds.built.thal.own == "saelith")
	await run(1.0)
	var G := men("post")
	check(G.map(func(u): return u.id) == ids and G.all(func(u): return u.node.visible), "the men who took it are its garrison (%s, %s)" % [ids, G.map(func(u): return u.id)])
	check(seen.new == 0, "nobody appears out of nothing")
	check(Y.news[-1][1].contains("Saelith") or Y.news[-1][1].contains("Cinderwatch"), "the news: " + str(Y.news[-1][1]))
	# a band against a garrison: they fight
	await fresh("saelith", off(44.0, 50.0))
	check(sent(), "a band against six")
	var hp0: float = p.hp
	var over: bool = await run(200.0, func(): return men("band").is_empty())
	check(over and p.hp == hp0, "fought out: %s holds it, garrison %d, %d of its men left" % [Y.o.thal.own, Y.o.thal.gar, men("post").size()])
	check(t._band.is_empty() and t._band_t >= 60.0, "then a while of quiet (%.0f s)" % t._band_t)
	# nobody's
	await fresh("", W + Vector2(0, 14))
	check(sent(), "a band for an outpost nobody holds")
	var who: String = t._band.side
	await run(90.0, func(): return Y.o.thal.own != "")
	await run(1.0)
	check(Y.o.thal.own == who and men("post").size() >= 4, "it moves in (%s)" % Y.o.thal.own)
	# by itself, by the clock
	await fresh("varrowmark", W + Vector2(0, 14)); t._band_t = 2.0
	await run(20.0, func(): return not t._band.is_empty())
	check(not t._band.is_empty(), "and they come by themselves")


# ---------------------------------------------------------------- you take one

func _yours() -> void:
	await fresh("saelith", W + Vector2(0, 1), 0.0)
	await run(8.0)
	check(Y.o.thal.own == "saelith", "sworn to nobody you can stand in it as long as you like")
	Y.sworn = "varrowmark"; t._esc_t = 1e9
	await run(12.0, func(): return Y.o.thal.own == "varrowmark")
	check(Y.o.thal.own == "varrowmark" and YornWar.standing(Y, "varrowmark") == int(t.T.you.st), "sworn to a crown, in the middle of the other's outpost with nobody left: it is yours, and your crown is pleased (%d)" % YornWar.standing(Y, "varrowmark"))
	await fresh("saelith", W + Vector2(0, 1)); Y.sworn = "varrowmark"; t._esc_t = 1e9
	await run(8.0)
	check(Y.o.thal.own == "saelith", "not while one of its men stands")


# ---------------------------------------------------------------- your enemy

func _hostile() -> void:
	for own in ["varrowmark", "saelith"]:
		await fresh(own, W + Vector2(0, 12))
		var was := {}
		for u in t.units: was[u.id] = [at(u), u.look, u.yaw]
		YornWar.add_standing(Y, own, -30)
		var one: Dictionary = t.units[0]; one.hp = one.max * 0.5; var worn := {}
		await run(3.0, func():
			for e in foes(): if e.get_meta("yu").id == one.id and worn.is_empty(): worn.k = e.hp / e.max_hp
			return t.units.is_empty())
		var L := foes()
		check(L.size() == 6 and t.units.is_empty(), "%s: a crown that hates you: its men are your enemies (%d)" % [own, L.size()])
		check(L.all(func(e): return at(e).distance_to(was[e.get_meta("yu").id][0]) < 1.6 and e.look != null and e.look.id == "people:" + str(was[e.get_meta("yu").id][1])), "the same men, where they stood")
		check(L.all(func(e): return armed(e.look.model)), "weapon in hand")
		check(L.all(func(e): return not e.sk_row.is_empty() and e.gear == t.T.kinds[e.get_meta("yu").kind].gear), "each with a knight's attacks for his weapon %s" % [L.map(func(e): return "%s: %d" % [e.gear, e.sk_row.get("attacks", []).size()])])
		check(absf(worn.get("k", 1.0) - 0.5) < 0.05, "as hurt as he was")
		p.hp = 1e9
		await run(12.0, func(): return p.hp < 1e9 - 1.0)
		check(p.hp < p.max_hp, "they fight you")
		var e = foes()[0]; var st := YornWar.standing(Y, own); var gar := float(Y.o.thal.gar)
		strike(e); g.kill(e)
		check(YornWar.standing(Y, own) == st - 2 and is_equal_approx(float(Y.o.thal.gar), gar - 10.0), "killing one: 2 off your standing, 10 off the garrison")
		Y.st[own] = 0; var here := {}
		for v in foes(): here[v.get_meta("yu").id] = at(v)
		await run(3.0, func(): return foes().is_empty())
		check(foes().is_empty() and t.units.size() == 5, "forgiven, they are soldiers again (%d)" % t.units.size())
		check(t.units.all(func(u): return at(u).distance_to(here[u.id]) < 6.0 and u.node != null), "where they stood")
		var hp1: float = p.hp; await run(3.0)
		check(p.hp >= hp1 and g.enemies.all(func(v): return not v.has_meta("ysol")), "and let you be")
		# the beasts are their enemies all the same
		await fresh(own, off(24.0, 29.0)); Y.st[own] = -40
		await run(3.0, func(): return foes().size() == 6)
		var G := YornHolds.guards("thal"); var b = beast(G[0] * 0.8 + W * 0.2, "golem", false); hp1 = p.hp; var hurt := {}
		for v in foes(): v.aggro = false
		await run(40.0, func():
			for v in foes(): if v.hp < v.max_hp: hurt.man = v.hp / v.max_hp
			if is_instance_valid(b) and b.hp < b.max_hp: hurt.beast = b.hp / b.max_hp
			return hurt.size() == 2)
		check(hurt.size() == 2 and p.hp == hp1, "a beast among them: they fight it, and it them, and not you (%s)" % hurt)


func _hunt() -> void:
	await fresh("saelith", off(60.0, 70.0))
	check(not t.hunt("saelith"), "a crown with nothing against you sends nobody")
	Y.st.saelith = -40
	var here := you(); var safe: Vector2 = SafeZone.zones(g)[0].rect.get_center(); p.x = safe.x; p.z = safe.y
	check(SafeZone.near(g, p.x, p.z) and not t.hunt("saelith"), "nobody comes after you where it is safe")
	p.x = here.x; p.z = here.y
	var ok: bool = t.hunt("saelith")
	for i in 10:   # there isn't a way out of your sight everywhere: then the game asks again a little later
		if ok: break
		here = off(60.0, 70.0); p.x = here.x; p.z = here.y; g.wild.stream(p.x, p.z, true); ok = t.hunt("saelith")
	check(ok and told("found your trail"), "a crown that hates you sends three after you")
	check(not t.hunt("saelith"), "one party at a time")
	check(men("hunt").all(func(u): return not t._seen(u.x, u.z)), "from out of sight")
	await run(2.0, func(): return foes("yhunt").size() == 3)
	var L := foes("yhunt")
	check(L.size() == 3 and L.all(func(e): return e.aggro), "real monsters, and after you (%d)" % L.size())
	var d0 := 0.0
	for e in L: d0 = maxf(d0, at(e).distance_to(you()))
	var hit: bool = await run(40.0, func(): return p.hp < p.max_hp - 1.0)
	check(hit, "from %.0f m off they reach you" % d0)
	for e in foes("yhunt"): g.kill(e)
	check(YornWar.standing(Y, "saelith") == -46, "each of them dead costs you 2 (%d)" % YornWar.standing(Y, "saelith"))
	t._hunt_t = 1.0; await run(12.0, func(): return not t._men(func(u): return u.job == "hunt").is_empty())
	check(not t._men(func(u): return u.job == "hunt").is_empty(), "by themselves, on their land")
	await run(1.0)
	p.x += 150.0; await run(1.5)
	check(foes("yhunt").is_empty(), "left far behind they give up")


# ---------------------------------------------------------------- at your side

func _escort() -> void:
	await fresh("varrowmark", off(60.0, 70.0))
	Y.sworn = "varrowmark"; Y.st.varrowmark = 49; t._esc_t = 0.0
	await run(2.0)
	check(men("escort").is_empty(), "at 49 nobody walks with you")
	Y.st.varrowmark = 50; t._esc_t = 0.0
	await run(2.0, func(): return men("escort").size() == 2)
	check(men("escort").size() == 2 and men("escort").all(func(u): return u.side == "varrowmark" and not t._seen(u.x, u.z)), "at 50 two of your crown fall in, from behind you")
	await run(12.0)
	check(men("escort").all(func(u): return at(u).distance_to(you()) < 7.0), "they keep by you (%s)" % [men("escort").map(func(u): return "%.1f" % at(u).distance_to(you()))])
	var q := you()
	for k in 16:
		q = you() + Vector2.from_angle(k * TAU / 16.0) * 4.0
		if not g.dun.collide(q.x, q.y, 0.8) and g.dun.los(p.x, p.z, q.x, q.y): break
	var e = beast(q, "beetle")
	await run(15.0, func(): return not is_instance_valid(e) or e.hp < e.max_hp)
	check(not is_instance_valid(e) or e.hp < e.max_hp, "and fight what is after you")
	nobody()
	# down the ladder and up again
	var up := you(); Wild.deep = true; await run(1.0)
	check(t.units.is_empty() and t._ladder != Vector2.INF and told("top of the ladder"), "down a ladder they stay above")
	Wild.deep = false; p.x = up.x; p.z = up.y; await run(2.0)
	check(men("escort").size() == 2 and men("escort").all(func(u): return at(u).distance_to(you()) < 6.0), "and are there when you come up")
	Y.st.varrowmark = 10; await run(2.0)
	check(men("escort").is_empty(), "think less of you and they go")


func _claim() -> void:
	await fresh("varrowmark", W + Vector2(0, 30))
	var c := off(50.0, 60.0); look_at_(c * 2.0 - you()); p.yaw += PI
	t.gather(3, c.x, c.y, 2); t.gather(3, c.x, c.y, 2); var come := {}
	await run(8.0, func():
		for u in men("claim"): if not come.has(u.id): come[u.id] = t._seen(u.x, u.z)
		return men("claim").size() >= 6)
	var L := men("claim"); var S := {}
	for u in L: S[u.side] = int(S.get(u.side, 0)) + 1
	check(S.size() == 2 and S.values().all(func(n): return n >= 2 and n <= 4) and not true in come.values(), "round a cocoon: men of both crowns, none of whom you saw come (%s)" % S)
	var ids: Array = L.map(func(u): return u.id)
	await run(60.0, func(): return ids.any(func(i): return not t.by.has(i)))
	check(ids.any(func(i): return not t.by.has(i)) or L.any(func(u): return u.hp < u.max), "and they fight over it")
	t.disperse(3)
	check(men("claim").is_empty() and not men("leave").is_empty(), "it is over: whoever is left walks off")
	await run(40.0, func(): return men("leave").is_empty())
	check(men("leave").is_empty(), "and is gone")


# ---------------------------------------------------------------- you leave in the middle of it

func _leave() -> void:
	for how in ["travel", "ladder", "death"]:
		await fresh("varrowmark", W + Vector2(0, 16)); Y.st.saelith = -40
		g.shattered.raid(W.x, W.y, 8, Wild.level_at(W.x, W.y)); t.band("thal"); t.hunt("saelith"); t.gather(5, W.x + 34.0, W.y, 2)
		await run(6.0)
		var n: int = t.units.size() + foes().size(); var B: Array = t.units.map(func(u): return u.node)
		match how:
			"travel": g.enter_town(false, true)
			"ladder":
				g.shattered.climb({"x": floori(p.x), "z": floori(p.z), "dir": Vector2i(1, 0), "down": true})
				g._process(0.05)
			"death": p.hp = 0.0; CombatFeel.D().death.s = 0.0; g.die()
		await frames(3)
		check(n > 6 and t.units.is_empty() and t.by.is_empty() and foes().is_empty() and t._band.is_empty() and t._claims.is_empty() and t._arrows.is_empty() and t._fallen.is_empty() and t._strays.is_empty(), "%s, in the middle of a fight of %d: nobody of them is left" % [how, n])
		if how == "ladder":
			check(t.get_children().all(func(c): return not c.visible), "their bodies wait out of sight")
			Wild.deep = false; await run(2.0)
			check(men("post").size() == 6, "and the garrison is there when you come up")
		else:
			check(t.get_child_count() == 0 and B.all(func(b): return not is_instance_valid(b) or b.is_queued_for_deletion()), "nor any of their bodies")
			g.enter_wild(W + Vector2(0, 14)); await frames(6)
	await frames(30)


func _quit() -> void:
	await fresh("varrowmark", W + Vector2(0, 16)); Y.st.saelith = -40
	g.shattered.raid(W.x, W.y, 8, Wild.level_at(W.x, W.y)); t.band("thal"); t.hunt("saelith"); await run(4.0)
	var n: int = t.units.size() + foes().size(); g.to_title(); await frames(3)
	check(n > 6 and t.units.is_empty() and foes().is_empty() and t._strays.is_empty() and t.get_child_count() == 0, "back to the title in the middle of a fight of %d: nobody of them is left" % n)


# ---------------------------------------------------------------- what it costs

func _cost() -> void:
	await fresh("varrowmark", W + Vector2(0, 14))
	var far: Vector2 = W + Vector2(0, 14)
	var run_ := func(n: int) -> Array:
		var L: Array = []; var own := 0
		for i in n:
			whole(); var a := Time.get_ticks_usec(); g._process(0.0167); L.append(Time.get_ticks_usec() - a)
			for u in t.units: u.hp = u.max
			for e in g.enemies: e.hp = e.max_hp
			if i % 6 == 5: await frames(1)
		L.sort()
		return [L[L.size() / 2] / 1000.0, L[int(L.size() * 0.95)] / 1000.0, L[-1] / 1000.0]
	for u in t.units.duplicate(): t._drop(u)
	Y.o.thal.gar = 0.0
	for i in 10: beast(far + Vector2.from_angle(i) * 9.0, ["golem", "spider", "beetle", "skull", "worm"][i % 5])
	await run(3.0)
	var A: Array = await run_.call(150)
	for i in 24: t._man(["varrowmark", "saelith"][i % 2], W + Vector2.from_angle(i * 2.4) * (4.0 + i * 0.35), "claim", "", W + Vector2.from_angle(i * 2.4) * 6.0)
	await run(4.0, func(): return t.units.all(func(u): return u.node != null))
	var B: Array = await run_.call(150)
	var own := 0; var worst := 0
	for i in 240:
		var a := Time.get_ticks_usec(); t.tick(0.0167); a = Time.get_ticks_usec() - a; own += a; worst = maxi(worst, a)
		for u in t.units: u.hp = u.max
	print("  COST a frame, headless: 10 beasts alone %.2f ms (95 %%: %.2f, worst %.2f); with %d soldiers %.2f ms (95 %%: %.2f, worst %.2f); the soldiers' own tick %.2f ms (worst %.2f)" % [A[0], A[1], A[2], t.units.size(), B[0], B[1], B[2], own / 240000.0, worst / 1000.0])
	check(t.units.size() == 24 and own / 240000.0 < 6.0, "24 soldiers and 10 beasts")
	nobody(); t.clear()
