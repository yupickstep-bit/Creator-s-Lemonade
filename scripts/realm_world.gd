class_name RealmWorld
extends Node3D
## What you see and meet at the kingdoms out in the wild (port of realmBuild, dunBuild, dunStart, dunTick,
## dunBossDown): the keep, towers, houses, gates and guards, the ruler on a dais, a crafting table and a
## material trader in every kingdom, and each kingdom's dungeon: a roofed maze whose rooms fill with the
## land's monsters and chests when you walk in, and whose master waits in the deepest hall.

var g
var built := {}          # realm id -> Node3D
var stations: Array = [] # {key, n, x, z, realm}
var guards: Array = []
var dun_on := {}         # realm id -> {boss, fight}
var in_dun := ""         # the dungeon you're inside, if any
var in_realm := ""
var _mats := {}
var giants := {}         # "t:<id>" or "l:<type>" -> Node3D (the arena you can see)
var fight := {}          # the Titan or lair fight going on: {kind, id, x, z, lv, boss, t, cmd, pool, left, king}
var army_left := 0
var told := {}


const SURFC := {"d8cbb0": "plaster", "5a3a22": "wood", "4a2a16": "door", "7a5232": "wood", "6a4a2a": "wood"}

func _m(c: Color, tex: Texture2D = null, surf := "") -> StandardMaterial3D:
	# the original's Blender surfaces: stone walls, plaster, timber, doors, roofs
	if tex != null: return Art.surface("castle" if surf == "" else surf, Dungeon.tint(c), 0.4)
	var hx := c.to_html(false)
	if surf != "": return Art.surface(surf, Dungeon.tint(c), 0.45)
	if SURFC.has(hx): return Art.surface(SURFC[hx], Color.WHITE, 0.5 if SURFC[hx] != "door" else 0.5)
	var key := c.to_html() + str(tex != null)
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new(); m.albedo_color = c
	if tex: m.albedo_texture = tex; m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3(0.5, 0.5, 0.5); m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mats[key] = m
	return m


