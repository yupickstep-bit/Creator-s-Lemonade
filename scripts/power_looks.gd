extends Node
## How the powers look, sound and feel (scripts/powers.gd; the owner, 23 Dec 2026: "Fists should visibly glow or spark as powers
## stack, and big punches need camera kick and sound"). What you wear burns on your hands, a blow grows with how hard it is, a
## power that lasts stands round you while it runs, and every active one has its own moment (power_moves.gd asks for it here).
## It is built from the game's own attack effects (AttackFx, with rows of ours beside its own: data/powers.json "_looks") and
## small shaders, scripts/fx/pw_*. Looks only: nothing here hurts, moves or times anything. What a power draws is made ready when
## it goes into a slot; Low gets one simple thing of each; clear() leaves nothing. Pictures: tests/powershots.gd.

const FIST := {"R": "res://assets/models/fp/punch_R.glb", "L": "res://assets/models/fp/punch_L.glb"}

static var L := {}
static var _kept := {}       # shaders and meshes, by name

var P
var g
var rise := 0.0              # how much higher your eye stands while you are a giant (Player adds it)
var glow_test := -1.0        # tests and pictures hold the glow here
var _t := 0.0
var _on := {}                # the timed powers you see: id -> {n: its nodes, k: how far in, go: still running, ...}
var _bits: Array = []        # what lives a moment: [node, its age, how long, what it does each frame (0..1), what then]
var _box: Node3D             # all of that hangs here
var _warm: Array = []        # still to be made ready
var _seen := {}              # and what has been
var _eq := []
var _beat := 9.0             # seconds since your last strong punch
var _steps := 0


func _ready() -> void:
	if L.is_empty():
		L = Powers.D._looks
		for k in ["looks", "plays", "streams"]: (AttackFx.D()[k] as Dictionary).merge(L[k])
		var K: Dictionary = AttackFx.D().plays   # (the kit's ring of bent air shows only what is solid behind it: over a floor alight, a dark hole. Ours go without)
		for nm: String in K.keys(): if nm.begins_with("slam") or nm.begins_with("blast"): K["pw_" + nm] = (K[nm] as Dictionary).duplicate(); K["pw_" + nm].erase("air")
	_box = Node3D.new(); add_child(_box)
	for s in ["R", "L"]: _skin[s] = _paint("pw_hand", "gold")
	_skin.W = _paint("pw_hand", "gold"); (_skin.W as ShaderMaterial).set_shader_parameter("span", Vector2(-9, -8)); (_skin.W as ShaderMaterial).set_shader_parameter("grow", 0.0008)


func kit() -> AttackFx: return P.moves.kit()
func _me() -> Vector3: return Vector3(g.player.x, 0.0, g.player.z)
func _fwd() -> Vector3: var f: Vector2 = g.spec._fwd(); return Vector3(f.x, 0.0, f.y)
static func _right(f: Vector3) -> Vector3: return Vector3(-f.z, 0.0, f.x)
## a height over the ground made a true one
static func _true(v: Vector3) -> Vector3: return v + Vector3(0, Wild.gy(v.x, v.z), 0)
func _low() -> bool: return AttackFx.tier() == 0
## a sound row of the data: [name, dB, pitch]
func _snd(a: Array, at = null) -> void: kit().sound(str(a[0]), _me() + Vector3.UP if at == null else at, float(a[1]), float(a[2]) if a.size() > 2 else 1.0)


## a material with one of our shaders, in the colours of a look
func _paint(shader: String, lk: String) -> ShaderMaterial:
	if not _kept.has(shader): _kept[shader] = load("res://scripts/fx/%s.gdshader" % shader)
	var m := ShaderMaterial.new(); m.shader = _kept[shader]
	m.set_shader_parameter("flow", AttackFx.tex("flow")); m.set_shader_parameter("bolts", AttackFx.tex("bolts"))
	AttackFx._paint(m, lk)
	return m


