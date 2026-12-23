class_name Expeditions
extends Node
## Structures connected to everything else (port of the original's v126 stage 8: RXK, rxMake, rxOffer, rxAccept,
## rxTick, rxClaim, the quest tracker, RXCART (Ilsabet Marrow), rxAskUI, the lost expedition's camp, RXSTORY "The
## Unmapped Lands", restoration (rxRestoreDef, RXSVC, rxRestoreTick, rxReveal, rxForgeSite, the trading posts and the
## machine), f_forge, lost designs, rxWrite and the new achievements):
## - Expeditions: quests made from real places: find it, explore it to the end, read its history, solve its
##   mechanism, defeat its guardian, find out what happened to a lost expedition, restore it. Up to four at once.
##   Ilsabet Marrow, the royal cartographer in Market Row, gives them out; so do people in the settlements.
## - The Unmapped Lands: Ilsabet's eight-step story through the new lands, ending with you named a Pathfinder.
## - Restoration: watchtowers, observatories, bridges, machines, cold forges and fallen settlements can be made
##   useful again with the land's materials and some coins, over a day or two.
## - Lost designs: eight old blueprints found in puzzle compartments and on beaten guardians.
## - Writings: every inscription, book and journal you read is kept, in the Discovery Journal.

var g
var t := 0.0
var skip := {}           # places she won't offer again this session ("something else")
var offer := {}          # what Ilsabet (or a settler) is offering right now

const K := {
	"discover": ["Find {P}", "Somewhere {D} there is {C} the cartographers have never drawn. Go and see what it is."],
	"explore": ["Explore {P}", "Go all the way {UP} in {P} and come back to tell of it."],
	"lore": ["The history of {P}", "There is writing at {P}. Find it and read it, so the history can be copied into the archive at Aldmoor."],
	"puzzle": ["The mechanism of {P}", "People say there is a mechanism somewhere in {P} that nobody has solved. Solve it."],
	"guardian": ["The guardian of {P}", "Something guards the deepest part of {P}. Defeat it."],
	"lost": ["The lost expedition", "A team of surveyors went into {P} and did not come out. Find out what happened to them."],
	"restore": ["Restore {P}", "{P} could be made useful again. Gather what it needs and restore it."]}
const STORY := [
	["Past the edge of the map", "\"The fog over the western sea has lifted, and there is land behind it. Go and stand on it. Thunderreach, the sailors call the northern part.\"", 300],
	["The Lost Observatory", "\"The star-readers had an observatory somewhere in Thunderreach. If anyone charted those lands, it was them. Find it.\"", 500],
	["What the stars said", "\"Read whatever they left behind. Inscriptions, logbooks, anything.\"", 400],
	["The ringing in the Hour", "\"Their charts mention a cathedral that rings every hour, south of the storms, in a place where time is broken. Go and listen to it.\"", 800],
	["The star that fell", "\"They also drew a star falling into a blank place, far to the south. I didn't believe it. Prove me wrong.\"", 1200],
	["Under the mountain", "\"There is a mountain in Thunderreach that is hollow, and people lived in it once. Go down as far as you dare, into the Hollow Below.\"", 1500],
	["The grave of a giant", "\"One of the Vast lies buried on a battlefield in the south. If the legends are right, its tomb is the size of a town.\"", 2000],
	["Proof", "\"Bring me proof that the old places still hold their secrets. A legendary blueprint, from any of them.\"", 5000]]
const SVC := {"forge": "a working forge with its land's gifts", "trade": "a trading post that sells this land's materials", "watch": "a watchtower that maps every place within a long walk",
	"stars": "an observatory that maps every place in this land", "machine": "a machine that makes something rare every day", "path": "a safe crossing, and the gratitude of travellers"}
const CAMP := ["\"Day 4. The stairs keep going. Hollin says we should turn back. I think we are close.\"", "\"Day 6. Hollin went ahead alone. We heard him laugh, then nothing.\"",
	"\"Day 9. If anyone finds this: tell Ilsabet the map was right. Tell her it is bigger inside than out.\""]