func _box(par: Node3D, s: Vector3, p: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; mi.mesh = bm; mi.material_override = m; mi.position = p; HouseKit.stand(mi); par.add_child(mi)
	return mi


func _label(par: Node3D, t: String, p: Vector3, c: Color, px := 0.006) -> void:
	var l := Label3D.new(); l.text = t; l.modulate = c; l.outline_size = 12; l.font_size = 56; l.pixel_size = px
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.position = p; par.add_child(l)


func _folk(par: Node3D, kind: String, c: String, acc: String, at: Vector3, s := 1.0, who := "") -> Node3D:
	var f := Folk.make(kind, c, acc, s, hash(str(at)), who)
	f.position = at; f.player_ref = g.player
	par.add_child(f)
	return f


# ---------------------------------------------------------------- walk-in kingdom towns (task 59, package D)

## Every kingdom's great hall (the keep), its six houses (World2.HOUSEN after the keep), its Guild office and Material
## Trader are thin-walled Interiors houses you walk into through hinged doors. Laid out once in Realms._layout
## (lay_kingdom: plans stamped into the wild's collision) and kept here by realm id, never as keys on Realms.K.
## Numbers, footprints and furniture: data/homes_kingdoms.json "kingdoms".
static var plans := {}   # realm id -> [P]: 0 the great hall, 1..6 the houses, 7 the Guild office, 8 the Material Trader
const P_GUILD := 7
const P_TRADE := 8


static func kd() -> Dictionary:
	return Interiors.data().get("kingdoms", {})


## a kingdom's walk-in houses (Realms._layout, under its mutex): floors and thin walls into the wild
static func lay_kingdom(k: Dictionary) -> void:
	var D := kd()
	var t0: float = float(D.get("wall_t", 0.3))
	var x0: float = float(k.x0); var z0: float = float(k.z0)
	var L: Array = []
	var HS: Array = D.get("house", [])
	for i in HS.size():
		var e: Dictionary = HS[i]
		var r: Array = e.rect
		var id := "k:%s:%d" % [k.id, i]
		var o := {"t": float(e.get("t", t0)), "set": str(e.get("set", "home")), "gap": float(e.get("gap", 1.2)), "seed": hash(id)}
		if e.has("ceil"): o.ceil = float(e.ceil)
		if e.has("beds"): o.beds = int(e.beds)
		var P := Interiors.plan(id, x0 + float(r[0]), z0 + float(r[1]), float(r[2]), float(r[3]), str(e.get("door", "s")), o)
		Interiors.stamp_wild(P)
		L.append(P)
	var W: Dictionary = D.get("works", {})
	for wk in ["guild", "mtrade"]:
		var r2: Array = Realms.KWORKS[wk]
		var id2 := "k:%s:%s" % [k.id, wk]
		var o2 := {"t": t0, "set": str((W.get(wk, {}) as Dictionary).get("set", "shop")), "gap": 1.2, "seed": hash(id2)}
		var P2 := Interiors.plan(id2, x0 + float(r2[0]), z0 + float(r2[1]), float(r2[2]), float(r2[3]), str(r2[4]), o2)
		Interiors.stamp_wild(P2)
		L.append(P2)
	plans[str(k.id)] = L


## the four big corner towers (owner: "bring back the big fat towers"): centred on the wall's corner tiles
static func tower_at(k: Dictionary) -> Array:
	var x0: float = float(k.x0); var z0: float = float(k.z0)
	return [Vector2(x0 + 0.5, z0 + 0.5), Vector2(x0 + 43.5, z0 + 0.5), Vector2(x0 + 0.5, z0 + 43.5), Vector2(x0 + 43.5, z0 + 43.5)]


static func tower_r() -> float: return float((kd().get("towers", {}) as Dictionary).get("r", 2.4))
static func tower_h() -> float: return float((kd().get("towers", {}) as Dictionary).get("h", 9.5))


## the tiles round each corner tower: the whole square its flared foot stands in is solid ground, so nothing stands or
## walks in its corners (as Aldmoor's AldmoorMap.tower_cells). The wall's own tiles stay wall.
static func tower_cells(k: Dictionary) -> Array:
	var out: Array = []
	var rr := tower_r() * 1.08
	var x0: int = int(k.x0); var z0: int = int(k.z0)
	for c: Vector2 in tower_at(k):
		for j in range(floori(c.y - rr), floori(c.y + rr) + 1):
			for i in range(floori(c.x - rr), floori(c.x + rr) + 1):
				var li := i - x0; var lj := j - z0
				var ring := ((li == 0 or li == 43) and lj >= 0 and lj <= 43) or ((lj == 0 or lj == 43) and li >= 0 and li <= 43)
				if not ring: out.append(Vector2i(i, j))
	return out


## the name of the kingdom house a room id belongs to ("k:<realm>:<i>"), for the HUD; "" if it isn't one
static func room_name(room: String) -> String:
	if not room.begins_with("k:"): return ""
	var pr := room.split(":")
	if pr.size() < 3: return ""
	match pr[2]:
		"0": return "the Great Hall"
		"guild": return "the Adventurers' Guild"
		"mtrade": return "the Material Trader's"
	var i := int(pr[2])
	return str(World2.HOUSEN[(i - 1) % World2.HOUSEN.size()][0]) if i >= 1 else ""


## a trade's name on a board hung out over a walk-in house's doorway (as Roads._sign)
func _door_sign(n: Node3D, P: Dictionary, text: String, c: Color) -> void:
	var nv: Vector2 = P.nv
	var bp: Vector2 = (P.door as Vector2) + nv * (float(P.t) / 2.0 + 0.55)
	Signs.board(n, text, Vector3(bp.x, 2.55, bp.y), 0.0 if str(P.side) in ["n", "s"] else PI / 2.0, c, minf(2.2, float(P.span) - 0.6), 0.42)


## build a kingdom when you come near it (and its dungeon's roof and door)
func build(id: String) -> void:
	var k: Dictionary = Realms.K[id]
	var n := Node3D.new(); n.name = "realm_" + id; add_child(n)
	built[id] = n
	ArchKit.style_now = id   # every house, tower and gate here in the kingdom's own style (data/arch.json)
	var ast := ArchKit.style(id)
	var wall := _m(Color(k.wall), Tex.wall()); var plaster := _m(Color("#d8cbb0")); var beam := _m(Color("#5a3a22")); var roofm := _m(Color(k.roof), null, "roof")
	var x0: int = k.x0; var z0: int = k.z0
	# the great hall and the six houses: walk-in houses with hinged doors (task 59, package D)
	var L: Array = plans.get(id, [])
	var HS: Array = kd().get("house", [])
	var pl := Color(k.wall).lerp(Color("#d8cbb0"), 0.6)   # each kingdom's plaster leans toward its own stone
	for i in mini(L.size(), HS.size()):
		var P: Dictionary = L[i]
		var keep := i == 0
		var o := {"h": 4.2 if keep else 3.0, "roof": Color(k.roof), "stone": keep, "wall": Dungeon.tint(Color(k.wall)) if keep else pl, "iron": bool((HS[i] as Dictionary).get("iron", false))}
		if keep: o.rise = 2.8; o.chimney = false
		var H := Interiors.shell(n, P, 0.0, o)
		Interiors.add("k:" + id, H)
		if keep:
			var r: Rect2 = P.rect
			Signs.board(n, k.name + " Keep", Vector3(r.get_center().x, 3.5, r.end.y + 0.16), 0.0, Color("#f6cf4e"), 2.8, 0.5)   # over its doors
	# towers either side of the keep, with lit tops
	for t in [Vector2(k.x - 7.5, z0 + 7.5), Vector2(k.x + 7.5, z0 + 7.5)]:
		ArchKit.tower(n, Vector3(t.x, 0, t.y), 1.5, 7.5, ast, true)   # on its 3x3 solid tiles
		var l := OmniLight3D.new(); l.light_color = Color("#ffc070"); l.light_energy = 0.8; l.omni_range = 6.0; l.position = Vector3(t.x, 8.3, t.y); n.add_child(l)
	# gates: an arch over each gap, a guard either side, the kingdom's name above
	for gd in [[Vector2(k.x + 0.5, z0 + 0.5), 0], [Vector2(k.x + 0.5, z0 + 43.5), 0], [Vector2(x0 + 0.5, k.z + 0.5), 1], [Vector2(x0 + 43.5, k.z + 0.5), 1]]:
		var p: Vector2 = gd[0]
		var along := Vector3(1, 0, 0) if gd[1] == 0 else Vector3(0, 0, 1)
		ArchKit.gate_arch(n, Vector3(p.x, 0, p.y), 3.0, 1.0, 0.0 if gd[1] == 0 else PI / 2.0, ast)   # an arched gateway over the gap
		for sd in [-1.0, 1.0]:
			var gp = Vector3(p.x, 0, p.y) + along * sd * 1.9 + (Vector3(0, 0, -0.9) if gd[1] == 0 and p.y < k.z else (Vector3(0, 0, 0.9) if gd[1] == 0 else (Vector3(-0.9, 0, 0) if p.x < k.x else Vector3(0.9, 0, 0))))
			var gr := _folk(n, "guard", k.wall, k.tint, gp, 1.0)
			guards.append({"node": gr, "x": gp.x, "z": gp.z, "realm": id})
		for sd in [-0.74, 0.74]:   # its name over the arch, on both faces of the wall
			Signs.board(n, k.name, Vector3(p.x, 4.72, p.y) + (Vector3(0, 0, sd) if gd[1] == 0 else Vector3(sd, 0, 0)), 0.0 if gd[1] == 0 else PI / 2.0, Color("#f6cf4e"), 2.6, 0.56)
	# the ruler on a dais before the keep, 2 m out from the great hall's doors (package D)
	var RU: Dictionary = kd().get("ruler", {})
	var daz: float = z0 + float(RU.get("dais_z", 13.5)); var rz: float = z0 + float(RU.get("z", 13.2))
	_box(n, Vector3(3, 0.3, 2), Vector3(k.x + 0.5, 0.15, daz), wall)
	var ruler := _folk(n, "noble", k.tint, "#f6cf4e", Vector3(k.x + 0.5, 0.3, rz), 1.1, k.ruler)
	guards.append({"node": ruler, "x": k.x + 0.5, "z": rz, "realm": id})
	Signs.tag(n, k.ruler, Vector3(k.x + 0.5, 0.3 + 2.6 * Folk.folk_k(), daz), Color("#f6cf4e"))
	stations.append({"key": "ruler", "n": k.ruler, "x": k.x + 0.5, "z": z0 + float(RU.get("station_z", 14.6)), "realm": id})
	# a crafting table and a material trader, like Aldmoor's
	var cx: float = k.x - 6.5; var cz: float = k.z + 3.5   # on its two solid tiles (Realms: k.x-7..k.x-5, k.z+3)
	HouseKit.craft_table(n, Vector3(k.x - 6.0, 0, cz), 2.0, PI)   # its front to the square
	Signs.tag(n, "Crafting Table", Vector3(cx, 2.0, cz), Color("#e8c070"))
	stations.append({"key": "craft", "n": "Crafting Table", "x": cx, "z": cz + 1.0, "realm": id})
	# the Material Trader and the Guild Master work indoors, each behind the counter of a walk-in house of their own
	# (owner, 21 Dec 2026; Realms.KWORKS; thin walls since package D)
	if L.size() > P_TRADE:
		var TP: Dictionary = L[P_TRADE]
		Interiors.add("k:" + id, Interiors.shell(n, TP, 0.0, {"wall": pl, "roof": Color(k.roof)}))
		_door_sign(n, TP, "Material Trader", Color("#e0c070"))
		var TS := Roads.keeper_spots(TP)
		var tq := Vector3((TS.keeper as Vector2).x, 0.06, (TS.keeper as Vector2).y)
		var tr := _folk(n, "merchant", "#5a4a2a", "#d8c89a", tq, 1.0)
		if tr is Folk: (tr as Folk).activity = "work"; (tr as Folk).work_hint = "trader"
		tr.rotation.y = float(TS.ry)
		guards.append({"node": tr, "x": tq.x, "z": tq.z, "realm": id})
		stations.append({"key": "mtrade", "n": "Material Trader", "x": (TS.you as Vector2).x, "z": (TS.you as Vector2).y, "realm": id, "room": Roads.room_rect(TP)})
		# a guild master and the notice board (guildPlace), at the counter of the guild's office
		var GP: Dictionary = L[P_GUILD]
		Interiors.add("k:" + id, Interiors.shell(n, GP, 0.0, {"wall": pl, "roof": Color(k.roof)}))
		_door_sign(n, GP, "Adventurers' Guild", Color("#9fd0ff"))
		var GS := Roads.keeper_spots(GP)
		var gq := Vector3((GS.keeper as Vector2).x, 0.06, (GS.keeper as Vector2).y)
		var gm := _folk(n, "knight", "#2a4a6a", "#e0c070", gq, 1.0)
		gm.rotation.y = float(GS.ry)
		guards.append({"node": gm, "x": gq.x, "z": gq.z, "realm": id})
		stations.append({"key": "guild", "n": "Guild Master", "x": (GS.you as Vector2).x, "z": (GS.you as Vector2).y, "realm": id, "room": Roads.room_rect(GP)})
	# a few lamps in the plaza
	for lp in [Vector2(k.x - 10, k.z - 1.6), Vector2(k.x + 10, k.z - 1.6), Vector2(k.x - 1.6, k.z + 12)]:   # on the kerbs, beside the streets
		_box(n, Vector3(0.12, 2.4, 0.12), Vector3(lp.x, 1.2, lp.y), HouseKit.mat("trim"))
		HouseKit.lantern(n, Vector3(lp.x, 2.54, lp.y))   # (they were bare posts, their light hanging over them)
		var ll := OmniLight3D.new(); ll.light_color = Color("#ffc070"); ll.light_energy = 0.9; ll.omni_range = 7.0; ll.position = Vector3(lp.x, 2.8, lp.y); n.add_child(ll)
	ArchKit.kingdom(n, k, ast)   # merlons, buttresses, corner towers, kerbed streets, the paved plaza
	ArchKit.style_now = ""
	if not Realms.USE_LEGACY_DUNGEONS: return
	# the dungeon: a roof over the maze, a lit door with its name
	var D: Dictionary = k.dun
	var roof2 := _box(n, Vector3(D.s, 0.5, D.s), Vector3(D.x0 + D.s / 2.0, 3.65, D.z0 + D.s / 2.0), _m(Color("#6a5a70"), null, "slate"))
	roof2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label(n, D.n.to_upper(), Vector3(D.ex + D.fx * 1.4, 4.8, D.ez + D.fz * 1.4), Color("#d8a8ff"), 0.008)
	for s in [-1.6, 1.6]:
		var f := OmniLight3D.new(); f.light_color = Color("#ff9a40"); f.light_energy = 1.2; f.omni_range = 5.0
		f.position = Vector3(D.ex + (s if D.fz != 0 else 0.0) + D.fx * 0.8, 2.2, D.ez + (s if D.fx != 0 else 0.0) + D.fz * 0.8); n.add_child(f)
		_box(n, Vector3(0.12, 0.3, 0.12), f.position, _m(Color("#ffcf70")))
	# torches inside: one in every room, a ring of them in the master's hall
	for r in D.rooms + [D.boss]:
		var tl := OmniLight3D.new(); tl.light_color = Color("#ff9a50"); tl.light_energy = 1.1; tl.omni_range = 7.0
		tl.position = Vector3(r.x + r.w / 2.0, 2.6, r.z + r.h / 2.0); n.add_child(tl)


func unbuild(id: String) -> void:
	if built.has(id): built[id].queue_free(); built.erase(id)
	Interiors.drop("k:" + id)
	Interiors.forget_streets("k:" + id)
	stations = stations.filter(func(s): return s.realm != id)
	guards = guards.filter(func(q): return q.realm != id)
	dun_stop(id)


func clear() -> void:
	for id in built.keys(): unbuild(id)
	for k in giants.keys(): giants[k].queue_free()
	giants.clear()
	fight_end()
	stations = []; guards = []; in_dun = ""; in_realm = ""


## no wild monsters inside a kingdom's walls or a dungeon (they have their own)
func safe(x: float, z: float) -> bool:
	for id in Realms.K:
		var k: Dictionary = Realms.K[id]
		if k.get("home", false): continue
		var sf: Array = kd().get("safe", [-10, 58])   # the market row's back reaches z0 + 54 (package D: to z0 + 58)
		if x > k.x0 + float(sf[0]) and x < k.x0 + 54 and z > k.z0 + float(sf[0]) and z < k.z0 + float(sf[1]): return true
		var D: Dictionary = k.dun
		if Realms.USE_LEGACY_DUNGEONS and x > D.x0 - 4 and x < D.x0 + D.s + 4 and z > D.z0 - 4 and z < D.z0 + D.s + 4: return true
	for T in Realms.TITANS:
		if T.x >= 0 and Vector2(x - T.x, z - T.z).length() < 34.0: return true
	for L in Realms.lairs:
		if Vector2(x - L.x, z - L.z).length() < 34.0: return true
	return false


func near_station():
	var best = null; var bd := 2.2
	for s in stations:
		if not WorkRooms.inside(s, g.player.x, g.player.z): continue   # served inside their house
		var d := Vector2(s.x - g.player.x, s.z - g.player.z).length()
		if d < bd: bd = d; best = s
	return best


func tick(dt: float) -> void:
	var p = g.player
	in_dun = ""; in_realm = ""
	for id in Realms.K:
		var k: Dictionary = Realms.K[id]
		if k.get("home", false): continue
		var d := Vector2(p.x - k.x, p.z - k.z).length()
		var dd := Vector2(p.x - k.dun.x, p.z - k.dun.z).length() if Realms.USE_LEGACY_DUNGEONS else INF
		if not built.has(id) and (d < 200.0 or dd < 200.0) and g.turn(): build(id)
		elif built.has(id) and d > 300.0 and dd > 300.0: unbuild(id)
		if p.x > k.x0 and p.x < k.x0 + 44 and p.z > k.z0 and p.z < k.z0 + 44:
			in_realm = id
		if not Realms.USE_LEGACY_DUNGEONS: continue
		var D: Dictionary = k.dun
		var inside: bool = p.x > D.x0 and p.x < D.x0 + D.s and p.z > D.z0 and p.z < D.z0 + D.s
		if inside: in_dun = id
		if inside and not dun_on.has(id) and not cleared(id): dun_start(id)
		if dun_on.has(id) and dd > 80.0: dun_stop(id)
		# the master wakes when you come close
		if dun_on.has(id):
			var S: Dictionary = dun_on[id]
			var e = S.boss
			if e != null and is_instance_valid(e) and not S.fight and Vector2(e.x - p.x, e.z - p.z).length() < 11.0:
				S.fight = true; e.aggro = true; e.dormant = false; g.guard = e; g.boss_fight = true; g.shake(0.5)
				g.say("%s rises from the dark!" % e.m.name, Color("#ff9a6a"))
	_giants_tick(dt)
	# keepers and guards turn to watch you (only people: a thing registered here stays put, like Aldmoor's rune stone)
	for q in guards:
		if is_instance_valid(q.node) and q.node is Folk: q.node.watch(atan2(p.x - q.x, p.z - q.z), dt)


func cleared(id: String) -> bool:
	var R := Realms.rd(g)
	return Time.get_unix_time_from_system() - float(R.dun.get(id, -1e12)) < Realms.DUNRESP


## walking in fills the dungeon: monsters in its rooms, chests in four, its master in the deepest hall (dunStart)
func dun_start(id: String) -> void:
	var k: Dictionary = Realms.K[id]; var D: Dictionary = k.dun
	var lv: int = Wild.level_at(D.x, D.z) + 14
	var B: Dictionary = Wild.WBIO[k.bk]
	var pool: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= lv and m.body in B.bodies and not (m.get("el", "") in B.noel))
	var f0: int = g.floor_n
	g.floor_n = lv
	var rc := func(r): return Vector2(r.x + 0.7 + randf() * (r.w - 1.4), r.z + 0.7 + randf() * (r.h - 1.4))
	for r in D.rooms:
		for t in 1 + (1 if randf() < 0.45 else 0):
			var at: Vector2 = rc.call(r)
			var e = g.spawn(pool.pick_random(), at.x, at.y)
			e.set_meta("dun", id); e.set_meta("lv", lv)
	for i in mini(4, D.rooms.size()):
		var at2: Vector2 = rc.call(D.rooms[i])
		g.add_chest(at2.x, at2.y, 1 if i == 3 else 2)
		g.pickups[-1].dun = id
	var BD: Dictionary = DB.BOSSES[k.boss.b % DB.BOSSES.size()].duplicate()
	BD.name = k.boss.name; BD.c = k.boss.c; BD.el = k.boss.el if k.boss.el != null else ""; BD.s = 3.6; BD.hp = float(BD.hp) * 3.6; BD.boss = true
	g.floor_n = lv + 4
	var be = g.spawn(BD, D.boss.x + D.boss.w / 2.0, D.boss.z + D.boss.h / 2.0)
	g.floor_n = f0
	be.dmg *= 1.25; be.aggro = false
	be.set_meta("dun", id); be.set_meta("dunboss", id); be.set_meta("lv", lv + 4)
	dun_on[id] = {"boss": be, "fight": false}
	g.say("You enter %s, the dungeon of %s. Its master waits in the deepest hall." % [D.n, k.name], Color("#d8a8ff"))


