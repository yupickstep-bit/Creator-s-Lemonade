class_name Saves
## Saving and loading (port of saveRun / store / prog): 5 save slots, each with its run and its
## progress (the Vault, best floor), plus the codex and life stats shared by all slots.
## Files live in user:// (on Windows: %APPDATA%\Godot\app_userdata\Creator's Lemonade).
##
## Also imports saves from the old Electron build: tools/export_electron_save.js writes
## user://import.json, and import_electron() turns its JS-format items into this game's items.

const NSLOT := 5


## a save file and its two copies: the next save while it is written, and the one before. A power cut or a virus scanner can
## leave the file itself broken or gone; the game then goes on from the next copy that reads
const COPIES := ["", ".tmp", ".bak"]


static func _read(path: String, def, raw := false):   # raw: its text as it stands in the file
	for c in COPIES:
		var j := JSON.new()
		if FileAccess.file_exists(path + c) and j.parse(FileAccess.get_file_as_string(path + c), raw) == OK and j.data != null: return j.get_parsed_text() if raw else j.data
	return def


static func _write(path: String, v) -> bool: return put(path, JSON.stringify(v))


## write to a temp file, read it back, then move it over: a crash mid-save or a full disk never breaks a slot
static func put(path: String, txt: String) -> bool:
	var tmp := path + ".tmp"; var b := txt.to_utf8_buffer()
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return false
	f.store_buffer(b); f.close()
	if FileAccess.get_file_as_bytes(tmp) != b: return false
	if FileAccess.file_exists(path): DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK


static func there(path: String) -> bool: return COPIES.any(func(c): return FileAccess.file_exists(path + c))


static func forget(path: String) -> void:
	for c in COPIES:
		if FileAccess.file_exists(path + c): DirAccess.remove_absolute(path + c)


## each character has their own saves in every slot (character 1 keeps the old names); the world is shared
static func run_path(n: int, ch := -1) -> String: return "user://slot_%d%s.json" % [n, Chars.sfx(ch)]
static func prog_path(n: int, ch := -1) -> String: return "user://prog_%d%s.json" % [n, Chars.sfx(ch)]
static func world_path(n: int) -> String: return "user://world_%d.json" % n


static func load_run(n: int): return _read(run_path(n), null)
static func load_meta() -> Dictionary: return _read("user://meta.json", {"codex": [], "life": {}})


## this character's progress in a slot, with the slot's shared world folded in
static func load_prog(n: int) -> Dictionary:
	var p: Dictionary = _read(prog_path(n), {"vault": [], "best": 0})
	var w = _read(world_path(n), null)
	if w is Dictionary:
		for k in Chars.WORLD_KEYS:
			if w.has(k): p[k] = w[k]
	for k in ["guild", "dip", "chron", "forgeJ", "inn_talk", "graves", "story", "forgeShop", "base", "yorn"]:   # where whole sentences or names are kept (base: its chests)
		if p.has(k): p[k] = fix_words(p[k])
	return p


static func save_prog(n: int, p: Dictionary) -> void:
	var mine := p.duplicate()
	var w: Dictionary = _read(world_path(n), {})
	for k in Chars.WORLD_KEYS:
		if mine.has(k): w[k] = mine[k]; mine.erase(k)
	_write(world_path(n), w)
	_write(prog_path(n), mine)
static func save_meta(m: Dictionary) -> void: _write("user://meta.json", m)


static func delete_run(n: int) -> void: forget(run_path(n))


## this character's saves in a slot go; the world stays if anyone else plays in it
static func delete_slot(n: int) -> void:
	delete_run(n)
	forget(prog_path(n))
	if not Chars.list.any(func(c): return there(run_path(n, int(c.id))) or there(prog_path(n, int(c.id)))): forget(world_path(n))


