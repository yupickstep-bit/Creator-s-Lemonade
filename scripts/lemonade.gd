class_name Lemonade
extends Node
## The Gilded Lemon (owner asked, 21 Dec 2026): Aldmoor's lemonade shop, its own building in the south-east corner by
## the castle wall (HouseKit, a sign, Tansy Vell at her counter inside). Data in data/lemonade.json, saved per character
## in prog.lemon (new key, additive; an older save simply starts without one). All rule-based, no AI.
## - Lemonade potions: bought into your satchel (up to `carry` of each), drunk with R (the bottle marked ready, else the
##   first you have) or from the counter. Healing, mana and cures at once; their buffs go through prog.elix, the same
##   timed blessings the road towns' alchemists sell (Roads.stats), so they show and wear off the same way.
## - Rumours: pay Pip the pot-boy to spread one (one at a time, for some minutes). Each changes Aldmoor: traders' prices
##   (Chronicle.price_f, so every merchant), the shop's own prices, what Quiet Wren asks, a free guild board, and what
##   people say (Chronicle remarks, greetings and talk rumours). A boast you have no renown for falls flat (`flop`).
## - Whispers: Quiet Wren sells exclusive information that opens secret missions (each with a goal, a place and a
##   reward): hunt a named foe that comes out when you near its place, go somewhere (some only at night), slay a number
##   of one kind of foe, bring materials, or reach a floor of the Depths. Turned in at the shop.
## - The shop's own secret mission, "The Creator's Last Page", opens after `creator_after` missions: it puts the
##   Creator's Lemonade back on the shelf. Deeds for all this are written in your Chronicle (data/chronicle.json, k
##   "lemon" and "lemonshop").

static var D := {}
var g
var t := 0.0
var tab := "lemon"
var _mode := ""
var _spots := {}       # a hunt's spot per mission and place (hunt_spot), found once; not saved
var _icons := {}   # potion id -> its icon (icon())
var drink_cd := 0.0
var _rng := RandomNumberGenerator.new()


static func setup() -> void:
	if not D.is_empty(): return
	var f := FileAccess.open("res://data/lemonade.json", FileAccess.READ)
	if f: D = JSON.parse_string(f.get_as_text())


func _ready() -> void:
	setup()
	_rng.randomize()


## the saved state: bag {potion: n}, pick (the bottle R drinks), rum {id, u, flop}, m {mission: {st, have, step, day}},
## credit (coins toward the next whisper), fame (renown from missions), off (a lasting discount), creator, seen
func S() -> Dictionary:
	if not (g.prog.get("lemon") is Dictionary): g.prog.lemon = {}
	var L: Dictionary = g.prog.lemon
	for k in ["bag", "rum", "m"]:
		if not (L.get(k) is Dictionary): L[k] = {}
	return L


func now() -> float: return Time.get_unix_time_from_system()


func shop() -> Dictionary: return D.get("shop", {})


# ---------------------------------------------------------------- lemonade potions

func potion(id: String) -> Dictionary:
	for p in D.get("potions", []):
		if p.id == id: return p
	return {}


func on_shelf() -> Array:
	return (D.get("potions", []) as Array).filter(func(p): return not p.has("need") or bool(S().get(str(p.need), false)))


func price(p: Dictionary) -> int:
	return maxi(1, roundi(float(p.price) * Skills.cha_f(g) * lemon_k()))


func have(id: String) -> int: return int(S().bag.get(id, 0))


func buy(id: String) -> String:
	var p := potion(id)
	if p.is_empty() or not on_shelf().has(p): return ""
	if have(id) >= int(shop().get("carry", 3)): return "Your satchel holds no more %s." % p.n
	var c := price(p)
	if g.player.coins < c: return "Not enough coins."
	g.player.coins -= c
	S().bag[id] = have(id) + 1
	if str(S().get("pick", "")) == "" or have(str(S().pick)) <= 0: S().pick = id
	Sfx.play("coin", -6.0)
	return "Bought a %s. Press %s to drink the bottle marked ready." % [p.n, Final.key_name("lemon")]


## drink one of your bottles: heal, mana, cures, and timed blessings (prog.elix)
func drink(id: String) -> String:
	var p := potion(id)
	if p.is_empty() or have(id) <= 0: return ""
	var pl = g.player
	S().bag[id] = have(id) - 1
	if have(id) <= 0: S().bag.erase(id)
	var bits: Array = []
	if p.has("heal"):
		var h := minf(pl.max_hp - pl.hp, pl.max_hp * float(p.heal))
		pl.mend(pl.max_hp * float(p.heal))
		bits.append("+%d HP" % roundi(h))
	if p.has("mana"): pl.mana = pl.mana_max(); bits.append("mana full")
	if p.get("cure", false) or p.has("heal"): pl.burn = 0.0; pl.pT = 0.0
	var E: Array = g.prog.get("elix", [])
	E = E.filter(func(e): return str(e.get("n", "")) != str(p.n))   # a second cup refreshes the first, it does not stack
	for b in p.get("buffs", []):
		E.append({"k": str(b[0]), "v": float(b[1]), "u": now() + float(b[2]) * 60.0, "n": str(p.n)})
		bits.append(_buff_txt(b))
	g.prog.elix = E
	pl.recompute()
	g.life.lemon_drunk = int(g.life.get("lemon_drunk", 0)) + 1
	Sfx.play("potion", -6.0, 1.1)
	return "You drink the %s: %s." % [p.n, ", ".join(bits)]


