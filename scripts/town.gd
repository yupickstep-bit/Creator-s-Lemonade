class_name Town
extends Node3D
## Aldmoor, the kingdom you start in (a compact version of the JS game's Aldmoor and Castle Aldmoor): a walled town
## under the sky on an 80x80 grid (task 59, package A: every building is a real building you walk into). The castle keep
## with its Great Hall, the Adventurers' Hall, your house, the Gilded Lemon, every shop and every home stand in the
## streets: their doors swing open as you come up and you walk straight in, and walking out never rebuilds the town.
## The Old Kings' Hall is the one separate hall, behind doors in the north wall (Vast). Every position is named in
## scripts/aldmoor_map.gd. The town uses the dungeon's tile grid for walking and the minimap (stone walls a tile thick)
## plus Interiors' thin walls (the timber shops and homes); its look is built here.

const N := AldmoorMap.N
const OWNER := "aldmoor"   # Interiors' owner key for every house here
# every station: what it is, and the house behind it (AldmoorMap.SHOPS)
const STATIONS := [
	{"key": "shop", "n": "Merchant", "c": "#c9a24a", "roof": "#8a3a22", "folk": ["#6a4a2a", "#e8c89a"]},
	{"key": "enchant", "n": "Enchanter", "c": "#c46bff", "roof": "#4a3a6a", "folk": ["#4a2a6a", "#d8c0f0"]},
	{"key": "gamble", "n": "Gambler", "c": "#f6cf4e", "roof": "#2a5a3a", "folk": ["#2a4a2a", "#f0e0a0"]},
	{"key": "bank", "n": "Royal Treasury", "c": "#f6cf4e", "roof": "#3a3a5a", "folk": ["#3a3a6a", "#f6cf4e"]},
	{"key": "trophies", "n": "Hall of Trophies", "c": "#ffb347", "roof": "#5a2a2a", "folk": ["#5a2a2a", "#e0c0a0"]},
	{"key": "stairs", "n": "Stair-Keep: the Depths", "c": "#9fd8ff", "roof": "#2a2a30", "folk": ["#3a3d45", "#b8bcc4"]},
]
## what each house's room holds (WorkRooms kinds)
const ROOMK := {"shop": "counter", "enchant": "desk", "gamble": "table", "bank": "bank", "trophies": "counter", "stairs": "stairs"}
## the keepers who had open stalls in the plaza, each in a building of their own (owner, 21 Dec 2026: "I dont want them
## standing outside"): the room kind, keepers' places across the room (AldmoorMap.WORKS has the house and door)
const WORKS := [
	{"key": "wsmith", "n": "Weaponsmith (Hagen)", "kind": "smith", "at": [1.5, -2.0], "c": "#ffb060", "roof": "#5a2a1a", "folk": ["#4a3a2a", "#c8a070"]},
	{"key": "stable", "n": "Stablemaster (Wenna)", "kind": "stable", "at": [0.0], "c": "#d8b070", "roof": "#5a3a1a", "folk": ["#5a4a2a", "#e0c890"]},
	{"key": "wshop", "n": "Wand Shop (Orsolya)", "kind": "wand", "at": [0.0], "c": "#c890ff", "roof": "#3a2a5a", "folk": ["#3a2a5a", "#e0d0f8"]},
	{"key": "guild", "n": "Adventurers' Guild", "kind": "desk", "at": [0.0], "c": "#7ac0ff", "roof": "#2a3a5a", "folk": ["#2a4a6a", "#e0c070"]},
	{"key": "armorer", "n": "Armorer (Osric)", "kind": "smith", "at": [0.5], "c": "#9fd0ff", "roof": "#2a3a4a", "folk": ["#3a4048", "#b8c0c8"]},
	{"key": "cart", "n": "Royal Cartographer", "kind": "maps", "at": [-1.0], "foot_h": 0.36, "c": "#e8dcc0", "roof": "#3a4a6a", "folk": ["#3a4a6a", "#e8dcc0"]},
]
## the homes' looks: plaster tint and roof colour (AldmoorMap.HOMES has the rest)
const HOMELOOK := {"fenn": ["#d8cbb0", "#5a4a3a"], "bram": ["#cfc2a4", "#8a3a22"], "isolde": ["#e4d8c4", "#4a3a6a"], "tavern": ["#d8c49a", "#8a3a22"],
	"hilde": ["#dccfb6", "#6a4a2a"], "chapel": ["#ece4d6", "#3a4a6a"], "aldo": ["#c8c0b0", "#5a5a60"], "odo": ["#d4c6aa", "#8a3a22"], "guard": ["#b8b0a0", "#3a3a42"]}
const FORECOURT := AldmoorMap.FORECOURT
const BRAZIERS := AldmoorMap.BRAZIERS
const WALL_H := 7.0
const EXIT_R := 0.32   # room to stand when you come out of a door: a little more than your own width
const PILE_E := Vector2(0.72, 0.36)   # the Treasury's coin piles: half their size

var g
var stations: Array = []       # {key, n, x, z, node}
var vault_at: Vector2 = AldmoorMap.SPOT.vault
var gate_at: Vector2 = AldmoorMap.SPOT.gate
var gate_doors: Array = []   # the gatehouse's two door leaves (none when the model is missing)
var gate_open := 0.0
var gate_warned := false
var castle_doors: Array = []   # the keep's two great door leaves
var castle_open := 0.0
var doors: Array = []          # the doors here with model leaves (DoorKit.door): the keep's, and the Old Kings' Hall's (which you walk through)
var door_armed := true         # walking through the Old Kings' Hall's doors needs you to have stepped away first
var inside := ""               # "" in the streets; "kings" inside the Old Kings' Hall (the one separate hall)
var room := ""                 # the building whose room you stand in ("castle", "hall", "house", "lemon", a shop's key, "home:<id>")
var rooms: Array = []          # [{id, r: Rect2}]: every room here, for room_at
var homes := {}                # home id -> Interiors house record H
var pile_c := Vector2.ZERO     # the Treasury's coin piles' centre


## lay out the town on the shared grid, build it, and put you in the plaza
func build_town() -> void:
	for c in get_children(): c.queue_free()
	Interiors.drop(OWNER); Interiors.forget_streets(OWNER)
	stations = []; rooms = []; homes = {}
	doors = []; castle_doors = []; gate_doors = []
	inside = ""; room = ""
	var dun = g.dun
	dun.clear_geometry()
	var walls: Array = AldmoorMap.castle_cells() + AldmoorMap.tower_cells()
	for s in STATIONS:   # the stone shops: walls a tile thick
		var S: Dictionary = AldmoorMap.SHOPS[s.key]
		if float(S.t) >= 1.0: walls.append_array(_cells(S.r, S.door))
	walls.append_array(_cells(AldmoorMap.HALL.r, AldmoorMap.HALL.door))
	walls.append_array(_cells(AldmoorMap.LEMON.r, AldmoorMap.LEMON.door))
	var tier := int(Aldmoor.rh(g).tier)
	if tier > 0:
		var hr := AldmoorMap.house_rect(tier)
		walls.append_array(_cells([hr.position.x, hr.position.y, hr.size.x, hr.size.y], "n"))
	dun.custom(N, AldmoorMap.PLAY, walls, Vector2i(-5, -5))
	dun.WH = 3.0
	dun.seen.fill(1)
	# open sky, warm daylight
	g.env.fog_depth_begin = 24.0; g.env.fog_depth_end = 90.0
	g.sky.enable(true)
	_ground()
	for s in STATIONS: _house(s)
	for w in WORKS: _work(w)
	for k in AldmoorMap.HOMES: _home(k)
	_keep()
	_bailey()
	_hall()
	_lemon()
	_plot()
	ArchKit.aldmoor(self, N)   # the big corner towers and wall mouldings (architecture pass)
	coin_pile()
	if g.world2: g.world2.animals_spawn()   # hens, cats, dogs and the rest (Part 49)
	_vault()
	_well(AldmoorMap.SPOT.well.x, AldmoorMap.SPOT.well.y)
	_craft_table(AldmoorMap.SPOT.craft.x, AldmoorMap.SPOT.craft.y)
	_west_gate()
	_king(AldmoorMap.SPOT.king.x, AldmoorMap.SPOT.king.y)
	# the Material Trader keeps a stall up in Market Row by the north wall, off the plaza (owner, 20 Dec 2026)
	_stall({"key": "mtrade", "n": "Material Trader", "x": AldmoorMap.SPOT.mtrade.x, "z": AldmoorMap.SPOT.mtrade.y, "c": "#c8a040", "roof": "#6a5a2a", "folk": ["#5a4a2a", "#d8c89a"]})
	Aldmoor.dress(self)   # the districts: market stalls, lamp posts, training dummies
	Aldmoor.door(self, "kings")   # the Old Kings' Hall, behind doors in the north wall
	var ho: Vector2 = AldmoorMap.SPOT.housing
	stations.append({"key": "housing", "n": "Royal Housing Office", "x": ho.x, "z": ho.y - 1.0, "node": null})
	_box(Vector3(1.4, 1.0, 0.6), Vector3(ho.x, 0.5, ho.y), _surf("wood", Color("#a07a50"), 0.6))
	Signs.board(self, "Royal Housing Office", Vector3(ho.x, 1.75, ho.y + 0.1), 0.0, Color("#f6cf4e"), 1.9, 0.34)
	for dx in [-0.6, 0.6]: _box(Vector3(0.08, 1.75, 0.08), Vector3(ho.x + dx, 0.875, ho.y + 0.2), _surf("wood", Color("#6a4a30"), 0.6))
	for dx in [-1, 0, 1]: g.dun.map[floori(ho.y) * N + floori(ho.x) + dx] = 1   # the desk and the board over it
	g.div.town_marks(self)   # the eleven marks by Lefisha's shrine (Part 41)
	g.vast.town_npcs(self)   # Old Brannoch and Pilgrim Ysolde remember the Vast (Part 39)
	g.people.spawn()   # the townsfolk (they live in the homes) and Lefisha's shrine
	var sp: Vector2 = AldmoorMap.SPOT.spawn
	g.player.x = sp.x; g.player.z = sp.y; g.player.yaw = open_yaw(sp); g.player.pitch = 0.0


