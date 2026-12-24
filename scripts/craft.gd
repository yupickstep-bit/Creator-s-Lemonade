extends Control
## The Crafting Table and materials (ports of MATS/MLINES, rollMat, addMat and the Pouch, partCraft/mixMat,
## craftEval, cstApply/CSTAT stat points, craftDo, the Smithing gates SMREQ/smMax, matPrice and the
## Material Trader). Weapons are built from parts: a Head decides what it shoots, a Guard adds movement and
## an element, a Grip is required, and Charms add effects. Each part can mix up to 3 materials and you
## can paint its 16x16 pixels.

const POUCHMAX := 24
const PSTACK := 99
const MAXPM := 3
const SMREQ := [1, 2, 4, 7, 10, 14, 19, 25]
const CMAXINF := [1, 1, 2, 2, 3, 3, 4, 4, 4]
const CMAXMOD := [1, 1, 2, 2, 3, 3, 4, 4, 4]
const CMAXFX := [1, 1, 2, 2, 3, 3, 4, 4, 4]
const CPTS := [2, 3, 4, 6, 8, 11, 14, 18]
const CSTAT := {"dmg": {"n": "Damage", "per": 0.05, "c": "#ff8a6a"}, "spd": {"n": "Attack speed", "per": 0.04, "c": "#7fd8ff"},
	"crit": {"n": "Crit chance", "per": 0.02, "c": "#ffd34d", "max": 50}, "critd": {"n": "Crit damage", "per": 0.1, "c": "#ffa040"},
	"size": {"n": "Size", "per": 0.04, "c": "#9fe870"}, "ls": {"n": "Lifesteal", "per": 0.005, "c": "#ff6a8a"}}
const PARTK := {
	"head": {"n": "Head", "role": ["body"], "d": "The business end. It decides what the weapon can shoot and most of its power.", "need": 1},
	"guard": {"n": "Guard", "role": ["core"], "d": "The crossguard or core. It decides how shots move and adds an element.", "need": 0},
	"grip": {"n": "Grip", "role": ["body", "core"], "d": "The handle. It adds a little power, and strong grips make the weapon swift.", "need": 1},
	"charm": {"n": "Charm", "role": ["infuse"], "d": "Small charms hung on the weapon. Each adds an effect. Better weapons hold more.", "need": 0}}
const PSTEPS := ["head", "guard", "grip", "charm", "build"]
const SLASH := [[1.0, "Normal", 0], [1.35, "Wide", 1], [1.7, "Huge", 3], [2.1, "Colossal", 5]]
const MELEE := ["slash", "dagger", "whip", "hammer"]
const PATFAM := {"slash": "blade", "dagger": "blade", "whip": "blade", "boomerang": "axe", "hammer": "axe", "spear": "spear", "bolt": "orb", "beam": "orb",
	"chain": "orb", "meteor": "orb", "nova": "orb", "aura": "orb", "orbit": "orb", "siphon": "orb", "flask": "orb", "scatter": "bow", "bow": "bow", "shuriken": "axe"}
const PTPL := {"head": {
	"blade": [[8, 7], [9, 6], [10, 5], [11, 4], [12, 3], [13, 2], [14, 1], [9, 7], [10, 6], [11, 5], [12, 4], [13, 3], [8, 8], [9, 8]],
	"axe": [[8, 7], [9, 6], [10, 5], [11, 4], [12, 3], [10, 2], [11, 2], [12, 1], [13, 1], [13, 2], [14, 2], [14, 3], [14, 4], [13, 4], [13, 5], [12, 5]],
	"spear": [[8, 7], [9, 6], [10, 5], [11, 4], [12, 3], [13, 2], [12, 1], [13, 1], [14, 1], [14, 0], [15, 0], [14, 2]],
	"orb": [[9, 6], [10, 5], [11, 4], [11, 2], [12, 2], [13, 2], [11, 3], [12, 3], [13, 3], [11, 1], [12, 1], [13, 1], [10, 2], [14, 2], [12, 0], [12, 4]],
	"bow": [[13, 1], [14, 2], [14, 3], [14, 4], [14, 5], [13, 6], [12, 7], [11, 8], [10, 9], [9, 10], [8, 10], [12, 0], [11, 1], [10, 1]]},
	"guard": [[5, 8], [6, 8], [7, 8], [7, 9], [7, 10], [6, 7], [8, 9], [9, 10], [4, 7]],
	"grip": [[6, 9], [5, 10], [4, 11], [3, 12], [5, 9], [4, 10], [3, 11]],
	"charm": [[1, 14], [2, 14], [1, 13], [2, 13], [2, 15]]}

var g
var font: Font
var MATS: Array = []
var MATI := {}
var WBASE := {}
var MODS := {}
var mode := "craft"       # craft | trade | guide
var C := {}               # the craft in progress
var buttons: Array = []
var hover := -1
var msg := ""
var msg_c := Color("#ffcf8a")
var paint := true
var scroll := 0


func _ready() -> void:
	font = UIFont.body()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := FileAccess.open("res://data/mats.json", FileAccess.READ)
	if f:
		var d: Dictionary = JSON.parse_string(f.get_as_text())
		MATS = d.MATS; WBASE = d.WBASE; MODS = d.MODS
		for m in MATS: MATI[m.id] = m
		Lands.add_mats(self)   # the eleven new lands' materials
		Wyrm.setup(self)   # the Wyrmreach's own materials (Part 40)
		Wands.setup_mats(self)
		Gates.setup_mats(self)   # Gatestones and the gate themes' materials (data/gates/materials.json)
		YornBeasts.setup_mats(self)   # the Great Beasts' yornhearts (data/yornlands.json, loot)
	C = craft_new()