## the lost designs: old blueprints found only in the deepest places
const LOSTBP := [
	{"id": "gladius", "n": "Old Legion Gladius", "ty": "Sword", "pat": "slash", "dmg": 1.25, "spd": 1.1, "req": 6, "leg": "F_gladius", "found": true},
	{"id": "watchbow", "n": "Watchman's Bow", "ty": "Bow", "pat": "bow", "dmg": 1.25, "spd": 1.05, "req": 8, "leg": "F_watchbow", "found": true, "limbs": true},
	{"id": "runehammer", "n": "Rune Hammer", "ty": "Hammer", "pat": "hammer", "dmg": 1.4, "spd": 0.9, "req": 10, "leg": "F_runehammer", "found": true, "runes": true},
	{"id": "pilgrimstaff", "n": "Pilgrim's Staff", "ty": "Staff", "pat": "bolt", "dmg": 1.25, "spd": 1.05, "req": 8, "magic": true, "leg": "F_pilgrimstaff", "found": true},
	{"id": "scalemail", "n": "Scale Hauberk", "ty": "Chestpiece", "arm": "chest", "cls": "M", "req": 8, "mult": 1.3, "leg": "F_scalemail", "found": true},
	{"id": "wardenhelm", "n": "Warden's Helm", "ty": "Helmet", "arm": "helm", "cls": "H", "req": 10, "mult": 1.35, "leg": "F_wardenhelm", "found": true},
	{"id": "mirrorshield", "n": "Mirror Shield", "ty": "Shield", "arm": "shield", "style": "kite", "cls": "M", "req": 10, "mult": 1.35, "leg": "F_mirrorshield", "found": true},
	{"id": "pathboots", "n": "Pathfinder's Boots", "ty": "Boots", "arm": "boots", "cls": "L", "req": 6, "mult": 1.4, "leg": "F_pathboots", "found": true}]
## the new achievements
const ACH := [["rst5", "Curious", "Discover 5 places in the wild", "rstex", 5], ["rst25", "Wayfinder", "Discover 25 places in the wild", "rstex", 25],
	["rst75", "Cartographer", "Discover 75 places in the wild", "rstex", 75], ["newland", "Off the Map", "Set foot in one of the unmapped lands", "newland", 1],
	["lands7", "Every Shore", "Visit all seven unmapped lands", "newland", 7], ["rexp", "Surveyor", "Complete an expedition", "rexp", 1],
	["restored", "Rebuilder", "Restore a ruined place", "restored", 1], ["designs", "Lost and Found", "Find a lost design", "designs", 1],
	["pathfinder", "Pathfinder", "Finish The Unmapped Lands", "pathfinder", 1], ["writings", "Archivist", "Collect 20 writings", "writings", 20]]
## where Ilsabet keeps her map table: Market Row
const CART := AldmoorMap.SPOT.cart   # her map room off Market Row (Town.WORKS "cart")


static func setup(gg) -> void:
	for b in LOSTBP:
		if not Forge.BP.any(func(x): return x.id == b.id): Forge.BP.append(b)
	for a in ACH:
		if not gg.quests.ACH.any(func(x): return x[0] == a[0]): gg.quests.ACH.append(a)


func S(): return g.structs
func day() -> int: return int(g.sky.dayn)


func ql() -> Array:
	if not (g.prog.get("rexpQ") is Array): g.prog.rexpQ = []
	return g.prog.rexpQ


func rr() -> Dictionary:
	if not (g.prog.get("rstR") is Dictionary): g.prog.rstR = {}
	return g.prog.rstR


# ---------------------------------------------------------------- expeditions (rxMake, rxOffer, rxAccept, rxTick, rxClaim)

func ok(kind: String, p: Dictionary) -> bool:
	var e: Dictionary = S().dd().get(p.id, {})
	match kind:
		"discover": return e.get("ex", false)
		"explore": return int(e.get("fl", 0)) >= int(p.nf)
		"lore": return e.get("lore", false)
		"puzzle": return e.get("puz", false)
		"guardian": return e.get("guard", false)
		"lost": return e.get("expf", false)
		"restore": return rr().get(p.id, {}).get("s", "") == "done"
	return false


func need(kind: String, p: Dictionary) -> bool:
	var TT: Dictionary = Structs.T[p.t]
	match kind:
		"explore", "lost": return TT.has("in")
		"lore": return float(TT.get("lore", 0.0)) > 0.5
		"puzzle": return TT.has("puz") and TT.has("in")
		"guardian": return TT.has("guard") and TT.has("in")
		"restore": return not restore_def(p).is_empty()
	return true


