class_name Realms
## The five kingdoms of the wild lands and their dungeons (port of REALMS, the realm plan, dunPlan,
## the roads out of Aldmoor, realmBuild, dunStart/dunTick/dunBossDown, realmGain/realmTick/realmStats,
## the royal tasks and the diplomacy of dip*).
## The layout is fixed and deterministic: it is worked out once, as lists of tiles per chunk, so the
## wild's chunk builder (on worker threads) only has to stamp them in.

const WC := 3200
const WB := 2100
const LOFS := 50
const KX := WC - 24
const KZ := WC - 22
const T_PATH := 4
const T_WALL := 7
const T_BRIDGE := 8
const T_PLAZA := 9
const T_DWALL := 13
const T_DFLOOR := 14
const T_HOUSE := 17          # houses, keeps and towers: solid, drawn by the kingdom's own build
const T_GRASS := 0
const T_ROCK := 2
const T_LAVA := 11
const T_RUIN := 10           # standing stones and pillars: solid, drawn as stone columns
const TITANRESP := 60.0 * 60.0
const LAIRRESP := 40.0 * 60.0
const LANDPOS := {"plains": [1, 1], "forest": [0, 1], "frost": [1, 0], "hell": [1, 2], "divine": [2, 0], "desert": [2, 1], "shattered": [2, 2], "wyrm": [3, 0],
	"thunder": [0, 0], "hour": [0, 0], "verdant": [0, 2], "ashen": [0, 2], "battle": [1, 3], "unwritten": [1, 3], "drowned": [0, 3]}   # the new lands share sea blocks
const LAIRS := [["goblin", -760, 60], ["orc", 760, -40], ["dragon", 30, -780], ["devil", -40, 790]]
const DUNRESP := 30.0 * 60.0  # a cleared dungeon refills after 30 minutes
## The five kingdom dungeons and their masters are retired (Dungeon Rework, Phase 1; owner's decision): ranked
## gates replace them. Off, their walls, roof, road, portal, monsters and map dot are gone, but each kingdom's
## `dun` record and its layout spot stay, so caves, ruins, homes and Titans (saved by index-based ids) don't move.
## A const, not a setting: Realms.stamp reads it on chunk worker threads.
const USE_LEGACY_DUNGEONS := false

const REALMS := [
	{"id": "aldmoor", "bk": "plains", "name": "Aldmoor", "ruler": "King Aldric", "home": true, "hello": "Sir Knight! The whole realm watches you."},
	{"id": "thornwood", "bk": "forest", "name": "Thornwood", "ruler": "Queen Elowen", "folk": "cultist", "tint": "#b0f0a0", "dx": -1, "dz": 0, "wall": "#6a4a2a", "roof": "#8a3a22", "dn": "The Rootdeep Barrows",
		"boss": {"name": "Grimbark the Rotwood Troll", "b": 4, "c": "#3e5a24", "el": "poison"}, "hello": "The old trees remember every footstep. Will you guard them with us?"},
	{"id": "frosthelm", "bk": "frost", "name": "Frosthelm", "ruler": "King Haldor Icebeard", "folk": "knight", "tint": "#bcd8ff", "dx": 0, "dz": -1, "wall": "#9aa4b0", "roof": "#3a4a5a", "dn": "The Glacier Crypt",
		"boss": {"name": "Hrimvald the Frost Lich", "b": 3, "c": "#5a8ac0", "el": "frost"}, "hello": "Cold winds, warm hearths. Frosthelm welcomes the brave."},
	{"id": "cindergate", "bk": "hell", "name": "Cindergate", "ruler": "Lord Vexmor the Ashen", "folk": "cultist", "tint": "#ff9080", "dx": 0, "dz": 1, "wall": "#5a4a46", "roof": "#3a2a2a", "dn": "The Brimstone Pit",
		"boss": {"name": "Azrakel, Lord of Cinders", "b": 7, "c": "#a0140c", "el": "fire"}, "hello": "Only the strong walk the Burning Wastes. Prove you are one of them."},
	{"id": "lumenspire", "bk": "divine", "name": "Lumenspire", "ruler": "Seraph Queen Aurelia", "folk": "knight", "tint": "#fff2b8", "dx": 1, "dz": -1, "wall": "#f0e8d8", "roof": "#6a4a8a", "dn": "The Hall of Trials",
		"boss": {"name": "Seraphiel the Fallen Archon", "b": 6, "c": "#d8d0b0", "el": "holy"}, "hello": "Light finds those who seek it. What brings you to the Heights?"},
	{"id": "sandhaven", "bk": "desert", "name": "Sandhaven", "ruler": "Sultana Zarifa of the Dunes", "folk": "cultist", "tint": "#ffd890", "dx": 1, "dz": 0, "wall": "#e0c890", "roof": "#8a3a22", "dn": "The Sunken Pyramid",
		"boss": {"name": "Ankhotep the Undying Pharaoh", "b": 3, "c": "#c8a040", "el": "void"}, "hello": "Water is worth more than gold out here, traveller. Sandhaven shares both with its friends."},
]
const RCOL := {"aldmoor": "#d8b040", "thornwood": "#4a9a3a", "frosthelm": "#7ab0e0", "cindergate": "#d04020", "lumenspire": "#f0e0a0", "sandhaven": "#e0a050"}
const DIPBASE := [["aldmoor", "thornwood", 40], ["aldmoor", "frosthelm", 30], ["aldmoor", "cindergate", -10], ["aldmoor", "lumenspire", 35], ["aldmoor", "sandhaven", 20],
	["thornwood", "frosthelm", 15], ["thornwood", "cindergate", -35], ["thornwood", "lumenspire", 25], ["thornwood", "sandhaven", 5], ["frosthelm", "cindergate", -25],
	["frosthelm", "lumenspire", 10], ["frosthelm", "sandhaven", 0], ["cindergate", "lumenspire", -55], ["cindergate", "sandhaven", 10], ["lumenspire", "sandhaven", 15]]
const GRIEF := ["bandits wearing {A} colours robbed {B} trade wagons", "a {B} envoy was thrown out of the {A} court in chains", "{A} soldiers burned a {B} border village",
	"a royal cousin of {B} was poisoned at a feast in {A}", "{A} seized {B} merchant ships and their cargo", "{A} priests called the ruler of {B} a heretic",
	"{A} hired Varrowmark's spies against {B}", "{A} raised its tolls on {B} roads ten times over", "a {B} holy relic was stolen and found in {A} vaults",
	"{A} sheltered the traitors who murdered a {B} general"]

