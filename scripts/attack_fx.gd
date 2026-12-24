class_name AttackFx
extends Node3D
## How attacks look (owner, 23 Dec 2026: "fix some of the NPC enemy effects when they attack, it is ugly and doesn't match").
## Real fire that rolls up into smoke, splinters of ice, spat slime, lightning, holes of void, soul fire, wailing faces,
## cracks and circles that grow on the ground until the blow lands, a searing beam, stone thrown up by a slam. They were
## coloured balls, flat discs and plain rings.
## Every effect is a "play" in data/attack_fx.json, built from layers; an element's colours are its "looks" row, so one
## picture serves them all. Pictures assets/textures/fx (tools/art_kit/scripts/attack_fx_art.py), things assets/models/fx
## (attack_fx_models.py), shaders scripts/fx. Emitters are kept and used again; each quality has its caps ("cap").
## Looks only: nothing here hurts, moves or times anything. g.kit is the one in the game; tests/attackfxshots.gd takes pictures.

const DATA := "res://data/attack_fx.json"
const ART := "res://assets/textures/fx/"
const DIR := "res://assets/models/fx/"
const SHADERS := {"sheet": preload("res://scripts/fx/attack_fx.gdshader"), "sheet_low": preload("res://scripts/fx/attack_fx_low.gdshader"),
	"spark": preload("res://scripts/fx/spark.gdshader"), "bolt": preload("res://scripts/fx/bolt.gdshader"), "beam": preload("res://scripts/fx/beam.gdshader"),
	"mark": preload("res://scripts/fx/ground_mark.gdshader"), "rift": preload("res://scripts/fx/rift.gdshader"), "chunk": preload("res://scripts/fx/chunk.gdshader"),
	"stream": preload("res://scripts/fx/stream.gdshader"), "column": preload("res://scripts/fx/column.gdshader"), "air": preload("res://scripts/fx/air.gdshader")}
const IN_BOLT := {"star": 2, "arc": 3, "halo": 7}   # layers drawn by the bolt shader, and which of its pictures

static var _d := {}
static var _tex := {}
static var _mats := {}
static var _meshes := {}
static var _grow := {}

var g
var _live: Array = []      # emitters at work: {n, t: seconds left, key}
var _idle := {}            # key -> emitters waiting to be used again
var _trails: Array = []    # emitters that follow something: {n, to: the node, key, life}
var _wait: Array = []      # layers that start a moment later
var _marks: Array = []     # marks whose blow has landed: {n, t, stay}
var _spikes: Array = []    # {n, t, T, y}
var _lights: Array = []    # {n, t, T, e, to}
var _airs: Array = []      # {n, m, t, T, R}
var _falls: Array = []     # what is coming down: {n, a, b, t, T, sh ...}
var _streaks: Array = []   # {n: BladeTrail, e: whose, p: which part of it, t}
var _breath := {}          # whose breath (instance id) -> {L: its emitters, t: when it last breathed}
var _rate := 1.0


static func D() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open(DATA, FileAccess.READ)
		var j = JSON.parse_string(f.get_as_text()) if f else null
		_d = j if j is Dictionary else {"looks": {}, "plays": {}, "bolts": {}, "marks": {}, "cap": {}, "sheets": {}, "dust": {}, "own": {}}
	return _d


static func on() -> bool: return bool(D().get("on", true)) and not (D().looks as Dictionary).is_empty()


## 0 Low, 1 Medium, 2 High, 3 Ultra. The game's own setting: Quality.level counts Medium and High as one
static func tier() -> int: return maxi(0, ["potato", "light", "full", "high"].find(str(Settings.S.get("quality", "full"))))


static func cap(k: String) -> float:
	var A: Array = (D().get("cap", {}) as Dictionary).get(k, [1, 1, 1])
	return float(A[tier()])


static func tex(id: String) -> Texture2D:
	if not _tex.has(id): _tex[id] = load(ART + id + ".png") if ResourceLoader.exists(ART + id + ".png") else null
	return _tex[id]


static func _v3(a) -> Vector3: return Vector3(float(a[0]), float(a[1]), float(a[2]))
static func _col(a) -> Color: return Color(float(a[0]), float(a[1]), float(a[2]))


# ---------------------------------------------------------------- which look

## a monster's row in "own": by its water kind ("aq:eel"), its boss name, its model (gate monsters and named bosses borrow a body
## that isn't theirs), then what it holds ("goblin:shaman"), then its body
static func own_of(e) -> Array:
	if e == null or not is_instance_valid(e) or e.get("m") == null: return []
	var O: Dictionary = D().get("own", {})
	var K: Array = []
	if e.has_meta("aq"): K.append("aq:" + str(e.get_meta("aq")))
	K.append(str(e.m.get("name", "")))
	if e.get("look") != null and is_instance_valid(e.look) and e.look.get("id") != null: K.append(str(e.look.id))
	K.append(str(e.m.get("gmodel", "")))
	K.append("%s:%s" % [e.m.get("body", ""), e.get("gear") if e.get("gear") != null else ""])
	K.append(str(e.m.get("body", "")))
	for k in K: if k != "" and O.has(k): return O[k]
	return []


## the look of what this monster throws: its element, else its own ("own" in the data), else plain steel
static func look_of(e) -> String:
	if e == null or not is_instance_valid(e) or e.get("m") == null: return "steel"
	var el := str(e.el_now()) if e.has_method("el_now") else str(e.m.get("el", ""))
	if el != "" and (D().looks as Dictionary).has(el): return el
	var own := own_of(e)
	return str(own[0]) if not own.is_empty() else "steel"


## what a plain magic shot of this monster is: "tx:rock" = one of MonsterGear's things, else a row of "bolts"
static func shot_of(e, el := "") -> String:
	var L: Dictionary = D().get("bolts", {})
	if el != "" and L.has(el): return el
	var own := own_of(e)
	if own.size() > 1: return str(own[1])
	if own.size() == 1 and L.has(own[0]): return str(own[0])
	return "tx:rock"


## where an attack leaves a monster's body, in the world: its mouth, or (how "hand") the far end of what it holds. Its middle when it
## has no such bone. A model whose mouth lies away from that bone says where, as the bone sees it ("mouth" in enemy_models.json)
static func muzzle(e, how := "mouth") -> Vector3:
	var at := Vector3(e.x, Wild.gy(e.x, e.z) + float(e.eye_y(0.0)), e.z)
	if e.get("look") == null or not is_instance_valid(e.look) or not e.look.is_inside_tree(): return at
	var S := e.look.find_children("*", "Skeleton3D", true, false) as Array
	if S.is_empty(): return at
	var sk := S[0] as Skeleton3D
	if how == "hand":
		var gear := sk.find_child("gear", true, false) as Node3D
		if gear != null and gear.is_inside_tree():
			var far := gear.global_position; var best := 0.0
			for mi in gear.find_children("*", "MeshInstance3D", true, false):
				var bb := (mi as MeshInstance3D).get_aabb()
				for c in 8:
					var q: Vector3 = (mi as MeshInstance3D).global_transform * bb.get_endpoint(c); var d := q.distance_to(gear.global_position)
					if d > best: best = d; far = q
			return gear.global_position.lerp(far, 0.85)
	for bn in (D().get("muzzle", {}) as Dictionary).get(how, []):
		var i := sk.find_bone(str(bn))
		if i >= 0: return sk.global_transform * (sk.get_bone_global_pose(i) * _v3(e.look.C.get("mouth", [0, 0, 0])))
	return at


