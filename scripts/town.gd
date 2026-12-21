class_name Town
extends Node3D
## Aldmoor, the kingdom you start in (a compact version of the JS game's Aldmoor and Castle Aldmoor):
## a walled plaza under the sky with the merchant, enchanter, gambler, the Royal
## Treasury, the Vault, the Hall of Trophies, and the stair-keep that leads down into the Forgeborn Depths.
## The town uses the dungeon's tile grid for walking and the minimap; its look is built here.

const N := 40
# every station: what it is, where its keeper stands, and the house behind it
const STATIONS := [
	{"key": "shop", "n": "Merchant", "x": 10.5, "z": 13.0, "house": [7, 7, 7, 5], "c": "#c9a24a", "roof": "#8a3a22", "folk": ["#6a4a2a", "#e8c89a"]},
	{"key": "enchant", "n": "Enchanter", "x": 20.5, "z": 13.0, "house": [17, 7, 7, 5], "c": "#c46bff", "roof": "#4a3a6a", "folk": ["#4a2a6a", "#d8c0f0"]},
	{"key": "gamble", "n": "Gambler", "x": 30.5, "z": 13.0, "house": [27, 7, 7, 5], "c": "#f6cf4e", "roof": "#2a5a3a", "folk": ["#2a4a2a", "#f0e0a0"]},
	{"key": "bank", "n": "Royal Treasury", "x": 10.5, "z": 27.0, "house": [7, 28, 7, 5], "c": "#f6cf4e", "roof": "#3a3a5a", "folk": ["#3a3a6a", "#f6cf4e"]},
	{"key": "trophies", "n": "Hall of Trophies", "x": 20.5, "z": 27.0, "house": [17, 28, 7, 5], "c": "#ffb347", "roof": "#5a2a2a", "folk": ["#5a2a2a", "#e0c0a0"]},
	{"key": "stairs", "n": "Stair-Keep: the Depths", "x": 30.5, "z": 27.0, "house": [27, 28, 7, 5], "c": "#9fd8ff", "roof": "#2a2a30", "folk": ["#3a3d45", "#b8bcc4"]},
]
## what each house's room holds (WorkRooms kinds); x, z above are where the keepers used to stand outside
const ROOMK := {"shop": "counter", "enchant": "desk", "gamble": "table", "bank": "bank", "trophies": "counter", "stairs": "stairs"}
## the keepers who had open stalls in the plaza, each in a building of their own now (owner, 21 Dec 2026: "I dont want them
## standing outside"): house [x, z, w, d] on the grid, door side, room kind, keepers' places across the room. The Guild and
## the Armorer stand west of the castle's forecourt (FORECOURT); the Armorer's door faces east, onto it.
const WORKS := [
	{"key": "wsmith", "n": "Weaponsmith (Hagen)", "house": [4, 13, 6, 5], "door": "s", "kind": "smith", "at": [0.5, -1.5], "c": "#ffb060", "roof": "#5a2a1a", "folk": ["#4a3a2a", "#c8a070"]},
	{"key": "stable", "n": "Stablemaster (Wenna)", "house": [4, 22, 6, 5], "door": "n", "kind": "stable", "at": [0.0], "c": "#d8b070", "roof": "#5a3a1a", "folk": ["#5a4a2a", "#e0c890"]},
	{"key": "wshop", "n": "Wand Shop (Orsolya)", "house": [11, 21, 5, 5], "door": "n", "kind": "wand", "at": [0.0], "c": "#c890ff", "roof": "#3a2a5a", "folk": ["#3a2a5a", "#e0d0f8"]},
	{"key": "guild", "n": "Adventurers' Guild", "house": [14, 13, 5, 5], "door": "s", "kind": "desk", "at": [0.0], "c": "#7ac0ff", "roof": "#2a3a5a", "folk": ["#2a4a6a", "#e0c070"]},
	{"key": "armorer", "n": "Armorer (Osric)", "house": [22, 13, 6, 5], "door": "e", "kind": "smith", "at": [0.5], "c": "#9fd0ff", "roof": "#2a3a4a", "folk": ["#3a4048", "#b8c0c8"]},
	{"key": "cart", "n": "Royal Cartographer", "house": [22, 3, 6, 4], "door": "s", "kind": "maps", "at": [-1.0], "foot_h": 0.36, "c": "#e8dcc0", "roof": "#3a4a6a", "folk": ["#3a4a6a", "#e8dcc0"]},
]
## the castle's forecourt (owner, 21 Dec 2026: "make the castle area bigger because I walked out and im glitched in
## buildings"): tiles x 28..36, z 12..18 in front of the castle doors are kept clear of buildings; only its two braziers
## stand in it, either side of the way out. --townexitstest holds this.
const FORECOURT := Rect2i(28, 12, 9, 7)
const BRAZIERS := [Vector2(33.5, 12.5), Vector2(33.5, 16.5)]
const WALL_H := 7.0
const EXIT_R := 0.32   # room to stand when you come out of a door: a little more than your own width
## the Treasury's coin piles, on the floor behind its counter (centre, half size)
const PILE_C := Vector2(12.0, 31.35)
const PILE_E := Vector2(0.72, 0.36)

