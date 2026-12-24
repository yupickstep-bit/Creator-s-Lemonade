class_name Talk
## Talk to anyone (port of the original's v124 conversation engine: t5persona, t5parse, t5reply, t5give,
## t5gossip, t5tip, t5voice, t5tidy and the phrase banks). You type, they answer. There is no AI model and
## no network: what you write is read with patterns (greetings, questions about them, topics they love or
## hate, compliments, insults, flirting, feelings, things you did), and the answer is built from phrase banks
## in that person's own style (plain, folksy, courtly, gruff, dreamy, nervous, merry, scholarly, pious, sly).
## Everyone has a personality worked out from who they are: likes and dislikes, a favourite food, a fear, a
## dream, a secret, a family. They remember you: how much they like you, what you told them, what you said,
## gifts, and the questions they asked you. People know true things about the world (the topic facts), pass on
## rumours about each other and about you, give advice, and ask you for favours.
## The phrase banks and patterns come straight from the original (data/talk.json).

const STN := {"married": "Married", "engaged": "Engaged", "dating": "Courting", "ex": "Former partner", "family": "Family", "rival": "Rival", "cold": "Cold",
	"stranger": "Stranger", "best friend": "Best friend", "close friend": "Close friend", "good friend": "Good friend", "friend": "Friend", "acquaintance": "Acquaintance"}
const PLACES := ["market", "chapel", "tavern", "castle", "Wand Shop", "Stair-Keep", "Adventurers' Guild", "Treasury", "well"]
## who stands at each station in Aldmoor and the realms
const KIND := {"shop": "the Merchant", "gamble": "the Gambler", "enchant": "the Enchanter", "bank": "the Royal Steward", "king": "King Aldric", "guild": "the Guild Master",
	"mtrade": "the Material Trader", "wshop": "Orsolya the Wandwright", "wsmith": "Hagen Ironhand", "armorer": "Osric Mailwright", "brandt": "Master Brandt",
	"stable": "Wenna the Stablemaster", "trophies": "the Keeper of Trophies", "stairs": "the Stair-Keep's warden"}
## people the original doesn't have, in the same shape as its T5WHO
const WHO_PORT := {
	"Hagen Ironhand": {"g": "m", "job": "the Weaponsmith", "sty": "gruff", "age": "adult", "like": ["weapon", "work", "war"], "dis": ["magic", "book"], "tr": {"proud": 0.8}},
	"Osric Mailwright": {"g": "m", "job": "the Armorer", "sty": "plain", "age": "adult", "like": ["work", "war", "king"], "dis": ["festival"], "tr": {"formal": 0.6}},
	"Master Brandt": {"g": "m", "job": "the master smith of Aldmoor", "sty": "gruff", "age": "elder", "like": ["work", "weapon", "hero"], "dis": ["money", "drink"], "tr": {"temper": 0.5, "warm": 0.6}},
	"Wenna the Stablemaster": {"g": "f", "job": "the Stablemaster", "sty": "folksy", "age": "adult", "like": ["animal", "farm", "travel"], "dis": ["monster", "money"], "tr": {"warm": 0.8}},
	"the Keeper of Trophies": {"g": "m", "job": "the Keeper of Trophies", "sty": "scholarly", "age": "elder", "like": ["hero", "monster", "book"], "dis": ["festival"], "tr": {"curious": 0.8}},
	"the Stair-Keep's warden": {"g": "f", "job": "the warden of the Stair-Keep", "sty": "gruff", "age": "adult", "like": ["dungeon", "war", "weapon"], "dis": ["festival", "drink"], "tr": {"brave": 0.9}},
}

static var D := {}          # the data: topics, facts, phrase banks, patterns
static var RX := {}         # compiled patterns
static var CACHE := {}      # persona cache
static var rng := RandomNumberGenerator.new()


static var woke := ""   # the key of a resident you have just woken in their bed (Game.talk_open; their next greeting says so)

static func setup() -> void:
	if not D.is_empty(): return
	var f := FileAccess.open("res://data/talk.json", FileAccess.READ)
	D = JSON.parse_string(f.get_as_text())
	for k in WHO_PORT: D.T5WHO[k] = WHO_PORT[k]
	RX.intents = []
	for e in D.T5INT: RX.intents.append([e[0], _rx(e[1])])
	RX.contr = []
	for e in D.T5CONTR: RX.contr.append([_rx(e[0]), str(e[1])])
	RX.top = {}
	for k in D.T5TOP: RX.top[k] = _rx(D.T5TOP[k].re)
	for k in ["T5BAD", "T5LEWD", "T5POS", "T5NEG"]: RX[k] = _rx(D[k])
	rng.randomize()


static func _rx(r) -> RegEx:
	var s: String = r.src if r is Dictionary else str(r)
	var fl: String = r.get("fl", "") if r is Dictionary else ""
	var x := RegEx.new()
	x.compile(("(?i)" if "i" in fl else "") + s)
	return x


static func p(a: Array):
	return a[rng.randi() % a.size()] if not a.is_empty() else ""


# ---------------------------------------------------------------- the phrase banks: #symbols#, {a|b} choices and $values

static func _sym(k: String, c: Dictionary):
	var L = null
	var st: String = c.get("style", "")
	if st != "" and D.SYM.has(k + "@" + st): L = D.SYM[k + "@" + st]
	elif D.SYM.has(k): L = D.SYM[k]
	if L is Dictionary: L = _symfn(k, c)
	return L if L is Array and not L.is_empty() else null


## the banks that the original builds from the moment (functions in its phrase book)
static func _symfn(k: String, c: Dictionary) -> Array:
	var v: Dictionary = c.v; var M: Dictionary = c.M
	match k:
		"greet.tod":
			return {"morning": ["Up early, I see.", "Fine morning, isn't it?", "Morning to you."], "noon": ["Busy day.", "Hot one today.", "Have you eaten yet?"],
				"afternoon": ["Long afternoon.", "The day is getting on."], "evening": ["Nice evening for it.", "The lamps will be lit soon."],
				"night": ["Out late, aren't you?", "It's the middle of the night!", "Can't sleep either?"]}.get(v.tod, [""])
		"greet.mem":
			var L: Array = []
			if M.get("lt", "") != "": L.append_array(["Did you ever {find out|learn} more about $ltop?", "Still thinking about $ltop?"])
			if c.pf.get("like", "") != "": L.append("Been doing much $plike lately?")
			if int(v.deep) > 0: L.append_array(["How deep have you got now? Floor $deep, wasn't it?", "Still alive after the Depths, I see."])
			if int(M.ins) > 0 and float(M.a) > 10: L.append("I've forgiven you, by the way. Mostly.")
			if v.spouse != "": L.append("How is $spouse?")
			if M.get("want") != null: L.append("Did you find that $wantn for me?")
			L.append("#greet.tod#")
			return L
		"fam.kids":
			var kids: int = c.P.kids
			return ["I have %s." % ("a little one" if kids == 1 else "%d children" % kids), "%s, and they never stop eating." % ("One child" if kids == 1 else "%d children" % kids)] if kids else ["", "No children."]
		"op.fact": return ["$tfact"] if v.get("tfact", "") != "" else [""]
		"joke.tell": return D.T5JOKES + D.T5JOKES2.get(c.style, [])
		"wx.now":
			return {"morning": ["Cool morning.", "The mist is still lifting."], "noon": ["The sun's high.", "Warm out."], "afternoon": ["Lovely light this time of day."],
				"evening": ["The air's cooling off."], "night": ["Clear night, and cold.", "Stars are out."]}.get(v.tod, [""])
		"last": return [M.lastSaid] if M.get("lastSaid", "") != "" else ["nothing important."]
	return [""]


