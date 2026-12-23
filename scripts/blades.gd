extends Node
class_name Blades
## Anelse Blades (the original's fan-made gear inspired by the Stormlight Archive, told in this game's own words): 40 Fallen (kind "dead"),
## 24 Waking (kind "living"), 17 whole (kind "honor", 5 of them unique) and the Blade Above All (data/blades.json, from
## SBD_LIST). The kind keys are save data; the names are the owner's (docs/Update_Spec.md section 4).
## None fall before floor 10 of the Depths (too_early).
## The old game's words live on only as keys: spren = a mote, order = its Choir, ideal = a vow, SURGE = the ten Graces.
## - dead blades: 8 seconds to summon, a bond that grows in 5 minutes, untrained swings glance off
## - living blades: a mote that talks, remembers your fights and swears vows (+8% damage, +3 s of flight each),
##   becomes a blade, a thrown spear or a hammer, Living Wardplate, Bladewind
## - Anelse Blades: two Graces each, Riftlight that drains while foes are on you, flight, Bladewind
## - the Blade Above All: every Grace, endless light, a minute of flight
## - every blade: Soulsever (a chance to fell a non-boss outright) and paralysis; Right Alt reads its story

const K := {"dead": {"n": "Fallen Anelse Blade", "rar": 4, "x": 2.2, "sum": 8.0, "fly": 0.0, "exe": 0.02, "c": "#c8d0dc"},
	"living": {"n": "Waking Anelse Blade", "rar": 5, "x": 3.4, "sum": 0.0, "fly": 15.0, "exe": 0.03, "c": "#bfe8ff"},
	"honor": {"n": "Anelse Blade", "rar": 7, "x": 5.5, "sum": 0.0, "fly": 30.0, "exe": 0.05, "c": "#fff3a0"},
	"one": {"n": "The Blade Above All", "rar": 9, "x": 9.0, "sum": 0.0, "fly": 60.0, "exe": 0.08, "c": "#ff6af0"}}
const SURGE := {"Adhesion": ["Rootbind", "roots foes in place"], "Gravitation": ["Skyward", "+20% speed"], "Division": ["Cinderbreak", "sets foes ablaze, +15% area"],
	"Abrasion": ["Glidestep", "+25% speed"], "Progression": ["Mending", "+6 HP regen"], "Illumination": ["Glare", "dazes foes, +30% luck"],
	"Transformation": ["Stonecall", "can turn foes to stone"], "Transportation": ["Wayshift", "20% shorter cooldowns"], "Cohesion": ["Ironskin", "+40 armor"], "Tension": ["Thornweave", "+30 thorns, +15 armor"]}
const TALK := ["You're holding me a little too tight.", "Do you ever wonder what the riftstorms are thinking?", "That last one almost had you. Almost.", "I like this place. It smells like rain.",
	"Left. No, your other left.", "You fight better when you stop thinking so much.", "We should rest soon. You look terrible.", "I counted. That's more than yesterday.", "Promise me we won't run.",
	"Every time you swing me, I remember why I chose you.", "Have you eaten today? Real food, I mean.", "I'm a spear now. Then a sword. Keep up."]
const LOWHP := ["You're hurt! Drink something!", "Get back! Heal first!", "Don't you dare fall now!", "Please, a potion. Now."]
const IDEALN := ["", "First", "Second", "Third", "Fourth", "Fifth"]
const NEXT := ["", "", "slay 100 foes together", "slay a Titan or 3 bosses", "slay 1,000 foes", "slay a Leviathan or 2 Titans"]

static var D := {}
static var LIST: Array = []

var g
var sum := 0.0                  # summoning: seconds left
var last := -1                  # the blade you held last
var light := 100.0              # an Anelse Blade's Riftlight
var talk_t := 45.0
var warn_t := 0.0
var lore_it := {}               # the blade whose story is open
var _art_tex: Texture2D
var _art_id := ""


static func load_data() -> void:
	if not LIST.is_empty(): return
	var f := FileAccess.open("res://data/blades.json", FileAccess.READ)
	LIST = JSON.parse_string(f.get_as_text()) if f else []
	for d in LIST: D[d.id] = d