var g
var stations: Array = []       # {key, n, x, z, node}
var grace := Vector2(20.5, 20.5)
var vault_at := Vector2(34.5, 20.5)
var gate_at := Vector2(4.0, 20.5)
var gate_doors: Array = []   # the gatehouse's two door leaves (none when the model is missing)
var gate_open := 0.0
var gate_warned := false
var castle_doors: Array = []   # the castle entrance's two door leaves
var castle_open := 0.0
var doors: Array = []          # every door you walk through here (DoorKit.door records): the leaves open as you come up
var door_armed := true         # walking through one needs you to have stepped away first (so arriving doesn't send you back)
var inside := ""                 # "" in the streets; "castle", "hall" or "house" inside a building (scripts/aldmoor.gd)


## lay out the town on the shared grid, build it, and put you at the gate
func build_town() -> void:
	for c in get_children(): c.queue_free()
	stations = []
	doors = []; castle_doors = []; gate_doors = []
	inside = ""
	var dun = g.dun
	dun.clear_geometry()
	var walls: Array = []
	for s in STATIONS + WORKS:   # open houses: their walls are solid, the room inside is not
		var h: Array = s.house
		walls.append_array(HouseKit.open_cells(h[0], h[1], h[2], h[3], _door_of(s)).wall)
	# the castle wall along the east side holds the Vault; a well and benches in the plaza
	for j in range(3, 37): walls.append(Vector2i(37, j))
	dun.custom(N, Rect2i(3, 3, 34, 34), walls, Vector2i(-5, -5))
	dun.WH = 3.0
	dun.seen.fill(1)
	# open sky, warm daylight
	g.env.fog_depth_begin = 18.0; g.env.fog_depth_end = 60.0
	g.sky.enable(true)
	_ground()
	for s in STATIONS: _house(s)
	_castle_wall()
	_forecourt()
	ArchKit.aldmoor(self, N)   # corner towers and wall mouldings (architecture pass)
	coin_pile()
	if g.world2: g.world2.animals_spawn()   # hens, cats, dogs and the rest (Part 49)
	# the Site of Grace was taken out (owner, 20 Dec 2026): the Level Up page opens from the inventory (E)
	_vault()
	_well(20.5, 33.5)
	_craft_table(11.5, 17.5)   # north of the gate road, so the way to the West Gate is clear; on its row of solid tiles
	_west_gate()
	_king(27.5, 20.5)
	# the keepers who had stalls work indoors now, each in a house of their own: the Weaponsmith (with Master Brandt at
	# his forge) north of the gate road, the Stablemaster south of it by the West Gate, Orsolya's Wand Shop with its magic
	# anvil, the Guild office and the Armorer along the plaza, Ilsabet's map room in Market Row
	for w in WORKS: _work(w)
	# the Material Trader keeps a stall up in Market Row by the north wall, off the plaza (owner, 20 Dec 2026)
	_stall({"key": "mtrade", "n": "Material Trader", "x": 30.5, "z": 4.9, "c": "#c8a040", "roof": "#6a5a2a", "folk": ["#5a4a2a", "#d8c89a"]})
	Aldmoor.dress(self)   # the districts: market stalls, lamp posts, training dummies
	for k in Aldmoor.DOORS:
		if k != "house" or int(Aldmoor.rh(g).tier) > 0: Aldmoor.door(self, k)
		else: Aldmoor.plug(self, k)   # no house yet: its doorway in the wall is walled up
	stations.append({"key": "housing", "n": "Royal Housing Office", "x": 6.5, "z": 34.2, "node": null})
	_box(Vector3(1.4, 1.0, 0.6), Vector3(6.5, 0.5, 35.2), _surf("wood", Color("#a07a50"), 0.6))
	g.dun.map[35 * N + 6] = 1
	g.div.town_marks(self)   # the eleven marks by Lefisha's shrine (Part 41)
	g.vast.town_npcs(self)   # Old Brannoch and Pilgrim Ysolde remember the Vast (Part 39)
	g.people.spawn()   # the townsfolk and Lefisha's shrine
	g.player.x = 20.5; g.player.z = 24.5; g.player.yaw = 0.0; g.player.pitch = 0.0