## the way with the most open ground ahead of p (of eight), so you never wake facing a wall at arm's length (P3#20)
func open_yaw(p: Vector2) -> float:
	var best := 0.0; var bo := -1.0
	for i in 8:
		var yw := i * PI / 4.0
		var f := Vector2(-sin(yw), -cos(yw))
		var o := 0.0
		while o < 10.0 and not g.dun.is_wall(p.x + f.x * (o + 0.5), p.y + f.y * (o + 0.5)): o += 0.5
		if o > bo + 0.01: bo = o; best = yw
	return best


func clear_town() -> void:
	for c in get_children(): c.queue_free()
	Interiors.drop(OWNER); Interiors.forget_streets(OWNER)
	inside = ""; room = ""; gate_doors = []; castle_doors = []; doors = []; rooms = []; homes = {}
	if g and g.people: g.people.list = []; g.people.shrine_node = null
	stations = []


## the wall tiles of a house a tile thick on [x, z, w, d] with its door on `side`
static func _cells(r: Array, side: String) -> Array:
	return HouseKit.open_cells(int(r[0]), int(r[1]), int(r[2]), int(r[3]), side).wall


## a room here (room_at and Town.room): id, the floor inside its walls, the middle of its doorway and the way out (nv)
func _room(id: String, r: Rect2, door := Vector2.INF, nv := Vector2.ZERO) -> void:
	rooms.append({"id": id, "r": r, "door": door, "nv": nv})


## the building whose room holds (x, z), or ""
func room_at(x: float, z: float) -> String:
	for R in rooms:
		if (R.r as Rect2).has_point(Vector2(x, z)): return str(R.id)
	return ""


## what the HUD calls where you are: the building you stand in, else the district
func place_name(x: float, z: float) -> String:
	if inside == "kings": return "the Old Kings' Hall"
	var r := room_at(x, z)
	match r:
		"": return Aldmoor.district(x, z)
		"castle": return "Castle Aldmoor · the Great Hall"
		"hall": return "the Adventurers' Hall"
		"house": return "your %s" % Aldmoor.TN[int(Aldmoor.rh(g).tier)]
		"lemon": return "the Gilded Lemon"
	if r.begins_with("home:"):
		var k := r.substr(5)
		if AldmoorMap.HOMES.has(k): return str(AldmoorMap.HOMES[k].n)
	for s in STATIONS + WORKS:
		if s.key == r: return str(s.n)
	return Aldmoor.district(x, z)


## the room's floor of an Interiors plan as a Rect2 (houses here are never turned)
static func _room_rect(P: Dictionary) -> Rect2:
	var b: PackedFloat32Array = P.room
	var hx: float = absf(b[4]) * b[2] + absf(b[5]) * b[3]; var hz: float = absf(b[5]) * b[2] + absf(b[4]) * b[3]
	return Rect2(b[0] - hx, b[1] - hz, hx * 2.0, hz * 2.0)


## a plan's walls and these extra boxes into the grid's thin walls, and its room (with its ceiling) for the camera
func _stamp(P: Dictionary, extra: Array = [], walls := true) -> void:
	var L: Array = (P.walls as Array) if walls else []
	for b in L + extra: Interiors.add_box(g.dun.thin, N, b)
	g.dun.thin_rooms.append({"id": P.id, "box": P.room, "ceil": float(P.ceil)})


## hinged leaves in a plan's doorway, swung by Interiors.frame for anyone near (you, townsfolk, monsters); the house is
## looked after there too (its room is g.room). Returns its house record.
func _hang(P: Dictionary, node: Node3D, o: Dictionary = {}) -> Dictionary:
	var lv := DoorKit.leaf(self, Vector3((P.door as Vector2).x, 0.0, (P.door as Vector2).y), float(P.yaw), float(P.gap),
		{"iron": o.get("iron", false), "box": Interiors.tier_n() == 0, "h": float(o.get("h", 2.0)), "t": minf(0.07, float(P.t) * 0.5)})
	var H := Interiors.record(P, node, 0.0, [DoorKit.hinged(P.door, P.nv, lv)])
	H.fixed = true   # drawn here, not dressed by distance
	Interiors.add(OWNER, H)
	return H


## one of the original's painted banners (Aldmoor's tower, or the Depths' skull) hung on a wall
static func banner(par: Node3D, at: Vector3, yaw: float, sz: Vector2, which := "aldmoor") -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = sz; mi.mesh = q
	var m := StandardMaterial3D.new(); m.albedo_texture = Art.tex("deco/" + which)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; m.roughness = 0.95
	if m.albedo_texture == null: m.albedo_color = Color("#6e1616")
	mi.material_override = m; mi.position = at; mi.rotation.y = yaw
	par.add_child(mi)
	return mi


## surf: one of the original's Blender surfaces (castle, plaster, wood, roof, door, plaza...), tinted by c
func _surf(surf: String, c := Color.WHITE, sc := 0.5) -> StandardMaterial3D:
	return Art.surface(surf, Dungeon.tint(c) if c != Color.WHITE else c, sc)


func _mat(c: Color, tex: Texture2D = null, tri := false) -> StandardMaterial3D:
	if tex == Tex.wall(): return _surf("castle", c, 0.4)
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9
	if tex:
		m.albedo_texture = tex; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		if tri: m.uv1_triplanar = true; m.uv1_world_triplanar = true
	return m