func _ready() -> void: load_data()


# ---------------------------------------------------------------- making and finding them

func best() -> float:
	var b := 20.0; var p = g.player
	for it in p.hot + p.bag:
		if it is Dictionary and it.get("cat", "") == "atk" and not it.has("sb") and int(it.get("rar", 0)) < 8: b = maxf(b, float(it.get("dmg", 0.0)))
	return b


func make(id: String) -> Dictionary:
	load_data()
	var d: Dictionary = D.get(id, D.d0); var k: Dictionary = K[d.k]
	var lv: int = Wild.level_at(g.player.x, g.player.z) if g.in_wild and not g.in_cave else maxi(1, g.floor_n)
	var base: Dictionary = DB.WEAPONS[0]
	for w in DB.WEAPONS:
		if w.pat == "slash" and int(w.rar) >= 4: base = w; break
	var it: Dictionary = DB.make_weapon(base, lv, int(k.rar))
	var bd := 46.0 * (1.0 + (maxi(1, lv) - 1) * 0.12) * (1.0 + int(k.rar) * 0.35)
	it.dmg = roundf(maxf(bd, best()) * float(k.x) * float(d.get("mult", 1.0)))
	it.pat = "slash"; it.traits = ["big"]; it.ench = []; it.mod = ""
	it.elems = [] if d.k == "dead" else (["holy", "shock"] if d.k == "one" else ["holy"])
	it.rar = mini(int(k.rar), DB.RN.size() - 1); it.name = d.name; it.sb = id; it.lock = d.k in ["honor", "one"]
	it.desc = desc(it)
	return it


static func desc(it: Dictionary) -> String:
	load_data()
	return "%s. Right Alt (holding it) reads its story." % K[D.get(it.get("sb", ""), D.d0).k].n


func found() -> Array:
	if not g.prog.has("sbf") or not (g.prog.sbf is Array): g.prog.sbf = []
	return g.prog.sbf


## a blade of a kind falls (sbDrop): one you haven't found yet if there is one; Anelse Blades and the Blade Above
## All only once each
func drop(kind: String, x: float, z: float):
	load_data()
	var pool: Array = LIST.filter(func(q): return q.k == kind and not q.get("uniq", false))
	var f := found(); var nf: Array = pool.filter(func(q): return not q.id in f)
	if not nf.is_empty(): pool = nf
	elif kind in ["honor", "one"]: return null
	if pool.is_empty(): return null
	var d: Dictionary = pool.pick_random(); var it := make(d.id)
	g.add_pickup("item", x, z, {"it": it})
	if not d.id in f: f.append(d.id)
	g.shake(0.4); Sfx.play("stairs")
	g.say("%s! You found %s. Hold it and press Right Alt to read its story." % ["THE BLADE ABOVE ALL OATHS" if kind == "one" else ("An Anelse Blade" if kind == "honor" else "A " + K[kind].n), d.name], Color(K[kind].c))
	g.quests.jr_add("blades")
	return it


func all_honor() -> bool:
	var f := found()
	return LIST.filter(func(q): return q.k == "honor" and not q.get("uniq", false)).all(func(q): return q.id in f)


## no blade falls anywhere until you have reached this floor of the Depths, and none on the floors above it (owner)
func too_early() -> bool:
	return (g.floor_n if g.in_depths() else g.best_floor) < int(DB.mt("blade_floor", 10))