func _buff_txt(b: Array) -> String:
	var k := str(b[0])
	var v: String = ("+%d%%" % roundi(float(b[1]) * 100.0)) if k in Player.PCT else ("+%s" % str(snappedf(float(b[1]), 0.1)))
	return "%s %s for %d min" % [v, Player.STAT_NAMES.get(k, k), int(b[2])]


## R: the bottle marked ready, else the first one you carry
func drink_next() -> void:
	if g.over or g.in_title: return
	if drink_cd > 0.0: return
	var id := str(S().get("pick", ""))
	if have(id) <= 0:
		id = ""
		for p in D.get("potions", []):
			if have(p.id) > 0: id = p.id; break
	if id == "": g.say("Your lemonade satchel is empty. The Gilded Lemon in Aldmoor sells more.", Color("#ffd870")); return
	drink_cd = float(shop().get("drink_cd", 2.0))
	g.say(drink(id), Color("#ffe070"))


# ---------------------------------------------------------------- rumours

func rumour_def(id: String) -> Dictionary:
	for r in D.get("rumours", []):
		if r.id == id: return r
	return {}


## the rumour running now ({} when none); a flop gives its `flop` effects instead
func rum() -> Dictionary:
	var R: Dictionary = S().rum
	if R.is_empty() or float(R.get("u", 0.0)) <= now(): return {}
	var r := rumour_def(str(R.get("id", "")))
	if r.is_empty(): return {}
	if bool(R.get("flop", false)): return r.get("flop", {})
	return r


func spread(id: String) -> String:
	var r := rumour_def(id)
	if r.is_empty(): return ""
	if not rum().is_empty(): return "Pip shakes his head: \"One at a time, or nobody believes any of them.\""
	var c := maxi(1, roundi(float(r.cost) * Skills.cha_f(g)))
	if g.player.coins < c: return "Not enough coins."
	g.player.coins -= c
	var flop: bool = r.has("need_tier") and g.chron != null and g.chron.tier_i() < int(r.need_tier)
	S().rum = {"id": id, "u": now() + float(r.min) * 60.0, "flop": flop}
	if r.has("pay") and not flop: g.player.coins += int(r.pay)
	g.life.rumours = int(g.life.get("rumours", 0)) + 1
	g.player.recompute()
	Sfx.play("coin", -8.0)
	if flop: return "Pip spreads it. Nobody who has heard of you believes it, and nobody who hasn't cares."
	return "Pip spreads the word: \"%s\". By evening all Aldmoor has it.%s" % [r.t, (" Tansy slips you %d coins for your trouble." % int(r.pay)) if r.has("pay") else ""]


func rum_left() -> int:
	return maxi(0, ceili((float(S().rum.get("u", 0.0)) - now()) / 60.0))


## what the running rumour does to the traders' prices (Chronicle.price_f, so every merchant in the game)
static func price_k(g0) -> float:
	if g0 == null or g0.get("lemon") == null or not (g0.prog is Dictionary): return 1.0
	return float(g0.lemon.rum().get("price", 1.0))


func lemon_k() -> float: return float(rum().get("lemon", 1.0)) * (1.0 - float(S().get("off", 0.0)))
func info_k() -> float: return float(rum().get("info", 1.0))
func guild_free() -> bool: return bool(rum().get("guild_free", false))


## what Aldmoor says while the rumour runs ("remark", "gossip", "greet")
func rum_lines(kind: String) -> Array:
	return (rum().get(kind, []) as Array).map(func(s): return str(s).replace("$pname", Talk.char_name()))


func remark_line(_guard: bool) -> String:
	var L := rum_lines("remark")
	return str(L[_rng.randi() % L.size()]) if not L.is_empty() else ""


# ---------------------------------------------------------------- secret missions

func all_missions() -> Array:
	var L: Array = (D.get("missions", []) as Array).duplicate()
	if D.has("creator"): L.append(D.creator)
	return L


func mission(id: String) -> Dictionary:
	for m in all_missions():
		if m.id == id: return m
	return {}


func st(id: String) -> Dictionary: return S().m.get(id, {})


## the goal you are on: a mission's own, or the shop mission's current step
func goal(m: Dictionary) -> Dictionary:
	if m.has("steps"):
		var i := clampi(int(st(m.id).get("step", 0)), 0, (m.steps as Array).size() - 1)
		return m.steps[i]
	return m.goal


func at_of(m: Dictionary) -> String:
	var G := goal(m)
	return str(G.get("at", m.get("at", "")))


## a place by its key: {x, z, name, bk}; {} when the world has no such place
func place(at: String) -> Dictionary:
	var kind := at.get_slice(":", 0); var id := at.substr(kind.length() + 1)
	match kind:
		"town":
			for t0 in Realms.towns:
				if str(t0.name) == id: return {"x": float(t0.x), "z": float(t0.z), "name": id + ", " + _land(str(t0.bk)), "bk": str(t0.bk)}
		"king":
			if Realms.K.has(id):
				var k: Dictionary = Realms.K[id]
				return {"x": float(k.x), "z": float(k.z), "name": str(k.get("name", id.capitalize())), "bk": str(k.get("bk", ""))}
		"ruin", "cave":
			for r in (Realms.ruins if kind == "ruin" else Realms.caves):
				if str(r.id) == id: return {"x": float(r.x), "z": float(r.z), "name": ("the old stones" if kind == "ruin" else "the cave mouth") + " in the " + _land(str(r.bk)), "bk": str(r.bk)}
	return {}