func _box(size: Vector3, pos: Vector3, m: Material, par: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = m
	mi.position = pos; (par if par else self).add_child(mi); return mi


## cobbles in the streets, one ground under the whole town; the town wall all round, with the West Gate and the Old Kings'
## Hall's doors cut out of it
func _ground() -> void:
	var gm := _surf("plaza", Color.WHITE, 0.35)
	# one ground, laid round the Stair-Keep's stairwell (a real hole: the steps go down through it)
	for q: Rect2 in HouseKit.rect_minus(Rect2(0, 0, N, N), stair_hole()):
		var pm := PlaneMesh.new(); pm.size = q.size
		var mi := MeshInstance3D.new(); mi.mesh = pm; mi.material_override = gm; mi.position = Vector3(q.position.x + q.size.x / 2.0, 0, q.position.y + q.size.y / 2.0); add_child(mi)
	# the town wall all around: four runs that meet at the corners without overlapping, each with its doorways cut out
	var wm := _mat(Color("#b0a898"), Tex.wall(), true)
	var cuts := {"n": [], "s": [], "e": [], "w": []}
	for k in Aldmoor.DOORW:
		var D: Dictionary = Aldmoor.DOORS[k]; var S: Array = Aldmoor.DOORW[k]
		var side: String = Aldmoor.wall_of(k)
		cuts[side].append([D.face.x if side in ["n", "s"] else D.face.z, float(S[0]) + DoorKit.LINE * 2.0, float(S[1]) + DoorKit.LINE])
	# the West Gate: the wall is cut high inside the gatehouse's own arch block (x 1.8..3), and only as high as the gate
	# passage behind it (so nothing but the passage shows through the arch)
	var gate: bool = ResourceLoader.exists(PropKit.DIR + "gatehouse.glb")
	var gz: float = gate_at.y - 0.5
	DoorKit.wall_run(self, true, 0.0, N, 0.0, 3.0, WALL_H, cuts.n, wm)
	DoorKit.wall_run(self, true, 0.0, N, N - 3.0, N, WALL_H, cuts.s, wm)
	DoorKit.wall_run(self, false, 3.0, N - 3.0, 0.0, 1.8, WALL_H, cuts.w + ([[gz, 3.0 + DoorKit.LINE * 2.0, 3.0 + DoorKit.LINE]] if gate else []), wm)
	DoorKit.wall_run(self, false, 3.0, N - 3.0, 1.8, 3.0, WALL_H, cuts.w + ([[gz, 3.2, 4.6]] if gate else []), wm)
	DoorKit.wall_run(self, false, 3.0, N - 3.0, N - 3.0, N, WALL_H, cuts.e, wm)
	# crenellations (the corner at 0, 0 is on both lists: once is enough); none where the corner towers stand
	var tw: Array = AldmoorMap.tower_at()
	for k in range(0, N, 2):
		var L: Array = [Vector3(k + 0.5, WALL_H + 0.25, 0.5), Vector3(k + 0.5, WALL_H + 0.25, N - 0.5), Vector3(N - 0.5, WALL_H + 0.25, k + 0.5)]
		if k > 0: L.append(Vector3(0.5, WALL_H + 0.25, k + 0.5))
		for pos: Vector3 in L:
			if tw.any(func(c: Vector2) -> bool: return c.distance_to(Vector2(pos.x, pos.z)) < AldmoorMap.TOWER_R + 0.6): continue
			_box(Vector3(0.9, 0.5, 0.9), pos, wm)


## the Stair-Keep's stairwell on the ground (WorkRooms builds the steps in it): the ground and the room's floor are cut here
static func stair_hole() -> Rect2:
	var S: Dictionary = AldmoorMap.SHOPS.stairs
	var h: Array = S.r
	return WorkRooms.stair_hole(WorkRooms.plan(h[0], h[1], h[2], h[3], S.door), [0.0])


## a shop you walk into (WorkRooms): its name on a board over the door, the keeper at their counter inside. Timber
## shops have thin walls (Interiors), the Treasury and the Stair-Keep stone walls a tile thick.
func _house(s: Dictionary) -> void:
	var S: Dictionary = AldmoorMap.SHOPS[s.key]
	var h: Array = S.r
	var t: float = float(S.t)
	var gap: float = 1.2 if t < 1.0 else HouseKit.gap_of(h[2], h[3], S.door)
	var stone := t >= 1.0
	var R := WorkRooms.build(self, h[0], h[1], h[2], h[3], 0.0, {"h": 3.0, "door": S.door, "roof": Color(s.roof), "lamp": true, "sign": s.n,
		"sc": Color(s.c).lerp(Color("#f0d08a"), 0.35), "kind": ROOMK.get(s.key, "counter"), "trade": s.key, "below": true, "wall_t": t, "gap": gap, "leaf": false,
		"stone": stone, "wall": Color("#c8c0b4") if stone else Color("#d8cbb0"), "glass": Interiors.tier_n() >= 2 and not stone})
	var P := Interiors.plan(s.key, h[0], h[1], h[2], h[3], S.door, {"t": t, "gap": gap, "set": "bare", "ceil": 3.0})
	for c in R.solid: g.dun.map[c.y * N + c.x] = 1
	_stamp(P, R.boxes, t < 1.0)
	_hang(P, R.node, {"iron": stone, "h": 2.3 if stone else 2.0})
	_room(s.key, R.room, P.door, P.nv)
	if s.key == "bank":   # the coin piles behind the counter are solid too
		pile_c = WorkRooms.pos(R.plan, -1.5, float(int(R.plan.rows) - 1) - 0.15)
		for j in range(floori(pile_c.y - PILE_E.y), floori(pile_c.y + PILE_E.y) + 1):
			for i in range(floori(pile_c.x - PILE_E.x), floori(pile_c.x + PILE_E.x) + 1): g.dun.map[j * N + i] = 1
	var k: Vector3 = R.keepers[0]
	var node := _keeper({"key": s.key, "x": k.x, "z": k.z, "folk": s.folk}, false)
	node.rotation.y = R.face
	stations.append({"key": s.key, "n": s.n, "x": R.spots[0].x, "z": R.spots[0].y, "node": node, "room": R.room})
	if s.key == "trophies": _pedestals(R.plan)


## the Hall of Trophies: a pedestal for every named boss of the Depths along the side walls, its trophy on it once you
## have won it (P1#17: the page said they stood on pedestals, and there were none)
var pedestals: Array = []   # [{body, x, z, has}]
func _pedestals(P: Dictionary) -> void:
	pedestals = []
	var T: Dictionary = g.prog.get("trophies", {})
	var half: float = float(P.inner) / 2.0
	var stone := _surf("castle", Color("#d8d0c0"), 0.45)
	var gold := StandardMaterial3D.new(); gold.albedo_color = Color("#e0b040"); gold.metallic = 0.85; gold.roughness = 0.3
	for i in DB.BOSS_DEFS.size():
		var b: Dictionary = DB.BOSS_DEFS[i]
		var q := WorkRooms.pos(P, (half - 0.5) * (-1.0 if i % 2 == 0 else 1.0), 1.0 + float(i / 2))
		var c := Vector2(floorf(q.x) + 0.5, floorf(q.y) + 0.5)
		_box(Vector3(0.6, 0.12, 0.6), Vector3(c.x, 0.06, c.y), stone)
		_box(Vector3(0.44, 0.78, 0.44), Vector3(c.x, 0.51, c.y), stone)
		_box(Vector3(0.56, 0.08, 0.56), Vector3(c.x, 0.94, c.y), stone)
		g.dun.map[int(c.y) * N + int(c.x)] = 1
		var has: bool = T.has(b.body)
		if has:   # a gilded cup with the boss's colour in its bowl
			var cup := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.13; cm.bottom_radius = 0.06; cm.height = 0.22; cup.mesh = cm
			cup.material_override = gold; cup.position = Vector3(c.x, 1.12, c.y); add_child(cup)
			var stem := MeshInstance3D.new(); var sm := CylinderMesh.new(); sm.top_radius = 0.03; sm.bottom_radius = 0.09; sm.height = 0.1; stem.mesh = sm
			stem.material_override = gold; stem.position = Vector3(c.x, 1.03, c.y); add_child(stem)
			var gem := MeshInstance3D.new(); var gm := SphereMesh.new(); gm.radius = 0.08; gm.height = 0.16; gem.mesh = gm
			var em := StandardMaterial3D.new(); em.albedo_color = Color(b.c); em.emission_enabled = true; em.emission = Color(b.c).lightened(0.2); em.emission_energy_multiplier = 1.4
			gem.material_override = em; gem.position = Vector3(c.x, 1.24, c.y); add_child(gem)
		pedestals.append({"body": b.body, "x": c.x, "z": c.y, "has": has})


## one of the stall keepers' new houses (WORKS): timber, thin walls
func _work(s: Dictionary) -> void:
	var W: Dictionary = AldmoorMap.WORKS[s.key]
	var h: Array = W.r
	var t: float = AldmoorMap.WALL_T
	var R := WorkRooms.build(self, h[0], h[1], h[2], h[3], 0.0, {"h": 3.0, "door": W.door, "roof": Color(s.roof), "lamp": true, "sign": s.n,
		"sc": Color(s.c).lerp(Color("#f0d08a"), 0.35), "kind": "counter" if s.kind == "wand" else s.kind, "trade": s.key, "keepers": s.at, "foot_h": float(s.get("foot_h", 0.45)),
		"wall_t": t, "gap": 1.2, "leaf": false, "glass": Interiors.tier_n() >= 2})
	var P := Interiors.plan(s.key, h[0], h[1], h[2], h[3], W.door, {"t": t, "gap": 1.2, "set": "bare", "ceil": 3.0})
	var extra: Array = (R.boxes as Array).duplicate()
	var k: Vector3 = R.keepers[0]
	var sp: Vector2 = R.spots[0]
	match s.key:
		"cart":   # Ilsabet Marrow, the royal cartographer, at her map table (Part 38)
			var il := Folk.make("robe", "#3a4a6a", "#e8dcc0", 1.0, 3313, "cartographer"); il.position = k; il.player_ref = g.player
			il.rotation.y = R.face; add_child(il)
			stations.append({"key": "cart", "n": "Ilsabet Marrow, the royal cartographer", "x": sp.x, "z": sp.y, "node": il, "room": R.room})
		"wsmith":   # Wren the apprentice sleeps on a cot by the wall, out of the way of the door
			var cq: Vector2 = AldmoorMap.WREN_COT
			_cot(cq)
			extra.append(Interiors.box_of(cq, 0.45, 1.0)); extra.append(Interiors.box_of(AldmoorMap.WREN_SCREEN, 0.04, 1.0))
			P["nook"] = {"box": Interiors.box_of(cq, 0.45, 1.0), "gate": Vector2(cq.x, cq.y + 1.6)}   # in and out by the foot of the cot
	_stamp(P, extra)
	_hang(P, R.node)
	_room(s.key, R.room, P.door, P.nv)
	if s.key == "cart": return
	var node := _keeper({"key": s.key, "x": k.x, "z": k.z, "folk": s.folk}, false)
	node.rotation.y = R.face
	stations.append({"key": s.key, "n": s.n, "x": sp.x, "z": sp.y, "node": node, "room": R.room})
	match s.key:
		"wsmith":   # Master Brandt, the old smith, at the forge beside him: his apprenticeship
			var bk: Vector3 = R.keepers[1]
			_brandt(bk.x, bk.z, R.spots[1], R.room)
		"wshop":   # the magic anvil on the counter row, beside Orsolya
			var Pw: Dictionary = R.plan
			var aq := WorkRooms.pos(Pw, 3.0, 2.0)   # 3 m along (on one tile) and a row in: at Orsolya's spot G is hers, not the anvil's (P1#13)
			var asp := WorkRooms.pos(Pw, 3.0, 1.0)
			_anvil(aq.x, aq.y, asp, R.room)


## a plain cot along a wall (Wren's), its head to the north, behind a partition
func _cot(c: Vector2) -> void:
	Interiors.furniture(self, [{"k": "bed", "size": Vector3(0.9, 0.55, 2.0), "xf": Transform3D(Basis(), Vector3(c.x, 0.0, c.y))},
		{"k": "screen", "size": Vector3(2.0, 2.1, 0.08), "xf": Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(AldmoorMap.WREN_SCREEN.x, 0.0, AldmoorMap.WREN_SCREEN.y))}], {"seed": 7})


