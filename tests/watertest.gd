extends Node
## water and shores (task 49, part 1): the shore field (sloped banks, beds that deepen going in, skirts where
## the ground keeps its height, bridge decks over water), seams across chunks, props on the new heights, the
## wet band, wading then swimming (hysteresis, speed, eye heights, splashes, water footsteps), boats unchanged,
## and every sunken cache deep enough to swim to. Part 2: the water shaders per quality tier (and pools), the water
## mesh's depth and swell UVs, swells only out at sea and matching across chunks, Wild.wave_y for boats and swimmers,
## the retextured maps. Run: -- --watertest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## a fresh chunk with its shore field (not the game's cached copy)
func shaped(ci: int, cj: int) -> Dictionary:
	var D := Wild.gen_data(ci, cj)
	Wild._shape(D)
	return D


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	# the wild's monsters (a Bog Slime by the plains lake) can kill a fresh character mid-test and send you home;
	# this test is about the water, so you can't be hurt here (Creative mode changes nothing else)
	g.myth.set_creative(true)
	var p = g.player; var W: Wild = g.wild
	var WY := Wild.wt("surface_y", -0.08)
	var S_ON := Wild.wt("swim_on", 0.42); var S_OFF := Wild.wt("swim_off", 0.36)
	check(Wild.WT.has("lake_depth") and S_ON > S_OFF, "water numbers come from data/water.json (swim on %.2f, off %.2f)" % [S_ON, S_OFF])
	p.x = g.town.gate_at.x; p.z = g.town.gate_at.y
	g.interact()
	check(g.in_wild, "out in the wild")
	# ---- a far chunk's tiles don't pay for the shore field
	var fk := Wild.chunk_key(300, 300)
	W.data.erase(fk)
	W.tile(300 * Wild.CH + 3, 300 * Wild.CH + 3)
	check(W.data.has(fk) and not W.data[fk].has("gh"), "tile() on a far chunk makes tiles only (the shore field waits)")
	# ---- find a plains lake with land round it
	var lake := Vector2i(-1, -1)
	for j in range(0, 900, 4):
		for i in range(0, 900, 4):
			var x := 2300 + i; var z := 2600 + j
			if W.tile(x, z) == Wild.T_WATER and Wild.land_at(x, z) == "plains" and W.water_depth(x + 0.5, z + 0.5) > 0.8:
				lake = Vector2i(x, z); break
		if lake.x >= 0: break
	check(lake.x >= 0, "a deep plains lake at %s" % lake)
	var ci := lake.x / Wild.CH; var cj := lake.y / Wild.CH
	var D := shaped(ci, cj)
	var N1 := Wild.CH + 1
	# 1. the waterline: ground and bed share each natural corner exactly
	var seams := 0; var seam_bad := 0; var deepest := -1.0; var keep_seams := 0
	for k in N1 * N1:
		if D.wd[k] == 0.0:
			seams += 1
			if absf(D.gh[k] - D.bh[k]) > 0.01: keep_seams += 1
		deepest = maxf(deepest, WY - D.bh[k])
	for j in Wild.CH:
		for i in Wild.CH:
			if D.tiles[j * Wild.CH + i] != Wild.T_GRASS: continue
			for q in 4:
				var k2: int = (j + (q >> 1)) * N1 + i + (q & 1)
				var keep := false
				for t2 in 4:
					var tx: int = i + (q & 1) - 1 + (t2 & 1); var tz: int = j + (q >> 1) - 1 + (t2 >> 1)
					if D.wc[(tz + 1) * (Wild.CH + 2) + tx + 1] == 2 or D.wc[(tz + 1) * (Wild.CH + 2) + tx + 1] == 3: keep = true
				if D.wd[k2] == 0.0 and not keep and absf(D.gh[k2] - D.bh[k2]) > 0.01: seam_bad += 1
	check(seams > 0 and seam_bad == 0, "natural shores meet the bed exactly (%d waterline corners, %d off)" % [seams, seam_bad])
	check(deepest <= Wild.wt("lake_depth", 1.3) + 0.001 and deepest > 0.6, "the lake is deepest out in the middle (%.2f m, at most %.2f)" % [deepest, Wild.wt("lake_depth", 1.3)])
	# 2. depth grows going in from the shore
	var steady := true; var prev := -1.0; var walked := 0
	var dirv := Vector2(1, 0)
	var sx := float(lake.x) + 0.5; var sz := float(lake.y) + 0.5
	while W.in_water(sx - dirv.x, sz) and walked < 60: sx -= 1.0; walked += 1   # back to the west shore
	prev = W.water_depth(sx, sz)
	var trace := []
	for st in 6:
		var dpt := W.water_depth(sx + st * 0.5, sz)
		trace.append("%.2f" % dpt)
		if not W.in_water(sx + st * 0.5, sz): break
		if dpt < prev - 0.001: steady = false
		prev = dpt
	check(steady, "the bed slopes down going in (%s)" % [", ".join(trace)])
	# 3. the bank: natural ground near the water sinks toward it, further off it keeps its height
	var lowered := 0; var kept := 0; var bad_bank := 0
	for k in N1 * N1:
		var h := Wild._lat_at(D.lh, Wild.CH / Wild.LAT + 1, k % N1, k / N1)
		if D.wd[k] < 0.0 and D.wd[k] > -1.5 and h > 0.3 and D.gh[k] < h - 0.05: lowered += 1
		if D.wd[k] <= -float(Wild.wt("pad", 8.0)) + 0.01:
			if absf(D.gh[k] - h) < 0.001: kept += 1
			else: bad_bank += 1
	check(bad_bank == 0, "ground far from the water keeps its height (%d corners, %d moved)" % [kept, bad_bank])
	print("  (%d bank corners pulled down near this lake)" % lowered)
	# 4. the same corners from both chunks along a coast that crosses a chunk border
	var seam_pairs := 0; var seam_err := 0.0
	for cc in [[ci, cj, ci + 1, cj], [ci, cj, ci, cj + 1], [ci - 1, cj, ci, cj], [ci, cj - 1, ci, cj]]:
		var A := shaped(cc[0], cc[1]); var B := shaped(cc[2], cc[3])
		var hx: bool = cc[2] != cc[0]
		for s in N1:
			var ka: int = (s * N1 + Wild.CH) if hx else (Wild.CH * N1 + s)
			var kb: int = (s * N1) if hx else s
			if A.wd[ka] > -2.0 or B.wd[kb] > -2.0: seam_pairs += 1
			seam_err = maxf(seam_err, maxf(absf(A.gh[ka] - B.gh[kb]), maxf(absf(A.bh[ka] - B.bh[kb]), absf(A.wd[ka] - B.wd[kb]))))
			seam_err = maxf(seam_err, absf(A.wk[ka] - B.wk[kb]))
	check(seam_err < 0.001, "banks, beds and foam match across chunk borders (%d shore corners, worst %.5f)" % [seam_pairs, seam_err])
	# 11. the field is the same every time (and what it costs, on a worker thread)
	var tg := Time.get_ticks_usec()
	var D2 := Wild.gen_data(ci, cj)
	var tgen := (Time.get_ticks_usec() - tg) / 1000.0
	tg = Time.get_ticks_usec()
	Wild._shape(D2)
	print("  (a chunk's tiles %.1f ms, its shore field %.1f ms with neighbours cached)" % [tgen, (Time.get_ticks_usec() - tg) / 1000.0])
	check(D2.gh == D.gh and D2.bh == D.bh and D2.wd == D.wd and D2.wk == D.wk, "the shore field is deterministic")
	# cold cache on the main thread (height() shaping lazily): neighbours already in data are not made again
	for dj in range(-1, 2):
		for di in range(-1, 2): W.get_data(ci + di, cj + dj)
	Wild._tc_mtx.lock(); Wild._tcache.clear(); Wild._tc_order.clear(); Wild._tc_mtx.unlock()
	var D3 := Wild.gen_data(ci, cj)
	tg = Time.get_ticks_usec()
	Wild._shape(D3)
	var tcold := (Time.get_ticks_usec() - tg) / 1000.0
	check(tcold < 60.0 and D3.gh == D.gh and D3.bh == D.bh, "a lazy shore field on the main thread with a cold cache takes %.1f ms (neighbours from data)" % tcold)
	# 8. height on the water is its surface
	check(absf(W.height(sx + 1.0, sz) - WY) < 1e-5, "standing on the water's surface: height() = %.2f" % WY)
	# skirts: where a cliff, plaza, house or wall meets the water, a bank face runs from its edge down to the bed
	var skirt_at := Vector2i(-1, -1); var sk_e := []   # chunk, then the shared edge's two corners
	var KEEP := [Wild.T_CLIFF, Wild.T_PLAZA, Wild.T_HOUSE, Wild.T_WALL]
	for r in range(0, 40):
		for a in 16:
			var c2 := Vector2i(ci + roundi(cos(a / 16.0 * TAU) * r), cj + roundi(sin(a / 16.0 * TAU) * r))
			var E := shaped(c2.x, c2.y)
			for tz in range(1, Wild.CH - 1):
				for tx in range(1, Wild.CH - 1):
					if E.tiles[tz * Wild.CH + tx] != Wild.T_WATER: continue
					for dd in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
						if not E.tiles[(tz + dd.y) * Wild.CH + tx + dd.x] in KEEP: continue
						var e0 := Vector2i(tx + maxi(dd.x, 0), tz + maxi(dd.y, 0))
						var e1 := e0 + (Vector2i(1, 0) if dd.y != 0 else Vector2i(0, 1))
						var q0 := e0.y * N1 + e0.x; var q1 := e1.y * N1 + e1.x
						if E.gh[q0] - E.bh[q0] > 0.1 and E.gh[q1] - E.bh[q1] > 0.1:
							skirt_at = c2; sk_e = [e0, e1, E.bh[q0], E.bh[q1]]; break
					if skirt_at.x >= 0: break
				if skirt_at.x >= 0: break
			if skirt_at.x >= 0: break
		if skirt_at.x >= 0: break
	check(skirt_at.x >= 0, "a shore where a cliff, plaza, house or wall meets the water (chunk %s)" % skirt_at)
	if skirt_at.x >= 0:
		var R := build(W, skirt_at.x, skirt_at.y)
		var ox := skirt_at.x * Wild.CH; var oz := skirt_at.y * Wild.CH
		var p0 := Vector2(ox + sk_e[0].x, oz + sk_e[0].y); var p1 := Vector2(ox + sk_e[1].x, oz + sk_e[1].y)
		var vert := 0
		var sets := [[R.gv, null, null]]
		for G in R.lg.values(): sets.append([G[0], G[2], G[3]])
		for S in sets:
			var arr: PackedVector3Array = S[0]
			for i in range(0, arr.size(), 3):
				if S[1] != null and not (S[1][i].y == 1.0 and S[2][i].y == 1.0): continue   # skirts carry UV.y = UV2.y = 1
				var on := true
				for j in 3:
					var v: Vector3 = arr[i + j]
					var q := Vector2(v.x, v.z)
					if absf((q - p0).cross(p1 - p0)) > 1e-4 or (q - p0).dot(p1 - p0) < -1e-4 or (q - p1).dot(p0 - p1) < -1e-4: on = false
				if not on: continue
				# its lowest corners sit exactly on the water tile's bed at that edge
				var lo: Vector3 = arr[i]; var hi := -1e9
				for j in 3:
					var v: Vector3 = arr[i + j]
					hi = maxf(hi, v.y)
					if v.y < lo.y: lo = v
				var want: float = sk_e[2] if Vector2(lo.x, lo.z).distance_to(p0) < 1e-4 else sk_e[3]
				if hi - lo.y > 0.08 and absf(lo.y - want) < 1e-4: vert += 1
		check(vert >= 2, "there it has a bank face down to the bed (%d triangles on that edge)" % vert)
	# props stand on the new ground
	var R2 := build(W, ci, cj)
	var off := 0; var n_props := 0
	W.data[Wild.chunk_key(ci, cj)] = D
	for key in R2.bufs:
		var Bf: Array = R2.bufs[key]
		if not (str(key).contains("grass") or str(key).contains("bush") or str(key).contains("peb") or str(key) == "tuft" or str(key).contains("oak")): continue
		var stride := 16 if Bf[2] else 12
		var buf: PackedFloat32Array = Bf[0]
		for i in Bf[1]:
			var o: int = i * stride
			var px: float = buf[o + 3]; var py: float = buf[o + 7]; var pz: float = buf[o + 11]
			n_props += 1
			if absf(py - W.height(px, pz)) > 0.002: off += 1
	check(n_props > 0 and off == 0, "trees, grass, bushes and pebbles stand on the banks (%d placed, %d off)" % [n_props, off])
	# the wet band: water tiles and the waterline are fully wet, the meadow above is dry
	var wet_ok := true; var any_wet := false
	for G in R2.lg.values():
		for i in G[0].size():
			var v: Vector3 = G[0][i]
			var wv: float = G[2][i].y
			if v.y < WY - 0.05 and wv < 0.99: wet_ok = false
			if wv > 0.0 and wv < 1.0: any_wet = true
	check(wet_ok and any_wet, "the bed is wet sand or mud and the band fades up the bank")
	var tm = WorldArt.terrain("plains", W.land_base[1]) if W.land_base.size() > 1 else null
	check(tm == null or (tm.get_shader_parameter("has_shore") and tm.get_shader_parameter("shore_albedo") != null), "the land's ground has its shore surface (data/land_looks.json shore)")
	# 9. every sunken cache is deep enough to swim to (and diving there is possible)
	var mv = p.mv if p.mv != null else Move.new(g, p)
	var n_c := 0; var shallow := 0; var worst := 99.0
	var t0 := Time.get_ticks_msec()
	for sj in range(10, 30):
		for si in range(10, 30):
			var C = mv.site_at("cache", si, sj)
			if C == null: continue
			n_c += 1
			var dc: float = W.water_depth(C.x, C.z)
			worst = minf(worst, dc)
			if dc < S_ON + 0.02: shallow += 1
	check(n_c >= 10 and shallow == 0, "every sunken cache is deep enough to swim to (%d caches, shallowest %.2f m, %d ms)" % [n_c, worst, Time.get_ticks_msec() - t0])
	# the sea is deeper than any lake
	var sea_d := W.water_depth(600.5, 7400.5)
	print("  sea probe: land %s tile %d" % [Wild.land_at(600, 7400), W.tile(600, 7400)])
	check(Wild.land_at(600, 7400) == "sea" and sea_d > Wild.wt("lake_depth", 1.3) and sea_d <= Wild.wt("sea_depth", 2.6), "far out at sea it's deeper (%.2f m)" % sea_d)
	# a road bridge over a lake: water under the deck, and you walk on the deck
	var br := Vector2i(-1, -1)
	var c0 := Vector2i(Wild.WC / Wild.CH, Wild.WC / Wild.CH)
	for r in range(0, 60):
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				if maxi(absi(di), absi(dj)) != r: continue
				var E2 := W.get_data(c0.x + di, c0.y + dj)
				for i in Wild.CH * Wild.CH:
					if E2.tiles[i] == Wild.T_BRIDGE:
						var li: int = E2.land[((i / Wild.CH) / Wild.GB) * (Wild.CH / Wild.GB) + (i % Wild.CH) / Wild.GB]
						if Wild._lake_bridge(li): br = Vector2i((c0.x + di) * Wild.CH + i % Wild.CH, (c0.y + dj) * Wild.CH + i / Wild.CH); break
				if br.x >= 0: break
			if br.x >= 0: break
		if br.x >= 0: break
	check(br.x >= 0, "a road crosses a lake on a bridge at %s" % br)
	if br.x >= 0:
		var hb := W.height(br.x + 0.5, br.y + 0.5)
		check(hb >= WY + Wild.wt("deck_lift", 0.12) - 0.001, "the deck stands above the water (%.2f)" % hb)
		var R3 := build(W, br.x / Wild.CH, br.y / Wild.CH)
		var under := false
		for i in range(0, R3.wv.size(), 6):
			var v: Vector3 = R3.wv[i]
			if int(v.x) == br.x and int(v.z) == br.y: under = true
		check(under, "water runs under the bridge")
	# ---- wading, then swimming
	var spots := {}
	for j in range(-30, 31):
		for i in range(-30, 31):
			var x := lake.x + i + 0.5; var z := lake.y + j + 0.5
			if not W.in_water(x, z): continue
			var dd := W.water_depth(x, z)
			if dd > 0.15 and dd < 0.3 and not spots.has("wade"): spots.wade = Vector2(x, z)
			if dd > S_OFF + 0.01 and dd < S_ON - 0.01 and not spots.has("mid"): spots.mid = Vector2(x, z)
			if dd > S_ON + 0.25 and not spots.has("deep"): spots.deep = Vector2(x, z)
	check(spots.has("wade") and spots.has("deep"), "shallows and deep water near the lake (%s)" % [spots.keys()])
	var land := Vector2(sx - 2.0, sz)
	while W.in_water(land.x, land.y) or W.is_wall(land.x, land.y): land.x -= 1.0
	p.x = land.x; p.z = land.y; W.stream(p.x, p.z, true)
	await frames(4)
	var A0 = g.ambience
	var spl0: int = A0.splashes_n if A0 != null else 0
	check(not p.swim and not p.wading, "on the bank you walk")
	if spots.has("wade"):
		p.x = spots.wade.x; p.z = spots.wade.y
		await frames(4)
		check(p.wading and not p.swim and p.wade > 0.0 and p.wade < 1.0, "in the shallows you wade (%.2f of swim depth)" % p.wade)
		var k := lerpf(1.0, Wild.wt("wade_speed", 0.75), p.wade)
		check(k < 1.0 and k >= Wild.wt("wade_speed", 0.75), "wading slows you a little (x%.2f)" % k)
		check(absf(p.ground_y(g) - W.foot_y(p.x, p.z)) < 1e-4 and p.ground_y(g) < WY, "your feet are on the bed, under the surface (%.2f)" % p.ground_y(g))
		if A0 != null:
			check(A0.splashes_n > spl0, "stepping in splashes (%d)" % (A0.splashes_n - spl0))
			check(A0.surface_for() == "water", "your steps sound of water")
		# a hop in the shallows: you keep wading in the air, the view doesn't pop, and landing doesn't splash
		var spl1: int = A0.splashes_n if A0 != null else 0
		var hop_ok := true; var hop_n := 0
		p.jy = 0.6; p.vy = 0.0
		while (p.jy > 0.0 or hop_n < 2) and hop_n < 120:
			await frames(1); hop_n += 1
			if not p.wading or p.swim: hop_ok = false
		await frames(3)
		check(hop_ok and p.jy <= 0.0, "hopping in the shallows you keep wading (%d frames in the air)" % hop_n)
		if A0 != null: check(A0.splashes_n == spl1, "landing a hop in the shallows makes no new splash (%d)" % (A0.splashes_n - spl1))
		if spots.has("mid"):
			p.x = spots.mid.x; p.z = spots.mid.y
			await frames(3)
			check(p.wading and not p.swim, "between the two depths you keep wading (no flicker)")
	if spots.has("deep"):
		p.x = spots.deep.x; p.z = spots.deep.y
		await frames(70)
		check(p.swim and not p.wading, "out of your depth you swim")
		var eye: float = p.position.y
		check(absf(eye - (WY + Player._stat("swim_eye", 0.45))) < 0.06, "swimming, your eye is just above the water (%.2f, want %.2f)" % [eye, WY + Player._stat("swim_eye", 0.45)])
		if spots.has("mid"):
			p.x = spots.mid.x; p.z = spots.mid.y
			await frames(3)
			check(p.swim, "between the two depths you keep swimming (no flicker)")
		if spots.has("wade"):
			p.x = spots.wade.x; p.z = spots.wade.y
			await frames(3)
			check(p.wading and not p.swim, "back in the shallows you stand up")
	# walking in from the shore until you swim and back out: the view never jumps (only the sink eases)
	var bank_x := sx - 0.5
	while W.in_water(bank_x, sz) and bank_x > sx - 5.0: bank_x -= 0.5
	var Wi: Array = await walk_line(p, W, bank_x - 0.3, sz, 1.0, true, S_ON)
	var Wo: Array = await walk_line(p, W, Wi[2], sz, -1.0, false, S_ON)
	check(Wi[1] and Wi[0] < 0.1 and Wo[0] < 0.1, "wading into swimming and back the view moves smoothly (biggest step %.3f in, %.3f out)" % [Wi[0], Wo[0]])
	# a boat over the shallows keeps its seat height
	var TR = g.transport
	if TR != null and spots.has("wade"):
		TR.boat_on("row", spots.wade.x, spots.wade.y)
		await frames(90)
		var want: float = WY + 0.06 + Player._stat("boat_eye", 1.15)
		check(not p.swim and not p.wading and absf(p.position.y - want) < 0.08, "in a boat over the shallows you sit dry, eye at %.2f (want %.2f)" % [p.position.y, want])
		if not TR.boat.is_empty(): TR.boat.node.queue_free(); TR.boat = {}
		p.jy = 0.0
	await part2(W, p, lake, WY)
	g.leave_wild()
	print("WATERTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


## walk along x a little each frame (into the water until you swim well out, or back until you're dry);
## hands back the biggest frame-to-frame step of the eye, whether you swam, and where you stopped
func walk_line(p, W: Wild, x0: float, z: float, dirx: float, until_swim: bool, s_on: float) -> Array:
	var worst := 0.0; var yp := -1e9; var sw := false; var n := 0
	p.x = x0; p.z = z
	await frames(3)
	g.set_process(false)   # 1/60 s a step whatever the machine does: the view eases by time, so a slow frame made a bigger step
	while n < 3000:
		var y: float = p.position.y
		if yp > -1e8: worst = maxf(worst, absf(y - yp))
		yp = y
		if p.swim: sw = true
		if not until_swim and not p.swim and not p.wading: break
		if until_swim and sw and (W.water_depth(p.x, p.z) > s_on + 0.15 or not W.in_water(p.x + dirx * 0.03, z)): break
		p.x += dirx * 0.03; n += 1
		g._process(1.0 / 60.0); await frames(1)
	g.set_process(true)
	return [worst, sw, p.x]


## build one chunk right now and hand back its arrays (not added to the scene)
func build(W: Wild, ci: int, cj: int) -> Dictionary:
	W._build_job(ci, cj, W.epoch)
	W.mtx.lock()
	var R: Dictionary = {}
	for i in range(W.done_q.size() - 1, -1, -1):
		if W.done_q[i][0] == Wild.chunk_key(ci, cj): R = W.done_q[i][2]; W.done_q.remove_at(i); break
	W.mtx.unlock()
	return R


## part 2: the water itself (shaders, maps, UVs, swells and what rides them)
func part2(W: Wild, p, lake: Vector2i, WY: float) -> void:
	# the maps are the art kit's (tools/art_kit/scripts/b2d_sky.py water), caustics included
	for nm in ["normal_a", "normal_b", "foam", "caustics"]:
		var tx := WorldArt.tex("res://assets/textures/water/%s.png" % nm)
		check(tx != null and tx.get_width() == 1024, "water map %s loads" % nm)
	check(ProjectSettings.has_setting("shader_globals/water_time") and ProjectSettings.has_setting("shader_globals/water_player"), "the swell clock and your stir are global shader values")
	# 10. every tier has its own water material; pools have no shore field
	var q0 = Settings.S.quality
	var want := {"potato": WorldArt.WATER_LOW, "full": WorldArt.WATER, "high": WorldArt.WATER_HIGH}
	for qn in want:
		Settings.S.quality = qn
		var m := WorldArt.water()
		check(m != null and m.shader == want[qn] and m.get_shader_parameter("baked_depth") == true, "%s: the water material is %s" % [qn, m.shader.resource_path if m != null else "missing"])
		if m == null: continue
		var amp: float = m.get_shader_parameter("wave_amp")
		check((amp == 0.0) == (qn == "potato"), "%s: swells %s (amp %.2f)" % [qn, "off" if qn == "potato" else "on", amp])
		check(qn == "potato" or m.get_shader_parameter("caustics_tex") != null, "%s: caustics on the bed" % qn)
		var pm = WorldArt.pool(Color("#2a5a8a"))
		check(pm is ShaderMaterial and pm.shader == want[qn] and pm.get_shader_parameter("baked_depth") == false and pm.get_shader_parameter("wave_amp") == 0.0, "%s: pools (the well, flooded places) use one depth, no swell" % qn)
	for f in ["water_common.gdshaderinc", "water.gdshader", "water_high.gdshader", "water_low.gdshader"]:
		check(FileAccess.file_exists("res://scripts/water/" + f), "shader file " + f)
	var src := FileAccess.get_file_as_string("res://scripts/water/water_common.gdshaderinc")
	check(src.contains("#if TIER > 0") and src.contains("hint_screen_texture") and src.contains("hint_depth_texture") and src.contains("global uniform float water_time"), "Low never reads the screen; the swell clock is shared")
	Settings.S.quality = q0
	# the water mesh carries depth and swell
	var R := build(W, lake.x / Wild.CH, lake.y / Wild.CH)
	check(R.wuv.size() == R.wv.size() and R.wv.size() > 0, "the lake's water mesh has its UVs (%d corners)" % R.wuv.size())
	var uv_ok := true; var lake_swell := 0.0
	for i in R.wv.size():
		var v: Vector3 = R.wv[i]
		var dw: float = R.wuv[i].x
		if absf(dw - (WY - W.bed_y(v.x + (0.001 if v.x < lake.x else -0.001), v.z + 0.001))) > 0.6: uv_ok = false
		lake_swell = maxf(lake_swell, R.wuv[i].y)
	check(uv_ok, "the UV holds the water's depth")
	check(lake_swell == 0.0, "a plains lake has no swell (%.2f)" % lake_swell)
	# the sea: swells far out, none at the shore, and the same at chunk borders
	var sea := Vector2(600.5, 7400.5)
	var sci := int(sea.x) / Wild.CH; var scj := int(sea.y) / Wild.CH
	var RS := build(W, sci, scj)
	var hi := 0.0; var shore_sw := 0.0
	var SD := shaped(sci, scj)
	for i in RS.wv.size():
		hi = maxf(hi, RS.wuv[i].y)
	for k in SD.wd.size():
		if SD.wd[k] >= 0.0 and SD.wd[k] < Wild.wt2("wave", "in0", 2.0): shore_sw = maxf(shore_sw, SD.wk[k])
	check(hi > 0.9, "out at sea the swell is full (%.2f)" % hi)
	check(shore_sw == 0.0, "no swell right at a shore")
	# Wild.wave_y: what boats and swimmers ride
	p.x = sea.x; p.z = sea.y; W.stream(p.x, p.z, true)
	await frames(3)
	var t_a := Wild.wtime
	var ys := []
	for i in 6:
		Wild.wtime = t_a + i * 0.7
		ys.append(Wild.wave_y(sea.x, sea.y))
	Wild.wtime = t_a
	var lo := 9.0; var top := -9.0
	for y in ys: lo = minf(lo, y); top = maxf(top, y)
	var A := Wild.wt2("wave", "amp", 0.08)
	if W.look_tier == "low":
		check(top == 0.0 and lo == 0.0, "Low: no swells, nothing bobs")
	else:
		check(top - lo > A * 0.3 and top <= A + 0.001 and lo >= -A - 0.001, "the sea rises and falls under you (%.3f .. %.3f, amp %.2f)" % [lo, top, A])
		var f := Wild._corner_at(W.data[Wild.chunk_key(sci, scj)].wk, sea.x - sci * Wild.CH, sea.y - scj * Wild.CH)
		check(absf(Wild.wave_y(sea.x, sea.y) - A * f * Wild.wave_sum(sea.x, sea.y, 2)) < 1e-5, "wave_y is the shader's sum (same terms, same clock)")
	check(Wild.wave_y(float(lake.x) + 0.5, float(lake.y) + 0.5) == 0.0, "no bobbing on a lake")
	# swimming at sea, your eye rides the swell
	await frames(70)
	if p.swim:
		var want_eye: float = WY + Player._stat("swim_eye", 0.45) + Wild.wave_y(p.x, p.z)
		check(absf(p.position.y - want_eye) < 0.06, "swimming at sea, your eye rides the swell (%.2f, want %.2f)" % [p.position.y, want_eye])
	else: check(false, "swimming far out at sea (depth %.2f)" % W.water_depth(p.x, p.z))
	# a boat at sea rides it too
	var TR = g.transport
	if TR != null:
		TR.boat_on("row", sea.x, sea.y)
		await frames(10)
		var by: float = TR.boat.node.position.y
		var wy := Wild.wave_y(p.x, p.z)   # (it bobs .04 of its own on top, and the wave moves on between two frames)
		check(absf(by - (-0.12 + wy)) < 0.06, "the boat rides the swell (%.2f, wave %.2f)" % [by, wy])
		TR.boat.node.queue_free(); TR.boat = {}
		p.jy = 0.0
