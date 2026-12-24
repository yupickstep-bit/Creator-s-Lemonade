class_name Roads
extends Node3D
## The roads and the towns between the kingdoms (port of the original's townPlan, townBuild, houseTrim, stallMesh,
## TTHEME, ctrinket, ELIX, SHOPK, tshopStock, the inns, realmMarket, CROWD/crowdTick, wagonSpawn/wagonStep/
## wagonLost/wagonTick, warFront/warTick/warKill and the highstorms: stormStart, stormTick, stormShelter):
## - Towns: three around Aldmoor and two around every kingdom, each with an inn, a square of shops, a well and
##   lamp posts, built when you come near. Every kingdom has a market row outside its south gate.
## - Shops: a Trinketsmith (trinkets with the land's own blessing), an Alchemist (potions and elixirs that bless
##   you for a while), a Gem Cutter and an Armorer. New stock every 30 minutes. Inns: a bed and the news.
## - Crowds: villagers go about their day in the towns and the kingdoms, and go home at night.
## - Trade wagons travel the roads between the kingdoms with two guards, and bandits (or monsters) ambush some.
##   Save one and its kingdom is grateful; lose it and the two kingdoms blame each other.
## - War fronts: when two kingdoms are at war their armies fight halfway between them, and you join a side.
## - Riftstorms (once highstorms, as the code still says): a wall of storm sweeps across the lands every so often. Get to shelter.

var g
var built := {}          # town id (or "m:" + kingdom) -> Node3D
var stations: Array = [] # {key: "tshop"|"inn", n, x, z, shop, town}
var crowds := {}         # id -> {list, c, r}
var wagons: Array = []
var allies: Array = []   # wagon guards and soldiers on your side of a war: {node, x, z, hp, max, bow, cd, goal, war, wagon}
var wg_t := 15.0
var wf_t := 0.0
var war_said := ""
var storm := {"ph": "none", "t": 0.0}
var st_t := -1.0         # time until the next highstorm (counts down out in the wilds)
var st_d := 0.0
var st_tip := -99.0
var wall: MeshInstance3D  # the storm wall you see coming
var wall_k := 0.0         # how much of it shows
var bolt := Vector3.ZERO  # the lightning in it: along, up, how bright
var _hm := {}

const SHOPK := {"trink": {"n": "Trinketsmith", "folk": "merchant", "c": "#c9a24a"}, "alch": {"n": "Alchemist", "folk": "robe", "c": "#7ad05a"},
	"gem": {"n": "Gem Cutter", "folk": "noble", "c": "#7ac0ff"}, "arms": {"n": "Armorer", "folk": "guard", "c": "#c05a3a"}, "inn": {"n": "Inn", "folk": "villager", "c": "#d08a3a"}}
const TTHEME := {"plains": [["Knight's", "Royal", "Squire's", "Harvest"], {"hp": 14.0, "def": 4.0}], "forest": [["Druid's", "Mossbound", "Thornwood", "Fae"], {"spd": 0.05, "ls": 0.01}],
	"frost": [["Frostrune", "Icebound", "Winterforged", "Hoarfrost"], {"def": 8.0, "regen": 0.6}], "hell": [["Hellforged", "Cinder", "Ashen", "Demonbound"], {"dmg": 0.06, "crit": 0.03}],
	"divine": [["Sanctified", "Seraph's", "Radiant", "Haloed"], {"regen": 1.0, "luck": 0.1}], "desert": [["Scarab", "Sunbaked", "Pharaoh's", "Mirage"], {"gold": 0.12, "luck": 0.08}]}
const ELIX := [["dmg", "Elixir of Might", 0.15], ["spd", "Quicksilver Draught", 0.1], ["crit", "Hawkeye Tonic", 0.06], ["regen", "Troll Blood", 3.0], ["def", "Ironskin Brew", 12.0],
	["luck", "Lucky Clover Wine", 0.25], ["gold", "Gilded Nectar", 0.25], ["ls", "Vampire's Kiss", 0.02], ["area", "Giant's Ale", 0.12], ["cdr", "Clockwork Tea", 0.06]]
const PCT := ["dmg", "spd", "crit", "luck", "gold", "ls", "area", "cdr"]
const INNA := ["Prancing", "Sleeping", "Golden", "Drunken", "Merry", "Rusty"]
const INNB := ["Pony", "Dragon", "Goose", "Knight", "Barrel", "Lantern"]
const GOSSIP := ["They say the Titans grow restless after a riftstorm.", "A guild bounty hunter came through here last week. Never came back.",
	"Bandits on the roads again. Hire a guild sword if you travel.", "My cousin swears she saw an Anelse Blade in a dungeon chest.",
	"There is a lamp out in the wilds that answers when you speak to it, they say."]


func _m(k: String, c: Color, e := Color.BLACK) -> StandardMaterial3D:
	if _hm.has(k): return _hm[k]
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9
	if e != Color.BLACK: m.emission_enabled = true; m.emission = e; m.emission_energy_multiplier = 1.4
	_hm[k] = m
	return m


func _box(par: Node3D, s: Vector3, p: Vector3, m: Material, ry := 0.0) -> MeshInstance3D:
	var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; b.mesh = bm; b.material_override = m; b.position = p; b.rotation.y = ry
	HouseKit.stand(b); par.add_child(b)
	return b


func _folk(par: Node3D, kind: String, c: String, acc: String, at: Vector3, s := 1.0, who := "", seed := 0) -> Folk:
	var f := Folk.make(kind, c, acc, s, seed if seed != 0 else hash(str(at)), who)
	f.position = at; f.player_ref = g.player
	par.add_child(f)
	return f


# ---------------------------------------------------------------- towns (townBuild, houseTrim, stallMesh)

## Walk-in towns (task 59, package C): every house of a road town, every market shop and every claimable home is a
## thin-walled Interiors house you walk into through a hinged door. Laid out once in Realms._layout (lay_town /
## lay_market: plans stamped into the wild's collision), kept here by owner, never as keys on Realms.towns (layouttest).
static var plans := {}   # town id / "m:<kingdom>" -> [Interiors plan] (a town's in Realms.TOWNH order)


static func _rd() -> Dictionary:
	return Interiors.data().get("roads", {})


## a house's data entry with the furniture of its trade (sets "shop_trink", "shop_alch" ...; the inn's is its own)
static func _house_e(e: Dictionary, sk: String) -> Dictionary:
	return e if sk in ["", "inn"] else e.merged({"set": "shop_" + sk}, true)


## one house's plan options from data/homes_roads.json (town: by TOWNH index; market)
static func _house_o(e: Dictionary, id: String) -> Dictionary:
	var o := {"t": float(_rd().get("wall_t", 0.3)), "set": str(e.get("set", "road_home")), "gap": float(e.get("gap", 1.2)), "seed": hash(id)}
	if e.has("beds"): o.beds = int(e.beds)
	return o


## the trade carried on in a road town's hi-th house ("" for a home): Realms.TOWNW, half the gem cutters are armorers
static func trade_of(T: Dictionary, hi: int) -> String:
	var sk: String = Realms.TOWNW.get(hi, "")
	return "arms" if sk == "gem" and abs(hash(T.id)) % 2 == 1 else sk


## a road town's seven houses (Realms._towns, under its mutex): floors and thin walls into the wild
static func lay_town(T: Dictionary) -> void:
	var E: Array = _rd().get("town", [])
	var L: Array = []
	for hi in Realms.TOWNH.size():
		var h: Array = Realms.TOWNH[hi]
		var id := "%s:%d" % [T.id, hi]
		var P := Interiors.plan(id, float(T.x) + float(h[0]), float(T.z) + float(h[1]), float(h[2]), float(h[3]), str(h[4]), _house_o(_house_e(E[hi] if hi < E.size() else {}, trade_of(T, hi)), id))
		Interiors.stamp_wild(P)
		L.append(P)
	plans[T.id] = L


## a kingdom's market row (Realms._layout): four shops outside its south gate
static func lay_market(k: Dictionary) -> void:
	var L: Array = []
	for i in Realms.MARKETH.size():
		var M: Array = Realms.MARKETH[i]
		var id := "m:%s:%d" % [k.id, i]
		var P := Interiors.plan(id, float(k.x) + float(M[1]), float(k.z) + float(M[2]), float(M[3]), float(M[4]), str(M[5]), _house_o(_house_e({}, str(M[0])), id))
		Interiors.stamp_wild(P)
		_clear_front(P, 3)
		L.append(P)
	plans["m:" + str(k.id)] = L


## the ground in front of a house's door cleared to grass (no tree on the doorstep), `depth` tiles out
static func _clear_front(P: Dictionary, depth: int) -> void:
	var nv: Vector2 = P.nv; var u: Vector2 = P.u
	var half: float = float(P.span) / 2.0 + 0.5
	var seen := {}
	for k in range(1, depth + 1):
		var a := -half
		while a <= half:
			var q: Vector2 = (P.door as Vector2) + nv * (float(P.t) / 2.0 + k - 0.5) + u * a
			var c := Vector2i(floori(q.x), floori(q.y))
			if not seen.has(c): seen[c] = true; Realms._op(c.x, c.y, Realms.T_GRASS)
			a += 0.5


## a point a metres across a plan's room and k in from its doorway's inner face (Interiors' frame, turned with the house)
static func at_in(P: Dictionary, a: float, k: float) -> Vector2:
	return (P.door as Vector2) - (P.nv as Vector2) * (k + float(P.t) / 2.0) + (P.u as Vector2) * a


