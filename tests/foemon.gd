extends RefCounted
## A monster by a short name, for the tests and tools about their attacks (striketest, foeduel, foeshots):
##   body | body.gear (goblin.archer) | gm_<theme>_<kind> | name:<part of a boss's name> | master:<gate theme id> |
##   titan:<its id> | lair:<goblin, orc, dragon or devil> | god:<space, time, wealth or ruler> | anelse | wyrm:<kind of dragon> |
##   name:<Leviathan, Burrower, Queen, Warden, Ninth, or a Great Beast of the Yornlands: Thornmaw, Glasswing, Matriarch,
##   Riftcaller, Strider, Duskmane> (OUT: set down by their own land),
##   then +elder, +elite, +lord (a floor's lord on that body), +<element>, +young (a dragon; else it is grown).
const OUT := {"big_gb_thornmaw": "Leviathan", "name_burrower": "Burrower", "name_the_burrower_queen": "Queen", "name_the_warden_of_the_wall": "Warden", "name_the_ninth_of_the_vast": "Ninth",
	"name_thornmaw": "Thornmaw", "big_gb_glasswing": "Glasswing", "big_gb_hollow_matriarch": "Matriarch", "big_gb_riftcaller": "Riftcaller", "big_gb_ashen_strider": "Strider", "big_gb_duskmane": "Duskmane"}   # table: name


static func spec(s: String) -> Dictionary:
	var L := s.split("+", false); var o := {"id": L[0], "gear": "", "elder": false, "elite": false, "lord": false, "el": ""}
	for i in range(1, L.size()):
		if L[i] in ["elder", "elite", "lord"]: o[L[i]] = true
		else: o.el = L[i]
	if not ":" in o.id and "." in o.id: o.gear = o.id.get_slice(".", 1); o.id = o.id.get_slice(".", 0)
	return o


static func plain(body: String, el := "", elder := false) -> Dictionary:
	for m in DB.MONS:
		if m.get("body", "") == body and not m.get("boss", false) and bool(m.get("elder", false)) == elder and (elder or str(m.get("el", "")) == el): return m
	return {}


static func mon(g, s: String, floor_n := 3) -> Dictionary:
	var o := spec(s)
	if YornWar.D().beasts.has(o.id.substr(5).to_lower()): return YornBeasts.mon(o.id.substr(5).to_lower())
	if o.id.substr(5) in OUT.values(): return {"Leviathan": g.shattered.LEVI, "Burrower": Orrin.BURROWER}.get(o.id.substr(5), Orrin.BOSS.get(o.id.substr(5).to_lower())).duplicate()
	if o.id.begins_with("name:"):
		for m in DB.BOSSES: if str(m.name).to_lower().contains(o.id.substr(5).to_lower()): return m.duplicate()
		return {}
	if o.id.begins_with("master:"): return g.gates.boss_def(o.id.substr(7))
	if o.id.begins_with("lair:"): return RealmWorld.lair_def(o.id.substr(5))
	if o.id.begins_with("god:"): return g.wyrm._god_def(o.id.substr(4))
	if o.id.begins_with("wyrm:"): return Wyrm.def(o.id.substr(5), 2 if o.elder else (0 if o.el == "young" else 1))
	if o.id == "anelse": return Wyrm.anelse_def()
	if o.id.begins_with("titan:"):
		for T in Realms.TITANS: if str(T.id) == o.id.substr(6): return RealmWorld.titan_def(T)
		return {}
	if o.id.begins_with("gm_"):
		for T in g.gates.TH.get("themes", []):
			for b in T.get("models", {}):
				if str(T.models[b][0]) == o.id: return g.gates.gate_look(T, plain(str(b), "", o.elder))
		return {}
	if o.lord:
		var m := DB.make_guardian(floor_n); var B: Dictionary = DB.BODY[o.id] if DB.BODY.has(o.id) else DB.WEAK[o.id]
		m.body = o.id; m.el = o.el; m.name = "Garm the %s Lord" % B.n; m.fly = B.get("fly", false); m.c = B.c
		return m
	return plain(o.id, o.el, o.elder)