static var _rsym := RegEx.create_from_string("#([\\w.@]+)#")
static var _rch := RegEx.create_from_string("\\{([^{}]*)\\}")
static var _rvar := RegEx.create_from_string("\\$(\\w+)")


static func x(t, c: Dictionary, d := 0) -> String:
	if t == null: return ""
	var s := str(t)
	if d > 9: return _rsym.sub(s, "", true)
	var out := ""; var pos := 0
	for m in _rsym.search_all(s):
		out += s.substr(pos, m.get_start() - pos)
		var L = _sym(m.get_string(1), c)
		if L != null: out += x(p(L), c, d + 1)
		pos = m.get_end()
	s = out + s.substr(pos)
	var guard := 0
	while guard < 300:
		guard += 1
		var m2 := _rch.search(s)
		if m2 == null: break
		s = s.substr(0, m2.get_start()) + str(p(Array(m2.get_string(1).split("|")))) + s.substr(m2.get_end())
	var out2 := ""; pos = 0
	for m3 in _rvar.search_all(s):
		out2 += s.substr(pos, m3.get_start() - pos)
		var k := m3.get_string(1)
		out2 += str(c.v[k]) if c.has("v") and c.v.has(k) and c.v[k] != null else ""
		pos = m3.get_end()
	return out2 + s.substr(pos)


static func say(c: Dictionary, sym: String, extra := {}) -> String:
	c.v.merge(extra, true)
	return x("#" + sym + "#", c)


static var _t1 := RegEx.create_from_string("\\s+")
static var _t2 := RegEx.create_from_string("\\s+([,.!?;:])")
static var _t3 := RegEx.create_from_string("([,.!?])\\1+")
static var _t4 := RegEx.create_from_string(",\\s*([.!?])")
static var _t5 := RegEx.create_from_string("\\.\\s*\\?")
static var _t6 := RegEx.create_from_string("\\b([Aa]) ([aeiouAEIOU])")
static var _t7 := RegEx.create_from_string("(^|[^.][.!?]\\s+|[\"“]\\s*)([a-z])")


static func tidy(s: String) -> String:
	s = _t1.sub(s, " ", true); s = _t2.sub(s, "$1", true)
	var out := ""; var pos := 0
	for m in _t3.search_all(s):
		out += s.substr(pos, m.get_start() - pos) + ("..." if m.get_string(1) == "." and m.get_string().length() >= 3 else m.get_string(1))
		pos = m.get_end()
	s = out + s.substr(pos)
	s = _t4.sub(s, "$1", true); s = _t5.sub(s, "?", true); s = s.replace(" ,", ",").strip_edges()
	s = _t6.sub(s, "$1n $2", true)
	out = ""; pos = 0
	for m2 in _t7.search_all(s):
		out += s.substr(pos, m2.get_start() - pos) + m2.get_string(1) + m2.get_string(2).to_upper()
		pos = m2.get_end()
	return out + s.substr(pos)


# ---------------------------------------------------------------- who they are (t5persona)

static func h32(s: String) -> int:
	var h := 2166136261
	for i in s.length(): h = ((h ^ s.unicode_at(i)) * 16777619) & 0xffffffff
	return h


static func persona(key: String, name: String, extra := {}) -> Dictionary:
	setup()
	if CACHE.has(key): return CACHE[key]
	var W: Dictionary = D.T5WHO.get(name, extra.get("who", {}))
	var R := RandomNumberGenerator.new(); R.seed = h32(key)
	var pk := func(a: Array): return a[R.randi() % a.size()]
	var tr := {"warm": R.randf(), "humor": R.randf(), "formal": R.randf(), "curious": R.randf(), "temper": R.randf() * 0.8, "shy": R.randf(), "proud": R.randf(),
		"pious": R.randf(), "greedy": R.randf(), "romantic": R.randf(), "brave": R.randf(), "gossip": R.randf(), "optimism": R.randf()}
	tr.merge(W.get("tr", {}), true)
	var age: String = W.get("age", extra.get("age", "adult"))
	var sty: String = W.get("sty", "child" if age == "child" else pk.call(D.T5STY))
	if age == "child": sty = "child"
	var TK: Array = D.T5TOP.keys()
	var likes: Array = W.get("like", []).duplicate()
	while likes.size() < 3:
		var t: String = pk.call(TK)
		if not t in likes: likes.append(t)
	var dis: Array = W.get("dis", []).duplicate()
	while dis.size() < 2:
		var t2: String = pk.call(TK)
		if not t2 in likes and not t2 in dis: dis.append(t2)
	var g: String = W.get("g", extra.get("g", "f" if R.randf() < 0.5 else "m"))
	var first := name if name.begins_with("the ") else RegEx.create_from_string("^(Warlord|Old|Lady|Brother|Captain-Rider|Captain|Pilgrim|Archivist|High King|King|Sister|Master|Queen|Lord|Seraph|Sultana|General|Marshal|Seer)\\s+").sub(name, "").split(" ")[0]
	var P := {"key": key, "name": name, "first": first, "g": g, "job": W.get("job", extra.get("job", "a townsperson")), "sty": sty, "age": age, "tr": tr, "likes": likes, "dis": dis,
		"food": W.get("food", pk.call(D.T5FOOD)), "col": pk.call(D.T5COL), "hob": W.get("hob", pk.call(D.T5HOB)), "fear": pk.call(D.T5FEAR), "dream": pk.call(D.T5DREAM),
		"secret": pk.call(D.T5SECRET), "from": W.get("from", pk.call(D.T5HOME)), "catch": pk.call(D.T5CATCH.get(sty, D.T5CATCH.plain)),
		"fam": W.get("fam", "child" if age == "child" else ("married" if R.randf() < 0.3 else ("widowed" if R.randf() < 0.15 else "single"))),
		"kids": int(W.get("kids", 1 + R.randi() % 4 if R.randf() < 0.4 else 0)), "years": 5 + R.randi() % 40, "line": W.get("line", ""),
		"noRom": bool(W.get("noRom", false)) or age in ["child", "teen"], "divine": bool(W.get("divine", false)), "fam0": false,
		"lines": W.get("lines", [])}   # a person's own sayings (the kingdom houses' residents, World2.HOUSEL), one with each greeting
	P.taken = P.fam == "married"
	CACHE[key] = P
	return P


## everyone you could mention by name
static func people(g) -> Array:
	setup()
	var L: Array = []
	for nm in D.T5WHO:
		if nm == "Lefisha": continue
		L.append(persona("n:" + nm, nm))
	if g != null and g.people:
		for d in People.FOLK: L.append(g.people.persona_of(d))
	return L


## how two people feel about each other (always the same pair, always the same answer)
static func pair(A: Dictionary, B: Dictionary) -> String:
	if A.key == B.key: return "self"
	var ks: Array = [A.key, B.key]; ks.sort()
	var hh := h32("|".join(ks)) % 13
	if hh < 4: return "friend"
	if hh == 4: return "rival"
	if hh == 5 and not A.noRom and not B.noRom and not A.taken and not B.taken: return "crush"
	return "neut"