func _land(bk: String) -> String: return str(Wild.WNAME.get(bk, bk.capitalize())).trim_prefix("The ")


func needs_ok(m: Dictionary) -> bool:
	var N: Dictionary = m.get("need", {})
	return int(g.prog.get("best", 0)) >= int(N.get("best", 0))


func done_n() -> int:
	var n := 0
	for id in S().m:
		if id != "creator" and str(S().m[id].get("st", "")) == "done": n += 1
	return n


func active() -> Array:
	return all_missions().filter(func(m): return str(st(m.id).get("st", "")) in ["on", "ready"])


## what Quiet Wren has to sell you: the shop's own mission first once it is open, then the next few you can take
func whispers() -> Array:
	var L: Array = []
	if D.has("creator") and st("creator").is_empty() and done_n() >= int(shop().get("creator_after", 5)): L.append(D.creator)
	for m in D.get("missions", []):
		if st(m.id).is_empty(): L.append(m)
		if L.size() >= int(shop().get("whispers_shown", 5)): break
	return L


func info_price(m: Dictionary) -> int:
	if m.id == "creator": return 0
	var c := roundi(float(m.rw.get("coins", 200)) * 0.35 / 10.0) * 10
	return maxi(0, roundi(c * info_k() * Skills.cha_f(g)) - int(S().get("credit", 0)))


func buy_info(id: String) -> String:
	var m := mission(id)
	if m.is_empty() or not st(id).is_empty(): return ""
	if not whispers().has(m): return ""
	if not needs_ok(m): return "Wren looks you over: \"Come back when you've been past floor %d. I don't sell graves.\"" % int(m.need.best)
	if active().size() >= int(shop().get("active_max", 4)): return "Wren shakes her head: \"Finish what you're carrying first.\""
	var c := info_price(m)
	if g.player.coins < c: return "Not enough coins."
	g.player.coins -= c
	if id != "creator": S().credit = 0
	S().m[id] = {"st": "on", "have": 0, "step": 0, "day": _day()}
	Sfx.play("coin", -10.0)
	return "Wren leans in and tells you about %s. ({key:quests} shows it on your quest tracker.)" % m.n


func drop(id: String) -> String:
	if id == "creator" or not str(st(id).get("st", "")) in ["on", "ready"]: return ""
	_despawn(id)
	S().m.erase(id)
	return "You let it go. Wren will sell it again, to you or to somebody else."


func _day() -> int: return int(g.sky.dayn) if g.sky else 0


## the goal, in words, with how far along you are
func goal_text(m: Dictionary) -> String:
	var G := goal(m); var s0 := st(m.id)
	var P := place(at_of(m))
	var where := ("%s (%d, %d)" % [P.name, roundi(P.x), roundi(P.z)]) if not P.is_empty() else ""
	if str(s0.get("st", "")) == "ready": return "Done. Go back to the Gilded Lemon."
	match str(G.t):
		"hunt": return "Hunt %s near %s%s" % [G.nm, where, danger_text(m)]
		"visit": return "Go to %s%s" % [where, " after dark" if G.get("night", false) else ""]
		"slay": return "Slay %d %s%s (%d/%d)" % [int(G.k), _body(str(G.body)), (" in the " + _land(str(G.land))) if G.has("land") else "", int(s0.get("have", 0)), int(G.k)]
		"bring":
			var mi = g.craft.MATI.get(str(G.mat), {})
			return "Bring %d × %s to the Gilded Lemon (you have %d)" % [int(G.k), str(mi.get("n", G.mat)), int(g.player.mats.get(str(G.mat), 0))]
		"floor": return "Reach floor %d of the Depths (deepest: %d)" % [int(G.k), int(g.prog.get("best", 0))]
		"return": return str(G.get("say", "Go back to the Gilded Lemon."))
	return ""


func _cap(s0: String) -> String: return s0.left(1).to_upper() + s0.substr(1)


func _body(b: String) -> String:
	var n: String = str(DB.BODY.get(b, DB.WEAK.get(b, {})).get("n", b))
	return n + "s" if not n.ends_with("s") else n


## can it be turned in now?
func ready(m: Dictionary) -> bool:
	var s0 := st(m.id)
	if str(s0.get("st", "")) == "ready": return true
	if str(s0.get("st", "")) != "on": return false
	var G := goal(m)
	if str(G.t) == "bring": return int(g.player.mats.get(str(G.mat), 0)) >= int(G.k)
	return false


func _mark(m: Dictionary, why: String) -> void:
	var s0 := st(m.id)
	if str(s0.get("st", "")) != "on": return
	if m.has("steps") and int(s0.get("step", 0)) < (m.steps as Array).size() - 1:
		s0.step = int(s0.get("step", 0)) + 1
		g.say("%s: %s" % [m.n, goal_text(m)], Color("#ffe070"))
		if str(goal(m).t) == "return": s0.st = "ready"
		return
	s0.st = "ready"
	g.say("Secret mission done: %s. %s Go back to the Gilded Lemon." % [m.n, why], Color("#ffe070")); Sfx.play("stairs")