func make(kind: String, p: Dictionary, giver: String) -> Dictionary:
	var TT: Dictionary = Structs.T[p.t]
	var nm: String = "an unknown landmark" if kind == "discover" else p.name
	var c: String = Structs.CAT[TT.cat][0].to_lower()
	var lv := Wild.level_at(p.x, p.z)
	var mats: Array = g.craft.MATS.filter(func(m): return m.b == p.land and int(m.t) == mini(4, 1 + lv / 30) and m.line != "trophy")
	var R := Structs.rnd(p.seed + kind.length())
	var desc: String = str(K[kind][1]).replace("{P}", nm).replace("{D}", Structs.dir_txt(p.x, p.z)).replace("{C}", ("an " if c[0] in "aeiou" else "a ") + c)
	desc = desc.replace("{UP}", "to the top" if TT.has("in") and TT["in"][2] == "up" else "to the bottom")
	return {"id": "q%d_%d" % [int(Time.get_unix_time_from_system()) % 1000000000, R.randi() % 10000], "k": kind, "st": p.id, "giver": giver,
		"title": str(K[kind][0]).replace("{P}", nm), "desc": desc, "lv": lv, "s": "active",
		"rw": {"c": roundi(120 + lv * 14 + (400 if TT.has("rare") else 0)), "xp": 20 + lv, "mat": mats[R.randi() % mats.size()].id if not mats.is_empty() else ""}}


## a fitting expedition for someone your level, nearest first, never one you already have
func make_offer(giver: String, near = null) -> Dictionary:
	var have := {}
	for q in ql():
		if q.s != "claimed": have[q.st] = true
	var plv: int = maxi(1, int(Skills.sk(g).L))
	var ref: Vector2 = near if near != null else Vector2(Realms.KX + 24, Realms.KZ + 22)
	var P: Array = Structs.list.filter(func(p): return not have.has(p.id) and not p.has("leg") and not skip.has(p.id))
	P.sort_custom(func(a, b): return Vector2(a.x - ref.x, a.z - ref.y).length() < Vector2(b.x - ref.x, b.z - ref.y).length())
	var D: Dictionary = S().dd()
	for p in P.slice(0, 60):
		if Wild.level_at(p.x, p.z) > plv + 25 and near == null: continue
		var kinds: Array = K.keys().filter(func(k): return need(k, p) and not ok(k, p) and (k != "discover" or not D.has(p.id)))
		if kinds.is_empty(): continue
		return make(kinds[abs(hash(p.id + giver)) % kinds.size()], p, giver)
	return {}


func accept(q: Dictionary) -> bool:
	if ql().filter(func(x): return x.s == "active").size() >= 4:
		g.say("You are already carrying four expeditions. Finish one first.", Color("#ff9a7a")); return false
	ql().append(q)
	if q.k == "discover":
		var e: Dictionary = S().mark(q.st)
		if not e.has("t"): e.t = Time.get_unix_time_from_system(); e.day = day()
		e.hint = true
	g.say("Expedition: %s. %s" % [q.title, q.desc], Color("#e8d8b0"))
	Sfx.play("coin", -8.0, 0.7)
	return true


func claim(id: String) -> void:
	for q in ql():
		if q.id != id or q.s != "done": continue
		q.s = "claimed"
		g.player.coins += int(q.rw.c)
		if str(q.rw.mat) != "": g.player.mats[q.rw.mat] = int(g.player.mats.get(q.rw.mat, 0)) + 2
		Skills.give_xp(g, float(q.rw.xp) * 3.0)
		var mn: String = (", 2 " + g.craft.MATI[q.rw.mat].n) if str(q.rw.mat) != "" and g.craft.MATI.has(q.rw.mat) else ""
		g.say("Reward: %d coins%s." % [int(q.rw.c), mn], Color("#f6cf4e"))
		Sfx.play("coin")
		g.save_now()
		return


func abandon(id: String) -> void:
	g.prog.rexpQ = ql().filter(func(x): return x.id != id)


func tick(dt: float) -> void:
	if g.in_title or g.over: return
	t -= dt
	if t > 0.0: return
	t = 1.5
	for q in ql():
		if q.s != "active" or not Structs.by.has(q.st): continue
		if ok(q.k, Structs.by[q.st]):
			q.s = "done"
			g.say("Expedition complete: %s. Claim your reward in the Discovery Journal (K)." % q.title, Color("#7de07d"))
			Sfx.play("stairs")
			g.quests.life_add("rexp")
	_story_tick()
	_restore_tick()