## the run as it is now: floor, coins, health and every item you carry
static func save_run(g) -> void:
	if g.over or g.slot <= 0: return
	var p = g.player
	var sv := {"t": Time.get_unix_time_from_system(), "v": 1, "floor": g.floor_n, "coins": p.coins, "kills": p.kills,
		"hp": max(1.0, p.hp), "cur": p.cur, "hot": p.hot, "hsel": p.hsel, "lh": p.lhand, "sack": p.sack, "bag": p.bag,
		"potions": p.potions, "town": g.in_town, "wild": g.in_wild or g.in_cave, "wx": g.player.x if not g.in_cave else g.cave.x + 0.5, "wz": g.player.z if not g.in_cave else g.cave.z + 7.5, "deep": Wild.deep and g.in_wild, "stock": g.stock, "mats": p.mats, "parts": p.parts, "part_uid": g.part_uid}
	_write(run_path(g.slot), sv)
	var pr: Dictionary = g.prog.duplicate()
	pr.vault = g.vault
	pr.best = max(int(pr.get("best", 0)), g.floor_n if g.in_depths() else 0, g.best_floor)   # the wild's and gates' levels are not Depths floors
	save_prog(g.slot, pr)
	var m := load_meta()
	m.codex = g.codex.keys()   # (all of them, read in at the start: numbers from a file are never `in` a list of whole ones, and it grew)
	m.life = g.life
	m.tod = g.sky.tod
	m.dayn = g.sky.dayn
	save_meta(m)


## a short line for the title screen
static func describe(n: int) -> String:
	var sv = load_run(n)
	var pr := load_prog(n)
	if sv == null:
		return "Empty" + (" · best: floor %d" % pr.best if int(pr.get("best", 0)) > 0 else "")
	if sv.get("wild", false): return "In the wild · Level %d · %d coins · %d slain" % [int(pr.get("lv", {}).get("L", 1)), int(sv.get("coins", 0)), int(sv.get("kills", 0))]
	if sv.get("town", false):
		var mins0 := int((Time.get_unix_time_from_system() - float(sv.get("t", 0))) / 60.0)
		return "In Aldmoor · Level %d · %d coins · %d slain · %s" % [int(pr.get("lv", {}).get("L", 1)), sv.coins, sv.kills, "just now" if mins0 < 1 else "%d min ago" % mins0 if mins0 < 60 else "%d h ago" % (mins0 / 60)]
	var mins := int((Time.get_unix_time_from_system() - float(sv.get("t", 0))) / 60.0)
	var ago := "just now" if mins < 1 else ("%d min ago" % mins if mins < 60 else ("%d h ago" % (mins / 60) if mins < 1440 else "%d days ago" % (mins / 1440)))
	return "Floor %d · %d coins · %d slain · %s" % [sv.floor, sv.coins, sv.kills, ago]


# ---------------------------------------------------------------- items: make loaded data safe to use

## fill in anything an item needs, so old or imported items never break the game
const PARTKINDS := ["head", "guard", "grip", "charm"]


## names the game no longer uses, for what is already in a save (the ids are the same). Whole names only: a sword its owner
## named "Voidbringer" keeps that name
## (in this order: a phrase before a name in it, and last the Guild's "in the The Burning Wastes")
const OLD_NAMES := {"the Voidbringers' spies": "Varrowmark's spies", "a warlord's spies": "Varrowmark's spies",
	"Shardplate": "Wardplate", "Highstorm's End": "Galefall's End", "The Last Recreant": "The Last Oathbreaker",
	"Shattered Plains": "Yornlands", "Highprince's": "Warlord's", "Prince's Ribbon": "Herald's Ribbon", "Heartgem": "Yornheart",
	"Stormrock": "Riftrock", "Shardstone": "Anelse Stone", "Heartstone": "Yornstone", "Void Ash": "Chasm Ash", "Shadow Ember": "Dusk Ember",
	"Void Ichor": "Rift Ichor", "Void Shard": "Chasm Shard", "Heart of Night": "Heart of the Chasm", "Voidbringers": "Chasmborn",
	"Voidbringer Soldier": "Chasmborn Soldier", "Voidbringer Caller": "Chasmborn Caller", "Voidbringer Wraith": "Chasmborn Wraith",
	"Voidbringer Brute": "Chasmborn Brute", "Voidbringer Crawler": "Chasmborn Crawler", "Voidbringer Skull": "Chasmborn Skull",
	"Voidbringer Lord": "Chasmborn Lord", "Stormwarden Plate": "Stormward Plate", "Balrog Whip": "Houndmaster's Whip",
	"Shattered Ideal": "Borderless", "Lirael, the Ember Heart": "Liradel, the Ember Heart", "The Iron Throne": "The Iron Crown", "the The ": "the "}