## where a shop's keeper stands (behind the counter, facing the door) and where you stand to deal (in front of it)
static func keeper_spots(P: Dictionary) -> Dictionary:
	var R := _rd()
	for it: Dictionary in P.items:
		if str(it.k) != "counter": continue
		var hz: float = (it.size as Vector3).z / 2.0
		var fwd := Vector2(sin(float(it.ry)), cos(float(it.ry)))   # the counter's front, toward the customer
		return {"keeper": (it.at as Vector2) - fwd * (hz + float(R.get("keeper_back", 0.36))), "you": (it.at as Vector2) + fwd * (hz + float(R.get("customer_off", 0.55))), "ry": float(it.ry)}
	return {"keeper": at_in(P, 0.0, float(P.DP) * 0.7), "you": at_in(P, 0.0, float(P.DP) * 0.35), "ry": float(P.yaw)}


## the room inside a plan's walls, for a station's "room" (WorkRooms.inside); the houses here are never turned
static func room_rect(P: Dictionary) -> Rect2:
	var r: Rect2 = P.rect
	var t: float = P.t
	return Rect2(r.position.x + t, r.position.y + t, r.size.x - 2.0 * t, r.size.y - 2.0 * t)


func town_at(x: float, z: float, r := 16.0):
	for T in Realms.towns:
		if Vector2(x - T.x, z - T.z).length() < r: return T
	return null


func build_town(T: Dictionary) -> void:
	var n := Node3D.new(); n.name = "town_" + T.id; add_child(n)
	built[T.id] = n
	var K: Dictionary = Realms.K[T.k]
	ArchKit.style_now = str(T.k)   # its houses in its kingdom's style (architecture pass)
	var home: bool = K.get("home", false)
	var wallc := Color("#d8cbb0") if home else Color(K.wall).lightened(0.6)   # the plaster is mid-grey: a tint can only darken it
	var roofc := Color("#8a3a22") if home else Color(K.roof)
	var x: float = T.x; var z: float = T.z
	var y0 := Wild.gy(x, z)
	var inn := {"sk": "inn", "bk": T.bk, "k": T.k, "id": T.id + ":inn", "name": "The %s %s" % [INNA[abs(hash(T.id)) % 6], INNB[abs(hash(T.id + "b")) % 6]]}
	var E: Array = _rd().get("town", [])
	var L: Array = plans.get(T.id, [])
	for hi in L.size():
		var P: Dictionary = L[hi]
		var e: Dictionary = E[hi] if hi < E.size() else {}
		var H := Interiors.shell(n, P, y0, {"wall": wallc, "roof": roofc, "iron": bool(e.get("iron", false))})
		Interiors.add(T.id, H)
		if not Realms.TOWNW.has(hi): continue
		# the inn and the shops: the keeper works behind the counter inside (owner, 21 Dec 2026)
		var sk := trade_of(T, hi)
		if sk == "inn":
			_sign(n, P, y0, inn.name, Color("#ffb060"))
			var S := keeper_spots(P)
			var f := _folk(n, "villager", "#7a4a2a", "#e8c070", _v3(S.keeper, y0 + 0.06), 1.0, "innkeeper"); f.rotation.y = float(S.ry); f.activity = "work"
			stations.append({"key": "inn", "n": inn.name, "x": (S.you as Vector2).x, "z": (S.you as Vector2).y, "shop": inn, "town": T.id, "room": room_rect(P)})
		else:
			_shop(n, T, K, sk, P, y0, T.id + ":" + sk)
	# the well, lamp posts, the town's name
	# (sized to its one solid tile, so nothing walks through its stones)
	var well := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.56; cm.bottom_radius = 0.6; cm.height = 0.9; well.mesh = cm
	well.material_override = Art.surface("castle", Color("#9a948c"), 0.5); well.position = Vector3(x + 0.5, y0 + 0.45, z + 0.5); n.add_child(well)
	_box(n, Vector3(1.4, 0.12, 0.12), Vector3(x + 0.5, y0 + 1.9, z + 0.5), HouseKit.mat("ladder", Color("#8a7a68")))
	for s2 in [-1, 1]: _box(n, Vector3(0.12, 1.5, 0.12), Vector3(x + 0.5 + s2 * 0.6, y0 + 1.15, z + 0.5), HouseKit.mat("ladder", Color("#8a7a68")))
	ArchKit.style_now = ""
	Signs.posted(n, T.name, Vector3(x + 0.5, Wild.gy(x + 0.5, z + 12.0), z + 12.0))   # over the lane where you come in from the south
	for q in [Vector2(-6, 6), Vector2(6, 6), Vector2(-6, -7), Vector2(6, -7)]:
		_box(n, Vector3(0.12, 2.4, 0.12), Vector3(x + q.x, y0 + 1.2, z + q.y), HouseKit.mat("trim"))
		HouseKit.lantern(n, Vector3(x + q.x, y0 + 2.54, z + q.y))   # (it was a bright yellow cube)


static func _v3(q: Vector2, y: float) -> Vector3: return Vector3(q.x, y, q.y)


## the trade's name on a board hung out over a house's doorway
func _sign(n: Node3D, P: Dictionary, y0: float, text: String, c: Color) -> void:
	var nv: Vector2 = P.nv
	var bp: Vector2 = (P.door as Vector2) + nv * (float(P.t) / 2.0 + 0.55)
	Signs.board(n, text, Vector3(bp.x, y0 + 2.55, bp.y), 0.0 if str(P.side) in ["n", "s"] else PI / 2.0, c, minf(2.2, float(P.span) - 0.6), 0.42)


## a shop you walk into, its keeper behind the counter inside (was a stall in the square, stallMesh; owner, 21 Dec 2026)
func _shop(n: Node3D, T, K: Dictionary, sk: String, P: Dictionary, y0: float, id: String) -> void:
	var k: Dictionary = SHOPK[sk]
	_sign(n, P, y0, k.n, Color(k.c).lerp(Color("#f0d08a"), 0.3))
	var S := keeper_spots(P)
	var f := _folk(n, k.folk, ["#5a4a2a", "#3a6a3a", "#2a3a6a", "#6a2a2a"][abs(hash(id)) % 4], "#e0c890", _v3(S.keeper, y0 + 0.06), 1.0, str(k.n).to_lower().replace(" ", "_"))
	f.rotation.y = float(S.ry); f.activity = "work"; f.work_hint = "shopkeeper"
	var tn: String = T.name if T is Dictionary and T.has("name") and not T.has("dun") else K.name
	stations.append({"key": "tshop", "n": k.n + " of " + tn, "x": (S.you as Vector2).x, "z": (S.you as Vector2).y, "room": room_rect(P), "shop": {"sk": sk, "bk": K.bk if T == null else T.bk, "k": K.id, "id": id, "name": k.n + " of " + tn}, "town": T.id if T is Dictionary and T.has("id") and not T.has("dun") else "m:" + K.id})


## the market outside a kingdom's south gate (realmMarket): a row of walk-in shops now, not stalls (Realms.MARKETH)
func build_market(id: String) -> void:
	var K: Dictionary = Realms.K[id]
	var n := Node3D.new(); n.name = "market_" + id; add_child(n)
	built["m:" + id] = n
	ArchKit.style_now = id
	var L: Array = plans.get("m:" + id, [])
	var wallc := Color(K.wall).lightened(0.6); var roofc := Color(K.roof)
	for i in L.size():
		var P: Dictionary = L[i]
		var c: Vector2 = (P.rect as Rect2).get_center()
		var y0 := Wild.gy(c.x, c.y)
		var H := Interiors.shell(n, P, y0, {"wall": wallc, "roof": roofc, "foot_h": 0.45 if i % 2 == 0 else 0.41})
		Interiors.add("m:" + id, H)
		_shop(n, null, K, str(Realms.MARKETH[i][0]), P, y0, id + ":" + str(Realms.MARKETH[i][0]))
	ArchKit.style_now = ""
	var z: float = K.z + 28.0
	Signs.posted(n, K.name + " Market", Vector3(K.x + 0.5, Wild.gy(K.x + 0.5, z - 4.5), z - 4.5))


func unbuild(id: String) -> void:
	if built.has(id): built[id].queue_free(); built.erase(id)
	stations = stations.filter(func(s): return s.town != id)
	if crowds.has(id): crowds.erase(id)
	Interiors.drop(id)
	Interiors.forget_streets(id)


func near_station():
	var best = null; var bd := 2.4
	for s in stations:
		if not WorkRooms.inside(s, g.player.x, g.player.z): continue   # served inside the shop
		var d := Vector2(s.x - g.player.x, s.z - g.player.z).length()
		if d < bd: bd = d; best = s
	return best


# ---------------------------------------------------------------- the shops (tshopStock, tPrice, tshopClick)

func block() -> int: return int(Time.get_unix_time_from_system() / 1800.0)


func stock(sh: Dictionary) -> Array:
	var blk := block()
	seed(hash(sh.id + "|" + str(blk)))
	var lv: int = maxi(1, int(Realms.rk(g, sh.k).get("l", 1)))
	var top := mini(6, 2 + lv / 3 + (1 if g.quests.rank() >= 4 else 0)) if g.quests.has_method("rank") else mini(6, 2 + lv / 3)
	var R2 := func(): return mini(top, 1 + int(randf() * randf() * (top + 1)))
	var f: int = maxi(1, g.best_floor)
	var L: Array = []
	match sh.sk:
		"trink":
			for i in 6:
				var it: Dictionary = DB.make_gear("trk", R2.call() + (1 if i == 5 else 0), f)
				var T: Array = TTHEME.get(sh.bk, TTHEME.plains)
				it.name = T[0][randi() % T[0].size()] + " " + str(it.name).replace(DB.RN[it.rar] + " ", "")
				for k in T[1]: it.s[k] = float(it.s.get(k, 0.0)) + float(T[1][k]) * (1.0 + it.rar * 0.35)
				it.custom = sh.bk
				L.append(it)
		"gem":
			for i in 6: L.append(DB.make_gem(R2.call()))
		"arms":
			for i in 6: L.append(DB.make_item(R2.call(), f, "atk" if i < 3 else "arm"))
		"alch":
			L.append({"cat": "potion", "name": "Healing Potion", "rar": 1})
			for i in 5:
				var e: Array = ELIX[randi() % ELIX.size()]; var t := 1 + randi() % 3
				L.append({"cat": "elix", "elix": e[0], "name": e[1] + ("" if t == 1 else " " + ["", "II", "III"][t - 1]), "v": float(e[2]) * t, "min": 10 * t, "rar": t + 1})
	randomize()
	for i in L.size(): L[i].sid = "%s|%d|%d" % [sh.id, blk, i]
	return L


