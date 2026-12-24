extends Node
## The cocoons and the Great Beasts near you (scripts/yorn/yorn_beasts.gd): a cocoon where the war has it, in the shape of its age, broken
## by you, taken by a crown, hatched or gone dark; a Great Beast that goes its own way, turns on you, is as hurt as you left it and leaves
## what it should; Duskmane, which is tamed and never killed; what they leave, in the forge and in a save. Run: -- --yornbeaststest
var g
var y: Yornlands
var A: YornBeasts
var p
var Y: Dictionary
var fails := 0
var a: Vector2      # open ground, where you stand
var W := {}

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func told(t: String) -> bool: return g.msgs.any(func(m): return t in str(m.t))
func news(t: String) -> bool: return Y.news.any(func(q): return t in str(q[1]))
func at(e) -> Vector2: return Vector2(e.x, e.z)
func hands() -> Array: return y.stations.filter(func(q): return is_same(q.own, A))   # (a captain near by has his own)
func items() -> Array: return g.pickups.filter(func(q): return q.kind == "item").map(func(q): return q.it)
func mats(pre: String) -> int:
	var n := 0
	for k in p.mats: if str(k).begins_with(pre): n += int(p.mats[k])
	return n


func go(q: Vector2) -> void:
	p.x = q.x; p.z = q.y; g.wild.stream(q.x, q.y, true)
	for i in 30:
		p.x = q.x; p.z = q.y; await get_tree().process_frame


## until something is so, or so many seconds of the game have gone by
func until(f: Callable, secs: float) -> bool:
	var t0: float = g.time
	while not f.call():
		if g.time - t0 > secs: return false
		await get_tree().process_frame
	return true


## open plateau r0..r1 from a place
func open(from: Vector2, r0: float, r1: float) -> Vector2:
	for r in range(int(r0), int(r1), 4):
		for k in 24:
			var q := from + Vector2.from_angle(k * TAU / 24.0) * r
			if YornWar.open_at(q.x, q.y) and not g.wild.is_wall(q.x, q.y): return q
	return Vector2.INF


## the war as it was on the first day, without anything about; you on the same spot, nothing on the ground
func calm() -> void:
	A.clear(); Y.c.clear(); Y.b = null; YornWar.gone.clear(); YornWar.shout.clear(); Y.last = Time.get_unix_time_from_system() + 50.0; g.realm_t = 5.0
	p.x = a.x; p.z = a.y
	for q in g.pickups.duplicate(): q.node.queue_free()
	g.pickups.clear(); g.msgs.clear(); p.mats = {}; p.max_hp = 1e9; p.hp = 1e9   # (a new level had made you mortal)
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()


## a cocoon this far from you, this far along; standing there
func cocoon(r: float, ripe: float, k := "common") -> Dictionary:
	var q := open(a, r, r + 40.0)
	YornWar.new_cocoon(Y, false)
	var c: Dictionary = Y.c[-1]; c.k = k; c.x = q.x; c.z = q.y; c.len = 1000; c.at = int(Y.n) - int(ripe * 1000.0)
	p.yaw = atan2(q.x - a.x, q.y - a.y)   # (your back to it)
	await until(func(): return A.cocoons.has(int(c.id)), 6.0)
	return c