## the same for the sentences a save keeps (guild quests, the kingdoms' news, where a deed was done): values only, never keys
static func fix_words(v) -> Variant:
	if v is String and v.length() > 7:   # (shorter ones, a drawing's colours mostly, can't hold one of them)
		for k in OLD_NAMES: v = v.replace(k, OLD_NAMES[k])
	elif v is Array:
		for i in v.size(): v[i] = fix_words(v[i])
	elif v is Dictionary:
		for k in v: v[k] = fix_words(v[k])
	return v


static func fix_item(it) -> Variant:
	if not (it is Dictionary) or not it.has("cat"): return null
	it.rar = int(it.get("rar", 0))
	if not it.has("mod") or it.mod == null: it.mod = ""
	match it.cat:
		"atk":
			if not it.has("pat"):
				var pats: Array = it.get("pats", ["slash"])
				it.pat = pats[0] if not pats.is_empty() else "slash"
			if not DB.PATS.has(it.pat): it.pat = "bolt"
			# a weapon crafted in the old game: its extra orbit pattern, swing size and drawing
			if it.get("pats") is Array and "orbit" in it.pats and it.pat != "orbit": it.orbit = true
			if it.has("slashMul"): it.slash_mul = float(it.slashMul); it.erase("slashMul")
			if it.has("art") and not (it.art is Array and it.art.size() == 256): it.erase("art")
			if it.has("cs") and not (it.cs is Dictionary): it.erase("cs")
			it.cd = float(DB.PATS[it.pat].cd); it.crit = float(DB.PATS[it.pat].get("crit", 0.0))
			it.dmg = float(it.get("dmg", DB.PATS[it.pat].dmg))
			for k in ["elems", "traits", "ench", "sock"]:
				if not (it.get(k) is Array): it[k] = []
			it.ench = it.ench.filter(func(k): return DB.FXD.has(k))
			it.elems = it.elems.filter(func(k): return DB.EL.has(k))
			it.traits = it.traits.filter(func(k): return DB.IT.TR.has(k))
			it.sock = it.sock.map(func(s): return fix_item(s)).filter(func(s): return s != null and s.cat == "shd")
			if not DB.IT.AMODS.has(it.mod): it.mod = ""
			if not it.has("name"): it.name = DB.PATS[it.pat].n
		"arm", "trk":
			var B: Dictionary = DB.IT.ARMS if it.cat == "arm" else DB.IT.TRKS
			if not (it.get("bases") is Array) or it.bases.is_empty() or not B.has(it.bases[0]): return null
			if not (it.get("s") is Dictionary): it.s = {}
			for k in it.s.keys():
				if not k in Player.STAT_KEYS: it.s.erase(k)
			if not DB.IT.GMODS.has(it.mod): it.mod = ""
			if not it.has("name"): it.name = B[it.bases[0]].n
		"shd":
			if not DB.IT.SHK.has(it.get("sk", "")): return null
			it.name = Wands.gem_name(it)
		_:
			return null
	it.name = fix_words(str(it.name))
	if it.has("desc"): it.desc = str(it.desc).replace("in your Armor Sack", "while you wear it")   # a saved trinket's old words
	return it