## the nearest expeditions, for the HUD: [title, what's left]
func tracker() -> Array:
	var out: Array = []
	var p = g.player
	for q in ql():
		if q.s == "claimed" or out.size() >= 2: continue
		var sp = Structs.by.get(q.st)
		var d: String
		if q.s == "done": d = "Done! Claim it in the journal (K)"
		elif sp != null and g.in_wild:
			var dx: float = sp.x - p.x; var dz: float = sp.z - p.z
			var a = atan2(-dx, -dz) - p.yaw
			a = atan2(sin(a), cos(a))
			d = "%d m %s" % [roundi(Vector2(dx, dz).length()), ["↑", "↖", "←", "↙", "↓", "↘", "→", "↗"][roundi(fposmod(a, TAU) / (TAU / 8.0)) % 8]]
		else: d = "Out in the world"
		out.append([q.title, d, q.s == "done"])
	return out


# ---------------------------------------------------------------- the cartographer and the story (RXCART, RXSTORY)

func step() -> int: return int(g.prog.get("rexpS", 0))
func been(land: String) -> bool: return (g.prog.get("rxLand", {}) as Dictionary).has(land)
func found(id: String) -> bool: return S().known(id)


func story_done(i: int) -> bool:
	match i:
		0: return been("thunder")
		1: return found("L_observ")
		2: return S().dd().get("L_observ", {}).get("lore", false)
		3: return found("L_cathedral")
		4: return found("L_star")
		5: return int(g.prog.get("realmD", {}).get("hollow", 0)) >= 1
		6: return found("L_grave")
		7: return not (g.prog.get("rflegBP", {}) as Dictionary).keys().filter(func(k): return str(k).begins_with("L_")).is_empty()
	return false


func story_advance() -> void:
	var i := step()
	if i >= STORY.size() or not story_done(i): return
	g.player.coins += int(STORY[i][2])
	g.prog.rexpS = i + 1
	Skills.give_xp(g, 40.0 + i * 20.0)
	if i == 2:
		for p in Structs.list:
			if p.has("leg"):
				var e: Dictionary = S().mark(p.id)
				if not e.has("t"): e.t = Time.get_unix_time_from_system(); e.day = day()
				e.hint = true
		g.say("Ilsabet copies the star-readers' charts onto yours. Every legendary place is now marked on your map.", Color("#ffd860"))
	elif i == STORY.size() - 1:
		g.say("Ilsabet writes your name on the edge of the royal chart, where the blank used to be. You are a Pathfinder now.", Color("#ffd860"))
		g.quests.life_add("pathfinder")
	else: g.say("Ilsabet pays you %d coins and scribbles furiously on her chart." % int(STORY[i][2]), Color("#f6cf4e"))
	Sfx.play("stairs")
	g.save_now()


func _story_tick() -> void:
	if not g.in_wild: return
	var b := Wild.land_at(g.player.x, g.player.z)
	if not b in Lands.SURFACE: return
	var L: Dictionary = g.prog.get("rxLand", {})
	if L.has(b): return
	L[b] = Time.get_unix_time_from_system(); g.prog.rxLand = L
	g.say("%s. %s" % [Wild.WNAME[b], Lands.L(b).j], Color("#ffd860"))
	g.quests.life_add("newland")


## settlers ask for help with places near them (rxAskUI)
func ask_from(s: Dictionary) -> bool:
	var p: Dictionary = Structs.by[s.id]
	if randf() >= 0.4 or ql().any(func(q): return q.giver == p.name and q.s == "active"): return false
	var q := make_offer(p.name, Vector2(p.x, p.z))
	if q.is_empty(): return false
	q.desc = "\"%s\" (asked by someone at %s)" % [q.desc, p.name]
	offer = q
	g.stations.open("rxask")
	return true


# ---------------------------------------------------------------- the lost expedition's last camp

