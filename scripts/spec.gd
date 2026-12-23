extends Node
class_name Spec
## Part 48: the 13 specialization traditions (port of the original's v127 stage B: RSPEC, RSPN, RSPDISC, RSPQ, RSPMIL,
## rspXP, rspPas, rspFistTick, rspKill, rspCast/rspDo, rspTick, rspCheck, rspNpc*, rspTalk, rspStart, rspStepDone,
## the Oath, the skill bar and the Skills tab).
##   Nine traditions are secret: each is found by living a certain way (fighting with bare hands, killing unseen,
##   reading old writings...), then a stranger comes to find you and a questline with its own people begins. Four are
##   open from the start, with milestones instead. Each has its own mastery level (to 40) and XP, branches of skills,
##   passives that always work and active skills: four can be equipped (F5-F8; F9 opens the Skills page).
##   Magic and your character level are separate and unchanged.

const MAXL := 40
static var D := {}          # RSPEC, RSPN, RSPQ, RSPMIL
static var SK := {}         # skill id -> {id, n, br, ty, lv, pre, parts, cd, st, d, q, sp}
static var KS: Array = []   # the 13 tradition ids, in order

var g
var pas = null              # passive totals, rebuilt when you learn something
var buf: Array = []         # temporary buffs: {k, v, t}
var cd := {}                # skill id -> seconds
var acts: Array = []        # delayed effects: {t, f}
var clock := 0.0
var chk := 0.0
var veil := 0.0
var aura = null
var ct = null               # a counter stance
var combo := {"n": 0, "t": -9.0}
var npcs := {}              # person id -> {node, x, z, town}
var spots := {}
var intro_t := 0.0
var duel = null
var dist = null
var land_t := 0.0
var oath_msg := 0.0
var sel := ""               # the tradition picked on the Skills page
var pick := ""              # the skill picked on the Skills page
var _pl := -1               # places counted last time
var _wr := -1               # writings counted last time
var _told := false


static func load_data() -> void:
	if not D.is_empty(): return
	var f := FileAccess.open("res://data/spec.json", FileAccess.READ)
	D = JSON.parse_string(f.get_as_text())
	KS = D.RSPEC.keys()
	for k in KS:
		for s in D.RSPEC[k].sk:
			var o := {"id": s[0], "n": s[1], "br": s[2], "ty": s[3], "lv": int(s[4]), "pre": (str(s[5]).split(",", false) as Array), "d": s[7], "sp": k}
			if s.size() > 8: o.q = s[8]
			var P := parse(str(s[6])); o.parts = P.parts; o.cd = P.cd; o.st = P.st
			SK[o.id] = o


## 'strike:m=2.2,r=2.8|cd=4,st=12' -> parts and costs (rspParse)
static func parse(fx: String) -> Dictionary:
	var R := {"parts": [], "cd": 0.0, "st": 0.0}
	for part in fx.split("|"):
		if part.begins_with("cd=") or part.begins_with("st="):
			for kv in part.split(","):
				var a := kv.split("="); R[a[0]] = float(a[1])
			continue
		var i := part.find(":")
		var p := {"k": part if i < 0 else part.substr(0, i)}
		if part == "": continue
		for kv in ([] if i < 0 else part.substr(i + 1).split(",")):
			var a: PackedStringArray = str(kv).split("=")
			if a.size() < 2: continue
			if a[0] == "k": p.stat = a[1]
			else:
				var v: String = ("0" + a[1]) if a[1].begins_with(".") else (("-0" + a[1].substr(1)) if a[1].begins_with("-.") else a[1])
				p[a[0]] = float(v) if v.is_valid_float() else a[1]
		R.parts.append(p)
	return R


func _ready() -> void: load_data()


# ---------------------------------------------------------------- state

func S() -> Dictionary:
	if not (g.prog.get("spec") is Dictionary): g.prog.spec = {}
	var o: Dictionary = g.prog.spec
	for k in ["x", "d", "l", "q", "c", "m", "lands", "met"]:
		if not (o.get(k) is Dictionary): o[k] = {}
	if not (o.get("eq") is Array) or o.eq.size() != 4: o.eq = [null, null, null, null]
	if not o.has("oath"): o.oath = 0
	return o


func has_sp(k: String) -> bool: return D.RSPEC.has(k) and (not D.RSPEC[k].get("secret", 0) or S().d.has(k))
func lv(k: String) -> int:
	var x = S().x.get(k)
	return int(x.L) if x is Dictionary else (1 if has_sp(k) else 0)
static func need(L: int) -> int: return roundi(80.0 * pow(maxf(1.0, L), 1.5))
func C(k: String) -> float: return float(S().c.get(k, 0.0))


func add(k: String, n := 1.0) -> void:
	if g.myth and g.myth.creative(): return
	var c: Dictionary = S().c
	c[k] = float(c.get(k, 0.0)) + n
	if g.in_wild and not g.in_cave:
		var L := Wild.land_at(g.player.x, g.player.z)
		if L != "": c[k + "@" + L] = float(c.get(k + "@" + L, 0.0)) + n


const FACT := ["writ", "places", "inside", "puz", "leg", "godlore", "beasts", "level", "age", "graves", "forge"]
func F(k: String) -> float:
	if k == "lands": return float(S().lands.size())
	if k == "forge": return float((g.prog.get("forgeJ", {}) as Dictionary).size())
	var v = g.story.F(k) if g.story else null
	return float(v) if v != null else 0.0


func val(k: String, land = null) -> float:
	if k in FACT or k == "lands": return F(k)
	return C(k + "@" + str(land) if land != null and str(land) != "" else k)


## mastery XP (rspXP)
func xp(k: String, n: float, quiet := false) -> void:
	if n <= 0.0 or not has_sp(k) or (g.myth and g.myth.creative()): return
	var st := S()
	if not (st.x.get(k) is Dictionary): st.x[k] = {"xp": 0.0, "L": 1}
	var x: Dictionary = st.x[k]
	if int(x.L) >= MAXL: return
	x.xp = float(x.xp) + n
	var up := 0
	while int(x.L) < MAXL and float(x.xp) >= need(int(x.L)):
		x.xp = float(x.xp) - need(int(x.L)); x.L = int(x.L) + 1; up += 1
	if up > 0 and not quiet:
		var A: Dictionary = D.RSPEC[k]
		var now: Array = SK.values().filter(func(s): return s.sp == k and s.lv == int(x.L)).map(func(s): return s.n)
		g.say("%s %s: level %d.%s" % [A.ic, A.xpn, int(x.L), " New to learn: %s ({key:skills})" % ", ".join(now) if not now.is_empty() else ""], Color(A.c), true)   # in the side feed: the first step outside put four lines across the view
		Sfx.play("level", -8.0)


# ---------------------------------------------------------------- passives and buffs (rspPasCalc, rspPas, the stats hook)

func _pas_calc() -> Dictionary:
	var R := {}
	for id in S().l:
		var s = SK.get(id)
		if s == null or s.ty != "p": continue
		for p in s.parts:
			if p.k == "p" and p.has("stat"): R[p.stat] = float(R.get(p.stat, 0.0)) + float(p.get("v", 0.0))
	pas = R
	return R