## (sbDeath) bosses in the Depths, in caves and out in the far wilds; the dragons and the Leviathans
func on_kill(e) -> void:
	var w = main()
	if w != null: _remember(w, e)
	if e.minion or e.ai == "spawner" or e.has_meta("cocoon"): return
	if w != null and D[w.sb].k == "honor": light = minf(100.0, light + 6.0)
	if too_early(): return
	var r := randf(); var boss: bool = e.m.get("boss", false) or e.has_meta("titan")
	if g.in_wild and not g.in_cave:
		var ld := Wild.land_at(e.x, e.z)
		if ld == "wyrm":
			var wage: int = int(e.m.get("wage", -1)) if e.m.has("wyrm") else -1
			var ch: float = [0.0025, 0.008, 0.03][clampi(wage, 0, 2)] if wage >= 0 else 0.001
			if r < ch * (1.0 + float(g.player.st.get("luck", 0.0)) * 0.5):
				var it = drop("honor", e.x, e.z)
				if it == null and wage == 2 and randf() < 0.25 and all_honor() and not "one" in found(): drop("one", e.x, e.z)
			return
		if ld == "shattered":
			var lord: bool = e.has_meta("void") and "Lord" in str(e.m.name)
			if (e.has_meta("levi") or lord) and all_honor() and not "one" in found(): drop("one", e.x, e.z)
			return
		if boss:
			var far: bool = Vector2(e.x - Wild.WC, e.z - Wild.WC).length() > Wild.WSIZE * 0.2
			if r < (0.2 if e.has_meta("titan") else 0.12): drop("living" if far else "dead", e.x, e.z)
		return
	if g.in_cave:
		if (boss and r < 0.1) or (e.m.get("elder", false) and r < 0.015): drop("dead", e.x, e.z)
		return
	if not g.in_town and boss and r < 0.12: drop("dead", e.x, e.z)


func on_chest(x: float, z: float) -> void:
	if g.in_town or too_early(): return
	if randf() < (0.03 if g.in_cave else (0.0 if g.in_wild else 0.02)): drop("dead", x, z + 0.6)


# ---------------------------------------------------------------- holding one

func main():
	var p = g.player
	var w = p.weapons[p.cur] if p.cur < p.weapons.size() else null
	if w is Dictionary and w.has("sb") and D.has(w.sb): return w
	for x in p.weapons:
		if x is Dictionary and x.has("sb") and D.has(x.sb): return x
	return null


func kind() -> String:
	var w = main()
	return D[w.sb].k if w != null else ""


func surges() -> Array:
	var w = main()
	if w == null: return []
	var d: Dictionary = D[w.sb]
	if d.k == "one": return SURGE.keys()
	if d.k == "honor" and light > 0.0: return d.s
	return []


func fly() -> float:
	var w = main()
	if w == null: return 0.0
	var d: Dictionary = D[w.sb]
	return float(K[d.k].fly) + (3.0 * (int(w.get("ideal", 1)) - 1) if d.k == "living" else 0.0)


func summoning() -> bool: return sum > 0.0


## the Graces and Living Wardplate (sbStats)
func stats(t: Dictionary) -> void:
	var w = main()
	if w == null: return
	var d: Dictionary = D[w.sb]
	if d.k == "living" and (int(Skills.sk(g).L) >= 15 or int(w.get("ideal", 1)) >= 4): t.def += 25.0; t.hp += 30.0
	var SG := surges()
	if SG.is_empty(): return
	if d.k in ["honor", "one"]: t.regen += 4.0
	if "Gravitation" in SG: t.spd += 0.2
	if "Abrasion" in SG: t.spd += 0.25
	if "Progression" in SG: t.regen += 6.0
	if "Illumination" in SG: t.luck += 0.3
	if "Transportation" in SG: t.cdr += 0.2
	if "Cohesion" in SG: t.def += 40.0
	if "Tension" in SG: t.thorns += 30.0; t.def += 15.0
	if "Division" in SG: t.area += 0.15


## damage: untrained dead blades glance off; bonded ones hit harder; vows; a dormant blade (sbMul)
func mul(it: Dictionary) -> float:
	var d = D.get(it.get("sb", ""))
	if d == null: return 1.0
	var m := worth(it)
	if d.k == "dead":
		it.trn = int(it.get("trn", 0)) + 1
		if int(it.trn) < 300 and randf() < 0.25: m *= 0.5
	return m
## ... leaving out the luck of one blow (Powers.base asks what your blows are worth)
func worth(it: Dictionary) -> float:
	var d = D.get(it.get("sb", ""))
	if d == null: return 1.0
	if d.k == "dead" and float(it.get("bond", 0.0)) >= 300.0: return 1.1
	if d.k == "living": return (0.25 if float(it.get("dormT", 0.0)) > 0.0 else 1.0) * (1.0 + 0.08 * (int(it.get("ideal", 1)) - 1))
	return 1.0


