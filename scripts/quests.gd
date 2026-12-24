class_name Quests
extends Node
## The Adventurers' Guild, the journal and the achievements (port of guildD/gRank/gQuest/gBoard/guildKill/guildClick,
## jrAdd/jrTick/jrPage and ACH/achTick). Guild progress and the journal live in the slot's progress; achievements
## are life-wide, in the meta save, like the JS.

const GR := ["F", "E", "D", "C", "B", "A", "S"]
const GRP := [0, 100, 300, 700, 1500, 3000, 6000]
const GRC := ["#a89a86", "#9ad0a0", "#7ac0ff", "#b08aff", "#ffb050", "#ff6a5a", "#ffe040"]
const GQT := {"slay": "Slayer", "land": "Hunt", "bounty": "Bounty", "escort": "Escort", "bandit": "Bandit camp", "boss": "Boss", "gather": "Gather", "deep": "Deep hunt"}
const BNAME1 := ["Grisk", "Morrow", "Vexa", "Old Tusk", "Harrow", "Skarn", "Lady Vey", "Gutrot", "Ashmaw", "the Pale Hound"]
const BNAME2 := ["the Ravager", "the Butcher", "of the Ditch", "the Unkillable", "Skullsplitter", "the Cruel"]
var ACH: Array = [
	["first", "First Blood", "Slay your first monster", "kills", 1], ["slay100", "Slayer", "Slay 100 monsters", "kills", 100],
	["slay1k", "Reaper", "Slay 1,000 monsters", "kills", 1000], ["slay10k", "Extinction", "Slay 10,000 monsters", "kills", 10000],
	["f5", "Into the Dark", "Reach floor 5", "maxFloor", 5], ["f10", "Deep Delver", "Reach floor 10", "maxFloor", 10],
	["f20", "Abyss Walker", "Reach floor 15", "maxFloor", 15], ["f30", "Unbroken", "Reach floor 20, where the Colossus sleeps", "maxFloor", 20],
	["f50", "Legend of the Depths", "Defeat the Colossus on floor 20", "endless", 1], ["f101", "Endless", "Reach floor 100", "maxFloor", 100],
	["boss1", "Giant Slayer", "Defeat a boss", "bosses", 1], ["boss10", "Boss Hunter", "Defeat 10 bosses", "bosses", 10],
	["titan", "Titanfall", "Bring down a Titan", "titans", 1], ["rush", "Survivor", "Survive a Mob Rush", "rushes", 1],
	["dash", "Nimble", "Dash 100 times", "dashes", 100], ["secret", "Explorer", "Find a secret room", "secrets", 1],
	["grid", "Fully Dressed", "Wear something in every gear slot", "grid8", 1], ["rich", "Tycoon", "Hold 10,000 coins at once", "rich", 1],
	["guildS", "Living Legend", "Reach S-rank in the Adventurers' Guild", "guildS", 1], ["caves", "Spelunker", "Clear 10 caves", "caves", 10],
	["home", "Homeowner", "Claim a house", "homes", 1], ["crafter", "Smith", "Craft a weapon", "crafted", 1]]

var g
var JR := {}
var t_ach := 1.0
var t_jr := 2.0
var t_bounty := 1.0


func _ready() -> void:
	var f := FileAccess.open("res://data/journal.json", FileAccess.READ)
	JR = JSON.parse_string(f.get_as_text())


# ---------------------------------------------------------------- the guild

func gd() -> Dictionary:
	if not g.prog.has("guild"): g.prog.guild = {"pts": 0, "q": [], "board": [], "bt": 0.0, "done": 0}
	var G: Dictionary = g.prog.guild
	for k in ["q", "board"]:
		if not (G.get(k) is Array): G[k] = []
	return G


func rank() -> int:
	var p: int = int(gd().pts); var r := 0
	while r < 6 and p >= GRP[r + 1]: r += 1
	return r