func clear_town() -> void:
	for c in get_children(): c.queue_free()
	inside = ""; gate_doors = []; castle_doors = []; doors = []
	if g and g.people: g.people.list = []; g.people.shrine_node = null
	stations = []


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


## cobbles in the plaza, grass around it
func _ground() -> void:
	var cob := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for y in 16:
		for x in 16:
			var edge := (x % 8 == 0) or (y % 8 == 0 and (x / 8 + y / 8) % 2 == 0) or (y % 8 == 4 and (x / 8 + y / 8) % 2 == 1 and x % 8 == 4)
			var v := rng.randf_range(0.82, 1.08)
			cob.set_pixel(x, y, Color("#3a342c") if edge else Color(0.42 * v, 0.40 * v, 0.36 * v))
	var gm := _surf("plaza", Color.WHITE, 0.35)
	# one ground, laid round the Stair-Keep's stairwell (a real hole: the steps go down through it)
	for q: Rect2 in HouseKit.rect_minus(Rect2(0, 0, N, N), stair_hole()):
		var pm := PlaneMesh.new(); pm.size = q.size
		var mi := MeshInstance3D.new(); mi.mesh = pm; mi.material_override = gm; mi.position = Vector3(q.position.x + q.size.x / 2.0, 0, q.position.y + q.size.y / 2.0); add_child(mi)
	# the town wall all around: four runs that meet at the corners without overlapping, each with its doorways cut out
	# (the castle's doors in the east wall, the halls' and your house's in the north and south, the West Gate's passage)
	var wm := _mat(Color("#b0a898"), Tex.wall(), true)
	var cuts := {"n": [], "s": [], "e": [], "w": []}
	for k in Aldmoor.DOORW:
		var D: Dictionary = Aldmoor.DOORS[k]; var S: Array = Aldmoor.DOORW[k]
		var side: String = Aldmoor.wall_of(k)
		cuts[side].append([D.face.x if side in ["n", "s"] else D.face.z, float(S[0]) + DoorKit.LINE * 2.0, float(S[1]) + DoorKit.LINE])
	# the West Gate: the wall is cut high inside the gatehouse's own arch block (x 1.8..3), and only as high as the gate
	# passage behind it (so nothing but the passage shows through the arch)
	var gate: bool = ResourceLoader.exists(PropKit.DIR + "gatehouse.glb")
	DoorKit.wall_run(self, true, 0.0, N, 0.0, 3.0, WALL_H, cuts.n, wm)
	DoorKit.wall_run(self, true, 0.0, N, N - 3.0, N, WALL_H, cuts.s, wm)
	DoorKit.wall_run(self, false, 3.0, N - 3.0, 0.0, 1.8, WALL_H, cuts.w + ([[20.0, 3.0 + DoorKit.LINE * 2.0, 3.0 + DoorKit.LINE]] if gate else []), wm)
	DoorKit.wall_run(self, false, 3.0, N - 3.0, 1.8, 3.0, WALL_H, cuts.w + ([[20.0, 3.2, 4.6]] if gate else []), wm)
	DoorKit.wall_run(self, false, 3.0, N - 3.0, N - 3.0, N, WALL_H, cuts.e, wm)
	# crenellations (the corner at 0, 0 is on both lists: once is enough)
	for k in range(0, N, 2):
		var L: Array = [Vector3(k + 0.5, WALL_H + 0.25, 0.5), Vector3(k + 0.5, WALL_H + 0.25, N - 0.5), Vector3(N - 0.5, WALL_H + 0.25, k + 0.5)]
		if k > 0: L.append(Vector3(0.5, WALL_H + 0.25, k + 0.5))
		for pos: Vector3 in L: _box(Vector3(0.9, 0.5, 0.9), pos, wm)