## Soulsever, paralysis and the Graces on a hit (sbHit)
func on_hit(e, dmg: float, it: Dictionary) -> void:
	var d = D.get(it.get("sb", ""))
	if d == null or e.hp <= 0.0: return
	if not e.m.get("boss", false) and e.ai != "spawner" and not e.has_meta("cocoon"):
		if randf() < float(K[d.k].exe):
			e.hp = 0.0; g.pop_text(e, "SOULSEVERED", Color("#e8f4ff")); g.life.soulsever = int(g.life.get("soulsever", 0)) + 1; return
		if randf() < 0.1: e.stunT = maxf(e.stunT, 1.5); g.pop_text(e, "paralyzed", Color("#bfe8ff"))
	if it != main(): return
	var SG := surges()
	if SG.is_empty(): return
	if "Adhesion" in SG and randf() < 0.25: e.stunT = maxf(e.stunT, 1.2)
	if "Division" in SG: e.burn = 3.0; e.bd = maxf(e.bd, dmg * 0.35)
	if "Illumination" in SG and randf() < 0.2: e.slow = maxf(e.slow, 2.0)
	if "Transformation" in SG and randf() < 0.05: e.stunT = maxf(e.stunT, 4.0); g.pop_text(e, "turned to stone", Color("#b8b4aa"))


## a swing: a living blade picks its form; living and Anelse blades send the swipe flying (Bladewind)
func on_swing(it: Dictionary, d: float) -> void:
	var k = D.get(it.get("sb", ""))
	if k == null: return
	if k.k == "living":
		var p = g.player; var e = g.nearest(p.x, p.z, 14.0, [], false)
		var f := "slash" if e == null else ("spear" if Vector2(e.x - p.x, e.z - p.z).length() > 4.5 else ("hammer" if e.m.get("boss", false) else "slash"))
		if f != it.get("form", "slash"):
			it.form = f; g.say("%s becomes a %s." % [k.spren, {"spear": "spear", "hammer": "hammer"}.get(f, "blade")], Color("#bfe8ff"))
		if f == "spear": g._shot(it, 0.0, 22.0, 3, 0.5, 0.25, d, {})
	if k.k != "dead": g._shot(it, 0.0, 20.0, 99, 0.3, 0.45, d * 0.8, {"wave": true})


func pattern(it: Dictionary) -> String:
	return "hammer" if it.get("form", "") == "hammer" else "slash"


## a living blade remembers what you did together and swears vows (sprenMem)
func _remember(w: Dictionary, e) -> void:
	if D[w.sb].k != "living": return
	if not w.has("mem") or not (w.mem is Dictionary): w.mem = {"k": 0, "t": [], "lv": 0, "b": 0, "f": 0}
	var M: Dictionary = w.mem
	M.k = int(M.k) + 1
	if e.has_meta("titan") and not e.minion and not e.m.name in M.t: M.t.append(e.m.name)
	if e.has_meta("levi"): M.lv = int(M.lv) + 1
	if e.m.get("boss", false): M.b = int(M.b) + 1
	var I: int = int(w.get("ideal", 1))
	var need := [false, false, int(M.k) >= 100, M.t.size() >= 1 or int(M.b) >= 3, int(M.k) >= 1000, int(M.lv) >= 1 or M.t.size() >= 2]
	if I < 5 and need[I + 1]:
		w.ideal = I + 1
		Sfx.play("stairs")
		g.say("%s glows brighter than you have ever seen. You swear the %s Vow: +8%% damage%s, and 3 more seconds of flight." % [D[w.sb].spren, IDEALN[w.ideal], ", Living Wardplate at any level" if int(w.ideal) >= 4 else ""], Color("#bfe8ff"))


