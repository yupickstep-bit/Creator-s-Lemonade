class_name Enemy
extends Node3D
## A monster: a pixel-art billboard with the JS game's movement styles, its attack kit (KIT/KA)
## and the special moves: charges, leaps, rolls, ground slams, flamethrowers and burrowing.
## Position lives in x/z (tile units) like the original; the sprite follows.

const LAYER := 1 << 14   # a monster and what it holds: the light you see them by falls on nothing else (Game.foe_light)
var m: Dictionary
var x := 0.0
var z := 0.0
var hp := 1.0
var max_hp := 1.0
var dmg := 1.0
var ai := "chase"
var spd := 2.0
var cr := 0.3        # collision radius (hits)
var cr0 := 0.0       # cr as set up (growth after that, alphas or a master's size, scales the wall radius too)
var foot := 0.0      # the model's half footprint in metres (EnemyLook), 0 = none
var unst_t := 0.5    # time to its next check that it isn't caught in a wall
var touch_k := 1.2   # its contact damage, times dmg (monsters.json _tune.touch)
var rate_k := 1.0    # its time between attacks, times this (monsters.json _tune.rate_k)
var _cam_a := 0.0    # how far it is faded out because the camera is inside it
static var wall_pad := 0.0   # gate rock is drawn fatter than its tiles (data/gates/landscapes.json wall_pad)
static var wall_cap := 0.42  # largest wall radius a body takes from its model (enemy_models.json wall_fit)
var fly := false
var pow_k := 1.0     # how many extra shots its attacks get (eN in the original)
var cd := 1.0
var ph := 0.0
var phase := 0
var aggro := false
var _was_aggro := false
var snd_t := 0.0             # time to its next bit of chatter
var hurt_snd := 0.0
var dormant := false
var inert := false
var minion := false
var flash := 0.0
var burn := 0.0
var bd := 0.0
var slow := 0.0
var pT := 0.0
var pd := 0.0
var bq := 0          # shots left in a burst
var bT := 0.0
var t_move := 0.0
var side := 1.0
var bob := 0.0
var mines := 0
# special moves
var stunT := 0.0
# combat feel (data/combat_feel.json, scripts/combat_feel.gd)
var tell := 0.0          # an attack on its way: it lands when this runs out (its swing is the warning)
var tell_k := ""
var lungeW := 0.0        # crouched before a pounce
var lmiss := false       # this pounce already went past you (you rolled through it)
var hold_t := 0.0        # standing still while a slam's ground mark fills
var ch_len := 0.85       # how long a charge runs once it starts
var cancel_n := 0        # goes up when it is staggered: a slam it was winding up comes to nothing
var kb := Vector2.ZERO   # knockback (tiles per second), fading
var poise := 0.0         # damage soaked toward a stagger
var poise_imm := 0.0     # no new stagger until this runs out
var big_hit := false     # the model flinches even inside its flinch cooldown
var tilt := 0.0          # leaning back from a blow
var rollW := 0.0
var rollT := 0.0
var rdx := 0.0
var rdz := 0.0
var rb := false
var leapT := 0.0
var ldx := 0.0
var ldz := 0.0
var chW := 0.0
var chargeT := 0.0
var cdx := 0.0
var cdz := 0.0
var chit := false
var wind := 0.0
var flameT := 0.0
var fa := 0.0
var fAcc := 0.0
var back := 0.0
var wst := "up"      # burrowing: up, under, rise
var wT := 2.0
var under := false
var sink := 0.0      # how far a burrower has sunk (0 up, 1 under), eased over motion.sink_t
# pond and sea monsters in the water (data/aqua.json, _aqua): cruise, rise, breach, dive, surf
var aq_on := false   # it is a water monster and is in the water now (else it moves like its base body)
var aq_st := "cruise"
var aq_t := 0.0      # time left in this state (cruise: until it may attack again)
var aq_y := 0.0      # its body's centre, metres from the water surface
var aq_dir := Vector2.ZERO    # its attack line in a breach
var aq_face := Vector2.ZERO   # where it swims (it faces this way)
var aq_bit := false
var aq_fired := false
var aq_flip := 0.0
var aq_stuck := 0.0
var aq_wander := Vector2.ZERO
var aq_wt := 0.0
var aq_fx := 0.0
var aq_at := Vector3.ZERO     # where it was a moment ago (x, z, time left): stuck in a cove, it swims off somewhere new
var pitch := 0.0     # nose up (-) or down (+), added to the model's lean (EnemyLook)
var sub := false     # wholly under the water: blows do data/aqua.json sub_dmg unless you dive too
static var _aqd := {}
var _aqc := {}
var ex := 0.0
var ez := 0.0
var lz := 0.0        # laser glare
var body_mesh: Node3D         # the old puffed sprite (MeshInstance3D), or the pack model (EnemyLook)
var gear := ""              # which kind of its body it is (goblins: sword, archer, bomb, shaman; MonsterGear)
var look: EnemyLook          # the art-pack model this monster wears, if it has one (data/enemy_models.json)
var shadow_mi: MeshInstance3D
var yaw := 0.0       # which way the body faces (turns toward you a little slowly)
var anim_ph := 0.0
var _tint := Color.WHITE
var _flash_v := -1.0
# status effects
var st := {}         # named effects (FXD): {t, t0, d, n, ...}
var stk := {}        # stacking effects (PROC): {n, dps, t, t0, ch}
var frzT := 0.0      # frozen solid
var M := {}          # this frame's combined modifiers (port of NOFX + fxTick)
var moved := false
var vel := 0.0       # its own speed this tick (tiles/s; knockback not counted): EnemyLook matches its steps to it
var mdir := Vector2.ZERO   # which way it moved this tick (unit, or zero)
var yaw_v := 0.0     # how fast it is turning (the spring in animate)
static var _mo := {}
var imm_t := 0.0
var lift := 0.0
# spawner portals
var sp_nx := 0
var sp_nz := 0
var sp_hits := 0
var sp_hit_cd := 0.0
var sp_disabled := false
var sp_t := 0.5
var kids := 0
var near := 0.3        # how close its middle may come to yours: its own radius, and your horse's body while you ride
var vol_t := -9.0      # when a shot of its last volley first hit you (Game.volley_k)
var worth := 1.0      # how many of its kind it stands for: what it gives when it falls (Game.start_floor, Game.kill)
var took: Array = []   # [when, how much health] of its last blows on you (Strikes._room)
var portal: MeshInstance3D
var spawned_by = null      # weakref to the spawner that let this one out
# smart fighting (scripts/tactics.gd, data/tactics.json; nothing saved)
var aware_t := 0.0     # how long it has been fighting you: no dodging in its first moments
var tac_cd := 0.0      # until it may try to read another swing
var tac_scd := 0.0     # until it may try to sidestep another shot
var dodge_v := Vector2.ZERO   # a dodge step in progress (tiles per second)
var dodge_t := 0.0
var slot_a := INF      # its place round you in a pack (angle), INF = none
var no_token := false  # it waits its turn at the edge of the fight (no touching, no cuts)
var retreat_t := 0.0   # falling back while hurt
var retreated := false # it has had its one chance to fall back this life
var cover := Vector2.INF
var tac_stuck := 0.0
var tac_far := 0.0     # the furthest it got from you while falling back
var tac_al := false    # it has called the pack once
var kite_t := 0.0      # a shooter's strafe flips (and a fighter's, pacing before you)
var kside := 1.0
# its attacks (scripts/strikes.gd, data/foes; nothing saved)
var sk_on := -1           # it fights by a table (1), the old way (0), not asked yet (-1)
var sk_row := {}          # its table
var sk := {}              # the attack under way, {} = none
var sk_ph := 0            # 0 none, 1 wind-up (it turns with you), 2 its line is set, then its active moment, 3 open, recovering
var sk_t := 0.0           # how long it has run, in its own time ...
var sk_v := 1.0           # ... which goes slower when it is chilled
var sk_T := 0.0           # when it lands
var sk_act := 0.0         # how long it can touch you from then
var sk_end := 0.0         # when it is over
var sk_dir := Vector2.ZERO   # the line it strikes along
var sk_at := Vector2.ZERO    # where an area blow lands
var sk_go := 0.0          # how far it still has to lunge, and how fast it goes
var sk_gv := 0.0
var sk_snd := false       # its whoosh is out
var sk_let := false       # its active moment has begun
var sk_spent := false     # it has found you (or you rolled through it): it can't touch you again
var sk_went := false      # it has decided about the next of its combination
var sk_last := ""         # its last attack (it varies them)
var sk_cds := {}          # when it may use an attack again (by name, game time)
var sk_took := 0          # your blows on it since it last began one
var sk_side := 0.0        # which way the last of them swept (CombatFeel.swing_dir): the way it is knocked
var sk_rest := 0.0        # it has just struck: the others' turn (tactics)
var sk_run := false       # it runs, flies or digs through its attack (strike_kinds.gd): your body doesn't stop it
var sk_pace := false      # it is pacing before you this frame (it keeps facing you)
var fw := ""              # how: circle, in, off, hold
var bph := 1              # a boss's phase
var pz := 0.0             # what is left of its hidden poise bar, its size, and how long since you last hit it
var pz_max := 0.0
var pz_t := 0.0
var stag := 0.0           # staggered: open, and hurt more
var flinch_at := 0.0      # when a solid blow may break off its wind-up again (game time)
# what it knows and wants (scripts/foe_mind.gd; nothing saved)
var ms := ""              # its state: idle, patrol, suspicious, chase, combat, staggered, home
var ms_t := 0.0           # how long it has been in it
var ms_n := 0.0           # until when (idle, searching)
var home := Vector2.INF   # where it was set down
var home_yaw := 0.0
var gaze := 0.0           # which way it looks while it is calm, or can't see you
var goal := Vector2.INF   # where it strolls to
var note := 0.0           # how far it has noticed you (1 = it comes)
var seen_at := Vector2.INF   # where it last saw or heard you
var lost_t := 0.0         # how long it hasn't seen you
var way := PackedVector2Array()   # its way round the walls
var way_t := 0.0
var led := Vector2.INF    # where a script leads it this frame in place of you: raiders on the march, ambushers to their wagon
var rolls := 0.0          # how much you have rolled lately, and stayed at its back
var back_t := 0.0
var react_t := 0.0        # it saw you drink (or you won't stop swinging): in a moment it answers
var start_t := 0.0        # it has just noticed you: it stands and stares until then (game time)