func camp_floor(p: Dictionary) -> void:
	if not ql().any(func(q): return q.s == "active" and q.k == "lost" and q.st == p.id): return
	var rest: Array = g.dun.rooms.slice(1).filter(func(r): return r != g.dun.stairs)
	if rest.is_empty(): return
	var r0: Dictionary = rest[0]
	var x: float = r0.cx + 0.5; var z: float = r0.cz + 0.5
	var n := Node3D.new(); n.position = Vector3(x, 0, z); S().add_child(n)
	var tent := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 1.1; cm.height = 1.5; cm.radial_segments = 4; tent.mesh = cm
	tent.material_override = Art.cloth("burlap", Color("#a08c64")); tent.position.y = 0.75; tent.rotation.y = 1.0; n.add_child(tent)
	Shattered.tent_flap(n, Vector3.ZERO, 1.1, 1.5, 4, 1.0, Vector2(0.4, 0.9), HouseKit.mat("world/old_timber", Color(0.16, 0.14, 0.12)), Art.cloth("burlap", Color("#6a4a3a")))
	Interiors.furniture(n, [{"k": "crates", "size": Vector3(0.6, 0.8, 0.36), "xf": Transform3D(Basis(Vector3.UP, 0.4).scaled(Vector3(1, 0.62, 1)), Vector3(0.95, -HomeKit.FLOOR, 0.35))}])
	for q in [[Vector3(0.3, 0.05, 0.22), 0.0, Art.cloth("leather", Color("#5a3222"))], [Vector3(0.27, 0.035, 0.195), 0.035, Art.cloth("linen", Color("#e8dcc0"))]]:   # the journal, open on it
		HouseKit._box(n, q[0], Vector3(0.95, 0.46 + q[1], 0.35), q[2], 0.4)
	S().inside.append({"key": "rxcamp", "x": x + 0.9, "z": z + 0.4, "n": "read the surveyors' journal", "node": n, "id": p.id})


func read_camp(s: Dictionary) -> void:
	S().mark(s.id).expf = true
	var p: Dictionary = Structs.by[s.id]
	g.say("The surveyors' journal: " + " ".join(CAMP), Color("#e8dcc0"))
	write("Surveyors' journal (%s)" % p.name, " ".join(CAMP))


# ---------------------------------------------------------------- restoration (rxRestoreDef, rxRestoreUI, rxRestoreTick)

func restore_def(p: Dictionary) -> Dictionary:
	var TT: Dictionary = Structs.T[p.t]
	if TT.has("leg"): return {}
	var svc := ""
	if TT.kit == "forgeruin": svc = "forge"
	elif p.t == "v_bridge": svc = "path"
	elif p.t in ["t_watch", "a_watch", "t_signal", "m_post"]: svc = "watch"
	elif p.t == "t_observ": svc = "stars"
	elif p.t == "x_machine": svc = "machine"
	elif TT.cat == "settle" and p.cond != "kept": svc = "trade"
	if svc == "": return {}
	var R := Structs.rnd(p.seed + 77)
	var M: Array = g.craft.MATS.filter(func(m): return m.b == p.land and int(m.t) <= 2 and m.line != "trophy")
	if M.is_empty(): return {}
	var a: Dictionary = M[R.randi() % M.size()]; var b: Dictionary = M[R.randi() % M.size()]
	var nd: Array = [[a.id, 4 + R.randi() % 4]]
	var nb := 3 + R.randi() % 3
	if b.id != a.id: nd.append([b.id, nb])
	return {"svc": svc, "need": nd, "coins": roundi(200 + Wild.level_at(p.x, p.z) * 12), "days": 1 + R.randi() % 2}


func can_restore(p: Dictionary) -> bool:
	var D := restore_def(p)
	if D.is_empty() or rr().has(p.id): return false
	for q in D.need:
		if int(g.player.mats.get(q[0], 0)) < int(q[1]): return false
	return g.player.coins >= int(D.coins)


func begin_restore(p: Dictionary) -> String:
	if not can_restore(p): return "You don't have what it needs yet."
	var D := restore_def(p)
	for q in D.need:
		g.player.mats[q[0]] = int(g.player.mats[q[0]]) - int(q[1])
		if int(g.player.mats[q[0]]) <= 0: g.player.mats.erase(q[0])
	g.player.coins -= int(D.coins)
	rr()[p.id] = {"s": "work", "done": day() + int(D.days), "svc": D.svc}
	_rebuild(p)
	Sfx.play("hit", -6.0, 0.6)
	g.save_now()
	return "Workers arrive with ropes and scaffolding. %s will be restored in %d day%s." % [p.name, D.days, "s" if int(D.days) > 1 else ""]


func restored(id: String) -> bool: return rr().get(id, {}).get("s", "") == "done"


func _restore_tick() -> void:
	for id in rr():
		var r0: Dictionary = rr()[id]
		if r0.get("s", "") == "done" and r0.get("svc", "") == "forge" and Structs.by.has(id): forge_site(Structs.by[id])   # after loading a save
	for id in rr():
		var r: Dictionary = rr()[id]
		if r.s != "work" or day() < int(r.done): continue
		r.s = "done"
		var p = Structs.by.get(id)
		if p == null: continue
		g.say("%s is restored. It is now %s." % [p.name, SVC[r.svc]], Color("#7de07d"))
		Sfx.play("stairs")
		g.quests.life_add("restored")
		if r.svc == "forge": forge_site(p)
		if r.svc == "watch": reveal(p, 900.0, "")
		if r.svc == "stars": reveal(p, 0.0, p.land)
		_rebuild(p)