static func _sheet(mesh: Mesh, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.extra_cull_margin = 2.0
	return n


## something that lives T seconds: f(k) every frame, k from 0 to 1; then `end`, or it is freed
func _bit(n: Node3D, T: float, f: Callable, end := Callable()) -> void:
	if n.get_parent() == null: _box.add_child(n)
	f.call(0.0)
	_bits.append([n, 0.0, T, f, end])


# ---------------------------------------------------------------- the pieces

## lightning from a to b (true places), w metres to each side
func zap(a: Vector3, b: Vector3, w := 0.4, T := 0.28, lk := "shock") -> void:
	var m := _paint("pw_zap", lk); m.set_shader_parameter("width", w); m.set_shader_parameter("seed", randf() * 50.0)
	var n := _sheet(AttackFx._ribbon(), m); AttackFx.aim(n, a, b)
	_bit(n, T, func(k): m.set_shader_parameter("power", 1.25 * pow(1.0 - k, 1.3)))


## a ring that runs out over the ground to R metres. dust: how much of it is dust, not light. tall: how high it stands up as it runs
func ring(at: Vector3, R: float, lk := "gold", T := 0.5, dust := 0.0, tall := 0.0) -> void:
	for up in ([0.0, tall] if tall > 0.0 and not _low() else [0.0]):
		var m := _paint("pw_ring", lk if lk != "stone" else "gold"); m.set_shader_parameter("dust", dust); m.set_shader_parameter("body", kit().ground()); m.set_shader_parameter("seed", randf() * 9.0)
		if lk == "stone": m.set_shader_parameter("glow", 0.0)
		m.set_shader_parameter("tall", up); m.set_shader_parameter("reach", R)
		var n := _sheet(_hoop() if up > 0.0 else AttackFx._patch(at.x, at.z, R * 1.06), m); n.position = _true(Vector3(at.x, 0.06, at.z)); n.extra_cull_margin = R + 1.0
		_bit(n, T, func(k): m.set_shader_parameter("t", k))


## a band round the middle, 1 m from it (pw_ring.gdshader gives it its reach and height)
static func _hoop() -> Mesh:
	if _kept.has("hoop"): return _kept.hoop
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 49:
		var a := i * TAU / 48.0
		for y in 5: st.set_uv(Vector2(i / 48.0, y / 4.0)); st.add_vertex(Vector3(sin(a), y / 4.0, cos(a)))
	for q in 48 * 5:
		if q % 5 < 4:
			for v in [q, q + 1, q + 5, q + 5, q + 1, q + 6]: st.add_index(v)
	_kept.hoop = st.commit()
	return _kept.hoop


## your fist's own shape as a mesh
func _fist_mesh(s: String) -> Mesh:
	if not _kept.has(s):
		var n: Node = (load(FIST[s]) as PackedScene).instantiate()
		_kept[s] = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		n.free()
	return _kept[s]


## a fist of light is seen from outside only: its shape goes into the depth first, so the fingers behind don't shine through
static func _whole(m: ShaderMaterial) -> Material:
	var d := StandardMaterial3D.new(); d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; d.albedo_color = Color(0, 0, 0, 0)
	d.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; d.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS; d.next_pass = m; m.render_priority = 1
	return d


## knuckles first along dir, the palm toward palm (down)
static func _punch_way(dir: Vector3, s := "R", palm := Vector3.DOWN) -> Basis:
	var y := dir.normalized(); var x := (palm - y * y.dot(palm)) if absf(y.dot(palm)) < 0.95 else Vector3.RIGHT
	x = x.normalized() * (1.0 if s == "R" else -1.0)
	return Basis(x, y, x.cross(y))


## a fist of light strikes from a to b (true places) and is gone. size: metres across
func fist(a: Vector3, b: Vector3, size: float, T: float, lk := "gold", s := "R") -> void:
	var m := _paint("pw_hand", lk); m.set_shader_parameter("ghost", 1.0); m.set_shader_parameter("power", 1.0)
	var n := _sheet(_fist_mesh(s), _whole(m)); n.basis = _punch_way(b - a, s).scaled(Vector3.ONE * size / 0.09)
	_bit(n, T, func(k):
		n.position = a.lerp(b, 1.0 - pow(1.0 - minf(1.0, k * 1.35), 2.0))
		m.set_shader_parameter("glow", smoothstep(0.0, 0.15, k) * smoothstep(1.0, 0.6, k)); m.set_shader_parameter("ghost", smoothstep(1.0, 0.6, k)))


# ---------------------------------------------------------------- the edge of your sight

var _edge: ColorRect = null
var _flash := {"c": Vector3.ZERO, "k": 0.0, "T": 1.0, "mist": 0.0}

## it tints for a moment, softly
func pulse(c: Vector3, T := 0.4, mist := 0.0) -> void: _flash = {"c": c, "k": 1.0, "T": T, "mist": mist}


func _edge_tick(dt: float) -> void:
	_flash.k = maxf(0.0, _flash.k - dt / _flash.T)
	var c: Vector3 = _flash.c * _flash.k; var mist: float = _flash.mist * _flash.k; var most: float = _flash.k
	for id in _on:
		var e: Array = L.timed.get(id, {}).get("edge", [])
		if e.is_empty(): continue
		c += AttackFx._v3(e) * _on[id].k; mist = maxf(mist, float(L.timed[id].get("mist", 0.0)) * _on[id].k); most = maxf(most, _on[id].k)
	if _edge == null:
		if most <= 0.0: return
		var lay := CanvasLayer.new(); lay.layer = -1; add_child(lay)
		_edge = ColorRect.new(); _edge.set_anchors_preset(Control.PRESET_FULL_RECT); _edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := _paint("pw_edge", "gold"); _edge.material = m; lay.add_child(_edge)
	_edge.visible = most > 0.0
	if most <= 0.0: return
	var k: float = 0.65 if g.tp.on else 1.0
	(_edge.material as ShaderMaterial).set_shader_parameter("tint", c); (_edge.material as ShaderMaterial).set_shader_parameter("power", k * (most if mist > 0.0 else 1.0))
	(_edge.material as ShaderMaterial).set_shader_parameter("mist", mist); (_edge.material as ShaderMaterial).set_shader_parameter("still", 1.0 if _low() else 0.0)


# ---------------------------------------------------------------- your hands, and what they hold

var _skin := {}              # R, L: what lies on each hand; W: on what they hold
var _k := 0.0                # how brightly they burn now
var _worn: Array = []        # which row of "hands" each wears
var _em: Array = []          # what comes off them: [emitter, which hand, how bright it must be, its layer]
var _em_key := ""
var _dress_key := ""
var _dressed: Array = []
var _lamp: OmniLight3D = null
var _shocked := 0.0          # seconds the lightning still runs over them (Thunder Dash)
var _away := 0.0             # and seconds your right fist is still in the air
var _open := 0.0             # Catching Hands: how far your palms are up
var _wk := 0.0
var _wk_t := 0.0


## the first two powers of your slots that show on a hand, one on each; one alone is on both
func _wear() -> Array:
	for n in P.next: if int(n.used) == 0: return ["blink", "blink"] if n.id == "blink_strike" else ["smoke", "smoke"]
	if _shocked > 0.0: return ["static_skin", "static_skin"]
	var A := []
	for id in P.S().eq:
		id = L.same_hands.get(id, id)
		if id != null and L.hands.has(id) and not id in A and (P.bare() or not id in ["stonebreaker", "golden_fist"]): A.append(id)
	if A.is_empty(): return ["none", "none"]
	return [A[0], A[mini(1, A.size() - 1)]]


func _hands_tick(dt: float) -> void:
	_shocked -= dt; _away -= dt
	var bare: bool = P.bare(); var worn := _wear(); var want: float = P.glow()
	if not bare:   # what you hold: weaker, for its own strength
		_wk_t -= dt
		if _wk_t <= 0.0: _wk_t = 0.2; _wk = 0.7 * clampf(log(maxf(1.0, P.mult(null, false))) / log(20.0), 0.0, 1.0)
		want = _wk
	if worn[0] != "none": want = maxf(want, 0.8 if worn[0] in ["blink", "smoke"] or _shocked > 0.0 else 0.16)   # (an element shows a little by itself)
	if glow_test >= 0.0: want = glow_test
	_k = move_toward(_k, want, dt * 2.5)
	var tp: bool = g.tp.on
	var look := "%s|%s|%s|%d" % [worn, bare, tp, AttackFx.tier()]
	if look != _em_key:
		_em_key = look; _worn = worn
		for i in 2: _wear_on(_skin["RL"[i]], worn[i])
		_wear_on(_skin.W, worn[0])
		for e in _em: e[0].queue_free()
		_em = []
	var on := _k > 0.02
	_dress(on, bare)
	if on and _em.is_empty(): _emitters(bare, tp)
	for i in 2:
		var pw := _k
		if worn[i] == "static_skin" and P.charge_max() > 0.0: pw = maxf(_k, 0.2 + 0.7 * P.chg / P.charge_max())   # thicker with the Charge
		(_skin["RL"[i]] as ShaderMaterial).set_shader_parameter("power", pw)
		if i == 0 and not bare: _on_blade(pw, tp)
		for e in _em:
			if e[1] != "RL"[i]: continue
			var pts := _points(e[1], bare, tp)
			var p: CPUParticles3D = e[0]
			p.emitting = on and pw >= e[2] and not pts.is_empty() and not (i == 0 and _away > 0.0) and (tp or g.view_model.visible)
			if not p.emitting: continue
			if not tp:
				var inv: Transform3D = g.view_model.global_transform.affine_inverse()
				pts = inv * pts; p.gravity = inv.basis.orthonormalized() * Vector3(0, float(e[3].get("g", 0.0)), 0)
			p.emission_points = pts
			p.color.a = clampf(0.35 + 0.8 * pw, 0.0, 1.0)
			var sz: Array = e[3]["size"]; var fit := float(AttackFx.D().sheets[e[3].s][2]) if AttackFx.D().sheets.has(e[3].s) else 1.0
			p.scale_amount_min = float(sz[0]) * fit * (0.6 + 0.6 * pw); p.scale_amount_max = float(sz[1]) * fit * (0.6 + 0.6 * pw)
	# a real light on the walls near you once they burn
	var lit := smoothstep(0.5, 1.0, _k) if not _low() and bare and _away <= 0.0 else 0.0
	if lit > 0.0:
		if _lamp == null: _lamp = OmniLight3D.new(); _lamp.shadow_enabled = false; _lamp.omni_range = 5.0; _lamp.light_specular = 0.3; _lamp.light_cull_mask = 0xFFFFF & ~FPArms.LAYER; _box.add_child(_lamp)
		_lamp.light_color = Color(str(AttackFx.D().looks[L.hands[worn[0]].look].light)); _lamp.position = _knuckles("R").lerp(_knuckles("L"), 0.5) + (_fwd() * 0.8 if g.tp.on else Vector3.ZERO)   # (not on your own belly)
	if _lamp != null: _lamp.visible = lit > 0.0; _lamp.light_energy = (0.9 if g.tp.on else 1.7) * lit * (1.0 + 0.09 * sin(_t * 11.0) + 0.05 * sin(_t * 23.0))


## what you hold: the light lies along the blade, brightest at its tip
func _on_blade(pw: float, tp: bool) -> void:
	var m: ShaderMaterial = _skin.W; var A := _points("R", false, tp)
	m.set_shader_parameter("power", pw)
	if not A.is_empty(): m.set_shader_parameter("tip", A[-1]); var a := A[0]; m.set_shader_parameter("heel", Vector4(a.x, a.y, a.z, 1.0))


func _wear_on(m: ShaderMaterial, id: String) -> void:
	var H: Dictionary = L.hands[id]
	AttackFx._paint(m, H.look); m.set_shader_parameter("kind", int(H.kind))
	if H.has("body"): m.set_shader_parameter("body", AttackFx._col(H.body))


## lay it over the hands' and the weapon's own meshes, in first and third person
func _dress(on: bool, bare: bool) -> void:
	var M = g.tp.moves
	var key := "%s|%s|%s|%s|%s" % [on, bare, g.fp_arms.body.get_instance_id() if g.fp_arms != null and g.fp_arms.ok else 0, M.get_instance_id() if M != null else 0, "" if bare else "%s%s%s" % [g.vm_key, g.vm_parts.get("real"), M.grips.values() if M != null else ""]]
	if key == _dress_key: return
	_dress_key = key
	for x in _dressed: if is_instance_valid(x): x.material_overlay = null
	_dressed = []
	if not on: return
	for s in ["R", "L"]:
		var from: Array = []
		if bare:
			for rig in _rigs(): if rig.models.has(s): from.append_array(rig.models[s].values())
		else:
			from = [g.vm_parts.get("real" if s == "R" else "left")]
			if M != null: from.append(M.grips.get(s))
		for n in from:
			if not is_instance_valid(n): continue
			for mi in n.find_children("*", "MeshInstance3D", true, false): mi.material_overlay = _skin[s] if bare else _skin.W; _dressed.append(mi)


func _rigs() -> Array:
	var A := []
	if g.fp_arms != null and g.fp_arms.ok: A.append(g.fp_arms.rig)
	if g.tp.moves != null and g.tp.moves.hands_ok: A.append(g.tp.moves.R)
	return A


func _emitters(bare: bool, tp: bool) -> void:
	for i in (2 if bare else 1):
		for l in L.hands[_worn[i]].L.slice(0, 1 if _low() else 9):
			if int(l.get("q", 0)) > AttackFx.tier(): continue
			var p := _emit(l, L.hands[_worn[i]].look, _box if tp else g.view_model, not tp)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS; p.emission_points = PackedVector3Array([Vector3.ZERO])
			_em.append([p, "RL"[i], float(l.get("at", 0.0)), l])


## an emitter of the kit's that stays with a node of ours
func _emit(l: Dictionary, lk: String, to: Node, mine := true) -> CPUParticles3D:
	var p := kit()._make(l, lk); kit()._fit(p, l, 1.0); p.local_coords = mine
	to.add_child(p); p.emitting = true
	return p


## the hands you see now ({}: they are not modelled ones)
func _rig() -> Dictionary:
	if g.tp.on: return g.tp.moves.R if g.tp.moves != null and g.tp.moves.hands_ok else {}
	return g.fp_arms.rig if g.fp_arms != null and g.fp_arms.ok else {}


## where the knuckles of a hand are (true places)
func _knuckles(s: String) -> Vector3:
	var rig := _rig()
	if rig.is_empty() or not rig.roots.has(s): return (g.vm_parts.rh if s == "R" else g.vm_parts.lh).global_position if not g.tp.on else _true(_me() + Vector3(0, 0.9, 0))
	return rig.roots[s].global_transform * Vector3(0, 0.082 * float(rig.msc[s]), 0)


## where light comes off a hand: along its knuckles, or along the blade it holds
func _points(s: String, bare: bool, tp: bool) -> PackedVector3Array:
	var A := PackedVector3Array()
	if bare:
		var rig := _rig()
		if rig.is_empty() or not rig.roots.has(s): return PackedVector3Array([_knuckles(s)])
		var t: Transform3D = rig.roots[s].global_transform; var k := float(rig.msc[s])
		for q in [Vector3(0.004, 0.09, -0.028), Vector3(0.004, 0.094, -0.008), Vector3(0.004, 0.09, 0.012), Vector3(0.006, 0.08, 0.028), Vector3(-0.006, 0.066, 0.0)]:
			A.append(t * (Vector3(q.x if s == "R" else -q.x, q.y, q.z) * k))
		return A
	var B: Array = g._blade.get(s, []); var n = g.vm_parts.rh if s == "R" else g.vm_parts.lh
	if tp: n = g.tp.moves.grips.get(s) if g.tp.moves != null else null
	if B.is_empty() or not is_instance_valid(n): return A
	for i in 5: A.append(n.global_transform * ((B[1] as Vector3) * (0.35 + 0.16 * i)))
	return A


## Game._update_view_model, before the arms are posed: a fist that is flying is not at your side; Catching Hands holds both palms up
func hands(arms) -> void:
	var rh: Node3D = g.vm_parts.rh; var lh: Node3D = g.vm_parts.lh; var p = g.player
	if _away > 0.0: rh.position += Vector3(0.05, -0.75, 0.25) * smoothstep(0.0, 0.12, _away)
	_open = move_toward(_open, 1.0 if P.flag("catch") and p.swing <= 0.0 and p.lswing <= 0.0 else 0.0, 0.08)
	if _open <= 0.0 or not P.bare() or g.rein_k > 0.0: return
	arms.shape.R = "open"; arms.shape.L = "open"; lh.visible = true
	var k := smoothstep(0.0, 1.0, _open)
	for s in ["R", "L"]:
		var n := rh if s == "R" else lh; var sd := 1.0 if s == "R" else -1.0
		var x := Vector3(-0.2 * sd, 0.0, -1.0).normalized() * sd; var y := Vector3(0.12 * sd, 1.0, 0.12).normalized()   # palm out, fingers up
		x = (x - y * y.dot(x)).normalized()
		var want := Transform3D(Basis(x, y, x.cross(y)) * FPArms.GRIP_TO_HAND.inverse(), Vector3(0.27 * sd, -0.21 + 0.012 * sin(_t * 2.0 + sd), -0.56))
		n.transform = Transform3D(n.basis.orthonormalized(), n.position).interpolate_with(want, k)


# ---------------------------------------------------------------- your blows

## every bare punch as it lands (Game._player_fire), side 1 = the right fist; e: whom it struck, or null. The stronger, the heavier
func punch(side: float, e) -> void:
	var k := _k; var gap := _beat
	if k < 0.12: return
	var A: Vector3 = g.player.aim_dir().normalized(); var lk := str(L.hands[_worn[0 if side > 0.0 else 1]].look)
	var eye := _me() + Vector3(0, Player.EYE + g.player.jy + rise - 0.12, 0); var at := eye + A * 0.85 + _right(_fwd()) * side * 0.1
	if e == null:
		if k > 0.6: kit().play("pw_spark", at, {"look": lk, "k": 0.8})
		return
	var d := Vector2(e.x - at.x, e.z - at.z).length(); var y: float = clampf(eye.y + A.y * d, 0.25, e.eye_y(g.time) + 0.1)
	at = Vector3(e.x, y, e.z).lerp(Vector3(eye.x, y, eye.z), clampf(e.cr * 0.95 / maxf(0.01, d), 0.0, 0.6)) + _right(_fwd()) * side * 0.05
	_beat = 0.0
	var full := gap > 0.17   # (three times as many punches are not three times as loud)
	kit().play("pw_hit" if full else "pw_spark", at, {"look": lk, "k": 0.35 + 0.75 * k})
	if not full: return
	g.feel.kick_cam(-0.011 * k, -0.008 * k * side)
	kit().sound("body_heavy", _true(at), lerpf(-17.0, -7.0, k), lerpf(1.1, 0.8, k))
	if k < 0.6 or gap < 0.3: return
	kit().sound("slam", _true(at), lerpf(-24.0, -12.0, k), 0.85)
	kit().play("puff", Vector3(e.x, 0.05, e.z), {"look": "stone", "k": 1.0 + 0.6 * k})
	if k > 0.9: ring(Vector3(e.x, 0, e.z), 1.5, lk, 0.35, 0.7); g.shake(0.16)


## a punch lands twice: a second fist, of light, from the other side
func twice(e) -> void:
	var F := _fwd(); var sd := 1.0 if randf() < 0.5 else -1.0; var lk := str(L.hands[_worn[0]].look) if not _worn.is_empty() else "gold"
	var at := _true(Vector3(e.x, minf(e.eye_y(g.time), Player.EYE - 0.05), e.z) - F * e.cr * 0.7)
	fist(at - F * 0.75 + _right(F) * sd * 0.45 + Vector3(0, 0.1, 0), at, 0.12, 0.2, lk, "R" if sd > 0.0 else "L")
	kit().play("pw_hit", at, {"look": lk, "k": 0.45 + 0.3 * _k, "world": true, "quiet": true}); kit().sound("body_light", at, -8.0, 1.25)


## a shell (or the shield Overheal gives) took a blow for you
func soaked(by_shell: bool) -> void:
	if by_shell and _on.has("guardian_shell"):
		var s: Dictionary = _on.guardian_shell; s.hit = 1.0
		var f: Array = P.near(g.player.x, g.player.z, 5.0)
		if not f.is_empty(): s.m.set_shader_parameter("struck", fposmod((atan2(f[0].x - g.player.x, f[0].z - g.player.z) - s.n.rotation.y) / TAU * 8.0, 8.0))
		_snd(["ice_hit", -9, 0.8])
	else: pulse(Vector3(0.5, 0.36, 0.12), 0.3)
	_snd(["block", -10, 1.25])


## what a timed power's own beats draw: Blade Storm's cut, Storm Cloud's bolt (from the cloud itself)
func spun(e) -> void: kit().play("burst", Vector3(e.x, minf(e.eye_y(g.time), 1.0), e.z), {"look": "steel", "k": 0.8, "quiet": _beat_of("spin", 0.2)})


var _last := {}
func _beat_of(k: String, gap: float) -> bool:   # true: it was only just now
	var now := _t - float(_last.get(k, -9.0)) < gap
	if not now: _last[k] = _t
	return now


# ---------------------------------------------------------------- lightning

## it comes down on a foe: out of your cloud, else from the sky or the ceiling. big: one of Skyfall's
func strike(e, big := false) -> void:
	var at := Vector3(e.x, e.eye_y(g.time) * 0.7, e.z); var h := minf(9.0, g.dun.ceil_at(e.x, e.z))
	var from := _true(Vector3(e.x + randf_range(-0.9, 0.9), h, e.z + randf_range(-0.9, 0.9)))
	if _on.has("storm_cloud") and not big: from = _on.storm_cloud.n.position; kit().play("pw_flick", from, {"look": "storm", "world": true, "k": 1.3})
	zap(from, _true(at), 0.75 if big else 0.42, 0.34 if big else 0.26)
	if not big: kit().play("burst", at, {"look": "shock"}); return
	zap(from + Vector3(0.3, 0, 0.2), _true(Vector3(e.x, 0.02, e.z)), 0.5, 0.24)
	kit().play("pw_strike", Vector3(e.x, 0.02, e.z), {"look": "shock"})
	if not _beat_of("sky", 0.09): kit().sound("shock_hit", _true(at), -3.0, 0.8)
	_scar("scorch", e.x, e.z, 0.9, "shock")


## a mark the blow leaves on the ground
func _scar(kind: String, x: float, z: float, R: float, lk: String) -> void:
	if not _low() and not g.dun.is_wall(x, z): kit().landed(kit().mark(kind, x, z, R, lk, {"edge": 0.0, "fill": 0.0}))


## Skyfall: the light goes, then it comes down all round you
func sky() -> void:
	pulse(Vector3(0.05, 0.07, 0.2), 1.5, 0.7); _snd(["blast_big", -6, 0.55]); ring(_me(), 10.0, "shock", 0.8)
	for i in [0, 5, 7, 9][AttackFx.tier()]:
		var v := _fwd().rotated(Vector3.UP, randf_range(0.15, 0.75) * (1.0 if i % 2 == 0 else -1.0) if i % 3 < 2 else randf() * TAU) * randf_range(2.6, 8.5)
		var x: float = g.player.x + v.x; var z: float = g.player.z + v.z
		if g.dun.is_wall(x, z): continue
		P.later(0.14 + 0.13 * i, func():
			zap(_true(Vector3(x + 0.6, minf(9.0, g.dun.ceil_at(x, z)), z)), _true(Vector3(x, 0.02, z)), 0.6, 0.3); kit().play("pw_strike", Vector3(x, 0.02, z), {"look": "shock", "k": 0.7})
			if i % 2 == 0: _snd(["shock_hit", -9, 0.8], _true(Vector3(x, 0.5, z))))


## a bolt that hangs over a foe until time goes on
func hang(e) -> void:
	var a := _true(Vector3(e.x, minf(4.0, g.dun.ceil_at(e.x, e.z)), e.z)); var b := _true(Vector3(e.x, e.eye_y(g.time) + 0.7, e.z))
	zap(a, b, 0.35, 0.5); kit().play("glint", b, {"look": "shock", "world": true})


## Thunder Dash: you run down a street of lightning
func dash(f: Vector2, d: float) -> void:
	var F := Vector3(f.x, 0, f.y); var rt := _right(F); var at := _me(); var n: int = [1, 2, 3, 3][AttackFx.tier()]
	d = P.moves._open(f, d)
	for sd in [-1.0, 1.0]:
		for i in n:
			var a: Vector3 = at + F * (d * i / n - 0.4) + rt * sd * randf_range(0.5, 0.9) + Vector3(0, randf_range(0.35, 1.8), 0)
			zap(_true(a), _true(a + F * (d / n + 0.7) + rt * sd * randf_range(-0.2, 0.25) + Vector3(0, randf_range(-0.35, 0.3), 0)), 0.36, 0.45)
	ring(at, 1.8, "shock", 0.35); _shocked = 1.1; pulse(Vector3(0.16, 0.24, 0.5), 0.45)


func dashed() -> void:
	ring(_me(), 2.6, "shock", 0.45, 0.4); _snd(["shock_hit", -7, 0.9])
	kit().play("pw_strike", _me() + _fwd() * 1.1, {"look": "shock", "k": 0.6})


# ---------------------------------------------------------------- waves

## a wave sets off (power_moves "wave"): the crack Shockwave Punch tears, or Tidal Wave's wall of water
func wave(w: Dictionary) -> void:
	var f := Vector3(w.f.x, 0, w.f.y); var a := Vector3(w.x, 0, w.z); var len: float = P.moves._open(w.f, float(w.len)); var T: float = len / float(w.sp)
	if w.has("water"):
		var m := _paint("pw_crest", "water"); m.set_shader_parameter("wide", 2.0 * float(w.w))
		var n := _sheet(_crest_mesh(), m); n.basis = Basis(-_right(f), Vector3.UP, f) * Basis.from_scale(Vector3(float(w.w), 1.0, 1.0))
		_bit(n, T + 0.35, func(k):
			var go: float = minf(len, (k * (T + 0.35) + 0.05) * float(w.sp)); var at := a + f * go
			n.position = _true(at + Vector3(0, 0.02, 0)); n.scale.y = minf(1.0, 0.35 + go * 0.4) * minf(1.65, g.dun.ceil_at(at.x, at.z) - 0.2)
			m.set_shader_parameter("power", smoothstep(1.0, T / (T + 0.35), k)))
		_snd(["blast_big", -9, 0.6])
	elif not w.has("spikes"):
		kit().air(_true(a + f * 0.9 + Vector3(0, 1.0, 0)), 1.2, 0.3, {"face": f, "v": 14.0, "power": 0.5})
		if _low(): return
		var c := kit().rift(a.x + f.x * 0.7, a.z + f.z * 0.7, a.x + f.x * len, a.z + f.z * len, 0.9 if float(w.w) < 2.0 else 2.2, "gold")
		_bit(c, T, func(k): AttackFx.show_k(c, k), func(): kit().landed(c))


## every 0.8 m it has run: at o, the i-th across it (rt: to its right)
func wave_at(w: Dictionary, o: Vector2, rt: Vector2, i: int) -> void:
	if w.has("spikes"):
		var h := 0.5 + 0.075 * float(w.look)
		for sd in ([-0.38, 0.05, 0.45] if AttackFx.tier() > 1 else [0.0]):
			kit().spike("spike_ice", o.x + rt.x * sd + randf_range(-0.15, 0.15), o.y + rt.y * sd + randf_range(-0.15, 0.15), h * (1.0 if absf(sd) < 0.1 else 0.62), "frost", 1.1)
		if not _low() and (i + roundi(float(w.look) / 0.8)) % 2 == 0: kit().play("pw_rime", Vector3(o.x, 0.1, o.y), {"look": "frost"})
	elif w.has("water"):
		if (i + roundi(float(w.look) / 0.8)) % (3 if _low() else 2) == 0: kit().play("pw_spray", Vector3(o.x, 0.2, o.y), {"look": "water", "quiet": true})
	else: kit().play("pw_crest", Vector3(o.x, 0.02, o.y), {"look": "stone", "k": 0.75 + 0.06 * float(w.look)})
	if i == 0 and float(w.look) > 1.7 and not _beat_of("wave", 0.09): kit().sound("spike" if w.has("spikes") else ("acid_hit" if w.has("water") else "crack"), _true(Vector3(o.x, 0.3, o.y)), -9.0, 0.8)


## a wave seen from the side: [forward, up] from its back foot over the crest to the lip and down its hollow face
const CREST := [[-1.9, 0.0], [-1.35, 0.14], [-0.85, 0.38], [-0.45, 0.68], [-0.12, 0.9], [0.2, 1.0], [0.48, 0.96], [0.68, 0.82], [0.74, 0.66], [0.6, 0.62], [0.36, 0.55], [0.2, 0.36], [0.24, 0.16], [0.5, 0.0]]
static func _crest_mesh() -> Mesh:
	if _kept.has("crest"): return _kept.crest
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var W := 40; var H := CREST.size(); var along := [0.0]
	for j in H - 1: along.append(along[j] + Vector2(CREST[j + 1][0] - CREST[j][0], CREST[j + 1][1] - CREST[j][1]).length())
	for i in W + 1:
		var u := float(i) / W; var side := sin(PI * clampf(u, 0.04, 0.96)); var hi := 0.45 + 0.55 * pow(side, 0.45)
		for j in H: st.set_uv(Vector2(u, along[j])); st.add_vertex(Vector3(u * 2.0 - 1.0, CREST[j][1] * hi, CREST[j][0] - 0.7 * (1.0 - side)))
	for i in W:
		for j in H - 1:
			var a := i * H + j
			for q in [a, a + H, a + 1, a + 1, a + H, a + H + 1]: st.add_index(q)
	st.generate_normals()
	_kept.crest = st.commit()
	return _kept.crest


# ---------------------------------------------------------------- the big blows

## a fist of hewn stone with a fire in its gaps (Worldpunch's, with its forearm, and what flies round you in Blade Storm).
## size: metres across its knuckles
func _stone_fist(size: float, arm := false) -> Node3D:
	var rock := "rock" + Art.tier()
	if not _kept.has(rock):
		var m := Art.pack_material("lands/blank_stone", Color(1.35, 1.27, 1.18), true, false)
		if m != null: m.uv1_scale = Vector3.ONE * 1.1; m.vertex_color_use_as_albedo = true
		_kept[rock] = m
	var n := kit().thing("stone_fist", "fire")
	if n == null: return Node3D.new()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 1.0; mi.visible = arm or mi.name != "arm"
		for i in mi.mesh.get_surface_count():
			if _kept[rock] != null and str(mi.mesh.surface_get_material(i).resource_name).begins_with("stone"): mi.set_surface_override_material(i, _kept[rock])
	n.scale = Vector3.ONE * size
	return n


## Worldpunch: above you a fist of stone, larger than you are, throws the same punch, and the ground breaks under it
func world(f: Vector2, R: float) -> void:
	var F := Vector3(f.x, 0, f.y); var rt := _right(F); var here := _me(); var far: float = P.moves._open(f, R + 1.0); var at := here + F * maxf(1.1, minf(2.9, far - 0.8))
	var way := (Vector3.DOWN + F * 0.45 - rt * 0.2).normalized(); var b := _true(at) - way * 1.55; var a := b - way * minf(5.0, g.dun.ceil_at(at.x, at.z))   # (it is held by its wrist)
	var n := _stone_fist(1.5, true); n.basis = (_punch_way(way) * Basis(Vector3.UP, PI)).scaled(n.scale)   # (the back of its hand to you)
	var arm := kit().beam(a, b, "gold", 0.75); arm.reparent(_box); (arm.material_override as ShaderMaterial).set_shader_parameter("fire", 1.0)
	_bit(n, 0.55, func(k): n.position = a.lerp(b, pow(minf(1.0, k * 6.5), 1.6)), func(): n.queue_free(); kit().play("pw_rubble", b + way * 0.7, {"look": "stone", "world": true}))
	_bit(arm, 0.42, func(k): AttackFx.aim(arm, a - way * 3.0, n.position - way * 1.9); AttackFx.beam_k(arm, 0.9 * pow(1.0 - k, 1.2)))
	P.later(0.08, func():
		kit().play("pw_slam", at + Vector3(0, 0.05, 0), {"look": "stone", "k": 1.7}); kit().play("pw_hit", at + Vector3(0, 0.25, 0), {"look": "gold", "k": 2.2})
		ring(at, 5.5, "gold", 0.8, 0.85, 0.8); _scar("crack", at.x, at.z, 2.7, "fire"); _snd(["slam", 0, 0.6], _true(at))
		for w in ([-0.5, 0.0, 0.5] if not _low() else [0.0]):
			var v := F.rotated(Vector3.UP, w)
			kit().run("pw_crest", at + v * 0.4, here + v * P.moves._open(Vector2(v.x, v.z), R + 1.5), 0.25, {"look": "stone", "k": 1.25, "step": 1.0}))
	pulse(Vector3(0.5, 0.3, 0.1), 0.5); P.later(0.45, func(): _snd(["debris", -5, 0.8], _true(at)))


## Sky Uppercut: a fist of light comes up under it
func uppercut(e) -> void:
	var at := Vector3(e.x, 0.05, e.z)
	kit().play("pw_up", at, {"look": "stone"}); ring(at, 1.9, "gold", 0.45, 0.8, 0.35)
	var a := _true(at - Vector3(0, 0.35, 0))
	fist(a, a + Vector3(0, minf(1.55, g.dun.ceil_at(e.x, e.z) - 1.1), 0), 0.46, 0.5)   # (it is under its feet all the way up)
	kit().play("pw_hit", Vector3(e.x, 0.8, e.z) - _fwd() * e.cr, {"look": "gold", "k": 1.2})


## Bone Slam's landing
func slam(at: Vector2, R: float) -> void:
	var a := Vector3(at.x, 0.03, at.y)
	kit().play("pw_slam", a, {"look": "stone", "k": 1.35}); ring(a, R + 0.8, "gold", 0.6, 1.0, 0.6); _scar("crack", at.x, at.y, R * 0.62, "fire")
	for i in ([5, 5, 6, 8][AttackFx.tier()] if not _low() else 0):
		var v := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / [5, 5, 6, 8][AttackFx.tier()]) * R * 0.72
		if v.dot(_fwd()) > -0.5: kit().later(0.07, "pw_crest", a + v, {"look": "stone", "k": 0.7})
	P.later(0.2, func(): _snd(["debris", -9, 1.0], _true(a)))


