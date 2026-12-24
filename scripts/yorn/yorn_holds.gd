class_name YornHolds
extends Node3D
## The ten strongholds, near you (docs/Yornlands_Spec.md): which stand, in whose colours, and where people stand in them.
## An outpost keeps the ground, the tents and the pavilion of the warcamp it was (Shattered.lay_camp: what is solid never
## changes); the cloth, the banners and the board over the way in are its owner's. With no owner it is heaps of cloth round a
## cold fire. The two capitals are built by YornCity.

var g
var y: Yornlands
var built := {}   # id -> {"n": Node3D (at the stronghold's middle), "own": side, "look": "clean", "worn" or "empty"}
static var _mats := {}
static var _cloths := {}

static func N() -> Dictionary: return YornWar.D().near


func tick(dt: float) -> void:
	var p = g.player; var Y := y.war()
	for C in Realms.camps:
		var d := Vector2(p.x - C.x, p.z - C.z).length()
		if not built.has(C.id):
			if d < float(N().build) and g.turn(): build(C.id)
		elif d > float(N().gone): unbuild(C.id)
		elif built[C.id].own != Y.o[C.id].own and g.turn(): build(C.id)   # it changed hands while you stood there
	YornWar.live = built.keys()
	for id: String in YornCity.IDS: YornCity.tick(g, id, dt)


func clear() -> void:
	for id in built.keys(): unbuild(id)


func build(id: String) -> void:
	if built.has(id): unbuild(id)
	var C := YornWar.camp(id); var o: Dictionary = y.war().o[id]
	var n := Node3D.new(); n.position = Vector3(C.x + 0.5, 0, C.z + 0.5); add_child(n)
	var look := "empty" if o.own == "" else ("worn" if float(o.dmg) >= float(N().worn) else "clean")
	built[id] = {"n": n, "own": o.own, "look": look}
	if YornCity.has(id): YornCity.build(g, id, n)
	elif look == "empty": _empty(id, n)
	else: _outpost(id, n, o.own, look == "worn")
	if o.own == "": return
	y.court.seat(id, n)
	y.troops.muster(id)


func unbuild(id: String) -> void:
	if not built.has(id): return
	y.court.unseat(id); y.troops.stand_down(id)
	if YornCity.has(id): YornCity.unbuild(g, id)
	Interiors.drop("c:" + id)
	built[id].n.queue_free(); built.erase(id)


# ---------------------------------------------------------------- where things are

static func radius(id: String) -> float: return float(N().cap_r if YornCity.has(id) else N().r)


## the stronghold a place lies in ("" = none)
static func at(x: float, z: float) -> String:
	for C in Realms.camps:
		if Vector2(C.x + 0.5 - x, C.z + 0.5 - z).length() < radius(C.id): return C.id
	return ""


## where its people sit or stand, from its middle: Vector3(x, which way they face, z)
static func seats(id: String) -> Dictionary:
	if YornCity.has(id): return YornCity.seats(id)
	if YornWar.is_cap(id): return {"ruler": Vector3(0, 0, -6), "nobles": [Vector3(-3, 0, -5.4), Vector3(3, 0, -5.4), Vector3(5.6, -1.2, -2.6)], "captain": Vector3(-5.6, 1.2, -2.6)}   # (a capital without its city)
	return {"captain": Vector3(0, 0, -6)}


## where its soldiers stand guard, in the world
static func guards(id: String) -> Array[Vector2]:
	if YornCity.has(id): return YornCity.guards(id)
	var c := YornWar.at(id); var out: Array[Vector2] = []
	for k in [0, 2, 4, 5, 7, 9]: out.append(c + Shattered.guard_at(k))
	return out


## just outside each way in, in the world
static func gates(id: String) -> Array[Vector2]:
	if YornCity.has(id): return YornCity.gates(id)
	var c := YornWar.at(id); var out: Array[Vector2] = []
	for u in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]: out.append(c + u * 23.0)
	return out


# ---------------------------------------------------------------- an outpost

func _outpost(id: String, n: Node3D, own: String, worn: bool) -> void:
	var K := YornWar.kd(own); var col := Color(str(K.col)); var dirt := 0.45 if worn else 0.25
	var tent: Material = Art.cloth("burlap", col.darkened(dirt)); var pale: Material = Art.cloth("linen", Color(str(K.col2)).lerp(Color("#6a6258"), 0.35 + dirt * 0.5))
	var wood: Material = HouseKit.mat("ladder", Color("#8a7a68"))
	for k in Shattered.tents():   # solid, each open toward the fire
		var q := Shattered.tent_at(k)
		if worn and k % 4 == 1: _heap(n, k, tent); continue
		Shattered.draw_tent(n, Vector3(q.x, 0.0, q.z), 1.5, 2.4, 4, q.y, -Vector2(q.x, q.z).normalized(), tent if k % 3 else pale)
	var P: Dictionary = Shattered.plans.get("c:" + id, {})   # the commander's pavilion: you walk in at its open front
	if not P.is_empty(): Interiors.add("c:" + id, Shattered.draw_pavilion(n, P, 0.0, tent, false, pale))
	for q in [Vector2(-4, -4), Vector2(4, -4), Vector2(-4, 4), Vector2(4, 4), Vector2(0, 18), Vector2(0, -18), Vector2(18, 0), Vector2(-18, 0)]:
		HouseKit._box(n, Vector3(0.18, 4.2, 0.18), Vector3(q.x, 2.1, q.y), wood)
		if absf(q.x) == 4.0: banner(n, own, Vector3(q.x, 3.95, q.y + 0.14), 0.0, 2.4, worn)   # by the fire hang the crown's own banners
		else:
			var fl := MeshInstance3D.new(); fl.mesh = Pavilion.flag(1.4, 0.9); fl.material_override = tent; fl.position = Vector3(q.x + 0.08, 4.1, q.y); n.add_child(fl)
	var fire := OmniLight3D.new(); fire.light_color = Color("#ff9a30"); fire.light_energy = 1.6; fire.omni_range = 9.0; fire.position = Vector3(0, 1.0, 2); n.add_child(fire)
	Interiors.furniture(n, [{"k": "campfire", "size": Vector3(1.29, 0.59, 1.27), "xf": Transform3D(Basis(), Vector3(0, -HomeKit.FLOOR, 2))}])
	Signs.posted(n, "%s\nheld by %s" % [YornWar.hold_name(id), K.n], Vector3(0, 0, 23.0), 0.0, Color(str(K.ink)).lightened(0.35), 4.4)