func _exit_tree() -> void:
	if spawned_by != null:
		var me = spawned_by.get_ref()
		if me != null and is_instance_valid(me): me.kids = max(0, me.kids - 1)
const NOFX := {"mv": 1.0, "rate": 1.0, "out": 1.0, "in": 1.0, "critIn": 0.0, "inacc": 0.0, "brit": 1.0, "mark": 1.0, "fumble": 0.0}


func setup(mon: Dictionary, px: float, pz: float, floor_n: int) -> void:
	m = mon; x = px; z = pz
	var a: Array = DB.AI.get(m["body"], ["chase", 2.0])
	ai = a[0]
	spd = float(a[1]) * (DB.mv("elder_k", 1.1) if m.get("elder", false) else 1.0) * (DB.mv("boss_k", 0.8) if m.get("boss", false) else 1.0)
	pow_k = 1.8 if m.get("guardian", false) else (1.6 if m.get("boss", false) else (1.35 if m.get("elder", false) else 1.0))
	var sc := DB.diff(floor_n)
	var bm := 1.5 if m.get("boss", false) else 1.0
	hp = m["hp"] * sc * bm; max_hp = hp
	dmg = m["dmg"] * DB.diffd(floor_n) * (1.2 if m.get("boss", false) else 1.0)
	cr = m["s"] * 0.32; cr0 = cr
	touch_k = DB.touch_k(str(m["body"]))
	rate_k = float((DB.mt("rate_k", {}) as Dictionary).get(str(m["body"]), 1.0))
	fly = m.get("fly", false)
	cd = 1.0 + randf() * 2.0
	ph = randf() * TAU
	side = 1.0 if randf() < 0.5 else -1.0
	if m["body"] == "spawner":
		ai = "spawner"; hp = 1e9; max_hp = 1e9; cd = 99.0; cr = 0.42; cr0 = cr
		_make_portal(); _place(0.0); return
	# the art-pack model (Batch 4); without one, the old puffed body
	look = EnemyLook.make(m, self)
	gear = MonsterGear.kind_for(m)
	if look != null:
		body_mesh = look
		add_child(look)
		foot = look.foot
		if look.model != null: MonsterGear.hold(look.model, str(m["body"]), gear, look.box_h)
	else:
		# the puffed 3D body, shared by every monster of this kind (port of mon3D)
		var key := Tex.monster_key(m)
		var tex := Tex.monster(m)
		var pm := MeshInstance3D.new()
		# the shape only depends on the outline, so all 8 colour variants of a body share one mesh
		var shape_key: String = m["body"] + ("_crown" if (m.get("elder", false) or m.get("boss", false)) else "")
		pm.mesh = Puff.mesh_for(shape_key, tex.get_image())
		pm.material_override = Puff.material_for(key, tex)
		var img_h: float = tex.get_height() / float(tex.get_width())
		pm.scale = Vector3(m["s"], m["s"] * img_h, m["s"])
		body_mesh = pm
		add_child(body_mesh)
	if look == null or not look.C.get("pale", false):
		for q in [body_mesh] + body_mesh.find_children("*", "GeometryInstance3D", true, false): if q is GeometryInstance3D: q.layers |= LAYER
	var sh: Array = Puff.shadow()
	shadow_mi = MeshInstance3D.new(); shadow_mi.mesh = sh[0]; shadow_mi.material_override = sh[1]
	shadow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow_mi)
	shadow_mi.scale = Vector3(m["s"] * 0.74, 1, m["s"] * 0.5)
	yaw = randf() * TAU
	_place(0.0)


## a dark stone arch on the wall with a dim purple glow and bright runes (the spawner picture)
func _make_portal() -> void:
	portal = MeshInstance3D.new()
	var fm := BoxMesh.new(); fm.size = Vector3(1.05, 1.4, 0.1); portal.mesh = fm
	portal.material_override = HouseKit.mat("world/quarry_rock", Color(0.5, 0.42, 0.52))
	add_child(portal)
	for q in [[Vector3(0.17, 1.24, 0.2), Vector3(-0.47, -0.06, 0.05)], [Vector3(0.17, 1.24, 0.2), Vector3(0.47, -0.06, 0.05)], [Vector3(1.26, 0.17, 0.26), Vector3(0, 0.64, 0.05)]]:   # its jambs and lintel stand out of the wall
		HouseKit._box(portal, q[0], q[1], HouseKit.mat("world/quarry_rock", Color(0.8, 0.7, 0.84))).set_meta("stone", true)
	var inner := MeshInstance3D.new(); var im := BoxMesh.new(); im.size = Vector3(0.8, 1.15, 0.04); inner.mesh = im
	var imat := StandardMaterial3D.new(); imat.albedo_color = Color("#2a1838"); imat.emission_enabled = true
	imat.emission = Color("#8a3ac8"); imat.emission_energy_multiplier = 0.45
	inner.material_override = imat; inner.position = Vector3(0, -0.02, 0.05); inner.name = "Inner"
	portal.add_child(inner)
	var rmat := StandardMaterial3D.new(); rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rmat.albedo_color = Color("#e0b0ff")
	for ry in [-0.3, 0.0, 0.3]:
		var r := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = Vector3(0.18, 0.05, 0.02); r.mesh = rb
		r.material_override = rmat; r.position = Vector3(0, ry, 0.08); r.name = "Rune"; portal.add_child(r)
	var l := OmniLight3D.new(); l.light_color = Color("#c46bff"); l.light_energy = 0.8; l.omni_range = 3.0; l.name = "Glow"
	add_child(l)


## dying: the model stays where it fell and plays its death clip (called by Game.kill)
func leave_body() -> void:
	if look: look.leave_body()


func portal_face(nx: int, nz: int) -> void:
	if portal: portal.rotation.y = atan2(nx, nz)
	position = Vector3(x - nx * 0.3, 0.75, z - nz * 0.3)


func portal_off() -> void:
	if portal:
		for c in portal.get_children(): c.visible = c.has_meta("stone")
	var l = get_node_or_null("Glow")
	if l: l.visible = false


func eN(n: int) -> int:
	return maxi(1, roundi(n * pow_k))


## how near a wall its body may come (movement only: hits keep cr). A long or wide model keeps its drawn
## body out of the rock: its footprint * wall_fit.k, plus the gate's rock pad, never past wall_cap (corridors are
## 1 tile wide), and never below its hitbox (bosses keep cr).
func wall_r() -> float:
	var k: float = cr / cr0 if cr0 > 0.0 else 1.0
	var fit: float = foot * k * float((EnemyLook.data().get("wall_fit", {}) as Dictionary).get("k", 0.8))
	return maxf(cr, minf(maxf(cr, fit) + wall_pad, wall_cap))


## where this body may move in the place you are now (Game.enter_wild / leave_wild, Gates.enter)
static func set_walls(wild: bool, pad: float = 0.0) -> void:
	var F: Dictionary = EnemyLook.data().get("wall_fit", {})
	wall_cap = float(F.get("cap_wild", 0.7)) if wild else float(F.get("cap_grid", 0.42))
	wall_pad = pad