func dun_stop(id: String) -> void:
	if not dun_on.has(id): return
	for e in g.enemies.duplicate():
		if e.get_meta("dun", "") == id: g.enemies.erase(e); e.queue_free()
	for c in g.pickups.duplicate():
		if c.get("dun", "") == id: c.node.queue_free(); g.pickups.erase(c)
	var S: Dictionary = dun_on[id]
	if g.guard == S.boss: g.guard = null; g.boss_fight = false
	dun_on.erase(id)


## the dungeon's master falls: materials, coins, a potion, the kingdom grows, and it stays clear for 30 minutes (dunBossDown)
func boss_down(e) -> void:
	var id: String = e.get_meta("dunboss")
	var k: Dictionary = Realms.K[id]
	var R := Realms.rd(g)
	R.dun[id] = Time.get_unix_time_from_system()
	if dun_on.has(id): dun_on[id].boss = null
	g.boss_fight = false; g.guard = null
	var lv: int = int(e.get_meta("lv", 30))
	var got: Array = []
	for t in 5:
		var m: Dictionary = g.craft.roll_mat(lv + 12, k.bk)
		if g.craft.add_mat(m.id) > 0: got.append(m.n)
	if randf() < 0.3:
		var dv: Array = g.craft.MATS.filter(func(m): return m.b == "divine" and m.t <= 2)
		var dm: Dictionary = dv.pick_random()
		if g.craft.add_mat(dm.id) > 0: got.append(dm.n)
	g.drop_coins(max(200.0, e.max_hp * 0.06 * 10.0), e.x, e.z)
	g.player.potions += 1
	Realms.gain(g, id, 60)
	var T: Dictionary = R.task
	if not T.is_empty() and T.kind == "dun" and T.id == id and not T.get("done", false): T.done = true; T.have = 1
	g.say("%s is defeated! %s is safe for now. You found %s and a potion." % [e.m.name, k.name, ", ".join(got)], Color("#7aff9a"))
	Sfx.play("stairs")