static func fix_list(L) -> Array:
	if not (L is Array): return []
	return L.map(func(it): return fix_item(it)).filter(func(it): return it != null)


## put a saved run back into the game
static func apply_run(g, sv: Dictionary) -> void:
	var p = g.player
	g.floor_n = int(sv.get("floor", 1))
	p.coins = int(sv.get("coins", 0)); p.kills = int(sv.get("kills", 0))
	p.bag = fix_list(sv.get("bag", []))
	# hands and hotbar; an older save's two hands go to the hotbar's first slot and your left hand
	if sv.get("hot") is Array:
		p.hot = []
		for x in sv.hot.slice(0, 9): p.hot.append(fix_item(x) if x is Dictionary else null)
		p.ensure_hot(); p.hsel = clampi(int(sv.get("hsel", 0)), 0, 8)
		p.lhand = fix_item(sv.lh) if sv.get("lh") is Dictionary else null
		if p.lhand != null and (p.lhand.get("cat", "") != "atk" or DB.is_two(p.lhand)): p.bag.append(p.lhand); p.lhand = null
	else:
		p.set_hands(fix_list(sv.get("weapons", [])))
	p.cur = int(sv.get("cur", 0))
	# worn gear; an old Armor Sack keeps its best piece per slot and the rest goes to the pack
	p.sack = []
	for c in sv.get("sack", []):
		var it = fix_item(c.get("it") if c is Dictionary else null)
		if it != null: p.sack.append({"it": it, "x": 0, "y": 0})
	if p.wr_fix() > 0 and not sv.has("hot"):
		g.say("Gear is worn now: one helmet, chestpiece, leg armour and pair of boots, two rings and three trinkets. The rest went to your pack.", Color("#ffcf8a"))
	# BATCH 4: gems come out of weapons (only wands hold them now) and are renamed as gemstones
	var moved := Wands.migrate(p)
	if moved > 0:
		g.say("%d gem%s came out of your weapons into your pack. Gems now go in wands: set them at the Wand Shop in Aldmoor, and each one teaches a spell." % [moved, "" if moved == 1 else "s"], Color("#c890ff"))
	p.potions = int(sv.get("potions", 2))
	# the Pouch and forged parts; materials this build doesn't know are dropped
	p.mats = {}
	var M = sv.get("mats", {})
	if M is Dictionary:
		for id in M:
			if g.craft.MATI.has(id) and int(M[id]) > 0: p.mats[id] = int(M[id])
	p.parts = []
	g.part_uid = int(sv.get("part_uid", 0))
	for pt in sv.get("parts", []):
		if not (pt is Dictionary) or not (pt.get("px") is Array) or pt.px.size() != 256 or not PARTKINDS.has(pt.get("kind", "")): continue
		var ids: Array = pt.get("mats", [pt.get("mat", "")]).filter(func(id): return g.craft.MATI.has(id))
		if ids.is_empty(): continue
		g.part_uid = max(g.part_uid, int(pt.get("id", 0)))
		p.parts.append({"id": int(pt.get("id", 0)), "kind": pt.kind, "mats": ids, "px": pt.px, "rar": int(pt.get("rar", 0)), "lv": float(pt.get("lv", 1))})
	g.craft.C = g.craft.craft_new()
	p.recompute()
	p.hp = clamp(float(sv.get("hp", p.max_hp)), 1.0, p.max_hp)
	# a sack from before only played time counted: what it had left when you stopped
	for G in g.graves.list():
		if not G.has("left"): G.left = Graves.LIFE - maxf(0.0, float(sv.get("t", G.t)) - float(G.t))


# ---------------------------------------------------------------- the old Electron build