func open(m: String) -> void:
	mode = m; msg = ""; scroll = 0
	visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	g.save_now()


func _process(_dt: float) -> void:
	if visible: queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE, KEY_E, KEY_G]:
		close(); get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- materials and the Pouch

func shop_f() -> float: return g.stations.shop_f()
func mat_price(m: Dictionary) -> int: return roundi(30.0 * shop_f() * pow(2.2, m.t) * (6.0 if m.rar >= 6 else 1.0))
func part_cost(m: Dictionary) -> int: return roundi(25.0 * shop_f() * (1.0 + m.rar * 0.7))


func smith_level() -> int:
	return 1 + int(g.prog.get("lv", {}).get("a", {}).get("smith", 0))


## the rarest material your Smithing lets you work
func sm_max() -> int:
	var L := smith_level(); var r := 0
	for i in SMREQ.size():
		if L >= SMREQ[i]: r = i
	return r


func pouch_used(ex := "") -> int:
	var n := 0
	for k in g.player.mats:
		if k != ex and g.player.mats[k] > 0: n += int(ceil(g.player.mats[k] / float(PSTACK)))
	return n


func pouch_room(id: String) -> int:
	var c: int = g.player.mats.get(id, 0)
	return max(0, (POUCHMAX - pouch_used(id)) * PSTACK - c)


func add_mat(id: String, n := 1) -> int:
	var k: int = mini(n, pouch_room(id))
	if k > 0: g.player.mats[id] = g.player.mats.get(id, 0) + k
	if k < n: g.say("Your Pouch is full: %d %s left behind. Craft, sell or store some in the Vault." % [n - k, MATI[id].n], Color("#ff9a7a"))
	return k


## which land's materials the Depths give at this floor (the wild lands come with the open world)
func depth_land(f: int) -> String:
	var order := ["plains", "forest", "frost", "desert", "hell", "shattered", "divine"]
	return order[mini(order.size() - 1, (max(1, f) - 1) / 10)]


## one material: lower tiers much commoner, tiers above the level cap rare (port of rollMat)
func roll_mat(lv: float, bk: String) -> Dictionary:
	var L: Array = MATS.filter(func(m): return m.b == bk and m.line != "trophy")
	if L.is_empty(): L = MATS.filter(func(m): return m.b == "plains" and m.line != "trophy")
	var cap := lv / 14.0
	var w: Array = L.map(func(m): return pow(0.42, m.t) * (1.0 if m.t <= cap else 0.04))
	var T := 0.0
	for v in w: T += v
	var r := randf() * T
	for i in L.size():
		r -= w[i]
		if r <= 0.0: return L[i]
	return L[0]


## materials from a kill: 5% (15% from elders, more with luck); bosses always drop a few and sometimes a trophy
func on_kill(e) -> void:
	var f: int = g.floor_n
	var bk := depth_land(f)
	var lv: float = WBASE[bk].lv + (f % 10) * 3
	if g.in_cave:
		bk = g.cave.bk if WBASE.has(g.cave.bk) else "plains"
		lv = float(g.cave.lv)
	elif g.in_wild:
		bk = Wild.land_at(e.x, e.z)
		if bk == "sea" or not WBASE.has(bk): bk = "plains"
		lv = float(e.get_meta("lv", g.floor_n))
	var boss: bool = e.m.get("boss", false)
	var luck: float = g.player.st.get("luck", 0.0)
	var n := 0
	if boss: n = 2 + randi() % 2
	elif randf() < (0.15 if e.m.get("elder", false) else 0.05) * e.worth * (1.0 + luck * 0.3) * (1.8 if g.in_cave else 1.0): n = 1
	for k in n:
		var m := roll_mat(lv + (10.0 if boss else 0.0), bk)
		if add_mat(m.id) > 0: g.got(m.n, Color(DB.RC[mini(m.rar, 9)]))
	if boss and randf() < 0.35:
		var tro: Array = MATS.filter(func(m): return m.b == bk and m.line == "trophy" and m.t <= mini(4, ((f % 10) / 2) if not g.in_wild else int(lv - WBASE[bk].lv) / 4))
		if not tro.is_empty():
			var t: Dictionary = tro.pick_random()
			if add_mat(t.id) > 0: g.got(t.n, Color(DB.RC[mini(t.rar, 9)]))


func on_chest(tier: int) -> void:
	var f: int = g.floor_n
	var bk := depth_land(f)
	for k in 1 + tier + (randi() % 2):
		var m := roll_mat(WBASE[bk].lv + (f % 10) * 3 + tier * 8, bk)
		if add_mat(m.id) > 0: g.got(m.n, Color(DB.RC[mini(m.rar, 9)]))


# ---------------------------------------------------------------- crafting (port of craftNew, mixMat, partCraft, craftEval, craftDo)

func craft_new() -> Dictionary:
	var px := {}
	for k in ["head", "guard", "grip", "charm"]:
		var a: Array = []; a.resize(256); px[k] = a
	return {"step": "head", "mats": {"head": [], "guard": [], "grip": [], "charm": []}, "px": px,
		"sel": {"head": null, "guard": null, "grip": null, "charms": []}, "pat": "", "mods": [], "fx": [], "name": "", "cst": {}, "slash": 0}