func eye_y(t: float) -> float:
	if aq_on: return aq_y + _aq_half() * 0.5
	return 0.95 + sin(t * 3.0 + ph) * 0.08 if fly else m["s"] / 2.0


## a spawner keeps letting fast monsters out while you're near (port of the spawner AI)
func _spawner_tick(dt: float, g) -> void:
	sp_hit_cd -= dt
	flash = max(0.0, flash - dt)
	if sp_disabled: return
	var d: float = Vector2(g.player.x - x, g.player.z - z).length()
	if d < 9.0 and g.dun.los(x + sp_nx * 0.4, z + sp_nz * 0.4, g.player.x, g.player.z): aggro = true
	if not aggro: return
	sp_t -= dt
	if sp_t <= 0.0 and kids < 5 and g.enemies.size() < 45:
		sp_t = max(1.1, 2.4 - g.floor_n * 0.06)
		var a := randf() * TAU
		var e2 = g.spawn(g.extras.swarm_pool().pick_random(), x + sp_nx * 0.5 + cos(a) * 0.25, z + sp_nz * 0.5 + sin(a) * 0.25)
		e2.aggro = true; e2.minion = true; kids += 1
		e2.spawned_by = weakref(self)
		g.fx_ring(Vector3(x, 0.05, z), 0.6, Color("#c46bff"))


func _place(t: float) -> void:
	if ai == "spawner": return
	var y0: float
	if aq_on: y0 = aq_y   # in the water: its own depth under (or over) the surface
	else:
		y0 = eye_y(t) + bob + lift - m["s"] * 0.9 * sink
		if look != null and look.aq_c and not fly: y0 += look.half_h - float(m["s"]) * 0.5   # a water body's model is centred: on land it lies on the ground
	position = Vector3(x, y0 + Wild.gy(x, z), z)
	visible = sink < 0.999   # a burrower sinks out of sight, then comes up the same way
	if shadow_mi: shadow_mi.position = Vector3(0, 0.02 - y0, 0); shadow_mi.visible = sink < 0.5 and not aq_on and y0 < 3.0


## per-monster colour and hit flash, without breaking the shared material
func _set_look(tint: Color, fl: float) -> void:
	if body_mesh == null: return
	if tint == _tint and fl == _flash_v: return
	_tint = tint; _flash_v = fl
	if look: look.set_look(tint, fl); return
	(body_mesh as MeshInstance3D).set_instance_shader_parameter("tint", tint)
	(body_mesh as MeshInstance3D).set_instance_shader_parameter("flash", fl)


## turn toward you and come alive: waddle when walking, breathe when standing, rear back before an attack,
## lean in on a charge (port of en3dTick)
## enemy_models.json "motion": turning, walking and sinking numbers
static func motion() -> Dictionary:
	if _mo.is_empty(): _mo = EnemyLook.data().get("motion", {"_": 0})
	return _mo


## styles that keep facing you while they move (they strafe, circle or back off)
const FACE_PLAYER := ["skitter", "juke", "hover", "kite", "orbit", "flank", "creep"]


## where it wants to face: along a charge, leap or roll while it runs; where it walks, unless it strafes about you
## or is about to attack; else you. Frozen or stunned, where it already faces.
func face_dir(px: float, pz: float) -> float:
	if frzT > 0.0 or stunT > 0.0 or M.get("stun", false): return yaw
	if aq_on and aq_face.length_squared() > 0.01: return atan2(aq_face.x, aq_face.y)   # a swimmer faces where it swims
	if chargeT > 0.0: return atan2(cdx, cdz)
	if leapT > 0.0: return atan2(ldx, ldz)
	if rollT > 0.0: return atan2(rdx, rdz)
	if sk_ph > 0 and sk.get("tail", false): return yaw if sk_ph > 1 else atan2(x - px, z - pz)   # it turns its back on you: the tail comes round
	if sk_ph >= 2: return atan2(sk_dir.x, sk_dir.y)   # its attack's line is set
	if sk_ph == 1 and str(sk.get("kind", "")) == "pound" and sk_at.distance_to(Vector2(x, z)) > 0.1: return atan2(sk_at.x - x, sk_at.y - z)   # it looks where it will strike
	if led != Vector2.INF: return atan2(mdir.x, mdir.y) if moved else atan2(led.x - x, led.y - z)   # on its way there, or at it
	if sk_on == 1 and (not aggro or lost_t > 0.3): return gaze   # calm, or looking for you
	var readying: bool = sk_ph == 1 or sk_pace or wind > 0.0 or chW > 0.0 or rollW > 0.0 or lungeW > 0.0 or hold_t > 0.0 or tell > 0.0 or (cd < 0.3 and aggro)
	if not readying and ai not in FACE_PLAYER and vel > float(motion().get("stop_v", 0.25)) * 2.0 and mdir != Vector2.ZERO:
		return atan2(mdir.x, mdir.y)
	return atan2(px - x, pz - z)


## turn like a body with weight: a spring toward where it wants to face (critically damped, quicker for small
## bodies), never faster than motion.turn_max
func turn(dt: float, px: float, pz: float) -> void:
	if frzT > 0.0 or stunT > 0.0 or M.get("stun", false): yaw_v = 0.0; return   # held fast: it doesn't turn at all
	var Mo := motion()
	var err := wrapf(face_dir(px, pz) - yaw, -PI, PI)
	var k: float = float(Mo.get("turn_k", 40.0)) / maxf(0.6, float(m.get("s", 1.0)))
	var tm := float(Mo.get("turn_max", 6.0))
	if sk_on == 1: tm = float(sk_row.get("turn", tm)) * (1.0 if aggro else FoeMind.num("calm_turn", 0.6))
	yaw_v = clampf(yaw_v + (err * k - yaw_v * 2.0 * sqrt(k)) * dt, -tm, tm)
	var st := yaw_v * dt
	if absf(st) > absf(err) and signf(st) == signf(err): st = err; yaw_v *= 0.5   # don't swing past it
	yaw = wrapf(yaw + st, -PI, PI)


func animate(dt: float, px: float, pz: float) -> void:
	if body_mesh == null: return
	turn(dt, px, pz)
	if look: return   # the model turns itself (yaw) and its clips do the walking and breathing
	anim_ph += dt * (9.0 if moved else 0.0)
	var breath := sin(Time.get_ticks_msec() * 0.003 + ph) * 0.03
	var lean_x := 0.0
	if chargeT > 0.0 or leapT > 0.0 or rollT > 0.0 or sk_ph == 2: lean_x = 0.22
	elif sk_ph == 1 or wind > 0.0 or chW > 0.0 or rollW > 0.0 or lungeW > 0.0 or hold_t > 0.0 or tell > 0.0 or (cd < 0.3 and aggro): lean_x = -0.16
	lean_x -= tilt; tilt = move_toward(tilt, 0.0, dt * 1.6)
	var lz2 := sin(anim_ph) * 0.09 if moved else 0.0
	body_mesh.rotation = Vector3(lerp(body_mesh.rotation.x, lean_x, min(1.0, dt * 10.0)), yaw, lerp(body_mesh.rotation.z, lz2, min(1.0, dt * 10.0)))
	var img_h: float = body_mesh.scale.y / max(0.001, body_mesh.scale.x)
	var s0: float = m["s"]
	body_mesh.scale = Vector3(s0 * (1.0 - breath * 0.5), s0 * img_h * (1.0 + breath) if not moved else s0 * img_h * (1.0 + abs(sin(anim_ph)) * 0.05), s0)


