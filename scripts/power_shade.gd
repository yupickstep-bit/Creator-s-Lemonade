class_name PowerShade
extends Folk
## Your own shape made of smoke: your third-person body as the game draws you, in what you wear and with the weapon you hold, near
## black, see-through toward its edges, a violet light along its rim, wisps rising from its shoulders. It walks and runs as it is
## moved (Folk), without a sound, and fights with your own moves: attack() is the next blow of your weapon (scripts/fp_moves.gd,
## put on its arms by TPMoves), so a shadow strikes the way you do. The powers' shadows are such bodies (power_allies.gd), so is
## the copy a roll leaves (the same shape painted pale), and your own shadow in the ruins.
## Build it ahead and keep it: body() takes some tens of milliseconds. Its colours: data/powers.json _allies.looks.

const SHADE := preload("res://scripts/fx/shade.gdshader")
const HAZE := preload("res://scripts/fx/shade_haze.gdshader")
const WISPS := preload("res://scripts/fx/shade_wisps.gdshader")
static var _mats := {}
static var _wisp: ArrayMesh = null

var g                       # the Game: whose shape it is
var how := "smoke"          # what it is made of: smoke, pale, ghost
var hands: Hands = null     # what its hands do (null: the old box body, which swings by itself)
var arms: Arms = null
var bits: Array = []        # everything drawn of it
var wisps: MeshInstance3D = null
var there := 1.0            # 0 gone .. 1 here
var _was := Vector3.INF     # where it stood last frame, and how its wisps trail behind it
var _trail := Vector3.ZERO


## a new body in your shape. of: "smoke" (your shadow) or "pale" (the copy a roll leaves)
static func body(game, of := "smoke") -> Node3D:
	var b := PowerShade.new()
	b.g = game; b.how = of; b._dressed = true; b.look = false
	var L: Dictionary = game.player.gear_look()
	if not (Folk._pack_ready() and b._put_model(b._dressed_look(L, 11), "")): b._build_look(L, 11)
	b.scale = Vector3.ONE * Player._stat("body_k", 0.78)
	return b


## what a body of that kind is painted with (one for each kind, kept). sh: the shader; bare: without the haze round it
static func mat(of: String, sh: Shader = SHADE, bare := false) -> ShaderMaterial:
	var k := "%s|%s|%s|%s" % [of, sh.resource_path, bare, AttackFx.tier() > 0]
	if not _mats.has(k):
		var C: Dictionary = Powers.D.get("_allies", {}).get("looks", {}).get(of, {})
		var m := ShaderMaterial.new(); m.shader = sh
		m.set_shader_parameter("sheet" if sh == WISPS else "flow", AttackFx.tex("smoke" if sh == WISPS else "flow"))
		m.set_shader_parameter("core", Color(str(C.get("core", "#07050b"))))
		for p in ["rim", "hide", "thin", "stir", "day", "veins", "feet"]:
			var v = C.get(p)
			if v is Array: v = Vector3(v[0], v[1], v[2]) if v.size() > 2 else Vector2(v[0], v[1])
			if bare and p == "rim": v *= 0.6   # (a blade or a fist is nearly all edge: less light on it, and more solid)
			elif bare and p == "hide": v.y = maxf(v.y, v.x * 0.75)
			if v != null: m.set_shader_parameter(p, v)
		if sh == SHADE and C.has("coat") and AttackFx.tier() > 0:
			for q in [["coat", "_albedo.png"], ["hairs", "_normal.png"]]: m.set_shader_parameter(q[0], load("res://assets/models/" + str(C.coat) + q[1]))
			m.set_shader_parameter("fur", float(C.get("fur", 1.0)))
		if sh == HAZE: m.set_shader_parameter("wide", float(C.haze)); m.set_shader_parameter("stir", float(C.haze) * 2.0); m.render_priority = -1
		elif sh == SHADE and not bare and C.has("haze") and AttackFx.tier() > 0: m.next_pass = mat(of, HAZE)
		_mats[k] = m
	return _mats[k]


## how light it is where you are, 0 (night, or under the ground) .. 1 (a clear noon): what is made of light is as much brighter
static func daylight(k: float) -> void:
	for q: String in _mats:
		var C: Dictionary = Powers.D._allies.looks.get(q.get_slice("|", 0), {})
		if C.has("sun"): _mats[q].set_shader_parameter("lit", lerpf(1.0, float(C.sun), k))