## turn a mission in at the shop: its reward, and what came of it
func turn_in(id: String) -> String:
	var m := mission(id)
	if m.is_empty() or not ready(m): return ""
	var G := goal(m); var p = g.player
	if str(G.t) == "bring":
		var mid := str(G.mat)
		p.mats[mid] = int(p.mats.get(mid, 0)) - int(G.k)
		if int(p.mats[mid]) <= 0: p.mats.erase(mid)
	var s0 := st(id); s0.st = "done"; s0.day = _day()
	var R: Dictionary = m.rw
	var bits: Array = []
	if R.has("coins"): p.coins += int(R.coins); bits.append("+%d coins" % int(R.coins))
	var lv := int(Skills.sk(g).get("L", 1))
	var xp := Skills.xp_at(lv) * float(shop().get("reward_xp_k", 18.0)) * (2.0 if id == "creator" else 1.0)
	Skills.give_xp(g, xp); bits.append("+%d EXP" % roundi(xp))
	if R.has("potion"):
		var pid := str(R.potion)
		S().bag[pid] = mini(int(shop().get("carry", 3)), have(pid) + 1); bits.append("a %s" % potion(pid).get("n", pid))
	if R.has("item"):
		var it := DB.make_item(int(R.item), maxi(1, int(g.prog.get("best", 1))))
		if p.bag.size() < p.BAGMAX: p.bag.append(it)
		else: g.drop_on_floor(it)
		bits.append(DB.full_name(it))
	if R.has("info"): S().credit = int(S().get("credit", 0)) + int(R.info); bits.append("%d coins off Wren's next whisper" % int(R.info))
	if R.has("fame"): S().fame = int(S().get("fame", 0)) + int(R.fame); bits.append("+%d renown" % int(R.fame))
	if R.has("lemon_off"): S().off = minf(0.25, float(S().get("off", 0.0)) + float(R.lemon_off))
	if id == "creator":
		S().creator = true
		g.talk_ui.pages(str(m.n), m.get("pages", []), Callable())
	Sfx.play("stairs")
	p.recompute()
	if g.chron: g.chron.check()
	var tail := str(m.get("done", ""))
	return "%s: %s.%s" % [m.n, ", ".join(bits), (" " + tail) if tail != "" else ""]


# ---------------------------------------------------------------- the world: hunts, visits, floors, kills

func tick(dt: float) -> void:
	if drink_cd > 0.0: drink_cd -= dt
	if g.in_title or g.over or not (g.prog is Dictionary): return
	t -= dt
	if t > 0.0: return
	t = 1.0
	var R: Dictionary = S().rum
	if not R.is_empty() and float(R.get("u", 0.0)) <= now():
		var r := rumour_def(str(R.get("id", "")))
		S().rum = {}; g.player.recompute()
		if not r.is_empty(): g.say("Aldmoor has stopped talking about \"%s\"." % r.t, Color("#c8b890"))
	for m in active():
		if str(st(m.id).st) != "on": continue
		var G := goal(m)
		match str(G.t):
			"floor":
				if int(g.prog.get("best", 0)) >= int(G.k): _mark(m, "The warden's book has your name past floor %d." % int(G.k))
			"visit":
				if not g.in_wild or g.in_cave: continue
				var P := place(at_of(m))
				if P.is_empty(): continue
				if Vector2(g.player.x - P.x, g.player.z - P.z).length() < float(shop().get("visit_r", 14.0)) and (not G.get("night", false) or night()):
					_mark(m, "You were there.")
			"hunt": _hunt(m, G)


func night() -> bool:
	var h := int(fmod(g.sky.tod * 24.0 + 6.0, 24.0))
	return h >= 20 or h < 6


## where the named foe waits: by the town's road, or right among the old stones; on open ground you can walk to
## (three spots once sat on cliff tiles: the foe stood inside the rock and never came out). Found once per place.
func hunt_spot(m: Dictionary) -> Vector2:
	var at := at_of(m)
	var P := place(at)
	if P.is_empty(): return Vector2.INF
	var key := "%s@%d,%d" % [m.id, int(P.x), int(P.z)]
	if _spots.has(key): return _spots[key]
	var off := 0.0 if at.begins_with("ruin:") or at.begins_with("cave:") else 28.0
	var q := open_near(SafeZone.out(g, Vector2(P.x + off, P.z + off * 0.5)))   # near the place, never on a settlement's quiet ground
	_spots[key] = q
	return q


## the nearest point to q (rings out to 60 m) on open ground: no cliff, rock, tree, wall, water or chasm on its tile
## or the eight round it, and off every settlement's quiet ground. q itself if there is none.
func open_near(q: Vector2) -> Vector2:
	for r in range(0, 61, 2):
		var n := maxi(1, r * 3)
		for i in n:
			var c := q + Vector2.from_angle(TAU * float(i) / float(n)) * float(r)
			if open_at(c) and (r == 0 or not SafeZone.near(g, c.x, c.y)): return c
	return q