## one frame of thinking: move by style, special moves, then attack if it can see you
func tick(dt: float, g) -> void:
	var p = g.player
	var t: float = g.time
	flash = max(0.0, flash - dt)
	lz = max(0.0, lz - dt)
	var tint := Color("#ffb0b0") if lz > 0.0 else (Color("#9fd8ff") if slow > 0.0 else Color.WHITE)
	if burn > 0.0: burn -= dt; hp -= bd * dt
	if pT > 0.0: pT -= dt; hp -= pd * dt
	slow = max(0.0, slow - dt)
	if ai == "spawner":
		_spawner_tick(dt, g); return
	if inert:   # a cocoon: it only sits and pulses
		_set_look(tint, flash); _place(t); return
	M = fx_tick(dt, g)
	if not stk.is_empty() or frzT > 0.0: stk_tick(dt)
	if M.get("tint", null) != null and lz <= 0.0: tint = M.tint
	if frzT > 0.0: tint = Color("#bfeaff")
	_set_look(tint, 1.0 if flash > 0.0 else 0.0)
	if hp <= 0.0: return
	# exiled: gone from the fight for a moment
	if M.get("hide", false): visible = false; return
	if ai == "colo": return   # the Colossus moves and fights through its own controller (extras.gd)
	# a water monster in the water swims by its own rules (_aqua); anywhere else it moves as its base body
	aq_on = has_meta("aq") and g.dun.has_method("in_water") and g.dun.in_water(x, z)
	if not aq_on: sub = false; pitch = 0.0
	# a blow's knockback carries it back, fading
	var wr := wall_r()
	if kb.length_squared() > 0.0004:
		var kst: Vector2 = kb * dt   # stacked pushes can be big: small steps, so it never jumps a wall
		var kn := maxi(1, ceili(kst.length() / (0.5 * wr)))
		for i in kn: g.dun.move(self, kst.x / kn, kst.y / kn, wr)
		kb = kb.lerp(Vector2.ZERO, minf(1.0, dt * CombatFeel.num("react.knock.decay", 9.0)))
	else: kb = Vector2.ZERO
	# smart fighting: its clocks, and a dodge step carrying it aside
	tac_cd -= dt; tac_scd -= dt; sk_rest -= dt
	if retreat_t > 0.0:
		retreat_t -= dt
		if not moved and cover != Vector2.INF and Vector2(cover.x - x, cover.y - z).length() > 0.3: tac_stuck += dt
		else: tac_stuck = 0.0
		if retreat_t <= 0.0 and g.tactics: g.tactics._end_retreat(self)   # (here, or it could strike the moment its time is up)
	if aggro: aware_t += dt
	if dodge_t > 0.0:
		var dst := minf(dt, dodge_t); dodge_t -= dt
		g.dun.move(self, dodge_v.x * dst, dodge_v.y * dst, wr)
	# anything that left it overlapping a wall (a door shutting, growing as an alpha) pushes it back out
	unst_t -= dt
	if unst_t <= 0.0:
		unst_t = float((EnemyLook.data().get("wall_fit", {}) as Dictionary).get("unstick_t", 0.5))
		if g.dun.has_method("unstick"): g.dun.unstick(self, wr)
	if under or sink > 0.0: sink = move_toward(sink, 1.0 if under else 0.0, dt / maxf(0.01, float(motion().get("sink_t", 0.25))))
	moved = false; vel = 0.0; mdir = Vector2.ZERO   # (worked out again once it has moved)
	poise_imm -= dt; stag = maxf(0.0, stag - dt); pz_t += dt
	if pz < pz_max and pz_t > Strikes.num("poise.back", 3.0): pz = pz_max   # left alone, it finds its feet again
	if poise > 0.0: poise = maxf(0.0, poise - max_hp * CombatFeel.num("react.poise.decay", 0.06) * dt)
	# the Cave Troll slowly heals (not a boss that borrows its body: a lord's or a gate master's health is too big for it)
	if m["body"] == "troll" and not m.get("boss", false) and not M.get("noHeal", false): hp = min(max_hp, hp + max_hp * 0.004 * dt)
	var x_was := x; var z_was := z
	var dx: float = p.x - x; var dz: float = p.z - z
	var d := maxf(0.001, sqrt(dx * dx + dz * dz))
	var wide := maxf(maxf(0.0, cr - 2.5) * 2.0, float(sk_row.get("far", 10.0)) - 10.0)   # (measured from its middle: a God Dragon's skin is 4.5 m from there; a table's "far" says from how far off it attacks, for what you meet on open ground)
	var sees: bool = d < 11.0 + wide and g.dun.los(x, z, p.x, p.z)
	if dormant:
		# (a lord in its hall wakes when you step inside, Extras.doors_tick, or shoot it: not when it sees you out in the passage, or its doors slam before you are in)
		var hall: bool = self == g.guard and g.extras.boss_room != null and g.extras.colo == null
		if (flash > 0.0) if hall else (d < 6.0 and sees): dormant = false; aggro = true; g.on_boss_wake(self)
		_place(t); return
	if sk_on < 0 and g.strikes: g.strikes.ask(self)
	var minded: bool = sk_on == 1 and g.mind != null   # it has a table of its own: a mind too (foe_mind.gd)
	if minded: g.mind.sense(self, dt, d, sees)
	elif (sees and d < 9.0 and (g.spec.veil <= g.spec.clock or Spec.big(self))) or flash > 0.0: aggro = true   # (smoke or a veil hides you from all but the big ones)
	_voice_tick(dt, d)
	if not aggro:
		if sk_ph > 0: g.strikes.stop(self)   # it lost interest: no blow left hanging
		if minded: g.mind.calm(self, dt, d); _settle(dt, g, t, x_was, z_was)
		else: _place(t)
		return
	var ux := dx / d; var uz := dz / d
	var chl: float = 1.0 - 0.12 * stk.slow.n if stk.has("slow") else 1.0
	var held: bool = frzT > 0.0 or M.get("stun", false)
	near = cr + (float((DB.mt("touch", {}) as Dictionary).get("ride", 0.0)) if g.mounts != null and g.mounts.riding() else 0.0)
	var sp: float = spd * (0.5 if slow > 0.0 else 1.0) * chl * M.mv * dt * (0.0 if held or M.get("root", false) else 1.0)
	if minded and d > 4.0: sp *= float(sk_row.get("run", 1.0))   # it runs to catch up
	bob = 0.0
	sk_pace = false
	t_move -= dt
	var busy := true
	# special moves take over movement while they run
	if (held or stunT > 0.0) and (hold_t > 0.0 or lungeW > 0.0 or chW > 0.0 or rollW > 0.0):
		hold_t = 0.0; lungeW = 0.0; chW = 0.0; rollW = 0.0; ch_len = 0.85; cancel_n += 1
	if (held or stunT > 0.0) and sk_ph > 0: g.strikes.stop(self)
	if held:
		pass
	elif stunT > 0.0:
		stunT -= dt
	elif lungeW > 0.0:   # crouched: then it springs at where you are now
		lungeW -= dt
		if lungeW <= 0.0: leapT = 0.4; ldx = ux; ldz = uz; lmiss = false
	elif hold_t > 0.0:   # its slam's ground mark is filling
		hold_t -= dt
	elif rollW > 0.0:
		rollW -= dt
		if rollW <= 0.0: rollT = DB.mv("roll_t", 1.6); rdx = ux; rdz = uz; rb = false
	elif rollT > 0.0:
		rollT -= dt
		var x0 := x; var z0 := z
		var rv := DB.mv("roll_v", 8.0)
		g.dun.move(self, rdx * rv * dt, rdz * rv * dt, wr)
		if Vector2(x - x0, z - z0).length() < rv * dt * 0.3:
			if not rb:
				rb = true
				if abs(x - x0) < 1e-4: rdx = -rdx
				if abs(z - z0) < 1e-4: rdz = -rdz
				g.shake(0.12)
			else:
				rollT = 0.0; stunT = 0.9
		if d < near + 0.5 and g.feel and g.feel.dodged(self): pass   # rolled through it
		elif d < near + 0.5 and p.inv <= 0.0:
			p.hurt_by(dmg * 1.6, m.el, self); p.inv = 0.7; rollT = 0.0; stunT = 0.5
	elif leapT > 0.0:
		leapT -= dt
		var lv := DB.mv("leap_v", 9.0)
		g.dun.move(self, ldx * lv * dt, ldz * lv * dt, wr)
		bob = sin(clamp(leapT / 0.4, 0.0, 1.0) * PI) * 0.4
		if d < near + 0.5 and not lmiss and g.feel and g.feel.dodged(self): lmiss = true   # it sails past you
		elif d < near + 0.5 and not lmiss and p.inv <= 0.0:
			p.hurt_by(dmg * 1.4, m.el if m.el != "" else "poison", self); p.inv = 0.6; leapT = 0.0
	elif chW > 0.0:
		chW -= dt
		if chW <= 0.0: chargeT = ch_len; ch_len = 0.85; chit = false; cdx = ux; cdz = uz
	elif chargeT > 0.0:
		chargeT -= dt
		var cv := DB.mv("charge_v", 8.5)
		g.dun.move(self, cdx * cv * dt, cdz * cv * dt, wr)
		if d < near + 0.55 and not chit:
			chit = true
			if not (g.feel and g.feel.dodged(self)): p.hurt_by(dmg * 2.2, m.el, self); g.shake(0.45)
	elif sk_ph > 0: g.strikes.tick_e(self, dt, d, ux, uz)   # an attack under way (strikes.gd)
	else:
		busy = false
	if aq_on: _aqua(dt, g, d, ux, uz, sp, sees, busy or held or M.get("root", false))
	elif not busy and not held and not M.get("root", false) and dodge_t <= 0.0 and not (g.strikes and g.strikes.pace(self, dt, d, ux, uz, sp, sees)):
		var vt: Vector3 = Vector3(d, ux, uz)
		if led != Vector2.INF:   # to within a metre and a half of it (never while a blow is under way: then it is busy)
			var u: Vector2 = g.mind.way_to(self, led)
			vt = Vector3(led.distance_to(Vector2(x, z)) + near - 1.2, u.x, u.y)
		elif minded and (lost_t > 0.3 or g.time < start_t): vt = g.mind.track(self, dt)   # it can't see you: to where it last did
		elif g.tactics: vt = g.tactics.target_for(self, d, ux, uz, dt)   # where it wants to be (tactics.gd)
		if vt.x >= 0.0: _move(dt, g, vt.x, vt.y, vt.z, sp, t)   # (below 0: it has reached its place and stands)
	# flamethrower: a stream of fire that turns to follow you
	if flameT > 0.0:
		flameT -= dt
		var ta := atan2(p.z - z, p.x - x)
		fa += clamp(wrapf(ta - fa, -PI, PI), -1.3 * dt, 1.3 * dt)
		fAcc += dt
		while fAcc > 0.045:
			fAcc -= 0.045
			var a := fa + (randf() - 0.5) * 0.36
			var y := maxf(0.5, eye_y(t) * 0.7)
			g.e_proj(self, Vector3(x + cos(a) * cr, y, z + sin(a) * cr), Vector3(cos(a) * 7.5, (Player.EYE - 0.3 - y) / 4.0 * 7.5, sin(a) * 7.5),
				{"flame": true, "l": 0.6, "el": "fire", "tx": "flame", "sz": 1.1, "dm": 0.3})
	# touching you hurts for the close-in fighters that have no blows of their own
	if sk_on != 1 and ai in ["hop", "swoop", "chase", "juke", "scurry", "skitter", "phase", "charger"] and not under and not aq_on and d < near + 0.45 and p.inv <= 0.0 and not busy and not held and not M.get("noAct", false) and not no_token and dodge_t <= 0.0:
		p.hurt_by(minf(dmg * touch_k * M.out, INF if m.get("boss", false) or g.strikes == null else g.strikes.most(self)), el_now(), self); p.inv = float((DB.mt("touch", {}) as Dictionary).get("every", 0.9))
		if ai == "swoop": back = 0.9
		else: kb += Vector2(-ux, -uz) * 0.8 * CombatFeel.num("react.knock.decay", 9.0)   # a shove back, carried by the knockback
	# keep a body's width from you
	var gap: float = 0.4 + near
	var nd := Vector2(p.x - x, p.z - z).length()
	if nd < gap and chargeT <= 0.0 and rollT <= 0.0 and not sk_run:
		var nx: float = (p.x - x) / maxf(nd, 0.001); var nz: float = (p.z - z) / maxf(nd, 0.001)
		g.dun.move(self, -nx * (gap - nd), -nz * (gap - nd), wr)
	# attacking
	var s_mul: float = 1.0 - 0.12 * stk.slow.n if stk.has("slow") else 1.0
	if aq_on: pass   # in the water it attacks from its own states (_aqua: a breach's bite, a surfaced shot)
	elif sees and d < 10.0 + wide and not under and stunT <= 0.0 and not held and not M.get("noShoot", false) and not M.get("noAct", false) and retreat_t <= 0.0:
		cd -= dt * (0.5 if slow > 0.0 else 1.0) * M.rate * s_mul
		if tell > 0.0:   # the warning runs out: the attack lands
			tell -= dt
			if tell <= 0.0:
				var k2 := tell_k; tell_k = ""
				if k2 != "": g.attack(self, k2)
		elif cd <= 0.0 and sk_on == 1 and (busy or g.strikes.turn(self, d, ux, uz)): pass   # an attack, or it bides its time
		elif cd <= 0.0:
			cd = float(m["rate"]) * rate_k * randf_range(0.8, 1.2)
			if M.fumble > 0.0 and randf() < M.fumble: g.pop_text(self, "fumble", Color("#c0a080"))
			else: fire(g)
	elif tell > 0.0: tell = 0.0; tell_k = ""   # it lost sight of you or was knocked off balance: the attack is lost
	if bq > 0:
		bT -= dt
		if bT <= 0.0: bT = 0.12; bq -= 1; g.enemy_shot(self, 0.0, 5.0, false)
	_settle(dt, g, t, x_was, z_was)
	led = Vector2.INF