# ---------------------------------------------------------------- the Titans and the plains' great bosses (port of titanStart/titanTick/titanDown, lairStart/lairTick, wildBossDown)

const LAIRNAME := {"goblin": "The Goblin Warcamp", "orc": "Uzgar's Stockade", "dragon": "The Dragon's Crags", "devil": "The Devil's Pit"}
const LAIRLOOT := {"goblin": [["plains.trophy.0", 6], ["plains.trophy.1", 1]], "orc": [["plains.trophy.2", 1], ["plains.ore.3", 3]], "dragon": [["plains.trophy.3", 1], ["plains.stone.4", 2]], "devil": [["plains.trophy.4", 1], ["plains.feather.4", 1]]}


func _arena(key: String, x: float, z: float, name: String, c: Color) -> void:
	var n := Node3D.new(); n.name = key; add_child(n); giants[key] = n
	var way := (Vector2(Realms.WC, Realms.WC) - Vector2(x, z)).normalized()   # a sign across the way in from Aldmoor's side
	Signs.posted(n, name, Vector3(x + way.x * 13.0, 0, z + way.y * 13.0), atan2(way.x, way.y), c, 4.2)
	for k in 4:
		var a := k * TAU / 4 + PI / 4
		var bp := Vector3(x + cos(a) * 9.0, 0, z + sin(a) * 9.0)
		HouseKit.brazier(n, bp, 9.0)   # (they were bare grey blocks)