static var K := {}            # id -> kingdom (with x, z, x0, z0, dun)
static var stamps := {}       # chunk key -> PackedInt32Array of [tile index, value] pairs
static var counters := {}     # Vector2i -> true: house-wall tiles that are a shop's counter (solid, but WorkRooms draws them, not the wild)
static var road_lat := {}     # lattice key -> distance (tiles) to the nearest road
static var routes := {}       # kingdom id -> PackedVector2Array: its road walked out from the junction west of Aldmoor to its gate ("aldmoor": Aldmoor's gate out to the junction); coaches follow them
static var dry := {}          # 4 m block key (Wild.GB) -> true: no lava pool here (along every road and outside every kingdom gate)
static var level_lat := {}    # lattice key -> how much of the hills is left (0: flat): ground laid flat round a settlement's houses (Aldmoor.low_lay); not a road
static var TITANS: Array = []  # the 18 Titans, each with its arena's x, z
static var lairs: Array = []   # the four great bosses of the plains: {type, x, z}
static var spots: Array = []   # every place that flattens the land: [x, z, r0, r1]
static var camps: Array = []
static var caves: Array = []   # {id, bk, x, z}: a rocky mound with a tunnel; walk in to go inside
static var ruins: Array = []   # {id, bk, x, z}: a broken ring of stones round a chest, with guardians
static var forges: Array = []  # {site, bk, x, z}: the great forges of the world (one in each of six lands)
static var homes: Array = []   # {id, bk, x, z, name}: a house you can claim
static var towns: Array = []   # {id, bk, k, x, z, name}: the towns around the kingdoms (scripts/roads.gd)
const TOWNN := {"plains": ["Millbrook", "Ashford", "Greenhollow", "Oakmere"], "forest": ["Fernwick", "Mossdale", "Briarholt"], "frost": ["Icemere", "Snowvale", "Rimeford"],
	"hell": ["Emberfall", "Cinderhollow", "Ashpit"], "divine": ["Halo's Rest", "Brightwater", "Dawnmere"], "desert": ["Dunewell", "Mirage Rest", "Saltwind"]}
## a town's houses, as offsets from its well: dx, dz, w, d, door side, sign (townBuild). Walk-in houses with thin walls
## (task 59, package C), grown outward from the old ones so the well, square, lamps and road head stay put: the inn,
## the three shops (TOWNW) and three homes (Roads.lay_town; who lives where: data/homes_roads.json)
const TOWNH := [[-14, -15, 10, 7, "s", "INN"], [3, -14, 7, 6, "s", ""], [-15, -3, 6, 7, "e", ""], [10, -4, 6, 7, "w", ""], [-12, 8, 7, 6, "n", ""], [4, 8, 7, 6, "n", ""], [13, 9, 6, 6, "n", ""]]   # house 6's door faces the square (P2#15: west, it opened on house 5's wall 2 m off)
## the shops of a town's square, and of the market row outside every kingdom's south gate
const TOWNSHOPS := [["trink", -4.5, -3.5], ["alch", 4.5, -3.5], ["gem", 0.0, 4.2]]
const MARKET := [["trink", -10.0], ["alch", -5.0], ["gem", 5.5], ["arms", 10.5]]
## working townsfolk indoors (owner, 21 Dec 2026): which of a town's houses are walk-in shops (TOWNH index -> who works
## there: the inn and the three shops that had stalls in the square), the kingdoms' market shops (dx, dz, w, d, door from
## the kingdom's middle; they replace the stalls of MARKET) and each kingdom's Guild office and Material Trader
## (dx, dz, w, d, door from its corner x0, z0). All are open houses (HouseKit.open_cells): walls T_HOUSE, room T_HFLOOR.
const TOWNW := {0: "inn", 1: "trink", 2: "alch", 3: "gem"}
const MARKETH := [["trink", -14, 26, 5.8, 6, "n"], ["alch", -7.8, 26, 5.8, 6, "n"], ["gem", 3, 26, 5.8, 6, "n"], ["arms", 9.2, 26, 5.8, 6, "n"]]   # walk-in, thin walls (Roads.lay_market); pairs 0.4 m apart
const KWORKS := {"guild": [13, 27, 7, 5, "e"], "mtrade": [25, 25, 7, 5, "w"]}   # walk-in, thin walls since package D (RealmWorld.lay_kingdom)
const T_MOUND := 20
const T_HWALL := 21
const T_HFLOOR := 22
const HOMEN := {"plains": "Meadowbrook Cottage", "forest": "Fernhollow Lodge", "frost": "Snowpine Cabin", "hell": "Emberhold", "divine": "Sunspire Retreat", "desert": "Oasis House"}   # the ten old camps of the Yornlands, its strongholds now (names and owners: YornWar): {id, name, c, x, z, g: "m" or "f"}
const PRINCES := [["vos", "Warlord Aldren Vos", "#3a6ad0"], ["thal", "Warlord Corvane Thal", "#c83a3a"], ["dane", "Warlord Merrick Dane", "#3aa85a"],
	["gath", "Warlord Sorell Gath", "#e0a020"], ["kord", "Warlord Vashen Kord", "#8a3ac8"], ["reyne", "Warlord Torvald Reyne", "#e07a20"],
	["calloway", "Warlord Isra Calloway", "#20b0b8", "f"], ["hale", "Warlord Brannoc Hale", "#8a5a3a"], ["venn", "Warlord Lysa Venn", "#e05aa0", "f"], ["moor", "Warlord Garrick Moor", "#d8d8e0"]]
static var ready := false
static var mtx := Mutex.new()


static func ckey(ci: int, cj: int) -> int: return ci * 100000 + cj


## lay everything out once (thread-safe; the first caller does the work)
static func ensure() -> void:
	if ready: return
	mtx.lock()
	if not ready:
		_layout()
		ready = true
	mtx.unlock()


static func _op(x: int, z: int, v: int, over := true, clear := false) -> void:
	var k := ckey(x / 32, z / 32)
	var A: PackedInt32Array = stamps.get(k, PackedInt32Array())
	A.append(((z % 32) * 32 + (x % 32)) | (1 << 21 if clear else (0 if over else 1 << 20))); A.append(v)
	stamps[k] = A


