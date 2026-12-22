extends Node
## Combined gates (Gates.merge, GateScape.blend, data/gates/ranks.json "mix"): two gates that tear open side by side
## run together into one mixed gate. Plain gates are untouched (same dice, same layout, same loot); a merge closes
## both and opens one gate with both themes; its landscape blends the two scenes; its rooms hold both themes' monsters;
## its hall holds both masters and it clears only when both fall; it pays both themes' materials and firsts; the
## spawner makes one by itself now and then; it survives a save. Run: -- --mixgatetest
var g
var fails := 0
const BRICK_12345_C := 3552568056   # the brick layout for seed 12345 rank C (also guarded by --gatelandtest)

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

## which theme a monster's gate model belongs to ("" if none): by the model names in themes.json
func model_theme(GT: Gates, e) -> String:
	var gm := str(e.m.get("gmodel", "")).trim_suffix("_elder")
	if gm == "": return ""
	for T in GT.TH.themes:
		for k in T.get("models", {}):
			if str(T.models[k][0]) == gm: return str(T.id)
	return ""

func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var GT: Gates = g.gates
	var MX: Dictionary = GT.R.get("mix", {})
	check(not MX.is_empty() and float(MX.get("chance", 0.0)) > 0.0 and MX.has("twin_hp") and MX.has("blend"), "ranks.json has the mix numbers (chance %.2f)" % float(MX.get("chance", 0.0)))
	# --- plain gates are untouched -------------------------------------------------------------------------------
	check(GateGen.fingerprint(GateGen.layout(12345, "C", GT.rank_info("C"))) == BRICK_12345_C, "the brick layout for a known seed is tile for tile as before")
	var plain := {"id": "x", "seed": 99, "theme": "rootwarren", "rank": "C", "scape": "glimmer_cave"}
	var d1 := RandomNumberGenerator.new(); d1.seed = 5
	var T0 := GT.mon_theme(plain, d1)
	check(T0.id == "rootwarren" and d1.randi() == (func(): var d := RandomNumberGenerator.new(); d.seed = 5; return d.randi()).call(), "a plain gate's monsters throw no extra dice (rooms fill exactly as before)")
	check(GT.mat_theme(plain, "normal", "e1_0") == "rootwarren" and not GT.is_mix(plain), "a plain gate's materials are its own theme's")
	check(GateScape.scene(plain) == GateScape.scene_by_id("glimmer_cave"), "a plain gate's landscape is its own scene, not a blend")
	check(GT.theme_name(plain) == GT.theme_info("rootwarren").name, "a plain gate keeps its name")
	# --- merging ---------------------------------------------------------------------------------------------------
	Saves.delete_slot(4)
	g.new_game(4)
	g.enter_wild()
	await frames(5)
	var p = g.player
	p.x = g.wild.gate.x - 30.0; p.z = g.wild.gate.y
	await frames(3)
	var none := {"red": false, "double": false, "mismatch": false}
	var A := GT.debug_spawn("D", "rootwarren", none)
	var Bq := GT.debug_spawn("B", "ember_foundry", {"red": true, "double": false, "mismatch": false})
	var n0: int = GT.S().list.size()
	var M := GT.merge(A, Bq)
	check(not M.is_empty() and GT.is_mix(M) and M.theme == "rootwarren" and M.theme2 == "ember_foundry", "two gates run together: %s" % GT.theme_name(M))
	check(M.rank == "B" and M.shown == "B" and M.red and not M.double, "the higher rank wins (B), red because one was")
	check(A.state == "merged" and Bq.state == "merged" and M.state == "open" and GT.S().list.size() == n0 + 1, "both old gates close as merged; one new gate stands")
	var el: Array = GT.rank_info("B").enemy_level
	check(int(M.lv) >= int(el[0]) and int(M.lv) <= int(el[1]) and M.x == A.x and M.z == A.z, "it stands where the first stood, monsters at rank B's level (%d)" % int(M.lv))
	check(int(M.gen) == Gates.GEN and int(M.mix) == 1, "it carries gen %d and mix 1" % Gates.GEN)
	var S1 := GT.debug_spawn("C", "bone_ossuary", none); var S2 := GT.debug_spawn("C", "bone_ossuary", none)
	var MS := GT.merge(S1, S2)
	check(not MS.is_empty() and MS.theme2 != MS.theme and "C" in GT.theme_info(MS.theme2).ranks, "the same theme twice: the second side takes another (%s)" % str(MS.get("theme2", "")))
	var R1 := GT.debug_spawn("E", "drowned_crypt", none); var R2 := GT.debug_spawn("S", "riftbreach", none)
	var MR := GT.merge(R1, R2)
	check(not MR.is_empty() and MR.rank == "S" and MR.theme2 == "riftbreach", "an S Riftbreach runs into an E gate: rank S, %s" % GT.theme_name(MR))
	# --- landscapes ------------------------------------------------------------------------------------------------
	var styled := 0; var same := true
	for i in 300:
		var sd := 5000 + i * 101
		var s1 := GateScape.pick(sd, "B", "rootwarren")
		var s2 := GateScape.pick_mix(sd, s1, "ember_foundry")
		if s1 == "": same = same and s2 == ""; continue
		styled += 1
		var a := GateScape.scene_by_id(s1); var b := GateScape.scene_by_id(s2)
		if b.is_empty() or b.style != a.style or (b.has("themes") and not "ember_foundry" in b.themes): same = false
		if s2 != GateScape.pick_mix(sd, s1, "ember_foundry"): same = false
	check(same and styled > 100, "the second scene always shares the first's style and suits the second theme (%d of 300 natural)" % styled)
	var BL := GateScape.blend(GateScape.scene_by_id("sunken_glade"), GateScape.scene_by_id("ashen_waste"))
	var SG := GateScape.scene_by_id("sunken_glade"); var AW := GateScape.scene_by_id("ashen_waste")
	var fog_mid := Color(BL.fog).r > minf(Color(SG.fog).r, Color(AW.fog).r) - 0.01 and Color(BL.fog).r < maxf(Color(SG.fog).r, Color(AW.fog).r) + 0.01
	check(BL.style == "outdoor" and BL.wall == SG.wall and BL.floor == AW.floor and fog_mid, "a blend: the first's walls, the second's ground, the fog between")
	check(str(BL.sky.top) != str(SG.sky.top) or str(SG.sky.top) == str(AW.sky.top), "its sky lies between the two")
	var nE := int(BL.edge.size()); var srcE := int(SG.get("edge", []).size()) + int(AW.get("edge", []).size())
	check(nE == srcE and BL.land.has("edge"), "growing and lying things from both scenes (%d edge kinds)" % nE)
	check(GateScape.data().scenes.all(func(s): return not str(s.id).contains("+")), "no blend leaks into the scene list (scene ids stay save data)")
	# --- inside, in every style ---------------------------------------------------------------------------------
	var firsts_before: Array = GT.S().get("firsts", {}).get("theme", []).duplicate()
	var cases := [["", "built"], ["root_hollow", "cave"], ["sunken_glade", "outdoor"], ["dream_shore", "dimension"]]
	var killed_once := false
	for cs in cases:
		p.x += 200.0
		await frames(2)
		var a1 := GT.debug_spawn("C", "rootwarren", none)
		var b1 := GT.debug_spawn("C", "drowned_crypt" if cs[1] != "built" else "ember_foundry", none)
		var MQ := GT.merge(a1, b1)
		if cs[0] != "":
			MQ.scape = cs[0]; MQ.scape2 = GateScape.pick_mix(int(MQ.seed), cs[0], str(MQ.theme2))
		else:
			MQ.scape = ""; MQ.scape2 = ""
		GT.enter(MQ)
		await frames(4)
		var L: Dictionary = GT.D
		check(g.in_cave and MQ.state == "inside" and L.get("ok", false), "%s: you step into the mixed gate (%d rooms)" % [cs[1], L.rooms.size()])
		var SC := GateScape.scene(MQ)
		if cs[0] != "": check(SC.has("mixed") and SC.style == cs[1], "%s: its landscape is %s" % [cs[1], str(SC.get("name", ""))])
		var by := {}
		for e in g.enemies:
			if e.has_meta("gboss"): continue
			var t := model_theme(GT, e)
			by[t] = int(by.get(t, 0)) + 1
		check(int(by.get(str(MQ.theme), 0)) > 0 and int(by.get(str(MQ.theme2), 0)) > 0, "%s: both themes' monsters inside %s" % [cs[1], str(by)])
		var bosses: Array = g.enemies.filter(func(e): return e.has_meta("gboss"))
		var names: Array = bosses.map(func(e): return str(e.m.name))
		check(bosses.size() == 2 and GT.theme_info(MQ.theme).boss in names and GT.theme_info(MQ.theme2).boss in names, "%s: both masters wait in the hall: %s" % [cs[1], str(names)])
		check(GT.title().contains(GT.theme_info(MQ.theme).name) and GT.title().contains(GT.theme_info(MQ.theme2).name), "%s: the HUD names both" % cs[1])
		var stuck := 0
		for e in g.enemies: if g.dun.is_wall(e.x, e.z): stuck += 1
		check(stuck == 0, "%s: every monster on open ground" % cs[1])
		await frames(20)
		if not killed_once:   # the fight: one master down, the other fights on; both down, the gate clears
			killed_once = true
			GT.debug_to_boss()
			var b0: Enemy = bosses[0]; var b2: Enemy = bosses[1]
			b0.dormant = false; b0.aggro = true
			if b0 == g.guard: g.on_boss_wake(b0)
			await frames(3)
			check(not b2.dormant, "the second master wakes with the first")
			var had_guard: bool = g.guard != null and g.guard in bosses
			check(GT.masters() == bosses, "the HUD has a bar for each of the two masters")
			var first: Enemy = g.guard if g.guard in bosses else b0
			var other: Enemy = b2 if first == b0 else b0
			first.hp = 0.0
			await frames(4)
			check(MQ.state == "inside" and g.guard == other and g.boss_fight, "one master falls: the gate holds, %s takes the bar" % other.m.name)
			check(GT.masters() == [other], "one bar is left, the survivor's")
			check(had_guard, "the boss bar had one of the two masters to start with")
			other.hp = 0.0
			await frames(4)
			check(MQ.state == "cleared" and GT.banner == "GATE CLEARED" or GT.banner_art, "both fall: GATE CLEARED")
			var F: Dictionary = GT.S().firsts
			check(MQ.theme in F.theme and MQ.theme2 in F.theme and MQ.first.has("theme2"), "both themes count as cleared (firsts: %s, before %s)" % [str(F.theme), str(firsts_before)])
			check(("%s:%s" % [MQ.rank, MQ.theme2]) in F.pair, "both themes' Guild pairs are kept")
			check(str(GT.S().last.get("theme2", "")) == str(MQ.theme2), "the Journal's last clear remembers both themes")
			check(GT.card_lines(MQ, GT.stats(MQ), L.rooms.size(), 1)[0][0].contains(GT.theme_info(MQ.theme2).name), "the clear card names both")
		GT.leave()
		await frames(4)
		check(g.in_wild and not g.in_cave and not GateScape._on, "%s: you come back out" % cs[1])
	# --- loot from both themes -----------------------------------------------------------------------------------
	var m1: String = GT.loot_data().theme.rootwarren; var m2: String = GT.loot_data().theme.ember_foundry
	var got := {m1: 0, m2: 0}
	for i in 6:
		var x1 := GT.debug_spawn("B", "rootwarren", none); var x2 := GT.debug_spawn("B", "ember_foundry", none)
		var XQ := GT.merge(x1, x2)
		XQ.first = {"rank": true, "theme": true, "theme2": true}
		var out := GT.sim_clear(XQ)
		for id in [m1, m2]: got[id] += int(out.mats.get(id, 0))
	check(got[m1] > 0 and got[m2] > 0, "a mixed gate pays both themes' materials (%s %d, %s %d)" % [m1, got[m1], m2, got[m2]])
	var PQ := GT.debug_spawn("B", "rootwarren", none)
	var pb := GT.roll_loot(PQ, "boss", "boss")
	check(not pb.mats.has(m2), "a plain gate's master pays only its own theme")
	# --- the spawner makes them by itself ---------------------------------------------------------------------
	for q in GT.open_gates().duplicate(): GT.close_gate(q, "admin")
	p.x += 300.0
	await frames(2)
	var host := GT.debug_spawn("C", "bone_ossuary", none)
	var made := GT._mix_spawn(p)
	check(not made.is_empty() and GT.is_mix(made) and host.state == "merged" and Vector2(made.x - host.x, made.z - host.z).length() < 0.01, "a new gate tears open beside an untouched one and they run together (%s)" % GT.theme_name(made))
	var used := GT.debug_spawn("C", "rootwarren", none); used.runs = 1
	for q in GT.open_gates().duplicate():
		if q != used: GT.close_gate(q, "admin")
	check(GT._mix_spawn(p).is_empty() and used.state == "open", "a gate someone has been inside never merges (its progress is kept)")
	for q in GT.open_gates().duplicate(): GT.close_gate(q, "admin")
	# --- saved and loaded --------------------------------------------------------------------------------------
	var h1 := GT.debug_spawn("A", "rimefrost_hollow", none); var h2 := GT.debug_spawn("A", "rootwarren", none)
	var SV := GT.merge(h1, h2)
	var sid := str(SV.id)
	g.save_now()
	await frames(2)
	g.to_title(); g.continue_game(4)
	await frames(5)
	var back = GT._by_id(sid)
	check(back != null and GT.is_mix(back) and str(back.theme2) == "rootwarren" and str(back.get("scape2", "")) == str(SV.get("scape2", "")), "a mixed gate keeps both themes and both scenes through a save")
	Saves.delete_slot(4)
	print("MIXGATETEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	g.get_tree().quit()
