class_name Story
extends Node3D
## Storylines (port of the JS game's v127 stage D: STYD, STYN, STYX, STY13, styTick, styTalk, the Kingdom page,
## the quest tracker and the Storylines page, Part 42). Ten campaigns that begin on their own when the way you play
## points at them (no menu to pick from: a rumour, then a person). Each has six chapters, decisions that are kept
## for good, and endings that follow from what you decided. Eight crossover stories appear when two are finished,
## and a thirteenth, What the Stones Remember, after seven. The Ruler's story gives you the Granary Ward to govern:
## the Kingdom page. The quest tracker (U) shows what you are working on.

static var D := {}
var g
var t := 0.0
var hint_t := 20.0
var duel = null
var dlg := {}                 # the conversation open: {key, who, lines, opts: [[label, Callable]]}
var sel := ""                 # the storyline picked on the Storylines page
var npcs := {}                # story person id -> {node, x, z}
var come_t := 0.0             # seconds until someone may come looking for you again
var qt := true                # the quest tracker is shown (U)
var _last_p := Vector2.INF
var _tames := -1
var box := Rect2()            # where the quest tracker was drawn last frame (the HUD keeps its messages clear of it)

## when a storyline begins: any of these (fact or count, at least n)
const SIG := {"ruler": [["level", 6], ["cleared", 5]], "adventurer": [["guild", 1], ["kill", 60]],
	"conqueror": [["land:shattered", 1], ["kill@shattered", 5], ["boss", 4]], "explorer": [["places", 3], ["writ", 1]],
	"dragon": [["dragon", 1], ["land:wyrm", 1], ["godlore", 1], ["level", 25]], "forbidden": [["deals", 1], ["floor", 12], ["land:unwritten", 1], ["level", 18]],
	"legacy": [["wed", 1], ["age", 30], ["houses", 1], ["level", 15]], "immortal": [["lore:g_time", 1], ["age", 40], ["land:hour", 1], ["land:divine", 1], ["imm", 1], ["level", 22]],
	"beast": [["tame", 1], ["ride", 120], ["beasts", 1], ["level", 12]], "fallen": [["boss", 3], ["graves", 1], ["land:battle", 1], ["land:ashen", 1], ["level", 14]]}
const WHO := {"k:king": "King Aldric", "k:bank": "The Royal Steward", "k:guild": "The Guild Master", "k:rshrine": "Lefisha", "g:velmora": "Archivist Velmora"}
## the town station each existing person stands at
const STATION := {"king": "k:king", "bank": "k:bank", "guild": "k:guild", "shrine": "k:rshrine", "gk:npc:velmora": "g:velmora"}
const CN := {"dist": "paces walked in the world", "grank": "guild rank above Recruit", "floor": "floors deep in the Depths", "level": "character level", "lands": "lands visited", "beasts": "creatures kept",
	"kill": "foes defeated", "boss": "bosses defeated", "big": "great foes defeated", "dragon": "dragons slain", "tame": "creatures tamed", "ride": "tiles ridden", "places": "places found",
	"writ": "writings read", "leg": "legendary places explored", "inside": "places explored inside", "puz": "mechanisms solved", "godlore": "God Dragons met", "calm": "beasts calmed", "wyrmtime": "seconds in the Wyrmreach"}
const KS := [["hap", "Happiness"], ["food", "Food"], ["trade", "Trade"], ["sec", "Security"], ["mil", "Military"], ["loy", "Noble loyalty"], ["rel", "Foreign relations"]]
const KA := [["granary", "Fill the granary", 300, "food+12"], ["guards", "Commission guards", 400, "sec+8,mil+4"], ["merch", "Support the merchants", 350, "trade+10"], ["fest", "Hold a festival", 250, "hap+10"],
	["envoy", "Send an envoy", 300, "rel+9"], ["court", "Host the noble houses", 300, "loy+9"], ["build", "Improve the town", 600, "hap+4,trade+4,sec+2"], ["drill", "Drill the levy", 350, "mil+10,hap-2"]]
const KADV := [["steward", "The Royal Steward", "trade"], ["veyra", "Captain Veyra", "sec"], ["seraphine", "Lady Seraphine", "hap"], ["okon", "Brother Okon", "loy"], ["hesk", "Envoy Tessaly Hesk", "rel"]]
const KEV := [["A late frost has killed half the barley.", [["Buy grain from Thornwood (200)", "tre-200,food+8,rel+3"], ["Ration what there is", "food-8,hap-6"]]],
	["Two houses are feuding in the market, and stalls have been burned.", [["Send the guard", "sec+5,loy-5"], ["Hear both at court", "loy+5,tre-100"], ["Let them tire of it", "trade-6,sec-4"]]],
	["A caravan from Sandhaven asks to trade without tolls.", [["Agree", "trade+8,rel+5,tre-80"], ["Refuse", "rel-5"], ["Half tolls", "trade+4,rel+2"]]],
	["The guard asks for better pay.", [["Pay them (250)", "tre-250,sec+6,mil+3"], ["Refuse", "sec-6,mil-3"], ["Promise it next year", "sec-2,loy-2"]]],
	["Refugees from the border are at the gate.", [["Let them in", "hap+3,food-8,rel+4"], ["Turn them away", "hap-5,sec+3,rel-4"], ["Settle them outside the walls (150)", "tre-150,food-3,hap+2"]]],
	["A plague of rats is in the storerooms.", [["Hire the delvers (120)", "tre-120,food+3"], ["Ignore it", "food-10"]]],
	["A noble offers a large gift, \"with no conditions\".", [["Accept it", "tre+400,loy-6"], ["Decline politely", "loy+4"], ["Accept, and announce it publicly", "tre+400,loy+2,hap+2"]]]]


static func setup() -> void:
	if not D.is_empty(): return
	var f := FileAccess.open("res://data/story.json", FileAccess.READ)
	if f == null: return
	D = JSON.parse_string(f.get_as_text())
	D.ALL = {}
	for k in D.STYD: D.ALL[k] = D.STYD[k]
	D.ALL.origin = D.STY13
	# the crossovers: a story that only exists because you finished two others
	for i in D.STYX.size():
		var X: Array = D.STYX[i]
		D.ALL["x%d" % i] = {"n": X[3], "tag": "Crossover", "c": "#c8d8ff", "ic": "✧", "d": "A story that only exists because you finished two others.", "x": [X[0], X[1]], "who": [], "ch": [X[3]],
			"ends": {"done": [X[3], X[6][X[6].size() - 1], X[7]]}, "st": [{"ch": 0, "at": X[2], "t": X[3], "say": X[4], "obj": X[5], "done": X[6], "xp": 1500, "coins": 1500, "item": 5, "end": 1}]}


func _ready() -> void:
	setup()
	add_ach()


