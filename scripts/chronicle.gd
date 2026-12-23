class_name Chronicle
extends Node
## Your Chronicle (owner asked, 21 Dec 2026): the deeds of the character you play, written down as chapters in
## the same book as the Chronicle of Forgeborn (L, the "Your Chronicle" tab, drawn through Vast.draw_book), and how
## Aldmoor reacts to them. Renown (the fame of what you did) gives a merchant discount through Skills.cha_f; the
## talk system (talk.gd) greets you by your deeds and passes rumours about them; passers-by and the town guard in
## Aldmoor remark on you as you walk by. All rule-based, from data/chronicle.json (no AI). Saved per character in
## prog.chron: deeds {id: [day, place, order]} and sty {storyline: [the day of each finished step]}. A deed marked
## `live` is a world fact (shared by a world's characters), so it is written only if it happens while you play.
## It also brings in the Chronicle of Forgeborn's newer chapters (data/chronicle.json "lore"), keeps the book in
## chapter order, and opens a storyline's chapter when you finish that storyline.

static var D := {}
var g
var t := 0.0
var rem_t := 20.0
var ren := 0                 # renown, worked out on each check
var _ref = null              # the prog the baseline below belongs to
var _base := {}              # live deeds that were already true when this character was loaded
var _said := {}              # person -> when they last remarked on you (seconds)
var _rng := RandomNumberGenerator.new()
var cp := 0                  # the chapter shown on your page
var co := 0                  # the first line shown (long chapters page on)


static func setup() -> void:
	if not D.is_empty(): return
	var f := FileAccess.open("res://data/chronicle.json", FileAccess.READ)
	if f: D = JSON.parse_string(f.get_as_text())


func _ready() -> void:
	setup()
	_rng.randomize()


## the Chronicle of Forgeborn's newer chapters; then the whole book in chapter order (I, II ... XXXIII)
func add_lore() -> void:
	setup()
	var RL: Array = g.vast.D.RLORE
	for c in D.get("lore", []):
		if not RL.any(func(q): return q.id == c.id): RL.append((c as Dictionary).duplicate(true))
	RL.sort_custom(func(a, b): return roman(str(a.t)) < roman(str(b.t)))


static func roman(s: String) -> int:
	var V := {"I": 1, "V": 5, "X": 10, "L": 50, "C": 100}
	var head := s.split(".")[0].strip_edges()
	var n := 0; var prev := 0
	for i in range(head.length() - 1, -1, -1):
		var v: int = V.get(head[i], -1)
		if v < 0: return 999
		if v < prev: n -= v
		else: n += v; prev = v
	return n if n > 0 else 999


