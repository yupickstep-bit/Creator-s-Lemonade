class_name YornCourt
extends Node3D
## The two rulers, their nobles and a captain in every stronghold (docs/Yornlands_Spec.md): who they are, what they say, the
## ruler's page with its oath, one task at a time and its gifts. Where they stand is YornHolds.seats; standing and the oath are
## YornWar's. What you type only ever gets words back (hello, ask, answer): oaths, tasks and coins hang on the page's buttons.
## Their words and the numbers: data/yornlands.json, "court". --yorncourttest

var g
var y: Yornlands
var people := {}   # stronghold -> [{key (to talk to), n (name), k (crown), id (stronghold), role, W (their words), at (x, which way, z), throne, par, f (the body, or null), row (in y.stations)}]
var page := ""     # whose page is open
var word := ""     # what the ruler says on it
var sure := ""     # the button that asked once more
var _t := 0.0
var _left := {}      # stronghold -> the frame its people last went

static func C() -> Dictionary: return YornWar.D().court


# ---------------------------------------------------------------- who is there

## a stronghold stands and somebody holds it: its people take their places. In one that has only now come into being round you (you
## loaded a save made before the throne) they are simply there; in one that changed hands, as soon as you wouldn't see it (tick)
func seat(id: String, n: Node3D) -> void:
	unseat(id)
	var fresh: bool = int(_left.get(id, -1)) != Engine.get_process_frames()
	var k: String = y.war().o[id].own; var K := YornWar.kd(k); var S := YornHolds.seats(id); var L: Array = []
	var one := func(role: String, nm: String, sex: String, W: Dictionary, at: Vector3) -> void:
		L.append({"key": "n:" + nm, "n": nm, "sex": sex, "k": k, "id": id, "role": role, "W": W, "at": at, "throne": float(S.get("throne", 0.0)) if role == "ruler" else 0.0, "par": n, "f": null, "row": null, "fresh": fresh})
	if S.has("ruler"): one.call("ruler", K.ruler, K.g, C().people[k], S.ruler)
	for i in mini(S.get("nobles", []).size(), K.nobles.size()): one.call("noble", K.nobles[i].n, K.nobles[i].g, C().people[K.nobles[i].id], S.nobles[i])
	if S.has("captain"): var c := captain(id); one.call("captain", c[0], c[1], C().captains[k], S.captain)
	people[id] = L


## who commands a stronghold: [name, "m" or "f"], one of its crown's ten. Written down with the war, so it is the same one
## whenever you come back, and another once the place has changed hands; never one who already has another post
func captain(id: String) -> Array:
	var Y := y.war(); var o: Dictionary = Y.o[id]; var L: Array = YornWar.kd(o.own).captains
	if not (o.get("cap") is Array) or int(o.cap[0]) != int(o.ch):
		var busy: Array = Y.o.values().filter(func(q): return q.own == o.own and q.get("cap") is Array and int(q.cap[0]) == int(q.ch)).map(func(q): return int(q.cap[1]))
		var i := absi(hash(id)) + int(o.ch)
		while i % L.size() in busy: i += 1
		o.cap = [int(o.ch), i % L.size()]
	return L[int(o.cap[1])]


func unseat(id: String) -> void:
	if people.has(id): _left[id] = Engine.get_process_frames()
	for q in people.get(id, []):
		_away(q)
		if g.talk_ui.visible and g.talk_ui.P.get("key", "") == q.key: g.talk_ui.close()
		if q.role == "ruler" and q.k == page and g.stations.visible and g.stations.mode == "yruler": g.stations.close()
	if str(g.story.dlg.get("key", "")) == "yo:" + id: g.story.close_dlg()
	people.erase(id); y.drop(self, id)


func clear() -> void:
	for id in people.keys(): unseat(id)


func tick(dt: float) -> void:
	_t -= dt
	if _t <= 0.0: _t = 1.0; _turned()
	for id in people:
		for q in people[id]:
			var cold := YornWar.hostile(y.war(), q.k)
			if q.row != null:   # an enemy of the crown is not talked with
				if cold: q.row.erase("talk")
				elif not q.row.has("talk"): q.row.talk = _talk(q)
			var here: bool = not (cold and q.role == "captain")   # he is out with his men, against you
			if here == (q.f != null): q.fresh = false; continue
			var at: Vector3 = q.par.position + q.at
			if not q.fresh and not g.veil.visible and g.in_view(at.x, at.z) and Vector2(at.x - g.player.x, at.z - g.player.z).length() < g.far_off(): continue
			if not here: _away(q)
			elif g.turn() or g.veil.visible: _put(q)   # (in the dark all of them at once: a whole city still to be built takes every turn there is, and the light would find an empty throne)
			else: return