## five achievements per storyline, and two for finishing several (the original's ACH for STYD)
func add_ach() -> void:
	if g == null or g.quests == null or D.is_empty(): return
	var L: Array = []
	for id in D.STYD:
		var Dd: Dictionary = D.STYD[id]
		L.append(["sty_%s_s" % id, Dd.tag + ": a beginning", "Begin \"%s\"" % Dd.n, "sty_%s_s" % id, 1])
		L.append(["sty_%s_c2" % id, Dd.tag + ": deeper", "Reach chapter 3 of \"%s\"" % Dd.n, "sty_%s_c2" % id, 1])
		L.append(["sty_%s_c4" % id, Dd.tag + ": no way back", "Reach chapter 5 of \"%s\"" % Dd.n, "sty_%s_c4" % id, 1])
		L.append(["sty_%s_d" % id, Dd.tag + ": an ending", "Finish \"%s\"" % Dd.n, "sty_%s_d" % id, 1])
		L.append(["sty_%s_u" % id, Dd.tag + ": the road less taken", "Finish \"%s\" with one of its rarer endings" % Dd.n, "sty_%s_u" % id, 1])
	L.append(["stydone3", "Three Lives", "Finish three storylines", "stydone", 3]); L.append(["stydone7", "Seven Lives", "Finish seven storylines", "stydone", 7])
	for a in L:
		if not g.quests.ACH.any(func(x): return x[0] == a[0]): g.quests.ACH.append(a)


# ---------------------------------------------------------------- saved state

func S() -> Dictionary:
	if not g.prog.has("story") or not (g.prog.story is Dictionary): g.prog.story = {}
	var o: Dictionary = g.prog.story
	for k in ["s", "dec", "e", "h", "p", "fl", "boon", "ch", "c", "lands"]:
		if not (o.get(k) is Dictionary): o[k] = {}
	if not (o.get("titles") is Array): o.titles = []
	return o


func add(k: String, n := 1.0) -> void:
	var c: Dictionary = S().c; c[k] = float(c.get(k, 0.0)) + n
	if g.in_wild and not g.in_cave:
		var L := Wild.land_at(g.player.x, g.player.z); c[k + "@" + L] = float(c.get(k + "@" + L, 0.0)) + n


func C(k: String) -> float: return float(S().c.get(k, 0.0))


## facts the stories can count (styF and rspF)
func F(k: String):
	var dd: Dictionary = g.structs.dd() if g.structs else {}
	match k:
		"cleared": return int(g.prog.get("best", 0))
		"guild": return int(g.prog.get("guild", {}).get("pts", 0))
		"grank": return g.quests.rank() if g.quests else 0
		"floor": return maxi(int(g.life.get("maxFloor", 0)), int(g.prog.get("best", 0)))
		"wed": return 1 if Talk.st(g).get("wed") != null else 0
		"deals": return 0
		"imm": return 0
		"houses": return 1 if int(Aldmoor.rh(g).tier) > 0 else 0
		"faith": return Skills.skill(g, "fth")
		"writ": return (g.prog.get("rxWrit", {}) as Dictionary).size()
		"places": return dd.size()
		"inside": return dd.values().filter(func(e): return e.get("in", false) or e.has("fl") or e.get("ex", false)).size()
		"puz": return dd.values().filter(func(e): return e.get("puz", false)).size()
		"leg": return dd.keys().filter(func(id): return str(id).begins_with("L_") and not dd[id].get("hint", false)).size()
		"godlore": return ["g_space", "g_time", "g_wealth", "g_ruler"].filter(func(id): return (g.prog.get("rlore", {}) as Dictionary).has(id)).size()
		"beasts": return (g.mounts.rhc().get("horse", []) as Array).size() + (g.mounts.rhc().get("beast", []) as Array).size() if g.mounts else 0
		"level": return int(Skills.sk(g).get("L", 1))
		"age": return int(Chars.me().get("age", 20)) if Chars.list.size() > 0 else 20
		"graves": return dd.keys().filter(func(id): return Structs.by.has(id) and RegEx.create_from_string("grave|crypt|memorial").search(str(id) + " " + str(Structs.by[id].t)) != null and not dd[id].get("hint", false)).size()
		"lands": return S().lands.size()
	if k.begins_with("land:"): return 1 if S().lands.has(k.substr(5)) else 0
	if k.begins_with("realm:"): return int(g.prog.get("realmD", {}).get(k.substr(6), 0))
	if k.begins_with("lore:"): return 1 if (g.prog.get("rlore", {}) as Dictionary).has(k.substr(5)) else 0
	return null


func val(c: String, land = null) -> float:
	var v = F(c)
	if v != null: return float(v)
	return C(c + "@" + str(land) if land != null and str(land) != "" else c)


func have(o: Dictionary, b) -> int:
	var v := val(o.c, o.get("land"))
	return maxi(0, floori(v if o.get("abs", false) else v - float(b if b != null else 0)))


func obj_ok(o: Dictionary, q: Dictionary) -> bool:
	if o.is_empty() or o.has("ch") or o.has("pay") or o.has("duel"): return false
	var ok := have(o, q.get("b", 0)) >= int(o.n)
	if o.has("and"): ok = ok and have(o.and, q.get("b2", 0)) >= int(o.and.n)
	if o.has("or"): ok = ok or have(o.or, q.get("b2", 0)) >= int(o.or.n)
	return ok


func land_name(k: String) -> String:
	if Wild.WNAME.has(k): return Wild.WNAME[k]
	if not Lands.L(k).is_empty(): return Lands.L(k).n
	return k


func cname(o: Dictionary) -> String:
	var c: String = o.c
	if c.begins_with("land:"): return "visit " + land_name(c.substr(5)).replace("The ", "the ")
	if c.begins_with("realm:"): return "descend into " + str(Lands.L(c.substr(6)).get("n", "the realm"))
	if c.begins_with("lore:"): return "meet the Time Dragon"
	var base: String = CN.get(c.split("@")[0], c)
	return base + ((" in " + land_name(str(o.land)).replace("The ", "the ")) if o.get("land", "") != "" and o.get("land") != null else "")


func prog_text(id: String) -> String:
	var q: Dictionary = S().s[id]; var step: Dictionary = D.ALL[id].st[int(q.i)]; var o: Dictionary = step.get("obj", {})
	if o.has("duel"): return ("Defeat %s in %s" % [o.duel.n, land_name(o.duel.land)]).replace("The ", "the ")
	if o.has("ch"): return "A decision is waiting"
	if o.has("pay"): return "Bring %d coins" % int(o.pay)
	var f := func(oo: Dictionary, b) -> String: return "%d/%d %s" % [mini(int(oo.n), have(oo, b)), int(oo.n), cname(oo)]
	return f.call(o, q.get("b", 0)) + ((", and " + f.call(o.and, q.get("b2", 0))) if o.has("and") else "") + ((", or " + f.call(o.or, q.get("b2", 0))) if o.has("or") else "")