func open_at(c: Vector2) -> bool:
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var t: int = g.wild.tile(floori(c.x) + dx, floori(c.y) + dz)
			if t in Wild.SOLID or t == Wild.T_WATER or t == Wild.T_CHASM: return false
	return not g.wild.is_wall(c.x, c.y)


## how strong a hunted foe is: the land's danger where it waits, and more (0: not a hunt, or no such place)
func danger(m: Dictionary) -> int:
	var G := goal(m)
	if str(G.t) != "hunt": return 0
	var at := hunt_spot(m)
	return 0 if at == Vector2.INF else Wild.level_at(at.x, at.y) + int(G.get("lv_add", shop().get("hunt", {}).get("lv_add", 6)))   # a mission may set its own (the first hunt is gentler)


func danger_text(m: Dictionary) -> String:
	var d := danger(m)
	return "  ·  Danger %d" % d if d > 0 else ""


func _hunt(m: Dictionary, G: Dictionary) -> void:
	if not g.in_wild or g.in_cave or Wild.deep: return
	var at := hunt_spot(m)
	if at == Vector2.INF: return
	var d := Vector2(g.player.x - at.x, g.player.z - at.y).length()
	var out: bool = g.enemies.any(func(e): return e.get_meta("lsm", "") == m.id)
	if d < float(shop().get("spawn_r", 45.0)) and not out:
		var H: Dictionary = shop().get("hunt", {})
		var lv := danger(m)
		var pool: Array = DB.MONS.filter(func(q): return not q.get("boss", false) and q.body == str(G.body))
		if pool.is_empty(): pool = DB.MONS.filter(func(q): return not q.get("boss", false))
		var md: Dictionary = (pool[absi(hash(m.id)) % pool.size()] as Dictionary).duplicate()
		md.name = str(G.nm); md.s = float(md.s) * float(H.get("size_k", 1.35))
		var f0: int = g.floor_n
		g.floor_n = lv
		var e = g.spawn(md, at.x + 0.5, at.y + 0.5)
		g.floor_n = f0
		e.hp *= float(G.get("hp_k", H.get("hp_k", 4.0))); e.max_hp = e.hp; e.dmg *= float(G.get("dmg_k", H.get("dmg_k", 1.35)))
		e.set_meta("lsm", m.id); e.set_meta("lv", lv)
		g.say("%s is here. (%s)" % [_cap(str(G.nm)), m.n], Color("#ffb070"))
	elif d > float(shop().get("despawn_r", 90.0)) and out: _despawn(m.id)


func _despawn(id: String) -> void:
	for e in g.enemies.duplicate():
		if e.get_meta("lsm", "") == id: g.enemies.erase(e); e.queue_free()


## a kill (from Quests.on_kill): a hunted foe, or one more of a kind you were sent to thin out
func on_kill(e) -> void:
	if not (g.prog is Dictionary): return
	var bk := ""
	if g.in_wild and not g.in_cave: bk = Wild.land_at(e.x, e.z)
	for m in active():
		var s0 := st(m.id)
		if str(s0.st) != "on": continue
		var G := goal(m)
		match str(G.t):
			"hunt":
				if e.get_meta("lsm", "") == m.id: _mark(m, "%s is dead." % _cap(str(G.nm)))
			"slay":
				if str(e.m.get("body", "")) == str(G.body) and (not G.has("land") or bk == str(G.land)):
					s0.have = int(s0.get("have", 0)) + 1
					if int(s0.have) >= int(G.k): _mark(m, "That's %d." % int(G.k))


## the quest tracker's lines (story.gd lines): [title, detail, colour]
func tracker() -> Array:
	var L: Array = []
	for m in active().slice(0, 2):
		L.append(["Secret: " + str(m.n), goal_text(m), Color("#ffe070")])
	return L


# ---------------------------------------------------------------- the building: outside, and in

## the shop in the street (Town._lemon built the lemon-washed house, P is its plan, its door north onto the South Lane):
## a sign out over the door with a painted lemon under it, a lemon tree in a tub and a crate of lemons either side
static func facade(t, P: Dictionary) -> void:
	setup()
	var g = t.g
	var SH: Dictionary = D.get("shop", {})
	var door: Vector2 = P.door; var nv: Vector2 = P.nv
	var out := door + nv * 0.9
	var arm: Material = t._surf("wood", Color("#6a4a30"), 0.6)
	t._box(Vector3(0.08, 0.08, 0.9), Vector3(door.x + 1.3, 2.95, door.y + nv.y * 0.95), arm)
	Signs.board(t, str(SH.get("n", "The Gilded Lemon")), Vector3(door.x + 1.3, 2.6, door.y + nv.y * 1.25), 0.0, Color("#ffe070"), 1.9, 0.42)
	var lem := lemon_mesh(0.26)
	lem.position = Vector3(door.x + 1.3, 2.12, door.y + nv.y * 1.25); t.add_child(lem)
	# a lemon tree in a tub and a crate of lemons either side of the door
	var L: Array = []
	for e: Array in [["lemontree", out + Vector2(-2.6, 0.0)], ["lemons", out + Vector2(2.3, 0.0)]]:
		var A: Array = Interiors.data().items[e[0]].size
		L.append({"k": e[0], "size": Vector3(A[0], A[1], A[2]), "xf": Transform3D(Basis(Vector3.UP, PI), Vector3(e[1].x, -HomeKit.FLOOR, e[1].y))})
		g.dun.map[floori(e[1].y) * t.N + floori(e[1].x)] = 1
	Interiors.furniture(t, L)