func mix_mat(ms: Array) -> Dictionary:
	if ms.size() == 1: return ms[0]
	var A: Dictionary = ms[0].duplicate()
	var uq := func(L: Array) -> Array:
		var o: Array = []
		for x in L:
			if not x in o: o.append(x)
		return o
	var pats: Array = []; var mods: Array = []; var fx: Array = []; var els: Array = []
	for m in ms:
		pats += m.pats; mods += m.mods; fx += m.fx
		if m.el != null: els.append(m.el)
	A.n = " + ".join(ms.map(func(m): return m.n))
	A.pats = uq.call(pats); A.mods = uq.call(mods); A.fx = uq.call(fx); A.els = uq.call(els)
	A.el = els[0] if not els.is_empty() else null
	A.t = ms.map(func(m): return m.t).max(); A.rar = ms.map(func(m): return m.rar).max()
	A.lv = ms.map(func(m): return m.lv).max() + ms.size() - 1
	return A


func part_mat(p: Dictionary) -> Dictionary:
	return mix_mat(p.mats.map(func(id): return MATI[id]))


func part_of(id):
	for p in g.player.parts:
		if p.id == id: return p
	return null


## fill a part's drawing with its starting shape, in the material's colours
func tpl_fill(k: String) -> void:
	var ids: Array = C.mats[k]
	var m = MATI.get(ids[0]) if not ids.is_empty() else null
	var c: String = m.c if m else "#c8c4bc"
	var base := Color(c)
	var hi := Tex.shade_c(c, 55); var dk := Tex.shade_c(c, -45)
	var pts: Array
	if k == "head":
		var fam: String = PATFAM.get(m.pats[0] if m and not m.pats.is_empty() else "slash", "blade")
		pts = PTPL.head[fam]
	else: pts = PTPL[k]
	var a: Array = C.px[k]
	a.fill(null)
	for i in pts.size():
		var col := hi if i % 5 == 0 else (dk if i % 3 == 0 else base)
		a[pts[i][1] * 16 + pts[i][0]] = col.to_html(false)


func forge_part() -> void:
	var k: String = C.step
	var ms: Array = C.mats[k].map(func(id): return MATI[id])
	if ms.is_empty(): return
	for m in ms:
		if g.player.mats.get(m.id, 0) < 1: say("You have no %s left." % m.n); return
		if m.rar > sm_max(): say("You need Smithing level %d to work %s materials. Raise Smithing on the Level Up page (inventory, {key:inv})." % [SMREQ[m.rar], DB.RN[m.rar]]); return
	var M := mix_mat(ms)
	var cost := 0
	for m in ms: cost += part_cost(m)
	if g.player.coins < cost: say("You need %d coins." % cost); return
	if not C.px[k].any(func(v): return v != null): tpl_fill(k)
	g.player.coins -= cost
	for m in ms:
		g.player.mats[m.id] -= 1
		if g.player.mats[m.id] <= 0: g.player.mats.erase(m.id)
	g.part_uid += 1
	var p := {"id": g.part_uid, "kind": k, "mats": ms.map(func(m): return m.id), "px": C.px[k].duplicate(), "rar": M.rar, "lv": M.lv}
	g.player.parts.append(p)
	C.mats[k] = C.mats[k].filter(func(id): return g.player.mats.get(id, 0) > 0)
	if k == "charm":
		if C.sel.charms.size() < 4: C.sel.charms.append(p.id)
	else: C.sel[k] = p.id
	Sfx.play("chest", -6.0)
	say("You forged a %s %s." % [M.n, PARTK[k].n.to_lower()], Color(DB.RC[mini(M.rar, 9)]))


## everything the chosen parts allow (port of craftEval)
func craft_eval() -> Dictionary:
	var H = part_of(C.sel.head); var G = part_of(C.sel.guard); var R = part_of(C.sel.grip)
	if H == null or R == null: return {"ok": false}
	var ch: Array = C.sel.charms.map(func(id): return part_of(id)).filter(func(p): return p != null)
	var main: Array = [H, G, R].filter(func(p): return p != null)
	var rar: int = main.map(func(p): return p.rar).min()
	var uq := func(L: Array) -> Array:
		var o: Array = []
		for x in L:
			if not x in o: o.append(x)
		return o
	var pats: Array = part_mat(H).pats + (part_mat(G).pats if G else [])
	pats = uq.call(pats).filter(func(p): return DB.PATS.has(p))
	var mods: Array = []
	for p in main: mods += part_mat(p).mods
	mods = uq.call(mods)
	var fx: Array = []
	for p in ch: fx += part_mat(p).fx
	if G: fx += part_mat(G).fx
	fx = uq.call(fx).filter(func(k): return DB.FXD.has(k))
	var els: Array = []
	for p in main + ch:
		var pm := part_mat(p)
		els += pm.get("els", [pm.el] if pm.el != null else [])
	els = uq.call(els.filter(func(e): return e != null))
	if rar == 7: els = uq.call(["holy"] + els)
	if rar == 6: els = uq.call(["fire", "void"] + els)
	els = els.slice(0, 3 if rar >= 6 else 2)
	var F: float = (H.lv * 2.0 + R.lv + (G.lv if G else R.lv)) / 4.0
	var pts := 0
	for p in main + ch.slice(0, CMAXINF[rar]):
		for id in p.mats: pts += CPTS[mini(7, MATI[id].rar)]
	return {"ok": true, "H": H, "G": G, "R": R, "ch": ch, "rar": rar, "pats": pats, "mods": mods, "fx": fx, "els": els, "F": F,
		"swift": part_mat(R).t >= 3, "maxInf": CMAXINF[rar], "maxMod": CMAXMOD[rar], "maxFx": CMAXFX[rar],
		"cost": roundi(40.0 * shop_f() * (1.0 + rar * 0.8)), "pts": pts}


func cst_used() -> int:
	var n := 0
	for k in C.cst: n += C.cst[k]
	return n