func cur(id: String):
	var q = S().s.get(id)
	if q == null or int(q.st) >= 3: return null
	var st: Array = D.ALL[id].st
	return st[int(q.i)] if int(q.i) < st.size() else null


func at_list(key: String) -> Array:
	var L: Array = []; var s := S()
	for id in s.s:
		var q: Dictionary = s.s[id]
		if int(q.st) >= 3 or not D.ALL.has(id): continue
		var step = cur(id)
		if step != null and step.at == key: L.append(id)
	return L


func who_plain(key: String) -> String:
	if D.STYN.has(key): return D.STYN[key].n
	return WHO.get(key, "someone")


## a story person's name with what they are: "Rowan, the wandering naturalist", but "Marshal Edda Kray of the Tenfold Pact"
static func titled(N: Dictionary) -> String: return str(N.n) + (" " if str(N.t).begins_with("of ") else ", ") + str(N.t)


## the same with the land, for those who find you out in one
func who_where(key: String) -> String:
	var l := str((D.STYN.get(key, {}).get("spot", {}) as Dictionary).get("land", ""))
	return who_plain(key) + (" · " + Wild.WNAME[l] if l != "" else "")


## who a rumour sends you to: the town person its words name (the Royal Steward asking after you), until they have
## passed you on (q.led, an additive key) to the one who begins the story; else that one
func lead_who(id: String) -> String:
	var Dd: Dictionary = D.ALL[id]; var at: String = Dd.st[0].at
	if (S().s.get(id, {}) as Dictionary).get("led") != null: return at
	var h := str(Dd.get("hint", ""))
	for k in WHO:
		if k != at and h.containsn(str(WHO[k])): return k
	return at


## the Depths have been seen by this character (a floor stood on; an older save: a best floor past the first)
func depths_seen() -> bool:
	return C("depths") > 0.0 or int(g.prog.get("best", 0)) > 1


func done(id: String) -> bool:
	var q = S().s.get(id)
	return q != null and int(q.st) == 3


# ---------------------------------------------------------------- talking (styTalk)

## a town station: if a story is waiting with this person, talk about it first
func intercept(st: Dictionary, other: Callable) -> bool:
	var key: String = STATION.get(st.key, "")
	if st.key.begins_with("sty:"): key = st.key.substr(4)
	if key == "": return false
	if _errand_talk(key, other): return true
	for id in S().s:   # the one a rumour named, who was only sent to find you
		var rq: Dictionary = S().s[id]
		if int(rq.st) != 1 or not D.ALL.has(id) or rq.get("led") != null or lead_who(id) != key: continue
		rq.led = 1
		var ob: Array = [["Other business", func(): close_dlg(); other.call()]] if other.is_valid() else []
		_open(key, ["\"Yes, I have been asking after you. %s wants to see you; I was only sent to find you.\"" % who_plain(D.ALL[id].st[0].at)], [["I will go", func(): close_dlg()]] + ob)
		return true
	var L: Array = at_list(key).filter(func(id): return int(S().s[id].q) != 1 or st.key.begins_with("sty:"))
	if L.is_empty() and not st.key.begins_with("sty:"): return false
	talk(key, other if not st.key.begins_with("sty:") else Callable())
	return true


func _open(key: String, lines: Array, opts: Array) -> void:
	dlg = {"key": key, "who": titled(D.STYN[key]) if D.STYN.has(key) else who_plain(key), "lines": lines, "opts": opts}
	g.stations.open("story")


func close_dlg() -> void:
	dlg = {}
	if g.stations.visible and g.stations.mode == "story": g.stations.close()


func talk(key: String, other := Callable()) -> void:
	var s := S(); var L := at_list(key)
	var ob: Array = [["Other business", func(): close_dlg(); other.call()]] if other.is_valid() else []
	if L.is_empty():
		_open(key, [["Good to see you again.", "Nothing more for now. Come back another day."].pick_random()], [["Goodbye", func(): close_dlg()]] + ob); return
	var id: String = L[0]
	for i in L:
		if int(s.s[i].q) == 2: id = i; break
	if int(s.s[id].q) == 2: pass
	else:
		for i in L:
			if int(s.s[i].q) != 1: id = i; break
	var q: Dictionary = s.s[id]; var Dd: Dictionary = D.ALL[id]; var step: Dictionary = Dd.st[int(q.i)]; var o: Dictionary = step.get("obj", {})
	if int(q.st) == 1:
		q.st = 2; g.quests.life_add("sty_" + id + "_s")
		g.say("%s %s: a new storyline has begun. See the Storylines page ({key:stories})." % [Dd.ic, Dd.n], Color(Dd.c))
	if int(q.q) == 2:
		var lines: Array = ([q.r] if q.get("r") != null else []) + (step.get("done", ["It is done."]) as Array)
		_open(key, lines, [["Continue", func(): step_done(id)]]); return
	if int(q.q) == 1: _open(key, [prog_text(id) + "."], [["I am on it", func(): close_dlg()]] + ob); return
	var say: Array = step.say
	if o.has("ch"):
		var opts: Array = []
		for c in o.o:
			var cc: Array = c
			opts.append([cc[1], func(): choose(id, o.ch, cc[0], cc[2]); q.r = cc[3] if cc.size() > 3 else null; q.q = 2; talk(key)])
		opts.append(["Let me think", func(): close_dlg()])
		_open(key, say, opts); return
	if o.has("pay"):
		_open(key, say, [["Pay %d coins" % int(o.pay), func():
			if g.player.coins < int(o.pay): g.say("You do not have %d coins." % int(o.pay), Color("#ff9a8a")); return
			g.player.coins -= int(o.pay); q.q = 2; talk(key)], ["Not now", func(): close_dlg()]] + ob); return
	_open(key, say, [["I will", func(): start(id); close_dlg()], ["Not now", func(): close_dlg()]] + ob)


func start(id: String) -> void:
	var q: Dictionary = S().s[id]; var step: Dictionary = D.ALL[id].st[int(q.i)]; var o: Dictionary = step.get("obj", {})
	q.q = 1
	if o.has("c"): q.b = val(o.c, o.get("land"))
	var o2 = o.get("and", o.get("or"))
	if o2 != null: q.b2 = val(o2.c, o2.get("land"))
	g.say("%s %s: %s" % [D.ALL[id].ic, step.t, prog_text(id)], Color(D.ALL[id].c))