func P(k: String) -> float:
	var R: Dictionary = pas if pas != null else _pas_calc()
	var v: float = float(R.get(k, 0.0))
	for b in buf: if b.k == k: v += float(b.v)
	return v


func fist_on() -> bool:
	var w = g.player.weapons
	return w.size() == 1 and w[0].get("fist", false)
func dual() -> bool: return g.player.weapons.size() >= 2


func heavy_armor() -> int:
	var n := 0
	var re := RegEx.create_from_string("(?i)plate|heavy|full|gothic|great|sabaton|tower|breast")
	for it in g.player.gear_list():
		if it is Dictionary and it.get("cat", "") == "arm" and re.search(str(it.get("name", ""))) != null: n += 1
	return n


func stats(t: Dictionary) -> void:
	t.dmg += P("dmg") + (P("dual") if dual() else 0.0)
	t.crit += P("crit"); t.regen += P("regen"); t.cdr += P("cdr"); t.luck += P("luck"); t.gold += P("gold")
	t.spd += P("spd") + P("mspd") + (P("wspd") if g.in_wild and not g.in_cave else 0.0)
	t.stam = float(t.get("stam", 100.0)) + P("stam")


func hp_mul() -> float: return 1.0 + P("hp")
func xp_mul() -> float: return 1.0 + P("xp")
func tame_bonus() -> int: return roundi(P("tame") * 250.0)


# ---------------------------------------------------------------- what hits do (the hit and hurtP hooks)

static func big(e) -> bool:
	return e != null and (e.m.get("boss", false) or e.m.get("elder", false) or e.has_meta("alpha") or e.has_meta("titan") or e.has_meta("lairboss") or e.has_meta("spduel"))
static func dragon(e) -> bool:
	return e != null and RegEx.create_from_string("(?i)dragon|drake|wyvern|wyrm|hydra").search(str(e.m.get("name", "")) + " " + str(e.m.get("body", ""))) != null


func on_hit(e, d: float, w: Dictionary) -> float:
	if not e.has_meta("spun"): e.set_meta("spun", not e.aggro)   # it didn't see you coming
	var fist: bool = w.get("fist", false) or w.get("spfist", false)
	e.set_meta("spfist", fist)
	if not e.aggro: d *= 1.0 + P("sneak")
	if e.has_meta("spmk") and float(e.get_meta("spmk").t) > clock: d *= 1.0 + float(e.get_meta("spmk").v)
	if dragon(e): d *= 1.0 + P("dragon")
	if veil > clock and not w.get("spveil", false): veil = 0.0
	if fist and w.get("fist", false):   # bare hands: Iron Knuckles and the Rising Fist combo
		if clock - float(combo.t) < 1.5: combo.n = mini(10, int(combo.n) + 1)
		else: combo.n = 0
		combo.t = clock
		d *= (1.0 + P("fist")) * (1.0 + P("combo") * int(combo.n))
		add("ufist"); xp("empty", 2.0, true)
		if not _told and fist_on(): _told = true; g.say("You fight with your bare hands.", Color("#ffd9a0"))
	if dual(): xp("twin", 0.4, true)
	if g.player.hvy_t > 0.0: xp("colo", 0.4, true)
	return d


## returns the damage you take, or -1 when it doesn't land (a counter or a dodge)
func on_hurt(dmg: float, src) -> float:
	if ct != null and float(ct.t) > clock and src != null and is_instance_valid(src) and src is Enemy and src.hp > 0.0:
		var m: float = float(ct.m) * (1.0 + P("ctr")); ct = null
		src.set_meta("pw_hit", true); g.hit(src, base_dmg() * m, _fist_it())   # (what falls to it is your kill: Powers.yours)
		g.fx_ring(Vector3(g.player.x, Wild.gy(g.player.x, g.player.z) + 0.1, g.player.z), 1.4, Color("#ffe8a0"))
		g.say_now("Countered!", Color("#ffe8a0"))
		return -1.0
	var dg := P("dodge")
	if dg > 0.0 and randf() < minf(0.4, dg): g.say_p("dodge", Color("#cfe6ff")); return -1.0
	var r := clampf(1.0 - (1.0 - P("dr")) * (1.0 - g.powers.dr()), -0.5, 0.65)   # (the powers' share too: one limit for both)
	return dmg * (1.0 - r)


func _fist_it(el := "") -> Dictionary:
	return {"cat": "atk", "name": "Bare hands", "pat": "fist", "elems": [el] if el != "" else [], "traits": [], "rar": 0, "dmg": 0.0, "ench": [], "sock": [], "mod": "", "spfist": true}


## the damage a skill starts from: your main weapon, or your bare hands (rspBase)
func base_dmg() -> float:
	var p = g.player
	var w = p.weapons[0] if not p.weapons.is_empty() else null
	var d: float = float(w.get("dmg", 10.0)) if w is Dictionary else 10.0
	if w is Dictionary and w.get("fist", false): d *= 1.0 + P("fist")
	return d * (1.0 + float(p.st.get("dmg", 0.0)))


# ---------------------------------------------------------------- kills and other things you do (rspKill and the hooks)

func on_kill(e) -> void:
	if e == null or e.minion or e.ai == "spawner": return
	var lvf: float = (1.0 + minf(150.0, float(g.floor_n if not g.in_wild else Wild.level_at(e.x, e.z))) * 0.04) * e.worth
	var bg := big(e); var boss: bool = e.m.get("boss", false)
	var un: bool = e.get_meta("spun", false); var fist: bool = e.get_meta("spfist", false)
	add("kill"); if bg: add("big")
	if boss: add("boss")
	if un: add("unseen")
	if dragon(e): add("dragon")
	if fist:
		add("ukill"); xp("empty", 12.0 * lvf)
		if un: add("uunseen")
		if bg: add("ubig")
		if boss: add("uboss")
	if un: xp("shadow", 14.0 * lvf)
	if dual(): add("dual"); xp("twin", 10.0 * lvf)
	if g.player.hvy_t > -0.5 or heavy_armor() >= 2: add("heavy"); xp("colo", 10.0 * lvf)
	if dragon(e): xp("dbound", 40.0 * lvf); xp("dhist", 60.0 * lvf)
	xp("champ", (150.0 if boss else (45.0 if bg else 2.0)) * lvf)
	if e.has_meta("spduel"):
		var k: String = e.get_meta("spduel"); var q = S().q.get(k)
		if q is Dictionary and int(q.st) == 1:
			if e.get_meta("spfo", false) and not fist:
				g.say("That did not count: it had to be with bare hands. Talk to them again.", Color("#ffb070")); q.st = 0
			else:
				q.st = 2; g.say("Duel won. Go back and talk to %s." % D.RSPN[D.RSPQ[k][int(q.i)].at].n, Color(D.RSPEC[k].c))


func on_potion(hp0: float) -> void:
	add("potion"); xp("alch", 20.0)
	var b := P("potion")
	if b > 0.0:
		var p = g.player
		p.mend(maxf(0.0, p.hp - hp0) * b)