func _giants_tick(dt: float) -> void:
	var p = g.player
	for T in Realms.TITANS:
		if T.x < 0: continue
		var key = "t:" + T.id
		var d := Vector2(p.x - T.x, p.z - T.z).length()
		if not giants.has(key) and d < 200.0: _arena(key, T.x + 0.5, T.z + 0.5, String(T.arena).capitalize(), Color(T.c).lightened(0.3))
		elif giants.has(key) and d > 300.0: giants[key].queue_free(); giants.erase(key)
		if d < 22.0 and fight.is_empty():
			if Realms.titan_dead(g, T.id):
				if Time.get_unix_time_from_system() - float(told.get(T.id, 0.0)) > 90.0:
					told[T.id] = Time.get_unix_time_from_system()
					var left := maxi(1, ceili((Realms.TITANRESP - (Time.get_unix_time_from_system() - Realms.titan_at(g, T.id))) / 60.0))
					g.say("%s lies quiet. %s rises again in %d min." % [String(T.arena).capitalize(), T.name, left], Color("#c9c4d4"))
			else: titan_start(T)
	for L in Realms.lairs:
		var key2 = "l:" + L.type
		var d2 := Vector2(p.x - L.x, p.z - L.z).length()
		if not giants.has(key2) and d2 < 200.0: _arena(key2, L.x + 0.5, L.z + 0.5, LAIRNAME[L.type], Color("#ffb070"))
		elif giants.has(key2) and d2 > 300.0: giants[key2].queue_free(); giants.erase(key2)
		if d2 < 24.0 and fight.is_empty() and not Realms.lair_dead(g, L.type): lair_start(L)
	if not fight.is_empty(): _fight_tick(dt)