static func _layout() -> void:
	for R in REALMS:
		var k: Dictionary = R.duplicate(true)
		if R.get("home", false):
			k.x = WC; k.z = WC
		else:
			k.x = WC + R.dx * WB; k.z = WC + R.dz * WB
			var px: int = -R.dz; var pz: int = R.dx
			k.x0 = k.x - 22; k.z0 = k.z - 22
			k.dun = {"n": R.dn, "id": R.id, "x": k.x + R.dx * 330 + px * 150, "z": k.z + R.dz * 330 + pz * 150}
		K[R.id] = k
	# the kingdoms: a 44×44 walled town with a gate in the middle of each side, a keep, towers and six houses
	for id in K:
		var k: Dictionary = K[id]
		if k.get("home", false): continue
		var x0: int = k.x0; var z0: int = k.z0
		for j in 44:
			for i in 44:
				var edge := i == 0 or j == 0 or i == 43 or j == 43
				var gap: bool = abs(i - 22) <= 1 or abs(j - 22) <= 1
				_op(x0 + i, z0 + j, T_WALL if edge and not gap else T_PLAZA)
		for t in [Vector2i(k.x - 9, z0 + 6), Vector2i(k.x + 6, z0 + 6)]:   # the towers either side of the great hall (RealmWorld.build), 4 m in from the north wall
			for j in 3:
				for i in 3: _op(t.x + i, t.y + j, T_HOUSE)
		_op(k.x - 7, k.z + 3, T_HOUSE); _op(k.x - 6, k.z + 3, T_HOUSE)   # the crafting table (RealmWorld.build): monsters go round it
		# the great hall, the six houses, the Guild office and the Material Trader: thin-walled walk-in houses (task 59,
		# package D; RealmWorld.lay_kingdom; footprints and sets in data/homes_kingdoms.json, KWORKS for the two works)
		RealmWorld.lay_kingdom(k)
		for c: Vector2i in RealmWorld.tower_cells(k): _op(c.x, c.y, T_HOUSE)   # the big corner towers stand on solid ground
		for gc: Vector2 in [Vector2(k.x, k.z - 23), Vector2(k.x, k.z + 23), Vector2(k.x - 23, k.z), Vector2(k.x + 23, k.z)]:
			_dry(gc + (gc - Vector2(k.x, k.z)).normalized() * 8.0, 14.0)   # each gate opens onto firm ground, never lava
			# and onto a clear way: no tree or rock in the 5 m before it for 18 m (P2#16: a dead tree stood in Cindergate's
			# south way, a crystal in Lumenspire's, Thornwood's opened into the trees)
			var ov := (gc - Vector2(k.x, k.z)).normalized(); var sv := Vector2(-ov.y, ov.x)
			for a in range(1, 19):
				for b in range(-2, 3):
					var q := gc + ov * a + sv * b
					_op(floori(q.x), floori(q.y), T_GRASS, false, true)
		_dun_plan(k)
		spots.append([k.x, k.z, 40.0, 90.0]); spots.append([k.dun.x, k.dun.z, 45.0, 90.0])
	_giants()
	_camps()
	_places()
	var troads := _towns()
	Structs.place()   # ruins, towers, wonders and the rest (scripts/structs.gd)
	Wyrm.layout(); King.layout(); Orrin.layout()   # the Chained King and the Crown Range too (Part 41); Anelse's and the God Dragons' nests flatten the land around them (after the places, so they don't move)
	# the market row outside each kingdom's south gate: its stalls are solid
	for id in K:
		var k: Dictionary = K[id]
		if k.get("home", false): continue
		Roads.lay_market(k)   # its market shops (were open stalls): thin-walled walk-in houses
	# Lower Aldmoor's ten walk-in houses (task 59, package B): floors and thin walls, doorsteps cleared (the road wins)
	Aldmoor.low_lay()
	# the roads: out of Aldmoor's gate to every kingdom, and from each kingdom to its dungeon
	var G := Vector2(KX - 1, KZ + 22); var A := Vector2(KX - 84, KZ + 22)
	var NW := Vector2(KX - 84, KZ - 70); var SW := Vector2(KX - 84, KZ + 106)
	_road([G, A], "aldmoor")
	for id in K:
		var k: Dictionary = K[id]
		if k.get("home", false): continue
		var g := _kgate(k, WC, WC)
		match id:
			"thornwood": _road([A, g], id)
			"frosthelm": _road([A, NW, Vector2(WC, WC - 140), g], id)
			"cindergate": _road([A, SW, Vector2(WC, WC + 140), g], id)
			"sandhaven": _road([A, SW, Vector2(WC + 140, WC + 140), Vector2(WC + 320, WC), Vector2(WC + 2160, WC + 60), g], id)
			_: _road([A, SW, Vector2(WC + 140, WC + 140), Vector2(WC + 320, WC), g], id)
		var D: Dictionary = k.dun
		if USE_LEGACY_DUNGEONS: _road([_kgate(k, D.ex, D.ez), Vector2(D.ex, D.ez)])
	for r in troads: _road(r)
	# and out to the four lairs of the plains
	for L in lairs:
		var via: Array = [A] if L.x < KX - 20 else ([A, NW] if L.z < WC else [A, SW])
		_road(via + [Vector2(L.x, L.z + (17 if L.type == "orc" else 0))])
	_stand = {}


static func _kgate(k: Dictionary, tx: float, tz: float) -> Vector2:
	var best := Vector2.ZERO; var bd := INF
	for c in [Vector2(k.x, k.z - 23), Vector2(k.x, k.z + 23), Vector2(k.x - 23, k.z), Vector2(k.x + 23, k.z)]:
		var d = c.distance_to(Vector2(tx, tz))
		if d < bd: bd = d; best = c
	return best


## one road: a wandering walk from point to point, 3 tiles wide (port of seg), and the hills flatten along it
static func _road(P: Array, id := "") -> void:
	var walk := PackedVector2Array([P[0]])   # the way it went, a point every 3 m (routes; id "" keeps none)
	for i in P.size() - 1:
		var x0: float = P[i].x; var z0: float = P[i].y; var x1: float = P[i + 1].x; var z1: float = P[i + 1].y
		var x := x0; var z := z0; var n := 0
		var steps := PackedVector2Array()
		while Vector2(x1 - x, z1 - z).length() > 2.0 and n < 6000:
			n += 1
			var a := atan2(z1 - z, x1 - x) + (Wild.vnoise(n / 30.0, x0 + z0, 4437) - 0.5) * 0.9
			x += cos(a); z += sin(a)
			steps.append(Vector2(x, z))
		n = 0
		for q in _round(steps):
			n += 1; x = q.x; z = q.y
			if id != "" and n % 3 == 0: walk.append(Vector2(x, z))
			for dz in [-1, 0, 1]:
				for dx in [-1, 0, 1]: _op(roundi(x) + dx, roundi(z) + dz, T_PATH, false)
			if n % 2 == 0: _dry(Vector2(x, z), 4.0)   # a road never runs into a lava pool (roads skip lava tiles)
			if n % 3 == 0:
				var lx := roundi(x / 4.0); var lz := roundi(z / 4.0)
				for j in range(-3, 4):
					for i2 in range(-3, 4):
						var lk := ckey(lx + i2, lz + j)
						var d := Vector2((lx + i2) * 4 - x, (lz + j) * 4 - z).length()
						if d < road_lat.get(lk, 999.0): road_lat[lk] = d
	if id != "": walk.append(P[P.size() - 1]); routes[id] = walk


## what a road goes round: whatever stood there before it (houses with their floors, walls, ruins, a cave's mound)
const IN_WAY := [T_WALL, T_HOUSE, T_RUIN, T_MOUND, T_HWALL, T_HFLOOR, T_DWALL]
static var _stand := {}   # chunk key -> which of its tiles hold one (null: none), kept while the roads are laid
static func _built(i: int, j: int) -> bool:
	var k := ckey(i / 32, j / 32)
	if not _stand.has(k):
		var A: PackedInt32Array = stamps.get(k, PackedInt32Array()); var S = null
		for n in range(0, A.size(), 2):
			if A[n] >> 20: continue   # (roads and cleared ways)
			if S == null: S = PackedByteArray(); S.resize(32 * 32)
			S[A[n]] = 1 if A[n + 1] in IN_WAY else 0
		_stand[k] = S
	var C = _stand[k]
	return C != null and C[(j % 32) * 32 + i % 32] == 1


## would the road, 3 tiles wide, touch one of them here?
static func _in_way(q: Vector2) -> bool:
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if _built(roundi(q.x) + dx, roundi(q.y) + dz): return true
	return false