## a home: a thin-walled timber house with its furniture (dressed while you are near), where its people sleep at night
func _home(k: String) -> void:
	var Hd: Dictionary = AldmoorMap.HOMES[k]
	var r: Array = Hd.r
	var P := Interiors.plan("home:" + k, r[0], r[1], r[2], r[3], Hd.door, {"set": Hd.set, "beds": int(Hd.beds), "seed": hash("aldmoor:" + k), "t": AldmoorMap.WALL_T})
	Interiors.stamp_grid(g.dun, P)
	var L: Array = HOMELOOK.get(k, ["#d8cbb0", "#8a3a22"])
	var H := Interiors.shell(self, P, 0.0, {"h": 3.0, "wall": Color(L[0]), "roof": Color(L[1]), "lamp": true})
	H.n = Hd.n
	Interiors.add(OWNER, H)
	homes[k] = H
	_room("home:" + k, _room_rect(P), P.door, P.nv)
	if k in ["tavern", "chapel", "guard"]:   # a board over the door for the ones that are more than a home
		var nm: String = {"tavern": "Rosa's Tavern", "chapel": "Chapel House", "guard": "Guard Post"}[k]
		var fp: Vector2 = (P.door as Vector2) + (P.nv as Vector2) * 0.6
		Signs.board(self, nm, Vector3(fp.x, 2.6, fp.y), 0.0 if Hd.door in ["n", "s"] else PI / 2.0, Color("#f0d08a"), 1.8, 0.36)


# ---------------------------------------------------------------- the castle: keep, bailey, forecourt

## the keep: a stone mass round the Great Hall (ceiling 6.5 m), battlements and turrets on top, the grand doors in its
## south face onto the forecourt. Inside: the throne, the carpet, the pillars and the court (Aldmoor.dress_keep).
func _keep() -> void:
	var K := AldmoorMap.KEEP; var HL := AldmoorMap.KEEP_HALL
	var H := AldmoorMap.KEEP_H
	var wm := _mat(Color("#b8b0a0"), Tex.wall(), true)
	var x0 := float(K.position.x); var x1 := float(N - 3); var z0 := float(K.position.y); var z1 := float(K.end.y)
	var hx0 := float(HL.position.x); var hx1 := float(HL.end.x); var hz0 := float(HL.position.y); var hz1 := float(HL.end.y)
	_box(Vector3(hx0 - x0, H, z1 - z0), Vector3((x0 + hx0) / 2.0, H / 2.0, (z0 + z1) / 2.0), wm)        # the west block
	_box(Vector3(x1 - hx1, H, z1 - z0), Vector3((hx1 + x1) / 2.0, H / 2.0, (z0 + z1) / 2.0), wm)        # the east block, against the town wall
	_box(Vector3(hx1 - hx0, H, hz0 - z0), Vector3((hx0 + hx1) / 2.0, H / 2.0, (z0 + hz0) / 2.0), wm)    # the north block
	var dc: float = AldmoorMap.KEEP_DOOR.position.x + AldmoorMap.KEEP_DOOR.size.x / 2.0
	var dw: float = AldmoorMap.KEEP_DOOR_W; var dh := 2.9
	DoorKit.wall_run(self, true, hx0, hx1, hz1, z1, H, [[dc, dw + DoorKit.LINE * 2.0, dh + DoorKit.LINE]], wm)   # the south wall and its doorway
	# the doorway is cut 2.4 m wide in four open tiles: two thin jambs fill the rest
	var DR := AldmoorMap.KEEP_DOOR
	var jw: float = (DR.size.x - dw) / 2.0
	for sx: float in [-1.0, 1.0]:
		Interiors.add_box(g.dun.thin, N, Interiors.box_of(Vector2(dc + sx * (dw / 2.0 + jw / 2.0), (hz1 + z1) / 2.0), jw / 2.0, (z1 - hz1) / 2.0))
	# the Great Hall's ceiling, the roof over it, battlements round the top, turrets on three corners
	var ceil: float = AldmoorMap.KEEP_CEIL
	_box(Vector3(hx1 - hx0, 0.3, hz1 - hz0), Vector3((hx0 + hx1) / 2.0, ceil + 0.15, (hz0 + hz1) / 2.0), _surf("dceil", Color("#8a8070"), 0.5))
	_box(Vector3(hx1 - hx0, 0.4, hz1 - hz0), Vector3((hx0 + hx1) / 2.0, H - 0.25, (hz0 + hz1) / 2.0), _mat(Color("#8a8478"), Tex.wall(), true))
	for x in range(int(x0), int(x1), 2): _box(Vector3(0.9, 0.8, 0.6), Vector3(x + 0.5, H + 0.4, z1 - 0.3), wm)
	for z in range(int(z0) + 1, int(z1) - 1, 2): _box(Vector3(0.6, 0.8, 0.9), Vector3(x0 + 0.3, H + 0.4, z + 0.5), wm)
	var st := ArchKit.style("aldmoor")
	for c in [Vector2(x0 + 1.6, z0 + 1.8), Vector2(x0 + 1.6, z1 - 1.6), Vector2(x1 - 1.6, z1 - 1.6)]:
		ArchKit.tower(self, Vector3(c.x, H, c.y), 1.4, 4.2, st)
	g.dun.thin_rooms.append({"id": "castle", "box": Interiors.box_of(Vector2((hx0 + hx1) / 2.0, (hz0 + hz1) / 2.0), (hx1 - hx0) / 2.0, (hz1 - hz0) / 2.0), "ceil": ceil})
	_room("castle", Rect2(hx0, hz0, hx1 - hx0, hz1 - hz0 + 1.0), Vector2(AldmoorMap.KEEP_DOOR.get_center().x, z1), Vector2(0, 1))
	# the grand doors (props_v2.py: columns, a pointed arch, a pediment), a passage through the wall, lights, its name
	var wf := Vector3(dc, 0.0, z1)
	var yaw := PI   # the door's yaw turns local -Z out of the wall: south
	DoorKit.passage(self, wf, yaw, dw, dh, z1 - hz1, {"through": true})
	var M: Dictionary = DoorKit.model(self, "castle_doors", wf, yaw)
	castle_doors = M.get("leaves", [])
	doors.append(DoorKit.door("castle", Vector2(dc, z1 + 0.6), yaw, dw / 2.0 - 0.1, castle_doors))
	var out := Vector3(0, 0, 1)
	for s in [-1.0, 1.0]:
		var l := OmniLight3D.new(); l.light_color = Color("#ffc070"); l.light_energy = 0.9; l.omni_range = 5.0
		l.position = wf + out * 0.96 + Vector3(0, 3.0, 0) + Vector3(s * 2.05, 0, 0); add_child(l)
	var pl := Label3D.new(); pl.text = "CASTLE ALDMOOR"; pl.font = UIFont.title(); pl.modulate = Color("#e8c878"); pl.outline_size = 4
	pl.outline_modulate = Color("#1a1008"); pl.font_size = 64; pl.pixel_size = 0.0045; pl.double_sided = false
	pl.position = wf + out * 0.81 + Vector3(0, 4.8, 0); pl.rotation.y = 0.0; add_child(pl)
	for bx in [dc - 5.0, dc + 5.0]: banner(self, Vector3(bx, 4.6, z1 + 0.06), 0.0, Vector2(1.4, 3.0))
	for bx in [x0 + 2.0, x1 - 2.0]: banner(self, Vector3(bx, 5.2, z1 + 0.06), 0.0, Vector2(1.2, 2.6))
	Aldmoor.dress_keep(self, Rect2(hx0, hz0, hx1 - hx0, hz1 - hz0), ceil)


