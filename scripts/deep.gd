extends Node3D
class_name Deep
## The Depths, finished (Part 47):
## - the Sleeper Below (gFloor, gSleeperTick, GOUT.sleeper): on about one floor in five from floor 3, a pit in a
##   room; far down a face looks up, rising as you come near, its eyes opening when you stand at the rim. Lean
##   over (G) and the dream is kind (whole floor shown, wounds closed) or it stirs (hurt, every foe wakes)
## - Satan (TALK.satan): a red door under the Stair-Keep. Brutal contracts (titans, bosses, hundreds of monsters,
##   whole floors), and infernal gear you cannot get anywhere else
## - the gates of Aldmoor (RGATE): shut until Floor 10 is cleared; old saves keep them open

const GATE := 10
## contracts: [id, text, count at the first contract, reward rarity]
const CONTRACTS := [["titan", "Slay %d Titan%s", 1, 6], ["boss", "Slay %d boss%s of the Depths", 3, 5], ["kills", "Slay %d monster%s", 300, 5], ["floors", "Go down %d new floor%s", 5, 5], ["elder", "Slay %d Elder%s", 10, 5]]
const INFERNAL := ["infernal", "bloodknight", "nightfall", "embercowl", "dreadvisor", "emberweave", "bloodcuisses"]

var g
var sl = null                   # the pit on this floor: {node, face, lids, x, z, R, rise, lid, used}
var _cd := 0.0
var _wh := 0.0


# ---------------------------------------------------------------- the Sleeper Below

func sleeper_here(f: int) -> bool:
	if f < 3: return false
	var h: int = (f * 2654435761 ^ (g.slot * 97)) & 0x7fffffff
	return h % 100 < 22


## carve the pit before the floor is built (gFloor)
func make_pit(force := false) -> void:
	sl = null
	if g.in_cave or g.in_wild or g.in_town or (not force and not sleeper_here(g.floor_n)): return
	var D = g.dun; var p = g.player
	var r0: Dictionary = D.rooms[0]
	var cand: Array = D.rooms.filter(func(r): return r != g.extras.boss_room and r.w >= 7 and r.h >= 7 and Vector2(r.cx - r0.cx, r.cz - r0.cz).length() > 6.0 and not (absf(D.stairs.cx - r.cx) < 4 and absf(D.stairs.cz - r.cz) < 4))
	if cand.is_empty(): return
	var r: Dictionary = cand[(g.floor_n * 7 + g.slot) % cand.size()]
	var cx: float = r.x + floori(r.w / 2.0) + 0.5; var cz: float = r.z + floori(r.h / 2.0) + 0.5; var RP := 2.4
	for z in range(floori(cz - RP), floori(cz + RP) + 1):
		for x in range(floori(cx - RP), floori(cx + RP) + 1):
			if Vector2(x + 0.5 - cx, z + 0.5 - cz).length() < RP: D.map[z * D.N + x] = 2
	sl = {"x": cx, "z": cz, "R": RP, "rise": 0.0, "lid": 0.0, "used": false}