# ---------------------------------------------------------------- memory: per character, every person remembers you on their own

static func st(g) -> Dictionary:
	var S5 = g.prog.get("rel")
	if not (S5 is Dictionary): S5 = {"v": 1, "pf": {}, "r": {}, "wed": null, "rings": 0, "star": 0}; g.prog.rel = S5
	S5.day = int(g.sky.dayn) if g.sky else 0
	return S5


static func rel(g, key: String) -> Dictionary:
	var S5 := st(g)
	if not S5.r.has(key): S5.r[key] = {"a": 0.0, "r": 0.0, "t": 0.0, "mo": 0.0, "n": 0, "d": -1, "dg": 0.0, "st": "", "top": {}, "said": [], "ins": 0, "kn": 0, "lk": {}}
	return S5.r[key]


static func status(M: Dictionary, P: Dictionary) -> String:
	if M.st in ["married", "engaged", "dating", "ex"]: return M.st
	if P.get("fam0", false): return "family"
	var a: float = M.a
	if a <= -40: return "rival"
	if a <= -15: return "cold"
	if int(M.n) <= 1 and a < 8: return "stranger"
	if a >= 90: return "best friend"
	if a >= 75: return "close friend"
	if a >= 55: return "good friend"
	if a >= 30: return "friend"
	return "acquaintance"


static func tod(g) -> String:
	var t: float = g.sky.tod if g.sky else 0.25
	# the port's clock: 0.25 is noon, 0.75 midnight
	if t < 0.12 or t > 0.95: return "morning"
	if t < 0.3: return "noon"
	if t < 0.42: return "afternoon"
	if t < 0.55: return "evening"
	return "night"


static func deep(g) -> int: return max(0, int(g.best_floor) - 1)


static func char_name() -> String:
	var c := Chars.me()
	return str(c.get("name", "Sir Knight"))


# ---------------------------------------------------------------- reading what you typed (t5norm, t5fix, t5parse)

static func norm(t: String) -> String:
	var s := " " + t.to_lower().replace("’", "'").replace("‘", "'") + " "
	s = RegEx.create_from_string("[^\\w\\s'?!.,-]").sub(s, " ", true)
	for e in RX.contr: s = e[0].sub(s, e[1], true)
	return _t1.sub(s, " ", true).strip_edges()


static func lev(a: String, b: String) -> int:
	if absi(a.length() - b.length()) > 1: return 9
	var prev: Array = range(b.length() + 1)
	for i in range(1, a.length() + 1):
		var cur: Array = [i]
		for j in range(1, b.length() + 1): cur.append(mini(mini(prev[j] + 1, cur[j - 1] + 1), prev[j - 1] + (0 if a[i - 1] == b[j - 1] else 1)))
		prev = cur
	return prev[b.length()]


static func fix(s: String) -> String:
	var w := s.split(" "); var out: Array = []
	for word in w:
		var r: String = word
		if word.length() >= 5 and not word in D.T5STOP and not word in D.T5VOC:
			for v in D.T5VOC:
				if absi(v.length() - word.length()) <= 1 and lev(word, v) <= 1: r = v; break
		out.append(r)
	return " ".join(out)


static func _m(re: String, s: String) -> RegExMatch:
	return RegEx.create_from_string(re).search(s)


static func parse(raw: String, ppl: Array) -> Dictionary:
	var n := fix(norm(raw))
	var I := {}
	for e in RX.intents:
		if e[1].search(n) != null: I[e[0]] = true
	var q: bool = _m("\\?\\s*$", raw) != null or _m("^(what|who|where|when|why|how|do|does|did|can|could|would|will|is|are|am|have|has|should|which)\\b", n) != null
	var tops: Array = []
	for k in D.T5TOP:
		if RX.top[k].search(n) != null: tops.append(k)
	var shout: bool = raw.length() > 6 and raw == raw.to_upper() and _m("[A-Z]", raw) != null
	var people_m: Array = []
	for P in ppl:
		var fn: String = str(P.first).to_lower(); var full: String = str(P.name).to_lower()
		if (fn.length() > 2 and _m("\\b" + RegEx.create_from_string("[^\\w ]").sub(fn, "", true) + "\\b", n) != null) or n.contains(full): people_m.append(P)
	var R := {"raw": raw, "n": n, "I": I, "q": q, "tops": tops, "pos": RX.T5POS.search_all(n).size(), "neg": RX.T5NEG.search_all(n).size(), "shout": shout,
		"people": people_m, "len": n.split(" ").size(), "name": "", "like": "", "hate": "", "role": "", "feel": "", "did": [], "age": -1}
	var m := _m("\\b(my name is|i am called|call me|they call me|name is) ([a-z][\\w'-]{1,20})", n)
	if m: R.name = m.get_string(2)
	m = _m("\\b(i (really )?(like|love|enjoy|adore)|my favorite (thing )?is|i am into) ([a-z][\\w ]{1,30})", n)
	if m and _m("\\b(you|your)\\b", m.get_string(5)) == null: R.like = RegEx.create_from_string(" (and|but|because|so)\\b.*$").sub(m.get_string(5), "").strip_edges()
	m = _m("\\b(i (really )?(hate|dislike|cannot stand|despise)) ([a-z][\\w ]{1,30})", n)
	if m and _m("\\b(you|your)\\b", m.get_string(4)) == null: R.hate = RegEx.create_from_string(" (and|but|because|so)\\b.*$").sub(m.get_string(4), "").strip_edges()
	m = _m("\\b(i am an? |i work as an? |i was an? )([a-z]+)", n)
	if m: R.role = m.get_string(2)
	m = _m("\\b(i am|i feel|feeling) (so |very |really )?(sad|happy|tired|hurt|lonely|scared|afraid|angry|bored|excited|hungry|sick|great|good|fine|ok|okay|depressed|nervous|lost|cold|well|awful|terrible)\\b", n)
	if m: R.feel = m.get_string(3)
	m = _m("\\b(i (killed|slew|defeated|beat|found|cleared|tamed|explored|reached|got|bought|made|crafted|won)) ([\\w ]{2,30})", n)
	if m: R.did = [m.get_string(2), m.get_string(3).strip_edges()]
	m = _m("\\bi am (about )?(\\d{1,3})( years)?( old)?\\b", n)
	if m: R.age = int(m.get_string(2))
	# a word to echo back when nothing else fits: the longest word that is not small talk
	var words: Array = []
	for w in RegEx.create_from_string("[?!.,]").sub(n, "", true).split(" "):
		if w.length() > 3 and not w in D.T5STOP and RX.T5BAD.search(w) == null and RX.T5LEWD.search(w) == null: words.append(w)
	words.sort_custom(func(a, b): return a.length() > b.length())
	R.echo = words[0] if not words.is_empty() else ""
	return R


# ---------------------------------------------------------------- what they talk about