## Meteor Drop: up, down in flames, and a ring of fire where you land
func leap() -> void:
	ring(_me(), 2.4, "stone", 0.5, 1.0, 0.4); kit().play("pw_step", _me(), {"look": "stone", "k": 1.5}); _snd(["swing_huge", -6, 0.8])


func falling() -> void:
	if _on.has("_comet"): return
	var n := Node3D.new(); _box.add_child(n); n.position = _true(_me() + Vector3(0, g.player.jy, 0))
	_on["_comet"] = {"n": n, "k": 0.0, "go": true}; kit().follow(n, "pw_comet", "fire", 1.0)


func crash(R: float) -> void:
	if _on.has("_comet"): _on["_comet"].go = false
	var at := _me(); var F := _fwd(); var n: int = [2, 5, 7, 9][AttackFx.tier()]
	ring(at, R + 1.2, "fire", 0.8, 0.35, 1.0); _scar("scorch", at.x, at.z, R * 0.85, "fire")
	kit().play("pw_slam", at + F * 1.2 + Vector3(0, 0.03, 0), {"look": "stone", "k": 1.4}); kit().play("pw_burn", at + F * 0.9, {"look": "fire", "k": R / 3.5})
	for i in n:   # fire breaks out of the ground, most of it where you look
		var a: float = (i - (n - 1) * 0.5) * (0.62 if n < 6 else TAU / n); var v := F.rotated(Vector3.UP, a) * R * (0.62 + 0.2 * (i % 2))
		if not g.dun.is_wall(at.x + v.x, at.z + v.z): kit().later(0.04 + 0.05 * absf(a), "pw_blast" if i % 2 == 0 else "burst", at + v + Vector3(0, 0.2, 0), {"look": "fire", "k": 0.62 if i % 2 == 0 else 1.2, "quiet": i != n / 2})
	pulse(Vector3(0.75, 0.28, 0.04), 0.6)