## the bailey: the curtain wall west of it with an arch onto the Gate Road, a wall to the south, and the forecourt before
## the keep's doors (paving, a kerb, a brazier either side of the way)
func _bailey() -> void:
	var wm := _mat(Color("#b0a898"), Tex.wall(), true)
	var cx := float(AldmoorMap.CURTAIN_X)
	var zs := float(AldmoorMap.KEEP.end.y); var zb := float(AldmoorMap.BAILEY_S)
	var A: Array = AldmoorMap.CURTAIN_ARCH
	var ac: float = (float(A[0]) + float(A[1]) + 1.0) / 2.0; var aw: float = float(A[1]) - float(A[0]) + 1.0
	var ch := 6.0
	DoorKit.wall_run(self, false, zs, zb + 1.0, cx, cx + 1.0, ch, [[ac, aw, 4.2]], wm)
	_box(Vector3(N - 3.0 - (cx + 1.0), ch, 1.0), Vector3((cx + 1.0 + N - 3.0) / 2.0, ch / 2.0, zb + 0.5), wm)
	for z in range(int(zs), int(zb) + 1, 2):
		if z + 0.5 > ac - aw / 2.0 - 0.5 and z + 0.5 < ac + aw / 2.0 + 0.5: continue
		_box(Vector3(1.0, 0.6, 0.7), Vector3(cx + 0.5, ch + 0.3, z + 0.5), wm)
	for x in range(int(cx) + 2, N - 3, 2): _box(Vector3(0.7, 0.6, 1.0), Vector3(x + 0.5, ch + 0.3, zb + 0.5), wm)
	# the arch's keystone band and its name
	_box(Vector3(1.2, 0.5, aw + 0.6), Vector3(cx + 0.5, 4.4, ac), _mat(Color("#8a8478"), Tex.wall(), true))   # its foot 5 cm under the lintel's
	for s in [-1.0, 1.0]: banner(self, Vector3(cx - 0.06, 3.2, ac + s * (aw / 2.0 + 1.0)), -PI / 2.0, Vector2(1.0, 2.2))
	# the forecourt
	var F: Rect2 = FORECOURT
	var pave: Material = ArchKit.mat("world/flagstone", Color("#b4bec6"))   # the set is warm: cooled to sit with the grey cobbles
	var kerb: Material = ArchKit.mat("world/town_stone", Color("#e4dccc"))
	var flat := func(mi: MeshInstance3D) -> void: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flat.call(_box(Vector3(F.size.x, 0.1, F.size.y), Vector3(F.get_center().x, -0.01, F.get_center().y), pave))   # 4 cm proud of the cobbles
	for r in [[F.position.x - 0.22, F.end.y, F.end.x + 0.22, F.end.y + 0.22], [F.position.x - 0.22, F.position.y, F.position.x, F.end.y], [F.end.x, F.position.y, F.end.x + 0.22, F.end.y]]:
		flat.call(_box(Vector3(r[2] - r[0], 0.12, r[3] - r[1]), Vector3((r[0] + r[2]) / 2.0, 0.0, (r[1] + r[3]) / 2.0), kerb))
	var dc: float = AldmoorMap.KEEP_DOOR.position.x + AldmoorMap.KEEP_DOOR.size.x / 2.0
	flat.call(_box(Vector3(3.4, 0.1, 3.0), Vector3(dc, 0.0, F.position.y + 1.5), ArchKit.mat("world/flagstone", Color("#8c969e"))))   # a landing before the doors
	var stone: Material = ArchKit.mat("world/town_stone", Color("#c8c0b0"))
	var iron := StandardMaterial3D.new(); iron.albedo_color = Color("#2a2826"); iron.metallic = 0.6; iron.roughness = 0.55
	var coal := StandardMaterial3D.new(); coal.albedo_color = Color("#ff7a2a"); coal.emission_enabled = true; coal.emission = Color("#ff5a10"); coal.emission_energy_multiplier = 2.4
	for q: Vector2 in BRAZIERS:
		_box(Vector3(0.7, 0.5, 0.7), Vector3(q.x, 0.25, q.y), stone)
		_box(Vector3(0.86, 0.1, 0.86), Vector3(q.x, 0.55, q.y), kerb)
		var stem := MeshInstance3D.new(); var sm := CylinderMesh.new(); sm.top_radius = 0.07; sm.bottom_radius = 0.1; sm.height = 0.5; stem.mesh = sm
		stem.material_override = iron; stem.position = Vector3(q.x, 0.85, q.y); add_child(stem)
		var bowl := MeshInstance3D.new(); var bm := CylinderMesh.new(); bm.top_radius = 0.38; bm.bottom_radius = 0.16; bm.height = 0.26; bm.radial_segments = 16; bowl.mesh = bm
		bowl.material_override = iron; bowl.position = Vector3(q.x, 1.23, q.y); add_child(bowl)
		var em := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.33; cm.bottom_radius = 0.33; cm.height = 0.04; cm.radial_segments = 16; em.mesh = cm
		em.material_override = coal; em.position = Vector3(q.x, 1.36, q.y); add_child(em)
		var fl := Dungeon.flame(0.62); fl.position = Vector3(q.x, 1.62, q.y); add_child(fl)
		var l := OmniLight3D.new(); l.light_color = Color("#ff9a4a"); l.light_energy = 1.4; l.omni_range = 6.5; l.omni_attenuation = 1.4
		l.position = Vector3(q.x, 1.9, q.y); l.set_meta("flicker", q.y); l.add_to_group("torch"); add_child(l)
		g.dun.map[floori(q.y) * N + floori(q.x)] = 1


## the Adventurers' Hall: a stone hall with a slate roof, its double doors north onto its yard; inside the guild's tables,
## its six adventurers and the Guild Master's board (Aldmoor.dress_hall)
func _hall() -> void:
	var r: Array = AldmoorMap.HALL.r; var side: String = AldmoorMap.HALL.door
	var hc: float = AldmoorMap.HALL.ceil
	var B := HouseKit.build(self, r[0], r[1], r[2], r[3], 0.0, {"h": hc, "door": side, "stone": true, "wall": Color("#c8bca8"), "roof": Color("#3a4a6a"),
		"hollow": true, "wall_t": 1.0, "leaf": false, "lamp": true, "ceil": hc})
	var P := Interiors.plan("hall", r[0], r[1], r[2], r[3], side, {"t": 1.0, "gap": HouseKit.gap_of(r[2], r[3], side), "set": "bare", "ceil": hc})
	_stamp(P, [], false)
	_hang(P, B.node, {"iron": true, "h": 2.3})
	var rr := _room_rect(P)
	_room("hall", rr, P.door, P.nv)
	var fp: Vector2 = (P.door as Vector2) + (P.nv as Vector2) * 0.7
	Signs.board(self, "Adventurers' Hall", Vector3(fp.x, 3.4, fp.y), 0.0, Color("#7ac0ff").lerp(Color("#f0d08a"), 0.35), 2.4, 0.42)
	Aldmoor.dress_hall(self, rr, hc)


## the Gilded Lemon: its own lemon-washed house on the South Lane, its door north (Lemonade.facade dresses the street side,
## Lemonade.dress_inside the room)
func _lemon() -> void:
	var r: Array = AldmoorMap.LEMON.r; var side: String = AldmoorMap.LEMON.door
	var hh: float = AldmoorMap.LEMON.h
	var B := HouseKit.build(self, r[0], r[1], r[2], r[3], 0.0, {"h": hh, "door": side, "wall": Color("#e2cf96"), "roof": Color("#8a3a22"),
		"hollow": true, "wall_t": 1.0, "leaf": false, "lamp": true, "ceil": hh})
	var P := Interiors.plan("lemon", r[0], r[1], r[2], r[3], side, {"t": 1.0, "gap": HouseKit.gap_of(r[2], r[3], side), "set": "bare", "ceil": hh})
	_stamp(P, [], false)
	_hang(P, B.node)
	var rr := _room_rect(P)
	_room("lemon", rr, P.door, P.nv)
	Lemonade.facade(self, P)
	g.lemon.dress_inside(self, rr, hh, P)


