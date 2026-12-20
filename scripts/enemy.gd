class_name Enemy
extends Node3D
## A monster: a pixel-art billboard with the JS game's movement styles, its attack kit (KIT/KA)
## and the special moves: charges, leaps, rolls, ground slams, flamethrowers and burrowing.
## Position lives in x/z (tile units) like the original; the sprite follows.

var m: Dictionary
var x := 0.0
var z := 0.0
var hp := 1.0
var max_hp := 1.0
var dmg := 1.0
var ai := "chase"
var spd := 2.0
var cr := 0.3        # collision radius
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
var portal: MeshInstance3D
var spawned_by = null      # weakref to the spawner that let this one out


func _exit_tree() -> void:
	if spawned_by != null:
		var me = spawned_by.get_ref()
		if me != null and is_instance_valid(me): me.kids = max(0, me.kids - 1)
const NOFX := {"mv": 1.0, "rate": 1.0, "out": 1.0, "in": 1.0, "critIn": 0.0, "inacc": 0.0, "brit": 1.0, "mark": 1.0, "fumble": 0.0}


func setup(mon: Dictionary, px: float, pz: float, floor_n: int) -> void:
	m = mon; x = px; z = pz
	var a: Array = DB.AI.get(m["body"], ["chase", 2.0])
	ai = a[0]
	spd = float(a[1]) * (1.1 if m.get("elder", false) else 1.0) * (0.8 if m.get("boss", false) else 1.0)
	pow_k = 1.8 if m.get("guardian", false) else (1.6 if m.get("boss", false) else (1.35 if m.get("elder", false) else 1.0))
	var sc := DB.diff(floor_n)
	var bm := 1.5 if m.get("boss", false) else 1.0
	hp = m["hp"] * sc * bm; max_hp = hp
	dmg = m["dmg"] * DB.diffd(floor_n) * (1.2 if m.get("boss", false) else 1.0)
	cr = m["s"] * 0.32
	fly = m.get("fly", false)
	cd = 1.0 + randf() * 2.0
	ph = randf() * TAU
	side = 1.0 if randf() < 0.5 else -1.0
	if m["body"] == "spawner":
		ai = "spawner"; hp = 1e9; max_hp = 1e9; cd = 99.0; cr = 0.42
		_make_portal(); _place(0.0); return
	# the art-pack model (Batch 4); without one, the old puffed body
	look = EnemyLook.make(m, self)
	gear = MonsterGear.kind_for(m)
	if look != null:
		body_mesh = look
		add_child(look)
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
	var frame := StandardMaterial3D.new(); frame.albedo_color = Color("#1a1014"); frame.roughness = 0.9
	portal.material_override = frame
	add_child(portal)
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
		for c in portal.get_children(): c.visible = false
	var l = get_node_or_null("Glow")
	if l: l.visible = false


func eN(n: int) -> int:
	return maxi(1, roundi(n * pow_k))