# ---------------------------------------------------------------- what flies

## Rocket Punch's fist: your own hand, larger, burning
func dress_fist() -> Node3D:
	var n: Node3D = null
	if g.fp_arms != null and g.fp_arms.ok: n = g.fp_arms.rig.models.R.punch.duplicate(); n.visible = true
	else: n = _sheet(_fist_mesh("R"), null)
	var m := _paint("pw_hand", "fire"); m.set_shader_parameter("kind", 1); m.set_shader_parameter("power", 1.0)
	for x in [n] + n.find_children("*", "MeshInstance3D", true, false): if x is MeshInstance3D: x.material_overlay = m; x.layers = 1; x.extra_cull_margin = 1.0
	var h := Node3D.new(); h.add_child(n)
	return h


func rocket(root: Node3D, A: Vector3, T: float) -> void:
	_away = minf(0.65, T); var at := root.position; var h := root.get_child(0); var n: Node3D = h.get_child(0)
	var off: Vector3 = root.global_basis.inverse() * (_right(A) * 0.34 + Vector3.DOWN * 0.2)
	var jet := kit().beam(at, at + A, "fire", 0.34); jet.reparent(h, false); (jet.material_override as ShaderMaterial).set_shader_parameter("fire", 1.0); AttackFx.beam_k(jet, 1.0)
	_bit(h, 0.3, func(k):   # (it leaves from your right hand, and grows as it goes: at its own size a fist ten metres off is a speck)
		var z := lerpf(3.0, 8.0, k); h.position = off * (1.0 - k); n.transform = Transform3D(Basis.from_scale(Vector3.ONE * z), Vector3(0, -0.05 * z, 0)); AttackFx.aim(jet, Vector3(0, -0.5 - 1.7 * k, 0), Vector3.ZERO), func(): pass)
	kit().follow(h, "pw_jet", "fire", 1.0); kit().light(at, "fire", 3.0, 5.0, 9.0, root)
	_emit({"s": "halo", "n": 3, "life": [0.12, 0.2], "size": [0.45, 0.6], "grow": "pop", "go": true}, "fire", h)   # (you see it from behind: a fire in its wrist)
	_snd(["fire_cast", -6, 0.8], at)