func price(it: Dictionary) -> int:
	if it.cat == "elix": return roundi(40.0 * g.stations.shop_f() * pow(it.rar, 1.6))
	return roundi(g.stations.price(it) * (1.3 if it.has("custom") else 1.0))


func elix_txt(it: Dictionary) -> String:
	var v: String = ("+%d%%" % roundi(it.v * 100.0)) if it.elix in PCT else ("+%s" % str(snappedf(it.v, 0.1)))
	return "%s %s for %d minutes" % [v, Player.STAT_NAMES.get(it.elix, it.elix), it.min]


func buy(sh: Dictionary, i: int) -> String:
	var L := stock(sh)
	if i < 0 or i >= L.size(): return ""
	var it: Dictionary = L[i]; var p = g.player; var c := price(it)
	var TB: Array = g.prog.get("tbuy", [])
	if p.coins < c: return "Not enough coins."
	if it.cat != "potion" and it.sid in TB: return "Sold."
	if it.cat == "potion":
		if p.potions >= 5: return "Your potion belt is full."
		p.potions += 1
	elif it.cat == "elix":
		var E: Array = g.prog.get("elix", [])
		E.append({"k": it.elix, "v": it.v, "u": Time.get_unix_time_from_system() + it.min * 60.0, "n": it.name})
		g.prog.elix = E
		p.recompute()
	else:
		if p.bag.size() >= p.BAGMAX: return "Your pack is full."
		var o: Dictionary = it.duplicate(true); o.erase("sid")
		g.stations.take_home(o)
	p.coins -= c
	if it.cat != "potion":
		TB.append(it.sid)
		if TB.size() > 300: TB = TB.slice(-200)
		g.prog.tbuy = TB
	Sfx.play("coin", -6.0)
	if it.cat == "potion": return "Bought a Healing Potion."
	if it.cat == "elix": return "You drink the %s: %s." % [it.name, elix_txt(it)]
	return "Bought %s." % DB.full_name(it)


func inn_cost() -> int: return roundi(20.0 * g.stations.shop_f())


func inn(what: String) -> String:
	var c := inn_cost() / 2 if what == "ale" else inn_cost()
	var p = g.player
	if p.coins < c: return "Not enough coins."
	p.coins -= c
	if what != "ale":
		p.hp = p.max_hp; p.burn = 0.0; p.pT = 0.0
		Sfx.play("chest")
		if what == "rest": return "You sleep soundly for a while and wake fully rested."
		Aldmoor.sleep_on(g)
		return "You sleep until %s and wake fully rested." % ("nightfall" if Aldmoor.late(g) else "morning")
	var D := Realms.dip(g)
	var pool: Array = GOSSIP.duplicate()
	for l in D.log.slice(0, 4): pool.append("Did you hear? " + str(l))
	Sfx.play("coin")
	g.prog.inn_talk = "\"" + str(pool.pick_random()) + "\""
	return "You buy a round. Tongues loosen."


## the elixirs you've drunk bless your stats until they wear off
static func stats(g, st: Dictionary) -> void:
	if g == null or not (g.prog is Dictionary) or not g.prog.has("elix"): return
	var now := Time.get_unix_time_from_system()
	for e in g.prog.elix:
		if float(e.u) > now: st[e.k] = float(st.get(e.k, 0.0)) + float(e.v)


# ---------------------------------------------------------------- crowds (crowdFor, crowdTick)

const YOUR_ROOM := 1.2     # the street folk keep this far from you

func _spot(c: Vector2, r: float):
	for t in 30:
		var a := randf() * TAU; var d := randf() * r
		var q := c + Vector2(cos(a), sin(a)) * d
		if _open(q) and q.distance_to(Vector2(g.player.x, g.player.z)) > YOUR_ROOM * 2.0: return q
	return null


## open street: not inside a house, a body's width clear of every wall, dry
func _open(q: Vector2) -> bool:
	if g.wild.tile(floori(q.x), floori(q.y)) == Wild.T_HFLOOR: return false
	for o: Vector2 in [Vector2.ZERO, Vector2(0.3, 0), Vector2(0, 0.3), Vector2(-0.3, 0), Vector2(0, -0.3)]:
		if g.wild.is_wall(q.x + o.x, q.y + o.y): return false
	return not g.wild.in_water(q.x, q.y)


## someone wandering the streets (x, z, tx, tz, w) makes room: steps aside if you have come to stand on them, and turns
## off rather than walk into your face
func _make_room(v: Dictionary) -> void:
	var p := Vector2(g.player.x, g.player.z); var off := Vector2(v.x, v.z) - p; var to := Vector2(float(v.tx), float(v.tz)) - p
	if off.length() >= YOUR_ROOM + 0.3: return
	if off.length() < YOUR_ROOM and to.length() < YOUR_ROOM * 1.4:
		var a: float = off.angle() if off.length() > 0.05 else float(int(v.get("i", 0)))
		for t: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2, PI]:
			var q := p + Vector2.from_angle(a + t) * YOUR_ROOM * 1.7
			if _open(q): v.tx = q.x; v.tz = q.y; v.w = 3.0 + randf() * 3.0; return
	if (to - off).dot(off) < 0.0 and Geometry2D.get_closest_point_to_segment(Vector2.ZERO, off, to).length() < YOUR_ROOM:
		v.tx = v.x; v.tz = v.z; v.w = 0.0   # stands until there is somewhere else to go


const CROWDK := ["villager", "villager", "merchant", "robe", "villager", "guard"]
const CROWDC := ["#7a5a3a", "#3a5a7a", "#6a3a4a", "#4a6a3a", "#8a6a2a", "#5a4a6a", "#2a4a4a"]


func crowd_for(id: String, c: Vector2, r: float, n: int, doors, par: Node3D) -> void:
	var list: Array = []
	for i in n:
		var q = _spot(c, r)
		if q == null: continue
		var kid := i % 7 == 6
		var f := _folk(par, CROWDK[i % CROWDK.size()], CROWDC[i % CROWDC.size()], "", Vector3(q.x, Wild.gy(q.x, q.y), q.y), 0.7 if kid else 1.0)
		list.append({"node": f, "x": q.x, "z": q.y, "tx": q.x, "tz": q.y, "w": randf() * 3.0, "home": doors[i % doors.size()] if doors is Array and not doors.is_empty() else null, "kid": kid})
	crowds[id] = {"list": list, "c": c, "r": r}


## the hour of the day (0..24), as People.hour
func _hour() -> float:
	return fmod((g.sky.tod if g.sky else 0.25) * 24.0 + 6.0, 24.0)


## a road town's townsfolk (task 59): the twelve of its crowd, each with a stable key (tv:<town>:<i>), a name from its
## land's pool and, for most, a home (data/homes_roads.json "live": TOWNH house -> crowd indices; travellers lodge at the
## inn). By day they walk the square; from the evening they go home along the streets (Interiors.street_path, then
## route through the door), sit and eat, then sleep in their beds until morning, and can be talked to all the while.
## The two guards keep watch by the lamps at night.
## A kingdom's townsfolk use the same code (package D): T is then {id: "k:<realm>", realm, x, z, bk, name}, par the
## kingdom's node and R its "kingdoms" data (18 folk; "live" with "ri0" 1, since each house's own resident sleeps in its
## first bed; three guards keep watch in the great hall at night, "posts"), plus the six named residents of the houses
## (World2.HOUSEN: the innkeeper, the weaver ... keys home:<realm>:<i>, at work inside by day, HOUSEL's lines) and the
## ruler's steward in the great hall.
func town_crowd(T: Dictionary, par: Node3D = null, R: Dictionary = {}) -> void:
	if R.is_empty(): R = _rd()
	var Hs: Array = Interiors.houses.get(T.id, [])
	var live: Dictionary = R.get("live", {})
	var watch: Dictionary = R.get("watch", {})
	var posts: Dictionary = R.get("posts", {})
	var ri0: int = int(R.get("ri0", 0))
	var NM: Dictionary = R.get("names", _rd().get("names", {}))
	var names: Dictionary = NM.get(str(T.bk), NM.get("plains", {}))
	var wn: Array = R.get("wander", [0.0, 0.0, 13.0])
	var c := Vector2(float(T.x) + float(wn[0]), float(T.z) + float(wn[1]))
	var hr := _hour()
	var night := Interiors.home_time(hr)
	var list: Array = []
	var used := {}
	if par == null: par = built[T.id]
	for i in int(R.get("crowd", 12)):
		var key := "tv:%s:%d" % [T.id, i]
		var kid := i % 7 == 6
		var kind: String = CROWDK[i % CROWDK.size()]
		var sex := "m" if (absi(hash(key)) / 7) % 2 == 0 else "f"
		var pool: Array = names.get(sex, ["Tam"])
		var ni: int = absi(hash(key + "n")) % pool.size()
		for t in pool.size():
			if not used.has(pool[(ni + t) % pool.size()]): ni = (ni + t) % pool.size(); break
		var nm: String = str(pool[ni]); used[nm] = true
		var hi := -1; var ri := 0
		for hk in live:
			var A: Array = live[hk]
			for j in A.size():
				if int(A[j]) == i: hi = int(hk); ri = j + ri0
		var job := "a villager of %s" % T.name
		if kid: job = "a child of %s" % T.name
		elif kind == "guard": job = "a guard of %s" % T.name
		elif kind == "merchant": job = "a travelling merchant, lodging at the inn"
		elif kind == "robe": job = "a travelling scholar, lodging at the inn"
		var v := {"x": T.x, "z": T.z, "ry": 0.0, "key": key, "name": nm, "vis": true, "asleep": false, "i": i, "hi": hi, "ri": ri, "kid": kid,
			"mode": "out", "path": [], "w": randf() * 3.0, "tx": T.x, "tz": T.z, "pose": "", "watch": watch.get(str(i), []),
			"extra": {"job": job, "g": sex, "age": "child" if kid else "adult"}}
		if posts.has(str(i)) and not Hs.is_empty():   # a kingdom's guard: on watch in the great hall at night
			var pq: Array = posts[str(i)]
			hi = 0; v.hi = 0; v.post = at_in((Hs[0] as Dictionary).P, float(pq[0]), float(pq[1]))
			v.extra.job = "a guard of the great hall of %s" % T.name
		var H = Hs[hi] if hi >= 0 and hi < Hs.size() else null
		if H != null and night:   # a crowd made at night starts at home
			var sp := _home_spot(v, H, hr)
			v.x = (sp.at as Vector2).x; v.z = (sp.at as Vector2).y; v.mode = "in"
		else:
			var q = _spot(c, float(wn[2]))
			if q == null: q = c + Vector2(2.0 + i * 0.4, 2.0)
			v.x = q.x; v.z = q.y; v.tx = q.x; v.tz = q.y
		var f := _folk(par, kind, CROWDC[i % CROWDC.size()], "", Vector3(v.x, _floor_y(T, v.x, v.z), v.z), 0.7 if kid else 1.0, sex, hash(key))   # the same face every visit
		v.node = f
		list.append(v)
		if H != null: (H.res as Array).append(v)
		elif not Hs.is_empty(): (Hs[0].res as Array).append(v)   # the guards: talkable through the inn's list (no home)
	if T.has("realm"): _kingdom_folk(T, par, R, Hs, list, hr)
	crowds[T.id] = {"list": list, "c": c, "r": float(wn[2]), "town": T}