func on_tame() -> void: add("tame"); xp("beast", 120.0); xp("dbound", 60.0)
func on_forge(n: float) -> void: xp("artif", maxf(1.0, n * 0.6 * (1.0 + P("smithxp"))))


## the Oath: your weapons won't answer until the trials are done (magic still works)
func oath_blocks(w: Dictionary) -> bool:
	if int(S().oath) == 0 or w.get("fist", false) or Skills.magic(str(w.get("pat", ""))) or w.get("pat", "") == "orbit": return false
	if oath_msg < clock: oath_msg = clock + 3.0; g.say_now("The Oath: your weapon will not answer. Put it away and fight with your hands.", Color("#ffd9a0"))
	return true


# ---------------------------------------------------------------- active skills (rspCast, rspDo)

func cast(i: int) -> void:
	var id = S().eq[i]
	if id == null: g.say_now("No skill in slot %d. Press {key:skills} for Skills to equip one." % (i + 1), Color("#cbb898")); return
	var s = SK.get(id)
	if s == null or not S().l.has(id): return
	if g.powers and g.powers.flag("ghost"): g.say_now("A ghost can't strike.", Color("#cbb898")); return
	if float(cd.get(id, 0.0)) > 0.0: g.say_now("%s is ready in %d s." % [s.n, ceili(cd[id])], Color("#cbb898")); Sfx.play("hurt", -22.0, 1.6); return
	var p = g.player
	var stc: float = float(s.st)
	if stc > 0.0 and not (g.myth and g.myth.creative()):
		if p.exh or p.stam < stc: g.say_now("Not enough stamina for %s." % s.n, Color("#c8e04a")); return
		p.st_use(stc)
	var ok := true
	for part in s.parts:
		if do_part(part, s) == false: ok = false
	if not ok: return
	cd[id] = maxf(1.0, float(s.cd) if float(s.cd) > 0.0 else 5.0) * (1.0 - minf(0.4, float(p.st.get("cdr", 0.0)) * 0.5))
	Sfx.play("magic", -10.0)


func _fwd() -> Vector2:
	var a: Vector3 = g.player.aim_dir()
	var v := Vector2(a.x, a.z)
	return v.normalized() if v.length() > 0.001 else Vector2(0, -1)


func foes() -> Array:
	return g.enemies.filter(func(e): return is_instance_valid(e) and not e.dormant and not e.under and e.hp > 0.0 and e.ai != "spawner")


func _wall(x: float, z: float) -> bool:
	return g.wild.is_wall(x, z) if g.in_wild and not g.in_cave else g.dun.is_wall(x, z)


func _ring(x: float, z: float, r: float, c: Color) -> void:
	g.fx_ring(Vector3(x, (Wild.gy(x, z) if g.in_wild and not g.in_cave else 0.0) + 0.08, z), r, c)


func shit(e, m: float, Pp: Dictionary) -> void:
	var d := base_dmg() * m
	if Pp.has("un") and not e.aggro: d *= 1.0 + float(Pp.un)
	var n := int(Pp.get("hits", 1))
	var it := _fist_it(str(Pp.get("el", "")))
	if Pp.get("k", "") == "bomb": it.bomb = true   # (a flask is no bare hand: the powers' missions ask)
	if is_instance_valid(e): e.set_meta("pw_hit", true)
	for i in n:
		if is_instance_valid(e) and e.hp > 0.0: g.hit(e, d / (n * 0.75 if n > 1 else 1.0), it)
	if not is_instance_valid(e): return
	if Pp.has("kb"):
		var v := Vector2(e.x - g.player.x, e.z - g.player.z).normalized() * float(Pp.kb)
		# pushed through the knockback (or small slides along walls without the feel): never into or past a wall
		if g.feel: g.feel.push(e, v, float(Pp.kb))
		else:
			for i in 8: g.dun.move(e, v.x / 8.0, v.y / 8.0, e.wall_r())
	if Pp.has("stun"): e.stunT = maxf(e.stunT, float(Pp.stun))
	if Pp.get("el", "") == "fire": e.burn = 3.0; e.bd = maxf(e.bd, d * 0.3)
	if Pp.get("el", "") == "poison": e.pT = 4.0; e.pd = maxf(e.pd, d * 0.2)


func nova(x: float, z: float, Pp: Dictionary, col: Color) -> void:
	var r: float = float(Pp.get("r", 4.0))
	for e in foes():
		if Vector2(e.x - x, e.z - z).length() <= r + e.m.s * 0.3: shit(e, float(Pp.get("m", 1.0)), Pp)
	_ring(x, z, r, col); g.shake(0.2)