## your house's plot by the south wall: an empty lot with a board until you build or buy, then your house (rebuilt when it
## grows or is restyled: rebuild_house)
func _plot() -> void:
	var old = get_node_or_null("YourHouse")
	if old: remove_child(old); old.queue_free()
	var n := Node3D.new(); n.name = "YourHouse"; add_child(n)
	var R := Aldmoor.rh(g)
	var tier := int(R.tier)
	var PL := AldmoorMap.PLOT
	if tier <= 0:
		# a low fence round the lot (knee high: you can see over it, and step round its open north side)
		var wood := _surf("wood", Color("#7a5a3a"), 0.6)
		for x in range(PL.position.x, PL.end.x + 1, 2):
			_box(Vector3(0.1, 0.8, 0.1), Vector3(float(x), 0.4, float(PL.end.y) - 0.2), wood, n)
		_box(Vector3(float(PL.size.x), 0.08, 0.06), Vector3(PL.get_center().x, 0.6, float(PL.end.y) - 0.2), wood, n)
		Signs.board(n, "Plot for sale: see the Housing Office", Vector3(AldmoorMap.PLOT_DOOR_X, 1.6, float(PL.position.y) + 0.6), 0.0, Color("#f6cf4e"), 2.4, 0.4)
		for dx in [-1.1, 1.1]: _box(Vector3(0.08, 1.6, 0.08), Vector3(AldmoorMap.PLOT_DOOR_X + dx, 0.8, float(PL.position.y) + 0.65), wood, n)
		return
	var hr := AldmoorMap.house_rect(tier)
	var S0: Dictionary = Aldmoor.STYLES.get(R.style, Aldmoor.STYLES.timber)
	var stone: bool = R.style in ["stone", "dwarven"]
	var B := HouseKit.build(n, hr.position.x, hr.position.y, hr.size.x, hr.size.y, 0.0, {"h": 3.4, "door": "n", "wall": Color(S0.wall), "roof": Color("#5a4a6a") if R.style == "elven" else Color("#8a3a22"),
		"stone": stone, "hollow": true, "wall_t": 1.0, "leaf": false, "lamp": true, "ceil": 3.4})
	var P := Interiors.plan("house", hr.position.x, hr.position.y, hr.size.x, hr.size.y, "n", {"t": 1.0, "gap": HouseKit.gap_of(hr.size.x, hr.size.y, "n"), "set": "bare", "ceil": 3.4})
	_stamp(P, [], false)
	var H := _hang(P, B.node)
	H.node = n
	var rr := _room_rect(P)
	_room("house", rr, P.door, P.nv)
	var fp: Vector2 = (P.door as Vector2) + (P.nv as Vector2) * 0.6
	Signs.board(n, "Your " + str(Aldmoor.TN[tier]), Vector3(fp.x, 2.7, fp.y), 0.0, Color("#f6cf4e"), 1.8, 0.34)
	Aldmoor.dress_house(self, n, rr)


## your house grew, was restyled, or was built: put the plot right without rebuilding the town (Stations, Housing Office)
func rebuild_house() -> void:
	if not g.in_town or inside != "": return
	stations = stations.filter(func(s): return not s.key in ["hbed", "hchest", "hforge", "hgarden", "hfire"])
	rooms = rooms.filter(func(R): return R.id != "house")
	g.dun.thin_rooms = g.dun.thin_rooms.filter(func(R): return R.id != "house")
	var L: Array = Interiors.houses.get(OWNER, [])
	for H: Dictionary in L.filter(func(H): return str(H.id) == "house"):
		for d in H.doors:
			for lv in d.leaves:
				if is_instance_valid(lv.node): lv.node.queue_free()
		L.erase(H)
	var PL := AldmoorMap.PLOT
	for j in range(PL.position.y, PL.end.y):
		for i in range(PL.position.x, PL.end.x): g.dun.map[j * N + i] = 0; g.dun.thin.erase(j * N + i)
	var tier := int(Aldmoor.rh(g).tier)
	if tier > 0:
		var hr := AldmoorMap.house_rect(tier)
		for c in _cells([hr.position.x, hr.position.y, hr.size.x, hr.size.y], "n"): g.dun.map[c.y * N + c.x] = 1
	_plot()
	Interiors.forget_streets(OWNER)
	if g.people: g.people.regrid()


## King Aldric on a dais in the plaza: the kingdoms, your pledge, royal tasks and the realm's affairs
func _king(x: float, z: float) -> void:
	_box(Vector3(3.0, 0.3, 2.2), Vector3(x, 0.15, z), _mat(Color("#a8a090"), Tex.wall(), true))
	# behind him, the realm's banner hung from a timber frame (P1#16: it was a flat red slab)
	var wood := _surf("wood", Color("#6a4a30"), 0.5)
	for sx in [-0.8, 0.8]: _box(Vector3(0.12, 2.8, 0.12), Vector3(x + sx, 1.7, z + 0.95), wood)
	_box(Vector3(1.86, 0.12, 0.14), Vector3(x, 3.06, z + 0.95), wood)
	Town.banner(self, Vector3(x, 1.95, z + 0.95), 0.0, Vector2(1.3, 2.1))
	var node := _keeper({"key": "king", "x": x, "z": z, "folk": ["#6e1616", "#f6cf4e"]}, false)   # a king keeps no shop counter
	node.position.y = 0.3
	Signs.tag(self, "King Aldric", Vector3(x, 0.3 + 2.35 * Folk.folk_k(), z))   # over his head on the dais
	stations.append({"key": "king", "n": "King Aldric", "x": x, "z": z - 1.6, "node": node})


## the west wall and its gate out into the wild lands
func _west_gate() -> void:
	var wm := _mat(Color("#a8a090"), Tex.wall(), true)
	var gz: float = gate_at.y - 0.5   # the gatehouse's middle
	stations.append({"key": "gate", "n": "West Gate: the Wild Lands", "x": gate_at.x, "z": gate_at.y, "node": null})
	# our own gatehouse (props_v2.py): two towers, an arch and double doors that open as you walk up (owner, 20 Dec 2026)
	var gh: Node3D = PropKit.make("gatehouse", Color("#ffb060"))
	if gh != null:
		gh.position = Vector3(2.5, 0, gz); add_child(gh)
		for dz in [-4, -3, 2, 3]: g.dun.map[(int(gz) + dz) * N + 3] = 1   # its towers stand out past the wall into the first column (task 43)
		gate_doors = [gh.find_child("door_l", true, false), gh.find_child("door_r", true, false)]
		gate_open = 0.0; gate_warned = false
		# the way through the wall behind its doors: a gate passage, daylight at the far end (never a wall face)
		DoorKit.passage(self, Vector3(1.8, 0, gz), -PI / 2.0, 3.0, 3.0, 1.6, {"day": true, "tod": _daylight()})
		for zz in [gz - 1.75, gz + 1.75]:
			var l2 := OmniLight3D.new(); l2.light_color = Color("#ffb060"); l2.light_energy = 0.9; l2.omni_range = 5.0; l2.position = Vector3(3.9, 3.4, zz); add_child(l2)
		# the plaque over the arch says where the road goes, carved in, not floating
		var pl := Label3D.new(); pl.text = "THE WILD LANDS"; pl.font = UIFont.title(); pl.modulate = Color("#e8c878"); pl.outline_size = 4
		pl.outline_modulate = Color("#1a1008"); pl.font_size = 64; pl.pixel_size = 0.0042; pl.double_sided = false
		pl.position = Vector3(2.5 + 0.81, 5.55, gz); pl.rotation.y = PI / 2.0; add_child(pl)
		return
	_box(Vector3(0.2, 7.0, 3.0), Vector3(3.1, 3.5, gz), wm)   # no gatehouse model: the old flat gate, proud of the wall
	var door := _surf("door", Color.WHITE, 0.26)
	_box(Vector3(0.1, 3.8, 1.5), Vector3(3.25, 1.9, gz - 0.75), door)
	_box(Vector3(0.1, 3.8, 1.5), Vector3(3.25, 1.9, gz + 0.75), door)
	_box(Vector3(0.06, 0.12, 2.9), Vector3(3.33, 2.6, gz), _mat(Color("#2a2a30")))
	for z in [gz - 2.0, gz + 2.0]:
		var l := OmniLight3D.new(); l.light_color = Color("#ffc070"); l.light_energy = 0.7; l.omni_range = 4.0; l.position = Vector3(3.2, 3.0, z); add_child(l)
	Signs.board(self, "West Gate: the Wild Lands", Vector3(3.3, 4.3, gz), PI / 2.0, Color("#c9e4a0"), 2.6, 0.4)


## the person at the counter: a puffed townsperson in the station's colours
func _keeper(s: Dictionary, counter := true) -> Node3D:
	var kinds := {"shop": "merchant", "enchant": "robe", "gamble": "villager", "bank": "knight", "stairs": "guard", "trophies": "knight", "king": "noble", "mtrade": "merchant", "guild": "knight"}
	# each keeper's own look (data/looks.json); ":m"/":f" keeps the keeper's sex where the pack's look has the other
	var looks := {"shop": "shopkeeper", "enchant": "enchanter", "gamble": "gambler", "bank": "banker", "trophies": "veteran_m", "stairs": "gate_guard", "king": "king_aldmoor",
		"mtrade": "material_trader", "guild": "guild_master", "wshop": "wand_maker:f", "wsmith": "weaponsmith", "armorer": "armorer:m", "stable": "stablemaster:f"}
	var root := Folk.make(kinds.get(s.key, "villager"), s.folk[0], s.folk[1], 1.05, hash(s.key), looks.get(s.key, ""))
	root.position = Vector3(s.x, 0.0 if counter else 0.06, s.z); root.player_ref = g.player   # indoors: on the floor boards
	root.activity = "work"; root.work_hint = str(s.key)   # busy at the counter with their trade (folk_anims.json work)
	add_child(root)
	if not counter: return root   # a shop's room has its own counter (WorkRooms)
	# a counter in front, solid to walk into
	var cz: float = s.z + (0.8 if s.z < 20 else -0.8)
	_box(Vector3(1.6, 0.9, 0.5), Vector3(s.x, 0.45, cz), _surf("wood", Color.WHITE, 0.6))
	for dx in [-1, 0, 1]: g.dun.map[int(cz) * N + int(s.x) + dx] = 1
	return root