## the colours of a look set on a material
static func _paint(m: ShaderMaterial, lk: String, k := 1.0) -> void:
	var L: Dictionary = (D().looks as Dictionary).get(lk, D().looks.steel)
	for i in 3: m.set_shader_parameter("hot%d" % i, _v3(L.hot[i]))
	m.set_shader_parameter("glow", k)


## dust, chips and smoke take the colour of what you stand on
func ground() -> Color:
	var s: String = g.ambience.surface_for() if g != null and g.get("ambience") != null else "stone"
	return _col((D().dust as Dictionary).get(s, [0.52, 0.48, 0.42]))


func _body(l: Dictionary, lk: String) -> Color:
	var b = l.get("body", (D().looks as Dictionary).get(lk, D().looks.steel).body)
	return ground() if b is String else _col(b)


# ---------------------------------------------------------------- materials and meshes

static func _quad() -> QuadMesh:
	if not _meshes.has("quad"): var q := QuadMesh.new(); q.size = Vector2.ONE; _meshes.quad = q
	return _meshes.quad


## a shot's quad; eight of them, each with its own number in its corners' colour, so the shots of a volley don't burn alike
static func _bolt_quad() -> Mesh:
	var i := randi() % 8
	if not _meshes.has("bolt%d" % i):
		var A := []; A.resize(Mesh.ARRAY_MAX)
		A[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, 1, 0), Vector3(1, 1, 0), Vector3(-1, -1, 0), Vector3(1, -1, 0)])
		A[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])
		var c := Color((i + 0.5) / 8.0, 0, 0, 1.0)
		A[Mesh.ARRAY_COLOR] = PackedColorArray([c, c, c, c])
		A[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 3, 2])
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
		m.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
		_meshes["bolt%d" % i] = m
	return _meshes["bolt%d" % i]


## the meshes inside one of our effect models, by name ("chunk_0" ...); a rough stone drawn here while the file is missing
static func parts(id: String) -> Array:
	if _meshes.has(id): return _meshes[id]
	var L: Array = []
	if ResourceLoader.exists(DIR + id + ".glb"):
		var n: Node = (load(DIR + id + ".glb") as PackedScene).instantiate()
		for mi in n.find_children("*", "MeshInstance3D", true, false): L.append((mi as MeshInstance3D).mesh)
		n.free()
	if L.is_empty():
		for i in 4:
			var s := SphereMesh.new(); s.radius = 0.1; s.height = 0.16; s.radial_segments = 5; s.rings = 2; L.append(s)
	_meshes[id] = L
	return L


## the material of a layer: shared by every emitter that looks the same
func _mat(l: Dictionary, lk: String) -> ShaderMaterial:
	var s := str(l.s); lk = str(l.get("look", lk))
	var b := _body(l, lk)
	var low := tier() == 0
	var key := "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [s, lk, b.to_html(), l.get("cover", 1.0), l.get("len", 0), l.get("solid", 0), l.get("glow", 1.0), low, l.get("upright", false)]
	if _mats.has(key): return _mats[key]
	var m := ShaderMaterial.new()
	if s in ["chunk", "bit"]:
		m.shader = SHADERS.chunk
		m.set_shader_parameter("body", b if s == "bit" or l.get("ice", false) else b * 0.8)
		m.set_shader_parameter("flow", tex("flow"))
		if s == "chunk" and lk in ["fire", "void"]: m.set_shader_parameter("burn", _v3(D().looks[lk].hot[1]))
		if l.get("ice", false): m.set_shader_parameter("burn", _v3(D().looks[lk].hot[1]) * 0.35)
	elif s == "spark":
		m.shader = SHADERS.spark
		m.set_shader_parameter("len", float(l.get("len", 4.0))); m.set_shader_parameter("solid", float(l.get("solid", 0.0)))
		m.set_shader_parameter("body", b)
	elif IN_BOLT.has(s):
		m.shader = SHADERS.bolt
		m.set_shader_parameter("style", int(IN_BOLT[s])); m.set_shader_parameter("tail", 0.0)
		m.set_shader_parameter("flow", tex("flow")); m.set_shader_parameter("bolts", tex("bolts"))
	elif s in ["pillar", "strike"]:
		m.shader = SHADERS.column
		m.set_shader_parameter("kind", 0 if s == "pillar" else 1); m.set_shader_parameter("wide", 0.24 if s == "pillar" else 0.2)
		m.set_shader_parameter("flow", tex("flow")); m.set_shader_parameter("bolts", tex("bolts"))
	else:
		var S: Array = (D().sheets as Dictionary).get(s, [4, 4, 1.5])
		m.shader = SHADERS.sheet_low if low else SHADERS.sheet
		m.set_shader_parameter("sheet", tex(s)); m.set_shader_parameter("grid", Vector2(float(S[0]), float(S[1])))
		m.set_shader_parameter("body", b); m.set_shader_parameter("cover", float(l.get("cover", 1.0)))
		m.set_shader_parameter("upright", 1.0 if l.get("upright", false) else 0.0)
	_paint(m, lk, float(l.get("glow", 1.0)))
	_mats[key] = m
	return m


static func _curve(k: String) -> Curve:
	if _grow.has(k): return _grow[k]
	var c := Curve.new()
	match k:
		"puff": c.add_point(Vector2(0, 0.4), 0, 2.2); c.add_point(Vector2(0.4, 0.86)); c.add_point(Vector2(1, 1.0))
		"shrink": c.add_point(Vector2(0, 1.0)); c.add_point(Vector2(1, 0.12))
		"pop": c.add_point(Vector2(0, 0.35), 0, 5.0); c.add_point(Vector2(0.3, 1.0)); c.add_point(Vector2(1, 0.55))
		"breath": c.add_point(Vector2(0, 0.12)); c.add_point(Vector2(0.55, 0.85)); c.add_point(Vector2(1, 1.0))
		"gone": c.add_point(Vector2(0, 1.0)); c.add_point(Vector2(0.75, 1.0)); c.add_point(Vector2(1, 0.0))
		_: c = null
	_grow[k] = c
	return c


static func _fade(a: float, b: float) -> Gradient:
	var k := "f%.2f_%.2f" % [a, b]
	if not _grow.has(k):
		var G := Gradient.new()
		G.offsets = PackedFloat32Array([0.0, maxf(a, 0.001), clampf(1.0 - b, a + 0.002, 0.999), 1.0])
		G.colors = PackedColorArray([Color(1, 1, 1, 0.0 if a > 0.0 else 1.0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0.0 if b > 0.0 else 1.0)])
		_grow[k] = G
	return _grow[k]


# ---------------------------------------------------------------- emitters