## put the weapon together (port of craftDo + cstApply)
func craft_do() -> void:
	var E := craft_eval()
	if not E.ok or C.pat == "": return
	var p = g.player
	if p.coins < E.cost: say("You need %d coins." % E.cost); return
	if p.bag.size() >= p.BAGMAX: say("Your pack is full."); return
	var used: Array = [E.H, E.G, E.R] + E.ch.slice(0, E.maxInf)
	used = used.filter(func(x): return x != null)
	p.parts = p.parts.filter(func(x): return not x in used)
	p.coins -= E.cost
	var tr: Array = C.mods.filter(func(k): return k in ["pierce", "multi", "big", "swift"])
	if E.swift and not "swift" in tr: tr.append("swift")
	var P: Dictionary = DB.PATS[C.pat]
	var name: String = C.name.strip_edges()
	if name == "": name = String(MATI[E.H.mats[0]].n).split(" ")[-1] + " " + P.n
	var art: Array = []; art.resize(256)
	for part in used:
		for i in 256:
			if part.px[i] != null: art[i] = part.px[i]
	var it := {"cat": "atk", "pat": C.pat, "elems": E.els, "traits": tr, "rar": E.rar, "name": name.substr(0, 24), "crafted": true,
		"dmg": roundf(P.dmg * 1.1 * (1.0 + (E.F - 1.0) * 0.12) * (1.0 + E.rar * 0.35)), "cd": P.cd, "crit": P.get("crit", 0.0),
		"ench": C.fx.duplicate(), "sock": [], "mod": "", "homing": "homing" in C.mods and E.rar >= 5, "bounce": "bounce" in C.mods,
		"split": "split" in C.mods, "orbit": "orbit" in C.mods and C.pat != "orbit", "art": art}
	var cs: Dictionary = C.cst
	if cst_used() > 0:
		it.dmg = roundf(it.dmg * (1.0 + CSTAT.dmg.per * cs.get("dmg", 0)))
		it.cs = {"spd": CSTAT.spd.per * cs.get("spd", 0), "crit": min(1.0, CSTAT.crit.per * cs.get("crit", 0)), "critd": CSTAT.critd.per * cs.get("critd", 0),
			"size": CSTAT.size.per * cs.get("size", 0), "ls": CSTAT.ls.per * cs.get("ls", 0)}
	if C.pat in MELEE and E.rar >= SLASH[C.slash][2]: it.slash_mul = SLASH[C.slash][0]
	# a crafted caster (bolt, beam, chain, nova...) is a wand: it holds more gems (rWandSlots)
	if PATFAM.get(C.pat, "") == "orb": it.wand = true
	p.bag.append(it)
	g.quests.life_add("crafted")
	Sfx.play("stairs")
	say("Crafted: %s (%s %s)" % [it.name, DB.RN[mini(it.rar, 9)], P.n], Color(DB.RC[mini(it.rar, 9)]))
	var keep: Dictionary = C.px
	C = craft_new(); C.px = keep


func say(t: String, c := Color("#ffcf8a")) -> void:
	msg = Final.keys(t); msg_c = c


# ---------------------------------------------------------------- the screen

func _txt(p: Vector2, s: String, size: int, c: Color, center := false) -> void:
	if center: p.x -= UIFont.at(size).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	UIKit.note(self, p, s, size)
	UIFont.text(self, p, s, size, c, 4, 0.8)


func _btn(r: Rect2, label: String, act: String, arg = null, on := true, hot := false, col := Color.WHITE) -> void:
	var i := buttons.size()
	buttons.append({"rect": UIKit.to_screen(self, r), "act": act, "arg": arg, "on": on})   # its click area where it really lands
	UIKit.button(self, r, label, on, hot, hover == i and on, 13, col if col != Color.WHITE else Color(0, 0, 0, 0))


func mat_icon(m: Dictionary, r: Rect2) -> void:
	UIKit.well(self, r, 0.95)
	draw_texture_rect(ItemArt.soft(icon_tex(m)), r.grow(-r.size.x * 0.08), false)
	draw_rect(r, Color(DB.RC[mini(m.rar, 9)]), false, 1.5)


static var _icons := {}
## the art pack's icon of the material; else its 12x12 pixel icon from its line's shape (port of matIcon), outlined in dark
static func icon_tex(m: Dictionary) -> Texture2D:
	if _icons.has(m.id): return _icons[m.id]
	var pk := ItemArt.mat_icon(str(m.id))   # the art pack's icon of this material (Batch 5)
	if pk != null: _icons[m.id] = pk; return pk
	var D: Dictionary = DB_MSH.get_mats()
	var real := Art.mat_icon(str(D.MSHAPE.get(m.line, "gem")), Color(m.c)) as ImageTexture   # the original's drawn shape, in the material's colour
	if real != null: _icons[m.id] = real; return real
	var G: Array = D.MSH.get(D.MSHAPE.get(m.line, "gem"), D.MSH.gem)
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	var base := Color(m.c); var hi := Tex.shade_c(m.c, 60)
	for y in 7:
		for x in 10:
			var ch: String = G[y][x]
			if ch != ".": img.set_pixel(x + 1, y + 3, hi if ch == "+" else base)
	var out := img.duplicate()
	for y in 12:
		for x in 12:
			if img.get_pixel(x, y).a > 0.0: continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var X: int = x + o.x; var Y: int = y + o.y
				if X >= 0 and Y >= 0 and X < 12 and Y < 12 and img.get_pixel(X, Y).a > 0.0:
					out.set_pixel(x, y, Color8(26, 16, 20)); break
	if m.rar >= 6:
		var sc := Color("#fff6c0") if m.rar == 7 else Color("#ff3010")
		out.set_pixel(10, 1, sc); out.set_pixel(1, 1, sc)
	var t := ImageTexture.create_from_image(out)
	_icons[m.id] = t
	return t


