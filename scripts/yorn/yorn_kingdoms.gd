## Places the Varrowmark and Saelith building kits. Each kit piece is drawn with one MultiMeshInstance3D per (piece, state),
## so a whole capital is a few dozen draw calls. Materials are triplanar, made from the kit textures by name.
## Usage:
##   var k := YornKingdoms.new(); add_child(k)
##   k.place("varrow_wall", "intact", Transform3D(Basis(), Vector3(0, 0, 0)))   # queue a piece
##   k.build()                                                                   # create the MultiMeshes
##   k.build_layout(YornKingdoms.capital_varrowmark(Vector3.ZERO))               # or a ready-made layout
## States: "intact", "damaged", "burned".  Grid: 2 m.  Quality: set YornKingdoms.tier ("low", "medium", "high").
class_name YornKingdoms
extends Node3D

const KIT := "res://assets/models/yorn/kit/"
const TEX := "res://assets/textures/yorn/kit/"
const GRID := 2.0
static var tier := "medium"
static var _mats := {}
var _queue := {}    # "piece|state" -> Array[Transform3D]

static func material(name: String) -> Material:
	if _mats.has(name): return _mats[name]
	var m := StandardMaterial3D.new()
	var d := TEX + name + "/"
	m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * 0.5
	if tier == "low" and ResourceLoader.exists(d + "potato_512.png"):
		m.albedo_texture = load(d + "potato_512.png")
	else:
		m.albedo_texture = load(d + "albedo.png")
		m.normal_enabled = true; m.normal_texture = load(d + "normal.png")
		m.roughness_texture = load(d + "roughness.png")
		if tier == "high":
			m.ao_enabled = true; m.ao_texture = load(d + "ao.png")
	_mats[name] = m
	return m

static func mesh(piece: String, state := "intact") -> Mesh:
	var scn: PackedScene = load(KIT + piece + "_" + state + ".glb")
	var root := scn.instantiate()
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var m: Mesh = mi.mesh.duplicate()
	for i in m.get_surface_count():
		var nm := String(m.surface_get_material(i).resource_name).get_slice(".", 0) if m.surface_get_material(i) else ""
		if nm != "": m.surface_set_material(i, material(nm))
	root.free()
	return m

func place(piece: String, state: String, xf: Transform3D) -> void:
	var k := piece + "|" + state
	if not _queue.has(k): _queue[k] = []
	_queue[k].append(xf)

func build() -> void:
	for k in _queue:
		var parts: PackedStringArray = k.split("|")
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh(parts[0], parts[1]); mm.instance_count = _queue[k].size()
		for i in mm.instance_count: mm.set_instance_transform(i, _queue[k][i])
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.name = k.replace("|", "_")
		mmi.visibility_range_end = 400.0 if tier != "low" else 220.0
		add_child(mmi)
	_queue.clear()

## layout = Array of [piece, state, Vector3 position, yaw_degrees]
func build_layout(layout: Array) -> void:
	for e in layout:
		place(e[0], e[1], Transform3D(Basis(Vector3.UP, deg_to_rad(e[3])), e[2]))
	build()

static func _ring(out: Array, kit: String, c: Vector3, half: int, state_fn: Callable) -> void:
	## square wall ring of half*2 segments per side (2 m each), corners, gate on the south side
	var wall := kit + ("_wall" if kit == "varrow" else "_palisade")
	for side in 4:
		var yaw := side * 90.0
		var b := Basis(Vector3.UP, deg_to_rad(yaw))
		for i in range(-half, half):
			var p := c + b * Vector3((i + 0.5) * GRID, 0, -half * GRID)
			if side == 2 and abs(i + 0.5) < 2.0: continue   # gap for gate
			out.append([wall, state_fn.call(p), p, yaw])
		out.append([wall + "_corner", state_fn.call(c), c + b * Vector3(-half * GRID, 0, -half * GRID), yaw])
	out.append([kit + "_gate", state_fn.call(c), c + Vector3(0, 0, half * GRID), 180.0])

static func capital_varrowmark(c: Vector3, damage := 0.0) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var st := func(_p): return "intact" if rng.randf() >= damage else ("damaged" if rng.randf() < 0.6 else "burned")
	var out := []
	_ring(out, "varrow", c, 20, st)
	out.append(["varrow_forge_palace", st.call(c), c + Vector3(0, 0, -16), 0.0])
	for t in [Vector3(-38, 0, -38), Vector3(38, 0, -38), Vector3(-38, 0, 38), Vector3(38, 0, 38)]: out.append(["varrow_tower", st.call(c), c + t, 0.0])
	for i in 4: out.append(["varrow_barracks", st.call(c), c + Vector3(-24, 0, -10 + i * 7), 90.0])
	for x in range(-3, 4):
		for z in range(0, 4):
			if abs(x) < 1: continue
			out.append(["varrow_house", st.call(c), c + Vector3(x * 7, 0, 6 + z * 7 + (x % 2) * 1.5), rng.randf_range(-6, 6) + (0.0 if z % 2 else 180.0)])
	for i in 6: out.append(["varrow_farm_plot", "intact", c + Vector3(-30 + i * 12, 0, 60), 0.0])
	return out

static func capital_saelith(c: Vector3, damage := 0.0) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	var st := func(_p): return "intact" if rng.randf() >= damage else ("damaged" if rng.randf() < 0.6 else "burned")
	var out := []
	_ring(out, "saelith", c, 22, st)
	out.append(["saelith_river_palace", st.call(c), c + Vector3(0, 0, -18), 0.0])
	out.append(["saelith_stables", st.call(c), c + Vector3(26, 0, -6), 90.0])
	for i in 4: out.append(["saelith_watchtower", st.call(c), c + Vector3(-40 + i * 26.6, 0, -46), 0.0])
	for i in 24:
		var a := i * TAU / 24.0 + rng.randf() * 0.1; var r := 22.0 + (i % 3) * 7.0
		var piece := "saelith_dome_house" if i % 2 else "saelith_stilt_house"
		out.append([piece, st.call(c), c + Vector3(cos(a) * r, 0, sin(a) * r * 0.8 + 8), rad_to_deg(-a) + 90.0])
	for i in 5: out.append(["saelith_reed_farm", "intact", c + Vector3(-30 + i * 13, 0, 64), 0.0])
	return out

## outposts: "varrow", "saelith", "abandoned", "damaged". A small walled square with a tower and two houses.
static func outpost(c: Vector3, kind: String) -> Array:
	var kit := "saelith" if kind == "saelith" else "varrow"
	var damage: float = {"varrow": 0.0, "saelith": 0.0, "abandoned": 0.45, "damaged": 0.8}[kind]
	var rng := RandomNumberGenerator.new(); rng.seed = int(c.x * 13 + c.z * 7)
	var st := func(_p): return "intact" if rng.randf() >= damage else ("damaged" if rng.randf() < 0.65 else "burned")
	var out := []
	_ring(out, kit, c, 6, st)
	out.append([kit + ("_tower" if kit == "varrow" else "_watchtower"), st.call(c), c + Vector3(-6, 0, -6), 0.0])
	out.append([kit + ("_house" if kit == "varrow" else "_stilt_house"), st.call(c), c + Vector3(5, 0, -5), 0.0])
	out.append([kit + ("_barracks" if kit == "varrow" else "_stables"), st.call(c), c + Vector3(2, 0, 4), 90.0])
	return out