## the end of its frame: how it moved, which way it turns, where it stands
func _settle(dt: float, g, t: float, x_was: float, z_was: float) -> void:
	var stp := Vector2(x - x_was, z - z_was)
	moved = stp.length() > 0.001
	vel = stp.length() / dt if dt > 0.0 else 0.0
	mdir = stp.normalized() if moved else Vector2.ZERO
	lift = lerp(lift, 0.55 if M.get("lift", false) else 0.0, min(1.0, dt * 6.0))
	animate(dt, g.player.x, g.player.z)
	_place(t)
	_cam_fade(g)


## the camera is inside its body (a breaching shark, a big foe pressed on you): it fades out instead of filling the
## screen (combat_feel.json cam_fade). A ghost keeps its own see-through.
var _cam_t0 := -1.0
func _cam_fade(g) -> void:
	if look == null or look.meshes.is_empty() or g.player.cam == null: return
	var r := minf(maxf(cr, foot), cr + 1.9) + CombatFeel.num("cam_fade.pad", 0.25)   # (foot counts wings and tail: a giant would be a ghost before it reaches you)
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null   # first or third person
	var cp: Vector3 = cam.global_position if cam != null else g.player.cam.global_position
	var top := float(m.get("s", 1.0))
	# distance from the camera to the body's upright line (its node is at the body's middle: half its size down to the feet, half up)
	var dd: float = cp.distance_to(global_position + Vector3(0, clampf(cp.y - global_position.y, -top * 0.5, top * 0.5), 0))
	var a := clampf((r - dd) / maxf(0.05, r * 0.5), 0.0, 1.0) * CombatFeel.num("cam_fade.max", 0.92)
	if absf(a - _cam_a) < 0.02 and not (a == 0.0 and _cam_a > 0.0): return
	if _cam_t0 < 0.0: _cam_t0 = (look.meshes[0] as GeometryInstance3D).transparency
	_cam_a = a
	for mi in look.meshes:
		if is_instance_valid(mi): (mi as GeometryInstance3D).transparency = maxf(_cam_t0, a)


## this monster's element, unless an effect has taken it away
func el_now() -> String:
	return "" if M.get("null", false) else m.get("el", "")