func _make(l: Dictionary, lk: String) -> CPUParticles3D:
	var s := str(l.s)
	var p := CPUParticles3D.new()
	p.emitting = false; p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.mesh = parts("chunks").pick_random() if s == "chunk" else (parts("bone_burst").pick_random() if s == "bit" else _quad())
	p.material_override = _mat(l, lk)
	var n := int(l.get("n", 1)); if n > 1: n = maxi(1, roundi(n * cap("n")))
	p.amount = n
	var lf: Array = l.get("life", [0.5, 0.5])
	p.lifetime = float(lf[1]); p.lifetime_randomness = 1.0 - float(lf[0]) / float(lf[1])
	var going: bool = l.get("go", false) or l.has("long")
	p.one_shot = not going; p.explosiveness = 0.0 if going else 1.0
	match str(l.get("dir", "ball")):
		"ring": p.direction = Vector3.RIGHT; p.spread = 180.0; p.flatness = 1.0
		"ball": p.direction = Vector3.UP; p.spread = 180.0
		_: p.direction = Vector3.UP; p.spread = float(l.get("cone", 20.0))   # up; fwd is up in the turned node's own space
	p.gravity = Vector3(0, float(l.get("g", 0.0)), 0)
	var dm := float(l.get("damp", 0.0)); p.damping_min = dm * 0.8; p.damping_max = dm * 1.2
	if l.has("pull"): p.radial_accel_min = -float(l.pull); p.radial_accel_max = -float(l.pull)
	if s == "spark": p.particle_flag_align_y = true
	if l.get("spin", false): p.angle_min = -180.0; p.angle_max = 180.0; p.angular_velocity_min = -30.0; p.angular_velocity_max = 30.0
	elif s in ["blast", "splash"]: p.angle_min = -14.0; p.angle_max = 14.0
	elif s == "flame": p.angle_min = -25.0; p.angle_max = 25.0
	var an: Array = l.get("anim", [0.0, 1.0])   # which part of its sheet's frames it runs through
	p.anim_offset_min = float(an[0]); p.anim_offset_max = float(an[0]) + (0.06 if l.has("anim") else 0.0)
	p.anim_speed_min = float(an[1]) - float(an[0]); p.anim_speed_max = p.anim_speed_min
	var gr := str(l.get("grow", "gone" if s in ["chunk", "bit"] else "flat"))
	p.scale_amount_curve = _curve(gr)
	var f: Array = l.get("fade", {"smoke": [0.08, 0.55], "flame": [0.08, 0.4], "halo": [0.0, 0.7], "star": [0.1, 0.6], "arc": [0.0, 0.3], "spark": [0.0, 1.0]}.get(s, [0.0, 0.0]))
	p.color_ramp = _fade(float(f[0]), float(f[1]))
	if s in ["smoke", "blast"]: p.draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	p.extra_cull_margin = 2.0
	return p


## sizes, speeds and spread for this one: k = how big
func _fit(p: CPUParticles3D, l: Dictionary, k: float) -> void:
	var s := str(l.s)
	var fit := 1.0
	if (D().sheets as Dictionary).has(s): fit = float(D().sheets[s][2])
	var sz: Array = l.get("size", [0.5, 0.5])
	p.scale_amount_min = float(sz[0]) * fit * k; p.scale_amount_max = float(sz[1]) * fit * k
	var v: Array = l.get("v", [0.0, 0.0])
	var kv := sqrt(k)
	p.initial_velocity_min = float(v[0]) * kv; p.initial_velocity_max = float(v[1]) * kv
	var r := float(l.get("r", 0.0)) * k
	if r <= 0.0: p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
	elif l.has("pull"): p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE; p.emission_sphere_radius = r
	elif str(l.get("dir", "")) in ["up", "ring"]:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING; p.emission_ring_axis = Vector3.UP; p.emission_ring_height = 0.02
		p.emission_ring_radius = r; p.emission_ring_inner_radius = 0.0
	else: p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = r


func _take(key: String, l: Dictionary, lk: String) -> CPUParticles3D:
	var L: Array = _idle.get(key, [])
	if not L.is_empty(): return L.pop_back()
	var p := _make(l, lk)
	add_child(p)
	return p


func _give(key: String, p: CPUParticles3D) -> void:
	p.emitting = false; p.visible = false
	if not _idle.has(key): _idle[key] = []
	if (_idle[key] as Array).size() < 10: _idle[key].append(p)
	else: p.queue_free()


func _key(nm: String, i: int, lk: String, l: Dictionary) -> String:
	return "%s/%d|%s|%d|%s" % [nm, i, lk, tier(), _body(l, lk).to_html(false) if l.get("body") is String or lk == "stone" or str(l.s) == "chunk" else ""]


## play an effect where it happens. at: x, height over the ground, z. o: look (an element), k (how big; 1 = made for about
## a metre), basis (which way "fwd" points: its Y), quiet (no sound), world (at is a true position already)
func play(nm: String, at: Vector3, o := {}) -> void:
	if not on(): return
	var lk := str(o.get("look", "fire"))
	var P: Dictionary = (D().plays as Dictionary).get(nm + ":" + lk, (D().plays as Dictionary).get(nm, {}))
	if P.is_empty(): return
	var k := float(o.get("k", 1.0))
	if not o.get("world", false): at.y += Wild.gy(at.x, at.z)
	var d := _far(at)
	if P.has("snd") and not o.get("quiet", false): sound(str(P.snd[0]), at, float(P.snd[1]) + 20.0 * log(clampf(k, 0.4, 2.0)) / log(10.0) * 0.5)
	if P.has("shake") and g != null: g.shake(float(P.shake) * minf(1.3, sqrt(k)) * clampf(1.2 - d / 14.0, 0.0, 1.0))
	if d > cap("far"): return
	var L: Array = P.get("L", [])
	for i in L.size():
		var l: Dictionary = L[i]
		if int(l.get("q", 0)) > tier(): continue
		if float(l.get("wait", 0.0)) > 0.0: _wait.append({"t": float(l.wait), "nm": nm, "i": i, "l": l, "lk": lk, "at": at, "k": k, "b": o.get("basis")})
		else: _go(nm, i, l, lk, at, k, o.get("basis"))
	if P.has("light"): light(at + Vector3(0, 0.5 * k, 0), lk, float(P.light[0]), float(P.light[1]) * sqrt(k), float(P.light[2]))
	if P.has("air"): air(at + Vector3(0, 0.14, 0), float(P.air[0]) * k, float(P.air[1]))


## the same, t seconds from now
func later(t: float, nm: String, at: Vector3, o := {}) -> void:
	if not on(): return
	_wait.append({"t": t, "nm": nm, "at": at, "o": o, "play": true})


## a play run along the ground from a to b in T seconds: dust and stones where a blow travels, feet that skid
func run(nm: String, a: Vector3, b: Vector3, T: float, o := {}) -> void:
	var n := clampi(roundi(Vector2(b.x - a.x, b.z - a.z).length() / float(o.get("step", 0.9))), 1, 12)
	for i in n: later(T * (i + 1) / n, nm, a.lerp(b, (i + 1.0) / n), o)