func line(w: Dictionary) -> String:
	var d: Dictionary = D[w.sb]; var M: Dictionary = w.get("mem", {"k": 0, "t": [], "f": 0, "lv": 0})
	var L: Array = TALK.duplicate()
	if d.has("pers") and d.pers is Array: L += d.pers
	if not (M.get("t", []) as Array).is_empty(): L.append("Remember when we brought down %s? I still dream about it." % (M.t as Array).pick_random())
	if int(M.get("k", 0)) >= 50: L.append("%d foes, and I remember every one." % int(M.k))
	if int(M.get("lv", 0)) > 0: L.append("A Leviathan. We killed a Leviathan. Say it out loud, it sounds even better.")
	if int(w.get("ideal", 1)) >= 3: L.append("The %s Vow. Do you feel how much stronger we are?" % IDEALN[int(w.get("ideal", 1))])
	return str(L.pick_random())


func tick(dt: float) -> void:
	var w = main()
	if w == null: last = -1; return
	var d: Dictionary = D[w.sb]; var k: Dictionary = K[d.k]
	var id: int = hash(str(w.get("name", "")) + str(w.get("dmg", 0)))
	if id != last:
		last = id
		sum = (float(k.sum) / 2.0 if float(w.get("bond", 0.0)) >= 300.0 else float(k.sum)) if float(k.sum) > 0.0 else 0.0
		if sum > 0.0: g.say("You call %s. It takes its time." % w.name, Color("#c8d0dc"))
		elif d.k == "living": g.say("%s: \"I'm here.\"" % d.spren, Color("#bfe8ff"))
		else: g.say("%s is in your hand." % w.name, Color(k.c))
	if sum > 0.0:
		var a := ceili(sum); sum -= dt; var b := ceili(maxf(0.0, sum))
		if b != a: g.say(("Summoning %s... %d" % [w.name, b]) if b > 0 else ("%s falls into your hand." % w.name), Color("#c8d0dc"))
	if float(w.get("dormT", 0.0)) > 0.0:
		w.dormT = float(w.dormT) - dt
		if float(w.dormT) <= 0.0: w.dormT = 0.0; g.say("%s: \"...All right. I'm back. Don't make me regret it.\"" % d.spren, Color("#bfe8ff"))
	if d.k == "dead":
		var b0: float = float(w.get("bond", 0.0)); w.bond = b0 + dt
		if b0 < 300.0 and float(w.bond) >= 300.0: g.say("The %s in %s's pommel begins to glow. The bond is complete." % [d.gem, w.name], Color("#ffd860")); Sfx.play("stairs")
	if d.k == "living" and float(w.get("dormT", 0.0)) <= 0.0:
		talk_t -= dt; warn_t -= dt
		if g.player.hp < g.player.max_hp * 0.3 and warn_t <= 0.0: warn_t = 25.0; g.say("%s: \"%s\"" % [d.spren, LOWHP.pick_random()], Color("#bfe8ff"))
		elif talk_t <= 0.0: talk_t = 70.0 + randf() * 60.0; g.say("%s: \"%s\"" % [d.spren, line(w)], Color("#bfe8ff"))
	if d.k == "honor":
		var busy: bool = g.enemies.any(func(e): return e.aggro and e.hp > 0.0 and not e.dormant and Vector2(e.x - g.player.x, e.z - g.player.z).length() < 15.0)
		if busy:
			var s0 := light; light = maxf(0.0, light - dt * 1.6)
			if s0 > 0.0 and light <= 0.0: g.say("Your Riftlight is gone. The Graces fade until you kill something or drink a potion.", Color("#fff3a0")); g.player.recompute()


func on_potion() -> void: light = 100.0


func hud_txt() -> String:
	var w = main()
	if w == null: return ""
	var d: Dictionary = D[w.sb]
	return "%s%s%s%s" % [w.name, (" · summoning %d" % ceili(sum)) if sum > 0.0 else "", (" · Light %d" % roundi(light)) if d.k == "honor" else "", " · dormant" if float(w.get("dormT", 0.0)) > 0.0 else ""]


# ---------------------------------------------------------------- its picture and its story (sbArt, sbLoreOpen)