## Shadow Daggers: blades of shadow with a violet edge
func dagger(n: Node3D) -> void:
	if not _kept.has("shadow"):
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.04, 0.025, 0.07); m.roughness = 0.35; m.metallic = 0.4
		m.emission_enabled = true; m.emission = Color(0.02, 0.006, 0.05); _kept.shadow = m
	for mi in n.find_children("*", "MeshInstance3D", true, false): mi.material_override = _kept.shadow; mi.material_overlay = _skin_of("void", 0.2); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit().follow(n, "trail_void", "void", 1.5)


# ---------------------------------------------------------------- breath, light, the dark star

var _mouth := RefCounted.new()   # whose breath it is (AttackFx keeps one for each object)

## fire out of your mouth while it is called: Flame Roar's fills its cone (wide), a dragon's (0) is one lance with a hotter heart
func breathe(from: Vector3, A: Vector3, far: float, wide: float) -> void:
	var dragon := wide <= 0.0
	kit().breath(_mouth, from + A * 0.3, A, "dragon" if dragon else "roar", 1.25 if dragon else 1.0 + wide, far)
	var B: Dictionary = kit()._breath.get(_mouth.get_instance_id(), {})
	if B.has("s"): B.s.visible = g.tp.on   # (looked at along its own length it is a smear)
	for x in B.get("L", []): x.n.basis *= Basis(Vector3.UP, PI / 2.0); x.n.flatness = 0.6   # wide but not high: a low ceiling cuts fire off in a line
	if not dragon: return
	if not _on.has("_lance"):
		var b := kit().beam(from, from + A * far, "dragon", 0.42); b.reparent(_box); (b.material_override as ShaderMaterial).set_shader_parameter("fire", 1.0)
		_on["_lance"] = {"n": b, "k": 0.0, "go": true, "t": 0.0}
	var s: Dictionary = _on["_lance"]; s.t = 0.12
	# (from your own eyes it comes up from under the view: a near end that shows stands there like a cone)
	AttackFx.aim(s.n, from + A * 0.1 - Vector3(0, 0.08 if g.tp.on else 0.3, 0), from + A * far); AttackFx.beam_k(s.n, 1.0)
	var end := from + A * far; end.y = maxf(end.y, Wild.gy(end.x, end.z) + 0.1)
	if not _beat_of("lance", 0.14): kit().play("burst", end, {"look": "fire", "world": true, "k": 1.6, "quiet": true}); _scar("scorch", end.x - A.x * 0.4, end.z - A.z * 0.4, 0.8, "fire")


## Blinding Dawn: light runs out along the ground, and a pillar stands on everyone it finds
func dawn(R: float, foes: Array) -> void:
	var F := _fwd()
	ring(_me(), R, "holy", 0.9, 0.0, 1.3); pulse(Vector3(0.95, 0.78, 0.45), 0.7)
	kit().play("pw_dawn", _me() + F * minf(3.4, P.moves._open(Vector2(F.x, F.z), 3.4)) + Vector3(0, minf(1.7, g.dun.ceil_at(g.player.x, g.player.z) - 1.1), 0), {"look": "holy"})
	for i in mini(foes.size(), [2, 4, 6, 8][AttackFx.tier()]): kit().later(0.05 + 0.03 * i, "pw_blast", Vector3(foes[i].x, 0.05, foes[i].z), {"look": "holy", "k": 0.75, "quiet": i > 0})