func _move(dt: float, g, d: float, ux: float, uz: float, sp: float, t: float) -> void:
	var mx := 0.0; var mz := 0.0
	var way := ai
	if (sk_on == 1 and ai in ["burrow", "brute", "blink", "flyer"]) or (led != Vector2.INF and ai != "hop"): way = "chase"   # its attacks are in its table: not the ones built into these walks (and who is led somewhere goes straight there)
	match way:
		"hop":
			var hop: float = fmod(t * 1.3 + ph, 1.0)
			if hop < 0.5 and d > near + 0.25:
				var air := sin(hop / 0.5 * PI)
				var hk := DB.mv("hop_k", 2.4)
				mx = ux * hk * air * sp; mz = uz * hk * air * sp; bob = air * 0.3
		"swoop":
			if back > 0.0: back -= dt; mx = -ux * sp; mz = -uz * sp
			else:
				var w := sin(t * 4.0 + ph) * 0.7
				mx = (ux - uz * w) * sp; mz = (uz + ux * w) * sp
		"flyer":
			if flameT > 0.0: mx = -uz * side * 0.4 * sp; mz = ux * side * 0.4 * sp
			else:
				var rr := (d - 5.0) * 0.6
				var v := Vector2(ux * rr - uz * side, uz * rr + ux * side)
				v /= maxf(1.0, v.length()); mx = v.x * sp; mz = v.y * sp
		"orbit", "flank":
			var a2 := atan2(uz, ux) + side * (1.25 if d < 4.5 else 0.5)
			mx = cos(a2) * sp; mz = sin(a2) * sp
		"hover", "kite", "creep":
			var want := 5.0 if ai != "creep" else 3.5   # (copied in data/tactics.json 'keepers', with flee's 4-7 band: keep in step)
			var f: float = clamp((d - want) * 0.6, -1.0, 1.0)
			if ai == "creep" and d < want: f = 0.0
			mx = (ux * f - uz * side * 0.5) * sp; mz = (uz * f + ux * side * 0.5) * sp
			if t_move <= 0.0: t_move = 2.0 + randf() * 2.0; side = -side
			if ai == "kite" and sk_on != 1 and d < 2.2 and t_move < 1.5: _blink(g, 4.0, 7.0); t_move = 3.0
		"skitter", "scurry", "juke":
			if t_move <= 0.0: t_move = 0.35 + randf() * 0.3; side = -side
			var zf := DB.mv("zig_fwd", 1.2); var zs := DB.mv("zig_side", 0.8)
			mx = (ux - uz * side * zs) * sp * zf; mz = (uz + ux * side * zs) * sp * zf
		"blink":
			mx = ux * sp * 0.4; mz = uz * sp * 0.4
			if t_move <= 0.0:
				t_move = 3.0 + randf() * 2.0
				_blink(g, 3.0, 6.0)
		"flee":
			var f2 := -1.0 if d < 4.0 else (1.0 if d > 7.0 else 0.0)
			mx = ux * f2 * sp; mz = uz * f2 * sp
		"brute":
			if wind > 0.0:
				wind -= dt
				if wind <= 0.0:
					var R: float = 1.9 * m["s"] / 1.5 + 0.6
					g.fx_ring(Vector3(x, 0.05, z), R, Color("#d9b38c")); g.shake(0.3)
					if d < R and g.player.jy < 0.35: g.player.hurt_by(dmg * 1.8, m.el, self)
			elif d < 1.5 + near: wind = 0.75; g.pop_text(self, "!", Color("#ffd84a"))
			else: mx = ux * sp; mz = uz * sp
		"burrow":
			wT -= dt
			if wst == "up":
				if d > near + 0.25: mx = ux * sp; mz = uz * sp
				if wT <= 0.0: wst = "under"; under = true; wT = 3.5; g.fx_ring(Vector3(x, 0.05, z), 0.8, Color("#a08060"))
			elif wst == "under":
				var uk := DB.mv("under_k", 1.4)
				mx = ux * uk * sp; mz = uz * uk * sp
				if fmod(t, 0.3) < dt: g.fx_ring(Vector3(x, 0.04, z), 0.45, Color("#a08060"))
				if d < 1.4 or wT <= 0.0:
					# it breaks the ground where you stand and rises there while the mark fills: you can hit it as it
					# comes up (it used to stay under, out of reach, until the blow landed)
					wst = "rise"; wT = 0.9; ex = g.player.x; ez = g.player.z
					g.hz({"x": ex, "z": ez, "R": 1.35, "t": 0.9, "dmg": dmg * 1.8, "el": m.el, "src": self, "ground": true, "c": "#d9b38c", "rocks": eN(8)})
					under = false; x = ex; z = ez; cd = maxf(cd, 1.0)
					if g.dun.has_method("free_spot"): g.dun.free_spot(self, wall_r(), has_meta("aq"))   # it comes up beside a wall, not in it
			elif wst == "rise" and wT <= 0.0:
				wst = "up"; under = false; wT = 2.6; cd = min(cd, 0.7)
		_:  # chase, charger, phase, roll, skirmish
			if d > near + 0.25: mx = ux * sp; mz = uz * sp
	# nothing runs you down faster than you sprint (monster_speed.json move_cap); dashes with a wind-up are separate
	var cap := DB.mv("move_cap", 99.0) * dt * float(M.get("mv", 1.0))
	var ml := Vector2(mx, mz).length()
	if ml > cap and ml > 0.0: mx *= cap / ml; mz *= cap / ml
	var wr := wall_r()
	g.dun.move(self, mx, mz, wr)   # ghosts too: they no longer drift through walls (owner, task 43)
	# don't pile up on each other
	for o in g.enemies:
		if o == self: continue
		var ox: float = x - o.x; var oz: float = z - o.z
		var od := sqrt(ox * ox + oz * oz)
		if od > 0.0 and od < cr + o.cr: g.dun.move(self, ox / od * 0.03, oz / od * 0.03, wr)


# ---------------------------------------------------------------- water monsters in the water (data/aqua.json)

static func aq_data() -> Dictionary:
	if _aqd.is_empty():
		var f := FileAccess.open("res://data/aqua.json", FileAccess.READ)
		var v = JSON.parse_string(f.get_as_text()) if f else null
		_aqd = v if v is Dictionary else {"_": 0}   # (never empty again: a missing or broken file is read once)
	return _aqd


## its kind's numbers: the defaults with its own on top
func _aqk() -> Dictionary:
	if _aqc.is_empty():
		var D := aq_data()
		_aqc = (D.get("default", {}) as Dictionary).duplicate()
		_aqc.merge((D.get("kinds", {}) as Dictionary).get(str(get_meta("aq", "")), {}), true)
	return _aqc


func _aqn(k: String, def: float) -> float:
	return float(_aqk().get(k, def))


## a pair of its numbers ([a, b] in data)
func _aqv(k: String, def: Vector2) -> Vector2:
	var a = _aqk().get(k, null)
	if a is Array and (a as Array).size() >= 2: return Vector2(float(a[0]), float(a[1]))
	return def


## half its height in metres (its model's, else a guess from its size)
func _aq_half() -> float:
	if look != null and look.half_h > 0.0: return look.half_h
	return float(m.get("s", 1.0)) * 0.3


## its cruising depth: the body's centre with its top just under the surface
func _aq_cruise() -> float:
	return -(_aq_half() + _aqn("gap", 0.06))


## set down as a water monster (Game.spawn with an aq kind): straight to its cruising depth, no jump on its first frame
func aq_enter(g) -> void:
	aq_on = g.dun != null and g.dun.has_method("in_water") and g.dun.in_water(x, z)
	aq_st = "cruise"; aq_y = _aq_cruise(); aq_t = randf_range(0.5, 1.5)
	sub = aq_on
	_place(0.0)


## true when you are diving (under the surface, not swimming on top)
static func player_dives(p) -> bool:
	return p != null and p.swim and p.mv != null and p.mv.dv > float(aq_data().get("dive_v", 0.6))