## a kingdom's named residents, one in each house (World2.HOUSEN), and the ruler's steward in the great hall: they stay
## at home (at work inside by day, at table in the evening, in bed at night), keys home:<realm>:<i>
func _kingdom_folk(T: Dictionary, par: Node3D, R: Dictionary, Hs: Array, list: Array, hr: float) -> void:
	var K: Dictionary = Realms.K[T.realm]
	var pool: Array = R.get("named", ["Ada"])
	var taken := {}
	for hi in range(0, mini(Hs.size(), World2.HOUSEN.size() + 1)):
		var H: Dictionary = Hs[hi]
		var P: Dictionary = H.P
		var key := "home:%s:%d" % [T.realm, hi]
		var ni: int = Talk.h32(key) % pool.size()
		while taken.has(ni) and taken.size() < pool.size(): ni = (ni + 1) % pool.size()
		taken[ni] = true
		var first: String = str(pool[ni])
		var sex := "f" if first in ["Ada", "Cosma", "Edda", "Gisla", "Merel", "Tamsin", "Wynn"] else "m"
		var v := {"x": 0.0, "z": 0.0, "ry": 0.0, "key": key, "vis": true, "asleep": false, "i": -1, "hi": hi, "ri": 0, "kid": false,
			"mode": "in", "path": [], "w": 0.0, "tx": 0.0, "tz": 0.0, "pose": "", "watch": [], "stay": true}
		var kind := "noble"
		if hi == 0:   # the steward, standing by the throne day and night
			var w0: Dictionary = Interiors.resident(H, 0).work
			v.post = (w0.at as Vector2) + (P.u as Vector2) * float(R.get("steward", 1.2))
			v.post_ry = float(P.yaw)   # facing the doors
			v.name = "%s the Steward" % first
			var SL: Array = []
			for l: String in World2.STEWARDL: SL.append(l.format({"r": str(K.ruler), "k": str(K.name)}))
			v.extra = {"job": "the steward of %s" % str(K.ruler), "g": sex, "age": "adult", "who": {"lines": SL, "noRom": true}}
		else:
			var HN: Array = World2.HOUSEN[(hi - 1) % World2.HOUSEN.size()]
			kind = str(HN[1])
			v.name = "%s %s" % [first, str(HN[2])]
			v.extra = {"job": "%s of %s" % [str(HN[2]), str(K.name)], "g": sex, "age": "adult", "who": {"lines": World2.HOUSEL.get(str(HN[0]), [])}}
			var has_counter := false
			for it: Dictionary in P.items: if str(it.k) == "counter": has_counter = true
			if has_counter: var KS := keeper_spots(P); v.work = {"at": KS.keeper, "ry": KS.ry}   # the innkeeper behind the counter
		var sp := _home_spot(v, H, hr)
		v.x = (sp.at as Vector2).x; v.z = (sp.at as Vector2).y
		var f := _folk(par, kind, CROWDC[hi % CROWDC.size()], "", Vector3(v.x, _floor_y(T, v.x, v.z), v.z), 1.0, sex, hash(key))
		v.node = f
		list.append(v)
		(H.res as Array).append(v)


## where someone who lives in house H is at hour hr while at home: a guard's or the steward's post, a named resident's
## work by day, else Interiors.night_spot (bed, seat, work)
func _home_spot(v: Dictionary, H: Dictionary, hr: float) -> Dictionary:
	if v.has("post"): return {"at": v.post, "ry": float(v.get("post_ry", (H.P as Dictionary).yaw)), "clip": ""}
	if bool(v.get("stay", false)) and not Interiors.home_time(hr):
		var w: Dictionary = v.get("work", Interiors.resident(H, int(v.ri)).work)
		return {"at": w.at, "ry": float(w.ry), "clip": "work"}
	return Interiors.night_spot(H, int(v.ri), hr)


## the floor under a point in a town: a house's planks, or the ground
func _floor_y(T: Dictionary, x: float, z: float) -> float:
	for H: Dictionary in Interiors.houses.get(T.id, []):
		if Interiors.hit_point((H.P as Dictionary).foot, x, z, 0.0): return float(H.y0) + 0.06
	return Wild.gy(x, z)


## a resident's pose at home (Folk.home_pose)
func _pose(v: Dictionary, clip: String, H := {}) -> void:
	if str(v.get("pose", "")) == clip: return
	v.pose = clip
	var f: Folk = v.node
	f.home_pose(clip, "" if H.is_empty() else str(H.id))
	v.asleep = clip == "sleep_bed"


## place a resident's body for their pose (after _pose); ry: the spot's yaw
func _place(T: Dictionary, v: Dictionary, H: Dictionary, ry: float) -> void:
	var f: Folk = v.node
	var y := _floor_y(T, v.x, v.z)
	if str(v.pose) == "sleep_bed":
		f.lie(Vector3(v.x, float(H.y0) + HomeKit.MATTRESS.bed, v.z), ry)
		return
	f.position = Vector3(v.x, y, v.z)
	f.rotation.y = ry


func _town_folk(C: Dictionary, dt: float) -> void:
	var T: Dictionary = C.town
	var p = g.player
	var hr := _hour()
	var night := Interiors.home_time(hr)
	var Hs: Array = Interiors.houses.get(T.id, [])
	var R := _rd()
	var area := Rect2i(int(T.x) - 27, int(T.z) - 27, 55, 55)   # (a kingdom's 44 x 44 inside its walls too)
	var hide_r: float = float(R.get("indoor_hide", 40.0))
	for v: Dictionary in C.list:
		var f: Folk = v.node
		if not is_instance_valid(f): continue
		var spd: float = float(R.get("kid_speed", 1.1)) if v.kid else float(R.get("walk_speed", 1.3))
		var H = Hs[int(v.hi)] if int(v.hi) >= 0 and int(v.hi) < Hs.size() else null
		var here := Vector2(v.x, v.z)
		var ry: float = float(v.ry)
		var indoors := false
		if H != null and (night or bool(v.get("stay", false))):
			indoors = true
			match str(v.mode):
				"out", "leaving":
					_pose(v, "")
					var sp: Dictionary = _home_spot(v, H, hr)
					if Interiors.hit_point((H.P as Dictionary).room, v.x, v.z, 0.0): v.path = Interiors.via(H.P, here, sp.at) + [sp.at]
					else:
						var L: Array = Interiors.street_path(g.wild, here, (H.P as Dictionary).out, area, str(T.id))
						L.append_array(Interiors.route(H, sp.at, true).slice(1))
						v.path = L
					v.mode = "going"
					indoors = false
				"going":
					indoors = Interiors.hit_point((H.P as Dictionary).room, v.x, v.z, 0.0)
					if Interiors.walk(v, dt, spd): v.mode = "in"
					ry = float(v.ry)
				"in":
					var sp2: Dictionary = _home_spot(v, H, hr)
					if here.distance_to(sp2.at) > 0.05:
						_pose(v, "")
						if (v.path as Array).is_empty(): v.path = Interiors.via(H.P, here, sp2.at) + [sp2.at]
						Interiors.walk(v, dt, spd * 0.8)
						ry = float(v.ry)
					else:
						v.path = []
						if v.has("post"): v.asleep = false
						_pose(v, str(sp2.clip), H)
						ry = float(sp2.ry)
		elif H != null and str(v.mode) != "out":   # morning: back out through the door
			if str(v.mode) != "leaving":
				_pose(v, "")
				v.path = Interiors.route(H, here, false).slice(1) if Interiors.hit_point((H.P as Dictionary).room, v.x, v.z, 0.0) else []
				if (v.path as Array).is_empty() and Interiors.hit_point((H.P as Dictionary).foot, v.x, v.z, 0.0): v.path = [(H.P as Dictionary).out]   # caught in the doorway: step out first
				v.mode = "leaving"
			if Interiors.walk(v, dt, spd): v.mode = "out"; v.w = 0.0; v.tx = v.x; v.tz = v.z
			ry = float(v.ry)
			indoors = Interiors.hit_point((H.P as Dictionary).room, v.x, v.z, 0.0)
		elif night and not (v.watch as Array).is_empty():   # a guard's watch by a lamp, facing the square
			var w: Array = v.watch
			var post := Vector2(T.x + float(w[0]), T.z + float(w[1]))
			var tgt := post + (Vector2(T.x, T.z) - post).normalized() * 0.8
			if here.distance_to(tgt) > 0.1:
				v.path = [tgt]; Interiors.walk(v, dt, spd); ry = float(v.ry)
			else:
				var dv := Vector2(T.x, T.z) - here; ry = atan2(dv.x, dv.y)
		else:   # the day: about the square
			if not str(v.pose).is_empty(): _pose(v, "")
			v.w = float(v.w) - dt
			if float(v.w) <= 0.0:
				v.w = 3.0 + randf() * 6.0
				var q = _spot(C.c, C.r)
				if q != null: v.tx = q.x; v.tz = q.y
			_make_room(v)
			var d := Vector2(float(v.tx) - v.x, float(v.tz) - v.z)
			if d.length() > 0.2:
				var st := d.normalized() * spd * dt
				# about the square only: a straight line to a spot could run in at a doorway and stick at the far wall
				if not g.wild.collide(v.x + st.x, v.z + st.y, 0.25) and g.wild.tile(floori(v.x + st.x), floori(v.z + st.y)) != Wild.T_HFLOOR: v.x += st.x; v.z += st.y
				else: v.w = 0.0
				ry = lerp_angle(ry, atan2(d.x, d.y), minf(1.0, dt * 6.0))
		v.ry = ry
		v.vis = not (indoors and Vector2(v.x - p.x, v.z - p.z).length() > hide_r)
		f.visible = v.vis
		if H != null: _place(T, v, H, ry)
		else: f.position = Vector3(v.x, _floor_y(T, v.x, v.z), v.z); f.rotation.y = ry