## a useful tip that fits where you are in the game (t5tip)
static func tip(g) -> String:
	var L: Array = []
	if int(Skills.sk(g).get("pts", 0)) > 0: L.append("You have skill points waiting. Press {key:inv}, then Level Up, and spend them.")
	if deep(g) < 1: L.append("The Depths are under the Stair-Keep, here in Aldmoor. The first floors are gentle.")
	if deep(g) < 3: L.append("Start slow. The first floors of the Depths are gentle, and every floor teaches you something.")
	if g.player.potions < 2: L.append("Never go down without healing potions. {key:potion} drinks one.")
	L.append_array(["Tap {key:roll} to roll out of the way. Monsters can't hit what isn't there.", "A two-handed weapon has a heavy blow too ({key:other}). Slow, but worth it.",
		"If you die, your pack stays where you fell. Get back to it within ten minutes or it's gone.", "Press {key:map} for the map of the lands. Coach posts stand outside every realm.",
		"Press {key:journal} to read your journal.", "Make friends. People in Aldmoor remember how you treat them, and friends help friends.",
		"Talk to people about what they love. Everyone has something they could talk about all day.", "Bring people things they need. Ask if they need help, and remember what they say.",
		"Get a wand. Gems teach spells now, and a wand casts them with the number keys. Orsolya's Wand Shop is on the road in from the West Gate.",
		"The Stablemaster by the West Gate builds stables. Out in the wild, a horse is yours if you can stay on it."])
	return Final.keys(p(L))


## rumours: about you, about each other, about the world (t5gossip)
static func gossip(g, P: Dictionary, M: Dictionary) -> String:
	var S5 := st(g)
	var ppl: Array = people(g).filter(func(q): return q.key != P.key and not q.divine)
	var L: Array = []
	var a = p(ppl)
	var others: Array = ppl.filter(func(q): return q != a)
	var b = p(others)
	if S5.get("wed") != null and S5.wed != P.key:
		var sp: Array = ppl.filter(func(q): return q.key == S5.wed)
		if not sp.is_empty(): L.append_array(["$pname married %s! Half the town cried at the wedding." % sp[0].name, "Everyone's still talking about $pname and %s." % sp[0].name])
	for k in S5.r:
		if S5.r[k].st == "dating" and k != P.key:
			var q2: Array = ppl.filter(func(q): return q.key == k)
			if not q2.is_empty(): L.append("$pname has been courting %s. Don't look so surprised, everyone knows." % q2[0].name)
			break
	var dp := deep(g)
	if dp >= 1: L.append("Someone went down to floor %d of the Depths and came back up. Was that you?" % dp)
	if dp >= 20: L.append("Twenty floors deep, they say. The whole kingdom knows your name, $pname.")
	if g != null and g.get("chron") != null: L.append_array(g.chron.rumours())   # your deeds, and how your stories ended
	# the world: kingdoms, titans and the Shattered Plains
	var slain: int = Realms.TITANS.filter(func(T): return g.prog.get("giants", {}).has(str(T.get("id", "")))).size() if g.prog.get("giants") is Dictionary else 0
	if slain > 0: L.append("They say a Titan fell out in the wild lands. %d of them now. The ground shook all the way to the gate." % slain)
	var rk = g.prog.get("realm", {})
	if rk is Dictionary and str(rk.get("pledge", "")) != "": L.append("You swore to %s, I hear. Bold." % str(rk.pledge).capitalize())
	if a != null and b != null:
		var r := pair(a, b)
		match r:
			"friend": L.append("%s and %s are thick as thieves these days." % [a.name, b.name])
			"rival": L.append("%s and %s had words at the market again. Something about %s." % [a.name, b.name, p(["a goat", "a debt", "a song", "a pie", "a fence"])])
			"crush": L.append("%s keeps finding excuses to walk past %s's door. Make of that what you will." % [a.name, b.name])
			_: L.append("%s has been %s." % [a.name, p(["up before dawn every day", "talking about " + D.T5TOP[p(a.likes)].n + " nonstop", "looking for " + p(D.T5FOOD) + " all week", "in a mood since the rain", "humming to " + ("herself" if a.g == "f" else "himself")])])
	if a != null: L.append_array(["%s is afraid of %s. Don't tell %s I told you." % [a.name, a.fear, "her" if a.g == "f" else "him"], "%s wants %s. Has done for years." % [a.name, a.dream]])
	var tk = p(D.T5FACT.keys())
	L.append(p(D.T5FACT[tk]))
	return p(L)


## a favour: something they want you to bring (t5wantPick)
static func want_pick(g):
	var pool: Array = g.craft.MATS.filter(func(m): return int(m.t) <= 1 and m.line != "trophy" and (m.b in ["plains", "forest"] or (deep(g) >= 10 and m.b == "frost")))
	return p(pool).id if not pool.is_empty() else null


static func mat_name(g, id) -> String:
	return str(g.craft.MATI[id].n) if id != null and g.craft.MATI.has(id) else ""


# ---------------------------------------------------------------- building a reply (t5ctx, t5voice, t5reply)

static func ctx(g, P: Dictionary, M: Dictionary) -> Dictionary:
	var S5 := st(g); var pf: Dictionary = S5.pf
	var knows: bool = int(M.kn) > 0 or P.divine or P.fam0
	var ep: String = {"gruff": "delver", "courtly": "traveller", "folksy": "friend", "merry": "friend", "sly": "friend", "child": "mister", "scholarly": "traveller",
		"pious": "child of Lefisha", "dreamy": "traveller", "nervous": "um, friend"}.get(P.sty, "traveller")
	var sp := ""
	if S5.get("wed") != null:
		var w: Array = people(g).filter(func(q): return q.key == S5.wed)
		if not w.is_empty() and w[0].key != P.key: sp = w[0].name
	var T: Dictionary = D.T5TOP
	var v := {"pname": pf.get("name", char_name()) if knows else ep, "me": P.first, "meFull": P.name, "job": P.job, "food": P.food, "col": P.col, "hob": P.hob, "fear": P.fear,
		"dream": P.dream, "secret": P.secret, "from": P.from, "years": P.years, "catch": P.catch, "like1": T[P.likes[0]].n, "like2": T[P.likes[1]].n, "like3": T[P.likes[2]].n,
		"dis1": T[P.dis[0]].n, "dis2": T[P.dis[1]].n, "tod": tod(g), "todn": tod(g), "place": p(PLACES), "deep": deep(g), "spouse": sp,
		"ltop": T[M.lt].n if M.get("lt", "") != "" and T.has(M.lt) else "", "plike": pf.get("like", ""), "phate": pf.get("hate", ""), "atopic": T[p(P.likes)].n,
		"wantn": mat_name(g, M.get("want"))}
	return {"P": P, "M": M, "pf": pf, "style": P.sty, "v": v, "knows": knows, "g": g}