func _go(nm: String, i: int, l: Dictionary, lk: String, at: Vector3, k: float, b) -> void:
	if _live.size() >= int(cap("live")): return
	var key := _key(nm, i, lk, l)
	var p := _take(key, l, lk)
	p.basis = b if b is Basis and str(l.get("dir", "")) == "fwd" else Basis.IDENTITY   # dust still spreads level
	p.position = at + Vector3(0, float(l.get("y", 0.0)) * k, 0)
	_fit(p, l, k)
	p.visible = true; p.speed_scale = _rate
	p.restart(); p.emitting = true
	_live.append({"n": p, "t": p.lifetime + 0.08, "key": key, "long": float(l.get("long", 0.0))})


func _far(at: Vector3) -> float:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	return c.global_position.distance_to(at) if c != null else 0.0


## a fight sound (assets/sounds/fight) from where it happens
func sound(nm: String, at: Vector3, vol := -6.0, pitch := 1.0) -> void:
	if SoundBank.has("fight", nm): Sfx.play_at("fight", nm, at, vol, pitch * randf_range(0.95, 1.05), 40.0)


# ---------------------------------------------------------------- what follows something: a shot's trail, a burning pool

## the play `nm` comes out of node n for as long as n lives; what it has already let go stays behind it
## (T: or only that many seconds)
func follow(n: Node3D, nm: String, lk: String, k := 1.0, T := 1e9) -> void:
	var P: Dictionary = (D().plays as Dictionary).get(nm, {})
	if P.is_empty() or _trails.size() >= maxi(int(cap("trails")), 6 if P.get("must", false) else 0): return   # (a patch that burns you shows it on Low too)
	var L: Array = P.get("L", [])
	for i in L.size():
		var l: Dictionary = L[i]
		if int(l.get("q", 0)) > tier(): continue
		var key := _key(nm, i, lk, l)
		var p := _take(key, l, lk)
		_fit(p, l, k)
		p.basis = Basis.IDENTITY; p.position = _where(n) + Vector3(0, float(l.get("y", 0.0)) * k, 0)
		p.visible = true; p.speed_scale = _rate; p.restart(); p.emitting = true
		_trails.append({"n": p, "to": n, "key": key, "y": float(l.get("y", 0.0)) * k, "t": T})


func _where(n: Node3D) -> Vector3: return n.global_position if n.is_inside_tree() else n.position


## fire (or frost, or void) pours out of a mouth for as long as this is called every frame
func breath(who: Object, from: Vector3, dir: Vector3, lk := "fire", k := 1.0, reach := 6.5) -> void:
	if not on(): return
	var id := who.get_instance_id()
	var B: Dictionary = _breath.get(id, {})
	if B.is_empty():
		B = {"L": [], "t": 0.0, "age": 0.0, "s": _stream(lk, k)}
		var L: Array = (D().plays.get("breath:" + lk, D().plays.breath) as Dictionary).L
		for i in L.size():
			var l: Dictionary = L[i]
			if int(l.get("q", 0)) > tier(): continue
			var key := _key("breath:" + lk, i, lk, l)
			var p := _take(key, l, lk)
			_fit(p, l, k); p.visible = true; p.position = from; p.restart(); p.emitting = true
			B.L.append({"n": p, "key": key})
		_breath[id] = B
	B.t = 0.0
	var b := _along(dir)
	for x in B.L: x.n.position = from; x.n.basis = b
	aim(B.s, from, from + dir.normalized() * reach)
	if tier() > 0 and Engine.get_process_frames() % 4 == 0: light(from + dir * 1.6, lk, 3.0, 6.0, 0.16)


func _stream(lk: String, k: float) -> MeshInstance3D:
	var S: Dictionary = (D().get("streams", {}) as Dictionary).get(lk, {})
	var n := MeshInstance3D.new(); n.mesh = _ribbon(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.extra_cull_margin = 3.0
	var m := ShaderMaterial.new(); m.shader = SHADERS.stream; m.set_shader_parameter("flow", tex("flow")); m.set_shader_parameter("width", 0.85 * k)
	m.set_shader_parameter("warmth", float(S.get("warmth", 0.6))); m.set_shader_parameter("body", _body({}, lk)); m.set_shader_parameter("front", 0.0)
	_paint(m, lk); n.material_override = m; add_child(n)
	return n


static func _along(dir: Vector3) -> Basis:
	var y := dir.normalized() if dir.length() > 0.001 else Vector3.UP
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))


# ---------------------------------------------------------------- shots

## a shot with nothing solid to it, ready to fly (MonsterGear.fly turns its Y along its flight): fire, a splinter of ice, a glob,
## lightning, a hole of void, a lance of light, soul fire, a screaming face ("bolts" in the data)
func bolt(kind: String, sz := 1.0) -> Node3D:
	var B: Dictionary = (D().bolts as Dictionary).get(kind, D().bolts.fire)
	var lk := str(B.get("look", kind))
	var root := Node3D.new()
	root.set_meta("face", true); root.set_meta("spin", 0.0); root.set_meta("bolt", kind)
	var q := MeshInstance3D.new(); q.mesh = _bolt_quad(); q.scale = Vector3.ONE * float(B.get("size", 0.3))
	var key := "bolt|" + kind
	if not _mats.has(key):
		var m := ShaderMaterial.new(); m.shader = SHADERS.bolt
		m.set_shader_parameter("style", int(B.q)); m.set_shader_parameter("tail", float(B.get("tail", 3.0))); m.set_shader_parameter("spd", float(B.get("spd", 1.0)))
		m.set_shader_parameter("flow", tex("flow")); m.set_shader_parameter("bolts", tex("bolts")); m.set_shader_parameter("wail", tex("wail"))
		_paint(m, lk)
		_mats[key] = m
	q.material_override = _mats[key]
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.extra_cull_margin = 3.0
	root.add_child(q)
	if B.has("model"):
		var md := thing(str(B.model), lk)
		if md != null:
			md.scale = Vector3.ONE * float(B.get("len", 0.5)) / _long(str(B.model), md)
			root.add_child(md)
	if B.has("trail"): root.tree_entered.connect(func(): _hang.call_deferred(root, str(B.trail), lk, sz, float(B.get("light", 0.0))), CONNECT_ONE_SHOT)
	return root


func _hang(n: Node3D, nm: String, lk: String, k: float, lt: float) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree() or _far(n.global_position) > cap("far"): return
	follow(n, nm, lk, k)
	if lt > 0.0 and _lights.size() < int(cap("lights")): light(n.global_position, lk, lt, 3.2, 9.0, n)


## one of our effect models with its slots dressed: stone in the ground's colour, ice, slime and silk in their own, the glow in the look's
func thing(id: String, lk := "stone") -> Node3D:
	if not ResourceLoader.exists(DIR + id + ".glb"): return null
	var n: Node3D = (load(DIR + id + ".glb") as PackedScene).instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(s)
			m.set_surface_override_material(s, _slot(str(sm.resource_name).to_lower() if sm != null else "stone", lk))
	return n


