class_name Breed
## Creature breeding (port of the original's v127 "stage G": BRDF, brdGenes, brdDress, brdMake, brdNewBreed,
## brdCheck, the breeding pen and lineage). Every creature has genes: eleven stats, a temperament, a coat
## pattern, eye colour, wing shape, horn, tail, crest, spikes, glow, body width and rare mutations. Old
## creatures get theirs worked out from their id, so they never change. Two creatures that belong together
## (the same kind, the same family, or one of four rare crosses) can have a young one, which takes after both
## without copying either, and grows up over two days. A line that keeps three unusual marks for three
## generations, one of them a true oddity, becomes a new breed in the record (shared by all your characters).

const K := ["hp", "sta", "acc", "turn", "str", "dur", "car", "int", "fsp", "fen", "wres"]
const KN := {"hp": "Health", "sta": "Stamina", "acc": "Acceleration", "turn": "Turning", "str": "Strength", "dur": "Durability", "car": "Carrying",
	"int": "Intelligence", "fsp": "Flight speed", "fen": "Flight endurance", "wres": "Wind resistance"}
const F := {
	"horse": ["equine", [50, 55, 50, 50, 50, 50, 60, 40, 0, 0, 0], "calm,curious,playful,loyal,nervous,independent"],
	"stag": ["cervine", [40, 60, 60, 65, 35, 35, 30, 50, 0, 0, 0], "nervous,curious,independent,calm"],
	"strider": ["strider", [45, 65, 55, 55, 40, 45, 40, 35, 0, 0, 0], "independent,calm,aggressive,curious"],
	"wolf": ["lupine", [45, 55, 65, 70, 50, 45, 25, 60, 0, 0, 0], "loyal,protective,aggressive,playful"],
	"kelpie": ["equine", [55, 60, 55, 50, 50, 50, 35, 55, 0, 0, 0], "independent,playful,aggressive,curious"],
	"panther": ["feline", [45, 50, 75, 75, 55, 40, 20, 60, 0, 0, 0], "independent,aggressive,curious,protective"],
	"unicorn": ["equine", [55, 60, 55, 55, 45, 50, 35, 80, 0, 0, 0], "calm,loyal,protective,curious"],
	"pegasus": ["equine", [50, 55, 55, 55, 45, 45, 40, 60, 55, 55, 45], "playful,curious,calm,nervous,loyal"],
	"griffin": ["griffin", [60, 55, 70, 55, 65, 55, 65, 55, 60, 50, 55], "protective,loyal,aggressive,independent"],
	"drake": ["draconic", [70, 55, 50, 45, 70, 70, 60, 55, 0, 0, 60], "aggressive,protective,independent,calm"],
	"dragon": ["draconic", [80, 60, 55, 45, 80, 75, 70, 65, 65, 60, 75], "aggressive,independent,protective,loyal"],
	"roc": ["roc", [75, 70, 35, 25, 75, 65, 85, 45, 55, 90, 80], "calm,independent,protective,loyal"],
	"skyreaver": ["skyreaver", [40, 50, 85, 90, 45, 35, 25, 55, 75, 45, 40], "playful,aggressive,curious,nervous"],
	"moonwing": ["moonwing", [40, 55, 65, 80, 35, 35, 30, 65, 60, 55, 25], "curious,nervous,calm,playful"],
	"aetherwing": ["aetherwing", [45, 60, 55, 65, 35, 40, 30, 85, 60, 70, 90], "calm,curious,independent,loyal"],
	"duskmane": ["duskmane", [75, 80, 85, 70, 75, 70, 65, 80, 0, 0, 0], "loyal,independent,protective"],
}
## families that can pair across the line
const X := [["griffin", "pegasus"], ["griffin", "moonwing"], ["aetherwing", "unicorn"], ["roc", "griffin"]]
const TMP := {"calm": "Calm: steadier in wind", "curious": "Curious: bonds 15% faster", "playful": "Playful: 5% faster once it trusts you",
	"protective": "Protective: you take 8% less damage while riding", "independent": "Independent: bonds slowly, but 10% more flight endurance",
	"nervous": "Nervous: 6% faster, pushed harder by wind", "aggressive": "Aggressive: 8% faster when foes are near", "loyal": "Loyal: bonds 30% faster"}