## the Stair-Keep's stairwell on the ground (WorkRooms builds the steps in it): the ground and the room's floor are cut here
static func stair_hole() -> Rect2:
	for s in STATIONS:
		if ROOMK.get(s.key, "") != "stairs": continue
		var h: Array = s.house
		return WorkRooms.stair_hole(WorkRooms.plan(h[0], h[1], h[2], h[3], _door_of(s)), [0.0])
	return Rect2()


## which way a shop's door faces: houses north of the plaza open south onto it, the rest as given
static func _door_of(s: Dictionary) -> String:
	if s.has("door"): return s.door
	return "s" if s.house[1] < 20 else "n"


## a shop you walk into (WorkRooms): its name on a board over the door, the keeper at their counter inside
func _house(s: Dictionary) -> void:
	var h: Array = s.house
	# its roof says what it is (clay for trade, slate for the keep's and the guild's, violet for the arcane)
	var R := WorkRooms.build(self, h[0], h[1], h[2], h[3], 0.0, {"h": 3.0, "door": _door_of(s), "roof": Color(s.roof), "lamp": true, "sign": s.n,
		"sc": Color(s.c).lerp(Color("#f0d08a"), 0.35), "kind": ROOMK.get(s.key, "counter"), "below": true})
	for c in R.solid: g.dun.map[c.y * N + c.x] = 1
	if s.key == "bank":   # the coin piles behind the counter are solid too
		for c in [Vector2i(11, 31), Vector2i(12, 31)]: g.dun.map[c.y * N + c.x] = 1
	var k: Vector3 = R.keepers[0]
	var node := _keeper({"key": s.key, "x": k.x, "z": k.z, "folk": s.folk}, false)
	node.rotation.y = R.face
	stations.append({"key": s.key, "n": s.n, "x": R.spots[0].x, "z": R.spots[0].y, "node": node, "room": R.room})