## turn one old JS run save (saveRun's format) into this game's format
static func convert_js_run(js: Dictionary) -> Dictionary:
	var weapons: Array = []
	var eq: Dictionary = js.get("eq", {})
	var atk: Array = eq.get("atk", [])
	if atk.size() > 0 and atk[0] != null: weapons.append(atk[0])
	var L = js.get("L")
	if L is Dictionary and L.get("w") != null and not L.w.get("fist", false): weapons.append(L.w)
	# the newer builds keep a 9-slot hotbar: the chosen slot's weapon is in eq.atk[0] while held
	var hot = null; var hsel := int(js.get("hsel", 0))
	if js.get("hot") is Array:
		hot = js.hot.slice(0, 9).map(func(x): return x if x is Dictionary else null)
		while hot.size() < 9: hot.append(null)
		hsel = clampi(hsel, 0, 8)
		if atk.size() > 0 and atk[0] is Dictionary and hot[hsel] == null: hot[hsel] = atk[0]
	var sack: Array = []
	var bag: Array = js.get("bag", []).duplicate()
	for gcell in js.get("grid", []):
		if not (gcell is Dictionary) or gcell.get("it") == null: continue
		if gcell.it.get("cat", "") == "atk": bag.append(gcell.it)   # extra weapons kept in the sack go to the pack
		else: sack.append({"it": gcell.it, "x": int(gcell.get("x", 0)), "y": int(gcell.get("y", 0))})
	# gems that sat in the hand grids (mg) go to the pack; you can socket them again
	for gcell in js.get("mg", []) + (L.get("mg", []) if L is Dictionary else []):
		if gcell is Dictionary and gcell.get("it") is Dictionary: bag.append(gcell.it)
	for k in ["arm", "trk"]:
		if eq.get(k) != null: bag.append(eq[k])
	return {"t": js.get("t", 0) / 1000.0 if float(js.get("t", 0)) > 1e11 else js.get("t", 0), "v": 1, "floor": int(js.get("floor", 1)),
		"coins": int(js.get("coins", 0)), "kills": int(js.get("kills", 0)), "hp": float(js.get("hp", 100)),
		"cur": 0, "weapons": weapons, "sack": sack, "bag": bag,
		"mats": js.get("mats", {}), "parts": js.get("parts", [])}.merged({"hot": hot, "hsel": hsel, "lh": L.w if (L is Dictionary and L.get("w") is Dictionary and not L.w.get("fist", false)) else null} if hot != null else {})


## read user://import.json (from tools/export_electron_save.js) and fill the 5 slots from it.
## Returns a short report; slots you already use in this game are left alone.
## the old build's characters (fd-chars): names, ages, looks, Hardcore, immortality and magic; character 1 is the knight
static func _import_chars(K: Dictionary) -> void:
	var L = K.get("fd-chars")
	if L is String: L = JSON.parse_string(L)
	if not (L is Array) or L.is_empty(): return
	Chars.load_all()
	if Chars.list.size() > 1: return
	var out: Array = []
	for c in L:
		if not (c is Dictionary) or not c.has("id") or out.size() >= Chars.MAX: continue
		var lk: Dictionary = c.get("look", {}) if c.get("look") is Dictionary else {}
		out.append(Chars._fix({"id": int(c.id), "name": str(c.get("name", "Nameless")), "age": float(c.get("age", 25)), "imm": c.get("imm", false), "hard": c.get("hard", false),
			"dead": c.get("dead", false), "look": {"skin": lk.get("skin", "#c8906a"), "hair": lk.get("hair", "#2a1a10"), "build": lk.get("build", "average") if Chars.BUILDS.has(lk.get("build", "")) else "average",
			"beard": lk.get("beard", false), "hairOn": lk.get("hairOn", true)}, "pts0": c.get("pts0", {}), "mp": float(c.get("mp", 0)), "legacy": c.get("legacy", int(c.id) == 1), "chosen": true}))
	if out.is_empty(): return
	Chars.list = out; Chars.cur = int(out[0].id); Chars.save()


