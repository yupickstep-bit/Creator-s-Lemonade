class_name HomeKit
extends RefCounted
## The furniture models (tools/art_kit/scripts/home_props.py -> assets/models/props/home_kit.glb): one file, one mesh per
## piece, named for its furniture kind (data/homes.json items), with other looks of the same piece ("bed2", "bed3"), the
## goods on a shelf by trade ("goods_arms") and the things on a table or counter ("top_meal"). `furnish` draws a whole room
## as one merged mesh per material, dressed with the game's own texture sets and tinted by the models' vertex colours, plus
## the fires' animated flames. Used by Interiors.dress (every house), WorkRooms (Aldmoor's shops and works) and
## Aldmoor.dress_house (your house). The Low setting keeps Interiors.parts' plain boxes.

const FILES := ["res://assets/models/props/home_kit.glb", "res://assets/models/props/ruin_kit.glb",   # ruin_props.py: what stands on the ruins' floors (RuinFloor)
	"res://assets/models/props/hall_kit.glb",   # hall_props.py: the three big rooms of Aldmoor (Aldmoor.furnish)
	"res://assets/models/props/stone_kit.glb"]   # stone_props.py: the ruins' inscriptions, puzzle stones, bells and murals (Structs), a camp's fire
## what a slot is made of: [texture set ("" = plain, the vertex colours alone), tint, texture repeats against the set's own size]
const SLOTS := {"wood": ["world/planks", Color(1.3, 1.12, 0.94), 0.5], "dark": ["world/planks", Color(0.8, 0.68, 0.58), 0.5],
	"iron": ["world/iron", Color(0.42, 0.42, 0.44), 1.0], "gold": ["world/gold", Color(0.7, 0.62, 0.45), 1.0],
	"stone": ["lands/frozen_rock", Color(1.25, 1.15, 1.02), 3.0], "marble": ["world/white_marble", Color(1, 1, 1), 1.0], "cloth": ["people/linen", Color(0.85, 0.8, 0.7), 1.0],
	"wool": ["people/linen", Color(1, 1, 1), 0.6], "straw": ["people/burlap", Color(0.85, 0.68, 0.4), 1.0],
	"leather": ["people/leather", Color(0.5, 0.33, 0.22), 1.0], "paint": ["", Color(0.9, 0.9, 0.9), 1.0], "soot": ["", Color(0.03, 0.026, 0.022), 1.0]}
const LIT := {"ember": ["#ff7a2a", "#ff5a10", 2.0], "glow": ["#ffd890", "#ffb850", 2.0], "light": ["#fff1dc", "#ffdcb0", 0.4]}   # what shines: colour, its light, how strong
const WOOLS := [Color("#7a2f26"), Color("#2f4a72"), Color("#3f5c34"), Color("#8a6a2c"), Color("#5a3560"), Color("#6b4a34")]   # blankets, curtains
const LOOKS := 3        # at most this many looks of one piece
const ROOMS := 40       # so many merged rooms are kept (Aldmoor has 18); the oldest goes first
const FLOOR := 0.055    # a house's floor boards stand 6 cm over its ground: legs stand on them
## how high the top of a mattress is over a house's ground: whoever sleeps lies there (Folk.lie)
const MATTRESS := {"bed": 0.53, "pallet": 0.29, "bedroll": 0.12}
## where a piece burns: [height, size of the flame, forward]
const FIRES := {"hearth": [[0.36, 0.55, 0.05, -0.09], [0.31, 0.42, 0.08, 0.13]], "brazier": [[1.2, 0.5, 0.0, 0.0]], "cauldron": [[0.18, 0.3, 0.0, 0.0]], "forge": [[1.08, 0.36, 0.0, 0.0]], "campfire": [[0.46, 1.05, 0.04, -0.06], [0.36, 0.75, -0.08, 0.13]]}

static var _m := {}      # piece -> Held
static var _slot := {}   # piece -> [slot name of each surface]
static var _mats := {}
static var _rooms := {}   # a room's furniture, merged (furnish) -> {slot: mesh}