## one of the stall keepers' new houses (WORKS)
func _work(s: Dictionary) -> void:
	var h: Array = s.house
	var R := WorkRooms.build(self, h[0], h[1], h[2], h[3], 0.0, {"h": 3.0, "door": s.door, "roof": Color(s.roof), "lamp": true, "sign": s.n,
		"sc": Color(s.c).lerp(Color("#f0d08a"), 0.35), "kind": "counter" if s.kind == "wand" else s.kind, "keepers": s.at, "foot_h": float(s.get("foot_h", 0.45))})
	for c in R.solid: g.dun.map[c.y * N + c.x] = 1
	var k: Vector3 = R.keepers[0]
	var sp: Vector2 = R.spots[0]
	match s.key:
		"cart":   # Ilsabet Marrow, the royal cartographer, at her map table (Part 38)
			var il := Folk.make("robe", "#3a4a6a", "#e8dcc0", 1.0, 3313, "cartographer"); il.position = k; il.player_ref = g.player
			il.rotation.y = R.face; add_child(il)
			stations.append({"key": "cart", "n": "Ilsabet Marrow, the royal cartographer", "x": sp.x, "z": sp.y, "node": il, "room": R.room})
			return
	var node := _keeper({"key": s.key, "x": k.x, "z": k.z, "folk": s.folk}, false)
	node.rotation.y = R.face
	stations.append({"key": s.key, "n": s.n, "x": sp.x, "z": sp.y, "node": node, "room": R.room})
	match s.key:
		"wsmith":   # Master Brandt, the old smith, at the forge beside him: his apprenticeship
			var bk: Vector3 = R.keepers[1]
			_brandt(bk.x, bk.z, R.spots[1], R.room)
		"wshop":   # the magic anvil on the counter row, beside Orsolya
			var P: Dictionary = R.plan
			var aq := WorkRooms.pos(P, -1.0, 1.0)
			g.dun.map[floori(aq.y) * N + floori(aq.x)] = 1
			var asp := WorkRooms.pos(P, -1.0, 0.0)
			_anvil(aq.x, aq.y, asp, R.room)


## the person at the counter: a puffed townsperson in the station's colours
func _keeper(s: Dictionary, counter := true) -> Node3D:
	var kinds := {"shop": "merchant", "enchant": "robe", "gamble": "villager", "bank": "knight", "stairs": "guard", "trophies": "knight", "king": "noble", "mtrade": "merchant", "guild": "knight"}
	# each keeper's own look (data/looks.json); ":m"/":f" keeps the keeper's sex where the pack's look has the other
	var looks := {"shop": "shopkeeper", "enchant": "enchanter", "gamble": "gambler", "bank": "banker", "trophies": "veteran_m", "stairs": "gate_guard", "king": "king_aldmoor",
		"mtrade": "material_trader", "guild": "guild_master", "wshop": "wand_maker:f", "wsmith": "weaponsmith", "armorer": "armorer:m", "stable": "stablemaster:f"}
	var root := Folk.make(kinds.get(s.key, "villager"), s.folk[0], s.folk[1], 1.05, hash(s.key), looks.get(s.key, ""))
	root.position = Vector3(s.x, 0.0, s.z); root.player_ref = g.player
	root.activity = "work"; root.work_hint = str(s.key)   # busy at the counter with their trade (folk_anims.json work)
	add_child(root)
	if not counter: return root   # a shop's room has its own counter (WorkRooms)
	# a counter in front, solid to walk into
	var cz: float = s.z + (0.8 if s.z < 20 else -0.8)
	_box(Vector3(1.6, 0.9, 0.5), Vector3(s.x, 0.45, cz), _surf("wood", Color.WHITE, 0.6))
	for dx in [-1, 0, 1]: g.dun.map[int(cz) * N + int(s.x) + dx] = 1
	return root


## King Aldric on a dais in the plaza: the kingdoms, your pledge, royal tasks and the realm's affairs
func _king(x: float, z: float) -> void:
	_box(Vector3(3.0, 0.3, 2.2), Vector3(x, 0.15, z), _mat(Color("#a8a090"), Tex.wall(), true))
	_box(Vector3(1.4, 2.4, 0.2), Vector3(x, 1.5, z + 0.9), _mat(Color("#6e1616")))
	var node := _keeper({"key": "king", "x": x, "z": z, "folk": ["#6e1616", "#f6cf4e"]})
	node.position.y = 0.3
	Signs.tag(self, "King Aldric", Vector3(x, 0.3 + 2.35 * Folk.folk_k(), z))   # over his head on the dais
	stations.append({"key": "king", "n": "King Aldric", "x": x, "z": z - 1.6, "node": node})