## a guild quest of rank r (gQuest)
func make_quest(r: int) -> Dictionary:
	var t: String
	if r < 2: t = ["slay", "slay", "land", "escort", "gather"].pick_random()
	elif r < 4: t = ["slay", "land", "bounty", "escort", "bandit", "gather"].pick_random()
	elif r < 5: t = ["bounty", "bandit", "boss", "land", "slay"].pick_random()
	else: t = ["boss", "deep", "bounty", "bandit"].pick_random()
	var q := {"id": "q%d%d" % [Time.get_ticks_msec(), randi() % 10000], "t": t, "r": r, "have": 0}
	var lands := ["plains", "forest", "frost"]
	if r >= 2: lands += ["hell", "divine", "desert"]
	if r >= 4: lands.append("shattered")
	match t:
		"slay":
			var bodies := {}
			for m in DB.MONS:
				if not m.get("boss", false) and m.body != "spawner": bodies[m.body] = true
			# F and E rank: only what lives round Aldmoor (the gentle start's creatures, data/start_area.json)
			var near: Array = (StartArea.C().get("gentle_bodies", []) as Array).filter(func(b): return bodies.has(b))
			q.body = near.pick_random() if r < 2 and not near.is_empty() else bodies.keys().pick_random(); q.n = 10 + r * 6
			var bn := str((DB.BODY.get(q.body, DB.WEAK.get(q.body, {})) as Dictionary).get("n", str(q.body).capitalize()))
			q.txt = "Slay %d %s%s %s" % [q.n, bn, "s" if q.n > 1 and not bn.ends_with("s") else "", "near Aldmoor" if r < 2 and near.has(q.body) else "anywhere"]
		"land":
			q.bk = lands.pick_random(); q.n = 20 + r * 8
			q.txt = "Slay %d monsters in the %s" % [q.n, Wild.WNAME[q.bk].trim_prefix("The ")]
		"gather":
			var L: Array = g.craft.MATS.filter(func(m): return m.rar >= max(0, r - 1) and m.rar <= r + 1 and m.line != "trophy" and not m.b in ["gate", "yorn"])
			var m2: Dictionary = L.pick_random() if not L.is_empty() else g.craft.MATS[0]
			q.mat = m2.id; q.n = max(2, 8 - int(m2.rar))
			q.txt = "Bring %d × %s to the guild" % [q.n, m2.n]
		"bounty", "bandit":
			var bk: String = lands.filter(func(b): return b != "shattered").pick_random()
			var P: Array = (Realms.caves + Realms.ruins).filter(func(p): return p.bk == bk)
			var P0 = P.pick_random() if not P.is_empty() else {"x": Wild.WC + 200, "z": Wild.WC}
			q.bk = bk; q.x = P0.x + 20; q.z = P0.z + 20; q.n = 1
			if t == "bounty":
				q.nm = BNAME1.pick_random() + " " + BNAME2.pick_random()
				q.txt = "Wanted: %s, last seen in the %s near (%d, %d)" % [q.nm, Wild.WNAME[bk].trim_prefix("The "), q.x, q.z]
			else: q.txt = "Clear the bandit camp in the %s near (%d, %d)" % [Wild.WNAME[bk].trim_prefix("The "), q.x, q.z]
		"escort":
			q.n = 1 + (1 if r > 2 else 0) + (1 if r > 4 else 0)
			q.txt = "Save %d trade wagon%s from an ambush" % [q.n, "s" if q.n > 1 else ""]
		"boss": q.n = 1; q.txt = "Slay a Titan or one of the great bosses"
		_: q.n = 1; q.txt = "Slay a Chasm Leviathan in the Yornlands"
	var mul: float = {"slay": 1.0, "land": 1.1, "escort": 1.3, "gather": 1.0, "bounty": 1.6, "bandit": 1.7, "boss": 3.0, "deep": 3.5}[t]
	q.coins = roundi(80.0 * pow(1 + r, 1.7) * mul); q.pts = roundi(18.0 * (1 + r) * mul)
	q.item = mini(7, r + 1) if randf() < 0.35 + r * 0.07 else -1
	return q