func do_part(Pp: Dictionary, s: Dictionary):
	var p = g.player; var f := _fwd(); var col := Color(D.RSPEC[s.sp].c)
	match str(Pp.k):
		"p": return true
		"strike":
			var a: float = float(Pp.get("a", 1.0)); var r: float = float(Pp.get("r", 3.0))
			for e in foes():
				var v := Vector2(e.x - p.x, e.z - p.z); var dd := v.length()
				if dd > r + e.m.s * 0.35: continue
				if dd > 0.7 and acos(clampf(v.dot(f) / dd, -1.0, 1.0)) > a / 2.0 + 0.15: continue
				shit(e, float(Pp.get("m", 1.0)), Pp)
			_ring(p.x + f.x * 1.5, p.z + f.y * 1.5, r * 0.6, col); g.shake(0.12)
		"nova": nova(p.x, p.z, Pp, col)
		"flurry":
			for i in int(Pp.get("n", 4)):
				acts.append({"t": clock + i * 0.09, "f": func(): do_part({"k": "strike", "m": Pp.get("m", 1.0), "r": Pp.get("r", 2.8), "a": 1.2, "el": Pp.get("el", "")}, s)})
		"dash", "leap":
			if g.mounts and g.mounts.riding(): g.say("Not while riding.", Color("#cbb898")); return false
			var DD: float = float(Pp.get("d", 6.0)); var hitS := {}; var t := 0.0
			while t < DD:
				var nx: float = p.x + f.x * 0.25; var nz: float = p.z + f.y * 0.25
				if _wall(nx, nz): break
				p.x = nx; p.z = nz; t += 0.25
				if Pp.k == "dash" and Pp.has("m"):
					for e in foes():
						if not hitS.has(e) and Vector2(e.x - p.x, e.z - p.z).length() < 1.2 + e.m.s * 0.3: hitS[e] = 1; shit(e, float(Pp.m), Pp)
			if Pp.k == "leap":
				p.vy = maxf(p.vy, 7.0)
				acts.append({"t": clock + 0.3, "f": func(): nova(g.player.x, g.player.z, Pp, col)})
			else: _ring(p.x, p.z, 1.2, col)
		"beam":
			var R: float = float(Pp.get("r", 16.0)); var L := R; var t2 := 0.5
			while t2 < R:
				if _wall(p.x + f.x * t2, p.z + f.y * t2): L = t2; break
				t2 += 0.3
			for e in foes():
				var v2 := Vector2(e.x - p.x, e.z - p.z); var al := v2.dot(f); var pp := absf(-v2.x * f.y + v2.y * f.x)
				if al > 0.0 and al < L and pp < 0.9 + e.m.s * 0.3: shit(e, float(Pp.get("m", 2.0)), Pp)
			var y0: float = (Wild.gy(p.x, p.z) if g.in_wild and not g.in_cave else 0.0) + 0.6
			g.fx_line(Vector3(p.x, y0, p.z), Vector3(p.x + f.x * L, y0, p.z + f.y * L), Color("#ff8a3a") if Pp.get("el", "") == "fire" else (Color("#fff0b0") if Pp.get("el", "") == "holy" else col))
		"bomb":
			var D2: float = float(Pp.get("d", 10.0)); var L2 := D2; var t3 := 0.5
			while t3 < D2:
				if _wall(p.x + f.x * t3, p.z + f.y * t3): L2 = maxf(0.5, t3 - 0.4); break
				t3 += 0.3
			var bx: float = p.x + f.x * L2; var bz: float = p.z + f.y * L2
			acts.append({"t": clock + 0.3, "f": func(): nova(bx, bz, Pp, Color("#8ad050") if Pp.get("el", "") == "poison" else Color("#ff7a3a"))})
		"buff":
			if Pp.has("stat"): buf.append({"k": str(Pp.stat), "v": float(Pp.get("v", 0.0)), "t": clock + float(Pp.get("t", 8.0)), "s": s.id})
			p.recompute(); _ring(p.x, p.z, 1.6, col)
		"heal":
			p.mend(p.max_hp * float(Pp.get("p", 0.2))); _ring(p.x, p.z, 1.3, Color("#7de07d"))
		"counter":
			ct = {"t": clock + float(Pp.get("t", 1.0)), "m": float(Pp.get("m", 2.0))}; _ring(p.x, p.z, 1.0, Color("#ffe8a0"))
		"veil":
			veil = clock + float(Pp.get("t", 5.0))
			for e in foes(): if not big(e) and Vector2(e.x - p.x, e.z - p.z).length() < 26.0: e.aggro = false
			_ring(p.x, p.z, 2.2, Color("#6a5a9a"))
		"reveal":
			if not g.in_wild or g.in_cave: g.say("There is nothing hidden here to find.", Color("#cbb898")); return false
			var n: int = g.exped.reveal({"x": p.x, "z": p.z}, float(Pp.get("r", 200.0)), "")
			g.say("You read the land: %d place%s marked on your map." % [n, "" if n == 1 else "s"] if n > 0 else "You read the land, but you already know every place near here.", col)
		"aura": aura = {"t": clock + float(Pp.get("t", 8.0)), "m": float(Pp.get("m", 0.3)), "r": float(Pp.get("r", 4.0)), "el": str(Pp.get("el", "")), "next": 0.0, "col": col}
		"calm":
			var n2 := 0; var re := RegEx.create_from_string("(?i)wolf|bear|boar|spider|bat|rat|beast|hound|cat|serpent|snake|scorp|crab|bird|raven|owl|stag|deer|worm|lizard|toad|frog|ape|yeti|slime|mole|bug|beetle|crawler|lion|tiger|hawk")
			for e in foes():
				if big(e) or Vector2(e.x - p.x, e.z - p.z).length() > float(Pp.get("r", 10.0)): continue
				if re.search(str(e.m.get("body", "")) + " " + str(e.m.get("name", ""))) == null: continue
				e.aggro = false; e.set_meta("spcalm", clock + float(Pp.get("t", 10.0))); n2 += 1
			if n2 > 0: add("calm"); g.say("%d beast%s and grow%s still." % [n2, "s listen" if n2 > 1 else " listens", "" if n2 > 1 else "s"], col)
			else: g.say("No beasts here to listen.", Color("#cbb898"))
			_ring(p.x, p.z, float(Pp.get("r", 10.0)), Color("#8ad070"))
		"mark":
			var e2 = g.aim_target()
			if e2 == null: g.say("Look at a foe first.", Color("#cbb898")); return false
			e2.set_meta("spmk", {"t": clock + float(Pp.get("t", 10.0)), "v": float(Pp.get("v", 0.25))})
			g.say_p("MARKED", col)
		"call":
			if not g.in_wild or g.in_cave: g.say("Your mount can only come to you out in the world.", Color("#cbb898")); return false
			if g.mounts.riding(): g.say("You are already riding.", Color("#cbb898")); return false
			g.mounts.call_mount()
		"brew": p.potions += 1; add("brewed"); xp("alch", 60.0); g.say("You brew a healing potion.", col)
		"transmute":
			var gl := roundi(40.0 * pow(1.0 + 0.15 * F("level"), 1.5)); p.coins += gl
			g.say("Lead to silver: +%d coins." % gl, col)
		"home":
			if not g.in_wild or g.in_cave: g.say("You can only walk home from the open world.", Color("#cbb898")); return false
			g.enter_town(false, true)
		"repair":
			var n3 := 0
			for it in p.gear_list() + p.weapons + p.hot:
				if it is Dictionary and it.has("durMax") and float(it.get("dur", 0.0)) < float(it.durMax):
					it.dur = minf(float(it.durMax), float(it.get("dur", 0.0)) + float(it.durMax) * float(Pp.get("p", 0.25))); n3 += 1
			g.say(("You mend %d piece%s of gear." % [n3, "" if n3 == 1 else "s"]) if n3 > 0 else "Nothing needs mending.", col)
	return true


# ---------------------------------------------------------------- the tick (rspTick, rspCheck)

func tick(dt: float) -> void:
	if g.prog == null or not (g.prog is Dictionary): return
	clock += dt
	for k in cd.keys():
		cd[k] = float(cd[k]) - dt
		if float(cd[k]) <= 0.0: cd.erase(k)
	if not buf.is_empty():
		var n0 := buf.size(); buf = buf.filter(func(b): return float(b.t) > clock)
		if buf.size() != n0: g.player.recompute()
	if not acts.is_empty():
		var now := acts.filter(func(a): return float(a.t) <= clock); acts = acts.filter(func(a): return float(a.t) > clock)
		for a in now: a.f.call()
	if aura != null:
		if float(aura.t) < clock: aura = null
		elif clock >= float(aura.next):
			aura.next = clock + 0.5
			for e in foes():
				if Vector2(e.x - g.player.x, e.z - g.player.z).length() < float(aura.r) + e.m.s * 0.3: shit(e, float(aura.m), {"el": aura.el})
			_ring(g.player.x, g.player.z, float(aura.r), aura.col)
	if veil > clock:
		for e in foes(): if not big(e) and e.aggro and Vector2(e.x - g.player.x, e.z - g.player.z).length() < 20.0: e.aggro = false
	for e in foes():
		if e.has_meta("spcalm"):
			if float(e.get_meta("spcalm")) > clock: e.aggro = false
			else: e.remove_meta("spcalm")
	var p = g.player
	if g.mounts and g.mounts.riding() and not g.mounts.ride.get("tame", false): add("ride", dt); xp("beast", 0.2 * dt, true); xp("dbound", 0.1 * dt, true)
	if g.in_wild and not g.in_cave:
		if dist != null:
			var m: float = Vector2(p.x - dist.x, p.z - dist.y).length()
			if m < 20.0 and m > 0.0: add("dist", m); xp("wander", m * 0.08, true)
		dist = Vector2(p.x, p.z)
		land_t -= dt
		if land_t <= 0.0:
			land_t = 1.0
			var L := Wild.land_at(p.x, p.z)
			if L != "" and L != "sea" and not S().lands.has(L): S().lands[L] = 1; xp("wander", 300.0)
			if L == "wyrm": add("wyrmtime", 1.0)
	else: dist = null
	chk -= dt
	if chk <= 0.0: chk = 1.0; check(); _people()


