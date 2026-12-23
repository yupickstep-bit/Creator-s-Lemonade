class_name Skills
extends RefCounted
## Skills, EXP and levels (port of BATCH 2, v121: RSK, rSk, rXpNeed, rXpGive, rXpKill, lvStats, rSkMul, rManaCost,
## rStamCost, rChaF, graceUI) and magic that grows as you use it (#67: rMagGrow, rMagPow).
## Kills give EXP; every level gives 2 skill points; each of 12 skills goes up to 150. Smithing stays where it was
## (the save's lv.a.smith) so the Crafting Table's gates work unchanged. The old coin-bought Site of Grace attributes are
## folded in once: every point you had stays in its skill.

const RSK := {
	"vig": {"n": "Vigor", "c": "#ff6a5a", "d": "Health"},
	"mnd": {"n": "Mind", "c": "#7ab0ff", "d": "Mana regeneration"},
	"end": {"n": "Endurance", "c": "#c8e04a", "d": "Stamina"},
	"dex": {"n": "Dexterity", "c": "#ffd84a", "d": "Attack speed, quicker hands"},
	"int": {"n": "Intelligence", "c": "#9a7aff", "d": "Mana and magic damage"},
	"fth": {"n": "Faith", "c": "#fff0b0", "d": "Health regeneration, holy power"},
	"lck": {"n": "Luck", "c": "#5fd35f", "d": "Critical hits, rarer loot (a little)"},
	"str": {"n": "Strength", "c": "#ff9a3a", "d": "Weapon damage"},
	"agi": {"n": "Agility", "c": "#5ae8c8", "d": "Speed and rolling"},
	"arc": {"n": "Arcane", "c": "#ff7ad8", "d": "Spellcraft"},
	"cha": {"n": "Charisma", "c": "#ffb0c8", "d": "Prices and people"},
	"tam": {"n": "Taming", "c": "#c8a070", "d": "Beasts and mounts"},
	"smith": {"n": "Smithing", "c": "#d8a870", "d": "Crafting"},
}
const MAXSK := 150
const PTS := 2
## spell weapons use mana and grow with Intelligence; the rest use stamina and grow with Strength (PATS k: 'Magic')
const MAGIC := ["bolt", "nova", "chain", "meteor", "beam", "flask", "aura", "siphon"]


static func fx(k: String, n: int) -> String:
	match k:
		"vig": return "+%d max health" % (n * 6)
		"mnd": return "+%.1f mana per second" % (n * 0.15)
		"end": return "+%d stamina, %d%% faster stamina recovery" % [n * 2, roundi(n * 0.4)]
		"dex": return "%.1f%% faster attacks" % (n * 0.4)
		"int": return "+%d mana, +%.1f%% magic damage" % [n * 3, n * 1.2]
		"fth": return "+%.1f health per second, +%d%% holy damage" % [n * 0.1, n]
		"lck": return "+%.1f%% critical chance, +%.1f%% luck" % [n * 0.1, n * 0.2]
		"str": return "+%d%% physical damage" % n
		"agi": return "+%.1f%% move speed, %d%% longer, safer rolls" % [n * 0.25, roundi(n * 0.3)]
		"arc": return "+%d%% elemental power, spells cost %.1f%% less mana" % [n, n * 0.25]
		"cha": return "prices %.1f%% lower" % (n * 0.15)
		"tam": return "taming %d%% easier, mounts %.1f%% faster" % [roundi(n * 0.4), n * 0.2]
		"smith": return "Smithing level %d (rarer materials at the Crafting Table)" % n
	return ""


static func xp_need(L: int) -> int:
	return roundi(50.0 * pow(max(1, L), 1.55))