## the notice board: six quests around your rank, fresh every 15 minutes (gBoard)
func board(force := false) -> Array:
	var G := gd()
	var now := Time.get_unix_time_from_system()
	if force or G.board.is_empty() or now - float(G.get("bt", 0.0)) > 15.0 * 60.0:
		var r := rank()
		G.board = []
		for i in 6: G.board.append(make_quest(clampi(r + (-1 if i < 2 else (0 if i < 5 else 1)), 0, 6)))
		G.bt = now
	return G.board


func accept(i: int) -> String:
	var G := gd()
	if i < 0 or i >= G.board.size() or G.q.size() >= 3: return ""
	var q: Dictionary = G.board[i]
	if q.r > rank() + 1: return "That quest needs rank %s." % GR[q.r]
	G.board.remove_at(i); G.q.append(q); jr_add("guild")
	return "Quest accepted: %s." % q.txt


func drop(i: int) -> String:
	var G := gd()
	if i < 0 or i >= G.q.size(): return ""
	var q: Dictionary = G.q[i]; G.q.remove_at(i)
	_despawn_bounty(q.id)
	return "You drop the quest: %s." % q.txt


func turn_in(i: int) -> String:
	var G := gd(); var p = g.player
	if i < 0 or i >= G.q.size(): return ""
	var q: Dictionary = G.q[i]
	if q.t == "gather":
		if p.mats.get(q.mat, 0) < q.n: return "You need %d × %s in your Pouch." % [q.n, g.craft.MATI[q.mat].n]
		p.mats[q.mat] -= q.n
		if p.mats[q.mat] <= 0: p.mats.erase(q.mat)
	elif q.have < q.n: return ""
	var r0 := rank()
	G.q.remove_at(i); G.pts = int(G.pts) + int(q.pts); G.done = int(G.get("done", 0)) + 1
	p.coins += int(q.coins)
	if int(q.item) >= 0:
		var it := DB.make_item(int(q.item), max(1, g.floor_n))
		if p.bag.size() < p.BAGMAX: p.bag.append(it)
		else: g.drop_on_floor(it)
	Sfx.play("stairs")
	var r1 := rank()
	if r1 >= 6: life_set("guildS", 1)
	p.recompute()
	if r1 > r0: return "The Guild Master stamps your card: you are now an adventurer of rank %s!" % GR[r1]
	return "Quest turned in: +%d coins, +%d guild points." % [q.coins, q.pts]


## Guild points from outside the quest board (ranked gates). Says so, and tells you when your rank goes up.
func add_pts(n: int, why: String) -> void:
	if n <= 0: return
	var G := gd()
	var r0 := rank()
	G.pts = int(G.pts) + n
	var r1 := rank()
	if r1 >= 6: life_set("guildS", 1)
	g.player.recompute()   # the rank's perks (damage, coin gain)
	g.say("%s: +%d Guild points." % [why, n], Color("#f6cf4e"), true)
	if r1 > r0:
		g.say("The Guild marks your card: you are now an adventurer of rank %s!" % GR[r1], Color(GRC[r1]) if r1 < GRC.size() else Color("#f6cf4e"))
		Sfx.play("stairs")


func refresh_cost() -> int: return 0 if g.get("lemon") != null and g.lemon.guild_free() else 200 * (1 + rank())   # a rumour can make it free (lemonade.gd)


## guild rank perks: +3% damage and +5% coin gain per rank (guildStats)
func stats(t: Dictionary) -> void:
	if g == null or not (g.prog is Dictionary) or not g.prog.has("guild"): return
	var r := rank()
	t.dmg = float(t.get("dmg", 0.0)) + 0.03 * r
	t.gold = float(t.get("gold", 0.0)) + 0.05 * r