const SUN := 5.4   # metres across its sheet (the hole is three tenths of it)

## Black Sun. s: power_moves' own record of it
func sun(s: Dictionary) -> Node3D:
	var m := _paint("pw_sun", "void"); var n := _sheet(AttackFx._quad(), m); n.scale = Vector3.ONE * SUN
	_box.add_child(n); n.position = _true(Vector3(s.x, minf(1.6, g.dun.ceil_at(s.x, s.z) - 1.05), s.z)); n.set_meta("m", m)
	var y := Wild.gy(s.x, s.z); m.set_shader_parameter("room", Vector2(y, y + g.dun.ceil_at(s.x, s.z)))
	kit().light(n.position, "void", 3.0, 7.0, 99.0, n)
	if _low(): return n
	var k := kit().mark("void", s.x, s.z, 2.4, "void", {"edge": 0.3, "fill": 0.3}); k.reparent(_box); n.set_meta("mark", k)
	n.tree_exiting.connect(func(): _unmark(n))
	return n


## a dark star that is gone before its time (you left) takes its mark along
func _unmark(n: Node3D) -> void:
	var k = n.get_meta("mark")
	if is_instance_valid(k) and k.get_parent() == _box: k.queue_free()


func sun_tick(s: Dictionary) -> void:
	if not is_instance_valid(s.node): return
	var k := smoothstep(0.0, 0.5, s.t); var end := smoothstep(float(s.T) - float(s.T) / float(s.q.n) - 0.35, float(s.T) - float(s.T) / float(s.q.n), s.t)
	s.node.get_meta("m").set_shader_parameter("power", k); s.node.scale = Vector3.ONE * SUN * k * (1.0 - 0.75 * end) * (1.0 + 0.02 * sin(_t * 5.0))
	if s.node.has_meta("mark"): AttackFx.show_k(s.node.get_meta("mark"), k)


func sun_pulse(s: Dictionary) -> void:
	kit().play("pw_in", s.node.position if is_instance_valid(s.node) else _true(Vector3(s.x, 1.5, s.z)), {"look": "void", "world": true})
	_snd(["void_cast", -13, 0.6], _true(Vector3(s.x, 1.4, s.z)))


func sun_end(s: Dictionary) -> void:
	var R := float(s.q.R)
	kit().play("pw_blast", Vector3(s.x, 0.4, s.z), {"look": "void", "k": 1.7}); ring(Vector3(s.x, 0, s.z), R, "void", 0.8, 0.3, 0.8)
	if is_instance_valid(s.node):
		if s.node.has_meta("mark"): kit().landed(s.node.get_meta("mark"))
		s.node.queue_free()


## you call someone up (power_allies.gd draws how they come)
func summon(lk: String) -> void: ring(_me(), 3.0, lk, 0.7, 0.6); pulse(AttackFx._v3(AttackFx.D().looks[lk].hot[1]) * 0.25, 0.5)


## Wild Card: a glint of gold, and then whatever it drew
func wild() -> void: ring(_me(), 2.0, "gold", 0.45); pulse(Vector3(0.6, 0.45, 0.14), 0.5); _snd(["rune_burst", -9, 1.2])


## an explosion of a power's (a chain reaction, a wildfire, a fusion's burst)
func boom(x: float, z: float, r: float, lk: String, k: float) -> void:
	kit().play("pw_blast", Vector3(x, 0.4, z), {"look": lk, "k": clampf(r / 2.8, 0.6, 1.5) * k}); ring(Vector3(x, 0, z), r, lk, 0.45, 0.4)


func blink(from: Vector3, to: Vector3) -> void:
	kit().play("burst", from + Vector3(0, 0.85, 0), {"look": "void", "k": 1.4}); kit().play("pw_smoke", from, {"look": "void", "k": 0.6})
	zap(_true(from + Vector3(0, 1.0, 0)), _true(to + Vector3(0, 0.9, 0)), 0.5, 0.35, "void"); ring(to, 1.7, "void", 0.45); pulse(Vector3(0.1, 0.02, 0.22), 0.45, 0.6)


# ---------------------------------------------------------------- the powers that last

func begin(id: String) -> void:
	var again: bool = _on.has(id) and _on[id].go
	_put(id)
	if again: return
	var at := _me()
	match id:
		"giant_form": ring(at, 4.0, "stone", 0.8, 1.0, 0.6); kit().play("raise", at + _fwd() * 1.2, {"look": "stone", "k": 1.4}); g.shake(0.25)
		"thousand_hands", "blade_storm": ring(at, 3.0, "gold", 0.45, 0.5)
		"limit_break": ring(at, 4.5, "gold", 0.8, 0.0, 1.0); kit().play("pw_rise", at, {"look": "gold"}); pulse(Vector3(0.9, 0.5, 0.12), 0.7)
		"lemon_rush": ring(at, 3.2, "lemon", 0.5); _snd(["sizzle", -9, 1.4])
		"guardian_shell": ring(at, 1.8, "holy", 0.5); _snd(["holy_cast", -9, 0.9])
		"ghost_walk": ring(at, 2.4, "ghost", 0.7)
		"storm_cloud": _snd(["blast_big", -16, 0.5])
		"catching_hands": kit().play("cast", at + _fwd() * 0.6 + Vector3(0, 1.1, 0), {"look": "holy", "quiet": true})
		"vanishing_smoke": kit().play("pw_smoke", at, {"look": "ghost"}); kit().play("pw_smoke", at + _fwd() * 1.5, {"look": "ghost", "k": 0.8})


## its nodes (again after you changed place: what runs goes on)
func _put(id: String) -> void:
	if _on.has(id): _on[id].go = true; return
	var n := Node3D.new(); _box.add_child(n)
	var s := {"n": n, "k": 0.0, "go": true, "t": 0.0}
	_on[id] = s
	n.position = _true(_me())
	match id:
		"thousand_hands":
			s.m = _paint("pw_hand", "gold"); s.L = []; var whole := _whole(s.m)
			for i in [2, 4, 6, 8][AttackFx.tier()]: var x := _sheet(_fist_mesh("RL"[i % 2]), whole); n.add_child(x); s.L.append(x)
		"limit_break": _around("pw_motes", "gold", n, 0.9, 2.2, 0.3)
		"lemon_rush": _around("pw_lemon", "lemon", n, 0.9, 2.4, 1.5)
		"time_break":
			if not _low(): _around("pw_hang", "ghost", n, 1.3, 3.8, 1.9)
			if _low() or RenderingServer.get_rendering_device() == null: return   # (the sheet reads the screen: only the real renderer surely can)
			s.m = _paint("pw_pale", "ghost"); var q := QuadMesh.new(); q.size = Vector2(2, 2)
			var x := _sheet(q, s.m); x.extra_cull_margin = 16000.0; s.m.render_priority = -128; n.add_child(x)
		"storm_cloud":
			n.position += _cloud_at(); s.next = 0.0
			for l in [{"s": "smoke", "n": 22, "life": [1.2, 2.2], "size": [0.55, 1.0], "v": [0.02, 0.12], "dir": "ball", "grow": "puff", "spin": true, "cover": 0.95, "fade": [0.25, 0.4], "body": [0.16, 0.19, 0.3], "go": true},
					{"s": "smoke", "n": 9, "life": [0.9, 1.6], "size": [0.35, 0.6], "v": [0.02, 0.1], "dir": "ball", "grow": "puff", "spin": true, "cover": 0.8, "fade": [0.25, 0.4], "body": [0.32, 0.38, 0.56], "go": true, "q": 1}]:
				if int(l.get("q", 0)) > AttackFx.tier(): continue
				var p := _emit(l, "storm", n); p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(0.62, 0.1, 0.62) if not l.has("q") else Vector3(0.4, 0.08, 0.4); p.preprocess = 1.0
				if l.has("q"): p.position.y = 0.16
		"guardian_shell":
			s.m = _paint("pw_plate", "holy"); s.m.set_shader_parameter("body", Color(0.5, 0.46, 0.41)); s.hit = 0.6; n.add_child(_sheet(_plates(), s.m))
		"catching_hands":
			s.L = []
			for i in 2: var p := _emit({"s": "halo", "n": 3, "life": [0.3, 0.5], "size": [0.36, 0.5], "grow": "pop", "go": true}, "holy", n, false); s.L.append(p)
			for i in (0 if _low() else 2): var p := _emit({"s": "spark", "n": 7, "life": [0.3, 0.7], "size": [0.005, 0.011], "v": [0.2, 0.7], "dir": "ball", "g": 0.6, "len": 3.0, "go": true}, "holy", n, false); s.L.append(p)
		"vanishing_smoke", "ghost_walk": kit().follow(n, "pw_mist", "ghost", 1.0)
		"blade_storm": _blades(s)