func _wspawn(m: Dictionary, x: float, z: float, lv: int):
	var f0: int = g.floor_n
	g.floor_n = maxi(1, lv)
	var e = g.spawn(m, x, z)
	g.floor_n = f0
	e.set_meta("giant", true); e.set_meta("lv", lv); e.aggro = true
	return e


## what a Titan is, before it is set down
static func titan_def(T: Dictionary) -> Dictionary:
	return {"no": 5000 + Realms.TITANS.find(T), "name": T.name, "body": T.body, "boss": true, "s": float(T.s), "hp": 7000.0, "c": T.c, "el": T.el,
		"shot": "boss", "rate": 1.05, "dmg": 24.0, "kit": T.kit, "acc": "#ffcf5a", "minF": 1, "fly": T.body == "dragon", "elder": false}


## and the great boss of a lair
static func lair_def(type: String) -> Dictionary:
	var B: Array = DB.BOSSES
	var mk: Dictionary
	match type:
		"goblin":
			var eg: Array = DB.MONS.filter(func(m): return m.body == "goblin" and m.get("elder", false))
			mk = (eg[0] if not eg.is_empty() else DB.MONS[0]).duplicate()
			mk.merge({"name": "Grubnak the Goblin King", "boss": true, "s": 2.8, "hp": 2400.0, "c": "#8ab03e", "shot": "boss", "rate": 1.4, "dmg": 16.0, "acc": "#ffdf6b"}, true)
		"dragon": mk = B[0].duplicate(); mk.name = "Ignathrax the Elder Dragon"; mk.s = 6.0; mk.hp = float(mk.hp) * 4.0
		"orc": mk = B[1].duplicate(); mk.name = "Uzgar the Orc Warlord"; mk.s = 3.6; mk.hp = float(mk.hp) * 3.2
		_: mk = B[7].duplicate(); mk.name = "Malphas the Devil"; mk.s = 4.4; mk.c = "#c01010"; mk.hp = float(mk.hp) * 3.4
	return mk