## one frame in the water: cruise under the surface circling you and never still; bite kinds rise (a tell), breach
## along their attack line and bite at the top, then dive; shoot kinds surface their head, fire once and dive. If you
## dive, they come down to your depth and bite. `stay`: frozen, rooted or in a special move (no steering).
func _aqua(dt: float, g, d: float, ux: float, uz: float, sp: float, sees: bool, stay: bool) -> void:
	var D := aq_data()
	var p = g.player
	var half := _aq_half()
	var cy := _aq_cruise()
	var ty := cy
	var to := Vector2(ux, uz)
	var tang := Vector2(-uz, ux) * side
	var mv := Vector2.ZERO
	var bites: bool = _aqk().get("bite", true)
	var shoots: bool = _aqk().get("shoot", false)
	var diving := player_dives(p)
	aq_t -= dt; aq_flip -= dt; aq_wt -= dt; aq_fx -= dt
	var vk := 1.0   # its swimming speed, times its usual one
	match aq_st:
		"rise":   # the tell: it comes up just under the surface, toward you, bubbles breaking over it
			mv = to * _aqn("rise_v", 0.6); ty = -(half + 0.01)
			pitch = move_toward(pitch, -_aqn("tell_pitch", 0.25), dt * 2.0)
			if aq_fx <= 0.0: aq_fx = _aqn("bubble_t", 0.15); g.fx_ring(Vector3(x, Wild.gy(x, z) + 0.06, z), half * _aqn("bubble_r", 0.8), Color("#e8f6ff"))
			if aq_t <= 0.0:
				var bt := _aqn("breach_t", 0.7)
				aq_st = "breach"; aq_t = bt; aq_dir = to; aq_bit = false
				if look: look.attack("bite")
				_aq_splash(g, 1.0)
		"breach":   # out of the water in an arc along its attack line; the bite lands near the top
			var bt := _aqn("breach_t", 0.7)
			var k := clampf(1.0 - aq_t / bt, 0.0, 1.0)
			mv = aq_dir; vk = _aqn("breach_v", 1.5)
			var y0 := -(half + 0.01)
			aq_y = y0 + sin(k * PI) * (_aqn("breach_h", 0.5) - y0)
			pitch = lerpf(-_aqn("pitch_up", 0.6), _aqn("pitch_down", 0.8), k)
			if k >= 0.35 and not aq_bit and d < maxf(cr, foot) + _aqn("bite_r", 0.6):   # from its nose: it lunges out of the water
				aq_bit = true
				if not (g.feel and g.feel.dodged(self)) and p.inv <= 0.0: _aq_bite(g)
			if aq_t <= 0.0:
				aq_st = "dive"; aq_t = _aqn("dive_t", 0.4)
				_aq_splash(g, 1.2)
		"dive":   # back under, nose down, carrying on along its line
			var dm := _aqv("dive_mv", Vector2(0.8, 0.3))
			mv = aq_dir * dm.x + tang * dm.y; ty = cy
			pitch = move_toward(pitch, 0.0, dt * 2.0)
			if aq_t <= 0.0:
				var R := _aqv("rest", Vector2(1.2, 2.2))
				aq_st = "cruise"; aq_t = randf_range(R.x, R.y)
		"surf":   # its head over the water for a moment: one attack from its kit, then down again
			var sm := _aqn("surf_max", 1.2)
			var el := sm - aq_t
			ty = _aqn("surf_h", 0.3) - half
			var sp2 := _aqv("surf_pull", Vector2(0.3, 0.5))
			var f := clampf((d - _aqn("ring", 4.0)) * sp2.x, -sp2.y, sp2.y)
			mv = to * f + tang * _aqn("surf_side", 0.5); vk = _aqn("surf_v", 0.6)
			pitch = move_toward(pitch, -_aqn("surf_pitch", 0.15), dt)
			if not aq_fired and (aq_y >= ty - 0.08 or el >= _aqn("fire_at", 0.3)):
				aq_fired = true; fire(g)
			if tell > 0.0:   # its swing's warning runs out: the attack lands
				tell -= dt
				if tell <= 0.0 and tell_k != "":
					var k2 := tell_k
					tell_k = ""; g.attack(self, k2)
			if aq_t <= 0.0 or (aq_fired and tell <= 0.0 and el >= _aqn("fire_at", 0.3) + 0.3):
				if tell_k != "":   # never held up over the water: a pending swing lands now
					var k3 := tell_k
					tell_k = ""; tell = 0.0; g.attack(self, k3)
				aq_st = "dive"; aq_t = _aqn("dive_t", 0.4); aq_dir = aq_face if aq_face.length_squared() > 0.01 else tang
				_aq_splash(g, 0.7)
		_:   # cruise
			aq_st = "cruise"
			pitch = move_toward(pitch, 0.0, dt * 2.0)
			if diving and d < _aqn("hunt_r", 9.0):   # you dive: it comes down to you
				ty = minf(cy, -p.mv.dv * float(D.get("dive_k", 0.55)))
				var hv := _aqv("hunt_v", Vector2(1.1, 0.25))
				mv = to * hv.x + tang * hv.y
				if d < cr + _aqn("hunt_bite", 0.45) and p.inv <= 0.0 and not stay: _aq_bite(g)
			else:
				var f := clampf((d - _aqn("ring", 2.5)) * 0.5, -1.0, 1.0)
				mv = to * f + tang * (1.0 - absf(f) * 0.5)
				ty = cy + sin(g.time * 1.7 + ph) * _aqn("wobble", 0.04)
				if aq_t <= 0.0 and not stay and sees and stunT <= 0.0 and not M.get("noAct", false):
					if bites and d < _aqn("reach", 2.6):
						aq_st = "rise"; aq_t = _aqn("rise_t", 0.45)
						if g.feel: g.feel.warn(self, "tell", aq_t)
					elif shoots and d < _aqn("shoot_r", 8.0) and not M.get("noShoot", false):
						aq_st = "surf"; aq_t = _aqn("surf_max", 1.2); aq_fired = false
						_aq_splash(g, 0.5)
	# up and down: smoothly, except in a breach (its own arc)
	if aq_st != "breach": aq_y = move_toward(aq_y, ty, float(D.get("vy", 1.6)) * dt)
	sub = aq_y + half < 0.0
	if stay: return
	# swim, never sitting still: when the shore or rock blocks it, it turns along it, then tries a new way
	if aq_wt > 0.0: mv = aq_wander
	if mv.length() < 0.4: mv += tang * 0.6
	mv = mv.normalized() * minf(1.0, maxf(0.6, mv.length()))
	var st := mv * sp * vk
	var x0 := x; var z0 := z
	var wr := wall_r()
	g.dun.move(self, st.x, st.y, wr)
	var got := Vector2(x - x0, z - z0).length()
	if got < st.length() * 0.3:
		# sliding along the shore: circle the other way (now and then, so it doesn't dither)
		if aq_flip <= 0.0: side = -side; aq_flip = _aqn("flip_t", 0.8)
		if got < st.length() * 0.05:   # head on into it: slip aside this frame
			var alt := Vector2(-st.y, st.x) * side
			g.dun.move(self, alt.x, alt.y, wr)
			if Vector2(x - x0, z - z0).length() < st.length() * 0.05: g.dun.move(self, -alt.x, -alt.y, wr)
		aq_stuck += dt
		if aq_stuck > _aqn("stuck_t", 0.6):
			aq_stuck = 0.0; aq_wt = _aqv("wander_t", Vector2(1.0, 1.4)).x
			aq_wander = Vector2.from_angle(randf() * TAU)
	else: aq_stuck = maxf(0.0, aq_stuck - dt)
	# pressed into a cove, it can slide to and fro without getting anywhere: then it swims off a new way a while
	aq_at.z -= dt
	if aq_at.z <= 0.0:
		var cv := _aqv("cove", Vector2(0.6, 1.5))
		if Vector2(x - aq_at.x, z - aq_at.y).length() < cv.x and aq_wt <= 0.0:
			aq_wt = _aqv("wander_t", Vector2(1.0, 1.4)).y; aq_wander = (-to + tang * randf_range(-1.2, 1.2)).normalized()
		aq_at = Vector3(x, z, cv.y)
	var mvd := Vector2(x - x0, z - z0)
	if mvd.length_squared() > 1e-8: aq_face = aq_face.lerp(mvd.normalized(), minf(1.0, dt * 6.0))
	if aq_st == "breach": aq_face = aq_dir


## its bite: the old touch damage, and a shove back
func _aq_bite(g) -> void:
	var p = g.player
	p.hurt_by(dmg * 1.2 * M.get("out", 1.0), el_now(), self); p.inv = 0.9
	var u := Vector2(p.x - x, p.z - z).normalized()
	kb -= u * _aqn("shove", 0.5) * CombatFeel.num("react.knock.decay", 9.0)


func _aq_splash(g, k: float) -> void:
	var y := Wild.gy(x, z) + 0.06
	g.fx_ring(Vector3(x, y, z), float(m.get("s", 1.0)) * 0.6 * k, Color("#f2fbff"))
	Sfx.play_at("fx", "splash", Vector3(x, y, z), -10.0 + k * 2.0, randf_range(0.9, 1.1))


func _blink(g, r0: float, r1: float) -> bool:
	var p = g.player
	for k in 25:
		var a := randf() * TAU; var r := r0 + randf() * (r1 - r0)
		var nx: float = p.x + cos(a) * r; var nz: float = p.z + sin(a) * r
		if not g.dun.collide(nx, nz, maxf(wall_r(), 0.45)) and g.dun.los(nx, nz, p.x, p.z):
			g.fx_ring(Vector3(x, 0.05, z), 0.8, Color("#c46bff")); x = nx; z = nz
			g.fx_ring(Vector3(x, 0.05, z), 0.8, Color("#c46bff"))
			return true
	return false


## its voice (SoundBank, data/sound_tune.json): a cry when it sees you, chatter now and then, a shout as it attacks
func voice(cat: String) -> void:
	var b := str(m.get("voice", m.get("body", "")))
	if not SoundBank.has("mon", b + "_" + cat): return
	var vol := float(SoundBank.tune("mon.vol." + cat, -8.0)) + (3.0 if m.get("boss", false) else 0.0)
	var s := float(m.get("s", 1.0))
	var pitch := clampf(1.12 - 0.1 * (s - 1.0), 0.6, 1.25) * randf_range(0.93, 1.07)
	Sfx.play_at("mon", b + "_" + cat, Vector3(x, eye_y(0.0), z), vol, pitch, float(SoundBank.tune("mon.max_d", 34.0)))


func _voice_tick(dt: float, d: float) -> void:
	hurt_snd -= dt
	if aggro and not _was_aggro: voice("alert")
	_was_aggro = aggro
	snd_t -= dt
	if snd_t > 0.0: return
	var R: Array = SoundBank.tune("mon.chatter_every", [6.0, 16.0])
	snd_t = randf_range(float(R[0]), float(R[1]))
	if d < float(SoundBank.tune("mon.chatter_range", 22.0)) and randf() < float(SoundBank.tune("mon.chatter_chance", 0.55)): voice("chatter")


## pick the next attack from the monster's kit (port of eFire)
func fire(g) -> void:
	var L: Array = m["kit"] if m.has("kit") else DB.KIT.get(m["body"], [])   # Titans bring their own kit
	var k: String
	if M.get("single", false):
		g.attack(self, "single"); return
	if L.is_empty():
		k = m["shot"] if m["shot"] != "boss" else ["ring", "spread5", "homing3", "special"][phase % 4]
		phase += 1
	else:
		if m.get("guardian", false): L = [L[0], L[L.size() - 1], "spread5", L[0], "ring"]
		k = L[phase % L.size()]
		phase += 1
	# a warning first: the attack's swing starts now and it lands when tell runs out (combat feel)
	var w0: float = g.feel.tell_for(self, k) if g.feel else 0.0
	# bosses follow every other attack with a fan of shots
	if m.get("boss", false) and not L.is_empty() and phase % 2 == 0 and not k in ["flame", "charge"]:
		var n := 7 if hp < max_hp * 0.4 else 5
		var wr = weakref(self)
		var cn0 := cancel_n
		g.later(0.45 + w0, func():
			var me = wr.get_ref()
			if me and me.hp > 0.0 and not me.dormant and me.cancel_n == cn0 and me.stunT <= 0.0 and me.frzT <= 0.0:
				for i in n: g.e_dir(me, g.aim_e(me, (i - (n - 1) / 2.0) * 0.16), 6.0, {}))
	if look: look.attack(k)
	if randf() < float(SoundBank.tune("mon.attack_chance", 0.55)): voice("attack")
	if w0 > 0.0:
		tell = w0; tell_k = k
		g.feel.warn(self, "tell", w0)
		return
	g.attack(self, k)