## the Crafting Table: a workbench with an anvil and tools, out in the plaza
func _craft_table(x: float, z: float) -> void:
	var wood := _surf("wood", Color.WHITE, 0.6); var iron := _mat(Color("#4a4c52"))
	_box(Vector3(2.4, 0.12, 1.0), Vector3(x, 0.9, z), wood)
	for dx in [-1.05, 1.05]:
		for dz in [-0.4, 0.4]: _box(Vector3(0.12, 0.9, 0.12), Vector3(x + dx, 0.45, z + dz), wood)
	_box(Vector3(0.5, 0.25, 0.3), Vector3(x - 0.6, 1.08, z), iron)          # anvil
	_box(Vector3(0.7, 0.12, 0.22), Vector3(x - 0.6, 1.25, z), iron)
	_box(Vector3(0.08, 0.06, 0.4), Vector3(x + 0.4, 1.0, z - 0.1), iron)    # hammer
	_box(Vector3(0.1, 0.1, 0.12), Vector3(x + 0.4, 1.0, z + 0.12), wood)
	_box(Vector3(0.35, 0.2, 0.25), Vector3(x + 0.8, 1.06, z + 0.1), _mat(Color("#c88a4a")))  # ore pile
	var l := OmniLight3D.new(); l.light_color = Color("#ffb060"); l.light_energy = 0.7; l.omni_range = 4.0; l.position = Vector3(x, 2.0, z); add_child(l)
	Signs.tag(self, "Crafting Table", Vector3(x, 1.7, z), Color("#e8c070"))
	for dx in [-1, 0, 1]: g.dun.map[int(z) * N + int(x) + dx] = 1
	stations.append({"key": "craft", "n": "Crafting Table", "x": x, "z": z - 1.0, "node": null})


## the Wand Shop's magic anvil, humming softly with a violet glow
func _anvil(x: float, z: float, spot := Vector2.INF, room_r = null) -> void:
	if spot == Vector2.INF: spot = Vector2(x, z - 0.2)
	var am := PropKit.make("anvil_magic", Color("#b05cff"))   # our own model (scripts/prop_kit.gd)
	if am != null:
		am.position = Vector3(x, 0.0, z); add_child(am)
		var orb := MeshInstance3D.new(); var osm := SphereMesh.new(); osm.radius = 0.09; osm.height = 0.18; orb.mesh = osm
		var om := StandardMaterial3D.new(); om.albedo_color = Color("#c890ff"); om.emission_enabled = true; om.emission = Color("#b05cff"); om.emission_energy_multiplier = 2.5
		orb.material_override = om; orb.position = Vector3(x, 1.05, z); add_child(orb)   # a mote of magic hanging over the face
		var l2 := OmniLight3D.new(); l2.light_color = Color("#b05cff"); l2.light_energy = 0.9; l2.omni_range = 3.5; l2.position = Vector3(x, 1.2, z); add_child(l2)
		g.dun.map[int(z) * N + int(x)] = 1
		stations.append({"key": "manvil", "n": "Magic Anvil", "x": spot.x, "z": spot.y, "node": orb, "room": room_r})
		if room_r == null: stations[-1].erase("room")
		return
	var m := StandardMaterial3D.new(); m.albedo_color = Color("#3a3448"); m.emission_enabled = true; m.emission = Color("#2a1a4a")
	_box(Vector3(0.4, 0.5, 0.3), Vector3(x, 0.25, z), m)
	_box(Vector3(0.9, 0.25, 0.45), Vector3(x, 0.62, z), m)
	var gl := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.16; sm.height = 0.32; gl.mesh = sm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color("#c890ff"); gm.emission_enabled = true; gm.emission = Color("#b05cff"); gm.emission_energy_multiplier = 2.5
	gl.material_override = gm; gl.position = Vector3(x, 0.95, z); add_child(gl)
	var l := OmniLight3D.new(); l.light_color = Color("#b05cff"); l.light_energy = 0.9; l.omni_range = 3.5; l.position = Vector3(x, 1.2, z); add_child(l)
	Signs.tag(self, "Magic Anvil", Vector3(x, 1.5, z), Color("#c890ff"))
	g.dun.map[int(z) * N + int(x)] = 1
	stations.append({"key": "manvil", "n": "Magic Anvil", "x": spot.x, "z": spot.y, "node": gl, "room": room_r})
	if room_r == null: stations[-1].erase("room")


## Master Brandt, the old smith, beside the forge: his apprenticeship
func _brandt(x: float, z: float, spot: Vector2, room_r: Rect2) -> void:
	var b := Folk.make("merchant", "#3a2a1a", "#d8b080", 1.08, 77, "master_brandt")
	b.position = Vector3(x, 0.06, z); b.player_ref = g.player
	b.activity = "work"; b.work_hint = "wsmith"
	add_child(b)
	Signs.tag(self, "Master Brandt", Vector3(x, 2.2 * Folk.folk_k(), z), Color("#ffb060"))
	stations.append({"key": "brandt", "n": "Master Brandt (apprenticeship)", "x": spot.x, "z": spot.y, "node": b, "room": room_r})


## an open market stall with an awning, for a keeper without a house
func _stall(s: Dictionary) -> void:
	var post := _surf("wood", Color.WHITE, 0.6)
	for dx in [-1.0, 1.0]:
		for dz in [-0.9, 0.6]: _box(Vector3(0.12, 2.4, 0.12), Vector3(s.x + dx, 1.2, s.z + dz), post)
	_box(Vector3(2.3, 0.08, 1.8), Vector3(s.x, 2.45, s.z - 0.15), _surf("roof", Color(s.roof), 0.45))
	for i in 4: _box(Vector3(0.5, 0.25, 0.04), Vector3(s.x - 0.85 + i * 0.57, 2.3, s.z - 1.06), _mat(Color(s.c) if i % 2 == 0 else Color("#f0e8d8")))
	# the stall's name on a board under the awning's front edge, on the counter side
	var front: float = (s.z + 0.78) if s.z < 20 else (s.z - 1.08)
	Signs.board(self, s.n, Vector3(s.x, 2.18, front), 0.0, Color(s.c).lerp(Color("#f0d08a"), 0.35), 2.1, 0.34)
	var node := _keeper(s)
	stations.append({"key": s.key, "n": s.n, "x": s.x, "z": s.z, "node": node})


func _vault() -> void:
	g.add_vault(vault_at.x, vault_at.y, -PI / 2.0)   # against the curtain wall, its door to the plaza


func _well(x: float, z: float) -> void:
	var stone := _mat(Color("#8a8478"), Tex.wall(), true)
	var ring := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.6; cm.bottom_radius = 0.6; cm.height = 0.8   # fits its one solid tile (task 43)
	ring.mesh = cm; ring.material_override = stone; ring.position = Vector3(x, 0.4, z); add_child(ring)
	var water := MeshInstance3D.new(); var wc := CylinderMesh.new(); wc.top_radius = 0.48; wc.bottom_radius = 0.48; wc.height = 0.05
	water.mesh = wc; var pw := WorldArt.pool(Color("#2a5a8a")); water.material_override = pw if pw != null else _mat(Color("#2a5a8a")); water.position = Vector3(x, 0.8, z); add_child(water)   # brim-full: the ring is a solid drum, so lower water was buried in it
	g.dun.map[int(z) * N + int(x)] = 1


func tick(dt: float) -> void:
	if inside == "": _gate_tick(dt)
	_doors_tick(dt)
	var was := room
	room = room_at(g.player.x, g.player.z) if inside == "" else inside
	if room == "lemon" and was != "lemon" and g.lemon != null: g.lemon.first_visit()   # the shop's story, the first time in
	for s in stations:
		if is_instance_valid(s.node) and s.node is Folk and not s.node.still:
			# keepers turn to watch you: the head first, the body only once you're well to one side. Only people turn:
			# the eleven marks, the shrine, the magic anvil and every other thing registered as a station stay put
			var np: Vector3 = s.node.position
			s.node.watch(atan2(g.player.x - np.x, g.player.z - np.z), dt)