## a road's steps (1 m each) led round what stands in the way (it ran flat into house walls at Millbrook and under four
## houses of Lower Aldmoor). A road that meets nothing is unchanged.
static func _round(W: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(); var i := 0
	while i < W.size():
		if not _in_way(W[i]): out.append(W[i]); i += 1; continue
		var last := i; var j := i
		while j < W.size() and j - last < 10:   # houses close together are gone round as one
			if _in_way(W[j]): last = j
			j += 1
		var a := maxi(0, out.size() - 8); var b := mini(W.size() - 1, last + 7)
		var way := _way_round(out[a], W[b]) if not out.is_empty() else PackedVector2Array()
		if way.is_empty(): out.append_array(W.slice(i, last + 1)); i = last + 1; continue   # no way round: as it was
		out.resize(a); out.append_array(way); i = b + 1
	return out


## the way from a to b past what stands there, a point every metre; empty when there is none
static func _way_round(a: Vector2, b: Vector2) -> PackedVector2Array:
	const KEEP := 3   # how many tiles it likes to keep off a wall
	var none := PackedVector2Array()
	var ai := Vector2i(roundi(a.x), roundi(a.y)); var bi := Vector2i(roundi(b.x), roundi(b.y))
	var R := Rect2i(ai, Vector2i.ONE).expand(bi).grow(26)
	var ag := AStarGrid2D.new(); ag.region = R; ag.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; ag.update()
	var off := {}   # tile -> how far off the nearest one is
	for j in range(R.position.y - KEEP, R.end.y + KEEP):
		for i in range(R.position.x - KEEP, R.end.x + KEEP):
			if not _built(i, j): continue
			for dj in range(-KEEP, KEEP + 1):
				for di in range(-KEEP, KEEP + 1):
					var c := Vector2i(i + di, j + dj)
					off[c] = mini(int(off.get(c, 9)), maxi(absi(di), absi(dj)))
	for c: Vector2i in off:
		if not R.has_point(c): continue
		if int(off[c]) <= 1: ag.set_point_solid(c, c != ai and c != bi)
		else: ag.set_point_weight_scale(c, 6.0 - 1.5 * int(off[c]))
	var P := ag.get_id_path(ai, bi)
	if P.size() < 2: return none
	var L := PackedVector2Array([a]); var k := 0   # pulled straight, corners rounded
	while k < P.size() - 1:
		var m := P.size() - 1
		while m > k + 1:
			var s := Vector2(P[k]); var e := Vector2(P[m]); var n := ceili(s.distance_to(e))
			if range(n + 1).all(func(t: int) -> bool: return int(off.get(Vector2i(s.lerp(e, float(t) / n).round()), 9)) > 2): break
			m -= 1
		k = m; L.append(Vector2(P[k]))
	L[-1] = b
	for w: PackedVector2Array in [Transport.rounded(L), L]:
		var len := Transport.way_len(w)
		var S := Transport.along(w, 0.0, len, ceili(len))
		if not Array(S.slice(1, S.size() - 1)).any(_in_way): return S
	return none


## mark the 4 m blocks within r of p as dry: Wild.gen_data lays no lava pool on them
static func _dry(p: Vector2, r: float) -> void:
	for bj in range(floori((p.y - r) / 4.0), floori((p.y + r) / 4.0) + 1):
		for bi in range(floori((p.x - r) / 4.0), floori((p.x + r) / 4.0) + 1): dry[ckey(bi, bj)] = true


## a dungeon: a roofed maze of rooms, its door facing its kingdom, its master in the farthest room (port of dunPlan)
static func _dun_plan(k: Dictionary) -> void:
	var D: Dictionary = k.dun
	var rng := RandomNumberGenerator.new(); rng.seed = hash(D.id) & 0x7FFFFFFF
	var R := func() -> float: return rng.randf()
	var S0 := 60; var x0: int = D.x - 30; var z0: int = D.z - 30; var C := 5; var CS := 12
	D.x0 = x0; D.z0 = z0; D.s = S0
	var gr := PackedByteArray(); gr.resize(S0 * S0); gr.fill(1)
	var cells: Array = []
	for j in C:
		for i in C:
			var w := 5 + int(R.call() * 4); var h := 5 + int(R.call() * 4)
			cells.append({"i": i, "j": j, "x": i * CS + 1 + int(R.call() * (CS - 2 - w)), "z": j * CS + 1 + int(R.call() * (CS - 2 - h)), "w": w, "h": h})
	var cen := func(c): return Vector2i(c.x + (c.w >> 1), c.z + (c.h >> 1))
	var wd := func(c):
		var v: Vector2i = cen.call(c)
		return Vector2(x0 + v.x - k.x, z0 + v.y - k.z).length()
	var ent: Dictionary = cells[0]
	for c in cells:
		if wd.call(c) < wd.call(ent): ent = c
	var idx := func(c): return c.j * C + c.i
	var seen := {idx.call(ent): true}; var edges: Array = []; var st: Array = [ent]
	while not st.is_empty():
		var c: Dictionary = st[-1]
		var nb: Array = cells.filter(func(o): return abs(o.i - c.i) + abs(o.j - c.j) == 1 and not seen.has(idx.call(o)))
		if nb.is_empty(): st.pop_back(); continue
		var o: Dictionary = nb[int(R.call() * nb.size())]
		seen[idx.call(o)] = true; edges.append([c, o]); st.append(o)
	for t in 5:
		var a: Dictionary = cells[int(R.call() * cells.size())]
		var nb2: Array = cells.filter(func(o): return abs(o.i - a.i) + abs(o.j - a.j) == 1)
		if not nb2.is_empty(): edges.append([a, nb2[int(R.call() * nb2.size())]])
	# the boss room: the farthest from the door, made big
	var dist := {idx.call(ent): 0}; var q: Array = [ent]
	while not q.is_empty():
		var c2: Dictionary = q.pop_front()
		for e in edges:
			for uv in [[e[0], e[1]], [e[1], e[0]]]:
				if uv[0] == c2 and not dist.has(idx.call(uv[1])): dist[idx.call(uv[1])] = dist[idx.call(c2)] + 1; q.append(uv[1])
	var boss: Dictionary = ent
	for c3 in cells:
		if dist.get(idx.call(c3), 0) > dist.get(idx.call(boss), 0): boss = c3
	boss.x = boss.i * CS + 1; boss.z = boss.j * CS + 1; boss.w = CS - 2; boss.h = CS - 2
	var inner := func(x, z):
		if x > 0 and z > 0 and x < S0 - 1 and z < S0 - 1: gr[z * S0 + x] = 0
	var carve := func(x, z):
		if x >= 0 and z >= 0 and x < S0 and z < S0: gr[z * S0 + x] = 0
	for c4 in cells:
		for z in range(c4.z, c4.z + c4.h):
			for x in range(c4.x, c4.x + c4.w): inner.call(x, z)
	for e2 in edges:
		var p0: Vector2i = cen.call(e2[0]); var p1: Vector2i = cen.call(e2[1])
		var x: int = p0.x; var z: int = p0.y
		while x != p1.x: inner.call(x, z); inner.call(x, z + 1); x += signi(p1.x - x)
		while z != p1.y: inner.call(x, z); inner.call(x + 1, z); z += signi(p1.y - z)
		inner.call(x, z)
	# the door: a corridor from the first room straight out toward the kingdom
	var ce: Vector2i = cen.call(ent)
	var ddx: float = k.x - D.x; var ddz: float = k.z - D.z
	var sx := signi(int(ddx)) if abs(ddx) > abs(ddz) else 0
	var sz := 0 if sx != 0 else signi(int(ddz))
	var cx := ce.x; var cz := ce.y
	while cx >= 0 and cz >= 0 and cx < S0 and cz < S0:
		carve.call(cx, cz)
		if sx != 0: carve.call(cx, cz + 1)
		else: carve.call(cx + 1, cz)
		cx += sx; cz += sz
	D.ex = x0 + cx + (0.5 if sx != 0 else 1.0); D.ez = z0 + cz + (1.0 if sx != 0 else 0.5); D.fx = sx; D.fz = sz
	if USE_LEGACY_DUNGEONS:   # the plan is still worked out (same random draws), only its tiles aren't laid
		for z in S0:
			for x in S0: _op(x0 + x, z0 + z, T_DWALL if gr[z * S0 + x] else T_DFLOOR)
	D.rooms = cells.filter(func(c): return c != boss and c != ent).map(func(c): return {"x": x0 + c.x, "z": z0 + c.z, "w": c.w, "h": c.h})
	D.boss = {"x": x0 + boss.x, "z": z0 + boss.z, "w": boss.w, "h": boss.h}


## the Titans' arenas (one each, deep in its land, far from everything else) and the plains' four lairs
static func _giants() -> void:
	var f := FileAccess.open("res://data/titans.json", FileAccess.READ)
	TITANS = JSON.parse_string(f.get_as_text())
	for L in LAIRS:
		var lx: int = WC + L[1]; var lz: int = WC + L[2]
		lairs.append({"type": L[0], "x": lx, "z": lz})
		_clear(lx, lz, 30)
		spots.append([lx, lz, 34.0, 80.0])
		var rng := RandomNumberGenerator.new(); rng.seed = hash(L[0])
		match L[0]:
			"orc":     # a palisade with a gate to the south and the west
				for k in range(-16, 17):
					for ab in [[k, -16], [k, 16], [-16, k], [16, k]]:
						if not (abs(k) < 3 and (ab[1] == 16 or ab[0] == -16)): _op(lx + ab[0], lz + ab[1], T_WALL)
			"dragon":  # a ring of crags, open to the south
				var a := 0.0
				while a < TAU:
					if abs(sin(a) - 1.0) > 0.08: _op(roundi(lx + cos(a) * 27), roundi(lz + sin(a) * 27), T_RUIN)
					a += 0.03
			"devil":   # pools of lava and eight black pillars
				for k in 160:
					var a2 := rng.randf() * TAU; var r := 4.0 + rng.randf() * 24.0
					_op(roundi(lx + cos(a2) * r), roundi(lz + sin(a2) * r), T_LAVA)
				for k in 8: _op(roundi(lx + cos(k * TAU / 8) * 14), roundi(lz + sin(k * TAU / 8) * 14), T_RUIN)
			"goblin":  # a ring of boulders round the warcamp
				for k in 14: _op(roundi(lx + cos(k / 14.0 * TAU) * 18), roundi(lz + sin(k / 14.0 * TAU) * 18), T_ROCK)
	var far := func(x: float, z: float, d: float) -> bool:
		for sp in spots:
			if Vector2(x - sp[0], z - sp[1]).length() < d + (40.0 if sp[2] >= 40.0 else 0.0): return false
		return true
	for T in TITANS:
		var li: int = Wild.LANDK.find(T.land)
		var rp: Array = LANDPOS[T.land]
		var x0: int = LOFS + rp[0] * WB + 220; var z0: int = LOFS + rp[1] * WB + 220; var spn: int = WB - 440
		var rng2 := RandomNumberGenerator.new(); rng2.seed = hash(T.id)
		T.x = -1
		for t in 9000:
			var x := x0 + int(rng2.randf() * spn); var z := z0 + int(rng2.randf() * spn)
			if not far.call(x, z, 170.0) or Vector2(x - WC, z - WC).length() < 420.0 or Wild.land_of_block(x >> 2, z >> 2) != li: continue
			T.x = x; T.z = z; break
		if T.x < 0: continue
		_clear(T.x, T.z, 32)
		spots.append([T.x, T.z, 34.0, 80.0])
		# a ring of standing stones, and a stone floor in the middle
		for k in 12: _op(roundi(T.x + cos(k * TAU / 12) * 22), roundi(T.z + sin(k * TAU / 12) * 22), T_RUIN)
		for z in range(-6, 7):
			for x in range(-6, 7):
				if x * x + z * z <= 36: _op(T.x + x, T.z + z, T_PLAZA)


## the ten strongholds in the Yornlands: a plateau with a palisade, and bridges out in four directions (spPlan)
static func _camps() -> void:
	var SPX0 := LOFS + 2 * WB; var SPZ0 := LOFS + 2 * WB; var WN0 := 8448
	var sp: Array = []
	for j in 3:
		for i in 4: sp.append([SPX0 + 300 + i * ((WN0 - SPX0 - 600) / 3.0), SPZ0 + 300 + j * ((WN0 - SPZ0 - 600) / 2.0)])
	var rng := RandomNumberGenerator.new(); rng.seed = 7919
	for k in range(sp.size() - 1, 0, -1):
		var j2 := rng.randi_range(0, k); var tmp = sp[k]; sp[k] = sp[j2]; sp[j2] = tmp
	for n in PRINCES.size():
		var P: Array = PRINCES[n]
		var x := roundi(sp[n][0] + (rng.randf() - 0.5) * 200.0); var z := roundi(sp[n][1] + (rng.randf() - 0.5) * 200.0)
		camps.append({"id": P[0], "name": P[1], "c": P[2], "x": x, "z": z, "g": P[3] if P.size() > 3 else "m"})
		if YornCity.has(P[0]): YornCity.lay(camps[-1]); continue   # a capital: a walled city instead (its two dice are thrown)
		Shattered.lay_camp(camps[-1])   # its pavilion and solid tents (task 59, package D)
		for dz in range(-25, 26):
			for dx in range(-25, 26):
				if dx * dx + dz * dz <= 625: _op(x + dx, z + dz, T_PLAZA)
		var a := 0.0
		while a < TAU:
			var c := cos(a); var s := sin(a)
			if abs(c) <= 0.985 and abs(s) <= 0.985: _op(roundi(x + c * 21), roundi(z + s * 21), T_WALL)
			a += 0.02
		for u in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var t := 26
			while t < 110 and Wild.sp_f((x + u.x * t) >> 2, (z + u.y * t) >> 2) != 0: t += 1
			if t < 110:
				for s2 in range(25, t + 3):
					for w in range(-1, 2): _op(x + u.x * s2 + u.y * w, z + u.y * s2 + u.x * w, T_BRIDGE)


## caves (20 per land), ruins (12 per land) and houses (3 per land), each far from every other place (the JS world plan)
static func _places() -> void:
	var far := func(x: float, z: float, d: float) -> bool:
		for sp in spots:
			if Vector2(x - sp[0], z - sp[1]).length() < d + (40.0 if sp[2] >= 40.0 else 0.0): return false
		return true
	for li in [1, 2, 3, 4, 5, 6, 8]:
		var bk: String = Wild.LANDK[li]
		var rp: Array = LANDPOS[bk]
		var x0: int = LOFS + rp[0] * WB + 130; var z0: int = LOFS + rp[1] * WB + 130; var spn: int = WB - 260
		var rng := RandomNumberGenerator.new(); rng.seed = hash("places" + bk)
		var c := 0; var r := 0
		for t in 8000:
			if c >= 20 and r >= 12: break
			var x := x0 + int(rng.randf() * spn); var z := z0 + int(rng.randf() * spn)
			if not far.call(x, z, 95.0) or Vector2(x - WC, z - WC).length() < 140.0 or Wild.land_of_block(x >> 2, z >> 2) != li: continue
			if c < 20:
				caves.append({"id": bk + str(c), "bk": bk, "x": x, "z": z}); _cave_ops(x, z); spots.append([x, z, 10.0, 26.0]); c += 1
			elif far.call(x, z, 110.0):
				ruins.append({"id": bk + "r" + str(r), "bk": bk, "x": x, "z": z}); _clear(x, z, 10); _ruin_ops(x, z); spots.append([x, z, 12.0, 26.0]); r += 1
		if li <= 6:
			var hc := 0
			for t in 9000:
				if hc >= 3: break
				var x := x0 + int(rng.randf() * spn); var z := z0 + int(rng.randf() * spn)
				if Wild.land_of_block(x >> 2, z >> 2) != li or Wild.land_of_block((x + 10) >> 2, (z + 10) >> 2) != li or not far.call(x, z, 90.0) or Vector2(x - WC, z - WC).length() < 300.0: continue
				homes.append({"id": "hm%d" % homes.size(), "bk": bk, "x": x, "z": z, "name": HOMEN[bk] + ("" if hc == 0 else " " + ["", "II", "III"][hc])})
				_clear(x + 5, z + 5, 10); _home_ops(x, z, homes[-1].id); spots.append([x + 5, z + 5, 12.0, 26.0]); hc += 1
	# the great forges: one in each of their lands, far from everything else
	forges = []
	for site in Forge.SITE:
		var st: Dictionary = Forge.SITE[site]
		if st.get("dun", false) or not LANDPOS.has(st.land): continue
		var li2: int = Wild.LANDK.find(st.land)
		var rp2: Array = LANDPOS[st.land]
		var fx0: int = LOFS + rp2[0] * WB + 130; var fz0: int = LOFS + rp2[1] * WB + 130; var fsp: int = WB - 260
		var rng2 := RandomNumberGenerator.new(); rng2.seed = hash("forge" + site)
		for t in 9000:
			var x := fx0 + int(rng2.randf() * fsp); var z := fz0 + int(rng2.randf() * fsp)
			if Wild.land_of_block(x >> 2, z >> 2) != li2 or not far.call(x, z, 80.0) or Vector2(x - WC, z - WC).length() < 200.0: continue
			forges.append({"site": site, "bk": st.land, "x": x, "z": z})
			_clear(x, z, 8); spots.append([x, z, 10.0, 26.0])
			break


## towns around the kingdoms: three near Aldmoor, two around each kingdom, in its own land, with a road to its gate (townPlan)
static func _towns() -> Array:
	towns = []
	var roads: Array = []
	var far := func(x: float, z: float, d: float) -> bool:
		for sp in spots:
			if Vector2(x - sp[0], z - sp[1]).length() < d + (40.0 if sp[2] >= 40.0 else 0.0): return false
		for c in caves + ruins:
			if Vector2(x - c.x, z - c.z).length() < d: return false
		return true
	var rng := RandomNumberGenerator.new(); rng.seed = 5531
	for R in REALMS:
		var k: Dictionary = K[R.id]
		var home: bool = k.get("home", false)
		var cx: float = KX - 60 if home else k.x; var cz: float = KZ + 22 if home else k.z
		var li: int = Wild.LANDK.find(k.bk)
		var names: Array = TOWNN.get(k.bk, TOWNN.plains)
		var want := 3 if home else 2
		var c := 0
		for t in 4000:
			if c >= want: break
			var a := rng.randf() * TAU; var r := (170.0 if home else 95.0) + rng.randf() * 90.0
			var x := int(cx + cos(a) * r); var z := int(cz + sin(a) * r)
			if Wild.land_of_block(x >> 2, z >> 2) != li or not far.call(x, z, 70.0): continue
			towns.append({"id": "tw%d" % towns.size(), "x": x, "z": z, "bk": k.bk, "k": R.id, "name": names[c % names.size()]})
			_clear(x, z, 25)
			for dz in range(-5, 6):
				for dx in range(-5, 6):
					if dx * dx + dz * dz <= 26: _op(x + dx, z + dz, T_PLAZA)
			Roads.lay_town(towns[-1])   # its seven walk-in houses: floors and thin walls
			_op(x, z, T_HOUSE)   # the well
			spots.append([x, z, 24.0, 50.0])
			var gt: Vector2 = Vector2(KX - 40, KZ + 22) if home else _kgate(k, x, z)
			roads.append([Vector2(x, z + 6), gt])
			c += 1
	return roads


## an open house's tiles: its walls and counter solid, the room and the doorway a house floor you walk on
static func _open_ops(x: int, z: int, w: int, d: int, side: String, kind := "counter") -> void:
	var C: Dictionary = HouseKit.open_cells(x, z, w, d, side)
	for c in C.wall: _op(c.x, c.y, T_HOUSE)
	for c in C.floor: _op(c.x, c.y, T_HFLOOR)
	# its counter (or desk) inside is solid, as in Aldmoor (WorkRooms.build draws it on these cells; a house tile: solid, wood floor)
	for c in WorkRooms.solid_of(WorkRooms.plan(x, z, w, d, side), kind): _op(c.x, c.y, T_HWALL); counters[Vector2i(c.x, c.y)] = true


## a market stall's tiles (Roads._stall: a 2.2 x 0.8 counter under 2.2 x 1.2 posts, centred on x, z): the three
## cells it always had, and every cell its counter and posts stand over by more than a footing's width (0.25), so
## nothing walks through it (task 43)
static func _stall_cells(cx: float, cz: float) -> void:
	for i in 3: _op(floori(cx - 1.1) + i, floori(cz - 0.4), T_HOUSE)
	for j in range(floori(cz - 0.6 + 0.25), floori(cz + 0.6 - 0.25) + 1):
		for i in range(floori(cx - 1.1 + 0.25), floori(cx + 1.1 - 0.25) + 1): _op(i, j, T_HOUSE)


## how tall a cave's mound is here: highest in the middle, falling away to its rim
static func mound_h(x: float, z: float) -> float:
	for c in caves:
		var dx: float = x - c.x - 0.5; var dz: float = z - c.z - 0.5
		if abs(dx) > 9 or abs(dz) > 9: continue
		var r: float = pow(dx / 6.6, 2) + pow((dz + 1) / 5.6, 2)
		return 1.2 + 4.6 * sqrt(max(0.0, 1.0 - r))
	return 2.5


## a rocky mound with a tunnel in its south face (caveOps)
static func _cave_ops(x: int, z: int) -> void:
	for dz in range(-8, 7):
		for dx in range(-8, 9):
			var tun: bool = abs(dx) <= 1 and dz >= -2 and dz <= 5
			var inF: bool = pow(dx / 6.6, 2) + pow((dz + 1) / 5.6, 2) <= 1.0
			if tun: _op(x + dx, z + dz, T_GRASS)
			elif inF: _op(x + dx, z + dz, T_MOUND)
	for dz in range(5, 12):
		for dx in range(-3, 4):
			if not (abs(dx) <= 1 and dz <= 5): _op(x + dx, z + dz, T_GRASS)


## a broken ring of stones with four pillars and a stone floor in the middle
static func _ruin_ops(x: int, z: int) -> void:
	for k in range(-6, 7):
		for ab in [[k, -6], [k, 6], [-6, k], [6, k]]:
			if Wild.wh2(x + ab[0], z + ab[1], 31) < 0.4: continue
			_op(x + ab[0], z + ab[1], T_RUIN)
	for ab in [[-3, -3], [3, -3], [-3, 3], [3, 3]]: _op(x + ab[0], z + ab[1], T_RUIN)
	for dz in range(-2, 3):
		for dx in range(-2, 3): _op(x + dx, z + dz, T_PLAZA)


## a 10×10 plot with a door in the south wall and a path up to it (homeOps). The house is a thin-walled walk-in one
## (task 59, Places.lay_home) round the same 8×8 room; the old wall ring is a paved footing round it.
static func _home_ops(x: int, z: int, id: String) -> void:
	for j in 10:
		for i in 10:
			var edge := i == 0 or j == 0 or i == 9 or j == 9
			_op(x + i, z + j, T_PLAZA if edge else T_HFLOOR)
	for i in [4, 5]:
		for j in range(10, 13): _op(x + i, z + j, T_PATH)
	Places.lay_home(id, x, z)


static func _clear(cx: int, cz: int, r: int) -> void:
	for z in range(cz - r, cz + r + 1):
		for x in range(cx - r, cx + r + 1):
			if (x - cx) * (x - cx) + (z - cz) * (z - cz) <= r * r: _op(x, z, T_GRASS)


static func titan_at(g, id: String) -> float:
	return float(g.prog.get("giants", {}).get("titan", {}).get(id, -1e12))


static func titan_dead(g, id: String) -> bool:
	return Time.get_unix_time_from_system() - titan_at(g, id) < TITANRESP


static func lair_dead(g, t: String) -> bool:
	return Time.get_unix_time_from_system() - float(g.prog.get("giants", {}).get("lair", {}).get(t, -1e12)) < LAIRRESP


static func mark(g, kind: String, id: String) -> void:
	if not g.prog.has("giants"): g.prog.giants = {"titan": {}, "lair": {}}
	if not g.prog.giants.has(kind): g.prog.giants[kind] = {}
	g.prog.giants[kind][id] = Time.get_unix_time_from_system()


## put the kingdoms, dungeons and roads into a chunk's tiles (called from Wild.gen_data, any thread)
static func stamp(ci: int, cj: int, tiles: PackedByteArray) -> void:
	var A = stamps.get(ckey(ci, cj))
	if A == null: return
	for n in range(0, A.size(), 2):
		var raw: int = A[n]; var v: int = A[n + 1]
		var i := raw & 0xFFFFF
		if raw >> 21:   # clearing: only a tree or a rock gives way (the ways out of the kingdom gates)
			if tiles[i] == 1 or tiles[i] == T_ROCK: tiles[i] = v
			continue
		if raw >> 20:   # a road: never over walls, plazas or dungeons; over water it's a bridge
			var c := tiles[i]
			if c in [T_WALL, T_PLAZA, T_DWALL, T_DFLOOR, T_HOUSE, T_RUIN, T_LAVA, T_MOUND, T_HWALL, T_HFLOOR, 15, 16]: continue
			tiles[i] = T_BRIDGE if c in [3, 8, 11] else T_PATH
		else: tiles[i] = v


## how much the hills flatten here: 0 at kingdoms, dungeons, arenas, lairs and roads, 1 far from them
## (near: only the spots that can reach there, for a caller who asks for a whole stretch of land: World2._far_plant)
static func flat(x: float, z: float, ix: int, iz: int, near: Array = spots) -> float:
	var f := 1.0
	for sp in near:
		var dx: float = x - sp[0]; var dz: float = z - sp[1]
		if abs(dx) > sp[3] or abs(dz) > sp[3]: continue
		f = min(f, smoothstep(sp[2], sp[3], sqrt(dx * dx + dz * dz)))
	var d: float = road_lat.get(ckey(ix, iz), 999.0)
	return minf(minf(f, smoothstep(4.0, 16.0, d)), float(level_lat.get(ckey(ix, iz), 1.0)))


# ---------------------------------------------------------------- the kingdoms grow (port of realmD, realmGain, realmTick)

static func rxp(l: int) -> int: return roundi(80.0 * pow(1.55, l - 1))
static func pop(l: int) -> int: return roundi(150.0 * pow(1.35, l - 1))
static func army(l: int) -> int: return roundi(20.0 * pow(1.3, l - 1))


static func rd(g) -> Dictionary:
	if not g.prog.has("realm"): g.prog.realm = {"k": {}, "pledge": "", "task": {}, "t": Time.get_unix_time_from_system(), "dun": {}}
	var R: Dictionary = g.prog.realm
	for key in ["k", "task", "dun"]:
		if not (R.get(key) is Dictionary): R[key] = {}
	if R.get("pledge") == null: R.pledge = ""
	return R


## Saves from before the kingdom dungeons were retired (Dungeon Rework, Phase 1): a royal task to clear a
## dungeon becomes a slaying task (25 monsters), and woken dungeon portals ("d_<kingdom>" in the shared portal
## directory) are taken out and their fee paid back. Returns the coins to refund; the caller adds them.
## `realm.dun` (last-clear times) is left as it is: nothing reads it any more, and an unknown key is harmless.
static func migrate_legacy(g) -> int:
	if USE_LEGACY_DUNGEONS: return 0
	var R := rd(g)
	var T: Dictionary = R.task
	if T.get("kind", "") == "dun":
		R.task = {"id": T.get("id", ""), "kind": "slay", "need": 25, "have": 0}
	var refund := 0
	var trn = g.prog.get("trn")
	if trn is Dictionary and trn.get("port") is Dictionary:
		for pid in trn.port.keys():
			if str(pid).begins_with("d_"):
				trn.port.erase(pid); refund += DUN_PORTAL_FEE
	return refund


const DUN_PORTAL_FEE := 500   # what waking a dungeon portal cost (transport.gd _dports)


static func rk(g, id: String) -> Dictionary:
	var R := rd(g)
	if not R.k.has(id): R.k[id] = {"xp": 0.0, "l": 1}
	return R.k[id]


static func gain(g, id: String, x: float, quiet := false) -> bool:
	var R := rd(g); var D := rk(g, id)
	D.xp = float(D.xp) + x * (2.0 if R.pledge == id else 1.0)
	var up := false
	while D.xp >= rxp(int(D.l)): D.xp -= rxp(int(D.l)); D.l = int(D.l) + 1; up = true
	if up and not quiet and R.pledge == id: g.say("%s grows! Kingdom level %d." % [K[id].name, D.l], Color("#f6cf4e")); g.player.recompute()
	return up


## every kingdom grows on its own, even while you're away (capped at two days)
static func tick(g) -> void:
	var R := rd(g)
	var now := Time.get_unix_time_from_system()
	var mins: float = clamp((now - float(R.get("t", now))) / 60.0, 0.0, 48.0 * 60.0)
	R.t = now
	for id in K: gain(g, id, mins * (0.75 if R.pledge == id else 0.6), mins > 1.0)


## your pledged kingdom's levels: +1% damage and +3 max health each after the first
static func stats(g, st: Dictionary) -> void:
	if g == null or not (g.prog is Dictionary) or not g.prog.has("realm"): return
	var R := rd(g)
	if R.pledge == "": return
	var L: int = int(rk(g, R.pledge).l) - 1
	st.dmg = float(st.get("dmg", 0.0)) + 0.01 * L
	st.hp = float(st.get("hp", 0.0)) + 3.0 * L


## a kill counts toward a slaying task in that kingdom's land
static func on_kill(g, e) -> void:
	var T: Dictionary = rd(g).task
	if T.is_empty() or T.kind != "slay" or T.get("done", false): return
	var k: Dictionary = K[T.id]
	if not g.in_wild or Wild.land_at(e.x, e.z) != k.bk: return
	T.have = int(T.have) + 1
	if T.have >= T.need:
		T.done = true; g.say("Royal task done! Return to %s in %s for your reward." % [k.ruler, k.name], Color("#7aff9a")); Sfx.play("stairs")


# ---------------------------------------------------------------- diplomacy (port of dipD, dipEvent, dipTick)

static func pk(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


static func dip(g) -> Dictionary:
	if not g.prog.has("dip"): g.prog.dip = {"rel": {}, "gr": {}, "war": {}, "log": [], "t": Time.get_unix_time_from_system()}
	var D: Dictionary = g.prog.dip
	for b in DIPBASE:
		var key := pk(b[0], b[1])
		if not D.rel.has(key): D.rel[key] = float(b[2])
	return D


static func base_rel(key: String) -> float:
	for b in DIPBASE:
		if pk(b[0], b[1]) == key: return float(b[2])
	return 0.0


static func dlog(g, t: String, loud := false) -> void:
	var D := dip(g)
	D.log.push_front(t)
	if D.log.size() > 30: D.log.resize(30)
	if loud: g.say(t, Color("#ff9a6a"))


static func adj(g, a: String, b: String, v: float, why := "") -> void:
	if a == b: return
	var D := dip(g); var key := pk(a, b)
	D.rel[key] = clamp(float(D.rel.get(key, 0.0)) + v, -100.0, 100.0)
	if why != "" and v < 0.0:
		if not D.gr.has(key): D.gr[key] = []
		D.gr[key].append(why)


static func peace(g, a: String, b: String, why: String) -> void:
	var D := dip(g); var key := pk(a, b)
	if not D.war.has(key): return
	D.war.erase(key); D.rel[key] = max(float(D.rel[key]), -20.0); D.gr[key] = []
	dlog(g, "Peace: %s and %s sign a treaty (%s)." % [K[a].name, K[b].name, why], true)


static func event(g) -> void:
	var D := dip(g)
	var ids: Array = K.keys()
	var a: String = ids.pick_random(); var b: String = ids.pick_random()
	if a == b: return
	var key := pk(a, b); var r := randf()
	var A: String = K[a].name; var B: String = K[b].name
	if D.war.has(key):
		var W: Dictionary = D.war[key]
		var win: String = a if randf() < 0.5 + (float(W.sc.get(a, 0)) - float(W.sc.get(b, 0))) * 0.02 else b
		W.sc[win] = int(W.sc.get(win, 0)) + 1; W.n = int(W.get("n", 0)) + 1
		dlog(g, "Battle on the %s–%s border: %s carries the day." % [A, B, K[win].name]); gain(g, win, 30, true)
		var sa := int(W.sc.get(a, 0)); var sb := int(W.sc.get(b, 0))
		if (W.n >= 14 and abs(sa - sb) >= 4) or W.n >= 30:
			var w2 := a if sa >= sb else b; var l2 := b if w2 == a else a
			peace(g, a, b, "%s pays tribute to %s" % [K[l2].name, K[w2].name])
		return
	var rel := float(D.rel.get(key, 0.0))
	if r < 0.3:
		if rel > -30.0: adj(g, a, b, 2 + randi() % 3); dlog(g, "A trade caravan from %s reaches %s safely." % [A, B]); gain(g, a, 8, true); gain(g, b, 8, true)
	elif r < 0.42:
		adj(g, a, b, 5 + randi() % 5); dlog(g, "%s sends %s %s." % [A, B, ["a feast of honour", "a gift of rare horses", "a cask of royal wine", "a promise of friendship", "a marriage proposal"].pick_random()])
	elif r < 0.52: adj(g, a, b, 3); dlog(g, "%s and %s drive off raiders together." % [A, B])
	elif r < 0.7: adj(g, a, b, -(4 + randi() % 5), "border clash"); dlog(g, "Soldiers of %s and %s clash over a border stone." % [A, B])
	elif r < 0.85: adj(g, a, b, -(3 + randi() % 4), "insult"); dlog(g, "An envoy of %s insults the court of %s." % [A, B])
	else:
		var gtxt: String = GRIEF.pick_random().replace("{A}", A).replace("{B}", B)
		adj(g, a, b, -(8 + randi() % 7), gtxt); dlog(g, "Outrage in %s: %s." % [B, gtxt])
	for kk in D.rel: D.rel[kk] = float(D.rel[kk]) + sign(base_rel(kk) - float(D.rel[kk])) * 0.5
	# war: only when relations are dreadful and grievances have piled up, and even then rarely
	for kk in D.rel:
		if D.war.has(kk): continue
		var G: Array = D.gr.get(kk, [])
		var real: Array = G.filter(func(x): return x != "insult" and x != "border clash")
		if float(D.rel[kk]) <= -70.0 and real.size() >= 2 and G.size() >= 3 and randf() < 0.1:
			var xy: PackedStringArray = kk.split("|")
			D.war[kk] = {"sc": {xy[0]: 0, xy[1]: 0}, "n": 0, "why": real[-1]}
			dlog(g, "WAR! %s and %s go to war, because %s." % [K[xy[0]].name, K[xy[1]].name, real[-1]], true)


static func dip_tick(g) -> void:
	var D := dip(g)
	var now := Time.get_unix_time_from_system()
	var n := clampi(int((now - float(D.get("t", now))) / 45.0), 1, 20)
	D.t = now
	for i in n: event(g)