## a kill counts toward quests (guildKill)
func on_kill(e) -> void:
	if e.minion and not e.has_meta("bcamp"): return
	var G := gd()
	var bk := ""
	if g.in_cave: bk = g.cave.bk
	elif g.in_wild: bk = Wild.land_at(e.x, e.z)
	for q in G.q:
		if q.have >= q.n: continue
		var hit := false
		match q.t:
			"slay": hit = e.m.body == q.body
			"land": hit = bk == q.bk and not e.has_meta("cocoon")
			"bounty": hit = e.get_meta("bounty", "") == q.id
			"boss": hit = e.has_meta("titan") or e.has_meta("lairboss")
			"deep": hit = e.has_meta("levi")
			"bandit":
				hit = e.get_meta("bcamp", "") == q.id and not g.enemies.any(func(o): return o != e and o.get_meta("bcamp", "") == q.id and o.hp > 0.0)
		if hit:
			q.have = int(q.have) + 1
			if q.have >= q.n: g.say("Guild quest complete: %s. Turn it in at any Guild Master." % q.txt, Color("#7aff9a")); Sfx.play("stairs")
	if g.get("lemon") != null: g.lemon.on_kill(e)   # the Gilded Lemon's secret missions
	# life stats for the achievements
	if e.m.get("boss", false): life_add("bosses")
	if e.has_meta("titan"): life_add("titans"); jr_add("blades")


## a guild event that isn't a kill (guildEvent): a trade wagon saved from an ambush
func event(kind: String) -> void:
	for q in gd().q:
		if q.t != kind or q.have >= q.n: continue
		q.have = int(q.have) + 1
		if q.have >= q.n: g.say("Guild quest complete: %s. Turn it in at any Guild Master." % q.txt, Color("#7aff9a")); Sfx.play("stairs")


## bounties and bandit camps appear when you come near their mark, and go when you leave
func _bounties() -> void:
	if not g.in_wild: return
	var p = g.player
	for q in gd().q:
		if not (q.t in ["bounty", "bandit"]) or q.have >= q.n: continue
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		var out: bool = g.enemies.any(func(e): return e.get_meta("bounty", "") == q.id or e.get_meta("bcamp", "") == q.id)
		if d < g.far_off() and not out and not Wild.deep:
			var lv: int = Wild.level_at(q.x, q.z) + 6
			var B: Dictionary = Wild.WBIO[q.bk]
			var f0: int = g.floor_n
			g.floor_n = lv
			if q.t == "bounty":
				var pool: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and m.get("elder", false) and m.body in B.bodies)
				var m: Dictionary = (pool.pick_random() if not pool.is_empty() else DB.MONS[0]).duplicate()
				m.name = q.nm; m.s = float(m.s) * 1.4
				var qa: Vector2 = g.lemon.open_near(SafeZone.out(g, Vector2(q.x + 0.5, q.z + 0.5)))   # never by a settlement (moved out past its edge) or inside a cliff
				var e = g.spawn(m, qa.x, qa.y)
				e.hp *= 4.0; e.max_hp = e.hp; e.dmg *= 1.4; e.set_meta("bounty", q.id); e.set_meta("lv", lv)
				g.say("%s is close. Hunt them down!" % q.nm, Color("#ffb070"))
			else:
				var bp: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and m.body in ["knight", "cultist", "goblin", "kobold"] and int(m.get("minF", 1)) <= lv)
				var qc: Vector2 = g.lemon.open_near(SafeZone.out(g, Vector2(q.x + 0.5, q.z + 0.5), 3.0))   # the camp's middle, clear of any settlement, on open ground
				for k in 5:
					var a := k * TAU / 5.0
					var bm: Dictionary = (bp.pick_random() if not bp.is_empty() else DB.MONS[0]).duplicate()
					bm.name = "Bandit"; bm.c = "#5a3a2a"
					var e2 = g.spawn(bm, qc.x + cos(a) * 3.0, qc.y + sin(a) * 3.0)
					e2.set_meta("bcamp", q.id); e2.set_meta("lv", lv)
				g.say("You find the bandit camp. Clear it out!", Color("#ffb070"))
			g.floor_n = f0
		elif d > 90.0 and out: _despawn_bounty(q.id)