static func voice(t: String, c: Dictionary) -> String:
	var P: Dictionary = c.P; var s: String = P.sty
	if t == "": return t
	if s == "folksy" and rng.randf() < 0.3: t = RegEx.create_from_string("\\bisn't\\b").sub(t, "ain't"); t = RegEx.create_from_string("\\byou\\b(?!')").sub(t, "ya")
	if s == "gruff" and rng.randf() < 0.5: t = RegEx.create_from_string("^(Yes|Yeah)\\b").sub(t, "Aye"); t = RegEx.create_from_string("\\bvery \\b").sub(t, "", true)
	if s == "courtly" and rng.randf() < 0.3: t = RegEx.create_from_string("^Yes\\b").sub(t, "Indeed"); t = RegEx.create_from_string("(?i)\\bthanks\\b").sub(t, "my thanks")
	if s == "nervous" and rng.randf() < 0.35:
		var m := _m("^(\\w)(\\w*)", t)
		if m: t = m.get_string(1) + "-" + m.get_string(1).to_lower() + m.get_string(2) + t.substr(m.get_end())
	if s == "nervous" and rng.randf() < 0.25 and t.contains(", "):
		var at := t.find(", "); t = t.substr(0, at) + ", um, " + t.substr(at + 2)
	if s == "dreamy" and rng.randf() < 0.35 and t.ends_with("."): t = t.left(-1) + "..."
	if s == "merry" and rng.randf() < 0.35 and t.ends_with("."): t = t.left(-1) + "!"
	if s == "sly" and rng.randf() < 0.15 and not t.begins_with("Heh"): t = "Heh. " + t
	if s == "scholarly" and rng.randf() < 0.12: t = "Hm. " + t
	if s == "pious" and rng.randf() < 0.12: t += " Lefisha keep you."
	if rng.randf() < 0.07 and int(c.M.n) > 2: t += " " + str(P.catch)
	return t