## the west wall and its gate out into the wild lands
func _west_gate() -> void:
	var wm := _mat(Color("#a8a090"), Tex.wall(), true)
	stations.append({"key": "gate", "n": "West Gate: the Wild Lands", "x": gate_at.x, "z": gate_at.y, "node": null})
	# our own gatehouse (props_v2.py): two towers, an arch and double doors that open as you walk up (owner, 20 Dec 2026)
	var gh: Node3D = PropKit.make("gatehouse", Color("#ffb060"))
	if gh != null:
		gh.position = Vector3(2.5, 0, 20.0); add_child(gh)
		for zz in [16, 17, 22, 23]: g.dun.map[zz * N + 3] = 1   # its towers stand out past the wall into the plaza's first column (task 43)
		gate_doors = [gh.find_child("door_l", true, false), gh.find_child("door_r", true, false)]
		gate_open = 0.0; gate_warned = false
		# the way through the wall behind its doors: a gate passage, daylight at the far end (never a wall face)
		DoorKit.passage(self, Vector3(1.8, 0, 20.0), -PI / 2.0, 3.0, 3.0, 1.6, {"day": true, "tod": _daylight()})
		for zz in [18.25, 21.75]:
			var l2 := OmniLight3D.new(); l2.light_color = Color("#ffb060"); l2.light_energy = 0.9; l2.omni_range = 5.0; l2.position = Vector3(3.9, 3.4, zz); add_child(l2)
		# the plaque over the arch says where the road goes, carved in, not floating
		var pl := Label3D.new(); pl.text = "THE WILD LANDS"; pl.font = UIFont.title(); pl.modulate = Color("#e8c878"); pl.outline_size = 4
		pl.outline_modulate = Color("#1a1008"); pl.font_size = 64; pl.pixel_size = 0.0042; pl.double_sided = false
		pl.position = Vector3(2.5 + 0.81, 5.55, 20.0); pl.rotation.y = PI / 2.0; add_child(pl)
		return
	_box(Vector3(0.2, 7.0, 3.0), Vector3(3.1, 3.5, 20.0), wm)   # no gatehouse model: the old flat gate, proud of the wall
	var door := _surf("door", Color.WHITE, 0.26)
	_box(Vector3(0.1, 3.8, 1.5), Vector3(3.25, 1.9, 19.25), door)
	_box(Vector3(0.1, 3.8, 1.5), Vector3(3.25, 1.9, 20.75), door)
	_box(Vector3(0.06, 0.12, 2.9), Vector3(3.33, 2.6, 20.0), _mat(Color("#2a2a30")))
	for z in [18.0, 22.0]:
		var l := OmniLight3D.new(); l.light_color = Color("#ffc070"); l.light_energy = 0.7; l.omni_range = 4.0; l.position = Vector3(3.2, 3.0, z); add_child(l)
	Signs.board(self, "West Gate: the Wild Lands", Vector3(3.3, 4.3, 20.0), PI / 2.0, Color("#c9e4a0"), 2.6, 0.4)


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
func _anvil(x: float, z: float, spot := Vector2.INF, room = null) -> void:
	if spot == Vector2.INF: spot = Vector2(x, z - 0.2)
	var am := PropKit.make("anvil_magic", Color("#b05cff"))   # our own model (scripts/prop_kit.gd)
	if am != null:
		am.position = Vector3(x, 0.0, z); add_child(am)
		var orb := MeshInstance3D.new(); var osm := SphereMesh.new(); osm.radius = 0.09; osm.height = 0.18; orb.mesh = osm
		var om := StandardMaterial3D.new(); om.albedo_color = Color("#c890ff"); om.emission_enabled = true; om.emission = Color("#b05cff"); om.emission_energy_multiplier = 2.5
		orb.material_override = om; orb.position = Vector3(x, 1.05, z); add_child(orb)   # a mote of magic hanging over the face
		var l2 := OmniLight3D.new(); l2.light_color = Color("#b05cff"); l2.light_energy = 0.9; l2.omni_range = 3.5; l2.position = Vector3(x, 1.2, z); add_child(l2)
		g.dun.map[int(z) * N + int(x)] = 1
		stations.append({"key": "manvil", "n": "Magic Anvil", "x": spot.x, "z": spot.y, "node": orb, "room": room})
		if room == null: stations[-1].erase("room")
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
	stations.append({"key": "manvil", "n": "Magic Anvil", "x": spot.x, "z": spot.y, "node": gl, "room": room})
	if room == null: stations[-1].erase("room")