## a lemon lying on its side: drawn out to a nub at both ends, its peel grained
static func lemon_mesh(r: float) -> MeshInstance3D:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = 24; s.rings = 16
	var A := s.get_mesh_arrays(); var P: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
	for i in P.size(): P[i].y *= 1.22 + 0.24 * pow(absf(P[i].y) / r, 14.0)
	A[Mesh.ARRAY_VERTEX] = P
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
	var st := SurfaceTool.new(); st.create_from(am, 0); st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.rotation.z = PI / 2.0 - 0.3
	mi.material_override = HouseKit.mat("people/leather", Color(1.17, 1.12, 0.29))
	return mi


## inside (r: the room's floor, its door in the north wall): the counter with Tansy Vell behind it, shelves of bottles on
## the back wall, the press, Pip at the rumour table, Quiet Wren's booth. Laid out as the old room was (the door to the
## south) and turned half round onto the real house.
func dress_inside(t, r: Rect2, H: float, P: Dictionary = {}) -> void:
	var N: int = t.N
	var x0 := r.position.x; var z0 := r.position.y; var W := r.size.x; var Dd := r.size.y
	var F := func(v: Vector2) -> Vector2: return Vector2(x0 + x0 + W - v.x, z0 + z0 + Dd - v.y)
	var at := func(n: Node3D, x: float, y: float, z: float) -> void:
		var q: Vector2 = F.call(Vector2(x, z)); n.position = Vector3(q.x, y, q.y); t.add_child(n)
	var solid := func(x: float, z: float) -> void:
		var q: Vector2 = F.call(Vector2(x, z)); g.dun.map[floori(q.y) * N + floori(q.x)] = 1
	var cx := x0 + W / 2.0
	Aldmoor.furnish(t, "lemon", r, H, 0.0, true)   # the counter, the shelves of bottles, the press, the tables; what stands on tiles is made solid here
	# the counter across the room, with a gap at the right end for Tansy
	var cz := z0 + 3.0
	for x in range(int(x0), int(x0 + W) - 2): solid.call(x + 0.5, cz + 0.5)
	for x in range(int(x0), int(x0 + W)): solid.call(x + 0.5, z0 + 0.5)
	solid.call(x0 + W - 1.5, z0 + 1.5); solid.call(x0 + W - 0.5, z0 + 1.5)
	solid.call(x0 + 0.5, cz + 1.6)
	# warm light over the counter
	var lt := OmniLight3D.new(); lt.light_color = Color("#ffd27a"); lt.light_energy = 1.0; lt.omni_range = 7.0; at.call(lt, cx, H - 0.8, cz)
	var SH: Dictionary = shop()
	var face := PI   # everyone inside faces the door (north)
	# Tansy Vell behind the counter
	var tq: Vector2 = F.call(Vector2(cx - 0.5, z0 + 2.55))   # hands on the counter
	var tansy := _folk(t, "merchant", "#c8a040", "#f0d890", str(SH.get("keeper", "Tansy Vell")) + ":f", tq, "lemon")
	tansy.rotation.y = face
	var ts: Vector2 = F.call(Vector2(cx - 0.5, cz + 1.2))
	t.stations.append({"key": "lemon", "n": str(SH.get("keeper", "Tansy Vell")) + ", the keeper", "x": ts.x, "z": ts.y, "node": tansy, "room": r})
	# Pip the pot-boy at the rumour table (left), Quiet Wren in her booth (right)
	for side in [[x0 + 1.8, "lemon_rum", "Pip the pot-boy", "villager", "#6a5a3a", "Pip:m"], [x0 + W - 1.8, "lemon_info", str(SH.get("wren", "Quiet Wren")), "robe", "#2a2a34", str(SH.get("wren", "Quiet Wren")) + ":f"]]:
		var tx: float = side[0]; var tz := z0 + Dd - 3.5   # in the middle of a tile row
		solid.call(tx - 0.5, tz); solid.call(tx + 0.5, tz)
		var c := OmniLight3D.new(); c.light_color = Color("#ffb860"); c.light_energy = 0.7; c.omni_range = 3.5; at.call(c, tx, 1.1, tz)
		var fx: float = tx + (-0.9 if tx > cx else 0.9)
		var who := _folk(t, str(side[3]), str(side[4]), "", str(side[5]), F.call(Vector2(fx, tz - 0.4)), str(side[1]))
		who.rotation.y = face
		var wq: Vector2 = F.call(Vector2(fx + (-0.2 if tx > cx else 0.2), tz + 0.9))
		t.stations.append({"key": side[1], "n": side[2], "x": wq.x, "z": wq.y, "node": who, "room": r})
		if side[1] == "lemon_rum": t.stations[-1].talk = {"key": "n:Pip the pot-boy", "name": "Pip the pot-boy", "extra": {"job": "the pot-boy at the Gilded Lemon", "g": "m", "who": {"age": "teen", "sty": "folksy", "fam": "single", "kids": 0, "from": "Aldmoor"}}}