## what they say back to what you typed: {text, end, da}
static func reply(g, P: Dictionary, raw: String, _rer := false) -> Dictionary:
	setup()
	var M := rel(g, P.key); var S5 := st(g)
	var c := ctx(g, P, M)
	var R := parse(raw, people(g))
	var I: Dictionary = R.I
	var parts: Array = []
	var da := 0.0; var dr := 0.0; var dmo := 0.0; var ask = null; var end := false
	var acc := {"a": 0.0, "r": 0.0}   # lambdas can't change outer locals, so the running totals live here
	var add := func(sym: String, ex := {}, a := 0.0, r := 0.0):
		parts.append(say(c, sym, ex)); acc.a += a; acc.r += r
	var has := func(k: String) -> bool: return I.has(k)
	var adult := true
	var canRom: bool = not P.noRom and adult
	var lover: bool = M.st in ["dating", "engaged", "married"]
	var day: int = S5.day
	if int(M.d) != day: M.d = day; M.dg = 0.0; M.dgift = 0; M.mo = float(M.mo) * 0.5; M.cmp = 0
	# a question they asked you last time
	var qa = M.get("qa"); M.qa = null
	if qa != null and not (has.call("greet") and R.len <= 2):
		match qa.t:
			"name":
				var nm: String = R.name
				if nm == "" and R.len <= 3 and not R.q and I.keys().all(func(k): return k == "agree" or k == "greet"):
					var ws := RegEx.create_from_string("[^\\w' -]").sub(raw.strip_edges(), "", true).split(" ")
					var w: String = ws[ws.size() - 1] if ws.size() > 0 else ""
					if w.length() > 1 and not w.to_lower() in D.T5STOP and not w.to_lower() in D.T5VOC and _m("^[a-z'-]+$", w.to_lower()) != null: nm = w
				if nm != "":
					nm = nm.left(1).to_upper() + nm.substr(1)
					c.pf.name = nm; M.kn = 1; c.v.pname = nm
					parts.append(x("{$pname. {Good name.|I'll remember that.|Nice to meet you, $pname.}|Pleased to meet you, $pname.|$pname! {Suits you.|Lovely.}}", c)); acc.a += 2
					I.erase("tellname"); I.erase("agree"); I.erase("greet")
			"like":
				if has.call("agree") or has.call("disagree"):
					var yes: bool = has.call("agree"); var L: bool = qa.top in P.likes
					parts.append(x(("{Me too!|Wonderful! So do I.|I knew I liked you.}" if L else "{Huh. Really?|Fair enough.|Each to their own.}") if yes else ("{Oh. Pity.|Shame. I love it.|Hm. Your loss.}" if L else "{Good. Neither do I.|Ha! We agree.}"), c))
					if yes == L: acc.a += 3
					if not c.pf.has("tl"): c.pf.tl = {}
					c.pf.tl[qa.top] = 1 if yes else -1
					I.erase("agree"); I.erase("disagree")
			"deep":
				if has.call("agree") or has.call("disagree"):
					parts.append(x("{Brave soul.|Rather you than me.|And you came back! Good.}" if has.call("agree") else "{Smart. Or not yet, anyway.|Take your time. It's not going anywhere.}", c)); acc.a += 1
					I.erase("agree"); I.erase("disagree")
			"do":
				if R.role != "" or (R.len <= 6 and not R.q and R.people.is_empty() and I.is_empty()):
					c.pf.role = R.role if R.role != "" else (R.echo if R.echo != "" else c.pf.get("role", ""))
					parts.append(x(("{A %s! {How interesting.|Good trade.}|%s, eh?}" % [R.role, R.role.capitalize()]) if R.role != "" else "{I see.|Interesting.|Huh.}", c)); acc.a += 1; R.role = ""
			"from":
				if R.len >= 1 and not R.q and I.is_empty() and R.people.is_empty():
					c.pf.from = R.echo if R.echo != "" else raw.left(30)
					c.v.echo = (R.echo if R.echo != "" else "There").capitalize()
					parts.append(x("{$echo! {I've heard of it.|Never been.|Long way from here.}|Ah, I see.|Interesting.}", c)); acc.a += 1
			"how":
				if R.feel != "" or has.call("agree") or has.call("disagree"):
					if R.feel == "": R.feel = "fine" if has.call("agree") else "sad"
	# rudeness first: it colours everything
	var said_you: bool = _m("\\byou\\b", R.n) != null
	if has.call("lewd"): add.call("lewd", {}, -6.0); dmo -= 0.4; end = true
	elif has.call("threat"): add.call("threat", {}, -14.0); dmo -= 0.8; M.ins = int(M.ins) + 1
	elif has.call("insult") or (has.call("bad") and said_you):
		M.ins = int(M.ins) + 1
		add.call("ins.rep" if int(M.ins) >= 3 and float(M.a) < 0 else "ins", {}, -(5.0 + P.tr.temper * 6.0)); dmo -= 0.5
	elif has.call("bad"): add.call("bad", {}, -1.0)
	if R.shout and parts.is_empty(): parts.append(x("{No need to shout!|Why are you yelling?|I'm right here!}", c)); acc.a -= 1
	var tk = null
	if not end:
		# greetings
		if woke != "" and woke == str(P.key):   # someone you woke in their bed (Interiors' residents)
			woke = ""
			parts.append(x("{You woke me!|Mm? What is it, at this hour?|I was asleep, you know.|Is something wrong? It's the middle of the night.}", c))
		if R.name != "" and has.call("tellname") and int(M.n) > 0: I.erase("greet")   # "Hello, my name is...": the name is the news
		if has.call("greet") or (int(M.n) == 0 and parts.is_empty() and not has.call("bye")):
			if int(M.n) == 0:
				add.call("greet.first", {}, 1.0)
				if int(M.kn) == 0 and not P.divine and rng.randf() < 0.75: ask = "name"
			elif float(M.a) < -15: add.call("greet.cold")
			elif lover: add.call("greet.lover")
			elif float(M.a) >= 55: add.call("greet.close", {}, 1.0)
			else: add.call("greet.back", {}, 1.0 if float(M.dg) < 2 else 0.0)
			var own: Array = P.get("lines", [])
			if not own.is_empty(): parts.append(str(own[int(M.n) % own.size()]))
			# what you have done: the town knows (scripts/chronicle.gd)
			if g != null and g.get("chron") != null and not P.divine and rng.randf() < g.chron.talk_chance():
				var rl: String = g.chron.greet_line(int(M.n) > 0)
				if rl != "": parts.append(rl)
		if has.call("howareyou"):
			var mood: float = float(M.mo) + (P.tr.optimism - 0.5) * 0.6 + (rng.randf() - 0.5) * 0.5
			add.call("hay.good" if mood >= -0.1 else "hay.bad", {}, 1.0)
			if rng.randf() < 0.55: ask = "how"
		# romance (the ceremony itself comes with the People page)
		if has.call("propose"):
			if not canRom: add.call("fl.no", {}, -2.0)
			elif P.taken: add.call("fl.taken", {}, -1.0)
			elif S5.get("wed") != null and S5.wed != P.key: add.call("fl.cheat", {}, -4.0)
			elif M.st in ["engaged", "married"]: parts.append(x("We're already married, silly!" if M.st == "married" else "We're already engaged! Now we just need the wedding.", c))
			elif M.st != "dating": add.call("pro.not", {}, -1.0)
			elif P.divine and int(S5.star) <= 0: add.call("pro.nostar")
			elif not P.divine and int(S5.rings) <= 0: add.call("pro.noring")
			elif float(M.a) < (85.0 if P.divine else 75.0) or float(M.r) < (80.0 if P.divine else 70.0): add.call("pro.soon")
			else:
				add.call("pro.yes", {}, 5.0, 5.0); M.st = "engaged"; c.eng = true
				if P.divine: S5.star = int(S5.star) - 1
				else: S5.rings = int(S5.rings) - 1
		elif has.call("wedding"):
			if M.st == "engaged": parts.append(x("{Today? Yes! Let's do it now!|Now? Oh, my heart. Yes!}", c)); c.wedNow = true
			else: parts.append(x("We're already married, my love." if M.st == "married" else "A wedding? We're not even engaged!", c))
		elif has.call("askdate"):
			if not canRom: add.call("fl.no")
			elif P.taken: add.call("fl.taken", {}, -1.0)
			elif lover: add.call("date.already", {}, 1.0, 1.0)
			elif S5.get("wed") != null or S5.r.values().any(func(v): return v.st in ["dating", "engaged"]): add.call("fl.cheat", {}, -3.0)
			elif float(M.a) >= (70.0 if P.divine else 55.0) - P.tr.romantic * 10 and float(M.r) >= (50.0 if P.divine else 35.0) - P.tr.romantic * 10: add.call("date.yes", {}, 4.0, 6.0); M.st = "dating"
			else: add.call("date.no", {}, -1.0); dmo -= 0.1
		elif has.call("breakup"):
			if lover:
				add.call("brk", {}, -35.0); M.st = "ex"; M.r = maxf(0.0, float(M.r) - 50.0)
				if S5.get("wed") == P.key: S5.wed = null
			else: add.call("brk.none")
		elif has.call("flirt") and not has.call("insult"):
			if not canRom: add.call("fl.no")
			elif P.taken: add.call("fl.taken", {}, -1.0)
			elif S5.get("wed") != null and S5.wed != P.key:
				add.call("fl.cheat", {}, -3.0)
				var SPM := rel(g, S5.wed); SPM.a = float(SPM.a) - 3.0
			elif _m("\\b(i love you|i adore you)\\b", R.n) != null and lover and float(M.r) >= 50: add.call("fl.love", {}, 2.0, 3.0)
			elif float(M.a) < 15: add.call("fl.no", {}, -1.0)
			elif float(M.a) < 40: add.call("fl.shy" if P.tr.shy > 0.6 else "fl.yes", {}, 1.0, 2.0 + P.tr.romantic * 3.0)
			else: add.call("fl.yes", {}, 2.0, 4.0 + P.tr.romantic * 3.0)
		# questions about them
		if has.call("askname"):
			add.call("name.again" if M.get("kn0", 0) else "name"); M.kn0 = 1
			if int(M.kn) == 0 and not c.knows and rng.randf() < 0.7: ask = "name"
		if has.call("tellname") and R.name != "" and not (qa != null and qa.t == "name"):
			var nm2: String = R.name.left(1).to_upper() + R.name.substr(1)
			c.pf.name = nm2; M.kn = 1; c.v.pname = nm2
			parts.append(x("{Nice to meet you, $pname.|$pname. I'll remember that.|$pname! {A good name.|Lovely name.}}", c)); acc.a += 2
		if has.call("askjob"): add.call("job", {}, 1.0)
		if has.call("askage"): add.call("age")
		if has.call("askhome"): add.call("home", {}, 1.0)
		if has.call("asksched"):
			var sc: String = g.people.sched(P.key) if g.people else ""
			c.v.sched = x(sc, c) if sc != "" else ""
			parts.append(x("{Me?|Right now?} $sched", c) if sc != "" else x("{I'm here most of the day.|Same as every day: working.|Where else would I be? Right here.}", c))
		if has.call("askfam"): add.call("fam.you" if M.st == "married" else ("fam.child" if P.age == "child" else ("fam." + P.fam if P.fam in ["married", "widowed"] else "fam.single")), {}, 1.0)
		if has.call("asklike"): add.call("like", {}, 1.0); M.lk.likes = 1; M.lk.food = 1
		if has.call("askdis"): add.call("dis"); M.lk.dis = 1
		if has.call("askfear") and R.feel == "":
			if float(M.a) >= 20 or P.tr.shy < 0.3: add.call("fear"); M.lk.fear = 1
			else: parts.append(x("{That's a bit personal.|Wouldn't you like to know.|Ask me when we're friends.}", c))
		if has.call("askdream"):
			if float(M.a) >= 10: add.call("dream", {}, 1.0); M.lk.dream = 1
			else: parts.append(x("{Dreams are private things.|Maybe I'll tell you one day.}", c))
		if has.call("asksecret"):
			if float(M.a) >= 45 or (P.divine and float(M.a) >= 20): add.call("secret", {}, 2.0); M.lk.secret = 1
			else: add.call("secret.no")
		if has.call("you"): add.call("you", {}, 1.0)
		# other people
		var others: Array = R.people.filter(func(q): return q.key != P.key)
		if not others.is_empty() and not has.call("tellname"):
			var o: Dictionary = others[0]; var rl := pair(P, o); var fem: bool = o.g == "f"
			c.v.merge({"other": o.name, "othjob": o.job, "them": "her" if fem else "him", "They": "She" if fem else "He",
				"ofact": p(["is " + o.job, "loves " + D.T5TOP[o.likes[0]].n, "makes a fine " + o.food + ", or so I hear", "came from " + o.from, "spends evenings " + o.hob, "has been in Aldmoor %d years" % o.years]),
				"oloc": "around town"}, true)
			add.call({"friend": "pp.friend", "rival": "pp.rival", "crush": "pp.crush"}.get(rl, "pp.neut"), {}, 1.0)
		elif _m("\\b(about me|of me|think of me|like me|do you love me)\\b", R.n) != null:
			var a2: float = M.a
			c.v.pdesc = p(["wonderful", "one of the best people I know", "a true friend"]) if a2 >= 55 else (p(["alright", "decent company", "kind enough"]) if a2 >= 20 else (p(["rude", "trouble", "not someone I trust"]) if a2 <= -15 else p(["hard to read", "new", "a bit of a mystery"])))
			add.call("pp.player")
		# topics
		var tops: Array = R.tops
		if R.like != "" or R.hate != "" or not R.did.is_empty() or R.feel != "" or R.role != "" or has.call("flirt") or has.call("askdate") or has.call("propose"): tops = []
		if ["askname", "askjob", "askage", "askhome", "asksched", "askfam", "asklike", "askdis", "askfear", "askdream", "asksecret", "you", "howareyou"].any(func(k): return I.has(k)) and not has.call("askopin") and not has.call("askabout"): tops = []
		for k in tops:
			if not k in ["aldmoor", "work", "home"]: tk = k; break
		if tk == null and not tops.is_empty(): tk = tops[0]
		if tk != null and (parts.filter(func(q): return q != "").is_empty() or has.call("askopin") or has.call("askabout") or R.q):
			var fl = D.T5FACTDIV.get(tk) if P.divine and D.T5FACTDIV.has(tk) else D.T5FACT.get(tk)
			c.v.topic = D.T5TOP[tk].n
			c.v.tfact = x(p(fl), c) if fl != null and (float(M.a) >= 0 or P.divine) else ""
			var Lk: bool = tk in P.likes; var Dk: bool = tk in P.dis
			add.call("op.like" if Lk else ("op.dis" if Dk else "op.neut"), {}, 2.0 if Lk else (-0.5 if Dk else 0.5))
			M.top[tk] = int(M.top.get(tk, 0)) + 1; M.lt = tk
			if Lk: M.lk["l_" + tk] = 1
			if Dk: M.lk["d_" + tk] = 1
		elif (has.call("askabout") or has.call("askopin")) and parts.is_empty() and R.echo != "" and not has.call("time") and not has.call("weather"):
			c.v.echo = R.echo; add.call("about.none")
		if has.call("askrumor"): c.v.gossip = x(gossip(g, P, M), c); add.call("rumor", {}, 1.0)
		if has.call("askhelp"):
			if M.get("want") == null and not lover and rng.randf() < 0.85:
				M.want = want_pick(g); c.v.wantn = mat_name(g, M.want)
			if M.get("want") != null: add.call("want.still" if M.get("wantAsked", 0) else "want.ask", {}, 1.0)
			else: add.call("want.none", {}, 1.0)
			M.wantAsked = 1
		if has.call("askadvice"):
			c.v.tip = x(p(D.T5FACT[tk]), c) if tk != null and D.T5FACT.has(tk) else tip(g)
			add.call("advice", {}, 1.0)
		if has.call("compl") and not has.call("flirt"):
			M.cmp = int(M.get("cmp", 0)) + 1
			add.call("compl.much" if M.cmp > 2 else ("compl.ok@proud" if P.tr.proud > 0.75 else "compl.ok"), {}, 0.0 if M.cmp > 2 else 2.0 + (1.0 if P.tr.proud > 0.6 else 0.0)); dmo += 0.15
		if has.call("thanks"): add.call("thanks", {}, 1.0)
		if has.call("sorry"):
			if int(M.ins) > 0 or float(M.a) < 0: add.call("sorry.ok", {}, minf(8.0, 3.0 + int(M.ins) * 2)); M.ins = max(0, int(M.ins) - 1); dmo += 0.3
			else: add.call("sorry.none")
		if has.call("joke"): add.call("joke.tell", {}, 1.0 + P.tr.humor)
		if has.call("laugh") and not has.call("joke"): add.call("laugh", {}, 1.0)
		if has.call("hug"):
			var ok: bool = float(M.a) >= 35 or lover or P.fam0
			add.call("hug.ok" if ok else "hug.no", {}, 1.0 if ok else -1.0)
		if R.feel != "":
			var f: String = R.feel
			var fk := "feel.fine"
			if _m("sad|depressed|awful|terrible", f): fk = "feel.sad"
			elif _m("happy|excited|great|good|well", f): fk = "feel.happy"
			elif f == "tired": fk = "feel.tired"
			elif f == "hungry": fk = "feel.hungry"
			elif _m("hurt|sick", f): fk = "feel.hurt"
			elif _m("scared|afraid|nervous", f): fk = "feel.scared"
			elif f == "angry": fk = "feel.angry"
			elif f == "bored": fk = "feel.bored"
			elif _m("lonely|lost", f): fk = "feel.lonely"
			add.call(fk, {}, 1.0); c.pf.feel = f
		if R.role != "" and not (qa != null and qa.t == "do"):
			c.v.role = R.role
			add.call("role.big" if _m("king|queen|god|dragon|princess|prince", R.role) else "role"); c.pf.role = R.role
		if R.like != "" and not has.call("flirt"):
			c.pf.like = R.like; c.v.plike = R.like
			var tl = null
			for k2 in D.T5TOP:
				if RX.top[k2].search(R.like) != null: tl = k2; break
			add.call("ilike.same" if tl != null and tl in P.likes else ("ilike.dis" if tl != null and tl in P.dis else "ilike.other"), {}, 3.0 if tl != null and tl in P.likes else 1.0)
		if R.hate != "" and not has.call("insult"):
			c.pf.hate = R.hate; c.v.phate = R.hate
			var th = null
			for k3 in D.T5TOP:
				if RX.top[k3].search(R.hate) != null: th = k3; break
			add.call("ihate.same" if th != null and th in P.dis else "ihate.other", {}, 2.0 if th != null and th in P.dis else 0.0)
		if not R.did.is_empty():
			c.v.didv = R.did[0]; c.v.didw = R.did[1]
			var big: bool = _m("dragon|boss|god|king|giant|titan|anelse|vaseshamel|floor (\\d\\d)", R.did[1]) != null
			var real: bool = not big or deep(g) >= 5
			add.call(("did.big" if real else "did.doubt") if big else "did.small", {}, 2.0 if big and real else 0.0)
		if R.age >= 0 and not has.call("askage"):
			var ag: int = R.age
			parts.append(x(("{%d? Just a little one, then!|%d! Still growing.}" % [ag, ag]) if ag < 13 else (("{%d! You don't look a day over sixty.|A wise elder, then.}" % ag) if ag > 70 else ("{%d. {A good age.|I remember being %d.}|%d, eh?}" % [ag, ag, ag])), c))
		if has.call("weather") and tk == null: add.call("weather")
		if has.call("time"): add.call("time")
		if has.call("askme"): ask = p(["name", "from", "do", "like", "fav"])
		if has.call("what") and parts.is_empty(): add.call("what")
		if has.call("bye"): add.call("bye@lover" if lover else "bye", {}, 1.0 if float(M.dg) < 6 else 0.0); end = true
		if has.call("agree") and parts.is_empty(): add.call("agree.r")
		if has.call("disagree") and parts.is_empty(): add.call("disagree.r")
		if parts.filter(func(q): return q != "").is_empty():
			if R.q and R.tops.is_empty() and R.echo == "": parts.append(x("{Hm, good question.|I don't know.|Who can say?|Ask the Archivist. She knows everything.}", c))
			else: c.v.echo = R.echo if R.echo != "" else "that"; add.call("unk")
	# an opener by mood, when the reply doesn't already start with a greeting
	var cold: bool = float(M.a) < -15 or float(M.mo) + dmo < -0.4
	var warm: bool = float(M.a) > 25 or float(M.mo) > 0.3
	if not has.call("greet") and not R.q and int(M.n) > 0 and not end and rng.randf() < 0.28 and not parts.is_empty() and _m("(?i)^(oh|ah|ha|hm|well|what|you|me|i |yes|no)", str(parts[0])) == null:
		parts.push_front(say(c, "o.cold" if cold else ("o.warm" if warm else "o.neut")))
	# a question back, if they are curious and it fits
	if ask == null and not end and not R.q and rng.randf() < 0.18 + P.tr.curious * 0.35 and parts.size() < 4:
		var opts: Array = []
		if not c.knows and int(M.kn) == 0: opts.append_array(["name", "name"])
		if not c.pf.has("from"): opts.append("from")
		if not c.pf.has("role"): opts.append("do")
		opts.append_array(["like", "deep", "fav", "how"])
		ask = p(opts)
	if ask != null and not end and not (ask == "name" and (int(M.kn) > 0 or c.knows)):
		var top: String = p(P.likes); c.v.atopic = D.T5TOP[top].n
		parts.append(say(c, "ask." + ask)); M.qa = {"t": ask, "top": top}
	var pp: Array = []
	for q in parts:
		var tq := tidy(str(q))
		if tq != "": pp.append(tq)
	for i in range(1, pp.size()):
		if str(pp[i - 1]).ends_with(","):
			var fw: String = RegEx.create_from_string("[ ,.!?']").sub(str(pp[i]), " ").split(" ")[0].to_lower()
			if fw in D.T5LOW: pp[i] = str(pp[i]).left(1).to_lower() + str(pp[i]).substr(1)
	var text := voice(tidy(" ".join(pp)), c)
	# never the same line twice in a row: reroll once
	var hh := h32(text)
	if hh in M.said and not _rer: return reply(g, P, raw, true)
	M.said.append(hh)
	if M.said.size() > 60: M.said.pop_front()
	M.lastSaid = text
	da = acc.a; dr = acc.r
	# how they feel about you now, with a daily limit on what talking alone can do
	if da > 0:
		var room: float = maxf(0.0, 12.0 - float(M.dg)); da = minf(da, room); M.dg = float(M.dg) + da
	M.a = clampf(float(M.a) + da, -100.0, 100.0)
	M.r = clampf(float(M.r) + (minf(dr, 8.0) if dr > 0 else dr), 0.0, 100.0)
	M.t = minf(100.0, float(M.t) + (1.0 if da > 0 else 0.0))
	M.mo = clampf(float(M.mo) + dmo, -1.0, 1.0)
	M.n = int(M.n) + 1
	if int(M.n) == 1: M.met = day
	if c.pf.has("name") and int(M.kn) == 0 and (float(M.a) >= 20 or int(M.n) >= 4): M.kn = 1
	g.life.talks = int(g.life.get("talks", 0)) + 1
	return {"text": text, "end": end, "da": da, "eng": c.get("eng", false), "wedNow": c.get("wedNow", false)}