func choose(id: String, chid: String, key: String, eff: String) -> void:
	var s := S()
	if not s.dec.has(id): s.dec[id] = {}
	s.dec[id][chid] = key
	var re := RegEx.create_from_string("^(\\w+)\\.(\\w+)(?:([+-])([\\d.]+))?$")
	for part in eff.split(","):
		var m := re.search(part.strip_edges())
		if m == null: continue
		var gk := m.get_string(1); var k := m.get_string(2); var n := (-1.0 if m.get_string(3) == "-" else 1.0) * (float(m.get_string(4)) if m.get_string(4) != "" else 1.0)
		match gk:
			"e":
				if not s.e.has(id): s.e[id] = {}
				s.e[id][k] = float(s.e[id].get(k, 0.0)) + n
			"h": s.h[k] = float(s.h.get(k, 0.0)) + n
			"p": s.p[k] = float(s.p.get(k, 0.0)) + n
			"y": YornWar.add_standing(YornWar.of(g), k, int(n))   # what a crown of the Yornlands thinks of it
			"f": s.fl[k] = 1
			"kd":
				var K := kd()
				K[k] = maxf(0.0, float(K.get(k, 0.0)) + n) if k == "tre" else clampf(float(K.get(k, 50.0)) + n, 0.0, 100.0)


func reward(step: Dictionary) -> void:
	var L := int(Skills.sk(g).get("L", 1))
	if step.has("xp"): Skills.give_xp(g, float(step.xp) * (1.0 + L * 0.15))
	if step.has("coins"): g.player.coins += roundi(float(step.coins) * (1.0 + L * 0.05))
	if step.get("item") != null: g.add_pickup("item", g.player.x, g.player.z + 0.6, {"it": DB.make_item(mini(7, int(step.item)), maxi(g.floor_n, L))})
	if step.has("fl"): S().fl[step.fl] = 1


func step_done(id: String) -> void:
	var s := S(); var q: Dictionary = s.s[id]; var Dd: Dictionary = D.ALL[id]; var step: Dictionary = Dd.st[int(q.i)]; var was: int = int(step.ch)
	reward(step)
	q.i = int(q.i) + 1; q.q = 0; q.b = 0; q.b2 = 0; q.r = null
	Sfx.play("chest", -6.0)
	if step.get("end", 0) or int(q.i) >= Dd.st.size(): finish(id); return
	var nx: Dictionary = Dd.st[int(q.i)]
	if int(nx.ch) != was:
		g.say("%s Chapter %d: %s (%s)" % [Dd.ic, int(nx.ch) + 1, Dd.ch[int(nx.ch)], Dd.n], Color(Dd.c))
		g.quests.life_add("sty_%s_c%d" % [id, int(nx.ch)])
	g.save_now()
	if nx.at == step.at and not nx.get("obj", {}).has("duel"): talk(step.at)
	else:
		close_dlg(); g.say("%s %s: find %s." % [Dd.ic, nx.t, who_plain(nx.at)], Color(Dd.c))


func finish(id: String) -> void:
	var s := S(); var q: Dictionary = s.s[id]; var Dd: Dictionary = D.ALL[id]; var E: Dictionary = s.e.get(id, {})
	var keys: Array = Dd.ends.keys(); var best: String = keys[0]; var bv := -1e9
	for k in keys:
		var v := float(E.get(k, 0.0))
		if v > bv: bv = v; best = k
	q.st = 3; q.end = best
	var end: Array = Dd.ends[best]
	if not end[0] in s.titles: s.titles.append(end[0])
	var m := RegEx.create_from_string("^(\\w+)\\+([\\d.]+)$").search(str(end[2] if end.size() > 2 else ""))
	if m: s.boon[m.get_string(1)] = float(s.boon.get(m.get_string(1), 0.0)) + float(m.get_string(2))
	g.quests.life_add("sty_" + id + "_d")
	if keys.find(best) >= 2: g.quests.life_add("sty_" + id + "_u")
	g.quests.life_add("stydone")
	g.player.recompute()
	_open("k:king", [Dd.ic + " " + Dd.n + ": " + end[0], end[1], Final.keys("Your decisions are kept in Storylines ({key:stories}). The world goes on, and it remembers.")], [["Close", func(): close_dlg()]])
	dlg.who = end[0]
	g.save_now()


## the stats an ending's boon adds
func stats(t: Dictionary) -> void:
	if not g.prog.has("story"): return
	var B: Dictionary = S().boon
	for k in B:
		if t.has(k): t[k] += float(B[k])


# ---------------------------------------------------------------- the tick: rumours, objectives, duels, people in town

func on_kill(e) -> void:
	add("kill")
	if e.m.get("boss", false) or e.has_meta("titan") or e.has_meta("lairboss") or e.has_meta("dvboss"): add("boss"); add("big")
	elif e.m.get("elder", false): add("big", 0.34)
	if e.m.body == "dragon" or e.m.has("wyrm"): add("dragon")
	if e.has_meta("styDuel"):
		var q = S().s.get(e.get_meta("styDuel"))
		if q != null and int(q.q) == 1:
			q.q = 2; g.say("Victory. Go back to %s." % who_plain(cur(e.get_meta("styDuel")).at), Color("#ffcf5a"))
		duel = null


func tick(dt: float) -> void:
	if g.in_title or not g.prog is Dictionary: return
	var p = g.player
	# counting: paces walked and ridden, time in the Wyrmreach, lands visited, tames
	if g.in_wild and not g.in_cave:
		var P := Vector2(p.x, p.z)
		var mv := 0.0 if _last_p == Vector2.INF else minf(30.0, P.distance_to(_last_p))
		_last_p = P
		if g.mounts.riding(): add("ride", mv)
		else: add("dist", mv)
		var L := Wild.land_at(p.x, p.z)
		if not S().lands.has(L): S().lands[L] = 1
		if L == "wyrm": add("wyrmtime", dt)
	else: _last_p = Vector2.INF
	if not g.in_wild and not g.in_town and not g.in_cave:   # on a floor of the Depths: seen, and how deep (the errand reads it)
		S().c.depths = 1.0; S().c.dfloor = maxf(C("dfloor"), float(g.floor_n))
	if er_st() == 1 and C("dfloor") >= float(errand().get("floor", 2)):
		S().c.errand = 2.0
		g.say("%s %s: done. Go back to King Aldric." % [errand().ic, errand().n], Color(errand().c))
	var tm := int(g.life.get("tames", 0))
	if _tames >= 0 and tm > _tames: add("tame", tm - _tames)
	_tames = tm
	t -= dt; hint_t -= dt
	if t > 0.0: return
	t = 1.0
	var s := S()
	# a new rumour now and then, when the way you play points at a story
	if hint_t <= 0.0 and not g.over:
		var got := ""
		for id in D.STYD:
			if s.s.has(id): continue
			for sg in SIG.get(id, []):
				if val(sg[0]) >= float(sg[1]): got = id; break
			if got != "": break
		if got == "":
			for i in D.STYX.size():
				if not s.s.has("x%d" % i) and done(D.STYX[i][0]) and done(D.STYX[i][1]): got = "x%d" % i; break
		if got == "" and not s.s.has("origin") and D.STYD.keys().filter(func(k): return done(k)).size() >= 7: got = "origin"
		if got != "":
			s.s[got] = {"st": 1, "i": 0, "q": 0}; hint_t = 150.0
			var Dd: Dictionary = D.ALL[got]
			g.say("A rumour: " + rumour(got) + " (Quest tracker: Lead)", Color("#e8d8b0"))
			Sfx.play("magic", -14.0)
		else: hint_t = 20.0
	for id in s.s:
		var q: Dictionary = s.s[id]
		if int(q.st) != 2 or int(q.q) != 1 or not D.ALL.has(id): continue
		var step = cur(id); if step == null: continue
		var o: Dictionary = step.get("obj", {})
		if o.has("duel"):
			if duel != null and is_instance_valid(duel) and duel.hp > 0.0: continue
			if g.in_wild and not g.in_cave and Wild.land_at(p.x, p.z) == o.duel.land and not g.boss_fight: _duel(id, o.duel)
			continue
		if obj_ok(o, q):
			q.q = 2
			g.say("%s %s: done. Go back to %s." % [D.ALL[id].ic, step.t, who_plain(step.at)], Color(D.ALL[id].c))
			Sfx.play("chest", -8.0)
	_people()
	_kd_tick()