## Master Brandt, the old smith, beside the forge: his apprenticeship
func _brandt(x: float, z: float, spot: Vector2, room: Rect2) -> void:
	var b := Folk.make("merchant", "#3a2a1a", "#d8b080", 1.08, 77, "master_brandt")
	b.position = Vector3(x, 0.0, z); b.player_ref = g.player
	b.activity = "work"; b.work_hint = "wsmith"
	add_child(b)
	Signs.tag(self, "Master Brandt", Vector3(x, 2.2 * Folk.folk_k(), z), Color("#ffb060"))
	stations.append({"key": "brandt", "n": "Master Brandt (apprenticeship)", "x": spot.x, "z": spot.y, "node": b, "room": room})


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


## the castle's side of town: the east wall is the castle's (built with the town wall, its doors cut out of it), hung
## with Aldmoor's banners, two of them either side of the entrance
func _castle_wall() -> void:
	var dz: float = Aldmoor.DOORS.castle.z
	for z in [8.0, dz - 4.4, dz + 4.4, 32.0]:
		banner(self, Vector3(N - 3.0 - 0.06, 3.4, z), -PI / 2.0, Vector2(1.2, 2.4))
	# the castle's own merlons, along the wall's inner edge where the plaza sees them (standing on the wall top)
	var wm := _mat(Color("#a8a090"), Tex.wall(), true)
	for z in range(4, 37, 3): _box(Vector3(0.9, 0.6, 1.2), Vector3(N - 3.0 + 0.45, WALL_H + 0.3, z + 0.5), wm)


## the castle's forecourt: a paved approach from the plaza to the steps, kerbed, with a brazier either side of the way
func _forecourt() -> void:
	var F := FORECOURT
	var x0 := float(F.position.x); var x1 := float(N - 3); var z0 := float(F.position.y); var z1 := float(F.end.y)
	var pave: Material = ArchKit.mat("world/flagstone", Color("#b4bec6"))   # the set is warm: cooled to sit with the grey cobbles
	var kerb: Material = ArchKit.mat("world/town_stone", Color("#e4dccc"))
	var flat := func(mi: MeshInstance3D) -> void: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flat.call(_box(Vector3(x1 - x0, 0.1, z1 - z0), Vector3((x0 + x1) / 2.0, -0.01, (z0 + z1) / 2.0), pave))   # 4 cm proud of the cobbles
	# a low kerb round the three sides away from the castle (6 cm: nothing to trip on)
	for r in [[x0 - 0.22, z0 - 0.22, x1, z0], [x0 - 0.22, z1, x1, z1 + 0.22], [x0 - 0.22, z0, x0, z1]]:
		flat.call(_box(Vector3(r[2] - r[0], 0.12, r[3] - r[1]), Vector3((r[0] + r[2]) / 2.0, 0.0, (r[1] + r[3]) / 2.0), kerb))
	# a landing of darker stone before the steps, between the braziers
	var dz: float = Aldmoor.DOORS.castle.z
	flat.call(_box(Vector3(3.4, 0.1, 3.0), Vector3(x1 - 1.4 - 1.7, 0.0, dz), ArchKit.mat("world/flagstone", Color("#8c969e"))))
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