## set down at a spot, awake or not; ready to fight by its table
static func put(g, s: String, x: float, z: float, floor_n := 3):
	if s == "": return null   # (a table only others build on)
	var o := spec(s); var m := mon(g, s, floor_n)
	if m.is_empty(): return null
	if o.id.substr(5) in OUT.values(): return out(g, o.id.substr(5), x, z, floor_n)
	if o.id.begins_with("name:"): m.dmg *= DB.boss_k("dmg_k", maxi(0, (floor_n - 5) / 10), 2.4); m.s = float((DB.mt("named_boss", {}) as Dictionary).get("s", 3.2))
	if o.id.begins_with("titan:") or o.id.begins_with("lair:"): return giant(g, m, x, z, floor_n)
	if o.id.begins_with("god:") or o.id == "anelse":   # as Wyrm.start_fight and Wyrm.pull set them down
		var own: Array = [110, 90.0] if o.id == "anelse" else [118, 120.0]
		var f0: int = g.floor_n; g.floor_n = own[0]
		var b = g.spawn(m, x, z); g.floor_n = f0
		b.x = x; b.z = z; b.set_meta("lv", own[0]); g.strikes.ask(b); g.wyrm.boss_floor(b, own[1])
		return b
	var e = g.spawn(m, x, z)
	e.x = x; e.z = z
	if o.id.begins_with("name:"):   # as the Depths set it down
		e.hp = DB.boss_hp("named", floor_n); e.max_hp = e.hp
	elif o.id.begins_with("master:"): g.gates.master_cap(e, {"rank": "C", "theme": o.id.substr(7)}, floor_n)
	elif o.lord:
		e.hp = DB.boss_hp("lord", floor_n); e.max_hp = e.hp; g.soften(e, floor_n)
	if o.gear != "":
		e.gear = o.gear
		if e.look != null and e.look.model != null:
			var old = e.look.model.find_child("gear", true, false)
			if old: old.free()
			MonsterGear.hold(e.look.model, str(m.body), o.gear, e.look.box_h)
	if o.elite: g.gates.make_elite(e, [])
	g.strikes.ask(e)
	return e


## a Titan or a lair's great boss, as its own fight sets it down (floor_n = its level)
static func giant(g, m: Dictionary, x: float, z: float, lv: int):
	var e = g.realm_world._wspawn(m, x, z, lv)
	e.x = x; e.z = z
	g.strikes.ask(e)
	return e


## one of OUT, as its own land sets it down
static func out(g, n: String, x: float, z: float, lv: int):
	var e
	if n == "Burrower" or YornWar.D().beasts.has(n.to_lower()):
		var f0: int = g.floor_n
		g.floor_n = lv; e = g.spawn(mon(g, "name:" + n), x, z); g.floor_n = f0
		e.set_meta("lv", lv); e.aggro = true
	elif n == "Leviathan": e = g.shattered.levi_spawn(x, z, lv)
	else: e = g.orrin.boss(n.to_lower(), x, z, lv)
	e.x = x; e.z = z
	g.strikes.ask(e)
	return e


## the short name of whoever fights by a table in data/foes ("" = no monster is made for it alone)
static func who(g, file: String) -> String:
	if OUT.has(file): return "name:" + str(OUT[file])
	if file.begins_with("name_"):
		for T in Realms.TITANS: if Strikes.file_of("name_" + str(T.name)) == file: return "titan:" + str(T.id)
		for k in ["goblin", "orc", "dragon", "devil"]: if Strikes.file_of("name_" + str(RealmWorld.lair_def(k).name)) == file: return "lair:" + k
		for k in Wyrm.RGOD: if Strikes.file_of("name_" + str(g.wyrm._god_def(k).name)) == file: return "god:" + str(k)
		if Strikes.file_of("name_" + str(Wyrm.anelse_def().name)) == file: return "anelse"
		for m in DB.BOSSES: if Strikes.file_of("name_" + str(m.name)) == file: return "name:" + str(m.name)
		return ""
	if not file.begins_with("big_"):
		for m in DB.MONS: if bool(m.get("elder", false)) and EnemyLook.resolve(m) == file and str(m.body) != file: return str(m.body) + "+elder"   # a model only the old ones wear
		return file
	var id := file.substr(4)
	if id == "w": return "wyrm:fire"
	if id.begins_with("w_") and Wyrm.RWY.has(id.substr(2)): return "wyrm:" + id.substr(2)
	for m in DB.BOSSES: if str(m.body) == id: return "name:" + str(m.name)
	for T in g.gates.TH.get("themes", []): if EnemyLook.resolve(g.gates.boss_def(str(T.id))) == id: return "master:" + str(T.id)
	return ""