func gives(m: Dictionary, k: String) -> String:
	var L: Array = []
	if k == "head" and not m.pats.is_empty(): L.append("Shoots: " + ", ".join(m.pats.filter(func(p): return DB.PATS.has(p)).map(func(p): return DB.PATS[p].n)))
	if not m.mods.is_empty() and k != "charm": L.append("Movement: " + ", ".join(m.mods.map(func(x): return String(MODS[x]).split(":")[0])))
	if not m.fx.is_empty(): L.append("Effect: " + ", ".join(m.fx.filter(func(x): return DB.FXD.has(x)).map(func(x): return DB.FXD[x].n)))
	var els: Array = m.get("els", [m.el] if m.el != null else [])
	if not els.is_empty(): L.append("Element: " + ", ".join(els.map(func(e): return DB.EL[e].n)))
	if k == "grip" and m.t >= 3: L.append("Makes the weapon swift")
	L.append("Power %d" % m.lv)
	return " · ".join(L)


func _draw() -> void:
	if not visible: return
	buttons = []
	var V := size
	draw_rect(Rect2(Vector2.ZERO, V), Color(0, 0, 0, 0.5))
	var R := Rect2(30, 30, V.x - 60, V.y - 60)
	UIKit.panel(self, R)
	var x := R.position.x + 20; var y := R.position.y + 32
	var p = g.player
	var ct := "%d coins · Pouch %d/%d · Smithing %d" % [p.coins, pouch_used(), POUCHMAX, smith_level()]
	_txt(Vector2(R.end.x - 20 - font.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, y), ct, 15, Color("#f6cf4e"))
	if mode != "trade": UIKit.unshrink(self)
	match mode:
		"craft": _draw_craft(R, x, y)
		"trade": UIKit.shrink_begin(self, R); _draw_trade(R, x, y); UIKit.shrink_end(self, R)   # a full Pouch is a long list
		"guide": _draw_guide(R, x, y)
	if msg != "": _txt(Vector2(R.get_center().x, R.end.y - 14), msg, 15, msg_c, true)
	_txt(Vector2(R.position.x + 20, R.end.y - 14), Final.keys("{key:esc} to leave"), 12, Color(1, 1, 1, 0.4))


func _draw_trade(R: Rect2, x: float, y: float) -> void:
	var p = g.player
	_txt(Vector2(x, y), "Material Trader", 24, Color("#c8a040"))
	_txt(Vector2(x, y + 26), "Basic materials for sale. I also buy anything you have found, for a third of its price.", 13, Color("#c9c4d4"))
	var sell: Array = MATS.filter(func(m): return m.b == "plains" and m.t <= 1 and m.line != "trophy")
	y += 50
	for i in sell.size():
		var m: Dictionary = sell[i]
		var r := Rect2(x + (i % 3) * 300, y + (i / 3) * 40, 290, 34)
		mat_icon(m, Rect2(r.position, Vector2(34, 34)))
		_txt(r.position + Vector2(42, 22), m.n, 14, Color(DB.RC[mini(m.rar, 9)]))
		_btn(Rect2(r.end.x - 80, r.position.y + 2, 76, 30), "%d" % mat_price(m), "mbuy", m.id, p.coins >= mat_price(m), true)
	y += int(ceil(sell.size() / 3.0)) * 40 + 20
	_txt(Vector2(x, y), "Sell", 18, Color("#f6cf4e"))
	var own: Array = MATS.filter(func(m): return p.mats.get(m.id, 0) > 0)
	for i in own.size():
		var m: Dictionary = own[i]
		var r := Rect2(x + (i % 3) * 300, y + 12 + (i / 3) * 40, 290, 34)
		mat_icon(m, Rect2(r.position, Vector2(34, 34)))
		_txt(r.position + Vector2(42, 22), "%s ×%d" % [m.n, p.mats[m.id]], 14, Color(DB.RC[mini(m.rar, 9)]))
		_btn(Rect2(r.end.x - 80, r.position.y + 2, 76, 30), "+%d" % roundi(mat_price(m) / 3.0), "msell", m.id)
	if own.is_empty(): _txt(Vector2(x, y + 34), "You have no materials.", 14, Color("#8a8494"))


## the Guide: how crafting works and every material, land by land (port of guideUI); the wheel scrolls
func _draw_guide(R: Rect2, x: float, y: float) -> void:
	_txt(Vector2(x, y), "Guide: materials and crafting", 24, Color("#e8c070"))
	_btn(Rect2(x + maxf(380.0, UIKit.measure("Guide: materials and crafting", 24) + 14), y - 22, 140, 28), "Back to the table", "mode", "craft")
	var intro := ["A Head decides what the weapon shoots, a Guard adds movement and an element, a Grip is required, and Charms add effects.",
		"Mix up to 3 materials into one part: it gets everything each gives, the best rarity of them, and +1 power per extra material.",
		"The weapon's rarity is the weakest of head, guard and grip. Rarer weapons hold more charms, movements and effects.",
		"Smithing (raise it on the Level Up page) limits the rarities you can work: " + ", ".join(range(SMREQ.size()).map(func(i): return "%s %d" % [DB.RN[i], SMREQ[i]]))]
	for i in intro.size(): _txt(Vector2(x, y + 24 + i * 18), intro[i], 13, Color("#c9c4d4"))
	var roleN := {"body": "Head or Grip", "core": "Guard or Grip", "infuse": "Charm", "wand": "Wand-making (the Wand Shop's anvil)"}
	var yy: float = y + 110 - scroll
	var clip := Rect2(R.position.x, y + 92, R.size.x, R.end.y - y - 120)
	for b in WBASE.keys() + ["gate", "yorn"]:
		var L: Array = MATS.filter(func(m): return m.b == b)
		if L.is_empty(): continue
		if yy > clip.position.y and yy < clip.end.y: _txt(Vector2(x, yy), str(NOT_DEEP[b]) if NOT_DEEP.has(b) else "%s  (the Depths: floors %s)" % [WBASE[b].n, _floors_of(b)], 16, Color("#e8c070"))
		yy += 22
		for m in L:
			if yy > clip.position.y and yy < clip.end.y:
				var own: int = g.player.mats.get(m.id, 0)
				mat_icon(m, Rect2(x, yy - 14, 18, 18))
				_txt(Vector2(x + 24, yy), m.n + (" ×%d" % own if own else ""), 13, Color(DB.RC[mini(m.rar, 9)]))
				_txt(Vector2(x + 250, yy), "%s · %s" % [DB.RN[mini(m.rar, 9)], "boss trophy" if m.line == "trophy" else roleN[m.role]], 12, Color("#a8a2b4"))
				_txt(Vector2(x + 450, yy), gives(m, "head" if m.role == "body" else ("charm" if m.role == "infuse" else "guard")), 12, Color("#c9c4d4"))
			yy += 20
		yy += 8
	_guide_h = yy + scroll - (y + 110)