func _vault() -> void:
	g.add_vault(vault_at.x, vault_at.y, -PI / 2.0)   # its door to the plaza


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
	for s in stations:
		if s.key == "grace" and is_instance_valid(s.node):
			s.node.position.y = 2.0 + sin(g.time * 2.0) * 0.08
		elif is_instance_valid(s.node) and s.node is Folk and not s.node.still:
			# keepers turn to watch you: the head first, the body only once you're well to one side. Only people turn:
			# the eleven marks, the shrine, the magic anvil and every other thing registered as a station stay put
			var np: Vector3 = s.node.position
			s.node.watch(atan2(g.player.x - np.x, g.player.z - np.z), dt)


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


## every door here swings open as you come up to it, and walking on through takes you in (or out): no key to press.
## The castle, the halls, your house and the Gilded Lemon from the street, and the way out of each from inside.
func _doors_tick(dt: float) -> void:
	if doors.is_empty(): return
	var p = g.player
	if not door_armed and DoorKit.clear_of(doors, p.x, p.z): door_armed = true
	var hit: Dictionary = DoorKit.tick(doors, p.x, p.z, dt, door_armed)
	for d in doors:
		if d.k == "castle": castle_open = d.open
	if hit.is_empty(): return
	var k: String = hit.k
	if k == "exit": go_out(); return
	go_inside(k)
	g.say("You go into " + ("your house" if k == "house" else str(Aldmoor.DOORS[k].n)) + ".", Color("#e8dcc0"))


## the station you're standing at, if any
func near_station():
	var best = null; var bd := 2.2
	for s in stations:
		if not WorkRooms.inside(s, g.player.x, g.player.z): continue   # a keeper indoors serves you inside their shop
		var d := Vector2(s.x - g.player.x, s.z - g.player.z).length()
		if d < bd: bd = d; best = s
	return best


## step through a door: the castle's Great Hall, the Adventurers' Hall or your house (rRoom)
func go_inside(kind: String) -> void:
	for c in get_children(): c.queue_free()
	if g.people: g.people.list = []; g.people.shrine_node = null
	stations = []
	doors = []; castle_doors = []; gate_doors = []
	g.dun.clear_geometry()
	inside = kind
	door_armed = false   # you have just come through its door: step away before walking back out
	Aldmoor.build_inside(self, kind)
	Sfx.play("stairs")


## back out into the streets, in front of the door you came in by, on free ground and facing away from it
func go_out() -> void:
	var k := inside
	build_town()
	door_armed = false
	if Aldmoor.DOORS.has(k):
		var D: Dictionary = Aldmoor.DOORS[k]
		var back: Vector2 = D.get("back", Vector2(-1.2, 0) if k == "castle" else (Vector2(0, 1.2) if k == "kings" else Vector2(0, -1.2)))
		g.player.yaw = float(D.get("pyaw", PI / 2.0 if k == "castle" else (PI if k == "kings" else 0.0)))
		g.player.pitch = 0.0
		stand_free(Vector2(D.x, D.z), back)
	Sfx.play("stairs")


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
	plat.position = Vector3(PILE_C.x, 0.06, PILE_C.y); G.add_child(plat)
	if total < 1: return
	var cm := CylinderMesh.new(); cm.top_radius = 0.1; cm.bottom_radius = 0.1; cm.height = 0.032; cm.radial_segments = 14
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#f0c850"); mat.metallic = 0.7; mat.roughness = 0.35
	mat.emission_enabled = true; mat.emission = Color("#3a2600")
	cm.material = mat
	var rng := RandomNumberGenerator.new(); rng.seed = 97
	var spots: Array = []
	var x := PILE_C.x - PILE_E.x
	while x < PILE_C.x + PILE_E.x:
		var z := PILE_C.y - PILE_E.y
		while z < PILE_C.y + PILE_E.y:
			spots.append([x + rng.randf_range(-0.04, 0.04), z + rng.randf_range(-0.04, 0.04), absf(x - PILE_C.x) + absf(z - PILE_C.y) * 0.6 + rng.randf() * 0.5])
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
