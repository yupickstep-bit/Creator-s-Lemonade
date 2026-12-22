extends Node
## The dungeon behind a gate (Phase 3: scripts/gate_gen.gd, Gates.enter/leave): the same seed always gives the
## same layout; 500 layouts per rank are all sound; stepping through, fighting, opening a chest, leaving and coming
## back; saving inside; a red gate holding you in; killing the master clears the gate. Run: -- --gatedungeontest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var GT: Gates = g.gates
	# --- layouts -------------------------------------------------------------------------------------------
	var ri := GT.rank_info("C")
	var f0 := GateGen.fingerprint(GateGen.layout(12345, "C", ri))
	var same := true
	for i in 100:
		if GateGen.fingerprint(GateGen.layout(12345, "C", ri)) != f0: same = false
	check(same, "the same seed gives the same dungeon, 100 times out of 100")
	check(GateGen.fingerprint(GateGen.layout(12346, "C", ri)) != f0, "and another seed gives another")
	var t0 := Time.get_ticks_msec()
	for rk in GT.RANKS:
		var R := GT.rank_info(rk)
		var bad: Array = []; var secrets := 0; var loops := 0; var biggest := 0; var retries := 0
		for i in 500:
			var s := 1000 + i * 7919
			var L := GateGen.layout(s, rk, R)
			var why := "" if L.get("ok", false) else "couldn't be built"
			if why == "": why = GateGen.check(L)
			if why == "":
				var K := {}
				for r in L.rooms: K[r.kind] = int(K.get(r.kind, 0)) + 1
				var n: int = L.rooms.size() - int(K.get("secret", 0))
				if n < int(R.rooms[0]) or n > int(R.rooms[1]): why = "%d rooms" % n
				elif K.get("start", 0) != 1 or K.get("boss", 0) != 1: why = "start/boss count"
				elif (K.get("preboss", 0) == 1) != (GT.rank_index(rk) >= 3): why = "pre-boss rest"
				elif int(K.get("elite", 0)) > int(R.elites[1]): why = "too many elites"
				elif int(K.get("treasure", 0)) < 1: why = "no treasure"
				elif int(K.get("combat", 0)) < 1: why = "no fights"
				secrets += int(K.get("secret", 0)); retries += int(L.attempt)
				if L.links.size() > L.rooms.size() - 1: loops += 1
				biggest = maxi(biggest, int(L.N))
			if why != "": bad.append("seed %d: %s" % [s, why])
		check(bad.is_empty(), "rank %s: 500 dungeons, every one sound (%d secret rooms, %d with loops, up to %d tiles across, %d retries)%s" % [rk, secrets, loops, biggest, retries, "" if bad.is_empty() else " FAILED: " + str(bad.slice(0, 5))])
		if GT.rank_index(rk) >= 3: check(loops > 400, "rank %s has loops (%d of 500)" % [rk, loops])
		else: check(loops == 0, "rank %s has no loops" % rk)
	print("  (3000 layouts in %.1f s)" % ((Time.get_ticks_msec() - t0) / 1000.0))
	# --- stepping through --------------------------------------------------------------------------------
	Saves.delete_slot(4)
	g.new_game(4)
	g.enter_wild()
	await frames(5)
	var p = g.player
	p.x = g.wild.gate.x - 30.0; p.z = g.wild.gate.y
	await frames(3)
	var none := {"red": false, "double": false, "mismatch": false}
	var Q := GT.debug_spawn("E", "rootwarren", none)
	var stood := Vector2(Q.x, Q.z + 1.0)
	p.x = stood.x; p.z = stood.y
	await frames(3)
	g.interact()
	await frames(2)
	g.stations.act("gatego", Q.id)
	await frames(5)
	check(g.in_cave and g.cave.get("gate", "") == Q.id and not g.in_wild, "'Step through the gate' takes you inside")
	check(Q.state == "inside", "the gate is now in progress")
	var L: Dictionary = GT.D
	check(g.dun.N == L.N and g.dun.map == L.map, "the dungeon is the gate's own layout (%d rooms, %d tiles across)" % [L.rooms.size(), L.N])
	check(GateGen.fingerprint(GateGen.layout(int(Q.seed), "E", GT.rank_info("E"), int(Q.rooms))) == GateGen.fingerprint(L), "rebuilt from its seed alone")
	check(L.rooms.filter(func(r): return r.kind != "secret").size() == int(Q.rooms), "with the number of rooms its page promised (%d)" % int(Q.rooms))
	var r0 = g.dun.room_at(p.x, p.z)
	check(r0 != null and r0.kind == "start", "you arrive in the start room")
	var S0: Dictionary = L.rooms[0]
	var ex := Vector2i(int(L.exit.cx), int(L.exit.cz))
	var lane := false; var rock := false
	for d in GateGen.DIRS:
		var nb: Vector2i = ex + d
		var inr: bool = nb.x >= int(S0.x) and nb.x < int(S0.x) + int(S0.w) and nb.y >= int(S0.z) and nb.y < int(S0.z) + int(S0.h)
		if g.dun.map[nb.y * g.dun.N + nb.x] != 0: rock = true
		elif not inr: lane = true
	check(int(Q.gen) >= 4 and g.dun.room_at(ex.x + 0.5, ex.y + 0.5) == r0 and rock and not lane and ex.x != int(S0.cx) and ex.y != int(S0.cz), "the way out stands against the start room's wall, off every corridor (P3#4)")
	var dd := GateGen.door_dir(L)
	check(Vector2(-sin(p.yaw), -cos(p.yaw)).dot(Vector2(dd)) > 0.99, "and you face the room's door, not a wall")
	# a step or a roll through the way out doesn't take you out; standing in it a moment does
	p.x = ex.x + 0.5; p.z = ex.y + 0.5
	GT.inside_tick(0.1)
	check(g.in_cave, "a step into the way out doesn't throw you out")
	p.x = S0.cx + 0.5; p.z = S0.cz + 0.5
	GT.inside_tick(0.1)
	check(g.floor_n == int(Q.lv), "monsters are the gate's level (%d)" % int(Q.lv))
	var boss: Array = g.enemies.filter(func(e): return e.has_meta("gboss"))
	check(boss.size() == 1 and boss[0].dormant and g.dun.room_at(boss[0].x, boss[0].z).kind == "boss", "its master waits, asleep, in the master's hall")
	var fighters: Array = g.enemies.filter(func(e): return not e.has_meta("gboss"))
	check(fighters.size() >= 2 and fighters.all(func(e): return g.dun.room_at(e.x, e.z) != null and g.dun.room_at(e.x, e.z).kind in ["combat", "elite"]), "monster packs fill the fighting rooms (%d)" % fighters.size())
	check(fighters.all(func(e): return e.m.body in GT.theme_info("rootwarren").enemies), "and they are the theme's kinds")
	check(GT.title().begins_with("Rank E Gate · The Rootwarren"), "the top line names the gate (%s)" % GT.title())
	# kill one, open the treasure
	var victim = fighters[0]; var vkey: String = victim.get_meta("gkey")
	victim.hp = 0.0
	await frames(3)
	check(vkey in Q.dead, "a kill is remembered on the gate")
	var tr: Dictionary = L.rooms.filter(func(r): return r.kind == "treasure")[0]
	var ck: Array = g.pickups.filter(func(q): return q.kind == "chest" and q.has("gchest"))
	check(ck.size() >= 1, "the treasure room has its chest")
	for e in g.enemies: e.dormant = true; e.aggro = false; e.x = -50.0   # out of the way
	p.x = tr.cx + 0.5; p.z = tr.cz + 1.2
	await frames(4)
	g.interact()
	await frames(3)
	check(("c%d_0" % tr.i) in Q.opened, "an opened chest is remembered too")
	# leave and come back
	p.x = L.exit.cx + 0.5; p.z = L.exit.cz + 0.5
	await frames(2)
	check(g.in_cave, "the way out waits a moment")
	GT.inside_tick(1.0)
	await frames(3)
	check(g.in_wild and not g.in_cave, "the way out takes you back to the wild")
	check(Vector2(p.x - stood.x, p.z - stood.y).length() < 0.6, "where you stood")
	check(Q.state == "open" and GT.open_gates().has(Q), "the gate stays open")
	var n0: int = fighters.size()
	check(GT.ahead.get("sig", 0) == GT._ready_sig(Q), "standing by a gate, what lies behind it is being worked out already")
	GT.enter(Q)
	await frames(5)
	check(g.enemies.filter(func(e): return not e.has_meta("gboss")).size() == n0 - 1, "coming back: the same dungeon, minus the one you killed")
	check(g.pickups.filter(func(q): return q.kind == "chest" and q.get("gchest", "") == "c%d_0" % tr.i).is_empty(), "and the chest you opened stays open")
	# saving inside puts you back outside by the gate
	g.save_now()
	g.to_title(); g.continue_game(4)
	await frames(6)
	var Q2 = GT._by_id(Q.id)
	check(g.in_wild and Vector2(p.x - stood.x, p.z - stood.y).length() < 0.6, "a save made inside loads you outside, by the gate")
	check(Q2 != null and Q2.state == "open" and vkey in Q2.dead, "and the gate is still open with its kills kept")
	# a red gate holds you until its master dies; then it's cleared
	p.x = stood.x + 200.0; p.z = stood.y
	await frames(3)
	var RQ := GT.debug_spawn("E", "bone_ossuary", {"red": true, "double": false, "mismatch": false})
	GT.enter(RQ)
	await frames(5)
	var RL: Dictionary = GT.D
	p.x = RL.exit.cx + 0.5; p.z = RL.exit.cz + 0.5
	GT.inside_tick(1.0)
	await frames(4)
	check(g.in_cave, "a red gate won't let you out while its master lives")
	var caves0 := int(g.life.get("caves", 0))
	GT.debug_to_boss()
	await frames(2)
	var B0: Array = g.enemies.filter(func(e): return e.has_meta("gboss"))
	if not B0.is_empty(): B0[0].hp = 0.0
	await frames(4)
	check(RQ.state == "cleared" and GT.exits.size() == 2, "killing its master clears the gate and opens a way out in its hall")
	check(int(g.life.get("caves", 0)) == caves0 + 1, "a gate clear counts toward Spelunker")
	check(not RQ.get("first_clear", "") == "", "the first clear is recorded")
	p.x = GT.exits[1].x + 0.5; p.z = GT.exits[1].y + 0.5
	GT.inside_tick(1.0)
	await frames(4)
	check(g.in_wild, "the master's way out takes you home")
	check(RQ.state == "cleared" and not GT.open_gates().has(RQ), "and the cleared gate is gone from the wild")
	await frames(3)
	check(not GT.built.has(RQ.id), "its portal too")
	# overhead: every theme's rooms have a vault of their own, over every tile, hanging no lower than the old flat ceiling
	for th in Gates.layout_data().vaults:
		if str(th).begins_with("_"): continue
		var VQ := GT.debug_spawn("D", str(th), {"red": false, "double": false, "mismatch": false, "scape": ""})
		GT.enter(VQ); await frames(2)
		var top := 0.0; var low := 99.0; var roofed := 0
		for c in g.dun.get_children():
			if c.is_queued_for_deletion(): continue
			if c.is_in_group("gate_vault"):
				var bb: AABB = c.mesh.get_aabb(); top = maxf(top, bb.end.y); low = minf(low, bb.position.y)
			elif c is MultiMeshInstance3D and c.multimesh.mesh is PlaneMesh and c.multimesh.mesh.flip_faces: roofed += c.multimesh.instance_count
		var ground := 0
		for z in g.dun.N:
			for x in g.dun.N:
				if g.dun.wall_raw(x, z): continue
				ground += 1
				if GT.D.rooms.any(func(r): return x >= r.x and x < r.x + r.w and z >= r.z and z < r.z + r.h): roofed += 1
		check(top > g.dun.WH + 0.5 and low > g.dun.WH - 0.2 and roofed == ground, "%s: vaulted rooms (%.1f m at the crown, nothing under %.1f m), %d of %d tiles roofed" % [th, top, low, roofed, ground])
		GT.leave(); await frames(2)
	Saves.delete_slot(4)
	print("GATEDUNGEONTEST OK (0 failed)" if fails == 0 else "GATEDUNGEONTEST FAILED (%d failed)" % fails)
	get_tree().quit()