func _slot(nm: String, lk: String) -> Material:
	nm = nm.get_slice(".", 0)
	if nm in ["wood", "iron", "bone"]: return PropKit._mat(nm, Color.WHITE, {})
	var b := ground() if nm == "stone" else Color.WHITE
	var key := "slot|%s|%s|%s" % [nm, lk, b.to_html(false)]
	if _mats.has(key): return _mats[key]
	var L: Dictionary = (D().looks as Dictionary).get(lk, D().looks.steel)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true; m.roughness = 0.9
	var hot := _v3(L.hot[1])
	match nm:
		"stone": m.albedo_color = b * 0.85; m.albedo_color.a = 1.0
		"ice":
			m.albedo_color = Color(0.62, 0.8, 0.92, 0.86); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = 0.08; m.metallic_specular = 0.9
			m.rim_enabled = true; m.rim = 0.9; m.rim_tint = 0.2; m.emission_enabled = true; m.emission = Color(0.08, 0.24, 0.38); m.cull_mode = BaseMaterial3D.CULL_BACK
		"slime":
			var c := _col(L.body)
			m.albedo_color = Color(c.r, c.g, c.b, 0.9); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = 0.06; m.metallic_specular = 0.8
			m.rim_enabled = true; m.rim = 0.7; m.rim_tint = 0.5; m.emission_enabled = true; m.emission = Color(hot.x, hot.y, hot.z) * 0.25
		"silk": m.albedo_color = Color(0.88, 0.87, 0.82); m.roughness = 0.6; m.rim_enabled = true; m.rim = 0.6; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"brass": m.albedo_color = Color(0.62, 0.45, 0.2); m.metallic = 0.7; m.roughness = 0.42
		_:   # ember and glow: the look's own light
			m.albedo_color = Color.BLACK; m.emission_enabled = true; m.emission = Color(hot.x, hot.y, hot.z); m.emission_energy_multiplier = 1.6
	_mats[key] = m
	return m


static func _long(id: String, n: Node3D) -> float:
	if not _meshes.has("long|" + id):
		var b := AABB(); var first := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = (mi as MeshInstance3D).transform * (mi as MeshInstance3D).get_aabb()
			b = a if first else b.merge(a); first = false
		_meshes["long|" + id] = maxf(0.05, b.get_longest_axis_size())
	return _meshes["long|" + id]


# ---------------------------------------------------------------- the ground

## a mark on the ground (MeshInstance3D, UV 1 = the edge at R metres). Draw it on with show_k(n, 0..1) until the blow lands, then
## landed(n): its light dies and it stays a while. Freeing it at any time is fine.
func mark(kind: String, x: float, z: float, R: float, lk := "stone", o := {}) -> MeshInstance3D:
	var M: Dictionary = (D().marks as Dictionary).get(kind, D().marks.crack)
	var mi := MeshInstance3D.new()
	mi.mesh = _patch(x, z, R * 1.06)
	mi.position = Vector3(x, Wild.gy(x, z) + 0.035 + randf() * 0.012, z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new(); m.shader = SHADERS.mark
	m.set_shader_parameter("marks", tex("marks")); m.set_shader_parameter("flow", tex("flow"))
	m.set_shader_parameter("cell", int(M.c)); m.set_shader_parameter("R", R)
	m.set_shader_parameter("body", _col(M.body) if M.has("body") else _body({}, lk) * float(M.get("k", 1.0)))
	m.set_shader_parameter("heat", float(M.get("heat", 1.0)))
	m.set_shader_parameter("edge", float(o.get("edge", M.get("edge", 0.5)))); m.set_shader_parameter("fill", float(o.get("fill", M.get("fill", 0.4))))
	m.set_shader_parameter("turn", randf() * TAU if kind != "rune" else randf() * 0.6); m.set_shader_parameter("spin", float(M.get("spin", 0.0)))
	m.set_shader_parameter("shade", float(M.get("shade", 0.0)))
	m.set_shader_parameter("show", 0.0); m.set_shader_parameter("front", float(M.get("front", 1.0))); m.set_shader_parameter("zoom", float(M.get("zoom", 1.0)))
	_paint(m, lk if lk != "stone" else str(o.get("warn", "warn")))
	if lk == "stone": m.set_shader_parameter("heat", 0.0)
	mi.material_override = m
	mi.set_meta("stay", float(M.get("stay", 1.0)))
	add_child(mi)
	return mi


static func show_k(n: Node3D, k: float) -> void:
	(n.material_override as ShaderMaterial).set_shader_parameter("show", clampf(k, 0.0, 1.0))


## the blow has landed (or never came: hit false): the warning goes, what it did to the ground stays and fades
func landed(n: MeshInstance3D, hit := true) -> void:
	var m := n.material_override as ShaderMaterial
	m.set_shader_parameter("edge", 0.0); m.set_shader_parameter("fill", 0.0)
	if hit: m.set_shader_parameter("show", 1.0)
	if n.get_parent() != self: n.reparent(self)
	_marks.append({"n": n, "t": 0.0, "stay": float(n.get_meta("stay", 1.0)) if hit else 0.25, "h": float(m.get_shader_parameter("heat")) if m.get_shader_parameter("heat") != null else 1.0})


## a patch of the ground itself, so a mark lies on a slope and never floats or sinks
static func _patch(x: float, z: float, R: float) -> Mesh:
	var flat := Wild.active == null
	if not flat:
		var h := Wild.gy(x, z); flat = true
		for i in 8:
			var a := i * TAU / 8.0
			if absf(Wild.gy(x + cos(a) * R, z + sin(a) * R) - h) > 0.012: flat = false; break
	var n := 1 if flat else clampi(ceili(2.0 * R / 0.4), 4, 18)
	var key := "patch%.2f" % R
	if flat and _meshes.has(key): return _meshes[key]
	var A := []; A.resize(Mesh.ARRAY_MAX)
	var V := PackedVector3Array(); var U := PackedVector2Array(); var N := PackedVector3Array(); var I := PackedInt32Array()
	var h0 := 0.0 if flat else Wild.gy(x, z)
	for j in n + 1:
		for i in n + 1:
			var u := Vector2(i, j) / float(n) * 2.0 - Vector2.ONE
			V.append(Vector3(u.x * R, 0.0 if flat else Wild.gy(x + u.x * R, z + u.y * R) - h0, u.y * R)); U.append(u * 1.06); N.append(Vector3.UP)
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			I.append_array(PackedInt32Array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]))
	A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_NORMAL] = N; A[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
	if flat: _meshes[key] = m
	return m


## something bursts up out of the ground and sinks back: "spike_stone", "spike_ice", "spike_bone". h: how tall
func spike(id: String, x: float, z: float, h: float, lk := "stone", T := 0.75) -> void:
	if _far(Vector3(x, Wild.gy(x, z), z)) > cap("far"): return
	var n := thing(id, lk)
	if n == null: return
	n.position = Vector3(x, Wild.gy(x, z) - h, z)
	n.rotation = Vector3(randf_range(-0.16, 0.16), randf() * TAU, randf_range(-0.16, 0.16))
	n.scale = Vector3(h * randf_range(0.85, 1.1), h, h * randf_range(0.85, 1.1))
	add_child(n)
	_spikes.append({"n": n, "t": 0.0, "T": T, "y": Wild.gy(x, z), "h": h})


## something heavy comes down on x, z in T seconds ("meteor", "chunks", "ice_shard"...): its shadow grows on the ground, then it breaks
## there. o: look, k (how big), h (from how high), slant (metres it comes from the side), mark: false when the caller draws its own,
## end: the play it ends in
func drop(id: String, x: float, z: float, T: float, o := {}) -> void:
	if not on(): return
	var lk := str(o.get("look", "stone")); var k := float(o.get("k", 1.0)); var y := Wild.gy(x, z)
	var n: Node3D = null
	if id == "chunks":
		n = Node3D.new(); var mi := MeshInstance3D.new(); mi.mesh = parts(id).pick_random(); mi.material_override = _slot("stone", lk)
		mi.scale = Vector3.ONE * k / maxf(0.02, mi.mesh.get_aabb().get_longest_axis_size()); n.add_child(mi)
	else:
		n = thing(id, lk)
		if n == null: n = bolt(lk if (D().bolts as Dictionary).has(lk) else "fire", k * 1.6)
		else: n.scale = Vector3.ONE * k / _long(id, n); n.set_meta("face", true)   # its tip leads (MonsterGear.fly)
	var h := float(o.get("h", 7.0)); var a := randf() * TAU; var sl := float(o.get("slant", 0.0))
	n.position = Vector3(x + cos(a) * sl, y + h, z + sin(a) * sl); add_child(n)
	var sh: MeshInstance3D = null
	if o.get("mark", true): sh = mark("shade", x, z, maxf(0.5, k * 0.8), "stone")
	_falls.append({"n": n, "a": n.position, "b": Vector3(x, y + k * 0.2, z), "t": 0.0, "T": T, "sh": sh, "lk": lk, "k": k, "end": str(o.get("end", "blast" if lk != "stone" else "slam")), "w": Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4)), "tail": false})