func _put(q: Dictionary) -> void:
	var at: Vector3 = q.par.position + q.at
	var f := Folk.make("soldier" if q.role == "captain" else "noble", "", "", 1.0, absi(hash(q.n)), q.n)
	f.player_ref = g.player; f.rotation.y = q.at.y
	f.position = Vector3(q.at.x, q.throne - Folk.SEAT if q.throne > 0.0 else (HomeKit.FLOOR if g.wild.tile(floori(at.x), floori(at.z)) == Wild.T_HFLOOR else 0.0), q.at.z)
	q.par.add_child(f)
	if q.throne > 0.0: f.home_pose("sit_chair", q.id)
	Signs.tag(f, q.n, Vector3(0, 1.75 if q.throne > 0.0 else 2.1, 0), Color(YornWar.kd(q.k).ink).lightened(0.35))
	q.f = f
	q.row = {"own": self, "key": q.role, "n": q.n, "x": at.x, "z": at.z, "camp": q.id, "node": f, "ask": "speak with " + q.n, "go": _use.bind(q.key), "r": 4.2 if q.role == "ruler" else 2.4, "talk": _talk(q), "still": q.throne > 0.0}
	y.stations.append(q.row)


func _away(q: Dictionary) -> void:
	if is_instance_valid(q.f): q.f.queue_free()
	y.stations = y.stations.filter(func(s): return not is_same(s, q.row))
	q.f = null; q.row = null


## for T
func _talk(q: Dictionary) -> Dictionary: return {"key": q.key, "name": q.n, "extra": extra(q.n)}


## who one of them is when you talk freely (the People page asks too, wherever you are). {} = nobody of ours
static func extra(nm: String) -> Dictionary:
	for k in YornWar.KS:
		var K := YornWar.kd(k); var P: Dictionary = C().people
		for r in [[K.ruler, K.g, P[k]]] + K.nobles.map(func(o): return [o.n, o.g, P[o.id]]) + K.captains.map(func(o): return o + [C().captains[k]]):
			if r[0] != nm: continue
			var W: Dictionary = r[2].who.duplicate(); W["from"] = C().answers.from[k]
			if r[2].has("sty"): W["sty"] = r[2].sty[absi(hash(nm)) % r[2].sty.size()]
			return {"job": r[2].job, "g": r[1], "who": W}
	return {}


func _who(key: String) -> Dictionary:
	for id in people:
		for q in people[id]:
			if q.key == key: return q
	return {}


# ---------------------------------------------------------------- what they say

## the line for how you stand with their crown
func _say(W: Dictionary, k: String, nm: String) -> String:
	var i := 0; var N: Array = YornWar.D().standing.names
	for j in N.size():
		if YornWar.standing(y.war(), k) >= int(N[j][0]): i = j
	return W.say[i] if W.say[i] is String else W.say[i][absi(hash(nm)) % W.say[i].size()]


## the use key
func _use(key: String) -> void:
	var q := _who(key)
	if q.is_empty(): return
	if q.role == "ruler": open(q.k)
	elif YornWar.hostile(y.war(), q.k): g.say_now("%s: \"%s\"" % [q.n, _say(q.W, q.k, q.n)])
	else: box(q)


## a noble or a captain: a few words, and the news if you ask
func box(q: Dictionary, news := false) -> void:
	var L: Array = _news(3) if news else ["\"%s\"" % _say(q.W, q.k, q.n)]
	if not news: L.insert(1 if q.role == "captain" else 0, "\"%s\"" % _state(q.id) if q.role == "captain" else str(q.W.job).left(1).to_upper() + str(q.W.job).substr(1) + ".")
	var opts: Array = [["Farewell", func(): g.story.close_dlg()]]
	if not news: opts.push_front(["What news?", func(): box(q, true)])
	g.story.dlg = {"key": "yo:" + str(q.id), "who": "%s of %s" % [q.n, YornWar.hold_name(q.id)] if q.role == "captain" else q.n, "lines": L, "opts": opts}
	g.stations.open("story")


## the last lines of the war, each with its day
func _news(n: int) -> Array:
	var L: Array = YornWar.news(y.war(), n).map(func(r): return "%s: %s" % r)
	return L if not L.is_empty() else [C().answers.quiet]