## nobody holds it: the tents are down in heaps over their poles, the pavilion is burnt to its low walls, the fire is out
func _empty(id: String, n: Node3D) -> void:
	var ash := HouseKit.mat("world/old_timber", Color(0.34, 0.31, 0.29)); var bl := Art.cloth("burlap", Color("#2c2622"))   # charred poles, scorched cloth
	for k in Shattered.tents(): _heap(n, k, bl)
	var P: Dictionary = Shattered.plans.get("c:" + id, {})
	if not P.is_empty(): Shattered.draw_pavilion(n, P, 0.0, bl, true)
	for q in [Vector2(-4, -4), Vector2(4, -4), Vector2(-4, 4), Vector2(4, 4)]: HouseKit._box(n, Vector3(0.18, 2.2, 0.18), Vector3(q.x, 1.1, q.y), ash).rotation.z = 0.3
	var bed := CylinderMesh.new(); bed.top_radius = 0.35; bed.bottom_radius = 0.75; bed.height = 0.16; bed.radial_segments = 20; bed.rings = 4
	var am := MeshInstance3D.new(); am.mesh = WorldArt.rumple(bed, 0.3, 0.4); am.material_override = HouseKit.mat("world/dirt", Color(0.42, 0.41, 0.4)); am.position = Vector3(0, 0.05, 2); n.add_child(am)
	for i in 4: HouseKit._box(n, Vector3(0.1, 0.1, 0.8), Vector3(sin(i * 1.7) * 0.3, 0.13, 2.0 + cos(i * 1.7) * 0.3), ash).rotation = Vector3(0.1, i * 1.7, 0.05)
	Signs.posted(n, "%s\nnobody holds it" % YornWar.hold_name(id), Vector3(0, 0, 23.0), 0.0, Color("#c8beb0"), 4.4)


## a tent's cloth, down in a heap over its poles
func _heap(n: Node3D, k: int, cloth: Material) -> void:
	if not _cloths.has("heap"):
		var cm := CylinderMesh.new(); cm.top_radius = 0.25; cm.bottom_radius = 1.6; cm.height = 0.8; cm.radial_segments = 28; cm.rings = 7
		_cloths.heap = WorldArt.rumple(cm, 0.75, 0.55)
	var q := Shattered.tent_at(k); var cn := MeshInstance3D.new(); cn.mesh = _cloths.heap; cn.material_override = cloth
	cn.position = Vector3(q.x, 0.32, q.z); cn.rotation.y = q.y + k * 1.9; n.add_child(cn)
	for i in 3: HouseKit._box(cn, Vector3(0.08, 1.9, 0.08), Vector3(cos(i * 2.1), 0.2, sin(i * 2.1)) * 0.55, HouseKit.mat("world/old_timber", Color(0.34, 0.31, 0.29))).rotation = Vector3(0.5 + i * 0.25, i * 2.1, 0.4)


# ---------------------------------------------------------------- a crown's banner

## the crown's own banner hanging from a rail: at = the middle of the rail, h = how long the cloth is
static func banner(par: Node3D, k: String, pos: Vector3, yaw: float, h := 2.4, worn := false) -> Node3D:
	var n := Node3D.new(); n.name = "banner_" + k; n.position = pos; n.rotation.y = yaw; par.add_child(n, true)
	var c := MeshInstance3D.new(); c.mesh = _cloth(h); c.material_override = _cloth_mat(k, worn); n.add_child(c)
	HouseKit._box(n, Vector3(h * 0.5 + 0.16, 0.06, 0.06), Vector3(0, 0.03, 0), HouseKit.mat("ladder", Color("#8a7a68")))
	return n


static func _cloth_mat(k: String, worn: bool) -> Material:
	var key := k + ("_worn" if worn else "_clean")
	if not _mats.has(key):
		var d := "res://assets/textures/yorn/banners/%s/" % key; var m := StandardMaterial3D.new()
		m.albedo_texture = load(d + "albedo.png"); m.normal_enabled = true; m.normal_texture = load(d + "normal.png"); m.roughness_texture = load(d + "roughness.png")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.5; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


## a cloth half as wide as it is long, in soft folds that deepen toward its hem
static func _cloth(h: float) -> Mesh:
	if not _cloths.has(h):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nx := 12; var ny := 14; var w := h * 0.5
		for j in ny + 1:
			for i in nx + 1:
				var u := i / float(nx); var v := j / float(ny)
				st.set_uv(Vector2(u, v))
				st.add_vertex(Vector3((u - 0.5) * w * (1.0 - 0.06 * v), -h * v, w * (0.045 * sin(u * 15.0 + v * 1.6) * (0.35 + v) + 0.05 * v * v)))
		for j in ny:
			for i in nx:
				var a := j * (nx + 1) + i
				for q in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]: st.add_index(q)
		st.generate_normals(); st.generate_tangents()
		_cloths[h] = st.commit()
	return _cloths[h]