static func art(id: String) -> Image:
	load_data()
	var d: Dictionary = D.get(id, D.get("d0", {}))
	var rng := RandomNumberGenerator.new(); rng.seed = hash("sb" + id)
	var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var setp := func(x: int, y: int, c: String, soft := false) -> void:
		if x >= 0 and y >= 0 and x < 16 and y < 16 and (not soft or im.get_pixel(x, y).a == 0.0): im.set_pixel(x, y, Color(c))
	var pal: Array
	match d.k:
		"dead": pal = [["#c4ccd4", "#8a929c", "#5a626c", "#22282e"], ["#bcc0cc", "#7f8698", "#4f5566", "#1e222c"], ["#ccc4b8", "#968c80", "#625a50", "#2a241e"], ["#b8c4bc", "#808e86", "#50605a", "#202824"], ["#d0d0d4", "#9a9aa2", "#66666e", "#26262c"]][int(d.get("hue", 0)) % 5]
		"living": pal = ["#ffffff", "#e4f6ff", d.gc, "#2a3a5a"]
		"honor": pal = ["#fffbe8", "#f4e09a", "#c8a040", "#4a3410"]
		_: pal = ["#ffffff", "#ffe4ff", "#a8f4ff", "#40205a"]
	var wide: int = (2 if rng.randf() < 0.5 else 3) if d.k == "dead" else 3
	var fins := rng.randf() < 0.55
	for x in range(5, 15):
		var w: int = 1 if x >= 14 else (mini(2, wide) if x >= 13 else wide)
		for k in w: setp.call(x, 15 - x + k, pal[0] if k == 0 else (pal[2] if k == w - 1 and w > 2 else pal[1]))
		setp.call(x, 14 - x, pal[3], true); setp.call(x, 15 - x + w, pal[3], true)
		if d.k != "dead" and w >= 3: setp.call(x, 16 - x, "#fff4b0" if d.k == "honor" else (["#ff9af0", "#9af0ff", "#fff09a"][x % 3] if d.k == "one" else d.gc))
		if fins and x >= 6 and x <= 12 and x % 3 == 0: setp.call(x, 15 - x + w, pal[2]); setp.call(x + 1, 15 - x + w, pal[3], true)
	var gc: String = ("#4a4440" if rng.randf() < 0.5 else "#7a5a30") if d.k == "dead" else {"living": "#d8e4f0", "honor": "#f0c850"}.get(d.k, "#ffffff")
	var gl := 2 + rng.randi() % 2
	for j in range(-gl, gl + 1): setp.call(4 + j, 11 + j, Color(gc).darkened(0.4).to_html(false) if absi(j) == gl else gc)
	setp.call(3, 12, "#4a2e1a"); setp.call(2, 13, "#5a3a20"); setp.call(1, 14, d.gc); setp.call(0, 15, Color(d.gc).darkened(0.4).to_html(false))
	return im


func open_lore(it: Dictionary) -> void:
	lore_it = it
	g.stations.open("blade")