## a piece's surfaces kept in memory: SurfaceTool.append_from reads them from here, not back from the graphics card
class Held extends Mesh:
	var a: Array = []
	func _get_surface_count() -> int: return a.size()
	func _surface_get_arrays(i: int) -> Array: return a[i]
	func _surface_get_primitive_type(_i: int) -> int: return Mesh.PRIMITIVE_TRIANGLES


## the models, read once (the first town or wild build does it)
static func ready() -> bool:
	if not _m.is_empty(): return true
	for file: String in FILES:
		var ps = load(file) if ResourceLoader.exists(file) else null
		if not (ps is PackedScene): continue
		var n: Node = ps.instantiate()
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var S: Array = []; var H := Held.new()
			for s in mi.mesh.get_surface_count():
				S.append(_slot_of(mi.mesh.surface_get_material(s)))
				H.a.append(mi.mesh.surface_get_arrays(s))
			_m[str(mi.name)] = H; _slot[str(mi.name)] = S
		n.free()
	return not _m.is_empty()


static func _slot_of(m: Material) -> String:
	return str(m.resource_name).to_lower().get_slice(".", 0) if m != null else "wood"


static func has(k: String) -> bool:
	return ready() and _m.has(k)


## a model of its own (not in the kit), dressed in the same materials: null if the file is missing
static func model(file: String) -> Node3D:
	if not ResourceLoader.exists(file): return null
	var ps = load(file)
	if not (ps is PackedScene): return null
	var n: Node3D = ps.instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count(): mi.set_surface_override_material(s, mat(_slot_of(mi.mesh.surface_get_material(s)), WOOLS[0]))
	return n


## which look of a piece a house has: the same for every bed in one house, another in the next
static func look(k: String, seed_n: int) -> String:
	var n := 1
	while n < LOOKS and _m.has(k + str(n + 1)): n += 1
	var i := pick(seed_n, k, n)
	return k if i == 0 else k + str(i + 1)


## the colour of a house's blankets and curtains (furnish's own choice for the same seed)
static func wool_of(seed_n: int) -> Color:
	return WOOLS[pick(seed_n, "wool", WOOLS.size())]


## how much lower a piece stands than its model: seats, tables and counters fit the townsfolk (homes.json items hk; they are
## about 1.4 m tall), whatever the piece's own size says
static func hk(k: String) -> float:
	return float(((Interiors.data().get("items", {}) as Dictionary).get(k, {}) as Dictionary).get("hk", 1.0))


## one of n for this house and this thing (its own dice)
static func pick(seed_n: int, what: String, n: int) -> int:
	var R := RandomNumberGenerator.new(); R.seed = hash([seed_n, what])
	return R.randi() % n


static func mat(slot: String, wool: Color) -> Material:
	var key := "%s|%s|%s" % [slot, wool.to_html() if slot == "wool" else "", Art.tier()]
	if _mats.has(key): return _mats[key]
	var m: StandardMaterial3D = null
	if LIT.has(slot):
		m = StandardMaterial3D.new(); m.albedo_color = Color(LIT[slot][0]); m.emission_enabled = true
		m.emission = Color(LIT[slot][1]); m.emission_energy_multiplier = LIT[slot][2]
	else:
		var S: Array = SLOTS.get(slot, SLOTS.wood)
		var c: Color = wool.lerp(Color("#5a5048"), 0.25) * Color(1.3, 1.3, 1.3) if slot == "wool" else S[1]
		if str(S[0]) != "": m = Art.pack_material(S[0], c, true, false)
		if m != null: m.uv1_scale *= float(S[2])
		else: m = StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.6 if slot == "paint" else 1.0
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = slot in ["cloth", "paint"]   # their colours are picked by eye; elsewhere it is only light and dark
		if slot in ["iron", "gold"]: m.metallic *= 0.6   # indoors: less of the sky in it
	_mats[key] = m
	return m