## a story's rumour, in words
func rumour(id: String) -> String:
	return str(D.ALL[id].get("hint", "A page has appeared in the Old Kings' Hall that was not there yesterday." if id == "origin" else who_plain(D.ALL[id].st[0].at) + " has been asking for you."))


func _duel(id: String, d: Dictionary) -> void:
	var base: Dictionary = DB.MONS[0]
	for b in ["dknight", "knight", "golem"]:
		var L: Array = DB.MONS.filter(func(m): return m.body == b and not m.get("boss", false))
		if not L.is_empty(): base = L[0]; break
	var m: Dictionary = base.duplicate(); m.name = d.n; m.s = float(base.get("s", 1.0)) * 1.5; m.elder = true
	var p = g.player
	var x: float = p.x - sin(p.yaw) * 9.0; var z: float = p.z - cos(p.yaw) * 9.0
	for k in 10:
		if not g.wild.is_wall(x, z): break
		var a := randf() * TAU; x = p.x + cos(a) * 8.0; z = p.z + sin(a) * 8.0
	var lv: int = Wild.level_at(x, z) + 3
	var f0: int = g.floor_n; g.floor_n = lv
	var e = g.spawn(m, x, z); g.floor_n = f0
	e.hp *= float(d.get("mul", 3.0)); e.max_hp = e.hp; e.aggro = true
	e.set_meta("styDuel", id); e.set_meta("lv", lv)
	duel = e
	g.say(d.n + ": it has found you.", Color("#ffcf5a")); Sfx.play("rumble", -6.0)
	g.fx_ring(Vector3(x, 0.1, z), 5.0, Color("#ffcf5a"))


## story people who stand in town (styTown), or who are met where you are if their place is out in the world
func wanted() -> Dictionary:
	var W := {}; var s := S()
	for id in s.s:
		var step = cur(id)
		if step != null and D.STYN.has(step.at): W[step.at] = id
	return W


func _people() -> void:
	var W := wanted()
	for k in npcs.keys():
		var o: Dictionary = npcs[k]; var ok: bool = is_instance_valid(o.node)
		if ok and W.has(k) and Vector2(o.x - g.player.x, o.z - g.player.z).length() < 160.0: continue   # left far behind, they come and find you again
		if ok: o.node.queue_free()
		npcs.erase(k)
	if g.in_town and g.town.inside == "":
		for id in W:
			var N: Dictionary = D.STYN[id]
			if not N.spot.has("town") or g.town.stations.any(func(s): return s.key == "sty:" + id): continue
			var b: Vector2 = g.people.SPOT.get(N.spot.town, g.people.SPOT.fountain)
			var h: int = abs(hash(id)) % 12
			var at = null
			for r in range(2, 10):
				for a in 12:
					var q := b + Vector2(cos((a + h) / 12.0 * TAU), sin((a + h) / 12.0 * TAU)) * r
					if not g.dun.is_wall(q.x, q.y) and not g.dun.is_wall(q.x + 0.6, q.y) and not g.dun.is_wall(q.x - 0.6, q.y) and not g.town.stations.any(func(s): return Vector2(s.x - q.x, s.z - q.y).length() < 1.5): at = q; break
				if at != null: break
			if at == null: continue
			var kind: String = str(N.folk).split("~")[0]
			var f := Folk.make({"noble": "noble", "guard": "guard", "sage": "robe", "trader": "merchant", "bard": "villager", "monk": "robe"}.get(kind, "villager"), "", "", 1.0, hash(id), id)
			f.position = Vector3(at.x, 0, at.y); f.player_ref = g.player; g.town.add_child(f)
			g.town.stations.append({"key": "sty:" + id, "n": titled(N), "x": at.x, "z": at.y + 0.9, "node": f})
	elif g.in_wild and not g.in_cave:
		come_t -= 1.0
		if come_t > 0.0 or not g.can_meet(): return
		for id in W:
			var N: Dictionary = D.STYN[id]
			if N.spot.has("town") or npcs.has(id) or int(S().s[W[id]].q) == 1: continue   # (1: you are about their errand)
			if N.spot.has("land") and Wild.land_at(g.player.x, g.player.z) == N.spot.land:
				var p = g.player
				var at: Vector2 = g.behind(4.0); var x := at.x; var z := at.y   # (they used to appear before your eyes)
				var f2 := Folk.make("noble" if str(N.folk).begins_with("noble") else ("robe" if str(N.folk).begins_with("monk") else "guard"), "", "", 1.0, hash(id), id)
				f2.position = Vector3(x, Wild.gy(x, z), z); f2.player_ref = p; add_child(f2)
				npcs[id] = {"node": f2, "x": x, "z": z}; come_t = 120.0
				g.say("%s comes up behind you and wants a word." % N.n, Color(D.ALL[W[id]].c)); f2.say("greet")


func near_station():
	if not g.in_wild: return null
	for id in npcs:
		var n: Dictionary = npcs[id]
		if Vector2(n.x - g.player.x, n.z - g.player.z).length() < 2.2: return {"key": "sty:" + id, "n": "talk to " + D.STYN[id].n}
	return null


# ---------------------------------------------------------------- the King's errand: a first hour from the castle

## story.json ERRAND: King Aldric sends a new knight down the Depths to stand on floor 2, and the Treasury pays.
## The stage is prog.story.c.errand (additive): 0 not given, 1 given, 2 floor reached, 3 sent to the Treasury, 4 paid
## (the Chronicle's deed "errand" reads it). Offered only to a character who has not yet been below the first floor.
func errand() -> Dictionary: return D.get("ERRAND", {})
func er_st() -> int: return int(C("errand"))
func er_open() -> bool:
	return er_st() == 0 and not errand().is_empty() and C("dfloor") < float(errand().get("floor", 2)) and int(g.prog.get("best", 0)) <= 1


