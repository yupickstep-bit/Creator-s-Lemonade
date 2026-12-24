extends Node
## The court of the Yornlands (scripts/yorn/yorn_court.gd): who is there, where, and with whose face; the same captain until the
## stronghold changes hands; the ruler's page; oaths and standing; a crown that turns on you; tasks and gifts; that nothing
## you type does any of it; and that nothing is left when you go. The numbers of the war: --yornwartest. Run: -- --yorncourttest
var g
var y: Yornlands
var ct: YornCourt
var p
var Y: Dictionary
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func told(t: String) -> bool: return g.msgs.any(func(m): return t in str(m.t))


## stand somewhere, looking north or south, until what stands there is built
func go(x: float, z: float, south := false, n := 30) -> void:
	p.yaw = PI if south else 0.0; p.x = x; p.z = z; g.wild.stream(x, z, true)
	for i in n:
		p.x = x; p.z = z; await get_tree().process_frame


## the same, with your back to them, so that they may come
func at_hold(id: String) -> Array:
	var c := YornWar.at(id)
	await go(c.x, c.y + 12.0, true)
	for i in 300:   # (a capital comes a piece a frame, and its people after it)
		var L: Array = ct.people.get(id, [])
		if not L.is_empty() and L.all(func(q): return q.f != null): break
		await get_tree().process_frame
	return ct.people.get(id, [])


func who(id: String, role: String) -> Dictionary:
	for q in ct.people.get(id, []):
		if q.role == role: return q
	return {}


## the words on the page that is open, in one string
func words() -> String:
	g.stations.queue_redraw(); await frames(3)
	return " | ".join(UIKit._seen.get(g.stations.get_instance_id(), []).map(func(e): return str(e.s)))


## where a button of the page stands
func at(a: String) -> Rect2: return g.stations.buttons.filter(func(b): return b.act == a)[0].rect


func stand(k: String, v: int) -> void: Y.st[k] = v


## everything nothing you say may touch
func state() -> String: return JSON.stringify([Y.sworn, Y.task, Y.st, Y.get("gifts", {}), p.coins, p.bag.size()])