## a row of plays that stays round you, in a ring: what begins right before your eyes would only be a blot
func _around(nm: String, lk: String, n: Node3D, near: float, far: float, tall: float) -> void:
	for l in L.plays[nm].L:
		var p := _emit(l, lk, n, false); p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING; p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = far; p.emission_ring_inner_radius = near; p.emission_ring_height = tall; p.position.y = float(l.y) + tall * 0.5


func end(id: String) -> void:
	if not _on.has(id) or not _on[id].go: return
	_on[id].go = false
	if L.timed.get(id, {}).has("off"): _snd(L.timed[id].off)
	var at := _me()
	match id:
		"giant_form": ring(at, 2.6, "stone", 0.5, 1.0)
		"guardian_shell": ring(at, 1.8, "holy", 0.4); _on[id].hit = 1.0
		"time_break": ring(at, 6.0, "ghost", 0.6)
		"limit_break": ring(at, 2.6, "gold", 0.5)
		"storm_cloud": if not _low(): kit().play("puff", _on[id].n.position, {"look": "storm", "world": true, "k": 1.6})


## each frame of what runs: k 0..1 is how far it is in
func _run(id: String, s: Dictionary, dt: float) -> void:
	var p = g.player; var k: float = s.k; var n: Node3D = s.n; var tp: bool = g.tp.on
	if not id in ["storm_cloud", "_lance"]: n.position = _true(_me() + Vector3(0, p.jy, 0))
	match id:
		"_lance":
			s.t -= dt
			if s.t <= 0.0: s.go = false
			if not s.go: AttackFx.beam_k(s.n, k)
		"_comet": if p.jy <= 0.0: s.go = false
		"thousand_hands":
			var F: Vector3 = p.aim_dir().normalized(); var rt := _right(_fwd()); var up := rt.cross(F)
			var busy := 1.0 if p.swing > 0.0 or p.lswing > 0.0 else 0.0
			s.busy = move_toward(float(s.get("busy", 0.0)), busy, dt * (12.0 if busy > 0.0 else 2.5))
			s.m.set_shader_parameter("ghost", k * (0.9 + 0.1 * s.busy)); s.m.set_shader_parameter("power", 1.0); s.m.set_shader_parameter("glow", k * (0.8 + 0.2 * s.busy))
			var eye: Vector3 = _true(_me() + Vector3(0, 0.95 + p.jy, 0)) + _fwd() * 0.25 if tp else p.cam.global_position
			for i: int in s.L.size():
				var sd := 1.0 if i % 2 == 0 else -1.0; var j := i / 2; var ph := fposmod(_t * 3.4 + i * 0.618, 1.0)
				var jab: float = sin(PI * clampf(ph / 0.45, 0.0, 1.0)) * s.busy; var a: float = -0.12 + j * 0.62 / (s.L.size() / 6.0)   # a fan, from beside your own to over them
				var o := rt * sd * (0.5 * cos(a) + 0.04 * (j % 2)) + up * (0.46 * sin(a) - 0.12 + 0.012 * sin(_t * 2.6 + i)) + F * (0.66 + 0.05 * j)
				o = o.lerp(F * 1.35 + up * -0.12 + rt * sd * 0.1, jab * 0.8)
				s.L[i].global_transform = Transform3D(_punch_way(F + (rt * -sd * 0.6 + up * 0.22) * (1.0 - jab * 0.8), "RL"[i % 2]).scaled(Vector3.ONE * 1.15), eye + o)
		"time_break":
			for c in n.get_children(): if c is CPUParticles3D: c.emitting = s.go; c.color.a = k; c.seed = randi()   # (see Limit Break)
			if s.has("m"):
				s.t += dt
				s.m.set_shader_parameter("power", k); s.m.set_shader_parameter("me", _true(_me())); s.m.set_shader_parameter("reach", 1.5 + 60.0 * pow(minf(1.0, s.t / 1.3), 2.0))
			else: g.env.adjustment_saturation = 1.0 - 0.6 * k
		"limit_break", "lemon_rush": for c in n.get_children(): c.emitting = s.go; c.color.a = k; c.seed = randi()   # (left alone, each round of them begins where the last one did)
		"storm_cloud":
			n.position = n.position.lerp(_true(_me()) + _cloud_at(), minf(1.0, dt * 4.0))
			s.next -= dt
			if s.next <= 0.0 and s.go: s.next = randf_range(0.35, 0.9); kit().play("pw_flick", n.position + Vector3(randf_range(-0.4, 0.4), 0.02, randf_range(-0.4, 0.4)), {"look": "storm", "world": true, "k": 0.7})
			for c in n.get_children(): c.emitting = s.go
		"guardian_shell":
			s.hit = maxf(0.0, s.hit - dt * 2.4); n.rotation.y += dt * 0.22; n.position.y += rise * 0.6
			s.m.set_shader_parameter("power", k); s.m.set_shader_parameter("hit", s.hit); s.m.set_shader_parameter("open", 0.0 if tp else 1.0)
		"catching_hands":
			for i: int in s.L.size():
				var e: CPUParticles3D = s.L[i]; e.emitting = s.go and (tp or _open > 0.5 or not P.bare())
				e.position = _knuckles("RL"[i % 2]) + p.aim_dir().normalized() * 0.05 - Vector3(0, 0.03, 0) - n.position; e.color.a = k
		"vanishing_smoke":
			_mist(0.55 * k, dt, s)
			if g.spec.veil <= g.spec.clock and s.go: end(id)
		"ghost_walk": _mist(0.8 * k, dt, s)
		"blade_storm": _spin(s, dt)


## your hands, what they hold and your body turn half to mist
func _mist(k: float, dt: float, s: Dictionary) -> void:
	s.t -= dt
	if s.t <= 0.0:
		s.t = 0.4
		if s.has("L"): for x in s.L: if is_instance_valid(x): x.transparency = 0.0
		s.L = []
		for r in [g.fp_arms, g.vm_parts.rh, g.vm_parts.lh, g.tp.body]: if is_instance_valid(r): s.L.append_array(r.find_children("*", "GeometryInstance3D", true, false))
	for x in s.L: if is_instance_valid(x): x.transparency = k


## where the storm's cloud hangs: just over the top of your sight, or over your head; over the dark star with Black Storm
func _cloud_at() -> Vector3:
	var p = g.player; var S: Array = P.moves._suns
	if P.fused("black_storm") and not S.is_empty(): return Vector3(S[0].x - p.x, minf(3.4, g.dun.ceil_at(S[0].x, S[0].z) - 0.35), S[0].z - p.z)
	var h: float = minf(2.9, g.dun.ceil_at(p.x, p.z) - 0.3)
	return Vector3(0, minf(h, 2.3), 0) if g.tp.on else Vector3(0, h, 0) + _fwd() * minf((h - Player.EYE) * 2.9, P.moves._open(g.spec._fwd(), 4.0))


## eight plates standing round you, one mesh
static func _plates() -> Mesh:
	if _kept.has("plates"): return _kept.plates
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var v := 0
	for i in 8:
		for a in 5:
			for y in 2:
				var w := (i + (a / 4.0 - 0.5) * 0.8) * TAU / 8.0
				st.set_uv(Vector2(a / 4.0, y)); st.set_uv2(Vector2(i, 0)); st.add_vertex(Vector3(sin(w) * 0.95, 0.12 + 1.5 * y, cos(w) * 0.95))
			if a > 0: for q in [v - 2, v - 1, v, v, v - 1, v + 1]: st.add_index(q)
			v += 2
	_kept.plates = st.commit()
	return _kept.plates


## Blade Storm: copies of what you hold (its true size), or fists of stone
func _blades(s: Dictionary) -> void:
	s.L = []; s.r = []; s.tr = []; s.a = randf() * TAU
	var one: Node3D = null; var w = g.player.weapons[0] if not g.player.weapons.is_empty() else null
	if not P.bare() and w is Dictionary and not (w.get("art") is Array):
		var m: Node3D = ItemArt.model(w)
		if m != null:
			var b := ItemArt.bounds(m); var k: float = ItemArt.view_length(str(m.get_meta("held", "any"))) * 1.4 / maxf(0.01, b.get_longest_axis_size())
			m.scale = Vector3.ONE * k; m.position = -b.get_center() * k; one = Node3D.new(); one.add_child(m); s.long = b.get_longest_axis_size() * k * 0.5
			for x in m.find_children("*", "MeshInstance3D", true, false): x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.material_overlay = _skin_of("steel", 0.3)
	s.bare = one == null
	if s.bare: one = _stone_fist(0.4); s.long = 0.2
	for f in Powers.R.blade_storm.fx: if f.k == "pulse": s.R = float(f.r) - s.long   # (their tips cut just as far as it hits)
	for i in [4, 7, 9, 11][AttackFx.tier()]:
		var x := one if i == 0 else one.duplicate(); s.n.add_child(x); s.L.append(x); s.r.append(1.0)
		if _low() or s.bare: continue
		var t := BladeTrail.new(); t.top_level = true; t.smooth = true; s.n.add_child(t); s.tr.append(t)
	if s.bare and not _low():   # (embers stay in the air behind them: a ribbon looked like a stick the fist sits on)
		s.em = _emit({"s": "spark", "n": 110, "life": [0.25, 0.7], "size": [0.008, 0.02], "v": [0.1, 0.8], "dir": "ball", "g": -1.5, "len": 3.0, "go": true}, "fire", s.n, false); s.em.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	kit().follow(s.n, "pw_whirl", "stone", 1.0)