## how a captain says the stronghold stands: the soldiers left, the walls, and what is coming
func _state(id: String) -> String:
	var Y := y.war(); var o: Dictionary = Y.o[id]; var S: Dictionary = C().state; var at := YornWar.at(id); var foe := YornWar.foe_of(o.own)
	var men := maxi(1, roundi(float(o.gar))); var full := float(YornWar.W().cap_garrison if YornWar.is_cap(id) else YornWar.W().garrison)
	var walls := ""; var next: String = S.calm
	for r in S.walls:
		if float(o.dmg) >= float(r[0]): walls = r[1]
	if g.enemies.any(func(e): return e.has_meta("goals") and not e.has_meta("ysol") and at.distance_to(Vector2(e.x, e.z)) < 100.0): next = S.raid
	elif YornWar.near_beast(Y, at.x, at.y): next = S.beast.format({"b": YornWar.beast_d(Y.b.id).n})
	elif Y.c.any(func(c): return YornWar.hold_near(float(c.x), float(c.z)) == id): next = S.cocoon
	elif float(Y.k[foe].str) - float(Y.k[o.own].str) >= float(S.foe_by): next = S.foe.format({"a": YornWar.kd(foe).n})
	return " ".join([(S.all if men >= full * 0.95 else S.men).format({"n": men}), walls, next])


# ---------------------------------------------------------------- free talk (T): TalkUI asks here first, and only ever gets words

## their greeting: how your standing sounds. "" = nobody of ours
func hello(key: String) -> String:
	var q := _who(key)
	if q.is_empty(): return ""
	Talk.rel(g, key).qa = null   # (what the ordinary greeting asked you is not shown)
	return _say(q.W, q.k, q.n)


## what you could ask them
func ask(key: String) -> String: return "" if _who(key).is_empty() else str(C().answers.ask)


## what they know of the war, and that an oath is not taken over a chat. {} = the ordinary talk goes on
func answer(key: String, t: String) -> Dictionary:
	var q := _who(key)
	if q.is_empty(): return {}
	var Y := y.war(); var A: Dictionary = C().answers; var R := Talk.parse(t, []); var I: Dictionary = R.I; var n: String = R.n; var K := YornWar.kd(q.k)
	var has := func(rx: String) -> bool: return RegEx.create_from_string("\\b(%s)\\b" % rx).search(n) != null
	if ["insult", "threat", "lewd", "bad"].any(func(i): return I.has(i)): return {}
	var s := ""
	var hold: Array = YornWar.D().holds.keys().filter(func(h): return YornWar.hold_name(h).to_lower().trim_prefix("the ") in n)
	var beast: Array = YornWar.D().beasts.keys().filter(func(b): return str(YornWar.beast_d(b).n).to_lower().split(" ")[-1] in n)
	if I.has("askhelp") or has.call("swear|swore|sworn|oaths?|pledge|allegiance|join|serve|enlist|recruit|tasks?|missions?|any work|some work|pay|paid|payment|rewards?|coins?|gold|gifts?|wardplate"):
		s = A.no[0 if q.role == "ruler" else 1].format({"ruler": K.ruler})
	elif I.has("askrumor"): s = " ".join(_news(2))
	elif not hold.is_empty():
		var own: String = Y.o[hold[0]].own
		s = A.hold[0 if own == "" else (1 if own == q.k else 2)].format({"d": YornWar.D().holds[hold[0]].d, "a": YornWar.kd(own).get("n", "")})
	elif has.call("cocoons?|cores?"):
		var c := _near_cocoon(Y.c)
		s = A.cocoon.none if c.is_empty() else A.cocoon[q.k].format({"o": YornWar.hold_name(YornWar.hold_near(float(c.x), float(c.z))), "s": str(YornWar.D().cocoons.names[YornWar.stage(Y, c)]).to_lower()})
	elif not beast.is_empty() or has.call("great beasts?|beasts?"):
		s = A.beast[0] if Y.b == null else A.beast[1].format({"b": YornWar.beast_d(Y.b.id).n, "o": YornWar.hold_name(YornWar.hold_near(float(Y.b.x), float(Y.b.z)))})
	elif has.call("varrowmark|varrowm[ae]n|queen|ysenne|varrow|iron widow"): s = A.crowns[q.k].varrowmark
	elif has.call("saelith|saelithi|high king|edric|lanmere|river king|riders?"): s = A.crowns[q.k].saelith
	elif has.call("war|battles?|winning|losing|strongholds?|army|armies|soldiers?|crowns?"):
		var a := YornWar.held(Y, q.k); var b := YornWar.held(Y, YornWar.foe_of(q.k))
		s = A.war[signi(a - b) + 1].format({"a": a, "b": b})
	elif I.has("askname"): s = A.name[1 if q.role == "captain" else 0].format({"n": q.n, "j": q.W.job, "o": YornWar.hold_name(q.id)})
	elif I.has("askhome"): s = A.home.format({"f": A.from[q.k]})
	elif I.has("askfam"): s = q.W.get("askfam", "")
	return {} if s == "" else {"text": s, "end": false}