## the tracker's line for it, or []
func errand_line() -> Array:
	var E := errand()
	if E.is_empty(): return []
	var t := "%s %s" % [E.ic, E.n]
	match er_st():
		0: return [t, "King Aldric holds court in the plaza: talk to him", Color(E.c)] if er_open() else []
		1: return [t, "Reach floor %d of the Depths (deepest so far: %d)" % [int(E.floor), int(C("dfloor"))], Color(E.c)]
		2: return [t, "Done. Go back to King Aldric", Color(E.c)]
		3: return [t, "Collect your pay from the Royal Steward at the Treasury", Color(E.c)]
	return []


## King Aldric gives it and hears how it went; the Steward pays. True if a conversation was opened.
func _errand_talk(key: String, other: Callable) -> bool:
	var E := errand(); var st := er_st()
	if E.is_empty() or not ((key == E.at and (er_open() or st == 2)) or (key == E.pay_at and st == 3)): return false
	var ob: Array = [["Other business", func(): close_dlg(); other.call()]] if other.is_valid() else []
	if st == 0:
		_open(key, E.say, [["I will", func():
			S().c.errand = 1.0; close_dlg()
			g.say("%s %s: %s." % [E.ic, E.n, str(E.prog) % int(E.floor)], Color(E.c))], ["Not now", func(): close_dlg()]] + ob)
	elif st == 2:
		_open(key, E.done, [["Continue", func():
			S().c.errand = 3.0; close_dlg()
			g.say("%s %s: the Royal Steward at the Treasury has your pay." % [E.ic, E.n], Color(E.c))]] + ob)
	else:
		var pay: Array = (E.pay as Array).map(func(l): return str(l) % int(E.coins) if str(l).contains("%d") else str(l))
		_open(key, pay, [["Take the purse", func():
			S().c.errand = 4.0; g.player.coins += int(E.coins); Sfx.play("coin"); close_dlg()
			g.say("%s %s: +%d coins." % [E.ic, E.n, int(E.coins)], Color(E.c)); g.save_now()]] + ob)
	return true


# ---------------------------------------------------------------- the Kingdom page (the Ruler's Granary Ward)

func kd() -> Dictionary:
	var s := S()
	if not (s.get("kd") is Dictionary): s.kd = {"tre": 500.0, "hap": 50.0, "mil": 50.0, "food": 50.0, "trade": 50.0, "sec": 50.0, "loy": 50.0, "rel": 50.0, "tax": 1, "day": -1, "ev": null, "adv": {}, "log": []}
	return s.kd
func kd_on() -> bool: return S().fl.has("kd")
func kd_crown() -> bool:
	var q = S().s.get("ruler")
	return q != null and int(q.st) == 3 and q.get("end", "") in ["king", "people", "iron"]


func kd_eff(eff: String) -> void:
	var K := kd(); var re := RegEx.create_from_string("^(\\w+)([+-])(\\d+)$")
	for part in eff.split(","):
		var m := re.search(part.strip_edges())
		if m == null: continue
		var n := (-1.0 if m.get_string(2) == "-" else 1.0) * float(m.get_string(3)); var k := m.get_string(1)
		K[k] = maxf(0.0, float(K.tre) + n) if k == "tre" else clampf(float(K.get(k, 50.0)) + n, 0.0, 100.0)


func _kd_tick() -> void:
	if not kd_on(): return
	var K := kd(); var day: int = g.people.day()
	if int(K.day) < 0: K.day = day; return
	if day <= int(K.day): return
	var n := mini(3, day - int(K.day)); K.day = day
	var inc := 0; var stip := 0
	for i in n:
		var a := roundi((40.0 + float(K.trade) * 1.2) * [0.6, 1.0, 1.5][int(K.tax)])
		inc += a; K.tre = float(K.tre) + a
		K.hap = float(K.hap) + [1, 0, -2][int(K.tax)]; K.food = float(K.food) - 1.0
		for ad in K.adv:
			var sk: String = K.adv[ad]; K[sk] = float(K[sk]) + 1.0
		if K.food < 25: K.hap -= 3.0
		if K.sec < 25: K.trade -= 2.0
		if K.hap < 20: K.loy -= 2.0; K.sec -= 1.0
		if K.loy < 20: K.mil -= 2.0
		var avg := 0.0
		for ks in KS: K[ks[0]] = clampf(float(K[ks[0]]), 0.0, 100.0); avg += float(K[ks[0]])
		avg /= KS.size()
		stip += roundi((20.0 + avg * 0.8) * (3.0 if kd_crown() else 1.0))
	g.player.coins += stip
	if K.ev == null and day % 2 == 0:
		var e: Array = KEV[abs(hash("kev%d" % day)) % KEV.size()]; K.ev = {"t": e[0], "o": e[1]}
	(K.log as Array).push_front("Day %d: +%d to the treasury, +%d coins to you." % [day, inc, stip])
	if K.log.size() > 6: K.log.resize(6)
	g.say("%s report: +%d coins for you.%s" % ["Kingdom" if kd_crown() else "Granary Ward", stip, " A matter needs your decision ({key:stories} → Kingdom)." if K.ev != null else ""], Color("#ffd860"))


# ---------------------------------------------------------------- the quest tracker (U)