## make everything under n of it (hands, helmets and weapons, too small for a haze, go without). Returns what is drawn there (for fade)
static func paint(n: Node, of := "smoke") -> Array:
	var L := n.find_children("*", "MeshInstance3D", true, false)
	for m: MeshInstance3D in L:
		var was := m.material_override as ShaderMaterial; var tuck = was.get_shader_parameter("tuck_mask") if was != null else null
		if tuck != null: m.set_instance_shader_parameter("under", int(tuck) | int(was.get_shader_parameter("hide_mask")) << 9)   # skin stays under what is worn over it
		m.material_override = mat(of, SHADE, m.skin == null); m.material_overlay = null; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return L


## how much of a painted body is there: 0 gone .. 1 all of it
static func fade(L: Array, k: float) -> void:
	for m in L: if is_instance_valid(m): m.set_instance_shader_parameter("there", k)


func show_k(k: float) -> void:
	there = k; visible = k > 0.0
	fade(bits, k)


## a few puffs that leave its shoulders one after another
func _wisps() -> void:
	if _wisp == null:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new(); rng.seed = 5
		for i in 20:
			var c := Color((i + rng.randf() * 0.6) / 20.0, rng.randf(), rng.randf())
			var at := Vector3(lerpf(-1.0, 1.0, fmod(i * 0.382, 1.0)) * 0.27, rng.randf_range(-0.12, 0.03), rng.randf_range(-0.12, 0.03))
			at.y -= absf(at.x) * 0.3
			for q in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				st.set_color(c); st.set_uv(q); st.set_normal(Vector3.UP); st.add_vertex(at)
		_wisp = st.commit()
	wisps = MeshInstance3D.new(); wisps.mesh = _wisp; wisps.material_override = mat(how, WISPS)
	wisps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; wisps.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 3, 2))
	bits.append(wisps)
	var sk := _skel()
	if sk == null: wisps.position.y = 1.42; add_child(wisps); return
	var at2 := BoneAttachment3D.new(); at2.bone_name = "chest"; sk.add_child(at2); at2.add_child(wisps)
	var mid := (sk.get_bone_global_rest(sk.find_bone("upper_arm.L")).origin + sk.get_bone_global_rest(sk.find_bone("upper_arm.R")).origin) * 0.5
	wisps.transform = sk.get_bone_global_rest(sk.find_bone("chest")).affine_inverse() * Transform3D(Basis(), mid)


func _skel() -> Skeleton3D:
	var L := model.find_children("*", "Skeleton3D", true, false) if model != null else []
	return L[0] if not L.is_empty() else null


## its arms are set on once it stands in the world (TPMoves measures them there)
func _ready() -> void:
	super()
	var sk := _skel()
	var R := FPArms.rig_of(sk) if sk != null else {}
	if not R.is_empty():
		hands = Hands.new(); hands.you = g; add_child(hands)
		arms = Arms.new(); arms.name = "TPMoves"; arms.g = hands; arms.of = how; arms.R = R
		sk.add_child(arms); arms._setup(self)
	bits = paint(self, how)
	if how == "smoke": _wisps()
	show_k(there)


func _process(dt: float) -> void:
	super(dt)
	if hands != null and visible and not still: hands.step(dt)
	if arms != null and arms.fresh: arms.fresh = false; bits = find_children("*", "MeshInstance3D", true, false); show_k(there)
	if wisps == null or dt <= 0.0: return
	if _was != Vector3.INF: _trail = _trail.lerp((_was - global_position) * (0.14 / dt), 1.0 - exp(-dt * 8.0)).limit_length(0.9)
	_was = global_position
	wisps.set_instance_shader_parameter("drag", _trail)


## one blow, the next of your weapon's own. Returns after how many seconds it lands
func blow(heavy := false, off := false, len := 0.0) -> float:
	if hands == null: super.attack(); return 0.2
	return hands.blow(heavy, off, len)


func attack() -> void: blow()
func idle() -> bool: return hands == null or (hands.swing <= 0.0 and hands.lswing <= 0.0)


## stand as you stand right now, and stay so. run: you were on the move
func freeze(run: bool) -> void:
	still = true
	if hands != null: hands.freeze(); arms.w = 1.0; arms.wl = 1.0
	if anim == null: return
	anim.play("run" if run and anim.has_animation("run") else "idle", 0.0)
	anim.seek(randf() * anim.current_animation_length, true); anim.pause()