func _crowds(dt: float) -> void:
	var p = g.player
	var tod: float = g.sky.tod
	var night := tod > 0.6 or tod < 0.03
	var eve := tod >= 0.45 and tod <= 0.6
	for id in Realms.K:
		var K: Dictionary = Realms.K[id]
		if K.get("home", false): continue
		var cid: String = "k:" + str(id)
		var dd := Vector2(K.x - p.x, K.z - p.z).length()
		if dd < 90.0 and not crowds.has(cid) and g.realm_world.built.has(id) and g.turn():   # its folk live in its walk-in houses (package D)
			town_crowd({"id": cid, "realm": id, "x": K.x, "z": K.z, "bk": K.bk, "name": K.name}, g.realm_world.built[id], RealmWorld.kd())
		elif dd > 130.0 and crowds.has(cid):
			for v in crowds[cid].list:
				if is_instance_valid(v.node): v.node.queue_free()
			for H: Dictionary in Interiors.houses.get(cid, []): (H.res as Array).clear()
			crowds.erase(cid)
	for T in Realms.towns:
		if built.has(T.id) and not crowds.has(T.id) and Vector2(T.x - p.x, T.z - p.z).length() < 90.0 and g.turn(): town_crowd(T)
	for id in crowds:
		var C: Dictionary = crowds[id]
		if C.has("town"):
			_town_folk(C, dt); continue
		for v in C.list:
			if not is_instance_valid(v.node): continue
			var h = v.home
			if night and h != null: v.tx = h.x; v.tz = h.z
			elif night: v.node.visible = Vector2(v.x - p.x, v.z - p.z).length() < 10.0
			else:
				v.node.visible = true
				v.w -= dt
				if v.w <= 0.0:
					v.w = 3.0 + randf() * 6.0
					var q = _spot(C.c, 6.0 if eve else C.r)
					if q != null: v.tx = q.x; v.tz = q.y
				_make_room(v)
			var d := Vector2(v.tx - v.x, v.tz - v.z)
			if d.length() > 0.2:
				var st := d.normalized() * (1.1 if v.kid else 1.3) * dt
				if not g.wild.is_wall(v.x + st.x, v.z + st.y): v.x += st.x; v.z += st.y
				else: v.w = 0.0
				v.node.rotation.y = lerp_angle(v.node.rotation.y, atan2(d.x, d.y), min(1.0, dt * 6.0))
			elif night and h != null: v.node.visible = false   # home for the night
			v.node.position = Vector3(v.x, Wild.gy(v.x, v.z), v.z)


# ---------------------------------------------------------------- allies: wagon guards and your side of a war

func ally(col: String, kind: String, x: float, z: float, war := "", wagon = null) -> Dictionary:
	var node := _folk(self, "archer" if kind == "bow" else "soldier", col, "#d8d8e0" if kind == "bow" else "#f6cf4e", Vector3(x, Wild.gy(x, z), z))
	var hp: float = (120.0 + g.floor_n * 8.0) * (1.6 if wagon != null else 1.0)
	var a := {"node": node, "x": x, "z": z, "hp": hp, "max": hp, "bow": kind == "bow", "cd": randf(), "goal": Vector2(x, z), "war": war, "wagon": wagon}
	allies.append(a)
	return a


## a gate break beside a settlement (Gates.town_of): its guards and militia come out to the edge facing the tear and
## fight what comes near (P3#16: ten guards stood by while its monsters walked into Greenhollow). Numbers: ranks.json
## break.defend. They go home when the break is quelled or put away.
func muster(q: Dictionary, Z: Dictionary, alive: Array) -> void:
	var DF: Dictionary = g.gates.R.get("break", {}).get("defend", {})
	var id := str(q.id)
	var have := allies.filter(func(a): return str(a.get("mil", "")) == id).size()
	var want := int(DF.get("militia", 4))
	if have >= want: return
	var tear := Vector2(float(q.x), float(q.z))
	var rc: Rect2 = Z.rect
	var edge := Vector2(clampf(tear.x, rc.position.x, rc.end.x), clampf(tear.y, rc.position.y, rc.end.y))
	if float(Z.r) > 0.0: edge += (tear - edge).normalized() * float(Z.r)
	var out := (tear - edge).normalized() if tear.distance_to(edge) > 0.1 else Vector2(1, 0)
	var lv := int(q.get("lv", 1))
	var sd := Vector2(-out.y, out.x)
	for i in range(have, want):
		var pt := edge + out * 3.0 + sd * (float(i) - (want - 1) / 2.0) * 1.6
		for t in 6:
			if not g.wild.is_wall(pt.x, pt.y) and not g.wild.in_water(pt.x, pt.y): break
			pt += out * 1.0
		var a := ally("#6a5a3a", "bow" if i % 2 == 1 else "spear", pt.x, pt.y)
		a.mil = id; a.goal = pt
		a.hp = 120.0 + lv * 8.0; a.max = a.hp
		a.dm = (10.0 + lv * 1.6) / (10.0 + g.floor_n * 1.6)   # they fight at the break's level, not the land's
	if have == 0: g.say("%s's guards come out to meet the tear." % zone_name(Z), Color("#e8d8b0"))


## a settlement's name, from its SafeZone id
static func zone_name(Z: Dictionary) -> String:
	var id := str(Z.get("id", ""))
	var pr := id.split(":")
	match pr[0]:
		"town":
			for T in Realms.towns:
				if str(T.id) == id.substr(5): return str(T.name)
		"king":
			if Realms.K.has(id.substr(5)): return str(Realms.K[id.substr(5)].name)
		"village":
			var P = Structs.by.get(id.substr(8))
			if P is Dictionary: return str(P.get("name", "the village"))
			return "the village"
		"aldmoor": return "Aldmoor"
		"lower": return "Lower Aldmoor"
		"post": return "the coach post"
	return "the town"


## the thanks of a settlement you kept a break from (Gates._defended): its shops' price factor while you are there
static func thanks_f(g) -> float:
	if g == null or g.get("gates") == null or not g.in_wild or not (g.prog is Dictionary): return 1.0
	var G = g.prog.get("gate")
	if not (G is Dictionary) or not (G.get("thanks") is Dictionary) or (G.thanks as Dictionary).is_empty(): return 1.0
	var Z := SafeZone.at(g, g.player.x, g.player.z, 0.0)
	if Z.is_empty() or float(G.thanks.get(str(Z.id), -1.0)) < float(G.get("t", 0.0)): return 1.0
	return 1.0 - float(g.gates.R.get("break", {}).get("defend", {}).get("disc", 0.1))


func _foe_of(a: Dictionary, e) -> bool:
	if a.war != "": return e.get_meta("warK", "") == a.war
	return e.has_meta("wgt") or e.has_meta("wild") or e.has_meta("gbreak")   # guards fight a gate break's monsters too


## an ally's step, or along what stands in its way (the first tree held it for good), the same way round until that is shut too
## shortcut: no path-finding, so a dead end keeps it; FoeMind.way_to if allies ever fight among walls
func _step(a: Dictionary, mv: Vector2) -> void:
	var side: float = a.get("side", 1.0)
	for t in [0.0, 0.8, 1.6, -0.8, -1.6]:
		var s := mv.rotated(t * side)
		if g.wild.is_wall(a.x + s.x, a.z + s.y): continue
		a.x += s.x; a.z += s.y
		if t < 0.0: a.side = -side
		return