func away_from(q: Vector2) -> void: p.yaw = atan2(q.x - p.x, q.y - p.z)
## a blow of yours
func strike(e, d: float) -> void: g.feel.src_player = true; g.hit(e, d, W); g.feel.src_player = false


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5); g.new_game(5)
	seed(4711); YornWar.rng.seed = 4711
	y = g.yorn; A = y.beasts; p = g.player; p.max_hp = 1e9; p.hp = 1e9
	Y = y.war(); g.best_floor = 3; W = DB.make_item(0, 60, "atk"); W.elems = []   # (a plain one: a fire burns on)
	what_they_leave()
	Y.last = Time.get_unix_time_from_system() + 50.0
	g.enter_wild(YornWar.at("thal") + Vector2(0, 12)); await frames(5)
	for r in range(70, 400, 10):
		a = open(YornWar.at("thal"), r, r + 10)
		if a != Vector2.INF and open(a, 24, 50) != Vector2.INF: break
	await go(a)
	var only := OS.get_environment("YB")   # YB=cocoons,strider runs only those parts
	for k in ["ways", "cocoons", "great_beast", "strider", "duskmane"]:
		if only == "" or k in only.split(","): var t0 := Time.get_ticks_msec(); await call(k); print("     (%s: %d s)" % [k, (Time.get_ticks_msec() - t0) / 1000])
	Saves.delete_slot(5)
	print("YORNBEASTSTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


# ---------------------------------------------------------------- materials and Wardplate

func what_they_leave() -> void:
	var H: Array = g.craft.MATS.filter(func(m): return m.b == "yorn")
	check(H.size() == 6 and H.all(func(m): return m.role == "core" and int(m.t) == 5 and int(m.rar) == 6 and str(m.n).ends_with(" Yornheart") and m.el == YornWar.beast_d(str(m.id).get_slice(".", 2)).el), "six yornhearts of the Great Beasts, each with its element (%s)" % [H.map(func(m): return m.n)])
	check(ItemArt.mat_icon(H[0].id) != null and ItemArt.mat_icon(H[0].id) == ItemArt.mat_icon("shattered.gemheart.4"), "they look like the Yornheart of the Deep")
	var K = g.craft
	p.mats = {"yorn.gemheart.strider": 2}; g.prog["lv"] = {"L": 1, "a": {"smith": 40}}
	K.open("craft"); K.act("step", "guard"); K.act("pickmat", "yorn.gemheart.strider"); K.act("forge", null)
	check(K.C.sel.guard != null and int(p.mats.get("yorn.gemheart.strider", 0)) == 1, "the forge works them like any other")
	K.close()
	check(range(600).all(func(i): var q: Dictionary = g.quests.make_quest(6 if i % 2 else 3); return not str(q.get("mat", "")).begins_with("yorn")), "the Guild never asks for one")
	check(not g.king.parse("I wish for a strider yornheart").has("mid") and str(g.king.parse("I wish for a duskmane mount").get("sp", "")) == "", "and no wish brings one, nor Duskmane")
	var pc: Array = YornWar.D().beasts.keys().map(func(id): return YornBeasts.piece(id, 66))
	check(pc.map(func(it): return it.name) == ["Thornhide Wardplate", "Glasswing Wardhelm", "Broodsilk Wardgreaves", "Riftcaller's Mantle", "Ashwalker Wardboots", "Duskmane Wardcloak"] and pc.all(func(it): return it.lock and int(it.rar) == 6 and it.custom == "yorn" and str(it.get("mod", "")) == ""), "six pieces of Wardplate, always the same (%s)" % [pc.map(func(it): return it.name)])
	check(pc.map(func(it): return DB.wr_slot(it) if it.cat == "arm" else it.cat) == ["chest", "head", "legs", "chest", "feet", "trk"], "for the chest, head, legs, chest, feet and a cloak")
	for it in pc: it.s = it.s.duplicate()
	print("     ", pc.map(func(it): return "%s %s" % [it.name, it.s]))
	check(pc.all(func(it): return float(it.s.def) + float(it.s.hp) >= 400.0 and float(it.s.get("cdr", 0.0)) + float(it.s.get("spd", 0.0)) < 6.0), "strong as the old Wardplate gift")


# ---------------------------------------------------------------- finding a way

func ways() -> void:
	var near := 0; var bad := 0; var n := 0; var ms := 0
	for i in 6:
		var to := open(a + Vector2.from_angle(i * TAU / 6.0) * 70.0, 0, 30)
		if to == Vector2.INF: continue
		var t0 := Time.get_ticks_msec(); var P := YornBeasts.find_way(a, to, {}); ms += Time.get_ticks_msec() - t0; n += 1
		var q := a
		for c in P:
			for s in range(ceili(q.distance_to(c) * 2.0) + 1):
				var v := q.lerp(c, minf(1.0, s * 0.5 / maxf(0.01, q.distance_to(c))))
				for o in [Vector2(-1.9, -1.9), Vector2(1.9, -1.9), Vector2(-1.9, 1.9), Vector2(1.9, 1.9)]:
					if Wild.sp_f(int(v.x + o.x) >> 2, int(v.y + o.y) >> 2) == 1 and q != a: bad += 1
			q = c
		if q.distance_to(to) < 3.0: near += 1
	check(n >= 4 and near >= n - 1 and bad == 0, "a beast finds its way over the bridges: %d of %d places, never over an edge (%d), %d ms each" % [near, n, bad, ms / maxi(1, n)])


# ---------------------------------------------------------------- cocoons

func cocoons() -> void:
	calm()
	var c := await cocoon(30.0, 0.1); var e = A.cocoons.get(int(c.id))
	check(e != null and e.inert and e.has_meta("cocoon") and int(e.get_meta("cocoon")) == int(c.id) and at(e).distance_to(Vector2(c.x, c.z)) < 2.5 and int(e.get_meta("lv")) == Wild.level_at(c.x, c.z), "a cocoon stands where the war has it")
	if e == null: return
	var have := ResourceLoader.exists(str(YornWar.D().fight.cocoon.model).format({"k": 1}))
	check(int(e.get_meta("look")) == 1 and (e.get_node_or_null("shell") != null) == have, "in the first of its shapes (%s)" % ("its model" if have else "the old one: no model yet"))
	var hp: float = e.max_hp
	strike(e, 100.0)
	check(e.hp < hp and e.hp > 0.0 and hp > 1000.0, "it can be hurt (%d of %d)" % [e.hp, hp])
	if have:
		var sh: Node3D = e.get_node("shell"); var M0: Array = sh.get_meta("mats"); var small := sh.scale.x
		check(not e.body_mesh.visible and M0.size() == 2 and M0.all(func(q): return q[0].emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY and q[0] != sh.find_children("*", "MeshInstance3D", true, false)[0].mesh.surface_get_material(0)), "it wears a skin of its own that glows")
		check((-sh.global_basis.z).normalized().dot(Vector3(p.x - e.x, 0, p.z - e.z).normalized()) > 0.85, "its cracks toward you")
		c.at = int(Y.n) - 700; await frames(3); check(e.get_node("shell").scale.x > small + 0.05, "it grows"); c.at = int(Y.n) - 100; await until(func(): return not e.has_meta("jolt") and int(e.get_meta("look")) == 1, 2.0)
	var looks := []
	for r in [0.31, 0.56, 0.81, 0.95]:
		var was := int(e.get_meta("look")); c.at = int(Y.n) - int(r * 1000.0); await frames(2); looks.append(int(e.get_meta("look")) == was and e.has_meta("jolt"))
		await until(func(): return not e.has_meta("jolt"), 2.0); looks.append(int(e.get_meta("look")))
	check(looks == [true, 2, true, 3, true, 4, true, 5], "it goes through all five as it ripens, with a shudder first %s" % [looks])
	check(int(e.get_meta("told", 0)) == 3 and e.has_meta("raid") and g.enemies.any(func(q): return q.has_meta("goals")), "the crowns' soldiers are told, and a critical one draws beasts (%d)" % g.enemies.filter(func(q): return q.has_meta("goals")).size())
	p.x = e.x + 0.3; p.z = e.z; await frames(4)
	check(Vector2(p.x - e.x, p.z - e.z).length() > 1.5, "you can't walk through it")
	# broken by you
	g.pickups.clear(); var c0: int = p.coins; var st0 := YornWar.standing(Y, "saelith"); g.best_floor = 3
	YornWar.D().loot.cocoon.blade = [1.0, 1.0, 1.0, 1.0, 1.0]
	e.hp = 0.0; await frames(2)
	var n := mats("shattered.gemheart")
	check(not A.cocoons.has(int(c.id)) and YornWar.cocoon(Y, int(c.id)).is_empty() and news("broke the cocoon") and YornWar.standing(Y, "saelith") > st0, "broken: the war knows, and Saelith thanks you")
	check(n >= 5 and n <= 6 and items().any(func(it): return int(it.rar) == 5) and g.pickups.any(func(q): return q.kind == "coin"), "%d pieces of yornheart, coins and a good piece of gear" % n)
	check(items().all(func(it): return not it.has("sb")), "before floor 10 no blade of Anelse's, whatever the dice say")
	check(A.ends.size() == 1, "its shell lies there split")
	g.best_floor = 12; calm()
	c = await cocoon(24.0, 0.1, "great"); e = A.cocoons.get(int(c.id)); e.hp = 0.0; await frames(2)
	n = mats("shattered.gemheart")
	check(n >= 3 and n <= 4 and items().any(func(it): return it.has("sb") and it.sb.k == "dead" if it.get("sb") is Dictionary else it.has("sb")), "a great one gives more (%d), and later a Fallen blade" % n)
	# somebody else is first
	for how in [["varrowmark", "cut"], ["saelith", "sealed"]]:
		calm(); c = await cocoon(24.0, 0.6); e = A.cocoons.get(int(c.id))
		YornWar.claim(Y, c, how[0]); y.clock(); await frames(2)
		check(A.cocoons.is_empty() and A.ends.size() == 1 and A.ends[0].how == how[1] and not is_instance_valid(e) and items().is_empty() and p.mats.is_empty() and Y.b == null, "%s takes one before your eyes (%s), and leaves you nothing" % [YornWar.kd(how[0]).n, how[1]])
	A._see_ends(3.0); A._see_ends(20.0); A._see_ends(0.1); await frames(2)
	check(A.ends.is_empty(), "a while later nothing is left of it")
	# it hatches, or goes dark because one is loose
	calm(); c = await cocoon(26.0, 0.99); e = A.cocoons.get(int(c.id)); away_from(Vector2(-c.x, -c.z))
	YornWar.gone.append([int(c.id), "hatch", c.x, c.z]); Y.c.erase(c); YornWar.hatch(Y, c, "thornmaw"); Y.b.x += 60.0; y.clock()
	check(A.ends.size() == 1 and A.ends[0].how == "hatch" and A.cocoons.is_empty(), "one bursts")
	await frames(4)
	check(A.beast != null and str(A.beast.get_meta("yb")) == "thornmaw" and at(A.beast).distance_to(Vector2(c.x, c.z)) < 5.0 and YornWar.beast_live, "and Thornmaw stands on that spot")
	var d := await cocoon(24.0, 0.99)
	YornWar.gone.append([int(d.id), "dark", d.x, d.z]); Y.c.erase(d); y.clock()
	check(A.ends.size() == 2 and A.ends[1].how == "dark" and A.beast != null, "while one is loose the next only goes dark")
	# far off it is taken up again
	calm(); c = await cocoon(30.0, 0.2); p.x += 230.0; await frames(3)
	check(A.cocoons.is_empty() and Y.c.size() == 1 and A.ends.is_empty(), "far away it isn't kept standing, and the war still has it")
	p.x = a.x; await go(a)


# ---------------------------------------------------------------- a Great Beast

func leave_and_back(what: String, out: Callable, back: Callable) -> void:
	calm(); await go(a)
	var q := open(a, 24, 60); var e = A.wake("riftcaller", q.x, q.y); strike(e, e.max_hp * 0.3); await frames(3)
	var share: float = e.hp / e.max_hp; var there := at(e)
	var on: bool = A.fights and g.guard == e and g.boss_fight
	await out.call(); await frames(3)
	check(on and share < 0.8 and A.beast == null and not A.fights and g.guard == null and not g.boss_fight and not is_instance_valid(e) and not YornWar.beast_live and hands().is_empty() and A.get_child_count() == 0 and g.enemies.all(func(o): return not o.has_meta("yb")), "%s in the middle of a fight: nothing of it stays" % what)
	check(Y.b != null and Vector2(Y.b.x, Y.b.z).distance_to(there) < 6.0 and absf(float(Y.b.hp) - share) < 0.05, "... and the war has it as hurt as it was (%d %%, was %d; %.1f m off)" % [roundi(float(Y.b.hp) * 100.0), roundi(share * 100.0), Vector2(Y.b.x, Y.b.z).distance_to(there)])
	await back.call(); away_from(Vector2(Y.b.x, Y.b.z)); await until(func(): return A.beast != null, 8.0)
	check(A.beast != null and absf(A.beast.hp / A.beast.max_hp - share) < 0.07 and A.beast.max_hp > 1000.0, "... and so you find it again")


func great_beast() -> void:
	calm()
	var q := open(a, 60, 110); away_from(q)
	YornWar.hatch(Y, {"x": q.x, "z": q.y, "k": "common"}, "thornmaw"); Y.b.hp = 0.9
	check(await until(func(): return A.beast != null, 8.0), "the war's Great Beast stands there as you come near")
	var e = A.beast
	if e == null: return
	check(at(e).distance_to(q) < 3.0 and int(e.get_meta("lv")) == Wild.level_at(q.x, q.y) and absf(e.hp / e.max_hp - 0.9) < 0.01 and e.m.name == "Thornmaw", "where the war has it, at the land's level, as hurt as it was")
	check(e.max_hp > DB.boss_hp("lord", int(e.get_meta("lv"))) * 1.5, "it lives as long as a boss should (%d health at level %d; a lord of the Depths as deep has %d)" % [e.max_hp, e.get_meta("lv"), DB.boss_hp("lord", int(e.get_meta("lv")))])
	# it goes its own way while you keep off
	Engine.time_scale = 4.0
	var to := YornWar.open_near(q.x, q.y, 40.0, 60.0)
	for i in 20:
		if to.distance_to(a) > 45.0: break
		to = YornWar.open_near(q.x, q.y, 40.0, 60.0)
	Y.b.tx = to.x; Y.b.tz = to.y; A.rest = 0.0; A._new_way()
	var d0 := at(e).distance_to(to); var over := 0; var t0: float = g.time
	while g.time - t0 < 40.0 and at(e).distance_to(to) > 11.0:
		if Wild.sp_f(int(e.x) >> 2, int(e.z) >> 2) == 1: over += 1
		await frames(1)
	var took: float = g.time - t0
	check(at(e).distance_to(to) < 12.0 and over == 0, "it walks to where it wants to be: %.0f m in %.0f s, over no edge" % [d0, took])
	check(not A.fights and g.guard == null and not g.boss_fight and e.hp / e.max_hp < 0.92, "without a look at you, and without healing")
	check(Vector2(Y.b.x, Y.b.z).distance_to(at(e)) < 1.0, "the war knows where it is")
	# you strike it
	var by := open(at(e), 40, 60); await go(by)
	g.msgs.clear(); strike(e, 100.0); await frames(2)
	check(A.fights and g.guard == e and g.boss_fight and told("Thornmaw turns round"), "struck from afar it turns on you: its bar, its music (%s)" % g.soundtrack.natural())
	check(g.soundtrack.natural() == "boss" and g.worldmap.busy_reason() != "", "a boss fight like any other")
	var far := at(e).distance_to(by); var close: bool = await until(func(): return at(e).distance_to(by) < 14.0, 40.0)
	check(close and A.fights, "and it comes for you, round the chasms (%.0f m, then %.0f)" % [far, at(e).distance_to(by)])
	# you run
	var s0: float = e.hp / e.max_hp
	await go(at(e) + (by - at(e)).normalized() * 90.0); await until(func(): return not A.fights, 5.0)
	check(not A.fights and g.guard == null and not g.boss_fight and A.beast == e and absf(e.hp / e.max_hp - s0) < 0.05, "you run: it lets you go, and doesn't heal")
	Engine.time_scale = 1.0
	# you leave in the middle of it
	await leave_and_back("to town", func(): g.enter_town(false, true), func(): g.enter_wild(a); await go(a))
	await leave_and_back("dying", func():
		CombatFeel.D().death.s = 0.0; p.hp = 0.0; await frames(4); p.max_hp = 1e9; p.hp = 1e9, func(): g.enter_wild(a); await go(a))
	await leave_and_back("down a ladder", func(): Wild.deep = true, func(): Wild.deep = false; await go(a))
	await leave_and_back("to the title", func(): g.save_now(); g.to_title(); g.continue_game(5); await frames(3); Y = y.war(); Y.last = Time.get_unix_time_from_system() + 50.0; g.enter_town(false, true), func(): p.max_hp = 1e9; p.hp = 1e9; g.enter_wild(a); await go(a))
	# killed
	calm(); q = open(a, 24, 60); e = A.wake("thornmaw", q.x, q.y); strike(e, 100.0); await frames(3)
	YornWar.D().beast.piece = 1.0; YornWar.D().beast.blades = [["honor", 0.0], ["living", 0.0], ["dead", 1.0]]; g.best_floor = 3
	var st := [YornWar.standing(Y, "varrowmark"), YornWar.standing(Y, "saelith")]
	g.pickups.clear(); e.hp = 0.0; await frames(3)
	var I := items().filter(func(it): return it.cat != "shd")   # (a boss of the wild may leave a gem for your base: Base.on_kill)
	check(A.beast == null and Y.b == null and int(Y.slain.get("thornmaw", 0)) == 1 and g.guard == null and not g.boss_fight and news("Thornmaw"), "killed: the war knows")
	check(mats("yorn.gemheart.thornmaw") == 1 and I.size() == 2 and int(I[0].rar) >= 5 and I.any(func(it): return it.name == "Thornhide Wardplate") and g.pickups.any(func(o): return o.kind == "coin"), "it leaves its yornheart, a rare piece, its Wardplate and coins, and no weak boss's item (%s)" % [I.map(func(it): return "%s %d" % [it.name, it.rar])])
	check(I.all(func(it): return not it.has("sb")), "before floor 10 no blade")
	check([YornWar.standing(Y, "varrowmark"), YornWar.standing(Y, "saelith")] == [st[0] + 10, st[1] + 10], "both crowns think better of you")
	calm(); g.best_floor = 12; e = A.wake("glasswing", q.x, q.y); await frames(2); g.pickups.clear(); e.hp = 0.0; await frames(3)
	check(items().any(func(it): return it.has("sb")), "later it may leave a blade of Anelse's (%s)" % [items().map(func(it): return it.name)])
	# all six
	for id in YornWar.D().beasts: if id != "riftcaller": Y.slain[id] = 1
	calm(); g.life.erase("yornsix"); e = A.wake("riftcaller", q.x, q.y); await frames(2); e.hp = 0.0; await frames(3)
	check(int(g.life.get("yornsix", 0)) == 1 and news("all six of the Great Beasts") and g.quests.ACH.any(func(o): return o[0] == "yornsix"), "all six met: news, and an achievement")


## (part D's soldiers, as far as a beast has to know of them)
class Men extends YornTroops:
	var foe := Vector2.INF
	func tick(_dt: float) -> void: pass
	func mark(_e) -> Vector2: return foe


# ---------------------------------------------------------------- the Strider and a stronghold

func strider() -> void:
	calm(); var B: Dictionary = YornWar.beast_d("strider"); var v0: float = B.speed; B.speed = 5.0   # (in a hurry, or this alone takes a minute)
	var C := YornWar.at("thal"); Y.o.thal.own = "varrowmark"; Y.o.thal.gar = 0.0; Y.o.thal.dmg = 0.0; y.troops.stand_down("thal")
	var from := open(C, 60, 90); var side := (from - C).normalized(); await go(from + side * 40.0)
	away_from(from); var e = A.wake("strider", from.x, from.y)
	check(e != null and int(e.get_meta("lv")) > 40, "the Ashen Strider walks")
	Engine.time_scale = 4.0; A.rest = 0.0; Y.b.tx = C.x; Y.b.tz = C.y; A._new_way()
	var near := INF; var t0: float = g.time; var hit := false; var askew := 0.0; var n := 0
	while g.time - t0 < 90.0 and near > 6.0:
		near = minf(near, at(e).distance_to(C)); hit = hit or g.dun.collide(e.x, e.z, e.wall_r())
		if e.ai == "colo" and e.moved: n += 1; askew += absf(angle_difference(e.yaw, atan2(e.mdir.x, e.mdir.y)))
		p.x = e.x + side.x * 42.0; p.z = e.z + side.y * 42.0
		await frames(1)
	check(near <= 6.0, "right through Cinderwatch to the middle of it (%.0f m, %.0f s, %s)" % [near, g.time - t0, "over tents" if hit else "without touching a thing"])
	check(n > 0 and askew < 0.4 * n, "looking where it walks (%.0f degrees off, on the whole)" % rad_to_deg(askew / maxi(n, 1)))
	# with its men there
	Y.o.thal.own = "varrowmark"; Y.o.thal.gar = 100.0; Y.o.thal.dmg = 0.0; y.troops.muster("thal")
	await until(func(): return float(Y.o.thal.dmg) > 0.0, 30.0)
	check(float(Y.o.thal.dmg) > 0.0 and float(Y.o.thal.gar) < 100.0 and news("Cinderwatch"), "and mauls it (%d men left)" % roundi(float(Y.o.thal.gar)))
	Y.b.tx = C.x - side.x * 60.0; Y.b.tz = C.y - side.y * 60.0; A.rest = 0.0; A._new_way(); t0 = g.time
	while g.time - t0 < 150.0 and at(e).distance_to(C) < 26.0:
		p.x = C.x + side.x * 42.0; p.z = C.y + side.y * 42.0; Y.o.thal.own = "varrowmark"
		await frames(1)
	check(at(e).distance_to(C) >= 26.0, "and out on the other side, with men in its way (%.0f s)" % (g.time - t0))
	var t0m = y.troops; var men := Men.new(); men.g = g; men.y = y; y.troops = men; men.foe = at(e) + Vector2(4, 0); await frames(60)
	check(not A.fights and e.cd < 2.0 and not g.boss_fight and e.spd == A.spd0, "soldiers before it: it fights them, not you (it strikes in %.1f s)" % e.cd)
	y.troops = t0m; men.free()
	e.x = C.x; e.z = C.y; e.ai = "colo"; p.x = C.x; p.z = C.y + 14.0; strike(e, 100.0); await until(func(): return A.fights and e.ai != "colo", 12.0)
	check(A.fights and e.ai != "colo" and not g.dun.collide(e.x, e.z, e.wall_r() - 0.1), "struck, it comes out from among the tents and fights")
	Engine.time_scale = 1.0; B.speed = v0
	await go(a)


# ---------------------------------------------------------------- Duskmane

func duskmane() -> void:
	calm(); var M = g.mounts; var q := open(a, 24, 60)
	p.x = q.x + 9.5; var e = A.wake("duskmane", q.x, q.y); A.grace = 0.0
	Engine.time_scale = 4.0
	p.x = q.x + 14.0; p.z = q.y; var d0 := 14.0
	await until(func(): return at(e).distance_to(Vector2(p.x, p.z)) > 30.0, 20.0)
	check(not A.fights and at(e).distance_to(Vector2(p.x, p.z)) > d0 + 10.0, "Duskmane keeps away from you (%.0f m)" % at(e).distance_to(Vector2(p.x, p.z)))
	Engine.time_scale = 1.0
	await go(at(e) + Vector2(12, 0))
	strike(e, 100.0); await frames(2)
	check(A.fights and g.guard == e, "until you strike it")
	e.hp = e.max_hp * 0.13; strike(e, 1e12); await frames(4)
	check(is_instance_valid(e) and A.beast == e and A.down > 0.0 and e.hp > 0.0 and not g.enemies.has(e) and g.guard == null and not g.boss_fight, "one huge blow at 13 %: it goes down and lives")
	check(hands().size() == 1 and hands()[0].ask == "put a hand on Duskmane" and told("goes down on its knees") and Y.b != null and Y.tamed.is_empty(), "and you can put a hand on it")
	p.x = e.x + 2.0; p.z = e.z; await frames(2)
	check(is_same(y.near_station(), hands()[0]) and M.near_w == null, "from where you stand")
	var C: Dictionary = M.rhc()
	C.stab = {"horse": false, "beast": false}; g.msgs.clear(); y.use()
	check(A.down > 0.0 and told("You have no stable to bring Duskmane to"), "without a stable it waits")
	C.stab.horse = true; C.horse = range(Mounts.CAP).map(func(i): return Mounts.roll("horse")); g.msgs.clear(); y.use()
	check(A.down > 0.0 and told("no room in your stables") and Y.tamed.is_empty() and M.ride.is_empty(), "with full stables as well")
	# left alone
	A.down = 0.01; await frames(3)
	check(A.down < 0.0 and g.enemies.has(e) and absf(e.hp / e.max_hp - 0.25) < 0.02 and hands().is_empty() and not A.fights, "left alone it gets up, a quarter healed, and walks away")
	# on its back, thrown, lost
	C.horse.pop_back(); strike(e, 1e12); await frames(3); p.x = e.x + 1.5; p.z = e.z; y.use(); await frames(2)
	check(M.taming() and M.ride.c.sp == "duskmane" and A.beast == null and Y.tamed.is_empty() and Y.b != null and YornWar.beast_live, "with room for it, it bucks under you, and isn't yours yet")
	M.throw_off(); await frames(2)
	check(M.ride.is_empty() and Y.tamed.is_empty() and not A.ridden.is_empty(), "thrown off, you can try again")
	p.x = A.ridden.x + 200.0; M.spawn_t = 0.0; await frames(3)
	check(A.ridden.is_empty() and Y.b != null and absf(float(Y.b.hp) - 0.25) < 0.01 and not YornWar.beast_live, "lost out of sight it is the war's again")
	calm(); await go(a); e = A.wake("duskmane", q.x, q.y); strike(e, 1e12); await frames(3); p.x = e.x + 1.5; p.z = e.z; y.use(); await frames(2)
	var on: bool = M.taming(); Wild.deep = true; await frames(2)
	check(on and M.ride.is_empty() and A.ridden.is_empty() and Y.b != null and Y.tamed.is_empty() and not M.list.any(func(w): return w.c.sp == "duskmane"), "down a ladder it doesn't come with you")
	Wild.deep = false; await frames(2)
	# and yours
	calm(); await go(a); e = A.wake("duskmane", q.x, q.y); strike(e, 1e12); await frames(3); p.x = e.x + 1.5; p.z = e.z; y.use(); await frames(2)
	M.tame_done(); await frames(3)
	var mine: Dictionary = M.find_owned(C.act).get("c", {})
	check(int(Y.tamed.get("duskmane", 0)) == 1 and Y.b == null and not YornWar.beast_live and mine.get("sp", "") == "duskmane" and mine.name == "Duskmane" and C.horse.size() == Mounts.CAP and news("Duskmane"), "tamed: it stands in your stable, and the war has lost it")
	check(is_equal_approx(float(mine.size), 1.25) and Mounts.SP.keys().all(func(k): return float(Mounts.SP[k].spd[1]) <= float(mine.spd)), "the fastest thing on four legs (%.1f)" % float(mine.spd))
	M.dismount(true); await frames(2); M.call_mount(); await frames(3)
	check(M.riding() and M.ride.c.sp == "duskmane", "it comes when you call")
	M.dismount(true)
	check(range(40).all(func(i): YornWar.hatch(Y, {"x": a.x, "z": a.y, "k": "great"}); var id: String = Y.b.id; Y.b = null; return id != "duskmane"), "and never climbs out of a cocoon again")
	# saved
	var pc: Array = YornWar.D().beasts.keys().map(func(id): return YornBeasts.piece(id, 70))
	p.mats = {"yorn.gemheart.duskmane": 2}; p.bag = pc.duplicate(true)
	g.save_now(); g.to_title(); g.continue_game(5); await frames(3)
	var back: Array = g.player.bag.filter(func(o): return o is Dictionary and o.get("custom", "") == "yorn")
	check(int(g.player.mats.get("yorn.gemheart.duskmane", 0)) == 2 and back.size() == 6 and range(6).all(func(i): return back[i].name == pc[i].name and back[i].bases == pc[i].bases and int(back[i].rar) == 6 and back[i].lock and pc[i].s.keys().all(func(k): return absf(float(back[i].s.get(k, -1.0)) - float(pc[i].s[k])) < 0.01)), "its yornheart and the Wardplate are there after a save")
	check(g.mounts.find_owned(g.mounts.rhc().act).get("c", {}).get("sp", "") == "duskmane" and int(g.yorn.war().tamed.get("duskmane", 0)) == 1, "and so is Duskmane")