## what you are working on, at a glance: [title, detail, colour] (rQTLines)
func lines() -> Array:
	var L: Array = []
	if not g.wyrm.an.is_empty(): L.append(["Defeat Anelse", "%d min left or the blade returns" % ceili(float(g.wyrm.an.t) / 60.0), Color("#fff4d0")])
	if g.in_wild:
		if depths_seen(): L.append(["The Forgeborn Depths", "Deepest floor: %d · the next Colossus waits on floor %d" % [int(g.prog.get("best", 0)), (g.deep.cleared() / 10 + 1) * 10], Color("#ffcf6a")])
	elif not g.in_town and not g.in_cave: L.append(["Floor %d" % g.floor_n, "Find the stairs down" + (" · a big boss waits" if g.floor_n % 5 == 0 and g.stairs_sealed else ""), Color("#efe6d6")])
	var GG: Dictionary = g.prog.get("rgod", {})
	for id in GG:
		var gs: Dictionary = GG[id]
		if int(gs.get("pact", 0)) and not int(gs.get("gift", 0)) and int(gs.get("q", 0)) < 10:
			L.append(["%s · task %d/10" % [Wyrm.RGOD[id].n, int(gs.q) + 1], Wyrm.RGQ[id][int(gs.q)].d, Color(Wyrm.RGOD[id].col)])
	for tl in g.exped.tracker(): L.append([tl[0], tl[1], Color("#7de07d") if tl[2] else Color("#e8d8b0")])
	if g.get("lemon") != null: L.append_array(g.lemon.tracker())   # secret missions from the Gilded Lemon
	var dg: String = g.div.goal() if g.prog.has("dv") else ""
	if dg != "": L.push_front(["✦ The Eleventh Divinity", dg, Color("#fff0c0")])
	if g.orrin != null and g.orrin.tracker_on(): L.push_front(["The Ninth Name", g.orrin.goal(), Color("#d8d4c4")])
	var A: Array = []; var s := S()
	for id in s.s:
		var q: Dictionary = s.s[id]
		if int(q.st) != 2 or not D.ALL.has(id): continue
		var step = cur(id); if step == null: continue
		A.append([D.ALL[id].ic + " " + step.t, prog_text(id) if int(q.q) == 1 else (("Return to " if int(q.q) == 2 else "Talk to ") + who_where(step.at)), Color(D.ALL[id].c)])
	var el := errand_line()
	if not el.is_empty(): A.push_front(el)
	A.append_array(g.yorn.court.tracker())   # what a crown of the Yornlands asked of you
	for id in s.s:   # a rumour you have heard: who to find (it used to be a five-second line and then nothing)
		if int(s.s[id].st) == 1 and D.ALL.has(id): A.append(["❔ Lead: " + who_plain(lead_who(id)), rumour(id), Color("#cbb898")])
	if g.spec: A = g.spec.tracker() + A   # the traditions' questlines (Part 48)
	if g.powers: A = A.slice(0, 2) + g.powers.tracker() + A.slice(2)   # the powers' missions, after what you are on already
	return (L.slice(0, maxi(2, 6 - mini(3, A.size()))) + A.slice(0, 3)).slice(0, 6)


func draw_tracker(h, V: Vector2) -> void:
	box = Rect2()
	if not qt or g.over or g.show_char: return   # (the character page would cut it in two)
	var L := lines()
	if L.is_empty(): return
	var y := maxf(200.0, h.mini_end + 13.0)
	box = Rect2(V.x - 16.0, y - 12.0, 0.0, 8.0 + L.size() * 42.0 + 12.0)
	var head := "QUESTS (%s)" % Final.key_name("quests")
	h._txt(Vector2(V.x - 24 - UIKit.measure(head, 11), y), head, 11, Color("#9a8468"))
	y += 8
	for l in L:
		var w: float = maxf(UIKit.measure(l[0], 13), UIKit.measure(l[1], 12)) + 18
		w = minf(w, 360.0)
		box = box.merge(Rect2(V.x - 16 - w, y, w, 36))
		h.draw_rect(Rect2(V.x - 16 - w, y, w, 36), Color(0, 0, 0, 0.45))
		h.draw_rect(Rect2(V.x - 16, y, 3, 36), l[2])
		h._txt(Vector2(V.x - 24 - minf(UIKit.measure(l[0], 13), w - 18), y + 14), l[0], 13, l[2])
		var dt2: String = l[1]
		if UIKit.measure(dt2, 12) > 340.0: dt2 = dt2.left(56) + "…"
		h._txt(Vector2(V.x - 24 - UIKit.measure(dt2, 12), y + 30), dt2, 12, Color("#efe6d6"))
		y += 42


func toggle_qt() -> void:
	qt = not qt
	g.say("Quest tracker on ({key:quests} hides it)." if qt else "Quest tracker off ({key:quests} shows it).", Color("#c9c4d4"))


# ---------------------------------------------------------------- the pages: a conversation, the Storylines page, the Kingdom page

func draw_dlg(s0, R: Rect2, x: float, y: float) -> void:
	if dlg.is_empty(): return
	var W := clampf(R.size.x - 80, 200.0, 780.0)   # never negative (a headless window is tiny)
	s0._txt(Vector2(x, y), dlg.who, 24, Color("#ffe8b0")); y += 30
	for l in dlg.lines: y = s0._wrap(Vector2(x, y), str(l), 16, Color("#efe6d6"), W) + 8
	y += 10
	for i in dlg.opts.size():
		s0._btn(Rect2(x, y, W, 28), dlg.opts[i][0], "syopt", i); y += 34


func draw_page(s0, R: Rect2, x: float, y: float) -> void:
	var s := S(); var ids: Array = s.s.keys().filter(func(k): return D.ALL.has(k))
	if not ids.has(sel): sel = ids[0] if not ids.is_empty() else ""
	for i in ids:
		if int(s.s[i].st) == 2 and sel == "": sel = i
	var total: int = D.STYD.size(); var dn: int = D.STYD.keys().filter(func(k): return done(k)).size()
	s0._txt(Vector2(x, y), "Storylines", 26, Color("#e8d8b0"))
	s0._txt(Vector2(x + UIKit.measure("Storylines", 26) + 16, y), "%d of %d finished%s" % [dn, total, ("  ·  known as: " + ", ".join(s.titles.slice(-3))) if not s.titles.is_empty() else ""], 13, Color("#a89a86"))
	if kd_on(): s0._btn(Rect2(s0.head_end() - 120, y - 20, 120, 26), "Kingdom", "sykd", null)
	y += 20
	var ly := y
	for id in ids:
		var q: Dictionary = s.s[id]; var Dd: Dictionary = D.ALL[id]; var known: bool = int(q.st) >= 2
		var pct := 100 if int(q.st) == 3 else roundi(float(q.i) / Dd.st.size() * 100.0)
		s0._btn(Rect2(x, ly, 270, 26), (Dd.ic + " " + Dd.n) if known else "❔ A rumour", "sysel", id, true, id == sel)
		s0.draw_rect(Rect2(x, ly + 27, 270 * pct / 100.0, 3), Color(Dd.c) if known else Color("#555555"))
		ly += 36
	if ids.is_empty():
		var el := errand_line()   # the King's errand is on the tracker: this page says so too
		if not el.is_empty():
			s0._txt(Vector2(x, y + 10), str(el[0]), 18, el[2])
			y = s0._wrap(Vector2(x, y + 32), str(el[1]) + ".", 14, Color("#efe6d6"), minf(760.0, R.size.x - 80)) + 14
		s0._wrap(Vector2(x, y + 10), "No storyline has found you yet. They are not chosen from a list: they begin when the way you live points at them. Fight, explore, tame, pray, build, and listen for rumours.", 14, Color("#a89a86"), minf(760.0, R.size.x - 80)); return
	if sel == "": return
	var bx := x + 290; var W := R.end.x - bx - 30
	var q2: Dictionary = s.s[sel]; var D2: Dictionary = D.ALL[sel]
	if int(q2.st) == 1:
		s0._txt(Vector2(bx, y + 16), "A rumour", 20, Color("#cbb898"))
		var yy: float = s0._wrap(Vector2(bx, y + 44), rumour(sel), 15, Color("#efe6d6"), W)
		s0._txt(Vector2(bx, yy + 14), "Find %s to learn more." % who_plain(lead_who(sel)).replace("The ", "the "), 13, Color("#a89a86"))
		return
	s0._txt(Vector2(bx, y + 16), D2.ic + " " + D2.n, 22, Color(D2.c))
	var y2: float = s0._wrap(Vector2(bx, y + 40), D2.d, 14, Color("#efe6d6"), W) + 6
	if int(q2.st) == 3:
		var E: Array = D2.ends[q2.end]
		s0._txt(Vector2(bx, y2 + 14), "Ending: " + E[0], 17, Color("#ffd84a")); y2 = s0._wrap(Vector2(bx, y2 + 36), E[1], 14, Color("#efe6d6"), W)
		if D2.ends.size() > 1: s0._txt(Vector2(bx, y2 + 14), "%d endings exist. This one followed from what you decided." % D2.ends.size(), 12, Color("#a89a86")); y2 += 24
	else:
		var step: Dictionary = D2.st[mini(int(q2.i), D2.st.size() - 1)]
		s0._txt(Vector2(bx, y2 + 14), "Chapter %d of %d: %s" % [int(step.ch) + 1, D2.ch.size(), D2.ch[int(step.ch)]], 16, Color("#efe6d6"))
		s0._txt(Vector2(bx, y2 + 32), step.t, 15, Color("#ffe8b0"))
		s0._txt(Vector2(bx, y2 + 50), prog_text(sel) if int(q2.q) == 1 else (("Return to " if int(q2.q) == 2 else "Talk to ") + who_where(step.at)), 13, Color("#a89a86"))
		y2 += 62
	var chs := ""
	for i in D2.ch.size(): chs += ("%d. %s   " % [i + 1, D2.ch[i]])
	y2 = s0._wrap(Vector2(bx, y2 + 6), "Chapters: " + chs, 12, Color("#a89a86"), W)
	if not D2.get("who", []).is_empty(): y2 = s0._wrap(Vector2(bx, y2 + 2), "People: " + ", ".join(D2.who), 12, Color("#a89a86"), W)
	var dec: Dictionary = s.dec.get(sel, {})
	if not dec.is_empty():
		s0._txt(Vector2(bx, y2 + 22), "Your decisions (kept for good)", 15, Color("#e8d8b0")); y2 += 34
		for st in D2.st:
			var o: Dictionary = st.get("obj", {})
			if o.has("ch") and dec.has(o.ch):
				for c in o.o:
					if c[0] == dec[o.ch]: y2 = s0._wrap(Vector2(bx + 8, y2 + 2), "%s: %s" % [st.t, c[1]], 12, Color("#c9c4d4"), W - 8)