func _near_cocoon(L: Array) -> Dictionary:
	var best := {}; var bd := INF
	for c in L:
		var d := Vector2(float(c.x) - g.player.x, float(c.z) - g.player.z).length()
		if d < bd: bd = d; best = c
	return best


# ---------------------------------------------------------------- the ruler's page

func open(k: String) -> void:
	_turned()
	if YornWar.hostile(y.war(), k): _cold(k); return
	page = k; sure = ""; word = _say(C().people[k], k, "")
	g.stations.open("yruler")
	_gifts()


func _cold(k: String) -> void: g.say_now("%s: \"%s\"" % [YornWar.kd(k).ruler, C().people[k].say[0]])


## a crown you are an enemy of keeps neither your oath nor your task. It costs you nothing more, and you may swear again later
func _turned() -> void:
	var Y := y.war()
	for k in YornWar.KS:
		if not YornWar.hostile(Y, k): continue
		if Y.task is Dictionary and Y.task.by == k: Y.task = null; g.say("%s wants nothing done by you any more." % YornWar.kd(k).n, Yornlands.NEWS)
		if Y.sworn == k: YornWar.swear(Y, "", y.me()); g.say_now("%s has struck you off its roll. Your oath is over." % YornWar.kd(k).n, Color(YornWar.kd(k).ink))


func act(s, a: String, _arg) -> void:
	var Y := y.war(); var P: Dictionary = C().people[page]
	if a in ["yoswear", "yoleave"] and Y.sworn != "" and sure != a: sure = a; return   # it costs you an oath
	match a:
		"yoswear": YornWar.swear(Y, page, y.me()); word = P.swore; _gifts()
		"yoleave":
			if Y.sworn == page: word = P.left
			YornWar.swear(Y, "", y.me())
		"yotask": _task()
		"yodrop":
			if Y.task is Dictionary and Y.task.by == page: word = P.drop
			Y.task = null
	sure = ""
	_turned()
	if YornWar.hostile(Y, page): s.close(); _cold(page)
	else: g.save_now()