## this save's skills; the first time, the old Site of Grace levels and attributes fold in
static func sk(g) -> Dictionary:
	if g == null or not (g.prog is Dictionary): return {"L": 1, "xp": 0, "pts": 0, "a": {}}
	if g.prog.get("sk") is Dictionary:
		var K: Dictionary = g.prog.sk
		if not K.has("a"): K.a = {}
		return K
	var D: Dictionary = g.prog.get("lv", {"L": 1, "a": {}})
	var a := {}; var refund := 0
	for k in D.get("a", {}):
		if k == "smith": continue
		if RSK.has(k): a[k] = int(a.get(k, 0)) + int(D.a[k])
		else: refund += int(D.a[k])
	var K2 := {"L": int(D.get("L", 1)), "xp": 0, "pts": refund, "a": a}
	if D.get("a", {}).is_empty() and int(D.get("L", 1)) <= 1: Chars.start_skills(K2)   # a new character's lounge points
	g.prog.sk = K2
	g.prog.lv = {"L": K2.L, "a": {"smith": int(D.get("a", {}).get("smith", 0))}}
	return K2


static func skill(g, k: String) -> int:
	if g == null or not (g.prog is Dictionary): return 0
	if k == "smith": return int(g.prog.get("lv", {}).get("a", {}).get("smith", 0))
	if k == "tam" and g.get("spec") != null: return mini(MAXSK, int(sk(g).a.get(k, 0))) + g.spec.tame_bonus()   # the Beast Whisperer
	return mini(MAXSK, int(sk(g).a.get(k, 0)))


## spend points on a skill; returns how many went in
static func raise(g, k: String, q: int) -> int:
	var K := sk(g)
	var n := skill(g, k)
	var add: int = mini(q, mini(int(K.pts), MAXSK - n))
	if add < 1 or not RSK.has(k): return 0
	K.pts = int(K.pts) - add
	if k == "smith":
		if not g.prog.has("lv"): g.prog.lv = {"L": K.L, "a": {}}
		g.prog.lv.a.smith = n + add
	else: K.a[k] = n + add
	g.prog.lv.L = K.L
	g.player.recompute()
	return add


static func respec_cost(g) -> int:
	return roundi(200.0 * pow(int(sk(g).L), 1.4) / 10.0) * 10


## forget every skill for coins; the points come back to spend again
static func respec(g) -> bool:
	var c := respec_cost(g)
	if g.player.coins < c: return false
	g.player.coins -= c
	var K := sk(g); var back := 0
	for k in K.a: back += int(K.a[k]); K.a[k] = 0
	back += int(g.prog.get("lv", {}).get("a", {}).get("smith", 0))
	if g.prog.has("lv"): g.prog.lv.a.smith = 0
	K.pts = int(K.pts) + back
	g.player.recompute()
	return true


# ---------------------------------------------------------------- EXP

## how strong a monster is, for EXP (rMonLv)
static func mon_level(g, e) -> int:
	if e != null and e.has_meta("lv"): return int(e.get_meta("lv"))
	if g.in_wild and not g.in_cave: return Wild.level_at(g.player.x, g.player.z)
	return 1 if g.in_town else maxi(1, g.floor_n)


## EXP for one plain monster of this level
static func xp_at(lv: int) -> float:
	return 6.0 * pow(1.0 + lv, 1.25)


## EXP for a kill (rXpKill): stronger monsters give much more, bosses ten times, elders three
static func xp_for(g, e) -> float:
	var n := xp_at(mon_level(g, e))
	if e.m.get("boss", false): n *= 10.0
	if e.m.get("elder", false): n *= 3.0
	return n


## add EXP; level up as often as it fills (rXpGive). Returns the levels gained.
static func give_xp(g, n: float) -> int:
	if n <= 0.0: return 0
	if g.get("people") != null: n *= g.people.xp_mul()   # Lefisha's Favour
	if g.get("spec") != null: n *= g.spec.xp_mul()
	if g.get("powers") != null: g.powers.earn(roundi(n))   # as much again goes into the powers' purse
	var K := sk(g)
	K.xp = int(K.xp) + roundi(n)
	var up := 0
	while int(K.xp) >= xp_need(int(K.L)) and int(K.L) < 1000:
		K.xp = int(K.xp) - xp_need(int(K.L)); K.L = int(K.L) + 1; K.pts = int(K.pts) + PTS; up += 1
	if g.prog.has("lv"): g.prog.lv.L = K.L
	if up > 0:
		var p = g.player
		p.recompute()
		p.mend(p.max_hp * 0.25); p.stam = p.stam_max(); p.mana = p.mana_max()
		g.say("Level %d! +%d skill points." % [K.L, up * PTS], Color("#9aff7a"))   # where you spend them: the tip "level", and the level line over your health
		Sfx.play("stairs", -6.0, 1.5)
		g.fx_ring(Vector3(p.x, 0.05, p.z), 1.8, Color("#7de07d"))
	return up