func draw_kd(s0, R: Rect2, x: float, y: float) -> void:
	var K := kd(); var crown := kd_crown()
	var hd := "The Kingdom of Aldmoor" if crown else "The Granary Ward"
	s0._txt(Vector2(x, y), hd, 26, Color("#e8d8b0"))
	s0._txt(Vector2(x + UIKit.measure(hd, 26) + 16, y), "You rule here." if crown else "King Aldric has given you this ward to govern.", 13, Color("#a89a86"))
	s0._btn(Rect2(s0.head_end() - 120, y - 20, 120, 26), "Storylines", "sypage", null)
	y += 30
	s0._txt(Vector2(x, y), "Treasury: %d coins   ·   Taxes:" % int(K.tre), 15, Color("#ffd860"))
	for i in 3: s0._btn(Rect2(x + 260 + i * 70, y - 18, 64, 24), ["Low", "Fair", "Heavy"][i], "sytax", i, true, int(K.tax) == i)
	s0._btn(Rect2(x + 480, y - 18, 230, 24), "Give 500 of your own coins", "sydep", null, g.player.coins >= 500)
	y += 16
	for i in KS.size():
		var v := float(K[KS[i][0]]); var c := Color("#ff6a5a") if v < 25 else (Color("#ffcf5a") if v < 50 else Color("#7de07d"))
		var bx := x + (i % 4) * 230; var by := y + (i / 4) * 42
		s0._txt(Vector2(bx, by + 14), "%s  %d" % [KS[i][1], roundi(v)], 13, c)
		s0.draw_rect(Rect2(bx, by + 20, 210, 8), Color("#120d09")); s0.draw_rect(Rect2(bx, by + 20, 210 * v / 100.0, 8), c)
	y += 92
	if K.ev != null:
		s0._txt(Vector2(x, y + 14), "A matter for your decision: " + K.ev.t, 14, Color("#ffcf5a")); y += 22
		for i in K.ev.o.size(): s0._btn(Rect2(x + i * 250, y, 240, 26), K.ev.o[i][0], "syev", i)
		y += 36
	s0._txt(Vector2(x, y + 14), "Orders", 16, Color("#e8d8b0")); y += 22
	for i in KA.size():
		s0._btn(Rect2(x + (i % 4) * 230, y + (i / 4) * 30, 222, 26), "%s (%d)" % [KA[i][1], KA[i][2]], "syact", KA[i][0], float(K.tre) >= float(KA[i][2]))
	y += 66
	s0._txt(Vector2(x, y + 14), "Advisers (up to three; each steadily improves one thing)", 16, Color("#e8d8b0")); y += 22
	for i in KADV.size(): s0._btn(Rect2(x + i * 185, y, 178, 26), KADV[i][1], "syadv", KADV[i][0], true, K.adv.has(KADV[i][0]))
	y += 50
	s0._wrap(Vector2(x, y), "Each day the treasury takes in taxes (more with good trade), food runs down, and you are paid a share that grows with how well things are going. Heavy taxes fill the treasury and empty the streets. " + " ".join(K.log.slice(0, 3)), 12, Color("#a89a86"), minf(900.0, R.size.x - 80))


func act(s0, a: String, arg) -> void:
	var K := kd()
	match a:
		"syopt":
			if dlg.is_empty() or int(arg) >= dlg.opts.size(): return
			var f: Callable = dlg.opts[int(arg)][1]; f.call()
		"sysel": sel = str(arg)
		"sykd": s0.mode = "kingdom"
		"sypage": s0.mode = "storylines"
		"sytax": K.tax = int(arg)
		"sydep":
			if g.player.coins >= 500: g.player.coins -= 500; K.tre = float(K.tre) + 500.0
		"syev":
			if K.ev != null: kd_eff(K.ev.o[int(arg)][1]); K.ev = null
		"syact":
			for A in KA:
				if A[0] == arg and float(K.tre) >= float(A[2]): K.tre = float(K.tre) - A[2]; kd_eff(A[3]); Sfx.play("chest", -10.0)
		"syadv":
			if K.adv.has(arg): K.adv.erase(arg)
			elif K.adv.size() < 3:
				for A in KADV:
					if A[0] == arg: K.adv[arg] = A[2]
			else: s0.msg = "Three advisers at most. Dismiss one first."
	g.save_now()