func check() -> void:
	var st := S()
	# places and writings you find
	var pl := int(F("places")); var wr := int(F("writ"))
	if _pl >= 0 and pl > _pl: xp("fexpl", 25.0 * (pl - _pl)); xp("wander", 30.0 * (pl - _pl))
	if _wr >= 0 and wr > _wr:
		var f := (1.0 + P("writxp")) * (wr - _wr)
		xp("fexpl", 60.0 * f); xp("dhist", 40.0 * f); xp("blood", 40.0 * f)
	_pl = pl; _wr = wr
	# a secret tradition notices you (RSPDISC)
	for k in KS:
		if st.d.has(k) or not D.RSPEC[k].get("secret", 0) or not disc(k): continue
		st.d[k] = 1; st.x[k] = st.x.get(k, {"xp": 0.0, "L": 1}); st.q[k] = {"i": 0, "st": 0}
		intro_t = 3.0
		g.say("Something has noticed you. Keep your eyes open: someone is coming to find you.", Color(D.RSPEC[k].c)); Sfx.play("chest", -6.0)
	# quest steps done
	for k in st.q:
		var q: Dictionary = st.q[k]; var L: Array = D.RSPQ.get(k, [])
		if int(q.i) >= L.size() or int(q.st) != 1: continue
		var step: Dictionary = L[int(q.i)]; var o: Dictionary = step.get("obj", {})
		if o.is_empty() or o.has("go") or o.has("duel") or o.has("choice") or int(o.get("oath", 0)) == 1: continue
		if int(o.get("oath", 0)) == 2 and int(st.oath) == 0: continue
		if _ok(o, q.get("b", 0.0)) and (not o.has("and") or _ok(o.and, q.get("b2", 0.0))):
			q.st = 2
			g.say("%s %s: done. Go back to %s." % [D.RSPEC[k].ic, step.t, D.RSPN[step.at].n], Color(D.RSPEC[k].c)); Sfx.play("chest", -8.0)
	# milestones of the open traditions
	for k in D.RSPMIL:
		var M: Array = D.RSPMIL[k]
		for i in M.size():
			var key := "mil_%s_%d" % [k, i]
			if st.c.has(key): continue
			if val(M[i][0]) >= float(M[i][1]):
				st.c[key] = 1; xp(k, float(M[i][3]))
				g.say("%s Done: %s (+%d %s)" % [D.RSPEC[k].ic, M[i][2], int(M[i][3]), D.RSPEC[k].xpn], Color(D.RSPEC[k].c))


func _ok(o: Dictionary, b) -> bool:
	var v := val(o.c, o.get("land"))
	return (v if o.get("abs", false) else v - float(b)) >= float(o.n)


func disc(k: String) -> bool:
	match k:
		"empty": return C("ukill") >= 25 and C("ufist") >= 120 and C("ukill") >= C("kill") * 0.04
		"shadow": return C("unseen") >= 30 and F("inside") >= 4
		"fexpl": return F("writ") >= 5 and F("places") >= 15 and F("puz") >= 1
		"dbound": return F("godlore") >= 1 and (C("tame") >= 3 or F("beasts") >= 3)
		"beast": return C("tame") >= 5 or (F("beasts") >= 4 and C("ride") >= 1200)
		"dhist": return F("writ") >= 3 and (F("godlore") >= 2 or C("dragon") >= 5)
		"alch": return C("potion") >= 30 and F("places") >= 6
		"champ": return C("boss") >= 10 and F("level") >= 20
		"blood": return F("writ") >= 8 and F("age") >= 16 and F("graves") >= 1
	return false


# ---------------------------------------------------------------- the people of the traditions (rspWanted, rspSpot, rspNpc*)

func wanted() -> Dictionary:
	var W := {}; var st := S()
	for k in st.q:
		var q: Dictionary = st.q[k]; var L: Array = D.RSPQ.get(k, [])
		if int(q.i) < L.size(): W[L[int(q.i)].at] = k
	return W


func spot(id: String):
	if spots.has(id): return spots[id]
	var N: Dictionary = D.RSPN[id]
	if not (N.spot is Dictionary): return null
	var sp: Dictionary = N.spot; var p = null; var r := 20.0
	if sp.has("near") and Structs.by.has(sp.near): p = Structs.by[sp.near]; r = 44.0
	if p == null:
		var L: Array = Structs.list.filter(func(q): return q.land == sp.land and not str(q.id).begins_with("L_"))
		for q in L:
			if Structs.T.has(q.t) and Structs.T[q.t].cat == sp.get("cat", ""): p = q; break
		if p == null and not L.is_empty(): p = L[0]
		if p != null: r = float(Structs.T.get(p.t, {}).get("r", 14)) + 10.0
	if p == null: return null
	var best = null
	for k in 24:
		var a := k / 24.0 * TAU + float(abs(hash(id)) % 6)
		var x: float = p.x + cos(a) * r; var z: float = p.z + sin(a) * r
		if not g.wild.is_wall(x, z): best = Vector2(x, z); break
	if best == null: best = Vector2(p.x + r, p.z)
	spots[id] = best
	return best


func _people() -> void:
	var W := wanted(); var p = g.player
	for id in npcs.keys():
		var o: Dictionary = npcs[id]
		var gone: bool = not W.has(id) or not is_instance_valid(o.node) or bool(o.town) != g.in_town or g.in_cave or (not g.in_town and not g.in_wild)
		if not gone and not o.town and Vector2(o.x - p.x, o.z - p.z).length() > (160.0 if D.RSPN[id].spot is String else 200.0): gone = true
		if gone:
			if is_instance_valid(o.node): o.node.queue_free()
			npcs.erase(id)
	if g.in_cave or not (g.in_wild or (g.in_town and g.town.inside == "")): return
	intro_t -= 1.0
	for id in W:
		if npcs.has(id): continue
		var N: Dictionary = D.RSPN[id]
		var at = null
		if N.spot is String:
			if intro_t > 0.0 or not g.can_meet(): continue
			at = g.behind(3.2); intro_t = 60.0   # (they used to appear before your eyes)
			if not S().met.has(id): g.say("A stranger comes up behind you: %s wants a word. Press {key:use}." % N.n, Color(D.RSPEC[N.sp].c))
			elif int(S().q[W[id]].st) != 1: g.say("%s comes up behind you and wants a word." % N.n, Color(D.RSPEC[N.sp].c))
		elif g.in_wild:
			var sp = spot(id)
			if sp != null and Vector2(sp.x - p.x, sp.y - p.z).length() < 150.0: at = sp
		if at == null: continue
		var kind: String = str(N.folk).split("~")[0]
		var fk := Folk.make({"noble": "noble", "guard": "guard", "sage": "robe", "trader": "merchant", "bard": "villager", "monk": "robe", "farmer": "villager"}.get(kind, "villager"), "", "", 1.0, hash(id), id)
		var y: float = Wild.gy(at.x, at.y) if g.in_wild else 0.0
		fk.position = Vector3(at.x, y, at.y); fk.player_ref = p
		(g.town if g.in_town else self).add_child(fk)
		npcs[id] = {"node": fk, "x": at.x, "z": at.y, "town": g.in_town}