## the keep's great doors swing open as you come up to them (you walk straight on into the Great Hall), and the Old Kings'
## Hall's doors in the north wall take you into that hall as you walk through them, and out again: no key to press
func _doors_tick(dt: float) -> void:
	if doors.is_empty(): return
	var p = g.player
	if not door_armed and DoorKit.clear_of(doors, p.x, p.z): door_armed = true
	var hit: Dictionary = DoorKit.tick(doors, p.x, p.z, dt, door_armed)
	for d in doors:
		if d.k == "castle": castle_open = d.open
	if hit.is_empty() or not hit.k in ["kings", "exit"]: return   # the keep is a real building: its doors only open
	var k: String = hit.k
	if k == "exit": go_out(); return
	go_inside(k)
	g.say("You go into " + str(Aldmoor.DOORS[k].n) + ".", Color("#e8dcc0"))


## the station you're standing at, if any
func near_station():
	var p = g.player
	var f := Vector2(-sin(p.yaw), -cos(p.yaw))
	var best = null; var bs := INF
	for s in stations:
		if not WorkRooms.inside(s, p.x, p.z): continue   # a keeper indoors serves you inside their shop
		var d := Vector2(s.x - p.x, s.z - p.z).length()
		if d >= 2.2: continue
		# within reach, the one you look at wins (P1#13: at Brandt, G offered Hagen beside him; at Orsolya, the magic anvil)
		var at := Vector2(s.x, s.z)
		var nd = s.get("node")
		if nd is Node3D and is_instance_valid(nd) and (nd as Node3D).is_inside_tree(): at = Vector2((nd as Node3D).global_position.x, (nd as Node3D).global_position.z)
		var v := at - Vector2(p.x, p.z)
		var a := 0.5 if v.length() < 0.3 else f.dot(v.normalized())   # standing on a thing's own spot: neither ahead nor behind
		var sc := 0.1 * d - a
		if sc < bs: bs = sc; best = s
	return best


## step through the Old Kings' Hall's doors: the one separate hall (Vast.build_hall), built on a grid of its own
func go_inside(kind: String) -> void:
	if kind != "kings": return   # every other building is a real building in the streets: you walk in
	for c in get_children(): c.queue_free()
	Interiors.drop(OWNER)
	if g.people: g.people.list = []; g.people.shrine_node = null
	stations = []; rooms = []; homes = {}
	doors = []; castle_doors = []; gate_doors = []
	g.dun.clear_geometry()
	inside = kind; room = kind
	door_armed = false   # you have just come through its door: step away before walking back out
	Aldmoor.build_inside(self, kind)
	Sfx.play("stairs")


## back out of the Old Kings' Hall into the streets, in front of its doors, on free ground and facing away from them
func go_out() -> void:
	var k := inside
	if k == "": return
	build_town()
	door_armed = false
	if Aldmoor.DOORS.has(k):
		var D: Dictionary = Aldmoor.DOORS[k]
		var back: Vector2 = D.get("back", Vector2(0, 1.2))
		g.player.yaw = float(D.get("pyaw", PI)); g.player.pitch = 0.0
		stand_free(Vector2(D.x, D.z), back)
	Sfx.play("stairs")


## put you in the Great Hall facing its doors (a new game begins here: Game.first_steps)
func stand_in_keep() -> void:
	var s: Vector2 = AldmoorMap.SPOT.start
	g.player.x = s.x; g.player.z = s.y; g.player.yaw = PI; g.player.pitch = 0.0
	if g.dun.collide(s.x, s.y, EXIT_R): g.dun.free_spot(g.player, EXIT_R, false, 6.0)


## put you beside your bed (you wake at home)
func stand_at_bed() -> void:
	var st: Array = stations.filter(func(s): return s.key == "hbed")
	if st.is_empty(): return
	g.player.x = float(st[0].x); g.player.z = float(st[0].z); g.player.pitch = 0.0
	if g.dun.collide(g.player.x, g.player.z, EXIT_R): g.dun.free_spot(g.player, EXIT_R, false, 4.0)


## how bright it is outside, 0..1 (what you see at the far end of a way out)
func _daylight() -> float:
	if g.sky == null: return 1.0
	var t: float = g.sky.tod
	return clampf(minf(t - 0.02, 0.5 - t) / 0.06, 0.0, 1.0)   # tod 0.02..0.5 is the day (Aldmoor.sleep); dusk and dawn fade


## the West Gate's doors swing open as you come up to them, and walking on through takes you out: no key to press
func _gate_tick(dt: float) -> void:
	if gate_doors.is_empty() or not is_instance_valid(gate_doors[0]): return
	var d := Vector2(g.player.x - gate_at.x, g.player.z - gate_at.y).length()
	var may: bool = g.deep.gates_open()
	if may and d < 40.0: g.wild.warm(Vector2(g.wild.gate.x - 3.0, g.wild.gate.y))
	if d < 3.0 and not may and not gate_warned:
		gate_warned = true; g.say("The gates of Aldmoor stay shut. The King will open them once you have cleared Floor %d." % Deep.GATE, Color("#ffcf6a"))
	if d > 4.5: gate_warned = false
	var want := 1.0 if (d < 4.5 and may) else 0.0
	gate_open = move_toward(gate_open, want, dt * (1.8 if want > gate_open else 1.2))
	var e := gate_open * gate_open * (3.0 - 2.0 * gate_open)
	for i in gate_doors.size():
		if is_instance_valid(gate_doors[i]): gate_doors[i].rotation.y = (1.0 if i == 0 else -1.0) * e * 1.5
	if may and gate_open > 0.7 and g.player.x < gate_at.x - 0.55 and absf(g.player.z - gate_at.y) < 1.4:
		gate_open = 0.0; g.enter_wild()


## put you at `at + back` if that is free ground; else step further out along `back`, and failing that on the nearest
## free spot. Nothing may ever leave you standing inside a wall or a building (owner: "im glitched in buildings").
func stand_free(at: Vector2, back: Vector2) -> void:
	var p = g.player
	var dir := back.normalized() if back.length() > 0.01 else Vector2(0, -1)
	var d0 := back.length()
	for i in 12:
		var q := at + dir * (d0 + i * 0.5)
		if not g.dun.collide(q.x, q.y, EXIT_R): p.x = q.x; p.z = q.y; return
	p.x = at.x + back.x; p.z = at.y + back.y
	g.dun.free_spot(p, EXIT_R, false, 8.0)


## the Treasury's coin piles beside its keeper: the more you keep in the bank, the higher they stack (refreshPile)
func coin_pile() -> void:
	var old = get_node_or_null("CoinPile")
	if old: remove_child(old); old.queue_free()
	var B: int = int(g.prog.get("bank", 0)) if g.prog is Dictionary else 0
	var total := mini(900, floori(sqrt(float(B)) * 2.4))
	var G := Node3D.new(); G.name = "CoinPile"; add_child(G)
	var plat := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(2.4, 0.12, 1.5); plat.mesh = bm
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color("#5a3a22"); plat.material_override = wm
	bm.size = Vector3(PILE_E.x * 2.0 + 0.2, 0.12, PILE_E.y * 2.0 + 0.2)
	plat.position = Vector3(pile_c.x, 0.06, pile_c.y); G.add_child(plat)
	if total < 1: return
	var cm := CylinderMesh.new(); cm.top_radius = 0.1; cm.bottom_radius = 0.1; cm.height = 0.032; cm.radial_segments = 14
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#f0c850"); mat.metallic = 0.7; mat.roughness = 0.35
	mat.emission_enabled = true; mat.emission = Color("#3a2600")
	cm.material = mat
	var rng := RandomNumberGenerator.new(); rng.seed = 97
	var spots: Array = []
	var x := pile_c.x - PILE_E.x
	while x < pile_c.x + PILE_E.x:
		var z := pile_c.y - PILE_E.y
		while z < pile_c.y + PILE_E.y:
			spots.append([x + rng.randf_range(-0.04, 0.04), z + rng.randf_range(-0.04, 0.04), absf(x - pile_c.x) + absf(z - pile_c.y) * 0.6 + rng.randf() * 0.5])
			z += 0.21
		x += 0.21
	spots.sort_custom(func(a, b): return a[2] < b[2])
	var nst := clampi(ceili(total / 10.0), 1, spots.size())
	var hts: Array = []; var left := total
	for i in nst:
		var h := clampi(roundi(float(total) / nst * (0.4 + rng.randf() * 1.2)), 1, maxi(1, left)); hts.append(h); left -= h
		if left <= 0: break
	var i2 := 0
	while left > 0: hts[i2 % hts.size()] += 1; left -= 1; i2 += 1
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = cm; mm.instance_count = total
	var k := 0
	for si in hts.size():
		for c in int(hts[si]):
			if k >= total: break
			var b := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.03, 0.03))
			mm.set_instance_transform(k, Transform3D(b, Vector3(spots[si][0], 0.13 + c * 0.032, spots[si][1]))); k += 1
	mm.instance_count = k
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; G.add_child(mi)
