extends Node
## Play-test round 3 (22 Dec 2026): you can always walk off a mountainside or away from a giant, what a ruin or the
## Sanctum holds goes when you do, bounties wait on open ground, one Sleeper's pit a floor, the Vault's door faces you,
## snow only on cold mountains, and the clouds close in rain. Run: -- --playfix4test
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func hold_still() -> void:
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	g.player.hp = g.player.max_hp


## walk 12 m one way in the game's own steps; how far you got
func walk(from: Vector2, a: float, n := 120) -> float:
	var p = g.player; p.x = from.x; p.z = from.y; p.jy = 0.0; p.vy = 0.0
	for i in n: p.mv._mv(cos(a) * 0.1, sin(a) * 0.1)
	return Vector2(p.x - from.x, p.z - from.y).length()


func _ready() -> void:
	g = get_parent()
	Saves.delete_slot(5); g.new_game(5); g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player; var M: Move = p.mv; var W: Wild = g.wild; var R: float = p.RADIUS
	g.enter_wild(); await frames(3)
	# ---- over the top of a cliff on W alone, and on from there
	var rng := RandomNumberGenerator.new(); rng.seed = 4
	var tried := 0; var landed := 0; var rooted := 0; var off := 0
	for k in 90:
		if tried >= 20: break
		var ci := rng.randi_range(700, 5300) / Wild.CH * Wild.CH; var cj := rng.randi_range(700, 5300) / Wild.CH * Wild.CH
		var x := -1; var z := 0
		for i in Wild.CH * Wild.CH:
			var xx := ci + i % Wild.CH; var zz := cj + i / Wild.CH
			if i % Wild.CH > 0 and W.tile(xx, zz) == Wild.T_CLIFF and not W.tile_wall(xx - 1, zz) and not W.collide(xx - 0.3, zz + 0.5, R): x = xx; z = zz; break
		if x < 0: continue
		tried += 1
		p.x = x - 0.3; p.z = z + 0.5; p.yaw = -PI / 2.0; p.jy = 0.0; p.vy = 0.0; p.stam = 100.0; p.exh = false; M.launch = Vector2.ZERO; M.vlt = Vector2.ZERO
		M.climb_start({"fx": 1.0, "fz": 0.0}); M.force_fwd = true
		for i in 400:
			p.stam = 100.0; p.exh = false
			if not M.tick(0.02, 1.0, 0.0, 0.08): M._mv(0.08, 0.0)
			if M.cl.is_empty() and p.jy > 0.0: p.vy -= p.GRAV * 0.02; p.jy = maxf(0.0, p.jy + p.vy * 0.02)
			if M.cl.is_empty() and p.jy == 0.0 and i > 50: break
		M.force_fwd = false; M.climb_end()
		if not W.is_wall(p.x, p.z): continue
		landed += 1
		var at := Vector2(p.x, p.z); var best := 0.0; var out := false
		for a in 8:
			best = maxf(best, walk(at, a * TAU / 8.0, 400))
			if not W.collide(p.x, p.z, R): out = true
		if best < 1.0: rooted += 1
		if out: off += 1
	check(landed >= 5 and rooted == 0, "down on the mountainside you can walk (%d cliffs climbed, %d ended on top, %d rooted)" % [tried, landed, rooted])
	check(off >= landed - 1, "and walk off it onto open ground (%d of %d)" % [off, landed])
	# ---- snow on the cold mountains, none on the desert's
	var snow := {}
	for who in [["desert", "sandhaven"], ["frost", "frosthelm"]]:
		var K: Dictionary = Realms.K[who[1]]; var top := Vector2.ZERO; var hi := 0.0
		for i in 400:
			if hi > 13.0: break
			var q := Vector2(float(K.x) - 300.0 + i % 20 * 30.0, float(K.z) - 300.0 + i / 20 * 30.0)
			if Wild.land_at(q.x, q.y) != who[0]: continue
			W.get_data(floori(q.x) / Wild.CH, floori(q.y) / Wild.CH)
			if W.height(q.x, q.y) > hi: hi = W.height(q.x, q.y); top = q
		W._build_job(floori(top.x) / Wild.CH, floori(top.y) / Wild.CH, W.epoch)
		W.mtx.lock(); var made: Dictionary = W.done_q.pop_back()[2]; W.mtx.unlock()
		snow[who[0]] = [hi, 0.0]
		for uv: Vector2 in made.lg[Wild.LANDK.find(who[0])][2]: snow[who[0]][1] = maxf(snow[who[0]][1], uv.x)
	check(snow.desert[0] > 12.0 and snow.desert[1] == 0.0 and snow.frost[0] > 12.0 and snow.frost[1] > 0.5, "snow on the frost's mountains, none on the desert's (height and snow: %s)" % snow)
	# ---- but never into a tree, a rock or a wall from open ground
	var into := 0; var seen := 0
	for k in 20000:
		if seen >= 60: break
		var x := int(W.gate.x) - 6 - rng.randi_range(0, 260); var z := int(W.gate.y) + rng.randi_range(-130, 130)
		if not W.tile_wall(x, z) or W.tile_wall(x - 2, z) or W.collide(x - 1.5, z + 0.5, R): continue
		seen += 1; walk(Vector2(x - 1.5, z + 0.5), 0.0, 30)
		if W.collide(p.x, p.z, R): into += 1
	check(seen >= 30 and into == 0, "from open ground a tree, a rock or a wall still stops you (%d walked at)" % seen)
	# ---- pushed by a giant: never into something solid
	var V: Vast = g.vast
	for id in ["face", "sword", "ribs"]:
		var c := V.site(id); var bad := 0; var pushed := 0; var S0: Dictionary = Vast.GSITE[id]
		p.x = c.x + 90.0; p.z = c.y
		for i in 40:
			await frames(1); hold_still()
			if V.stat.get(id) != null: break
		var rr: float = {"face": 69.5, "sword": 41.5, "ribs": 0.62 * float(S0.sc)}[id]
		for i in 180:
			var a := i * TAU / 180.0
			var q := c + Vector2.from_angle(a) * rr
			if W.collide(q.x, q.y, R): continue
			p.x = q.x; p.z = q.y; p.jy = 0.0
			V._stat_tick(0.016, p)
			if Vector2(p.x, p.z).distance_to(q) > 0.01:
				pushed += 1
				if W.collide(p.x, p.z, R): bad += 1
		check(V.stat.get(id) != null and (pushed > 0 or id == "ribs") and bad == 0, "%s pushes you back, never into a tree or a rock (%d pushes, %d stuck)" % [id, pushed, bad])
	# ---- bounties and bandit camps wait where you can walk
	var P: Array = (Realms.caves + Realms.ruins).filter(func(q): return q.bk in ["plains", "forest", "frost", "hell", "divine", "desert"])
	var shut := 0; var moved := 0; var n := 0
	for i in range(0, P.size(), 6):
		var q0 := SafeZone.out(g, Vector2(P[i].x + 20.5, P[i].z + 20.5))
		var q1: Vector2 = g.lemon.open_near(q0); n += 1
		if not g.lemon.open_at(q1): shut += 1
		if q1 != q0: moved += 1
	check(shut == 0, "a bounty or camp by a cave or ruin stands on open ground (%d looked at, %d moved)" % [n, moved])
	var G: Dictionary = g.quests.gd()
	for t in ["bounty", "bandit"]:
		G.q = [{"id": "pf4" + t, "t": t, "r": 0, "have": 0, "bk": "plains", "x": 3016, "z": 4003, "n": 1, "nm": "Skarn the Cruel", "txt": "", "coins": 1, "pts": 1, "item": -1}]
		hold_still(); p.x = 3016.0; p.z = 3990.0
		g.quests._bounties()
		var L: Array = g.enemies.filter(func(e): return e.has_meta("bounty") or e.has_meta("bcamp"))
		check(not L.is_empty() and L.all(func(e): return not W.is_wall(e.x, e.z)), "%s at (3016, 4003), once inside a cliff: %d on open ground" % [t, L.size()])
	G.q = []
	# ---- the Sanctum's statues and a ruin's puzzle go when you do
	g.enter_town(false); await frames(3)
	var kids: int = g.structs.get_child_count()
	for i in 2:
		g.div.enter("sanctum"); await frames(2)
		check(g.dun.get_children().filter(func(c): return c.find_children("*", "Folk", true, false).size() > 0).size() == 11, "eleven statues in the Sanctum (visit %d)" % (i + 1))
		g.structs.back(); await frames(3)
	check(g.structs.get_child_count() == kids and g.dun.get_children().all(func(c): return c.name.begins_with("Folk") or c.find_children("*", "Folk", true, false).is_empty()), "and none of them follow you out")
	var ruins: Array = Structs.by.keys().filter(func(id): return Structs.T[Structs.by[id].t].has("in") and not Structs.T[Structs.by[id].t].has("locked"))
	var died := 0; var left := 0
	for id in ruins.slice(0, 6):
		g.structs.enter(id); await frames(2)
		if g.structs.inside.is_empty(): continue
		died += 1; p.hp = 0.0; g.die(); await frames(3)
		if g.structs.get_child_count() != kids or not g.structs.inside.is_empty(): left += 1
	check(died >= 3 and left == 0, "die in a ruin and its stairs, writings and puzzle don't stand in Aldmoor (%d deaths)" % died)
	# ---- one pit a floor, never in the lord's hall
	var pits := 0; var hall := 0; var f := 3
	while pits < 5 and f < 90:
		if g.deep.sleeper_here(f):
			g.floor_n = f; g.start_floor(); await frames(1)
			var S = g.deep.sl
			if S != null:
				pits += 1
				var B: Dictionary = g.extras.boss_room
				if S.x > B.x and S.x < B.x + B.w and S.z > B.z and S.z < B.z + B.h: hall += 1
		f += 1
	check(pits >= 3 and hall == 0, "the Sleeper's pit is never in the lord's hall (%d floors)" % pits)
	# ---- the Vault on floor 1 opens towards you
	g.floor_n = 1; g.start_floor(); await frames(2)
	var va: Dictionary = g.pickups.filter(func(q): return q.kind == "vault")[0]
	var face: Vector3 = va.node.global_transform.basis.z.normalized()
	check(face.dot(Vector3(p.x - va.x, 0, p.z - va.z).normalized()) > 0.95, "the Vault on floor 1 has its door towards where you come in")
	# ---- rain and snow come out of a closed sky
	g.enter_wild(); await frames(2)
	g.sky.force_wx = "rain"; g.sky.wx_k = 1.0; g.sky.tick(0.01)
	check(float(g.sky.sky_mat.get_shader_parameter("cloud")) >= 1.2, "no blue holes in a rain sky (%.2f)" % float(g.sky.sky_mat.get_shader_parameter("cloud")))
	print("PLAYFIX4TEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(0 if fails == 0 else 1)