## a crack that runs through the ground from a to b, w metres across: show_k(n, 0..1) lets it run, landed(n) lets it cool and close
func rift(ax: float, az: float, bx: float, bz: float, w := 0.8, lk := "stone") -> MeshInstance3D:
	var d := Vector2(bx - ax, bz - az); var L := maxf(0.2, d.length()); d /= L
	var n := clampi(ceili(L / 0.5), 2, 40)
	var A := []; A.resize(Mesh.ARRAY_MAX)
	var V := PackedVector3Array(); var U := PackedVector2Array(); var N := PackedVector3Array(); var I := PackedInt32Array()
	var y0 := Wild.gy(ax, az)
	for i in n + 1:
		var c := Vector2(ax, az) + d * (L * i / n)
		for s in [-1.0, 0.0, 1.0]:
			var q: Vector2 = c + Vector2(-d.y, d.x) * w * 0.5 * s
			V.append(Vector3(q.x - ax, Wild.gy(q.x, q.y) - y0, q.y - az)); U.append(Vector2(s, float(i) / n)); N.append(Vector3.UP)
		if i < n:
			var b := i * 3
			for j in 2: I.append_array(PackedInt32Array([b + j, b + j + 1, b + j + 3, b + j + 1, b + j + 4, b + j + 3]))
	A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_NORMAL] = N; A[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
	var mi := MeshInstance3D.new(); mi.mesh = am; mi.position = Vector3(ax, y0 + 0.04, az); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new(); m.shader = SHADERS.rift; m.set_shader_parameter("flow", tex("flow")); m.set_shader_parameter("size", Vector2(w, L))
	m.set_shader_parameter("seed", randf() * 10.0); m.set_shader_parameter("show", 0.0); m.set_shader_parameter("body", _body({}, "stone"))
	_paint(m, lk if lk != "stone" else "warn")
	m.set_shader_parameter("heat", 0.0 if lk == "stone" else 1.0); m.set_shader_parameter("edge", 0.8)
	mi.material_override = m; mi.set_meta("stay", 3.0); add_child(mi)
	return mi


## the streak its weapon or claws leave for the next T seconds, drawn from where they really are ("claws" in the data, by model or body)
func streak(e, T := 0.5, lk := "") -> void:
	if tier() == 0 and _streaks.size() >= 2 or e == null or not is_instance_valid(e) or e.get("look") == null or not is_instance_valid(e.look): return
	var S := e.look.find_children("*", "Skeleton3D", true, false) as Array
	if S.is_empty(): return
	var sk := S[0] as Skeleton3D
	var P: Array = []   # [a node or a bone, its inner point, its outer point] in that node's own space
	var B := blade(e)
	if not B.is_empty(): P.append(B)
	elif sk.find_child("gear", true, false) == null:
		var C: Dictionary = D().get("claws", {})
		for bn in C.get(str(e.look.get("id")), C.get(str(e.m.get("body", "")), [])):
			var i := sk.find_bone(str(bn))
			if i >= 0: P.append([sk, i, 0.0])
	for x in P:
		var tr := BladeTrail.new(); tr.smooth = true; tr.top_level = true
		if lk != "": var h: Array = D().looks[lk].hot[2]; tr.col = Color(minf(1.0, h[0]), minf(1.0, h[1]), minf(1.0, h[2]))
		add_child(tr)
		_streaks.append({"n": tr, "e": e, "p": x, "t": T, "w": maxf(0.05, float(e.m.get("s", 1.0)) * 0.09), "last": null})


## the weapon in its hand: [its node, where its cutting half begins, its far end] in the node's own space ([] = empty hands)
func blade(e) -> Array:
	var gear: Node3D = e.look.find_child("gear", true, false) as Node3D if e.get("look") != null and is_instance_valid(e.look) else null
	if gear == null or not gear.is_inside_tree(): return []
	var box := AABB(); var first := true; var inv := gear.global_transform.affine_inverse()
	for mi in gear.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (inv * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb); first = false
	if first: return []
	var ax := box.get_longest_axis_index(); var c := box.get_center(); var lo := c; var hi := c
	lo[ax] = box.position[ax]; hi[ax] = box.end[ax]
	if lo.length() > hi.length(): var q := lo; lo = hi; hi = q      # the hand is at the node's own middle: the far end cuts
	return [gear, lo.lerp(hi, 0.55), hi]


func _streak_tick(x: Dictionary, dt: float) -> void:
	var tr: BladeTrail = x.n
	if x.t > 0.0 and is_instance_valid(x.e) and is_instance_valid(x.p[0]) and (x.p[0] as Node).is_inside_tree():
		var a: Vector3; var b: Vector3
		if x.p[0] is Skeleton3D:
			var t: Transform3D = (x.p[0] as Skeleton3D).global_transform * (x.p[0] as Skeleton3D).get_bone_global_pose(int(x.p[1]))
			b = t.origin; a = b + Vector3(0, float(x.w), 0)
		else:
			var t: Transform3D = (x.p[0] as Node3D).global_transform
			a = t * (x.p[1] as Vector3); b = t * (x.p[2] as Vector3)
		var v := 0.0 if x.last == null or dt <= 0.0 else (b - (x.last as Vector3)).length() / dt
		tr.push(a, b, BladeTrail.strength(v)); x.last = b
	tr.tick(dt)


# ---------------------------------------------------------------- light, air, beams

## a light that dies in T seconds; `to`: it goes with this node instead, until the node is gone
func light(at: Vector3, lk: String, e: float, r: float, T: float, to = null) -> void:
	if _lights.size() >= int(cap("lights")): return
	var l := OmniLight3D.new(); l.shadow_enabled = false; l.omni_range = r; l.light_energy = e; l.light_specular = 0.2
	l.light_color = Color(str((D().looks as Dictionary).get(lk, D().looks.steel).light)); l.position = at
	add_child(l)
	_lights.append({"n": l, "t": 0.0, "T": T, "e": e, "to": to, "has": to != null})


## a ring of struck air running out over the ground; o: face (it stands across this direction instead), v (metres a second it
## flies that way), rings, power
func air(at: Vector3, R: float, T: float, o := {}) -> void:
	if _airs.size() >= int(cap("airs")): return
	var mi := MeshInstance3D.new(); mi.mesh = _quad(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var f: Vector3 = o.get("face", Vector3.ZERO)
	mi.basis = _along(f) * Basis(Vector3.RIGHT, -PI / 2.0) if f != Vector3.ZERO else Basis(Vector3.RIGHT, -PI / 2.0)
	mi.position = at
	var m := ShaderMaterial.new(); m.shader = SHADERS.air; m.set_shader_parameter("flow", tex("flow")); m.set_shader_parameter("rings", float(o.get("rings", 1.0)))
	mi.material_override = m; add_child(mi)
	_airs.append({"n": mi, "m": m, "t": 0.0, "T": T, "R": R, "b": mi.basis, "v": f.normalized() * float(o.get("v", 0.0)) if f != Vector3.ZERO else Vector3.ZERO, "p": float(o.get("power", 1.0))})
	mi.scale = Vector3.ONE * 0.1


## a shriek or a roar: rings of bent air fly out of a mouth and widen (true positions)
func scream(from: Vector3, dir: Vector3, R := 1.2, T := 0.45, n := 3) -> void:
	for i in n:
		var o := {"face": dir, "v": 9.0, "power": 1.0 - i * 0.2}
		if i == 0: air(from, R, T, o)
		else: _wait.append({"t": i * 0.09, "air": true, "at": from, "R": R * (1.0 - i * 0.12), "T": T, "o": o})


## a strip along Y from 0 to 1, turned to you by its shader
static func _ribbon() -> Mesh:
	if not _meshes.has("beam"):
		var A := []; A.resize(Mesh.ARRAY_MAX)
		var V := PackedVector3Array(); var U := PackedVector2Array(); var I := PackedInt32Array()
		for i in 13:
			for s in 2: V.append(Vector3(s - 0.5, i / 12.0, 0)); U.append(Vector2(s, i / 12.0))
			if i < 12: I.append_array(PackedInt32Array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2]))
		A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_INDEX] = I
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); _meshes.beam = am
	return _meshes.beam