func _skin_of(lk: String, power := 0.6) -> ShaderMaterial:
	if not _kept.has("skin_" + lk): var m := _paint("pw_hand", lk); m.set_shader_parameter("span", Vector2(-9, -8)); m.set_shader_parameter("power", power); m.set_shader_parameter("grow", 0.001); _kept["skin_" + lk] = m
	return _kept["skin_" + lk]


## round and round at the reach they cut to, drawn in before a wall, below the middle of your sight
func _spin(s: Dictionary, dt: float) -> void:
	s.a = float(s.a) - dt * TAU / 1.15
	var c: Vector3 = _true(_me() + Vector3(0, g.player.jy, 0)); var A := PackedVector3Array()
	for i: int in s.L.size():
		var a: float = s.a + i * TAU / s.L.size(); var v := Vector3(cos(a), 0, sin(a)); var r: float = s.R
		while r > 0.9 and g.dun.is_wall(c.x + v.x * r, c.z + v.z * r): r -= 0.3
		s.r[i] = minf(r, move_toward(float(s.r[i]), r * s.k, dt * 6.0))
		var x: Node3D = s.L[i]; var on := Vector3(sin(a), 0, -cos(a)); var at := c + v * float(s.r[i]) + Vector3(0, 0.78 + 0.16 * sin(a * 2.0 + i), 0)
		var B := _punch_way(on + v * 0.35, "R", (v * 3.0 + Vector3.DOWN).normalized()) if s.bare else AttackFx._along((v + on * 0.35 + Vector3(0, 0.12, 0)).normalized())
		x.global_transform = Transform3D(B.scaled(x.scale), at); x.visible = s.k > 0.05; A.append(at - c - on * 0.15)
		if s.tr.is_empty(): continue
		var e := x.global_basis.y.normalized()
		s.tr[i].push(at + e * s.long * 0.7, at + e * s.long, 0.6 * s.k); s.tr[i].tick(dt)   # (their tips' way, no fan)
	if s.has("em"): s.em.emission_points = A; s.em.emitting = s.go; s.em.seed = randi()


# ---------------------------------------------------------------- a giant

func _rise_tick(dt: float) -> void:
	var p = g.player; var was := rise; var eye := Powers.tn("giant_eye", 0.42)
	var room: float = g.dun.ceil_at(p.x, p.z) - Player.EYE - maxf(0.0, p.jy) - 0.25 if g.dun != null else 9.0   # never through a ceiling
	rise = minf(move_toward(rise, eye if P.flag("giant") else 0.0, dt * 0.6), maxf(0.0, room))
	if rise <= 0.0 and was <= 0.0: _steps = g.ambience.steps_n if g.ambience != null else 0; return
	var k := rise / eye; var big := lerpf(1.0, Powers.tn("giant_arm", 1.18), k)
	g.view_model.transform = Transform3D(Basis.from_scale(Vector3.ONE * big), Vector3(0, -0.2, -0.7) * (1.0 - big))   # (round a spot before you: grown round your eye they would look the same)
	if g.tp.body != null: g.tp.body.scale = Vector3.ONE * Player._stat("body_k", 0.78) * (1.0 + 1.2 * rise / Player.EYE)
	if g.ambience == null or g.ambience.steps_n == _steps: return
	_steps = g.ambience.steps_n
	if k < 0.4 or p.swim: return
	kit().play("pw_step", _me() + _right(_fwd()) * (0.25 if _steps % 2 == 0 else -0.25) + _fwd() * 0.3, {"look": "stone"}); _snd(["slam", -15, 0.6]); g.shake(0.1)


# ---------------------------------------------------------------- every frame

func tick(dt: float) -> void:
	_t += dt; _beat += dt
	_ready_up()
	for i in range(_bits.size() - 1, -1, -1):
		var b: Array = _bits[i]; b[1] += dt
		if not is_instance_valid(b[0]): _bits.remove_at(i)
		elif b[1] < b[2]: b[3].call(b[1] / b[2])
		else:
			_bits.remove_at(i)
			if b[4].is_valid(): b[4].call()
			else: b[0].queue_free()
	for id in P.on: if not _on.has(id) or not _on[id].go: _put(id)   # (you changed place: what runs goes on)
	for id in _on.keys():
		var s: Dictionary = _on[id]
		s.k = move_toward(s.k, 1.0 if s.go else 0.0, dt / 0.35)
		_run(id, s, dt)
		if s.k <= 0.0 and not s.go: _drop(id)
	_rise_tick(dt)
	_hands_tick(dt)
	_edge_tick(dt)


func _drop(id: String) -> void:
	var s: Dictionary = _on[id]; _on.erase(id)
	if id == "time_break": g.env.adjustment_saturation = 1.0
	if id in ["vanishing_smoke", "ghost_walk"]: for x in s.get("L", []): if is_instance_valid(x): x.transparency = 0.0
	if is_instance_valid(s.n): s.n.queue_free()


## you changed place, or died: nothing is left standing. What still runs in you is put up again by tick()
func clear() -> void:
	for id in _on.keys(): _drop(id)
	for b in _bits: if is_instance_valid(b[0]): b[0].queue_free()
	_bits = []; _flash.k = 0.0; _away = 0.0; _shocked = 0.0


# ---------------------------------------------------------------- made ready before you need it

## what your slots hold is drawn once, too small to see, a piece a frame: the first use then costs no hitch (Godot loads a picture and
## builds a shader's program the first time it is drawn)
func _ready_up() -> void:
	var now: Array = P.S().eq.duplicate(); now.append(AttackFx.tier())
	if now != _eq:
		_eq = now
		for id in P.S().eq:
			if id == null: continue
			for u in L.use[""] + L.use.get(id, []):   # ("": what every power may draw)
				var key := "%s|%d" % [u, AttackFx.tier()]
				if not _seen.has(key): _seen[key] = true; _warm.append(u)
	if _warm.is_empty() or g.player.cam == null or not g.player.cam.is_inside_tree() or kit()._live.size() > int(AttackFx.cap("live")) / 2: return
	var w: PackedStringArray = str(_warm.pop_front()).split(":"); var C: Transform3D = g.player.cam.global_transform; var at := C.origin - C.basis.z * 0.9
	var tiny := Vector3(0.004, 0, 0); var A := kit()
	match w[0]:
		"edge": if _flash.k <= 0.0: pulse(Vector3.ZERO, 0.1)
		"zap": zap(at, at + tiny, 0.002, 0.1)
		"ring": _bit(_small(AttackFx._patch(0, 0, 1.06), "pw_ring", at), 0.1, func(_k): pass)
		"stone_fist": var n := _stone_fist(0.002, true); n.position = at; _bit(n, 0.1, func(_k): pass)
		"fist": var n := _small(_fist_mesh("R"), "pw_hand", at); n.material_override = _whole(n.material_override); _bit(n, 0.1, func(_k): pass); _fist_mesh("L")
		"crest": _bit(_small(_crest_mesh(), "pw_crest", at), 0.1, func(_k): pass)
		"plate": _bit(_small(_plates(), "pw_plate", at), 0.1, func(_k): pass)
		"sun": _bit(_small(AttackFx._quad(), "pw_sun", at), 0.1, func(_k): pass)
		"pale": if not _low() and RenderingServer.get_rendering_device() != null: var q := QuadMesh.new(); q.size = Vector2(2, 2); var n := _small(q, "pw_pale", at); n.extra_cull_margin = 16000.0; _bit(n, 0.1, func(_k): pass)
		"air": A.air(at, 0.004, 0.1)
		"beam": var b := A.beam(at, at + tiny, "dragon", 0.002); AttackFx.beam_k(b, 1.0); _bit(b, 0.1, func(_k): pass)
		"mark", "rift":
			if _low(): return
			var m := A.mark(w[1], at.x, at.z, 0.02, "fire") if w[0] == "mark" else A.rift(at.x, at.z, at.x + 0.2, at.z, 0.02, "gold")
			AttackFx.show_k(m, 0.02); _bit(m, 0.1, func(_k): pass)
		"thing":
			var n: Node3D = A.thing(w[1], w[2])
			if n != null: n.position = at; n.scale = Vector3.ONE * 0.004; _bit(n, 0.1, func(_k): pass)
		_:   # a row of plays: one of each of its emitters
			var nm := ":".join(w) if w[0] == "breath" else w[0]
			var rows: Array = AttackFx.D().plays.get(":".join(w), AttackFx.D().plays[w[0]]).L
			for i in rows.size(): if int(rows[i].get("q", 0)) <= AttackFx.tier(): A._go(nm, i, rows[i], w[1], at, 0.004, null)
			if w[0] == "breath": var st := A._stream(w[1], 0.004); AttackFx.aim(st, at, at + tiny); _bit(st, 0.1, func(_k): pass)


func _small(mesh: Mesh, shader: String, at: Vector3) -> MeshInstance3D:
	var n := _sheet(mesh, _paint(shader, "gold")); n.position = at; n.scale = Vector3.ONE * 0.002
	return n
