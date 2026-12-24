extends Node
## The Yornlands' war in the background (scripts/yorn/yorn_war.gd, no nodes): the start, 500 days of war, the two capitals, the
## stalemate guard, cocoons and Great Beasts, your oath, an older save's standing, saving, coming back after a week.
## Run: -- --yornwartest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func _ready() -> void:
	g = get_parent()
	var D := YornWar.D()
	YornWar.rng.seed = 20261223
	var Y := YornWar.fresh(1000.0)
	# ---- the start
	var byx: Array = Realms.camps.duplicate(); byx.sort_custom(func(a, b): return a.x < b.x)
	check(byx[0].id == D.kingdoms.varrowmark.cap and byx[-1].id == D.kingdoms.saelith.cap, "Varrowhold is the westernmost stronghold and Lanmere Court the easternmost")
	check(Y.o.size() == 10 and D.holds.size() == 10 and Y.o.keys().all(func(id): return D.holds.has(id)), "all ten strongholds have a name")
	check(YornWar.KS.all(func(k): return D.kingdoms[k].houses.all(func(h): return Y.o[h].own == k)) and D.kingdoms.varrowmark.houses.size() + D.kingdoms.saelith.houses.size() == 10,
		"at the start each stronghold belongs to the nearer capital, and that is the crown its house knelt to")
	check(Y.c.size() == 2 and Y.b == null, "two cocoons are already on their way (%d)" % Y.c.size())
	check(Y.c.all(func(c): return YornWar.open_at(c.x, c.z)), "the cocoons stand on open plateau ground")
	# ---- 500 days of war
	var steps := 500 * int(D.war.day); var t0 := Time.get_ticks_msec()
	var flips := 0; var worst := 10; var most := 0; var empty := 0; var capsafe := true; var bounds := true; var beasts := {}; var big := 0; var weak := INF; var prize := 0
	var own := {}; var had := false; var keys := {}
	for id in Y.o: own[id] = Y.o[id].own
	for i in steps:
		YornWar.step(Y)
		for id in Y.o:
			if Y.o[id].own != own[id]:
				if Y.o[id].own != "" and own[id] != "": flips += 1
				elif Y.o[id].own == "": empty += 1
				own[id] = Y.o[id].own
			if float(Y.o[id].gar) < 0.0 or float(Y.o[id].dmg) < 0.0 or float(Y.o[id].dmg) > 1.0: bounds = false
		for k in YornWar.KS:
			most = maxi(most, YornWar.held(Y, k)); worst = mini(worst, YornWar.held(Y, k)); weak = minf(weak, float(Y.k[k].str))
			if float(Y.k[k].str) > float(D.war.max) or float(Y.k[k].str) < float(D.war.low): bounds = false
		if Y.o[D.kingdoms.varrowmark.cap].own != "varrowmark" or Y.o[D.kingdoms.saelith.cap].own != "saelith": capsafe = false
		if Y.b != null and not had: beasts[Y.b.id] = int(beasts.get(Y.b.id, 0)) + 1
		had = Y.b != null
		if Y.c.size() > int(D.cocoons.max): bounds = false
		big += int(had)
		for q in YornWar.gone: keys[q[1]] = int(keys.get(q[1], 0)) + 1
		YornWar.gone.clear(); YornWar.shout.clear()
	var ms := Time.get_ticks_msec() - t0
	print("    500 days: %d changes of hands, %d times one stood empty, a side held between %d and %d, weakest strength %.0f, cocoons %s, beasts %s, one was loose %d%% of the time, %d ms" % [flips, empty, worst, most, weak, str(keys), str(beasts), 100 * big / steps, ms])
	check(capsafe, "neither capital ever fell")
	check(most < 10 and worst >= 1, "nobody ever held all ten")
	check(flips > 300 and flips < 1600, "the strongholds keep changing hands (%d in 500 days)" % flips)
	check(bounds, "strength, garrisons, damage and the number of cocoons stay inside their bounds")
	check(int(keys.get("cut", 0)) > 20 and int(keys.get("sealed", 0)) > 20 and int(keys.get("hatch", 0)) > 10, "both crowns win cocoons, and some hatch first")
	var rarest := true
	for b in beasts:
		if b != "duskmane" and int(beasts[b]) < int(beasts.get("duskmane", 0)): rarest = false
	check(beasts.size() >= 5 and rarest, "every kind of beast hatches, Duskmane the least often")
	check(Y.news.size() == int(D.war.news) and Y.news.all(func(q): return not "{" in str(q[1]) and str(q[1]).strip_edges() != ""), "the news keeps the last 30 lines, every one of them whole")
	check(ms < 6000, "500 days take a few seconds at most (%d ms)" % ms)
	# ---- a stronghold near you is left alone
	YornWar.live = Y.o.keys(); var before := str(Y.o.keys().map(func(id): return Y.o[id].own))
	for i in 200: YornWar.step(Y)
	check(before == str(Y.o.keys().map(func(id): return Y.o[id].own)), "a stronghold you stand at only changes hands before your eyes")
	YornWar.live = []
	# ---- the guard: with everything in one hand it comes back to even
	for id in Y.o:
		if not YornWar.is_cap(id): Y.o[id].own = "saelith"
	Y.k.saelith.str = 160.0; Y.k.varrowmark.str = 20.0
	var back := -1
	for i in 400:
		YornWar.step(Y)
		if YornWar.held(Y, "varrowmark") >= 4: back = i; break
	check(back >= 0, "a crown pushed back to its capital gets up again (after %d steps)" % back)
	# ---- one Great Beast at a time; a tamed one doesn't come back; a rare cocoon leans to the rare ones
	Y.b = null; var c := {"id": 1, "k": "common", "x": Y.c[0].x if Y.c.size() > 0 else 5000.0, "z": Y.c[0].z if Y.c.size() > 0 else 5000.0}
	check(YornWar.hatch(Y, c) != "" and YornWar.hatch(Y, c) == "", "only one Great Beast at a time")
	var n := {"common": 0, "great": 0}; Y.tamed = {}
	for kind in n:
		c.k = kind
		for i in 3000:
			Y.b = null
			if YornWar.hatch(Y, c) == "duskmane": n[kind] += 1
	check(n.great > n.common * 1.5 and n.common > 40 and n.common < 240, "a great cocoon favours the rare beasts (Duskmane %d of 3000, against %d)" % [n.great, n.common])
	Y.tamed = {"duskmane": 1}; var again := false
	for i in 1000:
		Y.b = null
		if YornWar.hatch(Y, c) == "duskmane": again = true
	check(not again, "the Duskmane you tamed doesn't hatch again")
	Y.b = null; YornWar.hatch(Y, c, "thornmaw"); Y.st = {"varrowmark": 0, "saelith": 0}
	YornWar.beast_done(Y, false, "Knight")
	check(Y.b == null and int(Y.slain.thornmaw) == 1 and YornWar.standing(Y, "varrowmark") == 10 and YornWar.standing(Y, "saelith") == 10, "killing it counts, and both crowns think better of you")
	# ---- your oath
	Y.st = {"varrowmark": 0, "saelith": 0}; Y.sworn = ""
	YornWar.swear(Y, "saelith", "Knight")
	check(YornWar.standing(Y, "saelith") == 20 and YornWar.standing(Y, "varrowmark") == -30 and YornWar.hostile(Y, "varrowmark"), "swearing to one crown makes an enemy of the other")
	YornWar.swear(Y, "saelith", "Knight"); YornWar.swear(Y, "", "Knight"); YornWar.swear(Y, "saelith", "Knight")
	check(YornWar.standing(Y, "saelith") == 20 and YornWar.standing(Y, "varrowmark") == -60, "an oath can't be sworn over and over for its standing")
	var stood: int = Y.st.saelith; Y.st.saelith = -25
	YornWar.swear(Y, "", "Knight")
	check(Y.sworn == "" and YornWar.standing(Y, "saelith") == -25 and str(Y.news[-1][1]) == str(YornWar.D().news.cast[0]).format({"p": "Knight", "a": "Saelith"}), "your crown turns on you: the oath ends, that costs nothing more, and nobody says you left (%s)" % str(Y.news[-1][1]))
	Y.st.saelith = stood; Y.sworn = "saelith"
	Y.c = []; while Y.c.is_empty(): YornWar.new_cocoon(Y)
	YornWar.broke(Y, int(Y.c[0].id), "Knight")
	check(Y.c.is_empty() and YornWar.standing(Y, "saelith") == 34, "a cocoon you break is worth 8 with Saelith and 6 with the crown you're sworn to")
	# ---- saved and read back
	var R: Dictionary = JSON.parse_string(JSON.stringify(Y))
	YornWar.rng.seed = 5
	for i in 100: YornWar.step(R)
	check(R.o.size() == 10 and R.news.size() == int(D.war.news), "a war read back from a file goes on")
	var prog := {"yorn": JSON.parse_string("{\"v\":1,\"last\":5000,\"o\":{\"vos\":{\"own\":\"saelith\"}},\"c\":[3,{\"x\":1}],\"b\":{\"id\":\"nobody\"},\"st\":null}")}
	var M := YornWar.of({"prog": prog})
	for i in 20: YornWar.step(M)
	check(M.o.size() == 10 and M.b == null or M.b is Dictionary, "a damaged one is mended")
	# ---- away for a week: at most 240 steps, and the clock is caught up; a clock set back does no harm
	var last := float(R.last); var n0 := int(R.n)
	check(YornWar.catch_up(R, last + 7 * 86400.0) == 240 and int(R.n) == n0 + 240 and YornWar.catch_up(R, last + 7 * 86400.0 + 59.0) == 0, "a week away is 240 steps, not ten thousand")
	check(YornWar.catch_up(R, last + 7 * 86400.0 + 150.0) == 2, "and then one a minute")
	check(YornWar.catch_up(R, 10.0) == 0 and YornWar.catch_up(R, 75.0) == 1, "a clock that was set back starts again from there")
	# ---- an older save: what the ten camps thought of you goes to the crown each house knelt to
	var O := YornWar.of({"prog": {"prep": {"vos": 310, "venn": 30, "kord": 80}}})
	check(YornWar.standing(O, "saelith") == 45 and YornWar.standing(O, "varrowmark") == 20 and O.sworn == "" and O.has("old"), "a Sworn Shield of Vos's camp is a friend of Saelith's, and sworn to nobody yet")
	print("YORNWARTEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails else 0)