func _allies(dt: float) -> void:
	for a in allies.duplicate():
		if a.has("mil") and not g.gates.break_live(str(a.mil)) and is_instance_valid(a.node): a.node.queue_free(); allies.erase(a); continue   # the militia go home
		if a.hp <= 0.0 or not is_instance_valid(a.node):
			if is_instance_valid(a.node): g.fx_ring(Vector3(a.x, 0.05, a.z), 0.8, Color("#8a8a8a")); a.node.queue_free()
			allies.erase(a); continue
		a.cd -= dt
		var tgt = null; var bd := 16.0
		var T: Tactics = g.tactics if g.tactics and g.tactics.active() else null
		if T:   # the foe that matters most; wagon guards mind the foes at their wagon (scripts/tactics.gd)
			var wg = a.get("wagon")
			var near = Vector2(wg.x, wg.z) if wg is Dictionary and wg.has("x") else null
			tgt = T.pick_target(a.x, a.z, 16.0, false, func(e): return _foe_of(a, e), near)
			if tgt != null: bd = Vector2(tgt.x - a.x, tgt.z - a.z).length()
		else:
			for e in g.enemies:
				if e.hp <= 0.0 or e.dormant or not _foe_of(a, e): continue
				var d := Vector2(e.x - a.x, e.z - a.z).length()
				if d < bd: bd = d; tgt = e
		var goal: Vector2 = a.goal
		if tgt != null: goal = Vector2(tgt.x, tgt.z)
		var reach := 12.0 if a.bow else 1.3
		var back := Vector2.INF
		if T: back = T.ally_back(a, dt, tgt)   # badly hurt: falls back behind you once (no healing)
		var v := goal - Vector2(a.x, a.z)
		if T:
			var mv := Vector2.ZERO
			if back != Vector2.INF: goal = back
			elif tgt == null: goal = T.ally_spot(a.goal)
			elif not a.bow: goal = T.far_spot(tgt, a.x, a.z)   # on the foe's far side, not in your way
			v = goal - Vector2(a.x, a.z)
			if back != Vector2.INF or tgt == null or not a.bow:
				if v.length() > (Tactics.num("allies.idle_road", 0.6) if tgt == null and back == Vector2.INF else Tactics.num("allies.arrive", 0.25)): mv = v.normalized() * 2.8 * dt
			else:   # a bow keeps its range: in when too far, back off when the foe comes close
				var br: Array = Tactics.D().get("allies", {}).get("bow_range", [6.0, 9.6])
				if bd > float(br[1]): mv = v.normalized() * 2.8 * dt
				elif bd < float(br[0]): mv = -v.normalized() * 2.8 * dt
			_step(a, mv)
			if tgt != null: v = Vector2(tgt.x - a.x, tgt.z - a.z)   # face the foe
		elif v.length() > (reach * 0.8 if tgt != null else 0.6):
			_step(a, v.normalized() * 2.8 * dt)
		if T and tgt != null and back == Vector2.INF: bd = Vector2(tgt.x - a.x, tgt.z - a.z).length()
		if tgt != null and back == Vector2.INF and bd < reach and a.cd <= 0.0:
			a.cd = 1.1 if a.bow else 0.8
			var dmg: float = (10.0 + g.floor_n * 1.6) * (0.8 if a.bow else 1.0) * float(a.get("dm", 1.0))
			tgt.hp -= dmg; tgt.flash = 0.1
			a.node.attack()
			if a.bow: g.fx_line(Vector3(a.x, 1.0 + Wild.gy(a.x, a.z), a.z), Vector3(tgt.x, tgt.eye_y(g.time), tgt.z), Color("#e8d8a0"))
			if tgt.hp <= 0.0: g.kill(tgt)
		for e in g.enemies:
			if e.hp > 0.0 and _foe_of(a, e) and Vector2(e.x - a.x, e.z - a.z).length() < 1.3: a.hp -= e.dmg * 0.5 * dt * g.powers.time_k(e)
		a.node.position = Vector3(a.x, Wild.gy(a.x, a.z), a.z)
		if v.length() > 0.1: a.node.rotation.y = lerp_angle(a.node.rotation.y, atan2(v.x, v.y), min(1.0, dt * 8.0))


# ---------------------------------------------------------------- trade wagons (wagonSpawn, wagonStep, wagonLost, wagonTick)

func is_road(x: float, z: float) -> bool:
	var t: int = g.wild.tile(floori(x), floori(z))
	return t == Wild.T_PATH or t == Wild.T_BRIDGE


func road_near(c: Vector2, r0: float, r1: float):
	for t in 90:
		var a := randf() * TAU; var r := r0 + randf() * (r1 - r0)
		var x := c.x + cos(a) * r; var z := c.y + sin(a) * r
		if is_road(x, z) and int(is_road(x + 1, z)) + int(is_road(x - 1, z)) + int(is_road(x, z + 1)) + int(is_road(x, z - 1)) >= 2:
			return Vector2(floorf(x) + 0.5, floorf(z) + 0.5)
	return null


func at_war(a: String, b: String) -> bool: return Realms.dip(g).war.has(Realms.pk(a, b))
func rel(a: String, b: String) -> float: return float(Realms.dip(g).rel.get(Realms.pk(a, b), 0.0))


## a kingdom's trade wagon: our own covered wagon (caravan_v2, scripts/prop_kit.gd) with its canvas in the realm's colour,
## a yoke of oxen and a pennant; front is +X (the wagon's heading). The box build below is only the fallback.
func wagon_mesh(col: String) -> Node3D:
	var m := Node3D.new(); add_child(m)
	var own: Node3D = PropKit.make("caravan_v2", Color("#ffc46a"), PropKit.DIR, {"canvas": Color(col).lerp(Color("#efe6d2"), 0.55)})
	if own != null:
		own.name = "model"; own.rotation.y = PI / 2.0   # the model's front (+Z) to the wagon's +X
		m.add_child(own)
		m.set_meta("body", own.find_child("caravan_v2_body", true, false))
		m.set_meta("wheels", own.find_children("wheel_*", "Node3D", true, false))
		m.set_meta("model", "caravan_v2")
		var team: Array = []
		for sd in [0.38, -0.38]:   # the oxen either side of the pole (the model's -X side first)
			var ox2 := PackBeast.make("draft:ox")
			if ox2 != null: ox2.position = Vector3(float(Transport.cfg().get("coach", {}).get("team_z", {}).get("ox", 2.6)), 0, sd); ox2.rotation.y = PI / 2.0; m.add_child(ox2)
			team.append(ox2)
		Harness.rig(own, team)   # their yoke, traces and lines
		_box(m, Vector3(0.03, 0.75, 0.03), Vector3(-1.15, 2.2, 0.55), _m("wheel", Color("#3a2a1a")))   # a pennant at the back, in the realm's colour
		_box(m, Vector3(0.36, 0.24, 0.02), Vector3(-0.96, 2.42, 0.55), _m("flag" + col, Color(col)))
		return m
	var bed := _box(m, Vector3(1.5, 0.55, 0.95), Vector3(0, 0.55, 0), _m("wbed", Color("#7a5230")))
	bed.name = "bed"
	var cov := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.55; cm.bottom_radius = 0.55; cm.height = 1.4; cov.mesh = cm
	cov.material_override = _m("cov" + col, Color(col).lerp(Color.WHITE, 0.55)); cov.rotation.z = PI / 2.0; cov.position = Vector3(0, 0.85, 0); cov.scale = Vector3(1, 1, 0.9); m.add_child(cov)
	for q in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		var wh := MeshInstance3D.new(); var wm := CylinderMesh.new(); wm.top_radius = 0.3; wm.bottom_radius = 0.3; wm.height = 0.1; wh.mesh = wm
		wh.material_override = _m("wheel", Color("#3a2a1a")); wh.rotation.x = PI / 2.0; wh.position = Vector3(q.x, 0.3, q.y); m.add_child(wh)
	var ox := PackBeast.make("draft:ox")   # the pack's cow as the ox; it walks when the wagon moves
	if ox != null: ox.position = Vector3(1.45, 0, 0); ox.rotation.y = PI / 2.0; m.add_child(ox)
	else:
		var hm := _m("ox", Color("#6a4426"))
		_box(m, Vector3(0.9, 0.5, 0.35), Vector3(1.4, 0.65, 0), hm)
		_box(m, Vector3(0.3, 0.45, 0.25), Vector3(1.85, 0.9, 0), hm)
		for q in [Vector2(1.1, -0.12), Vector2(1.1, 0.12), Vector2(1.7, -0.12), Vector2(1.7, 0.12)]: _box(m, Vector3(0.08, 0.5, 0.08), Vector3(q.x, 0.2, q.y), hm)
	_box(m, Vector3(0.03, 0.6, 0.03), Vector3(-0.68, 1.5, 0), _m("wheel", Color("#3a2a1a")))
	_box(m, Vector3(0.35, 0.25, 0.02), Vector3(-0.5, 1.65, 0), _m("flag" + col, Color(col)))
	return m


var _hit_m: StandardMaterial3D = null


func _hit_glow() -> StandardMaterial3D:
	if _hit_m == null:
		_hit_m = StandardMaterial3D.new(); _hit_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hit_m.albedo_color = Color(1.0, 0.25, 0.2, 0.45); _hit_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return _hit_m


func wagon_spawn(c: Vector2):
	var q = road_near(c, 30.0, 48.0)
	if q == null: return null
	var near: Array = Realms.K.keys()
	near.sort_custom(func(a, b): return Vector2(Realms.K[a].x - q.x, Realms.K[a].z - q.y).length() < Vector2(Realms.K[b].x - q.x, Realms.K[b].z - q.y).length())
	var org: String = near[0]
	var dsts: Array = Realms.K.keys().filter(func(id): return id != org and not at_war(org, id) and rel(org, id) > -40.0)
	if dsts.is_empty(): return null
	var dst: String = dsts.pick_random()
	var lv := Wild.level_at(q.x, q.y)
	var hp := 380.0 * (1.0 + lv * 0.12)
	var col: String = Realms.RCOL[org]
	var w := {"node": wagon_mesh(col), "x": q.x, "z": q.y, "hp": hp, "max": hp, "org": org, "dst": dst, "hd": randf() * TAU, "vis": {},
		"amb": randf() < (0.65 if rel(org, dst) < 0.0 else 0.45), "ambd": false, "done": false, "flash": 0.0, "id": "wg%d" % randi()}
	w.guards = [ally(col, "spear", q.x + 1.0, q.y + 1.0, "", w), ally(col, "bow", q.x - 1.0, q.y - 1.0, "", w)]
	wagons.append(w)
	return w


