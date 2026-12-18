extends Node
## Expeditions, Ilsabet Marrow and The Unmapped Lands, restoration (watchtowers, trading posts, machines, cold
## forges), the lost expedition, lost designs, writings, the journal's tabs and the tracker. Run: -- --expedtest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var E: Expeditions = g.exped
	var S: Structs = g.structs
	var L: Array = Structs.list
	var OLD := ["plains", "forest", "frost", "hell", "divine", "desert", "shattered", "wyrm"]
	check(L.filter(func(q): return q.land in OLD and str(q.id).begins_with("s")).size() == 126, "the old lands' places are where they were (126)")
	check(L.filter(func(q): return q.t == "f_forge").size() >= 13, "a cold forge in (almost) every land (%d)" % L.filter(func(q): return q.t == "f_forge").size())
	# Ilsabet
	var cs = g.town.stations.filter(func(s): return s.key == "cart")
	check(cs.size() == 1, "Ilsabet Marrow keeps her map table in Market Row")
	p.x = cs[0].x; p.z = cs[0].z
	g._station_go(cs[0]); await frames(2)
	check(g.stations.mode == "cart" and not E.offer.is_empty() and not Structs.by[E.offer.st].has("leg"), "she offers an expedition: %s" % E.offer.get("title", "-"))
	var tt = g.talk_target()
	check(tt != null and tt.name == "Ilsabet Marrow", "you can talk to her")
	g.stations.act("rxtake", null)
	check(E.ql().size() == 1 and E.ql()[0].s == "active", "take it")
	g.stations.act("rxnext", null)
	check(not E.offer.is_empty(), "and she has something else")
	g.stations.close()
	# each kind of expedition, done and claimed
	g.prog.rexpQ = []
	var pin: Array = L.filter(func(q): return Structs.T[q.t].has("in") and Structs.T[q.t].has("puz") and Structs.T[q.t].has("guard") and not q.has("leg") and not Structs.T[q.t].has("locked"))
	var P: Dictionary = pin[0]
	var kinds := ["discover", "explore", "lore", "puzzle"]
	for k in kinds: g.prog.rexpQ.append(E.make(k, P, "Ilsabet"))
	check(not E.accept(E.make("guardian", P, "Ilsabet")), "four expeditions at once, no more")
	var e: Dictionary = S.mark(P.id); e.ex = true; e.fl = P.nf; e.lore = true; e.puz = true
	E.t = 0.0; E.tick(0.1)
	check(E.ql().all(func(q): return q.s == "done"), "finding it, exploring it, reading it and solving it complete them")
	var c0: int = p.coins
	E.claim(E.ql()[0].id)
	check(p.coins > c0 and E.ql()[0].s == "claimed" and int(p.mats.get(E.ql()[0].rw.mat, 0)) >= 2, "a reward: coins and the land's materials")
	E.abandon(E.ql()[1].id)
	check(E.ql().size() == 3, "or abandon one")
	check(g.quests.ACH.any(func(a): return a[0] == "pathfinder"), "new achievements")
	var trk: Array = E.tracker()
	check(trk.size() == 2 and trk[0][1].begins_with("Done"), "the tracker shows the nearest expeditions")
	# the lost expedition
	g.prog.rexpQ = [E.make("lost", P, "Ilsabet")]
	g.enter_wild(); await frames(2)
	S.enter(P.id); await frames(2)
	while int(g.cave.fl) < int(P.nf) - 1: S.onward(); await frames(2)
	var cp: Array = S.inside.filter(func(o): return o.key == "rxcamp")
	check(cp.size() == 1, "a cold camp on the deepest floor")
	S.use(cp[0])
	check(S.dd()[P.id].get("expf", false) and g.prog.get("rxWrit", {}).keys().any(func(k): return str(k).begins_with("Surveyors")), "their journal tells what happened, and is kept")
	while g.in_cave: S.back(); await frames(2)
	# writings
	S.read(P.id); g.stations.close()
	check(g.prog.rxWrit.has(P.name), "everything you read is kept")
	# lost designs
	var b: Dictionary = E.lost_design()
	check(not b.is_empty() and Lands.has_bp(g, b.leg) and not Forge.bp(b.id).is_empty(), "a lost design: %s" % b.get("n", "-"))
	# restoration: a watchtower
	var W: Array = L.filter(func(q): return q.t in ["t_watch", "t_signal", "m_post"])
	var WP: Dictionary = W[0]
	var D: Dictionary = E.restore_def(WP)
	check(D.svc == "watch" and D.need.size() >= 1, "%s could be restored into a watchtower" % WP.name)
	check(not E.can_restore(WP), "it needs materials and coins")
	for q in D.need: p.mats[q[0]] = int(q[1])
	p.coins += int(D.coins)
	check(E.begin_restore(WP).begins_with("Workers") and E.rr()[WP.id].s == "work", "workers arrive with scaffolding")
	var known0: int = S.dd().size()
	g.sky.dayn += 3
	E.t = 0.0; E.tick(0.1)
	check(E.restored(WP.id) and S.dd().size() > known0, "restored: it maps the places around it (%d → %d)" % [known0, S.dd().size()])
	# a cold forge
	var FF: Dictionary = L.filter(func(q): return q.t == "f_forge")[0]
	var D2: Dictionary = E.restore_def(FF)
	for q in D2.need: p.mats[q[0]] = int(q[1])
	p.coins += int(D2.coins)
	E.begin_restore(FF); g.sky.dayn += 3; E.t = 0.0; E.tick(0.1)
	var site: String = E.forge_site(FF)
	check(E.restored(FF.id) and Forge.SITE.has(site) and Forge.SITE[site].get("own", false), "a cold forge, restored, is a forge of your own")
	g.forge_ui.open(site); await frames(2); g.forge_ui.close()
	# a machine and a trading post
	var MP: Dictionary = {"id": "tm", "t": "x_machine", "land": "plains", "seed": 7, "cond": "damaged", "x": 0, "z": 0, "name": "Test Engine", "nf": 0}
	E.rr()["tm"] = {"s": "done", "svc": "machine", "done": 0}
	var m1: String = E.use_machine(MP)
	check(m1.begins_with("The machine coughs") and E.use_machine(MP).contains("nothing more"), "the machine makes something rare once a day")
	var ST: Array = L.filter(func(q): return Structs.T[q.t].cat == "settle")
	var TP: Dictionary = ST[0]
	var stock: Array = E.trade_stock(TP)
	p.coins += 5000
	check(stock.size() >= 1 and E.buy_trade(stock[0]).begins_with("Bought"), "trading posts sell the land's materials")
	# a settler asks for help
	var asked := false
	for i in 30:
		if asked: break
		E.offer = {}
		asked = E.ask_from({"id": TP.id})
	check(asked and E.offer.desc.contains("asked by someone at"), "people in the settlements ask for help too")
	g.stations.close()
	# The Unmapped Lands
	check(E.step() == 0 and not E.story_done(0), "The Unmapped Lands begin: past the edge of the map")
	var thu: Array = Wild.NEWC.thunder
	p.x = Wild.LOFS + (thu[0] + 0.25) * Wild.WB; p.z = Wild.LOFS + (thu[1] + 0.5) * Wild.WB
	E.t = 0.0; E.tick(0.1)
	check(E.been("thunder") and E.story_done(0), "standing on Thunderreach")
	c0 = p.coins
	E.story_advance()
	check(E.step() == 1 and p.coins == c0 + 300, "Ilsabet pays and sends you on")
	S.mark("L_observ").ex = true; S.mark("L_observ").lore = true
	E.story_advance(); E.story_advance()
	check(E.step() == 3 and S.dd().has("L_star") and S.dd().L_star.get("hint", false), "the star-readers' charts mark every legendary place")
	# the journal
	for tab in ["places", "exp", "writ", "realm"]:
		g.stations.jt = tab; g.stations.open("discover"); await frames(2)
	g.stations.close()
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("rstR", {}).has(WP.id) and prg.get("rexpS", 0) == 3 and prg.get("rxWrit", {}).size() >= 2, "it all saves")
	Saves.delete_slot(5)
	print("EXPEDTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