## after the floor is built: the shaft, the rim and the face
func dress_pit() -> void:
	if sl == null: return
	var G := Node3D.new(); G.position = Vector3(sl.x, 0, sl.z); g.dun.add_child(G)
	var wall := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = sl.R - 0.3; cm.bottom_radius = sl.R - 0.3; cm.height = 30.0; cm.radial_segments = 28; cm.cap_top = false; cm.cap_bottom = false; cm.flip_faces = true
	wall.mesh = cm; var wm := StandardMaterial3D.new(); wm.albedo_color = Color("#2a2420"); wall.material_override = wm; wall.position.y = -15.0; G.add_child(wall)
	var floor_m := MeshInstance3D.new(); var fm := PlaneMesh.new(); fm.size = Vector2(sl.R * 2.4, sl.R * 2.4); floor_m.mesh = fm
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color("#020104"); floor_m.material_override = bm; floor_m.position.y = -29.0; G.add_child(floor_m)
	var rim := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = sl.R - 0.32; tm.outer_radius = sl.R + 0.6; tm.rings = 28; rim.mesh = tm; rim.scale = Vector3(1, 0.15, 1)
	var rm := StandardMaterial3D.new(); rm.albedo_color = Color("#3a322a"); rim.material_override = rm; rim.position.y = 0.02; G.add_child(rim)
	# the face, far down, looking up
	var face := Node3D.new(); face.position.y = -26.0; G.add_child(face)
	var sk := StandardMaterial3D.new(); sk.albedo_color = Color("#9a7ab8"); sk.emission_enabled = true; sk.emission = Color("#5a4070"); sk.emission_energy_multiplier = 1.4
	var head := MeshInstance3D.new(); var hs := SphereMesh.new(); hs.radius = 2.0; hs.height = 2.4; head.mesh = hs; head.material_override = sk; face.add_child(head)
	var em := StandardMaterial3D.new(); em.albedo_color = Color("#fff0c0"); em.emission_enabled = true; em.emission = Color("#ffd890"); em.emission_energy_multiplier = 2.5; em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lids: Array = []
	for s in [-1.0, 1.0]:
		var eye := MeshInstance3D.new(); var es := SphereMesh.new(); es.radius = 0.28; es.height = 0.4; eye.mesh = es; eye.material_override = em; eye.position = Vector3(s * 0.7, 1.05, -0.4); face.add_child(eye)
		var lid := MeshInstance3D.new(); var ls := SphereMesh.new(); ls.radius = 0.34; ls.height = 0.5; lid.mesh = ls; lid.material_override = sk; lid.position = eye.position + Vector3(0, 0.08, 0); face.add_child(lid); lids.append(lid)
	var glow := OmniLight3D.new(); glow.light_color = Color("#d8b0ff"); glow.light_energy = 1.6; glow.omni_range = 6.0; glow.position = Vector3(0, 2.2, 0); face.add_child(glow)
	sl.node = G; sl.face = face; sl.lids = lids
	# nothing waits inside the pit itself
	for e in g.enemies:
		var v := Vector2(e.x - sl.x, e.z - sl.z)
		if v.length() < float(sl.R) + 0.4: var u := v.normalized() if v.length() > 0.01 else Vector2(1, 0); e.x = sl.x + u.x * (float(sl.R) + 0.8); e.z = sl.z + u.y * (float(sl.R) + 0.8); g.free_spot(e)


func near_station():
	if sl == null or g.in_cave or g.in_wild or g.in_town: return null
	var d := Vector2(g.player.x - sl.x, g.player.z - sl.z).length()
	if d < float(sl.R) + 1.4 and float(sl.lid) > 0.4: return {"key": "sleeper", "n": "lean over the pit"}
	return null


## (GOUT.sleeper) a kind dream, or it stirs
func lean() -> void:
	if _cd > 0.0: g.say("Nothing. It is watching you, and waiting.", Color("#c8a8e8")); return
	_cd = 150.0
	var p = g.player
	g.life.sleeper = int(g.life.get("sleeper", 0)) + 1
	if randf() < 0.55:
		p.hp = p.max_hp; g.dun.seen.fill(1)
		g.say("The Sleeper's dream is kind. For a moment you see the whole floor at once, every room, and your wounds close.", Color("#d08aff"))
		Sfx.play("stairs", -4.0, 0.7)
	else:
		g.shake(1.6); p.hp = maxf(1.0, p.hp - p.max_hp * 0.2)
		for e in g.enemies:
			if e.hp > 0.0 and not e.m.get("boss", false): e.dormant = false; e.aggro = true
		g.say("It stirs. The floor heaves. Every nightmare on this floor wakes up and comes looking for you.", Color("#ff7a9a"))
		Sfx.play("rumble", 0.0)
	if not g.prog.has("sleeperSeen"): g.prog.sleeperSeen = 1; g.exped.write("The Sleeper Below", "Some floors of the Depths have a pit with no bottom you can see. Something at the bottom looks up. The Old Kings believed the dungeon is not a place but a dream, and this is the dreamer.")