func near_station():
	for id in npcs:
		var n: Dictionary = npcs[id]
		if is_instance_valid(n.node) and Vector2(n.x - g.player.x, n.z - g.player.z).length() < 2.4: return {"key": id, "n": "talk to %s, %s" % [D.RSPN[id].n, D.RSPN[id].t]}
	return g.powers.mis.near_station() if g.powers and g.powers.mis else null   # a sign that begins a power's mission


# ---------------------------------------------------------------- talking, a quest step at a time (rspTalk, rspStart, rspStepDone)

func _dlg(id: String, lines: Array, opts: Array) -> void:
	var N: Dictionary = D.RSPN[id]
	g.story.dlg = {"key": "sp:" + id, "who": "%s, %s" % [N.n, N.t], "lines": lines, "opts": opts}
	g.stations.open("story")


func talk(id: String) -> void:
	if id.begins_with("pw:"): g.powers.mis.read(id); return
	var N: Dictionary = D.RSPN[id]; var st := S(); var k: String = N.sp
	st.met[id] = 1
	var q = st.q.get(k); var L: Array = D.RSPQ.get(k, [])
	var bye := ["Goodbye", func(): g.stations.close()]
	if not (q is Dictionary) or int(q.i) >= L.size() or L[int(q.i)].at != id:
		_dlg(id, ["You walk the Way now. There is nothing more I can teach you, only things you will teach yourself." if st.m.has(k) else "Not yet. Come back when you are ready."], [bye]); return
	var step: Dictionary = L[int(q.i)]; var o: Dictionary = step.get("obj", {})
	if int(q.st) == 2: _dlg(id, step.done, [["Continue", func(): step_done(k)]]); return
	if int(q.st) == 1:
		if o.has("duel") and not duel_alive(k): _dlg(id, ["Ready to try again?"], [["Fight", func(): start(k)], ["Not yet", bye[1]]]); return
		var ops := [["I will", bye[1]]]
		if int(st.oath) and int(o.get("oath", 0)) == 2: ops.append(["Abandon the Oath", func(): abandon(); g.stations.close()])
		_dlg(id, [prog_text(k)], ops); return
	if o.has("choice"):
		var ops2 := []
		for c in o.choice:
			var key: String = c[0]
			ops2.append([c[1], func(): q.ch = key; st.c["ch_" + k] = key; q.st = 2; talk(id)])
		ops2.append(["Let me think", bye[1]])
		_dlg(id, step.say, ops2); return
	if int(o.get("oath", 0)) == 1:
		_dlg(id, step.say, [["Take the Oath", func(): st.oath = 1; q.st = 2; g.say("You take the Empty Hand Oath. Your weapons will not answer you until the trials are done.", Color("#ffd9a0")); talk(id)], ["Not yet", bye[1]]]); return
	_dlg(id, step.say, [["I will", func(): start(k); g.stations.close()], ["Not now", bye[1]]])


func start(k: String) -> void:
	var st := S(); var q: Dictionary = st.q[k]; var step: Dictionary = D.RSPQ[k][int(q.i)]; var o: Dictionary = step.get("obj", {})
	q.st = 1
	if o.has("c"): q.b = val(o.c, o.get("land"))
	if o.has("and"): q.b2 = val(o.and.c, o.and.get("land"))
	if o.has("duel"):
		var n = npcs.get(step.at)
		if not g.in_wild or n == null: g.say("The duel has to be fought out in the world, where they stand.", Color("#ffb070")); q.st = 0; return
		var ML: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and m.body != "spawner")
		var base = null
		for b in ["knight", "dknight", "orc"]:
			for m in ML: if m.body == b: base = m; break
			if base != null: break
		if base == null: base = ML[0]
		var m2: Dictionary = base.duplicate(); m2.name = o.duel.n
		var e = g.spawn(m2, n.x + 2.5, n.z + 2.5)
		e.hp *= float(o.duel.get("mul", 2.0)); e.max_hp = e.hp; e.aggro = true
		e.set_meta("spduel", k); e.set_meta("lairboss", true)
		if o.duel.get("fist", false): e.set_meta("spfo", true)
		duel = e
		g.say(o.duel.n + " steps forward." + (" Bare hands only." if o.duel.get("fist", false) else ""), Color("#ff9a7a")); Sfx.play("kill", -4.0, 0.6)
	g.say("%s %s: %s" % [D.RSPEC[k].ic, step.t, prog_text(k)], Color(D.RSPEC[k].c))


func duel_alive(k: String) -> bool:
	return duel != null and is_instance_valid(duel) and duel.get_meta("spduel", "") == k and duel.hp > 0.0 and g.enemies.has(duel)


func cname(o: Dictionary) -> String:
	const CN := {"ukill": "foes defeated with bare hands", "uunseen": "unaware foes felled with bare hands", "ubig": "great foes felled with bare hands", "unseen": "foes felled unseen", "writ": "writings found", "puz": "puzzles solved", "leg": "legendary places found", "inside": "forgotten places explored", "places": "places discovered", "tame": "creatures tamed", "ride": "seconds riding", "wyrmtime": "seconds in the Wyrmreach", "big": "great foes defeated", "calm": "packs calmed with the Low Tongue", "beasts": "creatures kept", "dragon": "dragons defeated", "godlore": "God Dragons met", "potion": "potions drunk", "brewed": "potions brewed", "kill": "foes defeated", "boss": "bosses defeated"}
	var L: String = (" in " + g.story.land_name(str(o.land))) if o.get("land", "") != "" else ""
	return str(CN.get(o.c, o.c)) + L


func prog_text(k: String) -> String:
	var st := S(); var q: Dictionary = st.q[k]; var step: Dictionary = D.RSPQ[k][int(q.i)]; var o: Dictionary = step.get("obj", {})
	if o.has("duel"): return "Win the duel: %s%s" % [o.duel.n, " (bare hands only)." if o.duel.get("fist", false) else "."]
	if o.has("choice"): return "Make your choice."
	var f := func(oo: Dictionary, b) -> String:
		var v := val(oo.c, oo.get("land")); var have: float = v if oo.get("abs", false) else v - float(b)
		return "%d/%d %s" % [mini(int(oo.n), floori(have)), int(oo.n), cname(oo)]
	return f.call(o, q.get("b", 0.0)) + ((", " + f.call(o.and, q.get("b2", 0.0))) if o.has("and") else "") + (" (only under the Oath)" if int(o.get("oath", 0)) == 2 and int(st.oath) == 0 else "")