## a lance of light from a to b, in the world. While it is aimed: beam_k(n, 0..1); then beam_fire(n)
func beam(a: Vector3, b: Vector3, lk := "ray", w := 0.34) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = _ribbon(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.extra_cull_margin = 2.0
	var m := ShaderMaterial.new(); m.shader = SHADERS.beam; m.set_shader_parameter("flow", tex("flow")); m.set_shader_parameter("width", w); m.set_shader_parameter("power", 0.0)
	_paint(m, lk); mi.material_override = m
	mi.set_meta("look", lk)
	aim(mi, a, b); add_child(mi)
	return mi


static func aim(n: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	n.position = a
	var B := _along(d); n.basis = Basis(B.x, B.y * maxf(0.05, d.length()), B.z)


static func beam_k(n: Node3D, k: float) -> void:
	(n.material_override as ShaderMaterial).set_shader_parameter("power", clampf(k, 0.0, 1.0))


func beam_fire(n: MeshInstance3D, T := 0.32) -> void:
	var m := n.material_override as ShaderMaterial
	m.set_shader_parameter("fire", 1.0); m.set_shader_parameter("power", 1.25)
	if n.get_parent() != self: n.reparent(self)
	var lk := str(n.get_meta("look", "ray")); var a := n.global_position; var b := a + n.global_basis.y
	_marks.append({"n": n, "t": 0.0, "stay": T, "beam": true})
	play("burst", b, {"look": lk, "world": true, "k": 0.9, "quiet": true}); light(a, lk, 3.0, 5.0, T); sound("beam", a, -3.0)


# ---------------------------------------------------------------- every frame

func tick(dt: float) -> void:
	var r := clampf(EnemyLook.time_k, 0.02, 1.0)   # a hit-stop holds the sparks and smoke too
	if absf(r - _rate) > 0.02:
		_rate = r
		for x in _live + _trails: x.n.speed_scale = r
	for w in _wait.duplicate():
		w.t -= dt
		if w.t > 0.0: continue
		_wait.erase(w)
		if w.has("play"): play(w.nm, w.at, w.o)
		elif w.has("air"): air(w.at, w.R, w.T, w.o)
		else: _go(w.nm, w.i, w.l, w.lk, w.at, w.k, w.b)
	for i in range(_live.size() - 1, -1, -1):
		var x: Dictionary = _live[i]
		if float(x.get("long", 0.0)) > 0.0:
			x.long -= dt
			if x.long <= 0.0: x.n.emitting = false
			continue
		x.t -= dt
		if x.t <= 0.0: _live.remove_at(i); _give(x.key, x.n)
	for i in range(_trails.size() - 1, -1, -1):
		var x: Dictionary = _trails[i]
		x.t -= dt
		if x.t > 0.0 and is_instance_valid(x.to) and not (x.to as Node).is_queued_for_deletion(): x.n.position = _where(x.to) + Vector3(0, x.y, 0)
		else: _trails.remove_at(i); _let(x)
	for id in _breath.keys():
		var B: Dictionary = _breath[id]
		B.t += dt; B.age += dt
		if is_instance_valid(B.s): (B.s.material_override as ShaderMaterial).set_shader_parameter("front", minf(1.2, B.age / 0.4 * 1.2))
		if B.t > 0.09:
			for x in B.L: _let(x)
			if is_instance_valid(B.s): _marks.append({"n": B.s, "t": 0.0, "stay": 0.35, "stream": true})
			_breath.erase(id)
	for i in range(_marks.size() - 1, -1, -1):
		var x: Dictionary = _marks[i]
		if not is_instance_valid(x.n): _marks.remove_at(i); continue
		x.t += dt
		var m := x.n.get("material_override") as ShaderMaterial
		if x.t >= x.stay: x.n.queue_free(); _marks.remove_at(i)
		elif x.has("still"): pass
		elif x.has("stream"): m.set_shader_parameter("back", 1.1 * x.t / x.stay)
		elif x.has("beam"): m.set_shader_parameter("power", 1.25 * pow(1.0 - x.t / x.stay, 1.4))
		else:
			m.set_shader_parameter("heat", float(x.h) * pow(maxf(0.0, 1.0 - x.t / minf(1.6, x.stay)), 1.6))
			m.set_shader_parameter("cover", clampf((x.stay - x.t) / minf(1.2, x.stay * 0.6), 0.0, 1.0))
	for i in range(_spikes.size() - 1, -1, -1):
		var x: Dictionary = _spikes[i]
		x.t += dt
		if x.t >= x.T or not is_instance_valid(x.n):
			if is_instance_valid(x.n): x.n.queue_free()
			_spikes.remove_at(i); continue
		var up := minf(1.0, x.t / 0.07); up = 1.0 - (1.0 - up) * (1.0 - up)
		var gone := clampf((x.t - (x.T - 0.3)) / 0.3, 0.0, 1.0)
		x.n.position.y = x.y - x.h * (1.02 - 1.02 * up) - x.h * 1.15 * gone * gone
	for i in range(_falls.size() - 1, -1, -1):
		var x: Dictionary = _falls[i]
		x.t += dt
		var f := clampf(x.t / x.T, 0.0, 1.0)
		if is_instance_valid(x.sh): show_k(x.sh, f)
		if not is_instance_valid(x.n): _falls.remove_at(i); continue
		var was: Vector3 = x.n.position
		x.n.position = (x.a as Vector3).lerp(x.b, f * f)
		if x.lk == "stone": x.n.rotation += x.w * dt
		else: MonsterGear.fly(x.n, (x.n.position - was) / maxf(dt, 0.001), dt)
		if not x.tail and x.lk != "stone": x.tail = true; follow(x.n, "trail_" + str(x.lk), x.lk, clampf(x.k * 1.6, 1.0, 3.0)); light(x.n.position, x.lk, 2.5, 6.0, 9.0, x.n)
		if f >= 1.0:
			play(x.end, Vector3(x.b.x, 0, x.b.z), {"look": x.lk, "k": clampf(x.k, 0.5, 2.2)})
			var mk := mark("crack" if x.lk in ["stone", "frost"] else "scorch", x.b.x, x.b.z, maxf(0.6, x.k * 1.1), x.lk, {"edge": 0.0, "fill": 0.0}); landed(mk)
			if is_instance_valid(x.sh): x.sh.queue_free()
			x.n.queue_free(); _falls.remove_at(i)
	for i in range(_streaks.size() - 1, -1, -1):
		var x: Dictionary = _streaks[i]
		x.t -= dt
		_streak_tick(x, dt)
		if x.t < -0.2: x.n.queue_free(); _streaks.remove_at(i)
	for i in range(_lights.size() - 1, -1, -1):
		var x: Dictionary = _lights[i]
		x.t += dt
		if x.has:
			if is_instance_valid(x.to) and not (x.to as Node).is_queued_for_deletion(): x.n.position = _where(x.to); x.n.light_energy = float(x.e) * randf_range(0.85, 1.1); continue
			x.has = false; x.T = 0.2; x.t = 0.0
		var f: float = 1.0 - x.t / x.T
		if f <= 0.0: x.n.queue_free(); _lights.remove_at(i)
		else: x.n.light_energy = float(x.e) * f * f
	for i in range(_airs.size() - 1, -1, -1):
		var x: Dictionary = _airs[i]
		x.t += dt
		var f: float = x.t / x.T
		if f >= 1.0: x.n.queue_free(); _airs.remove_at(i); continue
		x.n.basis = (x.b as Basis).scaled_local(Vector3.ONE * maxf(0.05, 2.0 * x.R * (1.0 - pow(1.0 - f, 2.2))))
		x.n.position += x.v * dt
		x.m.set_shader_parameter("power", (1.0 - f) * float(x.p))


## what a finished trail or breath has already let go burns out by itself
func _let(x: Dictionary) -> void:
	x.n.emitting = false
	_live.append({"n": x.n, "t": x.n.lifetime + 0.05, "key": x.key})


## leaving a floor, a gate, a fight: nothing is left hanging in the air
func clear() -> void:
	for x in _live + _trails: _give(x.key, x.n)
	for id in _breath:
		for x in _breath[id].L: _give(x.key, x.n)
		if is_instance_valid(_breath[id].s): _breath[id].s.queue_free()
	for x in _marks + _spikes + _lights + _airs + _falls + _streaks: if is_instance_valid(x.n): x.n.queue_free()
	for x in _falls: if is_instance_valid(x.sh): x.sh.queue_free()
	_live.clear(); _trails.clear(); _breath.clear(); _marks.clear(); _spikes.clear(); _lights.clear(); _airs.clear(); _wait.clear(); _falls.clear(); _streaks.clear()


## one of each kind of picture drawn once, very small, where the player looks: the first real blow of a fight then costs no hitch
## (Godot builds a shader's program the first time it is drawn, for each kind of node that uses it). The emitters go back into
## the box they came from, ready for the fight. Once is enough: the title does it, one of `warm_steps` a frame (Game._keep_fx; all in
## one frame, the very first start hung for seconds), and whoever asks before that is done gets the whole of it at once
func warm(at: Vector3) -> void:
	for s in warm_steps(): s.call(at)


func warm_steps() -> Array:
	var S: Array = []
	if not on() or _meshes.has("warm%d" % tier()): return S
	var show := func(n: Node3D): _marks.append({"n": n, "t": 0.0, "stay": 0.12, "still": true})
	for w in [["burst", "fire"], ["burst", "frost"], ["burst", "shock"], ["burst", "steel"], ["blast", "holy"], ["slam", "stone"], ["wound", "blood"]]:
		var nm := str(w[0]) + ":" + str(w[1]); var P: Dictionary = (D().plays as Dictionary).get(nm, (D().plays as Dictionary).get(w[0], {})); var L: Array = P.get("L", [])
		S.append(func(at: Vector3):
			for i in L.size():
				if int(L[i].get("q", 0)) <= tier(): _go(str(w[0]), i, L[i], str(w[1]), at, 0.004, null))
	for b in ["fire", "frost", "poison"]:
		S.append(func(at: Vector3): var n := bolt(b, 1.0); n.position = at; n.scale = Vector3.ONE * 0.004; add_child(n); show.call(n))
	S.append(func(at: Vector3): air(at, 0.004, 0.1))
	S.append(func(at: Vector3): var c := beam(at, at + Vector3(0, 0.01, 0), "ray", 0.004); beam_k(c, 1.0); show.call(c))
	S.append(func(at: Vector3): var st := _stream("fire", 0.004); aim(st, at, at + Vector3(0, 0.01, 0)); show.call(st))
	S.append(func(at: Vector3): var mk := mark("crack", at.x, at.z, 0.02, "stone"); show_k(mk, 0.02); show.call(mk))
	S.append(func(at: Vector3): var mk := rift(at.x, at.z, at.x + 0.2, at.z, 0.02, "fire"); show_k(mk, 0.02); show.call(mk); _meshes["warm%d" % tier()] = true)
	return S