func _sleeper_tick(dt: float) -> void:
	if sl == null or not sl.has("face") or not is_instance_valid(sl.node): return
	var d := Vector2(g.player.x - sl.x, g.player.z - sl.z).length()
	if d < 14.0: g.vast.find("sleeper")   # it is one of the eight Vast (scripts/vast.gd)
	if d < float(sl.R) + 1.4 and float(sl.lid) > 0.4: g.vast.zone("sleeper")
	sl.rise = float(sl.rise) + ((1.0 if d < 9.0 else 0.0) - float(sl.rise)) * minf(1.0, dt * 0.25)
	sl.face.position.y = -26.0 + float(sl.rise) * 23.2
	var want := 1.0 if d < float(sl.R) + 1.6 else 0.0
	sl.lid = float(sl.lid) + (want - float(sl.lid)) * minf(1.0, dt * 1.3)
	for L in sl.lids: L.position.y = 1.13 + float(sl.lid) * 0.42
	if d < 10.0:
		_wh -= dt
		if _wh <= 0.0: _wh = 6.0 + randf() * 6.0; Sfx.play("rumble", -22.0, 0.5)


# ---------------------------------------------------------------- Satan's contracts

func S() -> Dictionary:
	if not g.prog.has("satan") or not (g.prog.satan is Dictionary): g.prog.satan = {"n": 0}
	return g.prog.satan


func offer() -> Array:
	var s := S(); var n: int = int(s.n)
	var L: Array = []
	for i in 3:
		var C: Array = CONTRACTS[(n + i * 2) % CONTRACTS.size()]
		var cnt: int = maxi(1, roundi(int(C[2]) * pow(1.5, n)))
		L.append({"id": C[0], "need": cnt, "rar": mini(8, int(C[3]) + floori(n / 3.0)), "txt": C[1] % [cnt, "" if cnt == 1 else ("es" if C[0] == "boss" else "s")]})
	return L


func take(c: Dictionary) -> void:
	var s := S(); var q := c.duplicate(); q.have = 0; s.c = q
	g.say("Satan: \"Signed. Don't keep me waiting.\" (%s)" % c.txt, Color("#ff5a3a")); Sfx.play("rumble", -10.0, 0.6)
	g.save_now()


func count(kind: String, n := 1) -> void:
	var s := S()
	if not s.has("c") or not (s.c is Dictionary) or s.c.id != kind: return
	if int(s.c.have) >= int(s.c.need): return
	s.c.have = int(s.c.have) + n
	if int(s.c.have) >= int(s.c.need): g.say("Your contract with Satan is fulfilled. Go and collect, under the Stair-Keep.", Color("#ff5a3a"))


func collect() -> Dictionary:
	var s := S()
	if not s.has("c") or int(s.c.have) < int(s.c.need): return {}
	var base: String = INFERNAL[int(s.n) % INFERNAL.size()]
	var it: Dictionary = DB.make_gear("arm", int(s.c.rar), maxi(10, g.best_floor), base)
	for k in it.s: it.s[k] = float(it.s[k]) * 1.6
	it.name = "Infernal " + str(it.name).split(" ")[-1]; it.infernal = true
	if g.player.bag.size() < g.player.BAGMAX: g.player.bag.append(it)
	else: g.add_pickup("item", g.player.x, g.player.z, {"it": it})
	s.erase("c"); s.n = int(s.n) + 1
	g.life.contracts = int(g.life.get("contracts", 0)) + 1
	Sfx.play("rumble", -6.0, 0.6)
	g.save_now()
	return it


func on_kill(e) -> void:
	if e.minion or e.ai == "spawner": return
	count("kills")
	if e.has_meta("titan"): count("titan")
	if e.m.get("boss", false) and not g.in_wild and not g.in_town: count("boss")
	if e.m.get("elder", false): count("elder")


func on_floor(f: int, best: int) -> void:
	if f > best: count("floors")
	if maxi(f, best) > GATE: _cry()   # already past floor 10 (an older save): the King's word is owed


## how many floors are behind you: every floor above the deepest you stood on, or a deeper one whose guardian you beat
## (prog.best is only where you have been: a floor you just stepped onto is not cleared)
func cleared() -> int:
	return maxi(int(g.prog.get("best", 0)) - 1, int(g.prog.get("cleared", 0)))