const NOT_DEEP := {"gate": "Ranked gates  (their masters, chests and seams of ore)", "yorn": "The Yornlands  (the six Great Beasts)"}   # found somewhere else than on a floor
var _guide_h := 0.0


func _floors_of(b: String) -> String:
	var order := ["plains", "forest", "frost", "desert", "hell", "shattered", "divine"]
	var i := order.find(b)
	if i < 0: return "none yet"
	return "%d+" % (i * 10 + 1) if i == order.size() - 1 else "%d-%d" % [i * 10 + 1, i * 10 + 10]


func _draw_craft(R: Rect2, x: float, y: float) -> void:
	_txt(Vector2(x, y), "Crafting Table", 24, Color("#e8c070"))
	_btn(Rect2(x + maxf(200.0, UIKit.measure("Crafting Table", 24) + 14), y - 22, 90, 28), "Guide", "mode", "guide")
	y += 16
	for i in PSTEPS.size():
		var s: String = PSTEPS[i]
		var done: String = ""
		if s in ["head", "guard", "grip"] and C.sel[s] != null: done = " ✓"
		if s == "charm" and not C.sel.charms.is_empty(): done = " ✓%d" % C.sel.charms.size()
		_btn(Rect2(x + i * 150, y, 142, 30), "%d. %s%s" % [i + 1, "Assemble" if s == "build" else PARTK[s].n, done], "step", s, true, C.step == s)
	y += 48
	# below the steps, drawn smaller where the screen is too small (the assembling page is laid out at least 1140 wide)
	var U := Rect2(R.position.x, y - 14, R.size.x, R.end.y - y + 14)
	UIKit.shrink_begin(self, U)
	if C.step == "build": _draw_build(Rect2(R.position, Vector2(maxf(1140.0, R.size.x), R.size.y)), x, y)
	else: _draw_part(R, x, y)
	UIKit.shrink_end(self, U)