func _wagon_step(w: Dictionary, dt: float) -> void:
	var D: Dictionary = Realms.K[w.dst]
	var x0: float = w.x; var z0: float = w.z
	w.flash -= dt
	var att: bool = g.enemies.any(func(e): return e.get_meta("wgt", "") == w.id and e.hp > 0.0 and Vector2(e.x - w.x, e.z - w.z).length() < 6.0)
	if not att:
		var k := "%d,%d" % [floori(w.x), floori(w.z)]
		w.vis[k] = true
		if w.vis.size() > 400: w.vis.clear()
		var best = null; var bs := -1e9
		for a in 16:
			var an := a / 16.0 * TAU
			var nx: float = w.x + cos(an) * 1.2; var nz: float = w.z + sin(an) * 1.2
			if not is_road(nx, nz): continue
			var kk := "%d,%d" % [floori(nx), floori(nz)]
			var sc: float = -Vector2(D.x - nx, D.z - nz).length() * 0.02 + cos(an - w.hd) * 1.2 - (3.0 if w.vis.has(kk) and kk != k else 0.0)
			if sc > bs: bs = sc; best = an
		if best != null:
			var da := fposmod(best - w.hd + PI, TAU) - PI
			w.hd += clampf(da, -2.5 * dt, 2.5 * dt)
			var nx2: float = w.x + cos(w.hd) * 1.5 * dt; var nz2: float = w.z + sin(w.hd) * 1.5 * dt
			if is_road(nx2, nz2): w.x = nx2; w.z = nz2
			elif is_road(nx2, w.z): w.x = nx2   # along the edge, where the way on cuts a corner of grass: it stood there for good
			elif is_road(w.x, nz2): w.z = nz2
			else: w.hd += dt * 2.0
	w.node.position = Vector3(w.x, Wild.gy(w.x, w.z) + absf(sin(g.time * 6.0)) * 0.03, w.z)
	w.node.rotation.y = -w.hd
	var moved := Vector2(w.x - x0, w.z - z0).length()
	for wh in w.node.get_meta("wheels", []):   # the model's wheels roll with it (front 0.38 m, back 0.48 m)
		wh.rotation.x += moved / (0.38 if str(wh.name).begins_with("wheel_f") else 0.48)
	var back := 2.1 if w.node.has_meta("model") else 1.4   # the guards walk behind it
	for gd in w.guards:
		if gd.hp > 0.0: gd.goal = Vector2(w.x - cos(w.hd) * back + (-0.9 if gd.bow else 0.9) * sin(w.hd), w.z - sin(w.hd) * back)
	var p = g.player
	# an ambush, when you're close enough to see it
	# (never by a settlement: the ambush waits until the wagon is out on the open road, scripts/safe_zone.gd)
	if w.amb and not w.ambd and Vector2(p.x - w.x, p.z - w.z).length() < 26.0 and not Wild.deep and not SafeZone.near(g, w.x, w.z, 13.0):
		w.ambd = true
		var lv := Wild.level_at(w.x, w.z); var bk := Wild.land_at(w.x, w.z)
		var mon := randf() < 0.35
		var nn := 3 + randi() % 2 if lv < 8 else 4 + randi() % 4   # (4 to 7 of them, all at once, were the end of whoever came by at level 4 to 7)
		for i in nn:
			var q := Vector2.INF
			for t in 24:   # round the wagon; those you would see appear come running from further off (Game.out_of_sight), or if that is no place for them (a town) from where you aren't looking
				var c: Vector2 = g.out_of_sight(Vector2(w.x, w.z) + Vector2.from_angle(randf() * TAU) * randf_range(9.0, 13.0)) if t < 8 else g.unseen([14.0, 24.0])
				if not g.wild.is_wall(c.x, c.y) and not g.wild.in_water(c.x, c.y) and not SafeZone.near(g, c.x, c.y): q = c; break
			if q == Vector2.INF: continue
			var e = _mon(lv, bk, q.x, q.y) if mon else bandit("chief" if i == 0 else ["cut", "cut", "hex", "brute"].pick_random(), q.x, q.y, lv)
			e.set_meta("wgt", w.id); e.aggro = true
		g.say("%s are attacking the %s trade wagon bound for %s! Defend it!" % ["Monsters" if mon else "Bandits", Realms.K[w.org].name, Realms.K[w.dst].name], Color("#ffb070"))
		Sfx.play("hurt", -4.0, 0.6)
	if w.ambd and not w.done and not g.enemies.any(func(e): return e.get_meta("wgt", "") == w.id and e.hp > 0.0):
		w.done = true
		var lv2 := Wild.level_at(w.x, w.z); var c := roundi(60 + lv2 * 14)
		g.drop_coins(c, w.x, w.z)
		Realms.gain(g, w.org, 40, true); Realms.adj(g, w.org, w.dst, 3)
		g.life.wagons = int(g.life.get("wagons", 0)) + 1
		g.quests.event("escort")
		g.say("Wagon saved! The %s merchants thank you and press %d coins into your hand." % [Realms.K[w.org].name, c], Color("#7aff9a"))
		Sfx.play("stairs")


## a bandit on the road (banditSpawn): cutthroats, hexers, brutes and their chief
func bandit(kind: String, x: float, z: float, lv: int):
	var bp: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and m.body in ["knight", "cultist", "goblin", "kobold"] and int(m.get("minF", 1)) <= lv and float(m.get("s", 1.0)) <= 1.4 and not m.get("elder", false))
	if bp.is_empty(): bp = DB.MONS.filter(func(m): return not m.get("boss", false))
	var m: Dictionary = bp.pick_random().duplicate()
	m.name = {"chief": "Bandit Chief", "cut": "Cutthroat", "hex": "Hexer", "brute": "Bandit Brute"}[kind]; m.c = "#5a3a2a"
	if kind == "chief": m.s = float(m.get("s", 1.0)) * 1.25
	var f0: int = g.floor_n; g.floor_n = maxi(1, lv)
	var e = g.spawn(m, x, z)
	g.floor_n = f0
	if kind == "chief": e.hp *= 2.2; e.max_hp = e.hp; e.dmg *= 1.3
	elif kind == "brute": e.hp *= 1.5; e.max_hp = e.hp
	e.set_meta("lv", lv); e.set_meta("bandit", kind)
	return e


func _mon(lv: int, bk: String, x: float, z: float):
	var B: Dictionary = Wild.WBIO[bk if bk != "sea" else "plains"]
	var pool: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= max(1, lv) and m.body in B.bodies and float(m.get("s", 1.0)) <= 2.0)
	if pool.is_empty(): pool = DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= 1)
	var f0: int = g.floor_n; g.floor_n = maxi(1, lv)
	var e = g.spawn(pool.pick_random(), x, z)
	g.floor_n = f0
	e.set_meta("lv", lv)
	return e


func wagon_lost(w: Dictionary) -> void:
	var lv := Wild.level_at(w.x, w.z)
	g.drop_coins(roundi(40 + lv * 8), w.x, w.z)
	for k in 2:
		var pool: Array = g.craft.MATS.filter(func(m): return m.b == Wild.land_at(w.x, w.z) and int(m.t) <= 1)
		if not pool.is_empty():
			var m: Dictionary = pool.pick_random(); g.player.mats[m.id] = int(g.player.mats.get(m.id, 0)) + 1
	Realms.adj(g, w.org, w.dst, -4, ["bandits on the road", "a lost caravan"].pick_random())
	Realms.dlog(g, "A %s caravan bound for %s was destroyed on the road." % [Realms.K[w.org].name, Realms.K[w.dst].name])
	g.say("The wagon is destroyed! Its goods spill across the road.", Color("#ff9a7a"))
	for gd in w.guards: gd.wagon = null


func _wagons(dt: float) -> void:
	var p = g.player
	for w in wagons.duplicate():
		# whoever ambushed it goes for the wagon unless you're in their way
		for e in g.enemies:
			if e.get_meta("wgt", "") != w.id or e.hp <= 0.0 or e.dormant: continue
			if Vector2(w.x - e.x, w.z - e.z).length() < 1.6: w.hp -= e.dmg * 0.6 * dt * g.powers.time_k(e); w.flash = 0.1
			if Vector2(e.x - p.x, e.z - p.z).length() > 10.0: e.led = Vector2(w.x, w.z)   # (Enemy.tick walks it there)
		if w.hp <= 0.0:
			wagon_lost(w); w.node.queue_free(); wagons.erase(w); continue
		if Vector2(w.x - p.x, w.z - p.z).length() > 120.0:
			w.node.queue_free()
			for gd in w.guards:
				if is_instance_valid(gd.node): gd.node.queue_free()
				allies.erase(gd)
			wagons.erase(w); continue
		_wagon_step(w, dt)
		var body = w.node.get_meta("body", null)
		if body is GeometryInstance3D: body.material_overlay = _hit_glow() if w.flash > 0.0 else null   # struck: a red glow over the model
		var bed = w.node.get_node_or_null("bed")
		if bed: bed.material_override = _m("wbedr", Color("#ff9090")) if w.flash > 0.0 else _m("wbed", Color("#7a5230"))
	wg_t -= dt
	if wg_t <= 0.0:
		wg_t = 30.0 + randf() * 25.0
		if wagons.size() < 2 and not Wild.deep and Wild.land_at(p.x, p.z) != "shattered": wagon_spawn(Vector2(p.x, p.z))


# ---------------------------------------------------------------- war fronts (warFront, warTick, warKill)

func front(k: String) -> Dictionary:
	var ab := k.split("|")
	var A: Dictionary = Realms.K[ab[0]]; var B: Dictionary = Realms.K[ab[1]]
	return {"x": (A.x + B.x) / 2.0, "z": (A.z + B.z) / 2.0, "a": ab[0], "b": ab[1]}