func draw(s, R: Rect2, x: float, y0: float) -> void:
	if page == "": return
	var Y := y.war(); var K := YornWar.kd(page); var P: Dictionary = C().people[page]; var S: Dictionary = YornWar.D().standing; var foe := YornWar.kd(YornWar.foe_of(page))
	var w := R.size.x - 48.0; var lw := roundf(w * 0.5) - 14.0; var rx := x + lw + 28.0; var rw := w - lw - 28.0
	# left: whose court this is, what they say, how you stand with them and what you can do about it
	var yy: float = s.title(R, x, y0, K.ruler, 26, _ink(page), P.job) + 30.0; var top := yy
	yy = s._wrap(Vector2(x, yy), K.d, 14, Color("#cbbfa8"), lw) + 12.0
	yy = s._wrap(Vector2(x, yy), "\"%s\"" % word, 17, Color("#ffe8b0"), lw) + 12.0
	var st := YornWar.standing(Y, page)
	s._txt(Vector2(x, yy), "Your standing: %d, %s" % [st, YornWar.standing_name(Y, page)], 16, Color("#7de07d") if st > 0 else (Color("#ff9a8a") if st < 0 else Color("#efe6d6"))); yy += 22.0
	s._txt(Vector2(x, yy), "You are sworn to %s." % YornWar.kd(Y.sworn).n if Y.sworn != "" else "You are sworn to nobody.", 14, _ink(Y.sworn) if Y.sworn != "" else Color("#cbbfa8")); yy += 22.0
	var G := _waiting()
	if G != "": yy = s._wrap(Vector2(x, yy), G, 13, Color("#a89a86"), lw) + 4.0
	yy += 8.0
	var B: Array = []; var stay := ["Stay with neither", "yoleave", false]
	if sure != "":
		var cost := -int(S.leave) - (int(S.rival) if sure == "yoswear" else 0); var was: String = YornWar.kd(Y.sworn).n
		yy = s._wrap(Vector2(x, yy), "You are sworn to %s. %s instead? It costs you %d with %s." % [was, "Swear to " + K.n if sure == "yoswear" else "Stay with neither", cost, was], 15, Color("#ffcf8a"), lw)
		B = [["No", "yono", false], ["Yes, " + ("swear to " + K.n if sure == "yoswear" else "stay with neither"), sure, true]]   # (what costs an oath stands on the left, "Yes" on the right: a double click changes nothing)
	else:
		if Y.sworn != page:
			yy = s._wrap(Vector2(x, yy), "An oath to %s: %+d with them, %+d with %s." % [K.n, int(S.swear), int(S.rival), foe.n], 13, Color("#a89a86"), lw)
			B.append(["Swear to " + K.n, "yoswear", true])
		else: B.append(stay)
		if Y.task is Dictionary:
			yy = s._wrap(Vector2(x, yy), "Your task for %s. %s" % [YornWar.kd(Y.task.by).n, _todo(Y.task)], 15, _ink(Y.task.by), lw)
			B.append(["Walk away from it", "yodrop", false])
		else: B.append(["Ask for a task", "yotask", false])
		if not Y.sworn in ["", page]: B.append(stay)
	for i in B.size(): s._btn(Rect2(x + (i % 2) * (lw + 10.0) / 2.0, yy + (i / 2) * 36.0, (lw - 10.0) / 2.0, 29.0), B[i][0], B[i][1], null, true, B[i][2])
	# right: the war
	yy = top
	s._txt(Vector2(rx, yy), "The war", 18, Color("#e8d8b0")); yy += 26.0
	for k in YornWar.KS:
		var c := Color(YornWar.kd(k).col).lightened(0.2); var n := YornWar.held(Y, k); var v := float(Y.k[k].str)
		s._txt(Vector2(rx, yy), YornWar.kd(k).n, 16, _ink(k)); s._txt(Vector2(rx + 116.0, yy), "%d of %d strongholds" % [n, Y.o.size()], 14, Color("#efe6d6"))
		for i in Y.o.size():   # one small shield each
			var a := Vector2(rx + 272.0 + i * 17.0, yy - 12.0)
			s.draw_colored_polygon(PackedVector2Array([a, a + Vector2(12, 0), a + Vector2(12, 8), a + Vector2(6, 15), a + Vector2(0, 8)]), c if i < n else Color("#241b14"))
		yy += 20.0
		s._txt(Vector2(rx, yy), "strength %d" % roundi(v), 13, Color("#a89a86"))
		var bar := Rect2(rx + 116.0, yy - 9.0, rw - 126.0, 9.0)
		UIKit.card(s, bar, Color("#120d09")); s.draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(1.0, v / float(YornWar.W().max)), bar.size.y)), c)
		yy += 26.0
	if Y.b != null: s._txt(Vector2(rx, yy), "%s is loose, near %s." % [YornWar.beast_d(Y.b.id).n, YornWar.hold_name(YornWar.hold_near(float(Y.b.x), float(Y.b.z)))], 14, Yornlands.ORANGE)
	else: s._txt(Vector2(rx, yy), "No Great Beast is loose.", 14, Color("#a89a86"))
	yy += 30.0
	s._txt(Vector2(rx, yy), "Word of the war", 18, Color("#e8d8b0")); yy += 24.0
	var N := YornWar.news(Y, 6)
	if N.is_empty(): s._txt(Vector2(rx, yy), "None yet.", 14, Color("#a89a86"))
	for r in N:
		s._txt(Vector2(rx, yy), r[0], 12, Color("#a89a86"))
		yy = s._wrap(Vector2(rx + 84.0, yy), r[1], 13, Color("#e8dcc0"), rw - 92.0) + 5.0


## a crown's colour, light enough to read on the wood
static func _ink(k: String) -> Color: return Color(YornWar.kd(k).ink).lightened(0.2)


