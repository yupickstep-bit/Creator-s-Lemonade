extends Node
## Gate landscapes (scripts/gate/gate_scape.gd, data/gates/landscapes.json): caves, open-air valleys and other
## dimensions behind gates. The same gate always gets the same landscape and the same ground; 300 natural layouts
## per rank per style are all sound, with every spawn spot on open ground; old gates (no `scape`) are still brick;
## each style builds, fills, and gives the sky back when you leave. Run: -- --gatelandtest
var g
var fails := 0
const BRICK_12345_C := 3552568056   # recorded from the generator as it was before landscapes

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

## the rock is one face (RockFace): a closed line round every open tile's edge, and never far out over ground you can walk
func _rock(L: Dictionary, id: String) -> void:
	var dun = g.dun
	var N: int = dun.N
	var plain := Vector2i(int(L.secret.x), int(L.secret.z)) if not L.secret.is_empty() else Vector2i(-1, -1)
	var want := 0
	for z in N:
		for x in N:
			for d in GateGen.DIRS:
				var a: bool = not dun.wall_raw(x, z) or Vector2i(x, z) == plain; var b: bool = not dun.wall_raw(x + d.x, z + d.y) or Vector2i(x, z) + d == plain
				if a and not b: want += 1
	var got := 0; var shut := true
	for line in RockFace.loops(dun.map, N, plain):
		got += line.size()
		var e: Array = line.back()
		shut = shut and e[0] + Vector2i(-e[1].y, e[1].x) * 2 == line[0][0]
	check(got == want and shut, "%s: the rock runs unbroken round all %d edges of the open ground" % [id, want])
	var n := 0; var out := 0
	for c in dun.get_children():
		if not c.is_in_group("rock_face") or c.is_queued_for_deletion(): continue
		for v in c.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			n += 1
			if v.y > 0.0 and v.y < 1.2 and not dun.collide(v.x, v.z, 0.25): out += 1
	check(n > want * 10 and out == 0 and dun.wall_mm == null, "%s: one rock face (%d points), none of it standing out over open ground (%d)" % [id, n, out])
	var tri := 0; var folded := 0   # the turf over the brow: a fold is a fin against the sky
	for c in dun.get_children():
		if not c.is_in_group("rock_hill") or c.is_queued_for_deletion(): continue
		var F: PackedVector3Array = c.mesh.get_faces()
		for i in range(0, F.size(), 3):
			tri += 1
			if (F[i + 2] - F[i]).cross(F[i + 1] - F[i]).normalized().y < 0.05: folded += 1
	check((tri == 0) == dun.roofed and folded <= tri * 0.04, "%s: the hill over the brow lies flat (%d of %d folded)" % [id, folded, tri])


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var GT: Gates = g.gates
	var LD := GateScape.data()
	# --- data ------------------------------------------------------------------------------------------------
	var scenes: Array = LD.get("scenes", [])
	var by_style := {}
	var ids := {}
	var sets_ok := true
	for s in scenes:
		by_style[s.style] = int(by_style.get(s.style, 0)) + 1
		ids[s.id] = true
		for k in ["floor", "wall", "ceil"]:
			if s.has(k) and Art.set_info(str(s[k])).is_empty(): sets_ok = false; print("  missing texture set: ", s[k])
		for T in s.get("themes", []):
			if GT.theme_info(T).is_empty(): sets_ok = false; print("  unknown theme: ", T)
	check(ids.size() == scenes.size() and scenes.size() >= 9, "%d scenes, every id its own" % scenes.size())
	check(int(by_style.get("cave", 0)) >= 3 and int(by_style.get("outdoor", 0)) >= 3 and int(by_style.get("dimension", 0)) >= 3, "caves, open air and other dimensions: %s" % str(by_style))
	check(sets_ok, "every scene's texture sets and themes exist")
	# every theme has at least one scene of every style
	var cover := true
	for T in GT.TH.get("themes", []):
		for st in ["cave", "outdoor", "dimension"]:
			if not scenes.any(func(s): return s.style == st and (not s.has("themes") or T.id in s.themes)):
				if not (st == "outdoor" and T.id == "riftbreach"): cover = false; print("  no %s scene for %s" % [st, T.id])
	check(cover, "every theme has a cave, an open-air and a dimension scene (the Riftbreach has no open air)")
	# the project's own landscape models: all there, and every scene's props name one of them
	var lm_ok := true
	for nm in ["stalagmite_a", "stalagmite_b", "mushroom_a", "mushroom_cluster", "islet_a", "islet_b", "ruin_pillar", "ruin_block"]:
		if GateScape.land_mesh(nm) == null: lm_ok = false; print("  model missing: ", nm)
	var props_ok := true
	for s in scenes:
		for k in s.get("land", {}):
			for sp in s.land[k]:
				if GateScape.land_mesh(str(sp.model)) == null: props_ok = false; print("  %s: unknown model %s" % [s.id, sp.model])
				for rf in s.land.get("roof", []):   # hung upside down from wall_h + 0.05, its tip must clear your eye at the top of a jump (0.74)
					var rm: Mesh = GateScape.land_mesh(str(rf.model))
					var tip: float = float(s.wall_h[0]) + 0.05 - float(rf.get("size", [1, 1])[1]) * (rm.get_aabb().end.y if rm != null else 9.0)
					if tip < Player.EYE + 0.74 + 0.05: props_ok = false; print("  %s: a roof spike hangs too low (tip %.2f)" % [s.id, tip])
	check(lm_ok, "the ten landscape models load")
	check(props_ok, "every scene's own props are real models, and roof spikes clear a head")
	# --- picking ---------------------------------------------------------------------------------------------
	var same := true
	for i in 200:
		if GateScape.pick(777 + i, "C", "rootwarren") != GateScape.pick(777 + i, "C", "rootwarren"): same = false
	check(same, "the same seed always picks the same landscape")
	for rk in GT.RANKS:
		var n := {"": 0, "cave": 0, "outdoor": 0, "dimension": 0}
		for i in 2000:
			var id := GateScape.pick(1000 + i * 31, rk, "drowned_crypt")
			var st := "" if id == "" else str(GateScape.scene_by_id(id).style)
			n[st] += 1
		var W: Dictionary = LD.weights[rk]
		var ok := true
		for st in ["cave", "outdoor", "dimension"]:
			if absf(n[st] / 2000.0 - float(W[st]) / 100.0) > 0.05: ok = false
		check(ok, "rank %s: built %d, cave %d, open air %d, dimension %d of 2000 (weights %s)" % [rk, n[""], n.cave, n.outdoor, n.dimension, str(W)])
	var e_dim := 0
	for i in 3000:
		var eid := GateScape.pick(50 + i * 13, "E", "bone_ossuary")
		if eid != "" and GateScape.scene_by_id(eid).style == "dimension": e_dim += 1
	check(e_dim == 0, "no dimensions at rank E (0 of 3000)")
	# --- layouts ---------------------------------------------------------------------------------------------
	var t0 := Time.get_ticks_msec()
	for st in ["cave", "outdoor", "dimension"]:
		var SH: Dictionary = LD.shape[st]
		var ri0 := GT.rank_info("C")
		var f0 := GateGen.fingerprint(GateGen.layout(4242, "C", ri0, 0, false, SH))
		check(f0 == GateGen.fingerprint(GateGen.layout(4242, "C", ri0, 0, false, SH)) and f0 != GateGen.fingerprint(GateGen.layout(4242, "C", ri0)), "%s: the same seed gives the same ground, and not the brick dungeon's" % st)
		var bad: Array = []; var retries := 0; var openness := 0.0; var forced := 0; var nrooms := 0
		for rk in GT.RANKS:
			var R := GT.rank_info(rk)
			for i in 300:
				var s := 2000 + i * 7919
				var dbl := i % 10 == 0
				var L := GateGen.layout(s, rk, R, 0, dbl, SH)
				var why := "" if L.get("ok", false) else "couldn't be built"
				if why == "": why = GateGen.check(L)
				if why == "" and dbl and L.secret.is_empty(): why = "no forced secret room"
				if why == "":
					retries += int(L.attempt); forced += 1 if dbl else 0
					var N: int = L.N
					for r in L.rooms:
						# the middle and the corridor mouths are open; the room is one piece; it is not a bare rectangle
						if L.map[r.cz * N + r.cx] != 0: why = "room %d: middle in rock" % r.i
						var open := 0
						for z in range(r.z, r.z + r.h):
							for x in range(r.x, r.x + r.w):
								if L.map[z * N + x] == 0: open += 1
						openness += float(open) / (r.w * r.h); nrooms += 1
						if open < 9: why = "room %d: only %d open tiles" % [r.i, open]
				if why != "": bad.append("%s seed %d: %s" % [rk, s, why])
		check(bad.is_empty(), "%s: 1800 layouts over all ranks, every one sound (%d retries, 180 with a forced secret room)%s" % [st, retries, "" if bad.is_empty() else " FAILED: " + str(bad.slice(0, 5))])
		print("  (%s rooms are %.0f%% open ground on average)" % [st, 100.0 * openness / maxf(1.0, nrooms)])
	print("  (5400 natural layouts in %.1f s)" % ((Time.get_ticks_msec() - t0) / 1000.0))
	# the brick dungeon is untouched: its fingerprint for a known seed is what it was before landscapes
	var LB := GateGen.layout(12345, "C", GT.rank_info("C"))
	check(not LB.get("organic", true) and GateGen.check(LB) == "", "a layout with no shape is still the brick dungeon")
	print("  (brick fingerprint for seed 12345 rank C: %d)" % GateGen.fingerprint(LB))
	check(GateGen.fingerprint(LB) == BRICK_12345_C, "and it is tile for tile the dungeon that seed gave before landscapes")
	var rect := true
	for r in LB.rooms:
		for z in range(r.z, r.z + r.h):
			for x in range(r.x, r.x + r.w):
				if LB.map[z * LB.N + x] != 0: rect = false
	check(rect, "and its rooms are still whole rectangles")
	# --- in the game -----------------------------------------------------------------------------------------
	Saves.delete_slot(4)
	g.new_game(4)
	g.enter_wild()
	await frames(5)
	var p = g.player
	p.x = g.wild.gate.x - 30.0; p.z = g.wild.gate.y
	await frames(3)
	var env: Environment = g.env
	var none := {"red": false, "double": false, "mismatch": false}
	# an old gate: no scape key at all
	var OLD := GT.debug_spawn("E", "rootwarren", none)
	OLD.erase("scape"); OLD.gen = 2
	GT.enter(OLD)
	await frames(3)
	check(not GT.D.get("organic", true) and not g.dun.open_top and g.dun.doors.size() > 0, "a gate from before landscapes is still the brick dungeon, doors and all")
	GT.leave()
	await frames(3)
	var sky0 = env.sky; var mode0 := env.background_mode
	var rolled := 0
	for i in 40:
		var NQ := GT.make_gate(p.x + 50.0 + i, p.z, "C", "rootwarren", none)
		if str(NQ.get("scape", "")) != "": rolled += 1
		check(NQ.gen == Gates.GEN, "") if i == 0 and NQ.gen != Gates.GEN else null
		GT.S().list.erase(NQ)
	check(rolled > 10 and rolled < 38, "new gates roll a landscape for themselves (%d of 40 natural)" % rolled)
	for id in ["glimmer_cave", "sunken_glade", "starless_reach", "frost_vale", "ember_rift", "magma_hollow"]:
		var SC := GateScape.scene_by_id(id)
		var th: String = SC.themes[0] if SC.has("themes") else "bone_ossuary"
		var fl := none.duplicate(); fl.scape = id; fl.double = id == "glimmer_cave"
		var Q := GT.debug_spawn("C", th, fl)
		p.x = Q.x; p.z = Q.z + 1.0
		GT.enter(Q)
		await frames(4)
		var st: String = SC.style
		var L: Dictionary = GT.D
		check(g.in_cave and Q.state == "inside" and L.get("organic", false), "%s: you step through into %s (%d rooms)" % [id, SC.name, L.rooms.size()])
		check(GateGen.fingerprint(GT._layout(Q)) == GateGen.fingerprint(L), "%s: rebuilt the same from the gate alone" % id)
		check(g.dun.open_top == (st != "cave") and g.dun.doors.is_empty(), "%s: %s, and no doors" % [id, "open to the sky" if st != "cave" else "under a rock roof"])
		if st == "cave" and g.dun.has_meta("rock_roof"):   # rough rock overhead, never lower than the old flat roof, seen from below
			var RH: PackedFloat32Array = g.dun.get_meta("rock_roof")[0]; var lo := 99.0; var hi := 0.0; var up := 0; var rt := 0
			for h in RH: lo = minf(lo, h); hi = maxf(hi, h)
			for mi: MeshInstance3D in g.dun.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.is_in_group("rock_roof")):
				var A := mi.mesh.surface_get_arrays(0); var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
				for k in range(0, I.size(), 3):
					rt += 1
					if (V[I[k + 2]] - V[I[k]]).cross(V[I[k + 1]] - V[I[k]]).y >= 0.0: up += 1
			check(lo >= g.dun.WH and hi > g.dun.WH + 0.6 and rt > 500 and up == 0, "%s: a rough rock roof, %.2f to %.2f m up (%d triangles, %d facing up)" % [id, lo, hi, rt, up])
		check((env.background_mode == Environment.BG_SKY and env.sky != sky0) == (st != "cave"), "%s: %s" % [id, "its own sky" if st != "cave" else "no sky"])
		var stuck := 0; var mons := 0
		for e in g.enemies:
			mons += 1
			if g.dun.is_wall(e.x, e.z): stuck += 1
		var chests := 0
		for pk in g.pickups:
			if g.dun.is_wall(pk.x, pk.z): stuck += 1
			if pk.has("gchest"): chests += 1
		var tight := 0; var seen_at := {}; var twins := 0
		for e in g.enemies:
			if e.has_meta("gboss") or e.has_meta("ghid"): continue
			var k := Vector2i(int(e.x * 4.0), int(e.z * 4.0))
			if seen_at.has(k): twins += 1
			seen_at[k] = true
		check(twins == 0, "%s: no two monsters start on the same spot" % id)
		check(mons >= 3 and stuck == 0 and chests >= 1, "%s: %d monsters and %d chests, all on open ground" % [id, mons, chests])
		check(not g.dun.is_wall(p.x, p.z) and not g.dun.is_wall(GT.exits[0].x + 0.5, GT.exits[0].y + 0.5), "%s: you and the way out stand on open ground" % id)
		check(GT.title().contains(str(SC.name).capitalize()), "%s: the HUD names the place (%s)" % [id, GT.title()])
		if st != "dimension":
			_rock(L, id)
		var own := 0
		for ch in g.dun.get_children():
			if ch is MultiMeshInstance3D and ch.multimesh.mesh != null and ch.multimesh.mesh.get_surface_count() > 0:
				var src: Mesh = ch.multimesh.mesh
				for nm in GateScape._land: if GateScape._land[nm] != null and not str(nm).begins_with("cliff") and src.get_faces().size() == GateScape._land[nm].get_faces().size(): own += ch.multimesh.instance_count; break
		check(own > 0, "%s: %d of the project's own rocks, spikes, mushrooms or ruins about the place" % [id, own])
		if id == "glimmer_cave":
			check(not L.secret.is_empty() and g.enemies.any(func(e): return e.has_meta("ghid")), "a double gate still hides its second master in a natural cave")
			var si: int = int(L.secret.z) * g.dun.N + int(L.secret.x)
			var sblk = g.dun.wall_own.get(si)
			check(sblk != null and sblk.mesh is BoxMesh and absf(sblk.position.y - sblk.mesh.size.y / 2.0) < 0.01, "its cracked wall is a true square block standing on the ground, among the modelled rock")
		# walk about for a while: nothing breaks
		await frames(30)
		GT.leave()
		await frames(4)
		check(g.in_wild and env.background_mode == mode0 and env.sky == sky0 and not GateScape._on, "%s: leaving gives the real sky back" % id)
		await frames(2)
		var left := 0
		for ch in g.depths.get_children():
			if not ch.is_queued_for_deletion() and (ch is DirectionalLight3D or ch is GPUParticles3D): left += 1
		check(left == 0, "%s: its sun and motes are gone with it" % id)
		check(Q.state == "open" and str(Q.scape) == id, "%s: the gate stays open and keeps its landscape" % id)
	# dying inside (not walking out) also gives the sky back
	var DQ := GT.debug_spawn("C", "bone_ossuary", {"red": false, "double": false, "mismatch": false, "scape": "pale_expanse"})
	GT.enter(DQ)
	await frames(3)
	check(GateScape._on, "inside the Pale Expanse")
	g.to_title()
	await frames(3)
	check(not GateScape._on and env.sky != GateScape._sky, "going to the title from inside lets go of the environment")
	print("GATELANDTEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	g.get_tree().quit()