func _draw_part(R: Rect2, x: float, y: float) -> void:
	var p = g.player
	var k: String = C.step
	var gx := R.end.x - 360.0; var room := gx - x - 12.0   # the drawing stands on the right, the rest keeps clear of it
	_txt(Vector2(x, y), PARTK[k].d, 13, Color("#c9c4d4")); y += 20
	# materials you can use for this part
	_txt(Vector2(x, y + 6), "Your materials (click up to %d to mix):" % MAXPM, 14, Color("#e8c070"))
	var own: Array = MATS.filter(func(m): return p.mats.get(m.id, 0) > 0 and m.role in PARTK[k].role)
	var cs := 40.0
	for i in own.size():
		var m: Dictionary = own[i]
		var r := Rect2(x + (i % 12) * (cs + 4), y + 14 + (i / 12) * (cs + 4), cs, cs)
		mat_icon(m, r)
		if m.id in C.mats[k]: draw_rect(r.grow(2), Color.WHITE, false, 2.5)
		if m.rar > sm_max(): draw_line(r.position, r.end, Color(1, 0.3, 0.3, 0.8), 2.0)
		_txt(r.end - Vector2(14, 3), str(p.mats[m.id]), 11, Color.WHITE)
		buttons.append({"rect": UIKit.to_screen(self, r), "act": "pickmat", "arg": m.id, "on": true})
	if own.is_empty(): _txt(Vector2(x, y + 40), "No %s materials. They drop in the Depths; the Material Trader sells basic ones." % ("/".join(PARTK[k].role)), 13, Color("#8a8494"))
	var yy: float = y + 24 + max(1, int(ceil(own.size() / 12.0))) * (cs + 4)
	var ms: Array = C.mats[k].map(func(id): return MATI[id])
	if not ms.is_empty():
		var M := mix_mat(ms)
		var cost := 0
		for m in ms: cost += part_cost(m)
		_txt(Vector2(x, yy + 14), UIKit.cut(M.n + " · " + DB.RN[mini(M.rar, 9)], room, 15), 15, Color(DB.RC[mini(M.rar, 9)]))
		var gl := UIKit.wrap_lines(gives(M, k), room, 12)
		for i in gl.size(): _txt(Vector2(x, yy + 34 + i * 16), gl[i], 12, Color("#c9c4d4"))
		yy += maxi(0, gl.size() - 1) * 16
		var can: bool = p.coins >= cost and ms.all(func(m): return m.rar <= sm_max())
		_btn(Rect2(x, yy + 46, 300, 36), "Forge %s %s (%d coins)" % ["mixed" if ms.size() > 1 else ms[0].n, PARTK[k].n, cost], "forge", null, can, true)
		if ms.any(func(m): return m.rar > sm_max()):
			_txt(Vector2(x + 310, yy + 70), "Needs Smithing %d" % SMREQ[ms.map(func(m): return m.rar).max()], 13, Color("#ff7070"))
		yy += 96
	# parts you've already forged of this kind
	var mine: Array = p.parts.filter(func(pt): return pt.kind == k)
	var cols := clampi(int((room + 6.0) / 120.0), 1, 6)
	_txt(Vector2(x, yy + 10), "Your %s parts:" % PARTK[k].n.to_lower(), 14, Color("#e8c070"))
	for i in mine.size():
		var pt: Dictionary = mine[i]
		var r := Rect2(x + (i % cols) * 120, yy + 18 + (i / cols) * 50, 114, 44)
		var on: bool = (pt.id in C.sel.charms) if k == "charm" else (C.sel[k] == pt.id)
		_btn(r, "", "selpart", pt.id, true, on)
		_mini_art(pt.px, Rect2(r.position + Vector2(4, 4), Vector2(36, 36)))
		_txt(r.position + Vector2(44, 20), UIKit.cut(part_mat(pt).n, 66, 11), 11, Color(DB.RC[mini(pt.rar, 9)]))
		_txt(r.position + Vector2(44, 36), DB.RN[mini(pt.rar, 9)], 10, Color("#a8a2b4"))
	if mine.is_empty(): _txt(Vector2(x + 140, yy + 10), "none yet", 13, Color("#8a8494"))
	# the drawing
	var gy := R.position.y + 100
	_txt(Vector2(gx, gy - 8), Final.keys("Draw the %s ({key:click} to paint, {key:rclick} to erase)" % PARTK[k].n.to_lower()), 12, Color("#c9c4d4"))
	var cell := 20.0
	UIKit.card(self, Rect2(gx, gy, cell * 16, cell * 16), Color(0.06, 0.05, 0.08))
	# the other parts faintly behind
	for ok in ["head", "guard", "grip", "charm"]:
		if ok == k: continue
		for i in 256:
			var v = C.px[ok][i]
			if v != null:
				var c := Color(v); c.a = 0.25
				draw_rect(Rect2(gx + (i % 16) * cell, gy + (i / 16) * cell, cell, cell), c)
	for i in 256:
		var v2 = C.px[k][i]
		var rr := Rect2(gx + (i % 16) * cell, gy + (i / 16) * cell, cell, cell)
		if v2 != null: draw_rect(rr, Color(v2))
		draw_rect(rr, Color(1, 1, 1, 0.05), false, 1.0)
		buttons.append({"rect": UIKit.to_screen(self, rr), "act": "px", "arg": i, "on": true})
	_btn(Rect2(gx, gy + cell * 16 + 8, 150, 30), "Starting shape", "tpl", null)
	_btn(Rect2(gx + 160, gy + cell * 16 + 8, 150, 30), "Clear", "clearpx", null)


func _mini_art(px: Array, r: Rect2) -> void:
	UIKit.card(self, r, Color(0, 0, 0, 0.3))
	var c := r.size.x / 16.0
	for i in 256:
		if px[i] != null: draw_rect(Rect2(r.position + Vector2((i % 16) * c, (i / 16) * c), Vector2(c, c)), Color(px[i]))