# ---------------------------------------------------------------- gifts (t5giftValue, t5give)

static func gift_value(g, P: Dictionary, M: Dictionary, gf: Dictionary) -> Dictionary:
	var v := 0.0; var topics: Array = []
	match gf.t:
		"coins": v = minf(12.0, log(maxf(10.0, gf.n)) / log(10.0) * 2.5); topics = ["money"]
		"potion": v = 5.0
		"mat":
			var m = g.craft.MATI.get(gf.id)
			v = 3.0 + (int(m.rar) if m else 0) * 2.2
			topics = D.T5MTOP.get(m.line if m else "", [])
		"item":
			var it: Dictionary = gf.it
			v = 4.0 + int(it.get("rar", 0)) * 3.0
			topics = (["magic"] if it.get("pat", "") in Skills.MAGIC else ["weapon", "war"]) if it.cat == "atk" else (["war", "weapon"] if it.cat in ["arm", "wr"] else ["money"])
	var L: bool = topics.any(func(t): return t in P.likes)
	var Dd: bool = topics.any(func(t): return t in P.dis)
	var want: bool = gf.t == "mat" and M.get("want") != null and gf.id == M.want
	if P.tr.greedy > 0.7 and gf.t == "coins": v *= 1.5
	return {"v": v * (1.8 if L else (0.4 if Dd else 1.0)) * (2.0 if want else 1.0), "L": L, "D": Dd, "want": want}


