extends Node
## Gate rewards (Phase 5, data/gates/materials.json): the gate materials in the Pouch's list, seeded loot tables for
## monsters, elites, chests, seams of ore, the master and the clear chest, rarity by rank, red gates, gates that lie
## about their rank, first clears, the double dungeon's hidden master, and the plan's loot test (1,000 clears a rank,
## averages printed for tuning). Run: -- --gateloottest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n:
		g.player.hp = g.player.max_hp   # the test hunter doesn't die
		await get_tree().process_frame

func have(id: String) -> int: return int(g.player.mats.get(id, 0))

func slay(e) -> void:
	e.dormant = false; e.aggro = true
	g.hit(e, 1.0e12, {"name": "ability"}, true)

func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var GT: Gates = g.gates
	Saves.delete_slot(4)
	g.new_game(4)
	g.enter_wild()
	await frames(5)
	var p = g.player
	p.x = g.wild.gate.x - 30.0; p.z = g.wild.gate.y
	await frames(3)
	var LD := Gates.loot_data()
	var none := {"red": false, "double": false, "mismatch": false}

	# the materials exist, whole, and belong to no land
	var KEYS := ["id", "n", "b", "line", "role", "t", "rar", "lv", "c", "pats", "mods", "fx", "el", "no"]
	var all_ok := true
	for M in LD.mats:
		var m: Dictionary = g.craft.MATI.get(M.id, {})
		if m.is_empty() or m.b != "gate" or not KEYS.all(func(k): return m.has(k)) or not m.role in ["body", "core", "infuse"] or not g.craft.MATI.has(M.like) or (m.role != "infuse" and m.pats.is_empty()): all_ok = false; print("  bad material: ", M.id)
	check(all_ok and LD.mats.size() >= 21, "%d gate materials in the Pouch's list, each whole, each crafting like a real material" % LD.mats.size())
	var refs_ok := true
	for rk in GT.RANKS:
		var BR: Dictionary = LD.by_rank[rk]
		for id in [BR.core, BR.rare] + BR.ore.map(func(o): return o[0]):
			if not g.craft.MATI.has(id): refs_ok = false; print("  unknown id: ", id)
	for T in GT.TH.themes:
		if not g.craft.MATI.has(LD.theme.get(T.id, "")): refs_ok = false; print("  no theme material: ", T.id)
	check(refs_ok, "every rank's core, rare and ores and every theme's material is a real material")

	# seeded: the same source in the same gate always pays the same
	var q := {"rank": "C", "shown": "C", "theme": "rootwarren", "seed": 4242, "lv": 25, "red": false, "double": false, "mismatch": false}
	var same := true; var differs := false
	for i in 50:
		var a := GT.roll_loot(q, "chest", "c%d_0" % i); var b := GT.roll_loot(q, "chest", "c%d_0" % i)
		if a != b: same = false
		if a != GT.roll_loot(q, "chest", "c%d_0" % (i + 1)): differs = true
	check(same and differs, "loot is rolled from the gate's seed and the source's id: the same chest pays the same")
	# rarity by rank
	var top := {}
	for rk in GT.RANKS:
		var qq := q.duplicate(); qq.rank = rk; top[rk] = 0
		for i in 400:
			for table in ["chest", "boss", "elite", "reward", "hidden"]:
				for r in GT.roll_loot(qq, table, "t%d" % i).gear: top[rk] = maxi(top[rk], int(r))
	check(top.E == 1 and top.D == 2 and top.C == 3 and top.B == 3 and top.A == 4 and top.S == 4, "best gear by rank: E Uncommon, D Rare, C and B Epic, A and S Legendary (%s)" % str(top))
	# the master's core: 1 + rank, red gates half as much again
	var qs := q.duplicate(); qs.rank = "S"
	var qr := qs.duplicate(); qr.red = true
	var core_s: String = LD.by_rank.S.core
	check(int(GT.roll_loot(qs, "boss", "boss").mats[core_s]) == 6 and int(GT.roll_loot(qr, "boss", "boss").mats[core_s]) == 9, "an S master drops 6 Sovereign Gate Hearts; a red one 9")
	var cg := int(GT.roll_clear(qs).coins); var cr := int(GT.roll_clear(qr).coins)
	check(cr == roundi(cg * float(LD.red_mul)), "a red gate's clear chest holds %sx the coins (%d against %d)" % [str(LD.red_mul), cr, cg])
	var qrc := q.duplicate(); qrc.red = true
	var tot_r := 0
	for i in 600: tot_r += int(GT.roll_loot(qrc, "hidden", "h%d" % i).mats[LD.by_rank.C.rare])
	check(tot_r > 600 * 1.38 and tot_r < 600 * 1.62, "a red gate's single drops are 1 or 2, half and half (%.2f on average)" % (tot_r / 600.0))
	# a gate that lies about its rank pays the truth
	var qm := q.duplicate(); qm.shown = "D"; qm.mismatch = true
	check(GT.roll_loot(qm, "boss", "boss").mats.has(LD.by_rank.C.core), "a rank C gate shown as D pays rank C's Gatestone")

	# --- in play: a rank B Drowned Crypt (always has a seam of ore)
	var Q := GT.debug_spawn("B", "drowned_crypt", none)
	GT.enter(Q)
	await frames(5)
	var theme_mat: String = LD.theme.drowned_crypt
	var ores: Array = g.pickups.filter(func(x): return x.kind == "ore")
	var mroom: int = GT.D.rooms.filter(func(r): return r.kind == "mining").size()
	check(mroom >= 1 and ores.size() >= mroom * int(LD.node.per_room[0]), "%d seam%s of ore in %d mining room%s" % [ores.size(), "" if ores.size() == 1 else "s", mroom, "" if mroom == 1 else "s"])
	var o: Dictionary = ores[0]
	p.x = o.x + 0.4; p.z = o.z
	await frames(3)
	check(g.near_pick == o, "standing by a seam offers to mine it")
	var B: Dictionary = g.base.B()
	B.t.erase("pick")
	g._interact_rest()
	check(have(o.mat) == 0 and int(Q.mined.get(o.gore, 0)) == 0, "no Pickaxe, no ore")
	B.t["pick"] = {"l": 0, "d": 50}
	g._interact_rest()
	check(have(o.mat) == 0, "a Flint Pickaxe is too soft for rank B's seams (needs %s)" % Base.BTIER[int(LD.by_rank.B.pick)])
	B.t["pick"] = {"l": 5, "d": 50}
	g._interact_rest()
	check(have(o.mat) >= 1 and int(B.t.pick.d) == 49 and int(Q.mined[o.gore]) == 1, "one swing: %d %s, and the Pickaxe wears" % [have(o.mat), o.n])
	for i in int(LD.node.strikes) - 1:
		await frames(2); g._interact_rest()
	await frames(2)
	check(not o in g.pickups and have(o.mat) >= int(LD.node.strikes), "after %d swings the seam is spent (%d %s)" % [LD.node.strikes, have(o.mat), o.n])
	# a treasure chest: gear on the floor, the theme's material in the Pouch
	var ch: Array = g.pickups.filter(func(x): return x.kind == "chest" and str(x.get("gchest", "")).begins_with("c"))
	var c0: Dictionary = ch[0]
	var want := GT.roll_loot(Q, "chest", c0.gchest)
	var t0 := have(theme_mat); var items0: int = g.pickups.filter(func(x): return x.kind == "item").size()
	p.x = c0.x + 0.5; p.z = c0.z + 0.5
	await frames(3)
	g._interact_rest()
	for x in g.pickups.duplicate():   # any chest may also hold an Anelse Blade or the Riftcaller (1 in 40): not part of the gate's table
		if x.kind == "item" and (x.it.has("sb") or x.it.has("myth")): g.pickups.erase(x); x.node.queue_free()
	var items1: int = g.pickups.filter(func(x): return x.kind == "item").size()
	check(c0.gchest in Q.opened and items1 - items0 == want.gear.size() and have(theme_mat) - t0 == int(want.mats[theme_mat]), "a treasure chest pays its table: %d gear, %d Silt-pearl" % [want.gear.size(), want.mats[theme_mat]])
	var gear: Array = g.pickups.filter(func(x): return x.kind == "item").map(func(x): return int(x.it.rar))
	check(gear.all(func(r): return r <= 3), "nothing in a rank B chest is better than Epic (%s)" % str(gear))
	# an elite always drops the theme's material
	var el: Array = g.enemies.filter(func(e): return e.has_meta("elite"))
	t0 = have(theme_mat)
	var k0 := int(Q.stats.kills)
	slay(el[0]); await frames(3)
	check(have(theme_mat) > t0 and int(Q.stats.kills) == k0 + 1, "an elite drops the theme's material")
	# leave and come back: the spent seam stays spent
	GT.leave(); await frames(3)
	GT.enter(Q); await frames(4)
	check(g.pickups.filter(func(x): return x.kind == "ore" and x.gore == o.gore).is_empty() and g.pickups.filter(func(x): return x.kind == "ore").size() == ores.size() - 1, "back inside, the spent seam is still gone")
	# the master: its cores, then the hoard
	var core_b: String = LD.by_rank.B.core
	var boss = g.enemies.filter(func(e): return e.has_meta("gboss"))[0]
	GT.debug_to_boss(); await frames(2)
	var c_before := have(core_b)
	var xp0 := float(Skills.sk(g).xp) + float(Skills.sk(g).L) * 1.0e12
	var coins0: int = g.pickups.filter(func(x): return x.kind == "coin").size()
	slay(boss); await frames(4)
	var xp1 := float(Skills.sk(g).xp) + float(Skills.sk(g).L) * 1.0e12
	check(Q.state == "cleared" and Q.first.rank and Q.first.theme, "the save's first rank B clear, and first Drowned Crypt")
	var CL := GT.roll_clear(Q)
	var want_core: int = 1 + GT.rank_index("B") + int(CL.mats[core_b])
	check(have(core_b) - c_before == want_core and int(CL.mats[core_b]) == 2 + GT.rank_index("B"), "the master drops %d Gate Crystals, and the first-clear bonus %d more, paid as it falls" % [1 + GT.rank_index("B"), CL.mats[core_b]])
	check(g.pickups.filter(func(x): return x.kind == "coin").size() > coins0 and xp1 > xp0 and int(CL.coins) > 0, "with the clear's coins (%d) and EXP" % int(CL.coins))
	var rw: Array = g.pickups.filter(func(x): return x.kind == "chest" and x.get("gchest", "") == "rw_0")
	c_before = have(core_b)
	p.x = rw[0].x; p.z = rw[0].z + 0.6
	await frames(3)
	g._interact_rest()
	check("rw_0" in Q.opened and have(core_b) - c_before == int(GT.roll_loot(Q, "reward", "rw_0").mats[core_b]), "the hoard's chest pays its own table (+%d)" % (have(core_b) - c_before))
	# gear from different monsters is different gear
	var names := []
	for src in ["e1_0", "e2_0", "e3_0", "e4_0"]:
		GT._pay({"mats": {}, "gear": [2], "coins": 0, "xp": 0.0}, p.x + 2.0, p.z, src)
		names.append(DB.full_name(g.pickups.back().it))
	var again: String
	GT._pay({"mats": {}, "gear": [2], "coins": 0, "xp": 0.0}, p.x + 2.0, p.z, "e1_0"); again = DB.full_name(g.pickups.back().it)
	check(names.any(func(n): return n != names[0]) and again == names[0], "each monster's gear is its own roll, and the same one every time (%s)" % ", ".join(names))
	check(int(Q.stats.coins) > 0 and float(Q.stats.xp) > 0.0 and int(Q.stats.gear) > 0, "the run's tally is kept (%d coins, %d gear, %d kills)" % [Q.stats.coins, Q.stats.gear, Q.stats.kills])
	g.save_now()
	var pr := Saves.load_prog(4)
	check(pr.gate.firsts.rank == ["B"] and pr.gate.firsts.theme == ["drowned_crypt"], "first clears are saved")
	GT.leave(); await frames(3)
	# a second rank B Drowned Crypt is no first
	var Q2 := GT.debug_spawn("B", "drowned_crypt", none)
	GT.enter(Q2); await frames(4)
	c_before = have(core_b)
	slay(g.enemies.filter(func(e): return e.has_meta("gboss"))[0]); await frames(4)
	check(not Q2.first.rank and not Q2.first.theme and have(core_b) - c_before == 1 + GT.rank_index("B"), "the second one pays no first-clear bonus (just the master's %d)" % (have(core_b) - c_before))
	GT.leave(); await frames(3)
	# the double dungeon: a hidden second master behind the cracked wall, with its own table
	var QD := GT.debug_spawn("C", "bone_ossuary", {"red": false, "double": true, "mismatch": false})
	GT.enter(QD); await frames(4)
	var hid: Array = g.enemies.filter(func(e): return e.has_meta("ghid"))
	var sec: Array = GT.D.rooms.filter(func(r): return r.kind == "secret")
	check(sec.size() == 1 and hid.size() == 1 and g.dun.room_at(hid[0].x, hid[0].z) == sec[0], "a double dungeon hides %s in its secret room" % (hid[0].m.name if not hid.is_empty() else "nobody"))
	if not hid.is_empty():
		var rare: String = LD.by_rank.C.rare
		var r0 := have(rare)
		slay(hid[0]); await frames(3)
		check(have(rare) > r0 and "hid" in QD.dead and QD.state != "cleared", "it always drops the rank's rare (%s); the gate isn't cleared by it" % g.craft.MATI[rare].n)
	GT.leave(); await frames(3)

	# --- the plan's loot test: 1,000 clears per rank, averages for tuning
	print("LOOT TEST: 1,000 simulated clears per rank (averages per clear; first-clear bonuses not counted)")
	var RN: Array = DB.RN
	for rk in GT.RANKS:
		var themes: Array = GT.TH.themes.filter(func(T): return rk in T.ranks)
		var tot := {"mats": {}, "gear": [], "coins": 0, "xp": 0.0}
		var el2: Array = GT.rank_info(rk).enemy_level
		for i in 1000:
			var T: Dictionary = themes[i % themes.size()]
			var sq := {"rank": rk, "shown": rk, "theme": T.id, "seed": 100000 + i * 7919 + GT.rank_index(rk), "lv": int((int(el2[0]) + int(el2[1])) / 2), "red": false, "double": false, "mismatch": false}
			GT._merge(tot, GT.sim_clear(sq))
		var by := [0, 0, 0, 0, 0]
		for r in tot.gear: by[int(r)] += 1
		var BR: Dictionary = LD.by_rank[rk]
		var th := 0; var ore := 0
		for id in tot.mats:
			if id in LD.theme.values(): th += int(tot.mats[id])
			elif id != BR.core and id != BR.rare: ore += int(tot.mats[id])
		print("  Rank %s: cores %.2f, rare %.2f, theme material %.1f, ore %.1f, coins %d, EXP %d, gear %.1f (%s)" % [rk,
			int(tot.mats.get(BR.core, 0)) / 1000.0, int(tot.mats.get(BR.rare, 0)) / 1000.0, th / 1000.0, ore / 1000.0, int(tot.coins / 1000), int(tot.xp / 1000.0), tot.gear.size() / 1000.0,
			", ".join(range(5).map(func(i): return "%s %.0f%%" % [RN[i], 100.0 * by[i] / maxf(1.0, tot.gear.size())]))])
		check(int(tot.mats.get(BR.core, 0)) >= 1000 * (1 + GT.rank_index(rk)) and tot.gear.size() >= 1000, "rank %s: every clear pays at least its cores and a piece of gear" % rk)
	# the Pouch and the gates' own records survive a save and a reload
	var core_n := have(core_b)
	g.save_now()
	g.to_title(); g.continue_game(4)
	await frames(4)
	var sq = GT._by_id(QD.id)
	check(core_n > 0 and have(core_b) == core_n, "Gate Crystals are still in the Pouch after a reload (%d)" % have(core_b))
	check(sq != null and "hid" in sq.dead and sq.stats.kills >= 1 and sq.mined is Dictionary and sq.get("gen", 0) == Gates.GEN, "and the gate keeps its kills, seams and tally")
	Saves.delete_slot(4)
	print("GATELOOTTEST OK (0 failed)" if fails == 0 else "GATELOOTTEST FAILED (%d failed)" % fails)
	get_tree().quit()