static func to_roman(n: int) -> String:
	var out := ""
	for p in [[50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]:
		while n >= int(p[0]): out += str(p[1]); n -= int(p[0])
	return out


# ---------------------------------------------------------------- saved state and the facts it counts

func C() -> Dictionary:
	if not (g.prog.get("chron") is Dictionary): g.prog.chron = {}
	var c: Dictionary = g.prog.chron
	if not (c.get("deeds") is Dictionary): c.deeds = {}
	if not (c.get("sty") is Dictionary): c.sty = {}
	if not c.has("n"): c.n = 0
	return c


func day_n() -> int: return int(g.sky.dayn) if g.sky else 0


## where you are, in words
func place() -> String:
	if g.in_town: return "Aldmoor"
	if g.in_wild and not g.in_cave: return _land_name(Wild.land_at(g.player.x, g.player.z))
	if g.in_cave: return "below the wild lands"
	return "floor %d of the Depths" % int(g.floor_n)


func _land_name(k: String) -> String:
	if Wild.WNAME.has(k): return Wild.WNAME[k]
	return k.capitalize()


func val(k: String) -> float:
	match k:
		"start": return 1.0
		"best": return float(g.deep.cleared())   # floors cleared, not just reached
		"lv": return float(Skills.sk(g).get("L", 1))
		"kd": return 1.0 if g.story.kd_on() else 0.0
		"vast":
			var v = g.prog.get("vast", {})
			return float((v.get("found", {}) as Dictionary).size()) if v is Dictionary and v.get("found") is Dictionary else 0.0
		"titans":
			var gi = g.prog.get("giants", {})
			return float((gi.get("titan", {}) as Dictionary).size()) if gi is Dictionary and gi.get("titan") is Dictionary else 0.0
		"anelse":
			var r = g.prog.get("ran", {})
			return float(r.get("won", 0)) if r is Dictionary else 0.0
		"lemon": return float(g.lemon.done_n()) if g.get("lemon") != null else 0.0   # the Gilded Lemon's secret missions
		"lemonshop": return 1.0 if g.get("lemon") != null and bool(g.lemon.S().get("creator", false)) else 0.0
		"gdead", "gpact":
			var rg = g.prog.get("rgod", {})
			var n := 0
			if rg is Dictionary:
				for id in rg:
					if rg[id] is Dictionary and int(rg[id].get("dead" if k == "gdead" else "pact", 0)) > 0: n += 1
			return float(n)
	return g.story.val(k)


func ok(e: Dictionary) -> bool: return val(str(e.k)) >= float(e.n)


# ---------------------------------------------------------------- watching what you do

func tick(dt: float) -> void:
	if g.in_title or not (g.prog is Dictionary) or g.story == null or D.is_empty(): return
	t -= dt
	if t <= 0.0:
		t = 2.0
		check()
	_remarks(dt)


## write down every deed that has come true since the last look
func check() -> void:
	var fresh: bool = not g.prog.has("chron")   # an older save, or a new character: what is already true goes in quietly
	var c := C()
	if not is_same(_ref, g.prog):
		_ref = g.prog; _base = {}; _said = {}
		for e in D.deeds:
			if e.get("live", false) and not c.deeds.has(e.id) and ok(e): _base[e.id] = true
	var told := 0
	for e in D.deeds:
		if c.deeds.has(e.id) or (e.get("live", false) and _base.has(e.id)) or not ok(e): continue
		c.n = int(c.n) + 1
		c.deeds[e.id] = [-1 if fresh and e.id != "start" else day_n(), place(), int(c.n)]
		if not fresh and told < 2 and e.id != "start":
			told += 1
			g.say("The Chronicle: " + str(e.t) + " ({key:chronicle})", Color("#e8d8b0"), true)
	# the storylines: the day each step was done, and the chapter of the Chronicle of Forgeborn a finished one opens
	var S: Dictionary = g.story.S()
	for id in S.s:
		var q = S.s[id]
		if not (q is Dictionary): continue
		var L: Array = c.sty.get(id, [])
		while L.size() < int(q.get("i", 0)): L.append(-1 if fresh else day_n())
		c.sty[id] = L
		if g.story.done(id) and not (g.prog.get("rlore", {}) as Dictionary).has("sty_" + id) and (g.vast.D.RLORE as Array).any(func(x): return x.id == "sty_" + id):
			g.vast.lore_open("sty_" + id)
	ren = renown()


func renown() -> int:
	var c := C(); var n := 0
	for e in D.deeds:
		if c.deeds.has(e.id): n += int(e.fame)
	for id in c.sty: n += int(D.get("step_fame", 1)) * (c.sty[id] as Array).size()
	for id in g.story.S().s:
		if g.story.done(id): n += int(D.get("sty_fame", 6))
	if g.get("lemon") != null and g.prog.get("lemon") is Dictionary: n += int(g.prog.lemon.get("fame", 0))   # word of secret missions
	return n


func tier() -> Dictionary:
	var T: Dictionary = {}
	for x in D.get("tiers", []):
		if ren >= int(x.n): T = x
	return T


func tier_i() -> int:
	var i := 0
	for k in (D.get("tiers", []) as Array).size():
		if ren >= int(D.tiers[k].n): i = k
	return i


## what a merchant asks of you, as a factor (1.0 for a stranger)
static func price_f(g) -> float:
	if g == null: return 1.0
	var ch = g.get("chron")
	if ch == null or D.is_empty(): return 1.0
	return (1.0 - float(ch.tier().get("disc", 0.0))) * Lemonade.price_k(g)   # and whatever rumour the Gilded Lemon has going


## the endings of your storylines, as "story.ending"
func ends() -> Array:
	var L: Array = []
	var S: Dictionary = g.story.S()
	for id in S.s:
		var q = S.s[id]
		if q is Dictionary and int(q.get("st", 0)) == 3 and q.get("end") != null: L.append(str(id) + "." + str(q.end))
	return L


func wary() -> bool:
	for k in ends():
		if k in D.get("wary", []): return true
	return false


## the deeds you have done, newest first
func latest() -> Array:
	var c := C()
	var L: Array = D.deeds.filter(func(e): return c.deeds.has(e.id))
	L.sort_custom(func(a, b): return int(c.deeds[a.id][2]) > int(c.deeds[b.id][2]))
	return L


func _name(s: String) -> String: return s.replace("$pname", Talk.char_name())


## what people pass on about you (talk.gd's rumours): your newest deeds and how your storylines ended
func rumours() -> Array:
	var L: Array = []
	for e in latest().slice(0, 6):
		for r in e.get("r", []): L.append(_name(str(r)))
	for k in ends():
		if D.ends.has(k): L.append(_name(str(D.ends[k])))
	if g.get("lemon") != null: L.append_array(g.lemon.rum_lines("gossip"))   # the rumour you paid Pip to spread
	return L


## what someone says to you when they greet you: a deed of yours, your fame, or wariness. "" = nothing.
func greet_line(known: bool) -> String:
	var L: Array = []
	var ti := tier_i()
	if not known and ti < 2: return ""
	if wary() and _rng.randf() < 0.5: return _name(str(Talk.p(D.wary_lines)))
	for e in latest().slice(0, 3):
		for s in e.get("g", []): L.append(s)
	for s in tier().get("greet", []): L.append(s)
	if g.get("lemon") != null:
		var RG: Array = g.lemon.rum_lines("greet")
		if not RG.is_empty() and _rng.randf() < 0.6: return str(Talk.p(RG))
	if L.is_empty() and known and not ends().is_empty() and _rng.randf() < 0.5:
		var k: String = Talk.p(ends())
		if D.ends.has(k): return "They say " + _name(str(D.ends[k])).left(1).to_lower() + _name(str(D.ends[k])).substr(1)
	return _name(str(Talk.p(L))) if not L.is_empty() else ""


func talk_chance() -> float: return float(D.get("talk_chance", 0.45))


## what a passer-by or a guard says as you walk past in Aldmoor
func remark(f: Dictionary) -> String:
	var d: Dictionary = f.get("d", {})
	var guard: bool = str(d.get("k", "")) == "guard" or str(d.get("work", "")) == "patrol"
	if g.get("lemon") != null and _rng.randf() < 0.6:   # while a rumour runs, the street talks about it
		var rl: String = g.lemon.remark_line(guard)
		if rl != "": return rl
	if guard:
		if wary() and _rng.randf() < 0.4: return "(The guard's hand stays near the sword as you pass.)"
		return _name(str(Talk.p(tier().get("guard", []))))
	if tier_i() < 1 and latest().filter(func(e): return e.has("g")).is_empty(): return ""
	return greet_line(true)


func _remarks(dt: float) -> void:
	if not g.in_town or g.people == null or g.talk_ui.visible or g.stations.visible: return
	rem_t -= dt
	if rem_t > 0.0: return
	var rs: Array = D.get("remark_s", [16.0, 26.0])
	rem_t = _rng.randf_range(float(rs[0]), float(rs[1]))
	if _rng.randf() > float(D.get("remark_chance", 0.55)): return
	var p = g.player
	var now := Time.get_ticks_msec() / 1000.0
	var best = null; var bd := float(D.get("remark_r", 3.6))
	for f in g.people.list:
		if not f.get("vis", true) or not is_instance_valid(f.get("node")): continue
		var dd := Vector2(float(f.x) - p.x, float(f.z) - p.z).length()
		if dd < bd and now - float(_said.get(f.fid, -1e9)) > float(D.get("remark_again_s", 150.0)): bd = dd; best = f
	if best == null: return
	var line := remark(best)
	if line == "": return
	_said[best.fid] = now
	var who: String = str(best.name).split(" ")[-1]
	g.say(("%s %s" % [who, line]) if line.begins_with("(") else ("%s: \"%s\"" % [who, line]), Color("#d8c8a8"), true)   # passing talk: the side feed


# ---------------------------------------------------------------- the pages (Your Chronicle, in the L book)

## [{t, intro, rows: [[day, text]]}]: the eight chapters of deeds, then one per storyline you began
func chapters() -> Array:
	var c := C()
	var out: Array = []
	for ch in D.chapters:
		var L: Array = D.deeds.filter(func(e): return e.ch == ch.id and c.deeds.has(e.id))
		L.sort_custom(func(a, b): return int(c.deeds[a.id][2]) < int(c.deeds[b.id][2]))
		var rows: Array = []
		for e in L:
			var at: String = str(c.deeds[e.id][1])
			rows.append([int(c.deeds[e.id][0]), str(e.t) + ((" (" + at + ")") if e.id != "start" and at != "" else "")])
		out.append({"t": ch.t, "intro": ch.intro, "rows": rows})
	var S: Dictionary = g.story.S()
	for id in S.s:
		var q = S.s[id]
		if not (q is Dictionary) or int(q.get("st", 0)) < 2 or not Story.D.ALL.has(id): continue
		var Dd: Dictionary = Story.D.ALL[id]
		var rows: Array = []
		var days: Array = c.sty.get(id, [])
		for i in mini(int(q.get("i", 0)), (Dd.st as Array).size()):
			rows.append([int(days[i]) if i < days.size() else -1, step_line(id, Dd.st[i])])
		if int(q.st) == 3 and Dd.ends.has(str(q.get("end", ""))):
			var E: Array = Dd.ends[str(q.end)]
			rows.append([int(days[-1]) if not days.is_empty() else -1, "And so it ended: %s. %s" % [E[0], E[1]]])
		out.append({"t": "%s. %s" % [to_roman(out.size() + 1), Dd.n], "intro": str(D.sty.get(id, Dd.get("d", ""))), "rows": rows})
	return out


## one finished step of a storyline, as a line of the Chronicle: what it was, and what you decided or were told
func step_line(id: String, st: Dictionary) -> String:
	var o: Dictionary = st.get("obj", {})
	var s := str(st.t) + "."
	if o.has("ch"):
		var key = (g.story.S().dec.get(id, {}) as Dictionary).get(o.ch)
		for cc in o.get("o", []):
			if cc[0] == key: return s + " You chose: \"" + str(cc[1]) + "\""
	var dn: Array = st.get("done", [])
	if not dn.is_empty(): return s + " " + g.story.who_plain(st.at) + " said: \"" + str(dn[0]) + "\""
	return s


func draw(s, R: Rect2, x: float, y: float) -> void:
	var W := minf(1080.0, R.size.x - 60)
	var T := tier()
	s._txt(Vector2(x, y), "The Chronicle of " + Talk.char_name(), 26, Color("#e8d8b0"))
	var sub := "Renown %d: %s" % [ren, str(T.get("name", "a stranger"))]
	if float(T.get("disc", 0.0)) > 0.0: sub += ". Merchants ask %d%% less of you." % roundi(float(T.disc) * 100.0)
	s._txt(Vector2(x, y + 22), sub, 14, Color("#c8b890"))
	y += 34
	var CH := chapters()
	cp = clampi(cp, 0, CH.size() - 1)
	var per := maxi(1, int((R.size.x - 60.0) / 80.0))
	for i in CH.size():
		s._btn(Rect2(x + (i % per) * 80, y + (i / per) * 30, 74, 26), str(CH[i].t).split(".")[0], "vxcch", i, true, i == cp)
	y += ((CH.size() - 1) / per + 1) * 30 + 22
	var C0: Dictionary = CH[cp]
	s._txt(Vector2(x, y), C0.t, 22, Color("#ffcf9a")); y += 26
	y = s._wrap(Vector2(x, y), str(C0.intro), 14, Color("#a89a86"), W) + 8
	var rows: Array = C0.rows
	if rows.is_empty():
		s._wrap(Vector2(x, y), "This chapter is still blank. Live it, and it will be written.", 16, Color("#8a8494"), W)
		return
	co = clampi(co, 0, rows.size() - 1)
	var i := co
	while i < rows.size():
		var r: Array = rows[i]
		var lines := UIKit.wrap_lines(str(r[1]), W - 96, 15)
		if y + lines.size() * 20 > R.end.y - 56 and i > co: break
		s._txt(Vector2(x, y), ("Day %d" % int(r[0])) if int(r[0]) >= 0 else "Before", 13, Color("#a89a86"))
		y = s._wrap(Vector2(x + 96, y), str(r[1]), 15, Color("#efe6d6"), W - 96) + 6
		i += 1
	if i < rows.size(): s._btn(Rect2(x, y, 150, 26), "Read on", "vxcmore", i)
	if co > 0: s._btn(Rect2(x + (160 if i < rows.size() else 0), y, 190, 26), "Back to the start", "vxcmore", 0)


func act(_s, a: String, arg) -> void:
	match a:
		"vxcch": cp = int(arg); co = 0
		"vxcmore": co = int(arg)
