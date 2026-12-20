extends Node
## four flying families, genes and temperament, breeding (pairing rules, inheritance, mutations, new breeds,
## lineage), growing up, flight endurance and turning, wind and thermals. Run: -- --breedtest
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
	await frames(2)
	var p = g.player
	var M: Mounts = g.mounts
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var C = M.rhc()
	p.coins = 200000
	M.build_stable("horse"); M.build_stable("beast")
	# the four flying families
	check(Mounts.SP.size() == 15 and Mounts.SP.roc.ab == "fly" and Mounts.SP.moonwing.get("night", false), "four new flying families (Roc, Skyreaver, Moonwing by night, Aetherwing)")
	var R = Mounts.model(Mounts.roll("roc"), g)
	if R.has("pk"): check(R.pk.model_id == "eagle" and R.pk.has_clip("fly") and R.pk.has_clip("walk"), "a roc is the pack's great eagle: it stands on two legs, walks and flies")
	else: check(not R.legs[0].visible and R.legs[2].visible, "a roc stands on two legs")
	R.root.free()
	var R2 = Mounts.model(Mounts.roll("aetherwing"), g)
	check(R2.has("halo"), "an aetherwing hovers in a halo")
	R2.root.free()
	# genes: an old creature gets them from its id, and they never change
	var old = Mounts.roll("horse")
	var G1 = Breed.genes(old).duplicate(true)
	old.erase("gn")
	var G2 = Breed.genes(old)
	check(G1.st == G2.st and G1.tmp == G2.tmp and G1.pat == G2.pat, "an old creature's genes come from its id and never change")
	check(G2.st.fsp == 0 and G2.st.hp > 30, "a horse has no flight stats (health %d)" % G2.st.hp)
	check(Breed.genes(Mounts.roll("roc")).st.fen > Breed.genes(Mounts.roll("skyreaver")).st.fen - 30, "a roc's endurance runs high")
	# who can pair
	var h1 = Mounts.roll("horse"); var h2 = Mounts.roll("horse")
	check(Breed.compat(h1, h2) == 1 and Breed.compat(Mounts.roll("pegasus"), h1) == 1, "the same kind, or the same family (a pegasus and a horse), can pair")
	check(Breed.compat(Mounts.roll("griffin"), Mounts.roll("pegasus")) == 2 and Breed.compat(Mounts.roll("aetherwing"), Mounts.roll("unicorn")) == 2, "four rare crosses: a griffin and a pegasus, an aetherwing and a unicorn...")
	check(Breed.compat(h1, Mounts.roll("wolf")) == 0, "a horse and a wolf cannot")
	C.horse.append(h1); C.horse.append(h2)
	check(Breed.check(g, h1, h2).any(func(t): return "trust" in t), "they need a bond of 20%")
	h1.bond = 0.5; h2.bond = 0.5
	check(Breed.check(g, h1, h2).is_empty(), "with trust, a pair can be made")
	# the young one is worked out once
	var k1 = Breed.make(g, h1, h2); var k2 = Breed.make(g, h1, h2)
	check(k1.id == k2.id and k1.gn.st == k2.gn.st and k1.coat == k2.coat, "a reload can't reroll the young one")
	var bs = Breed.base("horse")
	var inb = true
	for k in Breed.K:
		if bs[k] > 0 and (k1.gn.st[k] < bs[k] - 15 or k1.gn.st[k] > bs[k] + 18): inb = false
	check(inb and k1.spd >= 1.45 * 0.97 and k1.spd <= 1.9 * 1.03, "its stats take after both parents, within its kind")
	var c0: int = p.coins
	var cost = Breed.cost(h1, h2)
	var r = Breed.go(g, h1.id, h2.id)
	check(r.ok and C.horse.size() == 3 and p.coins == c0 - cost, "pairing: a young horse is born in the Horse Stable (%d coins)" % cost)
	var ch: Dictionary = r.ch
	check(ch.gn.gen == 1 and ch.gn.p == [h1.id, h2.id] and ch.name == "Young Horse", "it knows its parents (generation 1)")
	check(Breed.check(g, h1, h2).any(func(t): return "resting" in t), "the parents rest for a day")
	check(Breed.check(g, ch, h1).any(func(t): return "growing" in t or "own young" in t), "a young one can't pair with its parent")
	# growing up
	check(not Breed.grown(g, ch), "a newborn is still growing")
	var Rc = Mounts.model(ch, g)
	check(Rc.root.scale.x < 0.5 * 0.9 * Mounts.bk(), "and it's smaller")   # (animals are drawn beast_k bigger, data/stature.json)
	Rc.root.free()
	C.act = h1.id
	g.stations.open("stable"); g.stations.act("ract", "horse:2")
	check(C.act == h1.id, "the stable won't saddle a young one")
	C.act = ch.id
	g.stations.close()
	g.enter_wild(); await frames(4)
	M.call_mount()
	check(M.riding() and M.ride.c.id != ch.id, "it's too young to ride: V calls a grown one instead")
	M.dismount(true)
	Breed.grow_tick(g, 2400.0)
	check(Breed.grown(g, ch) and ch.name == "Horse", "it grows up (and drops 'Young')")
	# mutations
	g.sky.dayn += 2
	M.force_mut = "albino"
	var r2 = Breed.go(g, h1.id, h2.id)
	M.force_mut = ""
	check(r2.ok and "albino" in r2.ch.gn.mut and r2.ch.coat == "#f4f2ee" and r2.ch.gn.get("newMut", "") == "albino", "now and then a mutation: an albino")
	# a new breed: three marks held for three generations, one a true oddity
	var mk = func(sp: String, gen: int, par) -> Dictionary:
		var c = Mounts.roll(sp); var G = Breed.genes(c)
		G.pat = "dapple"; G.ws = 1; G.glow = "#7af0d0"; G.eg = 1; G.gen = gen; G.p = par
		c.bond = 0.5
		return c
	var gp1 = mk.call("pegasus", 0, null); var gp2 = mk.call("pegasus", 0, null); var gp3 = mk.call("pegasus", 0, null); var gp4 = mk.call("pegasus", 0, null)
	for c in [gp1, gp2, gp3, gp4]: Breed.ped_put(g, c)
	var pa = mk.call("pegasus", 2, [gp1.id, gp2.id]); var pb = mk.call("pegasus", 2, [gp3.id, gp4.id])
	C.beast.append(pa); C.beast.append(pb)
	var r3 = Breed.go(g, pa.id, pb.id)
	check(r3.ok and r3.breed != null and r3.ch.gn.br == r3.breed.id, "three generations holding glowing, shining-eyed, broad-winged pegasi found a new breed: the %s" % (r3.breed.n if r3.ok and r3.breed != null else "?"))
	check(Breed.records(g).size() == 1 and Breed.breed_of(g, r3.ch) != null, "it goes on record")
	var Bp = Breed.ped(g)
	check(Bp.ped.has(r3.ch.id) and Bp.ped[r3.ch.id].p == [pa.id, pb.id], "the lineage is kept")
	# temperament, flight endurance, turning, wind and thermals
	var peg = Mounts.roll("pegasus"); C.beast.append(peg); C.act = peg.id
	Breed.genes(peg).tmp = "protective"
	M.call_mount(); await frames(1)
	check(absf(M.hurt_mul() - 0.92) < 0.001, "a protective mount: 8% less damage")
	var w1 = M.wing_max()
	Breed.genes(peg).st.fen += 30
	check(M.wing_max() > w1, "flight endurance follows its genes")
	p.jy = 10.0; p.vy = 0.0
	await frames(3)   # let the mount's model settle in: a long first frame lets a turn through
	p.jy = 10.0; p.vy = 0.0
	M.last_yaw = p.yaw
	var y0: float = p.yaw
	p.yaw += 1.5
	await frames(1)
	check(absf(wrapf(p.yaw - y0, -PI, PI)) < 0.5, "it turns at its own rate in the air")
	p.mv.thermals.append({"key": "t", "x": p.x, "z": p.z, "r": 7.0, "top": 30.0, "lift": 3.2, "node": Node3D.new()})
	var W = M.wind_at(p.x, p.z, 10.0)
	check(W.up > 2.0, "a thermal lifts you (%.1f)" % W.up)
	check(M.wind_name().contains("wind to the"), "the wind has a strength and a direction: " + M.wind_name())
	p.mv.thermals.back().node.free(); p.mv.thermals.pop_back()
	p.jy = 0.0; p.vy = 0.0
	M.dismount(true)
	# the pages draw
	g.stations.open("stable"); g.stations.tab = "pen"; g.stations.bsel = [h1.id, h2.id]
	await frames(2)
	g.stations.lin_id = r3.ch.id; g.stations.tab = "lin"
	await frames(2)
	g.stations.close()
	# old saves and saving
	var plain = Mounts.roll("horse"); plain.erase("gn"); C.horse.append(plain)
	g.save_now()
	var prg = Saves.load_prog(5)
	check(prg.get("brdb", {}).size() == 1 and prg.get("brd", {}).get("ped", {}).has(r3.ch.id), "breeds (shared by all your characters) and lineage save")
	var W2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Saves.world_path(5)))
	check(W2.has("brdb"), "the breed record lives in the shared world")
	Saves.delete_slot(5)
	print("BREEDTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