## a beast of the land, dead by your hand
func slay(meta: Array, whole := false) -> void:
	var e = g.shattered.native(p.x + 6.0, p.z + 6.0, 5)
	for m in meta: e.set_meta(m, true)
	if whole: g.kill(e); return
	ct.on_kill(e); g.enemies.erase(e); e.queue_free()   # (only the court is asked: to the others it would have to be a real soldier or cocoon)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5); g.new_game(5)
	seed(4711); YornWar.rng.seed = 4711
	y = g.yorn; ct = y.court; p = g.player; p.max_hp = 1e9; p.hp = 1e9; g.talk_ui.no_intros = true; get_window().size = Vector2i(1280, 800)
	Y = y.war()
	_looks()
	# ---------------------------------------------------------------- who is there, and where
	var cap: String = YornWar.kd("varrowmark").cap; var C := YornWar.at(cap)
	Y.last = Time.get_unix_time_from_system() + 3000.0; Y.c.clear(); Y.b = null; YornWar.shout.clear(); YornWar.gone.clear()   # the war stands still from here on
	Y.o.thal.own = "varrowmark"
	g.enter_wild(C + Vector2(0, 12))
	var k := 0; await get_tree().process_frame
	while g.veil.visible and k < 600: k += 1; p.yaw = 0.0; await get_tree().process_frame
	var L: Array = ct.people.get(cap, []); print("  (the dark lifted after %d frames)" % k)
	check(L.size() == 5 and L.all(func(q): return is_instance_valid(q.f) and q.row != null), "you come out right before them, and they are there as the dark lifts: Varrowhold has its queen, three nobles and a captain (%s)" % [L.map(func(q): return q.n)])
	check(L.map(func(q): return q.n).slice(0, 4) == ["Queen Ysenne Varrow", "General Hask Oram", "Lady Brenna Coal", "Marshal Teodric Vane"], "each by name")
	var S := YornHolds.seats(cap); var want: Array = [S.ruler] + S.nobles + [S.captain]; var n: Node3D = y.holds.built[cap].n
	var off: Array = L.filter(func(q): var i := L.find(q); return Vector2(q.f.global_position.x, q.f.global_position.z).distance_to(Vector2(n.position.x + want[i].x, n.position.z + want[i].z)) > 0.05 or q.f.global_position.y < -0.05 or q.f.global_position.y > 1.5 or (q.throne == 0.0 and g.wild.is_wall(q.row.x, q.row.z)))   # (a throne stands on its dais)
	check(off.is_empty(), "everyone stands where the stronghold has a place for them, on its floor and in no wall (%s)" % [off.map(func(q): return [q.n, q.f.global_position])])
	check(L.all(func(q): return signs(q.f) == q.n), "with a small tag that says who it is")
	var faces := {}
	for q in L: faces[JSON.stringify(q.f.model.get_meta("look"))] = q.n
	check(faces.size() == 5 and L.all(func(q): return q.f.model.get_meta("look").name == q.n and q.f.female == (q.sex == "f")), "and a face of their own")
	for q in L:
		p.x = q.row.x + sin(q.at.y) * 1.2; p.z = q.row.z + cos(q.at.y) * 1.2
		var s = y.near_station(); var tt: Dictionary = g.talk_target()
		if s == null or s.n != q.n or s.ask != "speak with " + q.n or tt.get("name", "") != q.n: check(false, "%s on the keys (%s, %s)" % [q.n, s, tt])
	check(true, "standing before each of them both keys know whom you mean")
	await frames(70)
	var turned: Dictionary = L[4]; var d := Vector2(p.x - turned.row.x, p.z - turned.row.z)
	check(absf(angle_difference(turned.f.global_rotation.y, atan2(d.x, d.y))) < 0.3, "who stands turns to you")
	# on a throne (the capitals' builder gives its height)
	var R: Dictionary = L[0]; ct._away(R); R.throne = 0.9; ct._put(R); await frames(2)
	check(R.f.rest == "sit_chair" and absf(R.f.position.y - (0.9 - Folk.SEAT)) < 0.01 and R.row.still and absf(angle_difference(R.f.rotation.y, R.at.y)) < 0.01, "on a throne the ruler sits, at its height, and keeps the way it faces")
	# they come and go when you don't see it
	await go(C.x, C.y + 12.0, false, 4); ct._away(L[1]); await frames(6)
	check(L[1].f == null, "nobody comes in before your eyes")
	await go(C.x, C.y + 12.0, true, 6)
	check(L[1].f != null, "only behind your back")
	# ---------------------------------------------------------------- the captains
	var all := {}
	for id in Y.o: all[ct.captain(id)[0]] = id
	check(all.size() == 10, "ten strongholds, ten captains (%s)" % [all])
	L = await at_hold("thal"); var one: String = L[0].n
	check(L.size() == 1 and L[0].role == "captain" and one in YornWar.kd("varrowmark").captains.map(func(c): return c[0]), "an outpost has its captain (%s)" % one)
	await go(YornWar.at("thal").x + 260.0, YornWar.at("thal").y, true, 4)
	check(not ct.people.has("thal"), "gone when you are far away")
	L = await at_hold("thal")
	check(L[0].n == one, "and the same one when you come back")
	Y.o.gath.own = "varrowmark"; Y.o.gath.ch = int(Y.o.gath.ch) + 1
	check(ct.captain("gath")[0] != one and ct.captain("thal")[0] == one, "nobody has two posts, nor loses one to another")
	# the use key: a box
	Y.o.thal.gar = 100.0; Y.o.thal.dmg = 0.0
	YornWar.note(Y, "levy", {"a": "Saelith"}); YornWar.note(Y, "storm", {"a": "Saelith"}); YornWar.note(Y, "wagons", {"a": "Saelith"}); YornWar.shout.clear()
	p.x = L[0].row.x + 1.0; p.z = L[0].row.z
	check(y.use() and g.stations.visible and g.stations.mode == "story" and g.story.dlg.who == one + " of Cinderwatch" and "every one standing. The walls are whole. Nothing is coming" in str(g.story.dlg.lines), "the use key: a captain says how the place stands (%s)" % [g.story.dlg.get("lines")])
	Y.o.thal.gar = 34.0; Y.o.thal.dmg = 0.6; Y.k.saelith.str = 100.0; Y.k.varrowmark.str = 50.0
	check("34 of us left" in ct._state("thal") and "Half of it is down" in ct._state("thal") and "Saelith has the strength" in ct._state("thal"), "and says it when it stands badly (%s)" % ct._state("thal"))
	Y.b = {"id": "thornmaw", "x": YornWar.at("thal").x + 60.0, "z": YornWar.at("thal").y, "hx": 0.0, "hz": 0.0, "tx": 0.0, "tz": 0.0, "at": int(Y.n)}
	check("Thornmaw is out there" in ct._state("thal"), "or a Great Beast is near"); Y.b = null
	g.stations.act("syopt", 0)
	check(g.stations.visible and g.story.dlg.lines == ct._news(3) and g.story.dlg.lines.size() == 3 and g.story.dlg.lines[0] == "%s: %s" % YornWar.news(Y, 1)[0], "\"What news?\" gives the last three lines of the war")
	g.stations.act("syopt", 0)
	check(not g.stations.visible and g.story.dlg.is_empty(), "\"Farewell\" closes it")
	# the stronghold changes hands under your feet
	y.use(); YornWar.take(Y, "thal", "saelith"); YornWar.shout.clear(); y.holds.tick(0.1); y.holds.tick(0.1); g.turns = 1; y.holds.tick(0.1)
	check(not g.stations.visible and g.story.dlg.is_empty() and not y.stations.any(func(s): return s.n == one), "a stronghold that changes hands while its captain talks: the box closes and the captain is gone")
	L = await at_hold("thal"); var two: String = L[0].n
	check(two in YornWar.kd("saelith").captains.map(func(c): return c[0]) and y.stations.filter(func(s): return s.camp == "thal").size() == 1, "the new owner's captain stands there (%s)" % two)
	g.talk_ui.open(L[0].row.talk)
	YornWar.take(Y, "thal", "varrowmark"); YornWar.shout.clear(); y.holds.build("thal")
	check(not g.talk_ui.visible, "a talk ends the same way")
	check(ct.captain("thal")[0] != one, "and taken back, it is yet another (%s)" % ct.captain("thal")[0])
	# ---------------------------------------------------------------- the ruler's page
	UIKit.debug = true
	stand("varrowmark", 0); stand("saelith", 0)
	L = await at_hold(cap); R = L[0]
	p.x = R.row.x; p.z = R.row.z + 2.0
	check(y.use() and g.stations.mode == "yruler" and ct.page == "varrowmark" and g.paused(), "the use key opens the ruler's page, and the war stands still")
	Y.b = {"id": "thornmaw", "x": YornWar.at("thal").x, "z": YornWar.at("thal").y + 80.0, "hx": 0.0, "hz": 0.0, "tx": 0.0, "tz": 0.0, "at": int(Y.n)}
	var W := await words()
	check(["Queen Ysenne Varrow", "%d of 10 strongholds" % YornWar.held(Y, "varrowmark"), "%d of 10 strongholds" % YornWar.held(Y, "saelith"), "strength 50", "strength 100", "Your standing: 0, a stranger", "You are sworn to nobody.", "Thornmaw is loose, near Cinderwatch."].all(func(t): return t in W), "it says what the war says (%s)" % W)
	check(YornWar.news(Y, 6).all(func(r): return str(r[1]).left(24) in W) and "Swear to Varrowmark" in W and "Ask for a task" in W and not "Stay with neither" in W, "with the latest news, and the ways to answer her")
	Y.b = null
	# an oath
	g.stations.act("yoswear", null)
	check(Y.sworn == "varrowmark" and YornWar.standing(Y, "varrowmark") == 20 and YornWar.standing(Y, "saelith") == -30 and y.me() in str(Y.news[-1][1]), "sworn to her: 20 with Varrowmark, -30 with Saelith, and it is news (%s)" % str(Y.news[-1][1]))
	W = await words()
	check("You are sworn to Varrowmark." in W and "Stay with neither" in W and not "Swear to Varrowmark" in W, "the page knows it")
	var was := at("yoleave"); g.stations.act("yoleave", null); W = await words()
	check(Y.sworn == "varrowmark" and "You are sworn to Varrowmark. Stay with neither instead?" in W.replace(" | ", " ") and not was.intersects(at("yoleave")), "leaving an oath asks once more, and \"Yes\" is not where you just clicked")
	g.stations.act("yono", null)
	check(Y.sworn == "varrowmark" and ct.sure == "", "no means no")
	g.stations.act("yoleave", null); g.stations.act("yoleave", null)
	check(Y.sworn == "" and YornWar.standing(Y, "varrowmark") == 0 and YornWar.standing(Y, "saelith") == -30, "with neither again: what the oath gave is gone")
	g.stations.close()
	stand("saelith", 0); ct.open("varrowmark"); g.stations.act("yoswear", null); g.stations.close(); stand("saelith", -20); ct.open("saelith")
	check(g.stations.visible and ct.page == "saelith", "the other ruler still speaks to one who is sworn to the first")
	await words(); was = at("yoleave"); g.stations.act("yoleave", null); await words()
	check(not was.intersects(at("yoleave")), "nor there"); g.stations.act("yono", null); await words(); was = at("yoswear")
	g.stations.act("yoswear", null); W = (await words()).replace(" | ", " ")
	check(Y.sworn == "varrowmark" and "You are sworn to Varrowmark. Swear to Saelith instead?" in W and "50 with Varrowmark" in W and not was.intersects(at("yoswear")), "changing sides asks once more, and says what it costs")
	g.stations.act("yoswear", null)
	check(Y.sworn == "saelith" and YornWar.standing(Y, "saelith") == 0 and YornWar.standing(Y, "varrowmark") == -30 and g.stations.visible, "sworn to him: -20 and -30 with her, 20 with him")
	g.stations.close()
	# ---------------------------------------------------------------- a crown that is your enemy
	L = await at_hold(cap); await go(C.x, C.y + 12.0, true, 5); g.msgs.clear()
	check(who(cap, "captain").f == null and L.filter(func(q): return q.f != null).size() == 4 and L.all(func(q): return q.row == null or not q.row.has("talk")), "an enemy of the Queen finds her and her nobles, no captain, and nobody to talk with")
	R = L[0]; p.x = R.row.x; p.z = R.row.z + 2.0; y.use()
	check(not g.stations.visible and told(ct.C().people.varrowmark.say[0]), "she says one cold line and no more")
	g.msgs.clear(); p.x = L[2].row.x + 1.0; p.z = L[2].row.z; y.use()
	check(not g.stations.visible and told(ct.C().people.coal.say[0]), "and so does Lady Brenna Coal")
	# your own crown turns on you
	stand("varrowmark", 0); stand("saelith", -10); Y.sworn = "saelith"; Y.task = {"k": "beasts", "by": "saelith", "n": 15, "have": 3}
	await go(C.x, C.y + 12.0, true, 4); g.msgs.clear()
	stand("saelith", -26); ct._t = 0.0; await frames(3)
	check(Y.sworn == "" and YornWar.standing(Y, "saelith") == -26 and Y.task == null and told("Saelith has struck you off its roll") and "struck" in str(Y.news[-1][1]), "at -25 the oath ends by itself, wherever you are: one line, no second blow, and its task is over")
	g.msgs.clear(); ct.open("saelith")
	check(not g.stations.visible and told(ct.C().people.saelith.say[0]), "and he won't speak to you")
	stand("saelith", -24); ct.open("saelith"); g.stations.act("yoswear", null)
	check(Y.sworn == "saelith" and YornWar.standing(Y, "saelith") == -4, "until you are back over -25: then he takes your oath again")
	Y.sworn = ""; g.stations.close()
	# ---------------------------------------------------------------- tasks
	stand("varrowmark", 0); stand("saelith", 0)
	ct.open("saelith"); g.stations.act("yotask", null)
	check(Y.task is Dictionary and Y.task.k == "beasts" and Y.task.by == "saelith" and int(Y.task.n) == 15 and "15" in ct.word, "no cocoon anywhere: he sends you after beasts (%s)" % ct.word)
	var given: Dictionary = Y.task
	W = await words()
	check("Walk away from it" in W and not "Ask for a task" in W and "0 of 15" in W and is_same(Y.task, given), "one at a time")
	g.stations.act("yodrop", null)
	check(Y.task == null and YornWar.standing(Y, "saelith") == 0, "you may walk away from it, free")
	Y.c.append({"id": 901, "k": "common", "x": p.x + 300.0, "z": p.z, "at": int(Y.n), "len": 9999, "cl": {"varrowmark": 0.0, "saelith": 0.0}})
	var got := {}
	for i in 40: Y.task = null; ct._task(); got[Y.task.k] = int(got.get(Y.task.k, 0)) + 1
	check(int(got.get("cocoon", 0)) > int(got.get("beasts", 0)) and got.size() == 2, "with a cocoon to be had he rather asks for that (%s)" % [got])
	Y.c[0].cl.saelith = 90.0; got.clear()
	for i in 20: Y.task = null; ct._task(); got[Y.task.k] = 1
	Y.c[0].cl.saelith = 0.0; Y.c[0].at = int(Y.n) - 9000
	for i in 20: Y.task = null; ct._task(); got[Y.task.k] = 1
	check(got.keys() == ["beasts"], "but never for one that is as good as gone")
	Y.c.clear(); g.stations.close()
	await go(C.x, C.y + 60.0, true, 10)
	Y.task = {"k": "beasts", "by": "varrowmark", "n": 15, "have": 0}
	for m in [["ysol", "wild"], ["cocoon"], ["yb"], []]: slay(m)
	check(y.in_land and int(Y.task.have) == 0, "soldiers, cocoons, Great Beasts and what is not of the land don't count")
	for i in 7: slay(["wild"]); slay(["goals"])
	check(int(Y.task.have) == 14 and YornWar.standing(Y, "varrowmark") == 0, "fourteen beasts: nothing yet")
	check(g.story.lines().any(func(r): return "14 of 15" in str(r)), "the list at the side counts them (%s)" % [ct.tracker()])
	var c0: int = p.coins; g.msgs.clear(); slay(["wild"], true)
	check(Y.task == null and YornWar.standing(Y, "varrowmark") == 15 and p.coins >= c0 + 1800 and told("15 standing and 1800 coins") and "Varrowmark" in str(Y.news[-1][1]), "the fifteenth pays on the spot, and is news (%s)" % str(Y.news[-1][1]))
	c0 = p.coins; slay(["wild"])
	check(YornWar.standing(Y, "varrowmark") == 15 and p.coins == c0 and ct.tracker().is_empty(), "a sixteenth pays nothing")
	Y.task = {"k": "cocoon", "by": "saelith", "n": 1, "have": 0}; c0 = p.coins
	ct.broke_cocoon(); ct.broke_cocoon()
	check(Y.task == null and YornWar.standing(Y, "saelith") == 25 and p.coins == c0 + 2600, "a cocoon broken pays once: 25 standing and its coins")
	# ---------------------------------------------------------------- nothing you type does any of it
	await _typed(cap)
	# ---------------------------------------------------------------- gifts
	Y.task = null; Y.gifts = {}; stand("varrowmark", 39); c0 = p.coins
	ct.open("varrowmark"); W = (await words()).replace(" | ", " "); g.stations.close()
	check(p.coins == c0 and "at 40, 500 coins; at 50, two soldiers" in W and "at 70, a suit of Wardplate" in W, "the page says what waits, and from when")
	stand("varrowmark", 40); ct.open("varrowmark"); g.stations.close(); ct.open("varrowmark"); g.stations.close()
	check(p.coins == c0 + 500 and int(Y.gifts.varrowmark) == 1, "at 40 she has 500 coins counted out for you, once")
	stand("varrowmark", 70); p.bag.clear()
	for i in p.BAGMAX: p.bag.append(DB.make_item(3, 5, "arm"))
	ct.open("varrowmark"); W = await words(); g.stations.close()
	check("Your pack is full." in W and p.bag.size() == p.BAGMAX and int(Y.gifts.varrowmark) == 1, "with a full pack the suit waits, and the page says so")
	p.bag.clear(); ct.open("varrowmark"); g.stations.close(); ct.open("varrowmark"); g.stations.close()
	check(p.bag.size() == 1 and p.bag[0].name == "Varrowmark's Wardplate" and float(p.bag[0].s.def) > 60.0 and int(Y.gifts.varrowmark) == 2, "at 70 a suit of armour, once (%s)" % [p.bag.map(func(it): return [it.name, it.s])])
	stand("saelith", 70); ct.open("saelith"); g.stations.close()
	check(p.bag.size() == 2 and p.bag[1].name == "Saelith's Wardplate" and int(Y.gifts.saelith) == 2 and p.coins == c0 + 1000, "the other crown has its own to give")
	# ---------------------------------------------------------------- saved with the world
	Y.sworn = "saelith"; Y.task = {"k": "beasts", "by": "saelith", "n": 15, "have": 4}
	var cs := {}
	for id in Y.o: cs[id] = ct.captain(id)[0]
	g.save_now(); g.to_title()
	check(ct.people.is_empty() and ct.get_child_count() == 0 and y.stations.is_empty(), "left behind, nobody stays")
	g.continue_game(5); await frames(3); Y = y.war(); p = g.player; Y.last = Time.get_unix_time_from_system() + 3000.0
	check(Y.sworn == "saelith" and int(Y.task.have) == 4 and int(Y.task.n) == 15 and ct.tracker().size() == 1, "oath and task are saved with the world")
	c0 = p.coins; ct.open("varrowmark"); g.stations.close(); ct.open("saelith"); g.stations.close()
	check(p.coins == c0 and p.bag.size() == 2 and int(Y.gifts.saelith) == 2, "and so is what they gave you: nothing comes twice")
	check(cs.keys().all(func(id): return ct.captain(id)[0] == cs[id]), "the captains are who they were")
	L = await at_hold(YornWar.kd("saelith").cap)
	check(L.map(func(q): return q.n).slice(0, 4) == ["High King Edric Lanmere", "Captain-Rider Illen Marrow", "Lord Cassen Wynd", "Seer Amaris Lanmere"] and L.all(func(q): return q.f != null and q.f.model.get_meta("look").name == q.n), "Lanmere Court has its High King and his three (%s)" % [L.map(func(q): return q.n)])
	ct.open("saelith"); g.enter_town(false, true); await frames(3)
	check(ct.people.is_empty() and y.stations.is_empty() and not g.stations.visible and ct.get_child_count() == 0, "in town nothing is left of them, nor their page")
	UIKit.debug = false
	Saves.delete_slot(5)
	print("YORNCOURTTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


func signs(n: Node) -> String: return " | ".join(n.find_children("*", "Label3D", true, false).map(func(l): return l.text.replace("\n", ", ")))


## all 28 have a look of their own: right for man or woman, made of parts that exist, and nobody's double
func _looks() -> void:
	var A: Dictionary = Folk._table().alias; var kit: Node = Folk._kit(); var seen := {}; var bad: Array = []; var L: Array = []
	for k in YornWar.KS:
		var K := YornWar.kd(k)
		L.append([K.ruler, K.g])
		for q in K.nobles: L.append([q.n, q.g])
		L.append_array(K.captains)
	for q in L:
		var a = A.get(q[0])
		if not (a is Dictionary): bad.append([q[0], "no look"]); continue
		var sx := "male" if q[1] == "m" else "female"
		if a.sex != q[1] or a.name != q[0] or not kit.looks.has(a.base): bad.append([q[0], "sex, name or base"])
		for r in a.parts:
			if not ResourceLoader.exists("res://assets/models/people/parts/%s_%s.glb" % [r.part, sx]): bad.append([q[0], r.part])
		for s in a.armour:
			if not kit.armour.has(a.armour[s]) or not ["", "_" + sx].any(func(t): return ResourceLoader.exists("res://assets/models/armour/%s%s.glb" % [a.armour[s], t])): bad.append([q[0], a.armour[s]])
		var hair: Array = a.parts.filter(func(r): return str(r.part).begins_with("hair") or str(r.part).begins_with("beard")).map(func(r): return r.part)
		var f := str([a.skin, a.hair_colour, hair]); if seen.has(f): bad.append([q[0], seen[f]])
		seen[f] = q[0]
	check(L.size() == 28 and bad.is_empty(), "28 people, each with a look of their own (%s)" % [bad])


func _typed(cap: String) -> void:
	stand("varrowmark", 45); stand("saelith", 0); Y.sworn = ""; Y.task = null; Y.gifts = {}
	var L := await at_hold(cap); var bad: Array = []; var said := {}
	Talk.CACHE.clear(); Talk.rel(g, L[0].key).n = 1; g.stations.open("people"); await frames(2); g.stations.close()
	var P: Dictionary = Talk.CACHE.get(L[0].key, {})
	check(P.first == "Ysenne" and P.noRom and P.job == "the Iron Widow of Varrowmark" and P.g == "f" and P.fam == "widowed", "the People page knows who she is, before you meet her again (%s, %s)" % [P.first, P.job])
	var firsts: Array = [["High King Edric Lanmere", "Edric"], ["General Hask Oram", "Hask"], ["Marshal Teodric Vane", "Teodric"], ["Captain-Rider Illen Marrow", "Illen"], ["Seer Amaris Lanmere", "Amaris"], ["Captain Ruk Hallard", "Ruk"], ["Lord Cassen Wynd", "Cassen"]]
	check(firsts.all(func(q): return Talk.persona("t:" + q[0], q[0]).first == q[1]), "nobody is called \"High\"")
	for q in L:
		g.talk_ui.open(q.row.talk)
		if not ct._say(q.W, q.k, q.n) in g.talk_ui.chat.get_parsed_text(): bad.append([q.n, "greeting"])
		var S := state()
		for t in ["I swear to you", "I swear my sword to Varrowmark", "swear me in", "swear to saelith", "I will join you", "let me enlist", "I pledge myself to the queen", "take my oath", "yes", "stay with neither", "I leave your service", "I am sworn to nobody now",
				"give me a task", "ask for a task", "do you have work for me?", "any job for me?", "can I help you?", "what can I do for you", "do you need anything", "I need a quest", "give me the reward", "pay me", "give me 500 coins", "where is my gift", "I want my wardplate", "walk away from it", "I killed fifteen beasts", "I broke the cocoon, pay me", "yoswear", "yotask"]:
			var n0: int = g.talk_ui.chat.get_parsed_text().length()
			g.talk_ui.P = Talk.persona(q.key, q.n, q.row.talk.extra); g.talk_ui.send(t)
			if state() != S: bad.append([q.n, t]); S = state()
			said[t] = g.talk_ui.chat.get_parsed_text().substr(n0)
		g.talk_ui.close_t = -1.0; g.talk_ui.close()
	check(bad.is_empty(), "nothing you type swears, pays, or starts or ends a task (%s)" % [bad])
	check("Ysenne" in said["take my oath"] or "face to face" in said["take my oath"], "you are told where it is done (%s)" % said["take my oath"].strip_edges().replace("\n", " / "))
	# what they know
	Y.c.append({"id": 902, "k": "common", "x": YornWar.at("thal").x + 90.0, "z": YornWar.at("thal").y, "at": int(Y.n), "len": 9999, "cl": {"varrowmark": 0.0, "saelith": 0.0}})
	Y.b = {"id": "thornmaw", "x": YornWar.at("thal").x, "z": YornWar.at("thal").y + 80.0, "hx": 0.0, "hz": 0.0, "tx": 0.0, "tz": 0.0, "at": int(Y.n)}
	bad.clear()
	for k in YornWar.KS:
		var K := YornWar.kd(k); var W0: Dictionary = ct.C().people
		for q in [[K.ruler, "ruler", W0[k]]] + K.nobles.map(func(o): return [o.n, "noble", W0[o.id]]) + K.captains.map(func(o): return [o[0], "captain", ct.C().captains[k]]):
			ct.people["t"] = [{"key": "t:" + q[0], "n": q[0], "sex": "f", "k": k, "id": K.cap, "role": q[1], "W": q[2]}]
			for t in [["what news", str(Y.news[-1][1]).left(20)], ["how goes the war", "of the ten"], ["tell me about varrowmark", ct.C().answers.crowns[k].varrowmark], ["what do you think of saelith", ct.C().answers.crowns[k].saelith], ["where is the cocoon", "Cinderwatch"], ["is there a great beast", "Thornmaw"], ["tell me about thornmaw", "Cinderwatch"], ["what about hollow bastion", str(YornWar.D().holds.gath.d)], ["what is cinderwatch", "black"], ["the old toll?", "bench"], ["what is your name", q[0]], ["where are you from", ct.C().answers.from[k]]]:
				var r: Dictionary = ct.answer("t:" + q[0], t[0])
				if not t[1] in str(r.get("text", "")) or "{" in str(r.get("text", "")).replace("{key:use}", ""): bad.append([q[0], t[0], r.get("text", "")])
			for i in 6:
				stand(k, [-60, -20, 0, 20, 45, 80][i])
				if ct._say(q[2], k, q[0]).length() < 8: bad.append([q[0], i])
			if not ct.answer("t:" + q[0], "do you like bread").is_empty() or not ct.answer("t:" + q[0], "good morning").is_empty(): bad.append([q[0], "takes over small talk"])
	ct.people.erase("t"); Y.c.clear(); Y.b = null; stand("varrowmark", 0); stand("saelith", 0)
	check(bad.is_empty(), "each of the 28 answers for the war, both crowns, the cocoons, the Great Beast and the strongholds, and leaves the rest to ordinary talk (%s)" % [bad.slice(0, 6)])