## the models one piece is made of: [[mesh name, transform in the piece's own frame]]. it: {k, size, goods, top}
static func pieces(it: Dictionary, seed_n: int, ceil_h: float) -> Array:
	var k: String = str(it.k)
	var sz: Vector3 = it.size
	var A: Array = ((Interiors.data().get("items", {}) as Dictionary).get(k, {}) as Dictionary).get("size", [sz.x, sz.y, sz.z])
	var h := hk(k)
	var s := Vector3(sz.x / float(A[0]), h, sz.z / float(A[2]) if float(A[2]) > 0.0 else 1.0)
	var y := 0.0 if k in ["rug", "carpet", "banner"] else FLOOR
	var out: Array = []
	if not _m.has(k): return out
	if k == "screen":   # bays a metre wide, stretched a little to fill its length
		var n := maxi(1, roundi(sz.x)); var w := sz.x / n
		for i in n: out.append([look(k, seed_n), Transform3D(Basis.from_scale(Vector3(w, 1, 1)), Vector3(-sz.x / 2.0 + w * (i + 0.5), y, 0))])
		return out
	if k == "rug" and sz.x > 2.6 and _m.has("rug_big"):   # its own finer pattern, not the small one stretched
		return [["rug_big", Transform3D(Basis.from_scale(Vector3(sz.x / 4.8, 1.0, sz.z / 3.6)), Vector3.ZERO)]]
	out.append([look(k, seed_n), Transform3D(Basis.from_scale(s), Vector3(0, y, 0))])
	if k == "hearth" and ceil_h > sz.y + 0.3 and ceil_h < 20.0:   # its chimney breast up to the ceiling
		out.append(["flue", Transform3D(Basis.from_scale(Vector3(1, ceil_h - sz.y - y, 1)), Vector3(0, y + sz.y, 0))])
	if k == "shelf": out.append(["goods_" + str(it.get("goods", "home")), Transform3D(Basis.from_scale(s), Vector3(0, y, 0))])
	var top: String = str(it.get("top", {"table": ["meal", "candle", "food"][pick(seed_n, "top", 3)], "longtable": "feast", "maptable": "map"}.get(k, "")))
	if top != "": out.append(["top_" + top, Transform3D(Basis(), Vector3(0, y + sz.y * h, 0))])
	return out.filter(func(p): return _m.has(p[0]))


## draw a room's furniture under `par`. items: [{k, size, xf (in par's frame), goods, top}]; o: seed (the house's look),
## ceil (0: no chimney breast), shadow (true)
static func furnish(par: Node3D, items: Array, o: Dictionary = {}) -> void:
	if not ready(): return
	var seed_n: int = int(o.get("seed", 0)); var ceil_h: float = float(o.get("ceil", 0.0))
	# the same room again is the same meshes: a third of the wait whenever you came back to Aldmoor went into merging them anew
	var key := "%s %d %s" % [items, seed_n, ceil_h]
	var made: Dictionary = _rooms.get(key, {})
	var st := {}   # slot -> SurfaceTool
	var fi := 0
	for it: Dictionary in items:
		var xf: Transform3D = it.xf
		for pc: Array in (pieces(it, seed_n, ceil_h) if made.is_empty() else []):
			var mesh: Held = _m[pc[0]]; var S: Array = _slot[pc[0]]
			for s in S.size():
				if not st.has(S[s]):
					var t := SurfaceTool.new(); t.begin(Mesh.PRIMITIVE_TRIANGLES); st[S[s]] = t
				if (mesh.a[s] as Array).is_empty() or mesh.a[s][0] == null: continue   # a surface with nothing in it
				(st[S[s]] as SurfaceTool).append_from(mesh, s, xf * (pc[1] as Transform3D))
		for F: Array in FIRES.get(str(it.k), []):
			var fl := Dungeon.flame(float(F[1]), fposmod(seed_n * 0.37 + fi * 5.3, 16.0)); fi += 1
			fl.position = xf * Vector3(float(F[3]), FLOOR + float(F[0]), float(F[2])); par.add_child(fl)
	for slot: String in st: made[slot] = (st[slot] as SurfaceTool).commit()
	if not _rooms.has(key) and _rooms.size() >= ROOMS: _rooms.erase(_rooms.keys()[0])
	_rooms[key] = made
	var wool := wool_of(seed_n)
	for slot: String in made:
		var mi := MeshInstance3D.new(); mi.mesh = made[slot]; mi.material_override = mat(slot, o.get("wool", wool)); mi.name = "fur_" + slot
		if not bool(o.get("shadow", true)) or slot in ["ember", "glow"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		par.add_child(mi, true)