## floor f's guardian fell (Game.kill): floor 10 is cleared once the Colossus falls, not when you arrive
func on_cleared(f: int) -> void:
	g.prog.cleared = maxi(int(g.prog.get("cleared", 0)), f)
	if f >= GATE: _cry()


func _cry() -> void:
	if g.prog.has("rGateTold"): return
	g.prog.rGateTold = 1
	g.say("Floor %d is cleared! King Aldric orders it cried in every street: the whole world, every kingdom, house and stable is yours to find." % GATE, Color("#f6cf4e"))
	Sfx.play("level", -4.0)


func draw(s0, R: Rect2, x: float, y: float) -> void:
	var s := S()
	s0._txt(Vector2(x, y), "Satan", 26, Color("#ff5a3a"))
	y = s0._wrap(Vector2(x, y + 28), "\"Looking for power? I offer contracts: brutal tasks, like slaying titans, bosses or hundreds of monsters. Finish one, and I reward you with infernal gear you cannot get anywhere else.\"", 14, Color("#e8c8b8"), R.size.x - 60) + 10
	if s.has("c") and s.c is Dictionary:
		var c: Dictionary = s.c
		s0._txt(Vector2(x, y + 16), "Your contract: %s · %d / %d" % [c.txt, mini(int(c.have), int(c.need)), int(c.need)], 16, Color("#ffd0b0"))
		s0._btn(Rect2(x, y + 30, 300, 32), "Collect your reward" if int(c.have) >= int(c.need) else "Not done yet", "dpcollect", null, int(c.have) >= int(c.need), int(c.have) >= int(c.need))
		s0._btn(Rect2(x + 310, y + 30, 220, 32), "Tear it up", "dptear")
	else:
		s0._txt(Vector2(x, y + 16), "Contracts on offer (one at a time; each one he gives is harder):", 14, Color("#c8b8b0"))
		var L := offer()
		for i in L.size():
			s0._btn(Rect2(x, y + 30 + i * 40, 560, 34), "%s · reward: %s infernal gear" % [L[i].txt, DB.RN[mini(int(L[i].rar), DB.RN.size() - 1)]], "dptake", i)
	s0._txt(Vector2(x, R.end.y - 40), "Contracts fulfilled: %d" % int(s.n), 13, Color("#a89a90"))
	if s0.msg != "": s0._txt(Vector2(x, R.end.y - 18), s0.msg, 15, s0.msg_c)


func act(s0, a: String, arg) -> void:
	match a:
		"dptake": take(offer()[int(arg)])
		"dptear": S().erase("c"); s0.say("Satan: \"Pity.\"")
		"dpcollect":
			var it := collect()
			if not it.is_empty(): s0.say("Satan hands you %s, still warm." % it.name, Color("#ff9a7a"))


# ---------------------------------------------------------------- the gates of Aldmoor

## the original's newest build keeps the gates open from the start (rOpen returns true: "the Forgeborn Depths are
## out on the Plains", 2026-12-17); only the King's word at Floor 10 is left (rGateTick). Part 49 follows it.
func gates_open() -> bool:
	return true


## a save from before this part already knows the world: its gates stay open
func on_load() -> void:
	if not g.prog.has("gatesV"): g.prog.gatesV = 1; g.prog.gates = 1


func on_new() -> void:
	if g.prog.has("gatesV"): return
	g.prog.gatesV = 1
	if int(g.prog.get("best", 0)) > 1 or g.prog.has("base") or g.prog.has("orr"): g.prog.gates = 1   # a world from before Part 47
	var A := OS.get_cmdline_user_args()   # the older test suites walk out of the gate on a fresh world
	if A.size() > 0 and str(A[0]).ends_with("test") and A[0] != "--deeptest": g.prog.gates = 1


func tick(dt: float) -> void:
	_cd -= dt
	_sleeper_tick(dt)
	if g.in_wild and g.prog.get("gates", 0) != 1: g.prog.gates = 1