## the first time you step inside: the shop's story (Game._process, when you first stand in its room)
func first_visit() -> void:
	if bool(S().get("seen", false)): return
	S().seen = true
	var SH: Dictionary = shop()
	g.talk_ui.pages.call_deferred(str(SH.get("n", "The Gilded Lemon")), D.get("lore", []), Callable())


func _folk(t, kind: String, c1: String, c2: String, who: String, at: Vector2, job: String) -> Node3D:
	var f := Folk.make(kind, c1, c2, 1.0, hash(who), who)
	f.position = Vector3(at.x, 0.06, at.y); f.player_ref = g.player   # on the floor boards
	f.activity = "work"; f.work_hint = job
	t.add_child(f)
	g.dun.map[int(at.y) * int(g.dun.N) + int(at.x)] = 1
	return f


# ---------------------------------------------------------------- the page (stations modes lemon, lemon_rum, lemon_info)

func draw(s, R: Rect2, x: float, y: float) -> void:
	if s.mode != _mode:
		_mode = s.mode
		tab = {"lemon_rum": "rum", "lemon_info": "info"}.get(s.mode, "lemon")
	var SH: Dictionary = shop()
	var W := minf(820.0, R.size.x - 60.0)
	s._head(x, y, str(SH.get("n", "The Gilded Lemon")), 26, Color("#ffe070")); y += 30
	var tabs := [["lemon", "Lemonade"], ["rum", "Rumours"], ["info", "Whispers"], ["miss", "Secret missions (%d)" % active().size()]]
	for i in tabs.size(): s._btn(Rect2(x + i * 170, y, 160, 28), tabs[i][1], "lmtab", tabs[i][0], true, tab == tabs[i][0])
	y += 44
	match tab:
		"lemon": _draw_lemon(s, R, x, y, W)
		"rum": _draw_rum(s, R, x, y, W)
		"info": _draw_info(s, R, x, y, W)
		"miss": _draw_miss(s, R, x, y, W)


## a potion's picture, kept: a texture loaded inside _draw and dropped at its end is freed before the frame is drawn,
## and the renderer then draws plain white in its place (the white squares on the shelf)
func icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var path := "res://assets/ui/lemon/%s.png" % id
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]


func _draw_lemon(s, R: Rect2, x: float, y: float, W: float) -> void:
	y = s._wrap(Vector2(x, y), "Tansy Vell wipes the counter. \"Sour now, sweet by the wall's end. What'll it be?\"  {key:lemon} drinks the bottle marked ready.", 14, Color("#c8b890"), W) + 6
	var rows := on_shelf()
	var rh := clampf((s.size.y - 140.0 - (y - R.position.y)) / maxf(1.0, rows.size()), 30.0, 52.0)   # the tallest the panel may grow, not its height now (it fits what is drawn)
	for p in rows:
		var tex := icon(str(p.id))
		if tex: s.draw_texture_rect(tex, Rect2(x, y, rh - 4, rh - 4), false)
		var n := have(p.id)
		s._txt(Vector2(x + rh + 4, y + 16), "%s%s" % [p.n, ("  (you have %d)" % n) if n > 0 else ""], 16, Color(str(p.c)))
		s._txt(Vector2(x + rh + 4, y + 34), UIKit.cut(str(p.d), W - rh - 330, 13), 13, Color("#d8d0c0"))
		if rh >= 48.0 and p.has("buffs"): s._txt(Vector2(x + rh + 4, y + 48), UIKit.cut(", ".join(p.buffs.map(_buff_txt)), W - rh - 330, 12), 12, Color("#a8d890"))
		var bx := x + W - 300
		s._btn(Rect2(bx, y + 6, 110, 26), "Buy %d" % price(p), "lmbuy", p.id, g.player.coins >= price(p) and n < int(shop().get("carry", 3)))
		s._btn(Rect2(bx + 116, y + 6, 76, 26), "Drink", "lmdrink", p.id, n > 0)
		s._btn(Rect2(bx + 198, y + 6, 96, 26), "Ready (%s)" % Final.key_name("lemon"), "lmpick", p.id, n > 0, str(S().get("pick", "")) == p.id and n > 0)
		y += rh


func _draw_rum(s, R: Rect2, x: float, y: float, W: float) -> void:
	y = s._wrap(Vector2(x, y), "Pip the pot-boy hears everything and repeats anything, for a price. One rumour at a time, or nobody believes any of them.", 14, Color("#c8b890"), W) + 4
	var cur := rum()
	if not cur.is_empty():
		var r := rumour_def(str(S().rum.id))
		y = s._wrap(Vector2(x, y), "Aldmoor is talking about \"%s\" for %d more minutes%s." % [r.t, rum_left(), " (and laughing)" if bool(S().rum.get("flop", false)) else ""], 15, Color("#ffe070"), W) + 6
	for r in D.get("rumours", []):
		var c := maxi(1, roundi(float(r.cost) * Skills.cha_f(g)))
		s._txt(Vector2(x, y + 14), str(r.t), 16, Color("#ffd8a0"))
		s._txt(Vector2(x, y + 32), UIKit.cut(_rum_effect(r), W - 170, 13), 13, Color("#c8c0b0"))
		s._btn(Rect2(x + W - 150, y + 6, 150, 26), "Spread it (%d)" % c, "lmrum", r.id, cur.is_empty() and g.player.coins >= c)
		y += 44