func eye_y(t: float) -> float:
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
	var y0: float = eye_y(t) + bob + lift - (m["s"] * 0.9 if under else 0.0)
	position = Vector3(x, y0 + Wild.gy(x, z), z)
	visible = not under
	if shadow_mi: shadow_mi.position = Vector3(0, 0.02 - y0, 0); shadow_mi.visible = not under and y0 < 3.0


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
func animate(dt: float, px: float, pz: float) -> void:
	if body_mesh == null: return
	var want := atan2(px - x, pz - z)
	yaw += clamp(wrapf(want - yaw, -PI, PI), -3.2 * dt, 3.2 * dt)
	if look: return   # the model turns itself (yaw) and its clips do the walking and breathing
	anim_ph += dt * (9.0 if moved else 0.0)
	var breath := sin(Time.get_ticks_msec() * 0.003 + ph) * 0.03
	var lean_x := 0.0
	if chargeT > 0.0 or leapT > 0.0 or rollT > 0.0: lean_x = 0.22
	elif wind > 0.0 or chW > 0.0 or rollW > 0.0 or lungeW > 0.0 or hold_t > 0.0 or tell > 0.0 or (cd < 0.3 and aggro): lean_x = -0.16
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
	# a blow's knockback carries it back, fading
	if kb.length_squared() > 0.0004:
		g.dun.move(self, kb.x * dt, kb.y * dt, cr)
		kb = kb.lerp(Vector2.ZERO, minf(1.0, dt * CombatFeel.num("react.knock.decay", 9.0)))
	else: kb = Vector2.ZERO
	poise_imm -= dt
	if poise > 0.0: poise = maxf(0.0, poise - max_hp * CombatFeel.num("react.poise.decay", 0.06) * dt)
	# the Cave Troll slowly heals
	if m["body"] == "troll" and not M.get("noHeal", false): hp = min(max_hp, hp + max_hp * 0.004 * dt)
	var x_was := x; var z_was := z
	var dx: float = p.x - x; var dz: float = p.z - z
	var d := maxf(0.001, sqrt(dx * dx + dz * dz))
	var sees: bool = d < 11.0 and g.dun.los(x, z, p.x, p.z)
	if dormant:
		if d < 6.0 and sees: dormant = false; aggro = true; g.on_boss_wake(self)
		_place(t); return
	if (sees and d < 9.0) or flash > 0.0: aggro = true
	_voice_tick(dt, d)
	if not aggro: _place(t); return
	var ux := dx / d; var uz := dz / d
	var chl: float = 1.0 - 0.12 * stk.slow.n if stk.has("slow") else 1.0
	var held: bool = frzT > 0.0 or M.get("stun", false)
	var sp: float = spd * (0.5 if slow > 0.0 else 1.0) * chl * M.mv * dt * (0.0 if held or M.get("root", false) else 1.0)
	bob = 0.0
	t_move -= dt
	var busy := true
	# special moves take over movement while they run
	if (held or stunT > 0.0) and (hold_t > 0.0 or lungeW > 0.0 or chW > 0.0 or rollW > 0.0):
		hold_t = 0.0; lungeW = 0.0; chW = 0.0; rollW = 0.0; ch_len = 0.85; cancel_n += 1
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
		if rollW <= 0.0: rollT = 1.6; rdx = ux; rdz = uz; rb = false
	elif rollT > 0.0:
		rollT -= dt
		var x0 := x; var z0 := z
		g.dun.move(self, rdx * 8.0 * dt, rdz * 8.0 * dt, cr)
		if Vector2(x - x0, z - z0).length() < 8.0 * dt * 0.3:
			if not rb:
				rb = true
				if abs(x - x0) < 1e-4: rdx = -rdx
				if abs(z - z0) < 1e-4: rdz = -rdz
				g.shake(0.12)
			else:
				rollT = 0.0; stunT = 0.9
		if d < cr + 0.5 and g.feel and g.feel.dodged(self): pass   # rolled through it
		elif d < cr + 0.5 and p.inv <= 0.0:
			p.hurt_by(dmg * 1.6, m.el); p.inv = 0.7; rollT = 0.0; stunT = 0.5
	elif leapT > 0.0:
		leapT -= dt
		g.dun.move(self, ldx * 9.0 * dt, ldz * 9.0 * dt, cr)
		bob = sin(clamp(leapT / 0.4, 0.0, 1.0) * PI) * 0.4
		if d < cr + 0.5 and not lmiss and g.feel and g.feel.dodged(self): lmiss = true   # it sails past you
		elif d < cr + 0.5 and not lmiss and p.inv <= 0.0:
			p.hurt_by(dmg * 1.4, m.el if m.el != "" else "poison"); p.inv = 0.6; leapT = 0.0
	elif chW > 0.0:
		chW -= dt
		if chW <= 0.0: chargeT = ch_len; ch_len = 0.85; chit = false; cdx = ux; cdz = uz
	elif chargeT > 0.0:
		chargeT -= dt
		g.dun.move(self, cdx * 8.5 * dt, cdz * 8.5 * dt, cr)
		if d < cr + 0.55 and not chit:
			chit = true
			if not (g.feel and g.feel.dodged(self)): p.hurt_by(dmg * 2.2, m.el); g.shake(0.45)
	else:
		busy = false
	if not busy and not held and not M.get("root", false):
		_move(dt, g, d, ux, uz, sp, t)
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
	# touching you hurts for the close-in fighters
	if ai in ["hop", "swoop", "chase", "juke", "scurry", "skitter", "phase", "charger"] and not under and d < cr + 0.45 and p.inv <= 0.0 and not busy and not held and not M.get("noAct", false):
		p.hurt_by(dmg * 1.2 * M.out, el_now(), self); p.inv = 0.9
		if ai == "swoop": back = 0.9
		else: g.dun.move(self, -ux * 0.8, -uz * 0.8, cr)
	# keep a body's width from you
	var gap: float = 0.4 + cr
	var nd := Vector2(p.x - x, p.z - z).length()
	if nd < gap and chargeT <= 0.0 and rollT <= 0.0:
		var nx: float = (p.x - x) / maxf(nd, 0.001); var nz: float = (p.z - z) / maxf(nd, 0.001)
		g.dun.move(self, -nx * (gap - nd), -nz * (gap - nd), cr)
	# attacking
	var s_mul: float = 1.0 - 0.12 * stk.slow.n if stk.has("slow") else 1.0
	if sees and d < 10.0 and not under and stunT <= 0.0 and not held and not M.get("noShoot", false) and not M.get("noAct", false):
		cd -= dt * (0.5 if slow > 0.0 else 1.0) * M.rate * s_mul
		if tell > 0.0:   # the warning runs out: the attack lands
			tell -= dt
			if tell <= 0.0:
				var k2 := tell_k; tell_k = ""
				if k2 != "": g.attack(self, k2)
		elif cd <= 0.0:
			cd = float(m["rate"]) * randf_range(0.8, 1.2)
			if M.fumble > 0.0 and randf() < M.fumble: g.pop_text(self, "fumble", Color("#c0a080"))
			else: fire(g)
	elif tell > 0.0: tell = 0.0; tell_k = ""   # it lost sight of you or was knocked off balance: the attack is lost
	if bq > 0:
		bT -= dt
		if bT <= 0.0: bT = 0.12; bq -= 1; g.enemy_shot(self, 0.0, 5.0, false)
	moved = Vector2(x - x_was, z - z_was).length() > 0.001
	lift = lerp(lift, 0.55 if M.get("lift", false) else 0.0, min(1.0, dt * 6.0))
	animate(dt, p.x, p.z)
	_place(t)