func side_of(F: Dictionary) -> String:
	var pl: String = Realms.rd(g).get("pledge", "")
	if pl == F.a or pl == F.b: return pl
	return F.a if rel("aldmoor", F.a) >= rel("aldmoor", F.b) else F.b


func _wars(dt: float) -> void:
	wf_t -= dt
	if wf_t > 0.0: return
	wf_t = 3.0
	var D := Realms.dip(g); var p = g.player
	for k in D.war:
		var F := front(k)
		if Vector2(F.x - p.x, F.z - p.z).length() > 110.0: continue
		var mine := side_of(F); var foe: String = F.b if mine == F.a else F.a
		if war_said != k:
			war_said = k
			g.say("You reach the war front between %s and %s. You fight for %s." % [Realms.K[F.a].name, Realms.K[F.b].name, Realms.K[mine].name], Color("#ffb070"))
		var al := allies.filter(func(a): return a.war == k and a.hp > 0.0).size()
		var en: int = g.enemies.filter(func(e): return e.get_meta("warK", "") == k and e.hp > 0.0).size()
		var lv := Wild.level_at(F.x, F.z)
		for i in range(al, 7):
			var q := Vector2(F.x - 8.0, F.z) + Vector2.from_angle(randf() * TAU) * 6.0
			if g.out_of_sight(q) != q: q = g.behind(randf_range(8.0, 14.0))   # nobody pops up in the fight: your side's fresh ones run up past you, theirs come from far off
			if g.wild.is_wall(q.x, q.y) or g.wild.in_water(q.x, q.y): continue
			var s := ally(Realms.RCOL[mine], ["sword", "spear", "bow"].pick_random(), q.x, q.y, k)
			s.goal = Vector2(F.x, F.z)
		for i in range(en, 7):
			var q: Vector2 = g.out_of_sight(Vector2(F.x + 8.0, F.z) + Vector2.from_angle(randf() * TAU) * 6.0)
			if g.wild.is_wall(q.x, q.y) or g.wild.in_water(q.x, q.y) or SafeZone.near(g, q.x, q.y): continue
			var e = soldier(foe, q.x, q.y, lv)
			e.set_meta("warK", k); e.set_meta("warSide", foe); e.aggro = true


func soldier(rid: String, x: float, z: float, lv: int):
	var B: Array = DB.MONS.filter(func(m): return m.body == "knight" and not m.get("el", "") and not m.get("elder", false) and not m.get("boss", false) and float(m.get("s", 1.0)) <= 1.4 and not m.has("titan"))
	var m: Dictionary = (B[0] if not B.is_empty() else DB.MONS[0]).duplicate()
	m.name = Realms.K[rid].name + " Soldier"; m.c = Realms.RCOL[rid]; m.el = ""
	var f0: int = g.floor_n; g.floor_n = maxi(1, lv)
	var e = g.spawn(m, x, z)
	g.floor_n = f0
	e.hp *= 1.6; e.max_hp = e.hp; e.dmg *= 1.2
	e.set_meta("lv", lv)
	return e


## a soldier of the other side falls: your side's score in the war rises
func war_kill(e) -> void:
	var k: String = e.get_meta("warK", "")
	var W = Realms.dip(g).war.get(k)
	if W == null: return
	var F := front(k)
	var side: String = F.b if e.get_meta("warSide", "") == F.a else F.a
	W.sc[side] = float(W.sc.get(side, 0)) + 0.25
	Realms.gain(g, side, 6, true)


# ---------------------------------------------------------------- highstorms (stormStart, stormEnd, stormTick, stormShelter)

func shelter() -> bool:
	var p = g.player
	if not g.in_wild or g.in_cave or Wild.deep: return true
	if g.wild.tile(floori(p.x), floori(p.z)) == Wild.T_HFLOOR: return true
	for id in Realms.K:
		var K: Dictionary = Realms.K[id]
		if not K.get("home", false) and absf(p.x - K.x) < 23.0 and absf(p.z - K.z) < 23.0: return true
	var hold := YornHolds.at(p.x, p.z)
	if hold != "" and not YornCity.has(hold): return true   # (a capital's streets are open to the sky: only its roofs keep a storm off)
	if town_at(p.x, p.z, 14.0) != null: return true   # under a town's eaves
	return false


func storm_start(now: bool) -> void:
	storm.ph = "storm" if now else "warn"; storm.t = 70.0 if now else 35.0
	if now: g.say("The riftstorm hits!", Color("#a8bcd8"))
	else:
		g.say("The sky blackens in the east. A RIFTSTORM is coming! Get to shelter: a house, a town, a stronghold, a kingdom, or a cave.", Color("#a8bcd8"))
		Sfx.play("hurt", -2.0, 0.3)


func storm_end() -> void:
	if storm.ph == "none": return
	storm.ph = "none"; st_t = 600.0 + randf() * 420.0
	g.say("The riftstorm passes. The air crackles, washed clean.", Color("#a8d8ff"))


func storm_hud() -> String:
	if storm.ph == "none": return ""
	if storm.ph == "warn": return "  ·  RIFTSTORM COMING"
	return "  ·  riftstorm (sheltered)" if shelter() else "  ·  RIFTSTORM: find shelter!"


func _storm(dt: float) -> void:
	if st_t < 0.0: st_t = 420.0 + randf() * 300.0
	var outw: bool = g.in_wild and not g.in_cave
	if wall == null:
		wall = MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(900, 110); wall.mesh = q
		var m := ShaderMaterial.new(); m.shader = load("res://scripts/sky/storm_wall.gdshader"); m.set_shader_parameter("clouds_tex", WorldArt.tex("res://assets/textures/sky/clouds.png"))
		wall.material_override = m; wall.rotation.y = PI / 2.0; wall.visible = false; wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(wall)
	var p = g.player
	# the sky closes in and the wall comes and goes over a few seconds, never from one frame to the next
	var k := maxf(0.0, storm.t / 35.0) if storm.ph == "warn" else 0.0
	g.sky.storm_k = move_toward(g.sky.storm_k, 0.0 if storm.ph == "none" or not outw else ((1.0 - k) * 0.5 if storm.ph == "warn" else 1.0), dt / 4.0)
	wall_k = move_toward(wall_k, 1.0 if storm.ph == "warn" else 0.0, dt / 2.0) if outw else 0.0
	wall.visible = wall_k > 0.0
	if wall.visible:
		wall.position = Vector3(p.x + 12.0 + k * 220.0, 30.0, p.z)
		bolt.z = maxf(0.0, bolt.z - dt * 2.5)
		if randf() < dt * 0.5: bolt = Vector3(p.z + randf_range(-140.0, 140.0), randf_range(12.0, 55.0), 1.0)
		for u in [["day", g.sky.day], ["show", wall_k], ["bolt", bolt]]: wall.material_override.set_shader_parameter(u[0], u[1])
	if storm.ph == "none":
		if g.in_wild: st_t -= dt
		if st_t <= 0.0: storm_start(false)
		return
	storm.t -= dt
	if storm.ph == "warn":
		if storm.t <= 0.0: storm_start(true)
		return
	if randf() < dt * 0.25: g.sky.flash = 1.0; g.later(0.3 + randf() * 0.9, func(): Sfx.play("hit", 0.0, 0.25))
	if outw and not shelter():
		# the storm pushes you west and batters you
		var push := Vector2(-2.4 * (1.0 + sin(g.time * 1.3) * 0.4), sin(g.time * 0.7) * 0.6) * dt
		if not g.wild.is_wall(p.x + push.x, p.z + push.y): p.x += push.x; p.z += push.y
		st_d -= dt
		if st_d <= 0.0:
			st_d = 1.6
			var lost := minf(p.max_hp * 0.025, p.hp - p.max_hp * 0.1)   # it wears you down to a tenth and never strikes you down itself: far out no shelter is near enough
			if lost > 0.0: p.hp -= lost; g.feel.on_hurt(lost)
			if g.time - st_tip > 12.0: st_tip = g.time; g.say("The storm batters you! Get to shelter.", Color("#ff9a7a"))
	if storm.t <= 0.0: storm_end()


# ---------------------------------------------------------------- every frame

func tick(dt: float) -> void:
	_storm(dt)
	if not g.in_wild or g.in_cave:
		return
	var p = g.player
	for T in Realms.towns:
		var d := Vector2(T.x - p.x, T.z - p.z).length()
		if not built.has(T.id) and d < 220.0 and g.turn(): build_town(T)
		elif built.has(T.id) and d > 300.0: unbuild(T.id)
	for id in Realms.K:
		var K: Dictionary = Realms.K[id]
		if K.get("home", false): continue
		var d2 := Vector2(K.x - p.x, K.z + 28.0 - p.z).length()
		if not built.has("m:" + id) and d2 < 200.0 and g.turn(): build_market(id)
		elif built.has("m:" + id) and d2 > 300.0: unbuild("m:" + id)
	_crowds(dt)
	_wagons(dt)
	_wars(dt)
	_allies(dt)
	# elixirs wear off
	if g.prog.has("elix") and Engine.get_process_frames() % 120 == 0:
		var now := Time.get_unix_time_from_system()
		var before: int = g.prog.elix.size()
		g.prog.elix = g.prog.elix.filter(func(e): return float(e.u) > now)
		if g.prog.elix.size() != before: p.recompute(); g.say("An elixir wears off.", Color("#a8a2b4"))


## leaving the wilds: everything out here goes
func clear() -> void:
	for id in built.keys(): unbuild(id)
	for w in wagons:
		if is_instance_valid(w.node): w.node.queue_free()
	for a in allies:
		if is_instance_valid(a.node): a.node.queue_free()
	for id in crowds:
		for v in crowds[id].list:
			if is_instance_valid(v.node): v.node.queue_free()
	wagons = []; allies = []; crowds = {}; stations = []; war_said = ""
	if wall: wall.visible = false