func draw(s0, R: Rect2, x: float, y: float) -> void:
	var it: Dictionary = lore_it
	if it.is_empty() or not D.has(it.get("sb", "")):
		s0._txt(Vector2(x, y), "Anelse Blades", 24, Color("#fff3a0"))
		s0._txt(Vector2(x, y + 30), "Found: %d of %d. Hold one and press Right Alt to read its story." % [found().size(), LIST.size()], 14, Color("#a8a2b4"))
		var i := 0
		for d in LIST:
			var got: bool = d.id in found()
			s0._txt(Vector2(x + (i % 4) * (R.size.x - 48.0) / 4.0, y + 60 + (i / 4) * 18), d.name if got else "???", 12, Color(K[d.k].c) if got else Color("#5a5468")); i += 1
		return
	var d: Dictionary = D[it.sb]; var k: Dictionary = K[d.k]
	if _art_id != str(it.sb):   # kept, so it lives until it is drawn: the art pack's blade (Batch 5), else the pixel art
		_art_id = str(it.sb)
		var pk := ItemArt.icon(it, true)
		_art_tex = pk if pk != null else ImageTexture.create_from_image(art(it.sb))
	var tex: Texture2D = _art_tex
	s0.draw_texture_rect(ItemArt.soft(tex), Rect2(x, y - 10, 96, 96), false)
	s0._txt(Vector2(x + 110, y + 10), d.name, 24, Color(k.c))
	s0._txt(Vector2(x + 110, y + 34), "%s · %s%s" % [k.n, DB.RN[mini(int(it.rar), DB.RN.size() - 1)], (" · a mote of the " + d.order) if d.k == "living" else ((" · " + d.order) if d.k == "honor" else "")], 14, Color("#bfae94"))
	s0._txt(Vector2(x + 110, y + 54), "%s damage in this world" % str(roundi(float(it.dmg))), 14, Color("#bfae94"))
	y += 100
	y = s0._wrap(Vector2(x, y), str(d.lore), 14, Color("#efe6d6"), R.size.x - 60) + 8
	for row in d.card:
		s0._txt(Vector2(x, y + 14), str(row[0]), 13, Color("#bfae94")); s0._txt(Vector2(x + 300, y + 14), str(roundi(row[1])) if row[1] is float else str(row[1]), 13, Color("#efe6d6")); y += 18
	y += 8
	var rows: Array = []
	match d.k:
		"dead": rows = ["Comes to your hand in about %d s" % (4 if float(it.get("bond", 0.0)) >= 300.0 else 8), "Bond: " + ("complete (+10% damage)" if float(it.get("bond", 0.0)) >= 300.0 else "%d%%" % floori(float(it.get("bond", 0.0)) / 3.0)), "Training: " + ("trained" if int(it.get("trn", 0)) >= 300 else "%d%% (untrained swings sometimes glance off)" % floori(int(it.get("trn", 0)) / 3.0)), "No flight. Cuts only what it reaches."]
		"living": rows = ["Mote: %s, of the %s" % [d.spren, d.order], "Vows sworn: %d of 5%s" % [int(it.get("ideal", 1)), (" · next Vow: " + NEXT[int(it.get("ideal", 1)) + 1]) if int(it.get("ideal", 1)) < 5 else ""], "Morphs between blade, spear and hammer · Bladewind · Living Wardplate from level 15", "Flight: %d s (hold {key:jump})" % roundi(fly() if it == main() else 15.0)]
		"honor": rows = ["Graces: " + ", ".join((d.s as Array).map(func(q): return "%s (%s)" % SURGE[q])), "Riftlight drains while foes are on you; kills refill it, potions fill it", "Flight: 30 s · Bladewind"]
		_: rows = ["All ten Graces, endless Riftlight", "Flight: 60 s · Bladewind"]
	rows.append("Soulsever: %d%% chance to fell a non-boss foe outright, 10%% to paralyze" % roundi(float(k.exe) * 100.0))
	for r in rows: s0._txt(Vector2(x, y + 14), "• " + r, 13, Color("#8fe08f")); y += 18
	s0._txt(Vector2(x, y + 24), "Fan-made gear inspired by Brandon Sanderson's Stormlight Archive; the stats and stories are made up for this game.", 11, Color("#8a7a66"))


## Right Alt: the story of the blade you hold, or the one you point at in your pack, or the list (sbLoreKey)
func _input(e: InputEvent) -> void:
	if g == null or g.in_title or g.dying >= 0.0: return
	if not (e is InputEventKey) or not e.pressed or e.echo or e.physical_keycode != KEY_ALT or e.location != KEY_LOCATION_RIGHT: return
	get_viewport().set_input_as_handled()
	if g.stations.visible and g.stations.mode == "blade": g.stations.close(); return
	var it = null
	if g.inv.visible and g.inv.hover is Dictionary and not g.inv.hover.is_empty():
		var h: Dictionary = g.inv.hover
		var L = g.player.bag if h.get("src", "") == "bag" else (g.player.hot if h.get("src", "") == "hot" else [])
		if L is Array and int(h.get("i", -1)) >= 0 and int(h.get("i", -1)) < L.size(): it = L[int(h.i)]
		g.inv.close()
	if it == null or not (it is Dictionary) or not it.has("sb"): it = main()
	open_lore(it if it != null else {})