func titan_start(T: Dictionary) -> void:
	var lv: int = Wild.level_at(T.x, T.z) + 16
	var pool: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and not m.get("guardian", false) and m.body in T.horde)
	var E: Array = pool.filter(func(m): return m.get("el", "") == T.el)
	if E.size() >= 2: pool = E
	if pool.is_empty(): pool = DB.MONS.filter(func(m): return not m.get("boss", false))
	var e = _wspawn(titan_def(T), T.x + 0.5, T.z + 0.5, lv)
	e.set_meta("titan", T.id)
	fight = {"kind": "titan", "id": T.id, "T": T, "x": T.x + 0.5, "z": T.z + 0.5, "lv": lv, "boss": e, "t": 2.0, "cmd": 12.0, "pool": pool}
	g.guard = e; g.boss_fight = true; g.shake(0.8)
	g.fx_ring(Vector3(T.x + 0.5, 0.1, T.z + 0.5), 6.0, Color("#ffcf5a"))
	g.say("%s awakens, and its horde answers the call!" % T.name, Color("#ffcf5a"))
	for k in 8: _minion(k / 8.0 * TAU)


func _minion(a := -1.0) -> void:
	var F := fight
	var r := 6.0 + randf() * 7.0
	if a < 0.0: a = randf() * TAU
	var x: float = F.x + cos(a) * r; var z: float = F.z + sin(a) * r
	if g.dun.is_wall(x, z): return
	var m: Dictionary = F.pool.pick_random()
	var e = _wspawn(m, x, z, F.lv - 4)
	e.minion = true; e.hp *= Strikes.num("crowd.hp_k", 1.0); e.max_hp = e.hp
	e.set_meta("horde", true)
	g.fx_ring(Vector3(x, 0.05, z), 1.1, Color("#c070ff"))


func lair_start(L: Dictionary) -> void:
	var lv: int = Wild.level_at(L.x, L.z) + 12
	fight = {"kind": "lair", "id": L.type, "x": L.x + 0.5, "z": L.z + 0.5, "lv": lv, "boss": null, "t": 0.0, "left": 0, "king": false}
	g.shake(0.6)
	if L.type == "goblin":
		fight.left = 100
		g.say("The Goblin Warcamp! 100 goblins pour out of the tents, and their king waits behind them.", Color("#ffb070")); return
	var mk := lair_def(L.type)
	var e = _wspawn(mk, L.x + 0.5, L.z + 0.5, lv)
	e.dmg *= 1.3; e.set_meta("lairboss", L.type)
	fight.boss = e; g.guard = e; g.boss_fight = true
	g.say("%s rises to fight!" % mk.name, Color("#ff9a6a"))
	if L.type == "orc":
		var gob: Array = DB.MONS.filter(func(m): return m.body == "goblin" and m.get("elder", false))
		for k in 6:
			var a := k / 6.0 * TAU
			var mn = _wspawn(gob[0] if not gob.is_empty() else DB.MONS[0], L.x + cos(a) * 5.0, L.z + sin(a) * 5.0, lv - 4)
			mn.minion = true