func step_done(k: String) -> void:
	var st := S(); var q: Dictionary = st.q[k]; var L: Array = D.RSPQ[k]; var step: Dictionary = L[int(q.i)]
	xp(k, float(step.get("xp", 500)))
	if int(step.get("obj", {}).get("oath", 0)) == 2: st.oath = 0
	q.i = int(q.i) + 1; q.st = 0; q.b = 0.0; q.b2 = 0.0
	if step.get("master", false):
		st.m[k] = 1; g.life.specmaster = int(g.life.get("specmaster", 0)) + 1
		g.say("Mastered: %s. Every skill of the tradition is open to you." % D.RSPEC[k].n, Color("#ffd84a")); Sfx.play("level", -4.0)
	if int(q.i) < L.size() and L[int(q.i)].at == step.at: talk(step.at); return
	g.stations.close()
	if int(q.i) < L.size(): g.say("%s Next: %s. Find %s, %s." % [D.RSPEC[k].ic, L[int(q.i)].t, D.RSPN[L[int(q.i)].at].n, D.RSPN[L[int(q.i)].at].t], Color(D.RSPEC[k].c))


func abandon() -> void:
	var st := S(); st.oath = 0
	if st.q.has("empty"): st.q.empty.i = 4; st.q.empty.st = 0
	g.say("You set the Oath down. The trials will wait for you.", Color("#ffd9a0"))


func tracker() -> Array:
	var A: Array = []; var st := S()
	for k in st.q:
		var q: Dictionary = st.q[k]; var Q: Array = D.RSPQ.get(k, [])
		if int(q.i) >= Q.size(): continue
		var step: Dictionary = Q[int(q.i)]
		var d: String = ("Talk to " + D.RSPN[step.at].n) if int(q.st) == 2 else (prog_text(k) if int(q.st) == 1 else ("Find %s, %s" % [D.RSPN[step.at].n, D.RSPN[step.at].t]))
		var sp = spot(step.at) if g.in_wild and D.RSPN[step.at].spot is Dictionary else null
		if sp != null and int(q.st) != 1: d += " · %d m" % roundi(Vector2(sp.x - g.player.x, sp.y - g.player.z).length())
		A.append([D.RSPEC[k].ic + " " + step.t, d, Color(D.RSPEC[k].c)])
	return A.slice(0, 2)


# ---------------------------------------------------------------- the Skills page (rspReq, rspState, RTABUI.skills)

func req(s: Dictionary) -> Array:
	var st := S(); var R: Array = []
	if lv(s.sp) < int(s.lv): R.append("%s level %d" % [D.RSPEC[s.sp].xpn, int(s.lv)])
	for p in s.pre: if not st.l.has(p): R.append("learn " + (SK[p].n if SK.has(p) else p))
	if s.has("q") and not st.m.has(s.sp):
		var q = st.q.get(s.sp)
		if s.q is float or s.q is int:
			if not (q is Dictionary) or int(q.i) < int(s.q): R.append("a step of the questline")
		elif st.c.get("ch_" + s.sp, "") != s.q: R.append("claim the Aumery name" if s.q == "claim" else "keep your own name")
	return R


func state(s: Dictionary) -> String:
	var st := S()
	if st.eq.has(s.id): return "eq"
	if st.l.has(s.id): return "learned"
	return "locked" if not req(s).is_empty() else "avail"


func learn(id: String) -> bool:
	var s = SK.get(id); var st := S()
	if s == null or state(s) != "avail": return false
	st.l[id] = 1; pas = null; g.player.recompute(); Sfx.play("level", -6.0)
	var msg := "You learn %s." % s.n
	if s.ty == "a":
		var i: int = st.eq.find(null)
		if i >= 0: st.eq[i] = id; msg = "You learn %s. It goes in slot %d ({key:skill%d})." % [s.n, i + 1, i + 1]
	g.say(msg, Color(D.RSPEC[s.sp].c))
	return true


func equip(id: String, i: int) -> void:
	var st := S()
	if not st.l.has(id) or SK[id].ty != "a": return
	var j: int = st.eq.find(id)
	if j >= 0: st.eq[j] = null
	st.eq[i] = id