const PAT := ["plain", "dapple", "stripe", "socks", "blaze", "mask"]
const WS := ["even", "broad", "swept", "ragged"]
const EYE := ["#0e0a08", "#d8a030", "#5ac8f0", "#7ad86a", "#d86a9a", "#f4f4ff"]
const MUT := {"albino": "Albino: a white coat", "melan": "Melanistic: a coat like night", "aurora": "Aurora: its wings and mane glow", "stareye": "Star-eyed: its eyes shine",
	"great": "Greatwing: broader wings", "longhorn": "Longhorn: a longer horn or crest", "giant": "Giant: larger than its kind", "fleet": "Fleet: faster than its kind should be"}
const BNAMES := ["Ash", "Bram", "Cold", "Dun", "Elder", "Fen", "Grey", "Hollow", "Iron", "Kes", "Long", "Marl", "Old", "Quill", "Red", "Stone", "Thorn", "Vale", "Wind"]
const BNAMES2 := ["mere", "crest", "wing", "hollow", "vale", "fell", "reach", "mark", "holm", "ford"]


static func rng(s: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = hash(s) & 0x7fffffff
	return r


static func an(n: String, cap := false) -> String:
	var s := ("an " if "aeiouAEIOU".contains(n.left(1)) else "a ") + n
	return s.left(1).to_upper() + s.substr(1) if cap else s


static func base(sp: String, breed = null) -> Dictionary:
	var B: Array = F.get(sp, F.horse)
	var o := {}
	for i in K.size(): o[K[i]] = int(B[1][i])
	if breed is Dictionary:
		for k in breed.get("up", []): o[k] += 4
		if breed.get("dn", "") != "": o[breed.dn] -= 4
	return o


static func can(sp: String, k: String) -> bool: return int(base(sp)[k]) > 0


## every creature has genes; an old creature gets them from its id, so they never change
static func genes(c: Dictionary) -> Dictionary:
	if c.get("gn") is Dictionary and c.gn.get("v", 0): return c.gn
	var R := rng(str(c.get("id", c.get("name", "x"))) + str(c.sp))
	var b := base(c.sp)
	var st := {}
	for k in K: st[k] = roundi(b[k] - 10 + R.randf() * 20) if b[k] > 0 else 0
	var tm: PackedStringArray = F.get(c.sp, F.horse)[2].split(",")
	var pat := "plain"
	if R.randf() > 0.62: pat = PAT[1 + R.randi() % 5]
	c.gn = {"v": 1, "pat": pat, "pc": "#f0ece0" if R.randf() < 0.5 else "#2a2420", "eye": EYE[0] if R.randf() < 0.7 else EYE[1 + R.randi() % 4], "eg": 0,
		"wing": snappedf(0.92 + R.randf() * 0.16, 0.01), "ws": 0 if R.randf() < 0.7 else 1 + R.randi() % 3, "horn": snappedf(0.9 + R.randf() * 0.2, 0.01),
		"tail": snappedf(0.9 + R.randf() * 0.2, 0.01), "crest": 0 if R.randf() < 0.8 else 1, "spk": 0, "glow": "", "bw": snappedf(0.95 + R.randf() * 0.1, 0.01),
		"tmp": tm[R.randi() % tm.size()], "st": st, "mut": [], "gen": 0, "p": null, "br": null}
	return c.gn


static func day(g) -> float: return float(g.sky.dayn) if g != null and g.sky else 0.0


## how grown a young one is, 0..1: two days, or 40 minutes of play
static func grow(g, c: Dictionary) -> float:
	var G = c.get("gn")
	if not (G is Dictionary) or G.get("bd") == null: return 1.0
	return clampf(maxf((day(g) - float(G.bd)) / 2.0, float(G.get("gt", 0.0))), 0.0, 1.0)


static func grown(g, c: Dictionary) -> bool: return grow(g, c) >= 1.0


static func breed_of(g, c: Dictionary):
	var G = c.get("gn")
	if not (G is Dictionary) or G.get("br") == null: return null
	return records(g).get(G.br)


static func records(g) -> Dictionary:
	if not (g.prog.get("brdb") is Dictionary): g.prog.brdb = {}
	return g.prog.brdb


static func marks(g, c: Dictionary) -> Array:
	var G := genes(c); var m: Array = []; var cap := base(c.sp, breed_of(g, c))
	if G.pat != "plain": m.append("pat:" + G.pat)
	if G.glow != "": m.append("glow")
	if G.eg: m.append("eyes")
	if int(G.crest) >= 2: m.append("crest")
	if int(G.spk) >= 2: m.append("spikes")
	if int(G.ws): m.append("wing:" + WS[int(G.ws)])
	for k in K:
		if cap[k] > 0 and int(G.st[k]) >= cap[k] + 16: m.append("st:" + k)
	for x in G.mut: m.append("mut:" + x)
	return m


static func mark_name(m: String) -> String:
	var ab := m.split(":"); var a := ab[0]; var b := ab[1] if ab.size() > 1 else ""
	match a:
		"pat": return b + " coat"
		"glow": return "a glow about it"
		"eyes": return "shining eyes"
		"crest": return "a tall crest"
		"spikes": return "a spiked back"
		"wing": return b + " wings"
		"st": return "great " + KN[b].to_lower()
		"mut": return MUT[b].split(":")[0].to_lower()
	return m


# ---------------------------------------------------------------- the look: the same model, dressed by its genes

static func dress(g, R: Dictionary, c: Dictionary) -> void:
	var G := genes(c); var S0: Dictionary = Mounts.SP[c.sp]; var P: Dictionary = Mounts.SH[S0.shape]
	var by: float = P.by; var bl: float = P.bl; var br: float = P.br
	var gg: Node3D = R.g
	var pm := Mounts._m(Color(G.pc))
	var pack := R.has("pk")   # an art-pack model: its coat and glow are in its material (PackBeast), no stuck-on parts
	if P.get("bird", false) and not pack:
		R.legs[0].visible = false; R.legs[1].visible = false
	if P.get("hover", false) and not pack:
		for l in R.legs: l.scale.y = 0.55
		var halo := MeshInstance3D.new(); var t := TorusMesh.new(); t.inner_radius = br * 1.5 - 0.03; t.outer_radius = br * 1.5 + 0.03; halo.mesh = t
		var hm := StandardMaterial3D.new(); hm.albedo_color = Color(Color(c.get("mane", "#a0f0e0")), 0.55); hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		halo.material_override = hm; halo.position.y = by - br * 1.1; gg.add_child(halo); R.halo = halo
	match G.pat if not pack else "":
		"dapple":
			for i in 7:
				var a := i * 2.4; var s := 1.0 if i % 2 else -1.0
				Mounts._ell(0.09, 0.09, 0.09, pm, Vector3(s * br * 0.92 * cos(a * 0.3), by + br * 0.5 * sin(a), bl * (0.7 - i * 0.22)), gg)
		"stripe":
			for i in 4:
				var tm := MeshInstance3D.new(); var tr := TorusMesh.new(); tr.inner_radius = br * 1.01 - 0.035; tr.outer_radius = br * 1.01 + 0.035; tm.mesh = tr
				tm.material_override = pm; tm.position = Vector3(0, by, bl * (0.5 - i * 0.33)); tm.rotation.x = PI / 2.0; gg.add_child(tm)
		"socks":
			for kn in R.kn:
				for ch in kn.get_children():
					if ch is MeshInstance3D: ch.material_override = pm; break
		"blaze":
			if R.has("head"): Mounts._ell(br * 0.16, br * 0.3, P.head * 0.4, pm, Vector3(0, br * 0.3, P.head * 0.45), R.head)
		"mask":
			if R.has("head"): Mounts._ell(br * 0.52, br * 0.3, P.head * 0.3, pm, Vector3(0, 0.05, P.head * 0.42), R.head)
	if R.has("head") and (G.eye != EYE[0] or G.eg):
		var em := Mounts._m(Color(G.eye))
		if G.eg: em.emission_enabled = true; em.emission = Color(G.eye); em.emission_energy_multiplier = 2.0
		for s in [-1.0, 1.0]: Mounts._ell(0.045, 0.045, 0.045, em, Vector3(s * br * 0.43, 0.06, P.head * 0.46), R.head)
	for w in R.wings:
		var wsc: float = G.wing
		w.scale = Vector3(wsc, wsc, wsc)
		match int(G.ws):
			1: w.scale.z *= 1.3
			2: w.scale.x *= 1.2; w.scale.z *= 0.8
			3: w.scale.z *= 0.9
		if G.glow != "":
			var wi = w.get_child(0)
			if wi is MeshInstance3D:
				var m: StandardMaterial3D = wi.material_override.duplicate(); m.emission_enabled = true; m.emission = Color(G.glow); m.emission_energy_multiplier = 0.7; wi.material_override = m
	if R.has("horn"): R.horn.scale = Vector3.ONE * float(G.horn)
	if R.has("tail"): R.tail.scale = Vector3.ONE * float(G.tail)
	var mc := Mounts._m(Color(c.get("mane", "#ffffff")))
	if int(G.crest) and R.has("neck"):
		for i in int(G.crest) + 1:
			var cn := Mounts._cyl(0.05, 0.0, 0.2 + 0.08 * int(G.crest), mc, Vector3(0, P.neck * (0.35 + i * 0.28), -br * 0.4), R.neck, 4); cn.rotation.x = -0.5
	if int(G.spk) and not pack:
		for i in 3 + int(G.spk): Mounts._cyl(0.06, 0.0, 0.18 + 0.05 * int(G.spk), mc, Vector3(0, by + br * 0.98, bl * (0.6 - i * 0.3)), gg, 4)
	if G.glow != "" and not pack:
		var gm := StandardMaterial3D.new(); gm.albedo_color = Color(Color(G.glow), 0.18); gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var gl := Mounts._ell(br * 0.8, br * 0.8, bl * 0.75, gm, Vector3(0, by, 0), gg)
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gg.scale.x *= float(G.bw)
	var k := 0.55 + 0.45 * grow(g, c)
	if k < 1.0: R.root.scale *= k; R.sc = float(R.sc) * k


# ---------------------------------------------------------------- pairing

static func all(g) -> Array:
	var C: Dictionary = g.mounts.rhc(); var out: Array = []
	for k in ["horse", "beast"]:
		for i in C[k].size(): out.append({"c": C[k][i], "k": k, "i": i})
	return out


static func find(g, id) -> Dictionary:
	for o in all(g):
		if o.c.id == id: return o
	return {}


## 1: they belong together; 2: a rare cross between two families; 0: no
static func compat(a: Dictionary, b: Dictionary) -> int:
	if a.sp == b.sp: return 1
	var fa: String = F[a.sp][0]; var fb: String = F[b.sp][0]
	if fa == fb: return 1
	for p in X:
		var A := [a.sp, fa]; var B := [b.sp, fb]
		if (p[0] in A and p[1] in B) or (p[1] in A and p[0] in B): return 2
	return 0


static func cost(a: Dictionary, b: Dictionary) -> int:
	return 200 + 60 * (Mounts.rar(a.sp) + Mounts.rar(b.sp)) + 40 * max(int(genes(a).gen), int(genes(b).gen))


static func _room(g, sp: String) -> bool:
	return (Mounts.SP[sp].st == "horse" and g.mounts.room("horse")) or g.mounts.room("beast")


## what stands in the way of pairing a and b (empty when they can)
static func check(g, a, b) -> Array:
	var R: Array = []
	if a == null or b == null: return ["Choose two creatures."]
	if a.id == b.id: return ["Choose two different creatures."]
	if compat(a, b) == 0: R.append("%s and %s cannot have young together." % [an(Mounts.SP[a.sp].n, true), an(Mounts.SP[b.sp].n)])
	for c in [a, b]:
		var G := genes(c)
		if not grown(g, c): R.append(c.name + " is still growing.")
		if float(c.get("bond", 0.0)) < 0.2: R.append("%s does not trust you enough yet (bond 20%% needed, it has %d%%)." % [c.name, roundi(float(c.get("bond", 0.0)) * 100)])
		if float(G.get("rest", -1.0)) > day(g): R.append(c.name + " is resting until tomorrow.")
	var pa = a.gn.get("p"); var pb = b.gn.get("p")
	if (pa is Array and b.id in pa) or (pb is Array and a.id in pb): R.append("A parent and its own young cannot be paired.")
	if pa is Array and pb is Array and pa[0] == pb[0] and pa[1] == pb[1]: R.append("Two young of the same pair cannot be paired.")
	if R.is_empty():
		if not _room(g, a.sp) and not _room(g, b.sp): R.append("There is no free stall for the young one.")
		if g.player.coins < cost(a, b): R.append("Feed and care cost %d coins." % cost(a, b))
	return R


static func ped(g) -> Dictionary:
	var B = g.prog.get("brd")
	if not (B is Dictionary): B = {"n": 0, "ped": {}}; g.prog.brd = B
	if not (B.get("ped") is Dictionary): B.ped = {}
	return B


static func ped_put(g, c: Dictionary) -> Dictionary:
	var G := genes(c)
	var e := {"n": c.name, "sp": c.sp, "p": G.p, "g": G.gen, "br": G.br, "mk": marks(g, c), "t": G.tmp}
	ped(g).ped[c.id] = e
	return e


static func _mix(R: RandomNumberGenerator, x: String, y: String) -> String:
	var t := R.randf()
	if t < 0.3: return x
	if t < 0.6: return y
	return "#" + Color(x).lerp(Color(y), 0.35 + R.randf() * 0.3).to_html(false)


## the young one: worked out once, from the parents and a counter saved with the game, so a reload can't reroll it
static func make(g, a: Dictionary, b: Dictionary) -> Dictionary:
	var B := ped(g); var R := rng(str(a.id) + "|" + str(b.id) + "|" + str(B.n))
	var ga := genes(a); var gb := genes(b)
	var pick := func(x, y): return x if R.randf() < 0.5 else y
	var sp: String = pick.call(a.sp, b.sp)
	var S0: Dictionary = Mounts.SP[sp]
	var bra = breed_of(g, a); var brb = breed_of(g, b)
	var same = bra if bra != null and brb != null and bra.id == brb.id and bra.sp == sp else null
	var bs := base(sp, same)
	var st := {}; var mut: Array = []
	for k in K:
		if bs[k] <= 0: st[k] = 0; continue
		var av: float = ga.st[k] if int(ga.st.get(k, 0)) > 0 else bs[k]
		var bv: float = gb.st[k] if int(gb.st.get(k, 0)) > 0 else bs[k]
		st[k] = roundi(clampf((av + bv) / 2.0 * 0.75 + bs[k] * 0.25 + (R.randf() - 0.5) * 10.0, bs[k] - 15, bs[k] + 18))
	var sr: Array = S0.spd; var jr: Array = S0.jmp
	var inh := func(x: float, y: float, rg: Array) -> float:
		var mid: float = (rg[0] + rg[1]) / 2.0
		return snappedf(clampf((x + y) / 2.0 * 0.75 + mid * 0.25 + (R.randf() - 0.5) * (rg[1] - rg[0]) * 0.3, rg[0] * 0.97, rg[1] * 1.03), 0.01)
	var ax: float = float(a.spd) if a.sp == sp else (sr[0] + sr[1]) / 2.0
	var bx: float = float(b.spd) if b.sp == sp else (sr[0] + sr[1]) / 2.0
	var aj: float = float(a.jmp) if a.sp == sp else (jr[0] + jr[1]) / 2.0
	var bj: float = float(b.jmp) if b.sp == sp else (jr[0] + jr[1]) / 2.0
	var tm: PackedStringArray = F[sp][2].split(",")
	var tr := R.randf()
	var tmp: String = ga.tmp if tr < 0.4 else (gb.tmp if tr < 0.8 else tm[R.randi() % tm.size()])
	var G := {"v": 1, "pat": "plain" if R.randf() < 0.1 else pick.call(ga.pat, gb.pat), "pc": pick.call(ga.pc, gb.pc), "eye": pick.call(ga.eye, gb.eye), "eg": pick.call(ga.eg, gb.eg),
		"wing": snappedf((ga.wing + gb.wing) / 2.0 + (R.randf() - 0.5) * 0.06, 0.01), "ws": pick.call(ga.ws, gb.ws), "horn": snappedf((ga.horn + gb.horn) / 2.0 + (R.randf() - 0.5) * 0.08, 0.01),
		"tail": snappedf((ga.tail + gb.tail) / 2.0 + (R.randf() - 0.5) * 0.08, 0.01), "crest": pick.call(ga.crest, gb.crest), "spk": pick.call(ga.spk, gb.spk), "glow": pick.call(ga.glow, gb.glow),
		"bw": snappedf((ga.bw + gb.bw) / 2.0 + (R.randf() - 0.5) * 0.04, 0.01), "tmp": tmp, "st": st, "mut": mut, "gen": max(int(ga.gen), int(gb.gen)) + 1, "p": [a.id, b.id], "br": null, "bd": day(g), "gt": 0.0}
	if int(G.crest) and R.randf() < 0.25: G.crest = mini(3, int(G.crest) + 1)
	if int(G.spk) and R.randf() < 0.25: G.spk = mini(3, int(G.spk) + 1)
	var coat := _mix(R, a.coat, b.coat); var mane := _mix(R, a.mane, b.mane)
	var size := snappedf(clampf((float(a.get("size", 1.0)) + float(b.get("size", 1.0))) / 2.0 + (R.randf() - 0.5) * 0.06, 0.85, 1.15), 0.01)
	var spd: float = inh.call(ax, bx, sr); var jmp: float = inh.call(aj, bj, jr)
	# parents pass on the mutations they carry, half the time each (most of the time if both carry it)
	var seen := {}
	for x in ga.mut + gb.mut:
		if seen.has(x): continue
		seen[x] = true
		if R.randf() < (0.85 if x in ga.mut and x in gb.mut else 0.45): mut.append(x)
	if R.randf() < 0.06 or g.mounts.force_mut != "":
		var ks: Array = MUT.keys().filter(func(q): return not q in mut)
		var nx: String = g.mounts.force_mut if g.mounts.force_mut != "" else (ks[R.randi() % ks.size()] if not ks.is_empty() else "")
		if nx != "" and not nx in mut: mut.append(nx); G.newMut = nx
	if "albino" in mut: coat = "#f4f2ee"; mane = "#ffffff"
	elif "melan" in mut: coat = "#1a181c"; mane = "#3a3640"
	if "aurora" in mut and G.glow == "": G.glow = ["#7af0d0", "#b08aff", "#ffd070"][R.randi() % 3]
	if "stareye" in mut:
		G.eg = 1
		if G.eye == EYE[0]: G.eye = EYE[2]
	if "great" in mut: G.wing = minf(1.3, G.wing + 0.12)
	if "longhorn" in mut: G.horn = minf(1.5, G.horn + 0.25); G.crest = maxi(int(G.crest), 2)
	if "giant" in mut: size = minf(1.2, size + 0.08)
	if "fleet" in mut: spd = snappedf(minf(sr[1] * 1.06, spd + 0.06), 0.01)
	if G.has("newMut") and R.randf() < 0.5:
		var ks2: Array = K.filter(func(q): return bs[q] > 0)
		var k2: String = ks2[R.randi() % ks2.size()]
		st[k2] = mini(bs[k2] + 24, int(st[k2]) + 6)
	if same != null:
		G.br = same.id
		for m in same.sig:
			var xy: PackedStringArray = m.split(":")
			match xy[0]:
				"pat": G.pat = xy[1]
				"wing": G.ws = WS.find(xy[1])
				"glow": if G.glow == "": G.glow = ga.glow if ga.glow != "" else (gb.glow if gb.glow != "" else "#7af0d0")
				"eyes": G.eg = 1
				"crest": G.crest = maxi(2, int(G.crest))
				"spikes": G.spk = maxi(2, int(G.spk))
	G.wing = clampf(G.wing, 0.8, 1.3); G.horn = clampf(G.horn, 0.7, 1.5); G.tail = clampf(G.tail, 0.7, 1.3); G.bw = clampf(G.bw, 0.9, 1.1)
	return {"id": "b%x%x" % [hash(str(a.id) + str(b.id) + str(B.n)) & 0xffffffff, int(B.n)], "sp": sp, "name": "Young " + S0.n, "coat": coat, "mane": mane,
		"spd": spd, "jmp": jmp, "size": size, "bond": 0.1, "gn": G, "born": Time.get_unix_time_from_system()}


## is this young one the start of a new breed? three shared marks held for three generations, one of them a true oddity
static func new_breed(g, ch: Dictionary, a: Dictionary, b: Dictionary):
	var B := ped(g); var G: Dictionary = ch.gn
	if G.br != null or int(G.gen) < 3: return null
	var mk := marks(g, ch); var ma := marks(g, a); var mb := marks(g, b)
	var gp := func(id) -> Array:
		var e = B.ped.get(id)
		if e == null or not (e.get("p") is Array): return []
		return [B.ped.get(e.p[0]), B.ped.get(e.p[1])].filter(func(q): return q != null)
	var ga: Array = gp.call(a.id); var gb: Array = gp.call(b.id)
	if ga.is_empty() or gb.is_empty(): return null
	var held: Array = mk.filter(func(m): return m in ma and m in mb and ga.any(func(e): return m in e.get("mk", [])) and gb.any(func(e): return m in e.get("mk", [])))
	if held.size() < 3 or not held.any(func(m): return m.begins_with("mut:") or m == "glow" or m == "eyes"): return null
	var sig: Array = held.slice(0, 4); sig.sort()
	var key: String = ch.sp + "|" + ",".join(sig)
	for id in records(g):
		if records(g)[id].key == key: return null
	return {"sig": sig, "key": key}


static func breed_make(g, ch: Dictionary, found: Dictionary, nm: String) -> Dictionary:
	var W := records(g)
	var id := "br%x" % (hash(found.key) & 0xffffffff)
	var R := rng(found.key)
	var ks: Array = K.filter(func(q): return can(ch.sp, q))
	var up: Array = [ks[R.randi() % ks.size()]]
	var u2: String = ks[R.randi() % ks.size()]
	if u2 != up[0]: up.append(u2)
	var rest: Array = ks.filter(func(q): return not q in up)
	var dn: String = rest[R.randi() % rest.size()]
	var B := ped(g)
	var par: Array = ch.gn.p.map(func(p): return B.ped.get(p, {}).get("n", "an unnamed parent"))
	W[id] = {"id": id, "key": found.key, "n": nm, "sp": ch.sp, "sig": found.sig, "up": up, "dn": dn, "by": Chars.me().get("name", "you"), "day": day(g), "first": ch.id, "par": par,
		"desc": "%s line known by %s. Bred over %d generations from %s. Its kind runs to %s, and gives up some %s." % [an(Mounts.SP[ch.sp].n, true), ", ".join(found.sig.map(func(m): return mark_name(m))),
			int(ch.gn.gen), " and ".join(par), " and ".join(up.map(func(k): return KN[k].to_lower())), KN[dn].to_lower()]}
	ch.gn.br = id
	ped_put(g, ch)
	g.life.breeds = int(g.life.get("breeds", 0)) + 1
	return W[id]


static func breed_name(ch: Dictionary) -> String:
	var R := rng(str(ch.id) + "name")
	return BNAMES[R.randi() % BNAMES.size()] + BNAMES2[R.randi() % BNAMES2.size()] + " " + Mounts.SP[ch.sp].n


## pair two creatures; returns {ok, msg, ch, found, breed}
static func go(g, ida, idb) -> Dictionary:
	var A := find(g, ida); var Bq := find(g, idb)
	if A.is_empty() or Bq.is_empty(): return {"ok": false, "msg": "Choose two creatures."}
	var a: Dictionary = A.c; var b: Dictionary = Bq.c
	var bad := check(g, a, b)
	if not bad.is_empty(): return {"ok": false, "msg": bad[0]}
	var B := ped(g)
	ped_put(g, a); ped_put(g, b)
	for id in (a.gn.p if a.gn.p is Array else []) + (b.gn.p if b.gn.p is Array else []):
		var o := find(g, id)
		if not o.is_empty(): ped_put(g, o.c)
	var ch := make(g, a, b)
	if not find(g, ch.id).is_empty(): return {"ok": false, "msg": "That pairing has already been made."}
	var where: String = g.mounts.store(ch)
	if where == "": return {"ok": false, "msg": "There is no free stall."}
	g.player.coins -= cost(a, b); B.n = int(B.n) + 1
	a.gn.rest = day(g) + 1.0; b.gn.rest = day(g) + 1.0
	ped_put(g, ch)
	var found = new_breed(g, ch, a, b)
	var made = null
	if found != null: made = breed_make(g, ch, found, breed_name(ch))
	g.life.bred = int(g.life.get("bred", 0)) + 1
	Sfx.play("stairs")
	var msg := "A young %s is born in your %s." % [Mounts.SP[ch.sp].n, where]
	if ch.gn.has("newMut"): msg += " A mutation: " + MUT[ch.gn.newMut] + "."
	if made != null: msg += " A new breed: the " + made.n + "!"
	return {"ok": true, "msg": msg, "ch": ch, "found": found, "breed": made}


## the young grow up: two days, or 40 minutes of play (brdGrowTick)
static func grow_tick(g, el: float) -> void:
	for o in all(g):
		var G = o.c.get("gn")
		if G is Dictionary and G.get("bd") != null and not grown(g, o.c):
			G.gt = float(G.get("gt", 0.0)) + el / 2400.0
			if grown(g, o.c):
				if str(o.c.name).begins_with("Young "): o.c.name = str(o.c.name).substr(6)
				g.say("The %s is grown. It can carry you now." % o.c.name, Color("#7de07d"))