func _fight_tick(dt: float) -> void:
	var F := fight
	var p = g.player
	if Vector2(F.x - p.x, F.z - p.z).length() > (75.0 if F.kind == "titan" else 70.0):
		g.say(("You fled from %s. It waits in its arena, healed." % F.T.name) if F.kind == "titan" else "You left the fight. It will be waiting.", Color("#c9c4d4"))
		fight_end(); return
	var mine: Array = g.enemies.filter(func(e): return e.has_meta("giant"))
	if F.kind == "titan":
		var boss = F.boss
		if boss == null or not is_instance_valid(boss): return
		dt *= g.powers.time_k(boss)   # (in broken time its fight goes at its pace)
		var alive: int = mine.filter(func(e): return e.minion).size()
		army_left = alive
		F.t -= dt
		var enr: bool = boss.hp < boss.max_hp * 0.4
		if F.t <= 0.0 and alive < int(Strikes.num("crowd.most", 10.0)):
			F.t = Strikes.val("crowd.every", [2.0, 1.2])[int(enr)]
			_minion()
			if randf() < 0.4: _minion()
		# every 12 seconds the Titan roars: its horde charges in, healed
		F.cmd -= dt
		if F.cmd <= 0.0:
			F.cmd = 8.0 if enr else 12.0
			g.pop_num(Vector3(boss.x, boss.eye_y(g.time) + boss.m.s * 0.7, boss.z), "ROAR!", Color("#ffcf5a"), 1.0, true); g.shake(0.3)   # (its only sign)
			for e in mine:
				if e.minion: e.aggro = true; e.dormant = false; e.hp = min(e.max_hp, e.hp + e.max_hp * 0.3)
	elif F.id == "goblin":
		F.t -= dt * g.powers.time_things()
		var alive2: int = mine.filter(func(e): return e.has_meta("army")).size()
		if F.left > 0 and alive2 < 22 and F.t <= 0.0:
			F.t = 0.25
			var gp: Array = DB.MONS.filter(func(m): return m.body == "goblin" and (not m.get("elder", false) and m.get("el", "") == "" if randf() < 0.85 else m.get("elder", false)))
			var a := randf() * TAU
			var gx: float = F.x + cos(a) * 12.0; var gz: float = F.z + sin(a) * 12.0
			if not g.dun.is_wall(gx, gz):
				var e = _wspawn(gp.pick_random() if not gp.is_empty() else DB.MONS[0], gx, gz, F.lv - 6)
				e.set_meta("army", true); F.left -= 1
		army_left = F.left + alive2
		if F.left <= 0 and alive2 == 0 and not F.king:
			F.king = true
			var k = _wspawn(lair_def("goblin"), F.x, F.z, F.lv)
			k.set_meta("lairboss", "goblin"); F.boss = k; g.guard = k; g.boss_fight = true; g.shake(0.6)
			g.say("The goblins are broken. Grubnak the Goblin King charges!", Color("#ffb070"))


## a fight ends: everything it raised goes away
func fight_end() -> void:
	if fight.is_empty(): return
	for e in g.enemies.duplicate():
		if e.has_meta("giant"): g.enemies.erase(e); e.queue_free()
	if g.guard != null and is_instance_valid(g.guard) and g.guard.has_meta("giant"): g.guard = null
	g.boss_fight = false
	fight = {}; army_left = 0


## a Titan or a great boss falls (called from kill)
func giant_down(e) -> void:
	if not e.has_meta("titan") and not e.get_meta("lairboss") is String: return   # (a speciality's duel says true: it has its own ending)
	var F := fight
	var lv: int = int(F.get("lv", e.get_meta("lv", 40)))
	var v: float = 3.0 + lv * 2.0
	if e.has_meta("titan"):
		var T: Dictionary = F.T
		Realms.mark(g, "titan", T.id)
		for o in g.enemies:
			if o != e and o.has_meta("giant"): o.hp = 0.0
		for k in 5:
			var m: Dictionary = g.craft.roll_mat(lv + 20, T.land); g.craft.add_mat(m.id)
		g.drop_coins(v * 25.0, e.x, e.z)
		var w := DB.make_item(5 if randf() < 0.3 else 4, lv)
		g.add_pickup("item", e.x + 0.7, e.z, {"it": w})
		g.add_pickup("item", e.x - 0.7, e.z, {"it": DB.make_item(4 if randf() < 0.5 else 3, lv)})
		g.player.potions += 2
		g.shake(0.9); Sfx.play("stairs")
		g.say("%s has fallen! Its horde crumbles. It rises again in 1 hour." % DB.said(T.name), Color("#ffcf5a"))
	else:
		var t: String = e.get_meta("lairboss")
		Realms.mark(g, "lair", t)
		for it in LAIRLOOT[t]: g.craft.add_mat(it[0], it[1])
		for k in 3:
			var m2: Dictionary = g.craft.roll_mat(lv + 10, "plains"); g.craft.add_mat(m2.id)
		g.drop_coins(v * 10.0, e.x, e.z)
		g.player.potions += 1
		Realms.gain(g, "aldmoor", 40)
		g.say("%s is slain! Its trophies are yours. Aldmoor grows stronger." % e.m.name, Color("#7aff9a"))
		Sfx.play("stairs")
	fight = {}; army_left = 0
	g.boss_fight = false; g.guard = null