func _rum_effect(r: Dictionary) -> String:
	var L: Array = []
	if r.has("price"): L.append("traders' prices %+d%%" % roundi((float(r.price) - 1.0) * 100.0))
	if r.has("lemon"): L.append("lemonade %+d%%" % roundi((float(r.lemon) - 1.0) * 100.0))
	if r.has("info"): L.append("Wren's whispers %+d%%" % roundi((float(r.info) - 1.0) * 100.0))
	if r.get("guild_free", false): L.append("the guild board's refresh is free")
	if r.has("pay"): L.append("Tansy pays you %d" % int(r.pay))
	if r.has("need_tier"): L.append("needs a known name, or it falls flat")
	L.append("people talk about it (%d min)" % int(r.min))
	return ", ".join(L)


func _draw_info(s, R: Rect2, x: float, y: float, W: float) -> void:
	y = s._wrap(Vector2(x, y), "Quiet Wren keeps the back booth. Whatever is said over a cup in this shop, Wren has heard it, and some of it is worth coin to the right knight.", 14, Color("#c8b890"), W) + 2
	if int(S().get("credit", 0)) > 0: s._txt(Vector2(x, y + 12), "Wren owes you %d coins off the next whisper." % int(S().credit), 13, Color("#9ae07a")); y += 18
	s._txt(Vector2(x, y + 12), "Secret missions done: %d of %d" % [done_n(), (D.get("missions", []) as Array).size()], 13, Color("#a89a86")); y += 22
	var L := whispers()
	if L.is_empty(): s._txt(Vector2(x, y + 14), "\"That's all I know. Come back when the town's had more to drink.\"", 15, Color("#d8d0c0")); return
	for m in L:
		var c := info_price(m); var ok := needs_ok(m)
		s._txt(Vector2(x, y + 14), str(m.n) + ("  · the shop's own" if m.id == "creator" else ""), 16, Color("#ffe070") if m.id == "creator" else Color("#ffd8a0"))
		var sub := ("Heard from " + str(m.src) + ".") if m.has("src") else "Tansy wants to talk to you about the ledger."
		if not ok: sub = "Wren won't sell it until you have been past floor %d." % int(m.need.best)
		s._txt(Vector2(x, y + 32), UIKit.cut(sub, W - 290, 13) + danger_text(m), 13, Color("#c8c0b0"))
		s._btn(Rect2(x + W - 170, y + 6, 170, 26), ("Listen (%d)" % c) if c > 0 else "Listen", "lminfo", m.id, ok and g.player.coins >= c)
		y += 44


func _draw_miss(s, _R: Rect2, x: float, y: float, W: float) -> void:
	var A := active()
	if A.is_empty():
		s._wrap(Vector2(x, y), "You are on no secret missions. Quiet Wren sells the whispers that start them.", 15, Color("#d8d0c0"), W)
		return
	for m in A:   # at most shop.active_max; on a small screen the window is drawn smaller (stations' shrink), so none is left out
		var info := UIKit.wrap_lines(str(m.info), W - 190, 13)   # the whole story, wrapped (it was cut with "...")
		s._txt(Vector2(x, y + 14), str(m.n), 17, Color("#ffe070"))
		y += 20
		for ln in info: s._txt(Vector2(x, y + 14), ln, 13, Color("#c8c0b0")); y += 18
		y += 2
		s._txt(Vector2(x, y + 12), goal_text(m), 14, Color("#efe6d6"))
		var rw: Array = []
		for k in ["coins", "potion", "item", "fame", "info"]:
			if m.rw.has(k): rw.append({"coins": "%d coins" % int(m.rw.get("coins", 0)), "potion": str(potion(str(m.rw.get("potion", ""))).get("n", "")), "item": "an item", "fame": "renown", "info": "Wren's goodwill"}[k])
		s._txt(Vector2(x, y + 30), "Reward: " + ", ".join(rw) + ", EXP", 12, Color("#a89a86"))
		s._btn(Rect2(x + W - 170, y - 6, 170, 26), "Turn in", "lmturn", m.id, ready(m))
		if m.id != "creator": s._btn(Rect2(x + W - 170, y + 24, 170, 22), "Let it go", "lmdrop", m.id)
		y += 54


func act(s, a: String, arg) -> void:
	var r := ""
	match a:
		"lmtab": tab = str(arg); return
		"lmbuy": r = buy(str(arg))
		"lmdrink": r = drink(str(arg))
		"lmpick": S().pick = str(arg); r = "The %s is marked ready: %s drinks it." % [potion(str(arg)).get("n", ""), Final.key_name("lemon")]
		"lmrum": r = spread(str(arg))
		"lminfo":
			r = buy_info(str(arg))
			if r.begins_with("Wren leans"): tab = "miss"
		"lmturn":
			if str(arg) == "creator" and ready(mission("creator")): s.close()   # the page Tansy reads you comes next
			r = turn_in(str(arg))
		"lmdrop": r = drop(str(arg))
	if r == "": return
	var bad: bool = r.begins_with("Not enough") or r.contains("shakes her head") or r.contains("holds no more") or r.contains("looks you over")
	s.say(r, Color("#ff9a8a") if bad else Color("#ffe070"))
	if not s.visible: g.say(r, Color("#ffe070"))