# ---------------------------------------------------------------- status effects (port of addFx, fxTick, addStack, stkTick)

## put a named effect on this monster (an enchantment proc); d is the hit's damage
func add_fx(k: String, d: float, g) -> void:
	var F: Dictionary = DB.FXD.get(k, {})
	if F.is_empty() or dormant or hp <= 0.0: return
	var boss: bool = m.get("boss", false)
	if boss and (F.m in DB.BOSSIMM or F.m in DB.NOCTL):
		if imm_t < g.time: imm_t = g.time + 1.5; g.pop_text(self, "IMMUNE", Color("#c0c0c0"))
		return
	if F.m == "knock" or F.m == "pull":
		var dx: float = x - g.player.x; var dz: float = z - g.player.z
		var L := maxf(0.001, Vector2(dx, dz).length())
		var sg := 1.0 if F.m == "knock" else -1.0
		var a: float = F.p * (0.25 if boss else 1.0)
		for i in 8: g.dun.move(self, dx / L * sg * a / 8.0, dz / L * sg * a / 8.0, wall_r())
		g.pop_text(self, F.n, Color(F.c)); return
	if F.m == "stagger": cd = max(cd, float(m.get("rate", 1.5)))
	if not st.has(k): st[k] = {"t": 0.0, "d": 0.0}
	var s: Dictionary = st[k]
	var fresh: bool = s.t <= 0.0
	var n0: int = 0 if fresh else s.get("n", 1)
	s.n = mini(10, n0 + 1)
	var T0: float = F.t * (0.35 if boss and F.m in DB.CTL else 1.0)
	s.t = max(s.t, T0) if (fresh or F.m in DB.DOTM) else min(T0 * 3.0, s.t + T0 * 0.25)
	s.d = max(s.d, d)
	s.t0 = s.t if fresh else max(s.get("t0", 0.0), s.t)
	if F.m == "delay": s.acc = s.get("acc", 0.0) + d * F.p
	if F.m == "curse" and not s.has("pick"): s.pick = ["vuln", "weak", "slow"].pick_random()
	if F.m == "madness":
		s.mm = s.get("mm", 0.0) + F.p
		if s.mm >= 100.0:
			s.mm = 0.0; s.brk = 1.5; hp -= max_hp * (0.06 if boss else 0.2); g.pop_text(self, "BREAKDOWN", Color(F.c))
	if s.n != n0: g.pop_text(self, F.n + (" ×%d" % s.n if s.n > 1 else ""), Color(F.c))


## run every named effect for one frame and combine what they do
func fx_tick(dt: float, g) -> Dictionary:
	var R: Dictionary = NOFX.duplicate()
	if st.is_empty(): return R
	var susp: bool = st.has("suspended")
	for k in st.keys():
		var s: Dictionary = st[k]
		var F: Dictionary = DB.FXD[k]
		if not susp or k == "suspended": s.t -= dt
		var mul: float = s.get("n", 1)
		var dot := func(q: float) -> float:
			var v: float = s.d * q * dt * mul
			hp -= v
			return v
		match F.m:
			"dot": dot.call(F.p)
			"grow": s.g = s.get("g", F.p) + F.p * dt; dot.call(s.g)
			"move": dot.call(F.p * (3.0 if moved else 1.0))
			"corrode": dot.call(F.p); s.v = min(0.4, s.get("v", 0.0) + 0.05 * dt); R["in"] *= 1.0 + s.v
			"frost": dot.call(F.p); R.mv *= 0.7; R.rate *= 0.8
			"chain":
				dot.call(F.p); s.c = s.get("c", 1.0) - dt
				if s.c <= 0.0:
					s.c = 1.0
					var n2 = g.nearest(x, z, 3.5, [self], false)
					if n2:
						n2.hp -= s.d * F.p; n2.flash = 0.1
						g.fx_line(Vector3(x, eye_y(g.time), z), Vector3(n2.x, n2.eye_y(g.time), n2.z), Color(F.c))
			"disease": dot.call(F.p); R.noHeal = true
			"necro":
				var v: float = dot.call(F.p); max_hp = max(hp, max_hp - v * 0.5)
			"delay":
				if s.t <= 0.0 and s.get("acc", 0.0) > 0.0:
					hp -= s.acc; g.pop_text(self, "-%d" % roundi(s.acc), Color(F.c)); s.acc = 0.0
			"leech":
				var v2: float = dot.call(F.p); g.player.mend(v2 * 0.5, true)
			"soul": dot.call(F.p); R.rate *= 0.5
			"stun", "sleep", "suspend": R.stun = true
			"freeze": R.stun = true; R["in"] *= 1.2
			"root":
				R.root = true
				if k == "entangled": R.rate *= 0.7
			"slow": R.mv *= F.p; R.rate *= F.p
			"cripple": R.mv *= F.p
			"rate": R.rate *= F.p
			"levit": R.stun = true; R.lift = true
			"weak": R.out *= F.p
			"vuln": R["in"] *= F.p
			"critIn": R.critIn += F.p
			"exhaust": R.mv *= 0.6; R.rate *= 0.6; R.out *= 0.7
			"mark": R.mark = F.p
			"curse":
				match s.get("pick", "slow"):
					"vuln": R["in"] *= 1.25
					"weak": R.out *= 0.75
					_: R.mv *= 0.6
			"hex": R.rate *= 0.7; R.out *= 0.85
			"doom":
				if s.t <= 0.0:
					hp -= max_hp * (0.1 if m.get("boss", false) else 0.4); g.pop_text(self, "DOOM", Color(F.c))
			"brittle": R.brit = F.p
			"fumble": R.fumble = max(R.fumble, F.p)
			"disarm": R.noShoot = true; R.noAct = true
			"single": R.single = true
			"null": R["null"] = true; R.noHeal = true
			"exile": R.hide = true
			"madness":
				if s.get("brk", 0.0) > 0.0:
					s.brk -= dt; R.stun = true; s.t = max(s.t, s.brk)
		if not R.has("tint"): R.tint = F.tint
		if s.t <= 0.0: st.erase(k)
	return R


## a stacking effect from your trinkets (port of addStack)
func add_stack(k: String, d: float, g) -> void:
	var D: Dictionary = DB.PROC[k]
	if m.get("boss", false) and (k == "slow" or k == "freeze"): return
	if not stk.has(k): stk[k] = {"n": 0, "dps": 0.0, "t": 0.0, "ch": 0.0}
	var s0: Dictionary = stk[k]
	var was: int = s0.n
	s0.n = mini(D.cap, s0.n + 1); s0.t = D.t; s0.t0 = D.t
	match k:
		"burn": s0.dps += d * 0.15
		"poison": s0.dps += d * 0.08
		"bleed": s0.dps += d * 0.1
		"shock": s0.ch += d * 0.6
	if k == "shock" and s0.n >= 5:
		var c: float = s0.ch
		stk.erase("shock")
		var seen := [self]; var cur = self
		hp -= c; flash = 0.2
		for j in 2:
			var n2 = g.nearest(cur.x, cur.z, 4.0, seen, false)
			if n2 == null: break
			seen.append(n2)
			g.fx_line(Vector3(cur.x, cur.eye_y(g.time), cur.z), Vector3(n2.x, n2.eye_y(g.time), n2.z), Color(D.c))
			n2.hp -= c * 0.6; n2.flash = 0.2; cur = n2
		g.pop_text(self, "DISCHARGE", Color("#ffe14d")); return
	if k == "freeze" and s0.n >= 4:
		stk.erase("freeze"); frzT = 1.5; g.pop_text(self, "FROZEN", Color("#bfeaff")); return
	if s0.n != was: g.pop_text(self, "%s ×%d" % [D.n, s0.n], Color(D.c))


func stk_tick(dt: float) -> void:
	frzT = max(0.0, frzT - dt)
	for k in stk.keys():
		var s0: Dictionary = stk[k]
		s0.t -= dt
		if s0.dps > 0.0: hp -= s0.dps * dt * (2.0 if k == "bleed" and moved else 1.0)
		if s0.t <= 0.0: stk.erase(k)