func draw(s0, R: Rect2, x: float, y: float) -> void:
	var st := S(); var vis: Array = KS.filter(func(k): return has_sp(k))
	if not vis.has(sel): sel = vis[0]
	var hidden := KS.filter(func(k): return D.RSPEC[k].get("secret", 0) and not has_sp(k)).size()
	s0._txt(Vector2(g.powers.ui.doors(s0, x, y), y), "%d of 13 traditions known%s" % [vis.size(), (" · %d secret tradition%s still hidden in the world" % [hidden, "" if hidden == 1 else "s"]) if hidden > 0 else ""], 14, Color("#9a8468"))
	y += 16
	for i in 4:
		var id = st.eq[i]; var s = SK.get(id) if id != null else null
		s0._btn(Rect2(x + i * 232, y, 226, 30), "%s · %s" % [Final.key_name("skill%d" % (i + 1)), s.n if s != null else "empty slot"], "spuneq", i, s != null, s != null)
	y += 54
	var col0 := y
	for k in vis:
		var A: Dictionary = D.RSPEC[k]; var xx = st.x.get(k, {"xp": 0.0, "L": 1}); var L := maxi(1, int(xx.L))
		var r := Rect2(x, y, 250, 40)
		UIKit.card(s0, r, Color("#2a1e14") if k == sel else Color("#140e0a")); s0.draw_rect(Rect2(x, y, 4, 40), Color(A.c))
		s0._txt(Vector2(x + 10, y + 16), str(A.n).replace("The ", ""), 13, Color("#ffe8b0") if k == sel else Color("#cbb898"))
		if st.m.has(k): s0._txt(Vector2(x + 200, y + 16), "MASTER", 10, Color("#ffd84a"))
		var pct := 1.0 if L >= MAXL else clampf(float(xx.xp) / need(L), 0.0, 1.0)
		s0.draw_rect(Rect2(x + 10, y + 22, 230, 5), Color("#0a0705")); s0.draw_rect(Rect2(x + 10, y + 22, 230 * pct, 5), Color(A.c))
		s0._txt(Vector2(x + 10, y + 37), "Level %d/%d · %d / %d XP" % [L, MAXL, int(xx.xp), need(L)], 10, Color("#9a8468"))
		s0.buttons.append({"rect": r, "act": "spsel", "arg": k, "on": true})
		y += 44
	# the chosen tradition: its story, its questline, its tree
	var A2: Dictionary = D.RSPEC[sel]; var tx := x + 270; var ty := col0; var W: float = R.end.x - tx - 24
	s0._txt(Vector2(tx, ty + 6), A2.n + ("  · SECRET" if A2.get("secret", 0) else ""), 20, Color(A2.c)); ty += 14
	ty = s0._wrap(Vector2(tx, ty + 12), str(A2.lore), 12, Color("#b8a890"), W)
	var Q: Array = D.RSPQ.get(sel, []); var q = st.q.get(sel)
	if not Q.is_empty() and q is Dictionary and int(q.i) < Q.size():
		var step: Dictionary = Q[int(q.i)]
		ty = s0._wrap(Vector2(tx, ty + 2), "Questline: %s · %s%s" % [step.t, ("talk to " + D.RSPN[step.at].n) if int(q.st) == 2 else (prog_text(sel) if int(q.st) == 1 else ("find %s, %s" % [D.RSPN[step.at].n, D.RSPN[step.at].t])), " · Under the Oath" if int(st.oath) and sel == "empty" else ""], 13, Color("#ffe8b0"), W)
		if int(st.oath) and sel == "empty": s0._btn(Rect2(tx, ty, 180, 24), "Abandon the Oath", "spab"); ty += 28
	elif st.m.has(sel): ty = s0._wrap(Vector2(tx, ty + 2), "Questline complete.", 13, Color("#ffd84a"), W)
	elif D.RSPMIL.has(sel):
		var M: Array = D.RSPMIL[sel]; var parts: Array = []
		for i in M.size(): parts.append(("✔ " if st.c.has("mil_%s_%d" % [sel, i]) else "○ ") + str(M[i][2]))
		ty = s0._wrap(Vector2(tx, ty + 2), "Milestones: " + " · ".join(parts), 13, Color("#cbb898"), W)
	ty += 4
	var br: Array = A2.br; var CW: float = minf(150.0, W / br.size()); var RH := 46.0
	var pos := {}
	for ci in br.size():
		s0._txt(Vector2(tx + ci * CW + CW / 2.0, ty + 10), str(br[ci][1]), 11, Color("#9a8468"), true)
		var col: Array = SK.values().filter(func(s): return s.sp == sel and s.br == br[ci][0])
		col.sort_custom(func(a, b): return a.lv < b.lv)
		for ri in col.size(): pos[col[ri].id] = Vector2(tx + ci * CW + CW / 2.0, ty + 36 + ri * RH)
	for id in pos:
		for pr in SK[id].pre:
			if pos.has(pr): s0.draw_line(pos[pr] + Vector2(0, 16), pos[id] - Vector2(0, 16), Color(A2.c) if st.l.has(pr) and st.l.has(id) else Color("#4a3a2a"), 2.0)
	var bottom := ty
	for id in pos:
		var s: Dictionary = SK[id]; var S1 := state(s); var c := Color("#3a3028") if S1 == "locked" else Color(A2.c)
		var r2 := Rect2(pos[id] - Vector2(CW / 2.0 - 4, 16), Vector2(CW - 8, 32))
		UIKit.card(s0, r2, Color("#2e2216") if S1 in ["learned", "eq"] else Color("#120d09"))
		s0.draw_rect(r2, Color("#ffd84a") if S1 == "eq" else (Color.WHITE if pick == id else c), false, 2.0 if S1 != "locked" or pick == id else UIKit.hairline(s0))
		var nm: String = ("◆ " if s.ty == "a" else "● ") + str(s.n)
		s0._txt(r2.position + Vector2(5, 13), nm, UIKit.fit_size(nm, r2.size.x - 10.0, 11, 9), Color("#8a7a68") if S1 == "locked" else Color("#f0e2c4"))
		s0._txt(r2.position + Vector2(5, 27), "%s · %d%s" % ["active" if s.ty == "a" else "passive", s.lv, " · locked" if S1 == "locked" else (" · learn!" if S1 == "avail" else "")], 9, Color("#9a8468"))
		s0.buttons.append({"rect": r2, "act": "sppick", "arg": id, "on": true})
		bottom = maxf(bottom, r2.end.y)
	ty = bottom + 14
	var Ps = SK.get(pick) if SK.has(pick) and SK[pick].sp == sel else null
	if Ps == null:
		s0._txt(Vector2(tx, ty + 12), "Click a skill to see what it does and what it needs. {key:skill1}, {key:skill2}, {key:skill3} and {key:skill4} use the four active skills you equip; passives always work. Magic stays on keys 1-5.", 12, Color("#9a8468")); return
	var S2 := state(Ps)
	s0._txt(Vector2(tx, ty + 14), Ps.n, 17, Color("#ffe8b0"))
	s0._txt(Vector2(tx + 260, ty + 14), ("Active skill · cooldown %d s%s" % [int(Ps.cd if float(Ps.cd) > 0 else 5), (" · %d stamina" % int(Ps.st)) if float(Ps.st) > 0 else ""]) if Ps.ty == "a" else "Passive (always on)", 12, Color("#9a8468"))
	ty = s0._wrap(Vector2(tx, ty + 34), str(Ps.d), 13, Color("#efe6d6"), W)
	if S2 == "locked": ty = s0._wrap(Vector2(tx, ty), "Locked: needs " + ", ".join(req(Ps)) + ".", 12, Color("#ff9a7a"), W)
	var bx := tx
	if S2 == "avail": s0._btn(Rect2(bx, ty, 120, 26), "Learn", "splearn", Ps.id, true, true); bx += 126
	if S2 in ["learned", "eq"] and Ps.ty == "a":
		for i in 4:
			s0._btn(Rect2(bx, ty, 110, 26), "Slot %d (%s)" % [i + 1, Final.key_name("skill%d" % (i + 1))], "speq", "%s:%d" % [Ps.id, i], st.eq[i] != Ps.id); bx += 114


func act(s0, a: String, arg) -> void:
	match a:
		"spsel": sel = str(arg); pick = ""
		"sppick": pick = str(arg)
		"splearn": learn(str(arg))
		"speq":
			var pr := str(arg).split(":"); equip(pr[0], int(pr[1]))
		"spuneq": S().eq[int(arg)] = null
		"spab": abandon()


## have you a skill at the ready? (the bar is there then)
func bar() -> bool:
	return S().eq.any(func(x): return x != null)


## the skill bar beside the hotbar (rspHud)
func hud(c: Control, V: Vector2) -> void:
	var eq: Array = S().eq
	if not bar(): return
	var f := UIFont.body()
	for i in 4:
		var r := Rect2(V.x - 4 * 50 - 12 + i * 50, V.y - 128, 46, 46)
		var id = eq[i]; var s = SK.get(id) if id != null else null
		UIKit.card(c, r, Color(0.08, 0.05, 0.04, 0.85)); c.draw_rect(r, Color(D.RSPEC[s.sp].c) if s != null else Color("#3a3028"), false, 2.0)
		c.draw_string(f, r.position + Vector2(3, 12), Final.key_name("skill%d" % (i + 1)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#cbb898"))
		if s != null:
			c.draw_string(f, r.position + Vector2(4, 32), str(s.n).substr(0, 7), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ffe8b0"))
			if cd.has(id):
				c.draw_rect(r, Color(0, 0, 0, 0.6))
				c.draw_string(f, r.position + Vector2(14, 30), str(ceili(cd[id])), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