# ---------------------------------------------------------------- what the skills do (lvStats, rSkMul)

static func stats(g, t: Dictionary) -> void:
	var s := func(k: String) -> int: return skill(g, k)
	t.hp += s.call("vig") * 6.0
	t.regen += 2.0 + s.call("fth") * 0.1
	t.cdr += s.call("dex") * 0.004
	t.crit += s.call("lck") * 0.001 - 0.05       # no critical hits until you train Luck (or gear gives them)
	t.luck += s.call("lck") * 0.002
	t.spd += s.call("agi") * 0.0025
	t.mana = 100.0 + s.call("int") * 3.0
	t.manaR = CombatFeel.num("mana.back", 4.0) + s.call("mnd") * 0.15
	t.stam = 100.0 + s.call("end") * 2.0
	t.stamR = 1.0 + s.call("end") * 0.004


static func magic(pat: String) -> bool:
	return pat in MAGIC


static func dmg_mul(g, it: Dictionary) -> float:
	if g == null or it.get("fist", false): return 1.0
	var el: Array = it.get("elems", [])
	if magic(str(it.get("pat", ""))):
		var m := (1.0 + skill(g, "int") * 0.012) * mag_pow(g)
		if "holy" in el: m *= 1.0 + skill(g, "fth") * 0.01
		if not el.is_empty(): m *= 1.0 + skill(g, "arc") * 0.01
		return m
	var m2 := 1.0 + skill(g, "str") * 0.01
	if not el.is_empty(): m2 *= 1.0 + skill(g, "arc") * 0.005
	return m2


static func mana_cost(g, pat: String) -> float:
	return max(3.0, (CombatFeel.num("mana.base", 5.0) + float(DB.PATS[pat].cd) * CombatFeel.num("mana.per_s", 12.0)) * (1.0 - skill(g, "arc") * 0.0025))


static func stam_cost(pat: String, heavy := false) -> float:
	return (5.0 + float(DB.PATS.get(pat, DB.PATS.slash).cd) * 7.0) * (2.4 if heavy else 1.0)


## prices go down with Charisma (rChaF)
static func cha_f(g) -> float:
	return (1.0 - skill(g, "cha") * 0.0015) * Chronicle.price_f(g) * Roads.thanks_f(g)   # renown (chronicle.gd); a town you kept a gate break from (roads.gd)


# ---------------------------------------------------------------- magic that grows (#67)

## magic belongs to the character (c.mp), in every world they play
static func mag_pow(_g = null) -> float:
	var mp := float(Chars.me().get("mp", 0.0))
	return 1.0 + 0.15 * sqrt(max(0.0, mp))


## every spell you cast makes your magic a little stronger; a little less each time the stronger it is
static func mag_grow(g, cost: float) -> void:
	if g == null or cost <= 0.0: return
	var c := Chars.me()
	var mp := float(c.get("mp", 0.0))
	var before := mag_pow(g)
	c.mp = mp + cost / 100.0 / (1.0 + mp / 40.0)
	Chars.dirty = true
	if floori((mag_pow(g) - 1.0) / 0.05 + 1e-6) > floori((before - 1.0) / 0.05 + 1e-6):
		g.say("Your magic grows: power ×%.2f.%s" % [mag_pow(g), " Every spell you cast makes it stronger." if before < 1.05 else ""], Color("#7ab4ff"), true)   # why, the first time