## give them something (it leaves your pack); returns what they say, or "" if you don't have it
static func give(g, P: Dictionary, gf: Dictionary) -> String:
	setup()
	var M := rel(g, P.key); var S5 := st(g); var c := ctx(g, P, M); var pl = g.player
	if int(M.d) != int(S5.day): M.d = S5.day; M.dg = 0.0; M.dgift = 0
	match gf.t:
		"coins":
			if pl.coins < int(gf.n): return ""
			pl.coins -= int(gf.n); c.v.giftn = "%d coins" % int(gf.n)
		"potion":
			if pl.potions <= 0: return ""
			pl.potions -= 1; c.v.giftn = "a healing potion"
		"mat":
			if int(pl.mats.get(gf.id, 0)) <= 0: return ""
			pl.mats[gf.id] = int(pl.mats[gf.id]) - 1
			if pl.mats[gf.id] <= 0: pl.mats.erase(gf.id)
			c.v.giftn = mat_name(g, gf.id)
		"item":
			var i: int = pl.bag.find(gf.it)
			if i < 0: return ""
			pl.bag.remove_at(i); c.v.giftn = DB.full_name(gf.it)
	var text := ""; var da := 0.0; var dr := 0.0
	if float(M.a) < -40: text = say(c, "gift.no"); da = 2.0
	else:
		var V := gift_value(g, P, M, gf)
		var first: bool = int(M.get("dgift", 0)) <= 0
		M.dgift = int(M.get("dgift", 0)) + 1
		if V.want:
			text = say(c, "gift.want"); da = 12.0; M.want = null; M.wantAsked = 0
			var rw := roundi((60 + deep(g) * 40) * (1.0 + rng.randf() * 0.5))
			pl.coins += rw; text += " (+%d coins)" % rw
		elif not first: text = say(c, "gift.again")
		elif gf.t == "coins": text = say(c, "gift.coins")
		elif gf.t == "potion": text = say(c, "gift.potion")
		else: text = say(c, "gift.love" if V.L else ("gift.meh" if V.D else ("gift.like" if V.v >= 8 else "gift.ok")))
		if not V.want: da = roundf(minf(15.0, V.v) * (1.0 if first else 0.35))
		if V.D and not V.want: da = minf(da, 1.0)   # (what they asked for is never a poor gift)
		if M.st in ["dating", "engaged", "married"]: dr = roundf(da * 0.5)
	M.a = clampf(float(M.a) + da, -100.0, 100.0); M.r = minf(100.0, float(M.r) + dr); M.gifts = int(M.get("gifts", 0)) + 1
	g.life.gifts = int(g.life.get("gifts", 0)) + 1
	return tidy(voice(tidy(text), c))