static func import_electron() -> String:
	var data = _read("user://import.json", null)
	if data == null or not (data.get("keys") is Dictionary): return "No import.json found. Run tools/export_electron_save.js first."
	var K: Dictionary = data.keys
	_import_chars(K)
	var done: Array = []; var skipped: Array = []
	for n in range(1, NSLOT + 1):
		var js = K.get("fd-slot-%d" % n)
		var jp = K.get("fd-prog-%d" % n)
		if js == null and jp == null: continue
		if there(run_path(n, 1)) or there(prog_path(n, 1)):
			skipped.append(n); continue
		if js is Dictionary:
			var sv := convert_js_run(js)
			# run it through the same checks a load uses, so nothing broken gets saved
			sv.weapons = fix_list(sv.weapons); sv.bag = fix_list(sv.bag)
			if sv.get("hot") is Array: sv.hot = sv.hot.map(func(x): return fix_item(x) if x is Dictionary else null)
			sv.sack = sv.sack.filter(func(c): return fix_item(c.it) != null)
			_write(run_path(n, 1), sv)   # old saves belong to your first character
		var pr := {"vault": [], "best": 0}
		if jp is Dictionary:
			var V = jp.get("vault")
			if V is Dictionary: pr.vault = fix_list(V.get("items", []))
			# levels, treasury and trophies come over too
			if jp.get("lv") is Dictionary: pr.lv = {"L": int(jp.lv.get("L", 1)), "a": jp.lv.get("a", {})}
			if jp.get("sk") is Dictionary:   # skills and EXP (BATCH 2)
				var a := {}
				for k in jp.sk.get("a", {}): if Skills.RSK.has(k): a[k] = int(jp.sk.a[k])
				pr.sk = {"L": int(jp.sk.get("L", 1)), "xp": int(jp.sk.get("xp", 0)), "pts": int(jp.sk.get("pts", 0)), "a": a}
			if jp.has("bank"): pr.bank = int(jp.bank)
			if jp.get("trophies") is Dictionary: pr.trophies = jp.trophies
			# the forge, the traditions and the map you uncovered keep the original's own keys (Part 50)
			for k in ["forgeJ", "forgeL", "forgeSeen", "forgeSites", "forgeSpec", "forgeStats", "forgeSyn", "spec", "rwp", "rxWrit"]:
				if jp.get(k) is Dictionary or (k == "rwp" and jp.get(k) is Array): pr[k] = jp[k]
			if jp.has("forgeXP"): pr.forgeXP = int(jp.forgeXP)
			if jp.get("rmapE") is String: pr.rmapE = jp.rmapE; pr.rmapN = int(jp.get("rmapN", 264))
			if pr.get("forgeJ") is Dictionary:
				for key in pr.forgeJ:
					var e = pr.forgeJ[key]
					if e is Dictionary and float(e.get("d", 0)) > 1e11: e.d = float(e.d) / 1000.0   # milliseconds to seconds
		var best = K.get("fd-best", {})
		if best is Dictionary: pr.best = int(best.get(str(n), 0))
		_write(prog_path(n, 1), pr)
		done.append(n)
	# the codex: every creature you'd discovered
	var m := load_meta()
	var cx = K.get("fd-codex")
	if cx is Dictionary:
		var have: Array = m.get("codex", [])
		for no in cx.get("m", []):
			if not int(no) in have: have.append(int(no))
		m.codex = have
	var life = K.get("fd-life")
	if life is Dictionary and m.get("life", {}).is_empty(): m.life = life
	save_meta(m)
	DirAccess.rename_absolute("user://import.json", "user://import_done.json")
	var rep := ""
	if not done.is_empty(): rep = "Imported save %s." % ", ".join(done.map(func(x): return str(x)))
	if not skipped.is_empty(): rep += " Kept your current save %s (delete it first to import over it)." % ", ".join(skipped.map(func(x): return str(x)))
	return rep if rep != "" else "The import file had no saves in it."