func _rebuild(p: Dictionary) -> void:
	if S().built.has(p.id): S().unbuild(p.id); S().build(p)


## a restored watchtower maps everything within a long walk; an observatory, a whole land
func reveal(p: Dictionary, rad: float, land: String) -> int:
	var n := 0
	for q in Structs.list:
		if (land != "" and q.land != land) or (land == "" and Vector2(q.x - p.x, q.z - p.z).length() > rad): continue
		if not S().dd().has(q.id):
			var e: Dictionary = S().mark(q.id); e.t = Time.get_unix_time_from_system(); e.day = day(); e.hint = true
			n += 1
	g.say("%d more places are now marked on your map." % n, Color("#e8d8b0"))
	return n


## a restored cold forge becomes a forge site of your own (rxForgeSite)
func forge_site(p: Dictionary) -> String:
	var k: String = "rs_" + str(p.id)
	var EL0 := {"hell": "fire", "ashen": "fire", "frost": "frost", "thunder": "shock", "drowned": "frost", "divine": "holy", "hour": "holy", "verdant": "poison", "forest": "poison",
		"unwritten": "void", "battle": "void", "shattered": "void", "wyrm": "fire", "desert": "shock"}
	if not Forge.SITE.has(k):
		var el: String = EL0.get(p.land, "")
		var s := {"n": p.name, "land": p.land, "col": "#ffb060", "q": 0.05, "own": true, "dun": true, "fx": "You restored this forge. " + ("Work here takes on %s. " % el if el != "" else "") + "+5% quality."}
		if el != "": s.el = el
		Forge.SITE[k] = s
	return k


## a trading post: local goods, new every day (rxTradeUI)
func trade_stock(p: Dictionary) -> Array:
	var R := Structs.rnd(p.seed + day())
	var M: Array = g.craft.MATS.filter(func(m): return m.b == p.land and int(m.t) <= 2 and m.line != "trophy")
	var out: Array = []
	for i in 4:
		if M.is_empty(): break
		var m: Dictionary = M[R.randi() % M.size()]
		if not out.has(m): out.append(m)
	return out


func trade_price(m: Dictionary) -> int: return roundi((30 + int(m.lv) * 4) * (1.0 + int(m.rar) * 0.4))


func buy_trade(m: Dictionary) -> String:
	var c := trade_price(m)
	if g.player.coins < c: return "Not enough coins."
	g.player.coins -= c
	g.player.mats[m.id] = int(g.player.mats.get(m.id, 0)) + 1
	Sfx.play("coin", -6.0)
	return "Bought %s." % m.n


func use_machine(p: Dictionary) -> String:
	var r: Dictionary = rr().get(p.id, {})
	if int(r.get("last", -1)) == day(): return "The machine hums. It has nothing more for you today."
	r.last = day()
	var M: Array = g.craft.MATS.filter(func(m): return m.b == p.land and int(m.t) >= 3 and m.line != "trophy")
	if M.is_empty(): return "The machine hums."
	var m: Dictionary = M.pick_random()
	g.player.mats[m.id] = int(g.player.mats.get(m.id, 0)) + 1
	return "The machine coughs out %s." % m.n


# ---------------------------------------------------------------- lost designs and writings

func lost_design() -> Dictionary:
	var P: Dictionary = g.prog.get("rflegBP", {})
	var L: Array = LOSTBP.filter(func(b): return not P.has(b.leg))
	if L.is_empty(): return {}
	var b: Dictionary = L.pick_random()
	P[b.leg] = Time.get_unix_time_from_system(); g.prog.rflegBP = P
	g.say("Lost design found: %s. You can forge it at any forge now." % b.n, Color("#9fd0ff"))
	g.quests.life_add("designs")
	return b


func write(title: String, text: String) -> void:
	if not (g.prog.get("rxWrit") is Dictionary): g.prog.rxWrit = {}
	if g.prog.rxWrit.has(title): return
	g.prog.rxWrit[title] = {"t": Time.get_unix_time_from_system(), "text": text}
	g.quests.life_add("writings")