## this monster's element, unless an effect has taken it away
func el_now() -> String:
	return "" if M.get("null", false) else m.get("el", "")


func _move(dt: float, g, d: float, ux: float, uz: float, sp: float, t: float) -> void:
	var mx := 0.0; var mz := 0.0
	match ai:
		"hop":
			var hop: float = fmod(t * 1.3 + ph, 1.0)
			if hop < 0.5 and d > cr + 0.25:
				var air := sin(hop / 0.5 * PI)
				mx = ux * 2.4 * air * sp; mz = uz * 2.4 * air * sp; bob = air * 0.3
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
			var want := 5.0 if ai != "creep" else 3.5
			var f: float = clamp((d - want) * 0.6, -1.0, 1.0)
			if ai == "creep" and d < want: f = 0.0
			mx = (ux * f - uz * side * 0.5) * sp; mz = (uz * f + ux * side * 0.5) * sp
			if t_move <= 0.0: t_move = 2.0 + randf() * 2.0; side = -side
			if ai == "kite" and d < 2.2 and t_move < 1.5: _blink(g, 4.0, 7.0); t_move = 3.0
		"skitter", "scurry", "juke":
			if t_move <= 0.0: t_move = 0.35 + randf() * 0.3; side = -side
			mx = (ux - uz * side * 0.8) * sp * 1.2; mz = (uz + ux * side * 0.8) * sp * 1.2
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
					if d < R and g.player.jy < 0.35: g.player.hurt_by(dmg * 1.8, m.el)
			elif d < 1.5 + cr: wind = 0.75; g.pop_text(self, "!", Color("#ffd84a"))
			else: mx = ux * sp; mz = uz * sp
		"burrow":
			wT -= dt
			if wst == "up":
				if d > cr + 0.25: mx = ux * sp; mz = uz * sp
				if wT <= 0.0: wst = "under"; under = true; wT = 3.5; g.fx_ring(Vector3(x, 0.05, z), 0.8, Color("#a08060"))
			elif wst == "under":
				mx = ux * 1.4 * sp; mz = uz * 1.4 * sp
				if fmod(t, 0.3) < dt: g.fx_ring(Vector3(x, 0.04, z), 0.45, Color("#a08060"))
				if d < 1.4 or wT <= 0.0:
					wst = "rise"; wT = 0.9; ex = g.player.x; ez = g.player.z
					g.hz({"x": ex, "z": ez, "R": 1.35, "t": 0.9, "dmg": dmg * 1.8, "el": m.el, "src": self, "ground": true, "c": "#d9b38c", "rocks": eN(8)})
			elif wst == "rise" and wT <= 0.0:
				wst = "up"; under = false; x = ex; z = ez; wT = 2.6; cd = min(cd, 0.7)
		_:  # chase, charger, phase, roll, skirmish
			if d > cr + 0.25: mx = ux * sp; mz = uz * sp
	if ai == "phase": x += mx; z += mz   # drifts through walls
	else: g.dun.move(self, mx, mz, cr)
	# don't pile up on each other
	for o in g.enemies:
		if o == self: continue
		var ox: float = x - o.x; var oz: float = z - o.z
		var od := sqrt(ox * ox + oz * oz)
		if od > 0.0 and od < cr + o.cr: g.dun.move(self, ox / od * 0.03, oz / od * 0.03, cr)


func _blink(g, r0: float, r1: float) -> bool:
	var p = g.player
	for k in 25:
		var a := randf() * TAU; var r := r0 + randf() * (r1 - r0)
		var nx: float = p.x + cos(a) * r; var nz: float = p.z + sin(a) * r
		if not g.dun.collide(nx, nz, 0.45) and g.dun.los(nx, nz, p.x, p.z):
			g.fx_ring(Vector3(x, 0.05, z), 0.8, Color("#c46bff")); x = nx; z = nz
			g.fx_ring(Vector3(x, 0.05, z), 0.8, Color("#c46bff"))
			return true
	return false


## its voice (SoundBank, data/sound_tune.json): a cry when it sees you, chatter now and then, a shout as it attacks
func voice(cat: String) -> void:
	var b := str(m.get("body", ""))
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
		for i in 8: g.dun.move(self, dx / L * sg * a / 8.0, dz / L * sg * a / 8.0, cr)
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
				var v2: float = dot.call(F.p); g.player.hp = min(g.player.max_hp, g.player.hp + v2 * 0.5)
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