func _draw_build(R: Rect2, x: float, y: float) -> void:
	var p = g.player
	var E := craft_eval()
	if not E.ok:
		_txt(Vector2(x, y + 10), "You need at least a Head and a Grip. Forge them in the steps above.", 15, Color("#ffcf8a")); return
	var parts := [["Head", E.H], ["Guard", E.G], ["Grip", E.R]]
	for i in parts.size():
		var pt = parts[i][1]
		_txt(Vector2(x + i * 220, y + 10), UIKit.cut(parts[i][0] + ": " + (part_mat(pt).n if pt else "none"), 208, 13), 13, Color(DB.RC[mini(pt.rar, 9)]) if pt else Color("#8a8494"))
	_txt(Vector2(x + 660, y + 10), "Charms: %d (holds %d)" % [E.ch.size(), E.maxInf], 13, Color("#c9c4d4"))
	_txt(Vector2(x, y + 34), "Rarity: %s (the weakest of head, guard and grip) · cost %d coins" % [DB.RN[mini(E.rar, 9)], E.cost], 14, Color(DB.RC[mini(E.rar, 9)]))
	y += 50
	_txt(Vector2(x, y + 8), "What it shoots:", 14, Color("#e8c070"))
	for i in E.pats.size():   # a part of three materials can offer a dozen: seven to a row, clear of the picture
		_btn(Rect2(x + 120 + (i % 7) * 104, y - 8 + (i / 7) * 30, 98, 26), DB.PATS[E.pats[i]].n, "pat", E.pats[i], true, C.pat == E.pats[i])
	y += 30 + (max(0, E.pats.size() - 1) / 7) * 30
	_txt(Vector2(x, y + 8), "Movement (%d):" % E.maxMod, 14, Color("#e8c070"))
	for i in E.mods.size():
		_btn(Rect2(x + 120 + (i % 7) * 104, y - 8 + (i / 7) * 30, 98, 26), String(MODS[E.mods[i]]).split(":")[0], "mod", E.mods[i], true, E.mods[i] in C.mods)
	y += 30 + (max(0, E.mods.size() - 1) / 7) * 30
	_txt(Vector2(x, y + 8), "Effects (%d):" % E.maxFx, 14, Color("#e8c070"))
	for i in E.fx.size():
		_btn(Rect2(x + 120 + (i % 7) * 104, y - 8 + (i / 7) * 30, 98, 26), DB.FXD[E.fx[i]].n, "fx", E.fx[i], true, E.fx[i] in C.fx, Color(DB.FXD[E.fx[i]].c))
	y += 30 + (max(0, E.fx.size() - 1) / 7) * 30
	if C.pat in MELEE:
		_txt(Vector2(x, y + 8), "Swing size:", 14, Color("#e8c070"))
		for i in SLASH.size():
			_btn(Rect2(x + 120 + i * 104, y - 8, 98, 26), SLASH[i][1], "slash", i, E.rar >= SLASH[i][2], C.slash == i)
		y += 30
	# stat points
	var left: int = E.pts - cst_used()
	_txt(Vector2(x, y + 14), "Stat points: %d of %d left" % [left, E.pts], 15, Color("#f6cf4e"))
	y += 24
	var i2 := 0
	for k in CSTAT:
		var D: Dictionary = CSTAT[k]
		var n: int = C.cst.get(k, 0)
		var r := Rect2(x + (i2 % 2) * 420, y + (i2 / 2) * 34, 410, 30)
		_txt(r.position + Vector2(0, 20), D.n, 13, Color(D.c))
		_btn(Rect2(r.position.x + 120, r.position.y, 30, 26), "-", "cst", [k, -1], n > 0)
		_txt(r.position + Vector2(160, 20), "+%.1f%% (%d)" % [D.per * n * 100.0, n], 13, Color.WHITE)
		_btn(Rect2(r.position.x + 260, r.position.y, 30, 26), "+", "cst", [k, 1], left > 0 and n < D.get("max", 999))
		i2 += 1
	y += 3 * 34 + 10
	_btn(Rect2(x, y, 420, 44), "Craft the weapon (%d coins)" % E.cost if C.pat != "" else "Choose what it shoots first", "craft", null, C.pat != "" and p.coins >= E.cost and p.bag.size() < p.BAGMAX, true)
	# the finished look
	var art: Array = []; art.resize(256)
	for pt in [E.H, E.G, E.R] + E.ch:
		if pt == null: continue
		for i in 256:
			if pt.px[i] != null: art[i] = pt.px[i]
	_mini_art(art, Rect2(R.end.x - 260, R.position.y + 110, 224, 224))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		hover = -1
		for i in buttons.size():
			if buttons[i].rect.has_point(e.position): hover = i
		if e.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
			for b in buttons:
				if b.act == "px" and b.rect.has_point(e.position): _paint(b.arg, e.button_mask & MOUSE_BUTTON_MASK_RIGHT == 0)
	if e is InputEventMouseButton and e.pressed and mode == "guide" and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		scroll = clampi(scroll + (60 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -60), 0, max(0, int(_guide_h) - 400)); accept_event(); return
	if e is InputEventMouseButton and e.pressed:
		for b in buttons:
			if b.rect.has_point(e.position):
				if b.act == "px": _paint(b.arg, e.button_index == MOUSE_BUTTON_LEFT)
				elif e.button_index == MOUSE_BUTTON_LEFT and b.on: act(b.act, b.arg)
				accept_event(); return


func _paint(i: int, on: bool) -> void:
	var k: String = C.step
	if k == "build": return
	var ids: Array = C.mats[k]
	var c: String = MATI[ids[0]].c if not ids.is_empty() else "#c8c4bc"
	C.px[k][i] = c if on else null


func act(a: String, arg) -> void:
	var p = g.player
	match a:
		"step": C.step = arg
		"mode": mode = arg; scroll = 0
		"pickmat":
			var L: Array = C.mats[C.step]
			if arg in L: L.erase(arg)
			elif L.size() < MAXPM: L.append(arg)
		"forge": forge_part()
		"selpart":
			if C.step == "charm":
				if arg in C.sel.charms: C.sel.charms.erase(arg)
				elif C.sel.charms.size() < 4: C.sel.charms.append(arg)
			else: C.sel[C.step] = null if C.sel[C.step] == arg else arg
		"tpl": tpl_fill(C.step)
		"clearpx": C.px[C.step].fill(null)
		"pat": C.pat = arg
		"mod":
			var E := craft_eval()
			if arg in C.mods: C.mods.erase(arg)
			elif C.mods.size() < E.maxMod: C.mods.append(arg)
		"fx":
			var E2 := craft_eval()
			if arg in C.fx: C.fx.erase(arg)
			elif C.fx.size() < E2.maxFx: C.fx.append(arg)
		"slash":
			if craft_eval().get("rar", 0) >= SLASH[arg][2]: C.slash = arg
		"cst":
			var E3 := craft_eval()
			var k: String = arg[0]
			var v: int = C.cst.get(k, 0) + arg[1]
			if v >= 0 and (arg[1] < 0 or cst_used() < E3.pts) and v <= CSTAT[k].get("max", 999): C.cst[k] = v
		"craft": craft_do()
		"mbuy":
			var m: Dictionary = MATI[arg]
			if p.coins < mat_price(m): return
			if pouch_room(m.id) < 1: say("Your Pouch is full."); return
			p.coins -= mat_price(m); add_mat(m.id); Sfx.play("coin", -8.0)
		"msell":
			if p.mats.get(arg, 0) <= 0: return
			p.mats[arg] -= 1
			if p.mats[arg] <= 0: p.mats.erase(arg)
			p.coins += roundi(mat_price(MATI[arg]) / 3.0); Sfx.play("coin", -8.0)