## the gifts still to come from this crown, and from what standing
func _waiting() -> String:
	var Y := y.war(); var L: Array = []; var c := C(); var had := int((Y.get("gifts", {}) as Dictionary).get(page, 0))
	for i in range(had, c.gifts.size()):
		L.append([int(c.gifts[i].at), "%d coins" % int(c.gifts[i].coins) if c.gifts[i].has("coins") else "a suit of Wardplate"])
	if Y.sworn != page or YornWar.standing(Y, page) < int(c.pair): L.append([int(c.pair), "two soldiers at your side, if you are sworn here"])
	L.sort_custom(func(a, b): return a[0] < b[0])
	return "" if L.is_empty() else "For their friends: " + "; ".join(L.map(func(r): return "at %d, %s" % r)) + "."


# ---------------------------------------------------------------- tasks: one at a time

## the ruler decides which: a cocoon only while one can still be reached in time
func _task() -> void:
	var Y := y.war(); var c := C()
	var o := _near_cocoon(Y.c.filter(func(q): return YornWar.ripe(Y, q) < float(c.late) and q.cl.values().all(func(v): return float(v) < float(c.claimed))))
	var kind := "cocoon" if not o.is_empty() and randf() < float(c.rather[page]) else "beasts"
	var n := int(YornWar.D().tasks[kind].n)
	Y.task = {"k": kind, "by": page, "n": n, "have": 0}
	word = str(c.people[page][kind]).format({"n": n, "o": YornWar.hold_name(YornWar.hold_near(float(o.x), float(o.z))) if not o.is_empty() else ""})


static func _todo(t: Dictionary) -> String:
	return "Break a cocoon before it hatches." if t.k == "cocoon" else "Beasts of the plateaus: %d of %d." % [int(t.have), int(t.n)]


## the beasts of the land you kill up there: what roams it and what raids the strongholds
func on_kill(e) -> void:
	var t = y.war().task
	if not (t is Dictionary) or t.k != "beasts" or not y.in_land or e.minion or not (e.has_meta("wild") or e.has_meta("goals")) or ["ysol", "cocoon", "yb"].any(func(m): return e.has_meta(m)): return
	t.have = int(t.have) + 1
	if int(t.have) >= int(t.n): _done(t)


func broke_cocoon() -> void:
	var t = y.war().task
	if t is Dictionary and t.k == "cocoon": _done(t)


## paid on the spot
func _done(t: Dictionary) -> void:
	var Y := y.war(); var T: Dictionary = YornWar.D().tasks[t.k]; var K := YornWar.kd(t.by)
	Y.task = null
	YornWar.add_standing(Y, t.by, int(T.standing)); g.player.coins += int(T.coins); Sfx.play("coin")
	YornWar.note(Y, "task", {"p": y.me(), "a": K.n})
	g.say_now("Done, and %s pays: %d standing and %d coins." % [K.n, int(T.standing), int(T.coins)], Color(K.ink))


## for the list of quests at the side: [title, detail, colour]
func tracker() -> Array:
	var Y = g.prog.get("yorn")
	if not (Y is Dictionary) or not (Y.get("task") is Dictionary): return []
	return [["For " + str(YornWar.kd(Y.task.by).n), _todo(Y.task), Color(YornWar.kd(Y.task.by).ink)]]


# ---------------------------------------------------------------- gifts: each once, when you next stand before the ruler

func _gifts() -> void:
	var Y := y.war(); var G: Array = C().gifts; var p = g.player; var K := YornWar.kd(page)
	if not (Y.get("gifts") is Dictionary): Y.gifts = {}
	while int(Y.gifts.get(page, 0)) < G.size():
		var q: Dictionary = G[int(Y.gifts.get(page, 0))]
		if YornWar.standing(Y, page) < int(q.at): return
		if q.has("coins"): p.coins += int(q.coins); Sfx.play("coin"); g.stations.say("%s has %d coins counted out for you." % [K.ruler, int(q.coins)], Color("#f6cf4e"))
		elif p.bag.size() >= p.BAGMAX: g.stations.say("A suit of Wardplate waits for you here. Your pack is full."); return
		else:
			var it: Dictionary = DB.make_gear("arm", 6, maxi(g.floor_n, int(q.lv)), "plate")
			for k in it.s: it.s[k] = float(it.s[k]) * float(q.k)
			it.s.def = float(it.s.get("def", 0.0)) + float(q.def); it.s.hp = float(it.s.get("hp", 0.0)) + float(q.hp)
			it.name = K.n + "'s Wardplate"; it.mod = ""; it.lock = true; it.custom = "prince"
			p.bag.append(it); Sfx.play("chest"); g.stations.say("%s gives you a suit of armour: %s." % [K.ruler, it.name], Color("#f6cf4e"))
		Y.gifts[page] = int(Y.gifts.get(page, 0)) + 1