func _despawn_bounty(id: String) -> void:
	for e in g.enemies.duplicate():
		if e.get_meta("bounty", "") == id or e.get_meta("bcamp", "") == id: g.enemies.erase(e); e.queue_free()


# ---------------------------------------------------------------- the journal (jrAdd/jrTick/jrPage)

func jr() -> Dictionary:
	if not g.prog.has("jr"): g.prog.jr = {}
	return g.prog.jr


func jr_add(id: String) -> void:
	if not JR.has(id): return
	var J := jr()
	if J.has(id): return
	J[id] = Time.get_unix_time_from_system()
	g.say("Journal: %s — %s" % [JR[id][0], JR[id][1]], Color("#e8d8a0"), true)


## a torn page from a ruin's chest
func jr_page() -> void:
	for i in 16:
		if not jr().has("page%d" % i):
			jr_add("page%d" % i); g.say("You find a torn page. It is in your Journal now.", Color("#e8d8a0"), true); return


func _jr_tick() -> void:
	if not g.in_wild or g.in_cave: return
	var p = g.player
	var bk := Wild.land_at(p.x, p.z)
	if bk != "sea" and g.room == "": jr_add("land_" + bk)   # out in the land itself, not inside a house (Aldmoor's streets are not the plains)
	for id in Realms.K:
		var k: Dictionary = Realms.K[id]
		if not k.get("home", false) and Vector2(k.x - p.x, k.z - p.z).length() < 40.0: jr_add("realm_" + id)
	if Wild.deep: jr_add("sp_chasm")
	for e in g.enemies:
		if e.has_meta("levi"): jr_add("sp_levi")
		elif e.has_meta("void"): jr_add("sp_void")
	if g.yorn.in_land: jr_add("sp_war")
	if not g.yorn.beasts.cocoons.is_empty(): jr_add("sp_coc")
	if g.yorn.beasts.beast != null: jr_add("sp_beasts")
	if g.sky.weather == "rain" and g.sky.wx_k > 0.8: jr_add("storm")


# ---------------------------------------------------------------- achievements (ACH/achTick), life-wide

func life_add(k: String, n := 1) -> void:
	g.life[k] = int(g.life.get(k, 0)) + n


func life_set(k: String, v: int) -> void:
	g.life[k] = max(int(g.life.get(k, 0)), v)


func ach() -> Dictionary:
	if not g.life.has("ach"): g.life.ach = {}
	return g.life.ach


func _ach_tick() -> void:
	var L: Dictionary = g.life
	var p = g.player
	if not g.in_wild and not g.in_town and not g.in_cave: life_set("maxFloor", g.floor_n)
	if p.coins >= 10000: life_set("rich", 1)
	if p.sack.size() >= 10: life_set("grid8", 1)   # head, chest, legs, feet, off hand, 2 rings, 3 trinkets
	life_set("homes", g.prog.get("homes", {}).size())
	var A := ach()
	for a in ACH:
		if A.has(a[0]): continue
		if int(L.get(a[3], 0)) >= int(a[4]):
			A[a[0]] = Time.get_unix_time_from_system()
			g.say("Achievement unlocked: %s — %s" % [a[1], a[2]], Color("#ffe040"), true); Sfx.play("stairs")


func tick(dt: float) -> void:
	if g.in_title or g.over: return
	t_ach -= dt; t_jr -= dt; t_bounty -= dt
	if t_ach <= 0.0: t_ach = 1.0; _ach_tick()
	if t_jr <= 0.0: t_jr = 2.0; _jr_tick()
	if t_bounty <= 0.0: t_bounty = 1.0; _bounties()