## A second you, as far as TPMoves and FPMoves ask: where its hands are, its own blow, and what your own hands hold
class Hands extends Node:
	var you                                 # the Game
	var player = self                       # (they ask the Game for its player and its moves: here all of it is this)
	var fp_moves := FPMoves.new()
	var vm_parts := {"rh": Node3D.new(), "lh": Node3D.new()}
	var vm_test := {}                       # a pose to hold: {"mv", "t"}
	var vm_fam := "fist"
	var vm_left := ""
	var vm_key := ""
	var vm_hold := {}
	var time := 0.0
	var swing := 0.0
	var lswing := 0.0
	var swing_off := false
	var hvy_t := 0.0
	var bobt := 0.0
	var yaw := 0.0
	var pitch := 0.0
	var vy := 0.0
	var sprint := false

	func _init() -> void:
		fp_moves.g = self
		for k in vm_parts: add_child(vm_parts[k])

	func blow(heavy: bool, off: bool, len: float) -> float:
		var p = you.player
		var t := FPMoves.timing(p.weapons[p.cur], heavy, 9.0) if not p.weapons.is_empty() else Vector2.ZERO
		if t.x <= 0.0: t = Vector2(0.25, 0.5)     # a shot or a spell: the old quarter second, loosed half way
		if len <= 0.0: len = t.x
		if off and vm_left in ["", "bow", "cast"]: lswing = 0.25; return 0.125
		hvy_t = 1.0 if heavy else 0.0; swing_off = off; swing = maxf(len, fp_moves.last_sw + 0.05)
		return len * t.y

	## the hands' places this frame, as Game._update_view_model sets yours
	func step(dt: float) -> void:
		time += dt
		vm_fam = str(you.vm_fam); vm_left = str(you.vm_left); vm_hold = you.vm_hold
		var w = you.player.weapons[you.player.cur] if not you.player.weapons.is_empty() else {}
		var st := FPMoves.stance(vm_fam, vm_left if vm_left in ["shield", "blade", "on"] else "")
		var mv: Dictionary = fp_moves.tick(dt, str(w.get("pat", "fist")), vm_fam)
		var rh: Node3D = vm_parts.rh; var lh: Node3D = vm_parts.lh
		rh.transform = Transform3D(FPMoves.grip_basis(st.rr + mv.rr, mv.rq), st.rp + mv.rp)
		lh.transform = Transform3D(FPMoves.grip_basis(st.lr + mv.lr, mv.lq), st.lp + mv.lp)
		var punching: bool = lswing > 0.0 or (fp_moves.cur_l != "" and not fp_moves.l_swing) or (fp_moves.rec_l > 0.0 and vm_left == "")
		lh.visible = vm_left != "" or vm_fam == "fist" or punching
		if vm_left == "on" and not punching:
			lh.transform = rh.transform * FPArms.on_shaft(FPArms.D().get("holds", {}).get(vm_fam, {}).get("L_on"), rh.transform, FPArms.vec("shoulder", Vector3(0, -0.34, 0.02)) + Vector3(-0.22, 0, 0))
		swing = maxf(0.0, swing - dt); lswing = maxf(0.0, lswing - dt)

	## stand as you stand now, and stay so
	func freeze() -> void:
		vm_fam = str(you.vm_fam); vm_left = str(you.vm_left); vm_hold = you.vm_hold; pitch = you.player.pitch
		for k in vm_parts: vm_parts[k].transform = you.vm_parts[k].transform; vm_parts[k].visible = you.vm_parts[k].visible
		var fm = you.fp_moves
		vm_test = {"mv": fm.cur, "t": fm.t_r} if fm != null and fm.cur != "" else {}


## TPMoves on a body that isn't yours: its hands do what `g` (Hands) says and hold a painted copy of what yours hold
class Arms extends TPMoves:
	var of := "smoke"
	var fresh := false      # it holds something new

	func _hand_look(_body: Folk, _sk: Skeleton3D) -> Array: return [null, []]   # (painted over anyway: finding out what your hands wear reads every vertex of you)

	func _weapon_sync() -> void:
		var h = g; var k := w_key
		g = h.you; super(); g = h
		if w_key == k: return
		fresh = true
		for s in grips: PowerShade.paint(grips[s], of)
