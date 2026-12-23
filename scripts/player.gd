class_name Player
extends Node3D
## You: first-person movement with the JS game's numbers (speed 3.2 tiles/s, jump 4.3, gravity 12.5,
## dash 0.18s with 1.1s cooldown), mouse look and two weapon hands. Your eye height (was the JS game's 0.8) and
## the other body sizes come from data/stature.json (owner, task 42: you stand about as tall as the townsfolk).

static var STAT: Dictionary = {}   # data/stature.json (declared before EYE: static vars start in order)
static var EYE: float = _stat("eye", 0.8)
const SPEED := 3.2
const JUMP_V := 4.3
const GRAV := 12.5
const RADIUS := 0.22
const STAT_KEYS := ["hp", "def", "regen", "thorns", "spd", "crit", "cdr", "ls", "area", "luck", "dmg", "gold"]
const STAT_NAMES := {"hp": "Max HP", "def": "Armor", "regen": "Regen/s", "thorns": "Thorns", "spd": "Speed", "crit": "Crit", "cdr": "Cooldown cut", "ls": "Lifesteal", "area": "Area", "luck": "Luck", "dmg": "Damage", "gold": "Coin gain"}
const PCT := ["spd", "crit", "cdr", "ls", "area", "luck", "dmg", "gold"]

## a number from data/stature.json (read once)
static func _stat(k: String, d: float) -> float:
	if STAT.is_empty():
		var f := FileAccess.open("res://data/stature.json", FileAccess.READ)
		var j = JSON.parse_string(f.get_as_text()) if f != null else null
		STAT = j if j is Dictionary else {"_": 0}
	return float(STAT.get(k, d))


var x := 0.0
var z := 0.0
var jy := 0.0       # height off the ground
var swim := false   # in the water out in the wild: slower, and you sink to your chest
var sink := 0.0
var wading := false   # standing in water too shallow to swim: your feet on the bed (game.gd sets both)
var wade := 0.0       # how deep you wade, 0..1 of the depth where swimming starts
var vy := 0.0
var yaw := 0.0
var pitch := 0.0
var hp := 100.0
var max_hp := 100.0
var coins := 0
var kills := 0
var burn := 0.0
var bd := 0.0
var slow_t := 0.0
var slow0 := 1.5
var burn0 := 2.5
var pT := 0.0
var pd := 0.0
var dash_t := -1.0
var dash_cd := 0.0
var dash_dir := Vector2.ZERO
# stamina and mana (BATCH 2): attacks use stamina, spells use mana; run dry and you are out of breath until a quarter is back
var stam := 100.0
var mana := 100.0
var exh := false
var st_cd := 0.0       # stamina comes back slower for a moment after you use it
var sprint := false
var sh_down := false   # Shift: tap to roll, hold to sprint
var sh_t := 0.0
var roll_t := -1.0     # the dodge roll's tumble (the camera rolls with you)
var roll_f := 0.0
var roll_s := 0.0
var hvy_t := 0.0       # a heavy two-handed swing is playing
var tired_t := 0.0     # so "out of breath" isn't said every frame
var mv: Move = null    # movement: slide, climb, wall run, glide, the hook, diving, masteries (scripts/move.gd)
var space_held := false
var weapons: Array = []   # what your hands hold right now: [right, left], or your bare fists (made by sync_hands)
var cur := 0              # which of them the left mouse button swings (Tab swaps)
var hot: Array = []       # the 9-slot hotbar; the chosen slot's weapon is in your right hand
var hsel := 0
var lhand = null          # your left hand's weapon (a worn shield takes its place)
var defl := 0.0           # chance a shield (or the Mirror Charm) turns a shot back
var dfb := 0.0            # how much of a turned shot goes back at its shooter
var wcd := [0.0, 0.0]
var swing := 0.0
var lswing := 0.0   # the empty left hand's punch (its own timer, so the right hand's animation is untouched)
var swing_len := 0.25    # how long the blow now on the swing timer lasts (seconds)
var strike := {}          # a melee blow on its way: it lands when the swing reaches its contact (see land_strike)
var swing_off := false   # looks only: the swing now playing is the weapon in your OTHER hand (the right button with two weapons), so the left arm swings it
var _lfist = null
var rdy := [0.0, 0.0]     # how long each hand's weapon has been ready (a clean strike times its click to this)
var clean_buf := 0.0      # a fresh click a moment before the weapon is ready still counts as on time
var _lmb0 := false
var tap := {}             # a mouse button -> the frame it was last pressed in (Game._unhandled_input)
var _pad0 := false
var bobt := 0.0
var hurt := 0.0
var inv := 0.0       # can't be touched again for a moment after a body hit
var drink_t := 0.0    # drinking a potion: this long still (drink_potion)
var sipped := false   # it has gone down
var shove := Vector2.ZERO   # a monster's blow throwing you back (m/s), fading (jolt)
var sens := 0.0025
var base_fov := 72.0
var invert_y := false
var bob_on := true
var pad_move := Vector2.ZERO   # a controller's left stick: forward, right
var pad_fire := false
var pad_alt := false
var pad_sprint := false        # the stick was pressed: you sprint until it rests
var cam: Camera3D
var procs := {}      # chance per hit to add each stacking effect (from trinkets)
const BAGMAX := 54
const GMAX := 8
var gw := 5                # the Armor Sack is gw x gw; everything in it counts
var sack: Array = []       # {it, x, y}
var bag: Array = []        # your pack: up to 54 unequipped items
var mats := {}             # the Pouch: material id -> count
var parts: Array = []      # forged parts waiting at the crafting table
var st := {}         # your stats (port of stats())
var A := {}          # active abilities and their strength (port of abil())
var BST := {}        # trinket boosts per item (port of computeBoosts), keyed by the item dictionary
var swift_t := 0.0
var ward_t := 0.0
var ret_t := 0.0
var nova_t := 3.0
var storm_t := 2.0
var arc_t := 2.0
var phx := false
var potions := 2
var pot_cd := 0.0     # the Phoenix Feather's rebirth used on this floor
var fx_list: Array = []   # for the HUD: what is hurting you right now
var g_ref


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 72.0
	cam.near = 0.05
	cam.far = 60.0
	add_child(cam)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and (g_ref == null or g_ref.dying < 0.0) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.screen_relative.x * sens   # (the mouse itself: "relative" shrinks as the menus grow)
		pitch = clamp(pitch - e.screen_relative.y * sens * (-1.0 if invert_y else 1.0), -1.25, 1.25)


func aim_dir() -> Vector3:
	return -cam.global_transform.basis.z


func key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)


func tick(dt: float, g) -> void:
	# keyboard turning too, like the original (arrow keys)
	yaw += ((1.0 if key(KEY_LEFT) else 0.0) - (1.0 if key(KEY_RIGHT) else 0.0)) * 2.4 * dt
	var f := (1.0 if key(KEY_W) or key(KEY_UP) else 0.0) - (1.0 if key(KEY_S) or key(KEY_DOWN) else 0.0)
	var sd := (1.0 if key(KEY_D) else 0.0) - (1.0 if key(KEY_A) else 0.0)
	f += pad_move.x; sd += pad_move.y
	var l := Vector2(f, sd).length()
	if l > 1.0: f /= l; sd /= l
	var fx := -sin(yaw); var fz := -cos(yaw)
	_shift_tick(dt, g, l > 0.1)
	if mv == null: mv = Move.new(g, self)
	var WM = mv.walk_mod(dt, f, sd)
	f = WM[0]; sd = WM[1]
	var sp: float = WM[2] * SPEED * (1.55 if sprint else 1.0) * (1.0 + float(st.get("spd", 0.0)) + (min(0.6, 0.2 * A.get("swift", 0.0)) if swift_t > 0.0 else 0.0)) * (0.6 if slow_t > 0.0 else 1.0) * (Strikes.num("you.drink_mv", 0.5) if drink_t > 0.0 else 1.0) * dt
	if swim: sp *= 0.55
	elif wading: sp *= lerpf(1.0, Wild.wt("wade_speed", 0.75), wade)   # the water drags at your legs
	var MT = g.mounts
	var riding: bool = MT != null and MT.riding()
	if riding: sp *= MT.spd()
	if g.people: sp *= g.people.spd_mul()   # the Blessing of the Road
	if g.vast: sp *= g.vast.spd_mul()   # the Vast's effects: knocked flat, pulled down, starlit
	if g.myth: sp *= g.myth.spd_mul()   # high up in the Zephyr Treads
	# Space let go early: a short hop
	var sp_now := key(KEY_SPACE) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if space_held and not sp_now: mv.on_jump_release()
	space_held = sp_now
	var TR = g.transport
	var carried: bool = TR != null and TR.busy()
	if carried:
		if not TR.boat.is_empty(): TR.boat_move(dt, f)   # rowing; a coach, cart, lift or ferry carries you
	elif riding: mv._mv((fx * f + cos(yaw) * sd) * sp, (fz * f - sin(yaw) * sd) * sp)
	elif not mv.tick(dt, f, sd, sp):
		mv._mv((fx * f + cos(yaw) * sd) * sp, (fz * f - sin(yaw) * sd) * sp)
	if l > 0.1 and jy <= 0.0: bobt += dt * 9.0
	# jump
	if jy > 0.0 and mv.cl.is_empty() and not carried:
		vy -= GRAV * dt * (MT.grav() if riding else 1.0) * (g.vast.grav() if g.vast else 1.0)
		jy = max(0.0, jy + vy * dt)
		if jy == 0.0: vy = 0.0
	# dash: a quick burst, you can't be hit during it
	dash_cd -= dt
	if dash_t > -1.0:
		dash_t -= dt
		if dash_t > 0.0: g.dun.move(self, dash_dir.x * 13.0 * dt, dash_dir.y * 13.0 * dt, RADIUS)
	if shove != Vector2.ZERO:
		g.dun.move(self, shove.x * dt, shove.y * dt, RADIUS)
		shove = shove.lerp(Vector2.ZERO, minf(1.0, dt * SHOVE)) if shove.length() > 0.1 else Vector2.ZERO
	if drink_t > 0.0:
		drink_t -= dt
		if not sipped and drink_t <= Strikes.num("you.drink_s", 0.75) - Strikes.num("you.heal_at", 0.45): _swallow(g)
	# what hurts you over time
	if burn > 0.0: burn -= dt; hp -= bd * dt; g.feel.seep(bd * dt)
	if pT > 0.0: pT -= dt; hp -= pd * dt; g.feel.seep(pd * dt)
	else: pd = 0.0
	slow_t = max(0.0, slow_t - dt)
	hurt = max(0.0, hurt - dt)
	swift_t -= dt; ward_t -= dt; ret_t -= dt; pot_cd -= dt
	if hp > 0.0: mend((float(st.get("regen", 0.0)) + (g_ref.people.regen_add() if g_ref and g_ref.people else 0.0)) * dt * (g_ref.mind.rest_k() if g_ref and g_ref.mind else 1.0))
	bars_tick(dt)
	hvy_t = max(0.0, hvy_t - dt)
	if roll_t >= 0.0:
		roll_t += dt
		if roll_t >= 0.44: roll_t = -1.0
	inv = max(0.0, inv - dt)
	# while a blow lands (hit-stop) the swing runs fast to its contact pose and holds there, so the blade bites
	# (a held melee blow lands at its own contact, so its hit-stop simply holds the blade there)
	var vk: float = g.feel.vm_k() if g.feel else 1.0
	if strike.is_empty(): swing = max(0.0, swing - dt * (vk if swing <= swing_len * 0.5 else maxf(1.0, 4.0 * float(vk < 1.0))))
	else: swing = max(0.0, swing - dt * vk)
	var lheld: bool = not strike.is_empty() and strike.left   # (a left punch thrown as the right one bit ran 4x and hit at once)
	lswing = max(0.0, lswing - dt * (vk if lheld or lswing <= 0.125 else maxf(1.0, 4.0 * float(vk < 1.0))))
	if strike.has("air") and (lswing if strike.left else swing) <= float(strike.at) + float(strike.air.peak): g.feel.whoosh(strike)
	if not strike.is_empty() and (lswing if strike.left else swing) <= float(strike.at): land_strike(g)
	# attacks
	for i in 2:
		wcd[i] -= dt
		if wcd[i] <= 0.0: rdy[i] += dt
	# a fresh click (not a held button) starts a clean-strike window (combat feel: timing over holding)
	var lmb := mouse_down(MOUSE_BUTTON_LEFT)
	if (lmb and not _lmb0) or (pad_fire and not _pad0):
		var early := CombatFeel.num("stamina.early", 0.12)
		clean_buf = early + CombatFeel.num("stamina.clean_window", 0.2) if wcd[cur] <= early else 0.0
	_lmb0 = lmb; _pad0 = pad_fire
	clean_buf -= dt
	if lmb or pad_fire: try_fire(g, cur)
	if pad_alt or mouse_down(MOUSE_BUTTON_RIGHT):
		if weapons.size() > 1: try_fire(g, 1 - cur)
		elif two_handed(): try_fire(g, 0, true)   # a two-handed weapon's right button: the heavy attack
		elif left_free(): try_fire(g, 1)   # an empty left hand: the right button throws a left punch
		elif lhand != null: try_fire(g, 0)   # all you hold is in your left hand: either button swings it
	# camera
	sink = lerp(sink, sink_to(g) if swim else 0.0, min(1.0, dt * 6.0))   # your eye stays swim_eye above the water
	position = Vector3(x, EYE + jy + (sin(bobt) * 0.03 if jy <= 0.0 and bob_on else 0.0) + ground_y(g) - sink, z)
	rotation = Vector3(pitch, yaw, 0.0)
	# diving takes the view under (never through the bed); a slide crouches it; a wall run tilts it
	var dive := mv.dv * 0.55
	if swim and dive > 0.0: dive = minf(dive, maxf(0.0, position.y - Wild.bed(x, z) - Wild.wt("dive_floor", 0.15)))
	position.y -= dive + (0.32 * minf(1.0, mv.sl / 0.2) if mv.sl > 0.0 else 0.0)
	if not mv.wr.is_empty(): rotation.z = -float(mv.wr.side) * 0.12
	if riding: position.y += MT.cam_h(); rotation.z = MT.cam_roll()
	if carried: position.y += TR.cam_h()
	# out at sea the swell lifts you and your boat (Wild.wave_y: the same waves the water shader draws)
	if g.in_wild and ((swim and jy <= 0.0) or (carried and not TR.boat.is_empty())): position.y += Wild.wave_y(x, z)
	cam.fov = lerp(cam.fov, base_fov + (8.0 if dash_t > 0.0 else 0.0) + (7.0 if sprint else 0.0), 10.0 * dt)
	if sprint and jy <= 0.0: position.y += sin(bobt * 1.6) * 0.02
	# the dodge roll: the view tumbles and dips
	if roll_t >= 0.0:
		var e := sin(PI * clampf(roll_t / 0.44, 0.0, 1.0))
		position.y -= e * 0.25
		rotation.z = -roll_s * e * 0.9
		rotation.x += (signf(roll_f) if absf(roll_f) > 0.4 else 0.3) * e * -0.35
	if g.powers and g.powers.looks: position.y += g.powers.looks.rise   # Giant Form
	if g.tp: g.tp.place_cam(self)


## are your feet in the water (in the wild, not in a boat or a coach, not riding)? Wading, swimming, or a hop
## over the shallows: all stand on Wild.foot, so nothing jumps when wading turns into swimming or you leave the bed
func _wet_feet(g) -> bool:
	return g != null and g.in_wild and g.wild != null and not (g.transport != null and g.transport.busy()) and not (g.mounts != null and g.mounts.riding()) and g.wild.in_water(x, z)


## what your feet stand on: the ground, or the bed while you're in the water (never more than swim_sink under it)
func ground_y(g) -> float:
	if _wet_feet(g): return Wild.foot(x, z)
	return Wild.gy(x, z)


## how far the view sinks while you swim: down from standing on Wild.foot to swim_eye above the water
## (only this eases at the switch, so the view doesn't pop when wading turns into swimming)
func sink_to(g) -> float:
	var under := 0.0
	if _wet_feet(g): under = Wild.wt("surface_y", -0.08) - Wild.foot(x, z)
	return maxf(0.0, EYE - _stat("swim_eye", 0.45) - under)


## the game holds the mouse, so its buttons swing (a run without a window can't hold it: the tests press them there too)
static func mouse_on() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless"


## a mouse button is down, or was: a quick click can be over within one frame, and it was lost
func mouse_down(b: MouseButton) -> bool:
	return mouse_on() and (Input.is_mouse_button_pressed(b) or int(tap.get(b, -1)) == Engine.get_process_frames())


func try_fire(g, i: int, heavy := false) -> void:
	var w0 = hand(i)
	if w0 == null or wcd[i] > 0.0 or drink_t > 0.0: return   # (a flask at your lips: no blows)
	if g.base and g.base.on and g.in_wild: return   # building: the click places a piece
	if g.myth and g.myth.fire(w0): return   # the Riftcaller Wand
	if g.blades and w0.has("sb") and g.blades.summoning(): return   # still on its way to your hand
	if g.spec and g.spec.oath_blocks(w0): return   # the Empty Hand Oath
	if g.powers and g.powers.flag("ghost"): return   # a ghost can't strike
	var w: Dictionary = w0
	var pat: String = w.get("pat", "slash")
	# spells cost mana and make your magic grow; everything else costs stamina (rStamCost, rManaCost)
	var paid := 0.0
	var mul := 1.0
	var clean := false
	if g != null and g.prog is Dictionary and pat != "orbit":
		if Skills.magic(pat):
			var c := Skills.mana_cost(g, pat)
			if mana < c:
				if tired_t <= 0.0: tired_t = 2.0; g.say_now("Not enough mana.", Color("#7ab4ff")); Sfx.play("hurt", -20.0, 1.6)
				return
			mana -= c; Skills.mag_grow(g, c)
		elif not (w.get("fist", false) and g.powers and g.powers.flag("nostam")):   # (Thousand Hands never tire)
			if exh:
				if tired_t <= 0.0: tired_t = 2.0; g.say_now("You are out of breath!", Color("#c8e04a"))
				return
			paid = 4.0 if w.get("fist", false) else Skills.stam_cost(pat, heavy)
			# combat feel: a clean strike (clicked as the weapon came ready, not held) costs less and bites
			# harder; with little stamina left your blows are weaker
			if g.feel:
				if clean_buf > 0.0 and rdy[i] <= CombatFeel.num("stamina.clean_window", 0.2):
					paid *= CombatFeel.num("stamina.clean_cost", 0.6); mul *= CombatFeel.num("stamina.clean_dmg", 1.1)
					clean_buf = 0.0; clean = true
				elif stam < stam_max() * CombatFeel.num("stamina.winded_share", 0.2):
					mul *= CombatFeel.num("stamina.winded_dmg", 0.85)
			st_use(paid)
	if not strike.is_empty(): land_strike(g)   # a blow still on its way lands before the next one starts
	wcd[i] = w_cd(w) * (1.75 if heavy else 1.0)
	rdy[i] = 0.0
	if heavy: hvy_t = 0.5
	var wf: Dictionary = w
	if heavy:
		wf = w.duplicate(); wf.heavy = true; wf._src = w
	# a melee blow is held until the blade reaches its target (data/fp_moves.json: the set's len, contact at tune.hit):
	# the click starts the wind-up, and the damage, hit-stop and sparks come at the strike. The swing never lasts longer
	# than the cooldown, so blows per second are as before
	var tm := FPMoves.timing(w, heavy, wcd[i])
	var lf: bool = w.get("left", false)   # the bare left fist has its own timer
	if lf: lswing = 0.25
	else:
		swing = tm.x if tm.x > 0.0 else 0.25; swing_len = swing; swing_off = weapons.size() > 1 and i != cur
	if tm.x > 0.0:
		strike = {"w": wf, "src": w, "heavy": heavy, "mul": mul, "clean": clean, "left": lf, "at": tm.x * (1.0 - tm.y), "air": CombatFeel.air_of(w, heavy)}
		return
	if g.feel:
		g.feel.swing_mul = mul
		if clean: g.feel.clean_t = 0.15
	g.player_fire(wf)
	if heavy: g.heavy_fx(w)
	if g.feel: g.feel.swing_mul = 1.0


## the held melee blow reaches its target: it lands now (damage, hit-stop, sparks; a heavy one shakes the ground)
func land_strike(g) -> void:
	var s := strike
	strike = {}
	if s.is_empty() or g == null: return
	if g.powers and g.powers.flag("ghost"): return   # (you became a ghost before it landed)
	if s.has("air"): g.feel.whoosh(s)   # (hurried by the next one)
	if g.feel:
		g.feel.swing_mul = float(s.mul)
		if s.clean: g.feel.clean_t = 0.15
		g.feel.swing_dir = g.fp_moves.dir_now() if g.fp_moves != null else 0.0
	g.player_fire(s.w)
	if s.heavy: g.heavy_fx(s.src)
	if g.feel: g.feel.swing_mul = 1.0; g.feel.swing_dir = 0.0


func stam_max() -> float: return float(st.get("stam", 100.0))
func mana_max() -> float: return float(st.get("mana", 100.0))


## use stamina: past empty you are out of breath until a quarter is back (rStUse)
func st_use(n: float) -> void:
	stam -= n; st_cd = 0.55
	if stam <= 0.0: stam = 0.0; exh = true


## stamina and mana come back (rStatTick): stamina 32/s (slower just after use), mana with Mind
func bars_tick(dt: float) -> void:
	tired_t -= dt
	st_cd -= dt
	if sprint: st_use(16.0 * dt)
	else: stam = min(stam_max(), stam + (0.4 if st_cd > 0.0 else 1.0) * 32.0 * float(st.get("stamR", 1.0)) * dt)
	if exh and stam >= stam_max() * 0.25: exh = false
	mana = min(mana_max(), mana + float(st.get("manaR", 4.0)) * dt)


## Ctrl (owner's choice, rebindable as "sprint"): hold it while you move to sprint.
## Shift: a tap (under 0.26 s) rolls; holding Shift still sprints too, as before.
func _shift_tick(dt: float, g, moving: bool) -> void:
	var cap := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var down := key(KEY_SHIFT) and cap
	var ctrl := key(KEY_CTRL) and cap
	if down and not sh_down: sh_t = 0.0
	if down: sh_t += dt
	if not down and sh_down and (ctrl or not sprint) and sh_t < 0.26: try_dash()
	sh_down = down
	sprint = (ctrl or pad_sprint or (down and sh_t >= 0.26)) and moving and not exh and stam > 0.0 and dash_t <= 0.0


func try_jump() -> void:
	if g_ref and g_ref.transport and g_ref.transport.busy(): return
	if g_ref and g_ref.mounts and g_ref.mounts.riding():
		if g_ref.mounts.taming() or jy > 0.001: return
		vy = JUMP_V; jy = 0.001; Sfx.play("dash", -14.0, 0.9); return
	if mv != null:
		if mv.hook_release(): return
		if mv.on_jump(): return
	if jy > 0.001: return
	vy = JUMP_V; jy = 0.001
	Sfx.play("dash", -14.0, 1.4)


func try_dash() -> void:
	if dash_cd > 0.0: return
	if g_ref and g_ref.transport and g_ref.transport.busy(): return
	if g_ref and g_ref.mounts and g_ref.mounts.taming(): return
	if mv != null and not mv.can_dash(): return
	var agi := Skills.skill(g_ref, "agi") if g_ref else 0
	var need := 18.0 * (1.0 - agi * 0.002)
	if g_ref and (exh or stam < need):
		if tired_t <= 0.0: tired_t = 1.5; g_ref.say_now("Too tired to roll!", Color("#c8e04a"))
		return
	var f := (1.0 if key(KEY_W) else 0.0) - (1.0 if key(KEY_S) else 0.0) + pad_move.x
	var sd := (1.0 if key(KEY_D) else 0.0) - (1.0 if key(KEY_A) else 0.0) + pad_move.y
	if Vector2(f, sd).length() < 0.2: f = -1.0; sd = 0.0   # nothing held: a step back, out of a blow's way (it used to carry you into it)
	var L := Vector2(f, sd).length(); f /= L; sd /= L
	dash_dir = Vector2(-sin(yaw) * f + cos(yaw) * sd, -cos(yaw) * f - sin(yaw) * sd)
	# the dodge roll (RRL): a longer tumble than the old dash, and a moment where nothing can touch you
	dash_t = 0.34 * (1.0 + agi * 0.003); dash_cd = 0.85
	drink_t = 0.0   # (a roll leaves the drink; not swallowed yet, the potion is kept)
	inv = max(inv, 0.42 * (1.0 + agi * 0.003))
	if g_ref: st_use(need)
	roll_t = 0.0
	roll_f = dash_dir.x * -sin(yaw) + dash_dir.y * -cos(yaw)
	roll_s = dash_dir.x * cos(yaw) + dash_dir.y * -sin(yaw)
	if g_ref: g_ref.fx_ring(Vector3(x, 0.05, z), 0.9, Color("#d8c8a8")); g_ref.dust(x, z, 8)
	if g_ref and g_ref.quests: g_ref.quests.life_add("dashes")
	if g_ref and g_ref.powers: g_ref.powers.on_roll()
	if mv != null: mv.on_dash()
	Sfx.play("dash")


## health back. What goes past full is lost, unless a power keeps it (Overheal). stolen: your blow took it out of a foe
func mend(n: float, stolen := false) -> void:
	if g_ref and g_ref.dying >= 0.0: return   # too late
	if stolen and g_ref and g_ref.mind: n = g_ref.mind.sip(n)
	var past := hp + n - max_hp
	hp = minf(max_hp, hp + n)
	if past > 0.0 and g_ref and g_ref.powers: g_ref.powers.spill(past, stolen)


## enemy damage reaches you (port of hurtP's core: dash dodge, Sap, elements, holy healing)
func hurt_by(dmg: float, el: String, src = null) -> void:
	if g_ref and g_ref.dying >= 0.0: return   # you are down already
	if g_ref and g_ref.myth and g_ref.myth.creative(): return   # Creative mode: you can't be hurt
	if g_ref and g_ref.powers and g_ref.powers.safe(): return   # a ghost, or in the middle of a dash or a leap
	if g_ref and g_ref.mounts: dmg *= g_ref.mounts.hurt_mul()   # a protective mount
	if dash_t > -0.1: return
	if g_ref and g_ref.spec:   # counters, dodges and the traditions' armour
		dmg = g_ref.spec.on_hurt(dmg, src)
		if dmg < 0.0: return
	var has_src: bool = src != null and is_instance_valid(src) and src is Enemy
	if has_src:
		if src.stk.has("sap"): dmg *= 1.0 - 0.06 * src.stk.sap.n
		if src.M and src.M.get("null", false): el = ""
	# Shade dodges, Ward blocks, Bulwark softens, Retaliate lashes back
	if A.has("shade") and randf() < min(0.5, 0.08 * A.shade):
		if g_ref: g_ref.say_p("dodge", Color("#cfe6ff"))
		return
	if A.has("ward") and ward_t <= 0.0:
		ward_t = max(3.0, 10.0 - 1.2 * (A.ward - 1.0))
		if g_ref: g_ref.say_p("blocked", Color("#ffd34d"))
		return
	if A.has("bulwark"): dmg /= 1.0 + 0.12 * A.bulwark
	if g_ref and g_ref.div and g_ref.prog.has("dv"):   # Harishmal's Legacy, the relics
		if randf() < g_ref.div.dodge(): return
		dmg *= 1.0 - minf(0.5, g_ref.div.dr())
	if A.has("retal") and ret_t <= 0.0 and g_ref:
		ret_t = 0.3
		var rd: float = (6.0 + g_ref.floor_n * 1.5) * A.retal
		for e in g_ref.enemies:
			if not e.dormant and Vector2(e.x - x, e.z - z).length() < 1.8: g_ref.hit(e, rd, g_ref.ABIT, true)
		g_ref.fx_ring(Vector3(x, 0.05, z), 1.8, Color("#c0a080"))
	var vd: float = g_ref.gates.void_def() if g_ref and g_ref.gates else 0.0   # over 0 only behind a gate
	var thru: float = 100.0 / (100.0 + float(st.get("def", 0.0)) * (vd if el == "void" else 1.0))   # what your armour lets past
	var lost: float = dmg * (1.3 if el == "shock" else 1.0) * thru
	if vd > 0.0 or (has_src and src.sk_on == 1): dmg *= thru   # there (and from strikes.gd's monsters) burning and poison come from what got through, not from the whole blow
	if g_ref and g_ref.powers:   # thorns and cold for whoever struck you, then your shields
		var whole := lost
		lost = g_ref.powers.hurt(lost, src)
		if lost < whole: dmg *= lost / whole   # (what a shield soaked up neither burns nor poisons you)
		if lost <= 0.0: el = ""
	hp -= lost
	if g_ref and lost > 0.0: Forge.armor_hurt(g_ref, lost)   # forged armor wears as you are hurt
	if has_src and float(st.get("thorns", 0.0)) > 0.0: src.hp -= st.thorns
	if g_ref and g_ref.feel: g_ref.feel.on_hurt(lost, src, 1.0 - thru)   # the red, the sound, the push and the rest, by what it took
	match el:
		"fire": bd = maxf(dmg * 0.25, bd if burn > 0.0 else 0.0); burn = 2.5; burn0 = 2.5   # (a volley's weak follow-ups don't put the fire out)
		"frost": slow_t = 1.5; slow0 = 1.5
		"poison": pT = 4.0; pd = min(pd + dmg * 0.12, dmg * 0.6)
		"holy":
			# holy shots heal the monsters around the one that fired
			if src != null and is_instance_valid(src) and g_ref:
				for e in g_ref.enemies:
					if e.m.get("boss", false): continue   # never a master, lord or boss: their own holy summons healed them faster than you could hurt them
					if Vector2(e.x - src.x, e.z - src.z).length() < 3.0 and not (e.M and e.M.get("noHeal", false)):
						e.hp = min(e.max_hp, e.hp + e.max_hp * 0.08)


## the effects on you, for the HUD's badges (port of the status icons)
func effects() -> Array:
	var L: Array = []
	if burn > 0.0: L.append({"s": "Bu", "n": "Burning", "c": "#ff6a2a", "t": burn, "t0": burn0})
	if pT > 0.0: L.append({"s": "Po", "n": "Poisoned", "c": "#8be04e", "t": pT, "t0": 4.0})
	if slow_t > 0.0: L.append({"s": "Sl", "n": "Slowed", "c": "#9fe4ff", "t": slow_t, "t0": max(slow0, slow_t)})
	return L



# ---------------------------------------------------------------- gear and stats (port of stats, abil, computeBoosts, tBoost, abQ, sockFx)

func gear_list() -> Array:
	return sack.map(func(g): return g.it)


# ---------------------------------------------------------------- hands and the hotbar (BATCH 1: rHotFix, rHotSelect, rIsTwo)

func ensure_hot() -> void:
	while hot.size() < 9: hot.append(null)
	if hot.size() > 9: hot.resize(9)
	hsel = clampi(hsel, 0, 8)


## the weapon in your right hand: whatever the chosen hotbar slot holds, if it's a weapon
func right():
	ensure_hot()
	var r = hot[hsel]
	return r if r is Dictionary and r.get("cat", "") == "atk" else null


func two_handed() -> bool:
	return DB.is_two(right())


## rebuild what your hands hold; with nothing in them, you fight with your fists
func sync_hands() -> void:
	var r = right()
	var l = lhand if not two_handed() else null    # the off hand rests while you hold a two-handed weapon
	# the main weapon stays main only if Tab chose it between two: scrolling over an empty slot and back left the left
	# button on the left hand's weapon
	var old = weapons[cur] if weapons.size() > 1 and cur < weapons.size() else null
	weapons = []
	if r != null: weapons.append(r)
	if l != null: weapons.append(l)
	if weapons.is_empty(): weapons = [DB.make_fist(fist_level())]
	cur = maxi(0, weapons.find(old)) if old != null and weapons.has(old) else 0
	cur = clampi(cur, 0, weapons.size() - 1)


## what hand i strikes with: the weapon it holds, or (hand 1) your bare left fist when that hand is empty
func hand(i: int):
	if i < weapons.size(): return weapons[i]
	if i != 1 or not left_free(): return null
	var lv := fist_level()
	if _lfist == null or int(_lfist.get("lv", -1)) != lv:
		_lfist = DB.make_fist(lv); _lfist.lv = lv; _lfist.left = true; _lfist.name = "Left fist"
	return _lfist


## the left hand holds nothing: no weapon, no shield, and the right hand's weapon is not two-handed
## (the owner asked for left punches, 20 Dec 2026)
func left_free() -> bool:
	return lhand == null and not two_handed() and shield() == null


## your fists grow with you, not with the place (they used to follow floor_n: a level-1 character punched for about
## 200 in a level-72 land)
func fist_level() -> int:
	return maxi(1, int(Skills.sk(g_ref).get("L", 1))) if g_ref != null else 1


func fists() -> bool:
	return weapons.size() == 1 and weapons[0].get("fist", false)


## pick a hotbar slot (mouse wheel, or 1 to 9)
func select_hot(j: int) -> void:
	ensure_hot()
	hsel = posmod(j, 9)
	if two_handed(): _off_shield("both hands")
	sync_hands()
	recompute()


## put a weapon in your right hand (the chosen hotbar slot); whatever was there goes to the pack
func hold(w: Dictionary) -> void:
	ensure_hot()
	var old = hot[hsel]
	hot[hsel] = w
	if old != null and old != w: bag.append(old)
	if two_handed(): _off_shield("both hands")
	sync_hands()


## put a weapon in your left hand (a shield there goes to the pack)
func hold_left(w) -> void:
	if w != null and DB.is_two(w): return
	if lhand != null and lhand != w: bag.append(lhand)
	lhand = w
	if w != null: _off_shield("your left hand")
	sync_hands()


## an old save's or a test's two hands
func set_hands(arr: Array) -> void:
	ensure_hot()
	for i in 9: hot[i] = null
	lhand = null; hsel = 0
	if arr.size() > 0 and arr[0] is Dictionary: hot[0] = arr[0]
	if arr.size() > 1 and arr[1] is Dictionary:
		if DB.is_two(arr[1]) or DB.is_two(arr[0]): hot[1] = arr[1]
		else: lhand = arr[1]
	cur = 0
	sync_hands()


## take a hand's weapon away (selling it, staking it); the index is into weapons
func take_hand(i: int) -> void:
	if i >= weapons.size() or weapons[i].get("fist", false): return
	var w: Dictionary = weapons[i]
	if lhand == w: lhand = null
	else:
		var k := hot.find(w)
		if k >= 0: hot[k] = null
	sync_hands()


## swap a hand's weapon for another (the enchanter's or the gambler's result)
func replace_hand(i: int, it: Dictionary) -> void:
	if i >= weapons.size(): return
	var w: Dictionary = weapons[i]
	if lhand == w: lhand = it
	else:
		var k := hot.find(w)
		if k >= 0: hot[k] = it
	sync_hands()


# ---------------------------------------------------------------- worn gear (WORN GEAR: wrWorn, autoPlace, wrFix)

## what you wear, by slot: single slots hold an index into sack, ring and trk hold lists
func worn() -> Dictionary:
	var W := {"head": -1, "chest": -1, "legs": -1, "feet": -1, "off": -1, "ring": [], "trk": []}
	for i in sack.size():
		var s := DB.wr_slot(sack[i].it)
		if s == "": continue
		if DB.WRCAP[s] > 1: W[s].append(i)
		elif W[s] < 0: W[s] = i
	return W


func worn_item(slot: String, k := 0):
	var W := worn()
	if DB.WRCAP.get(slot, 1) > 1: return sack[W[slot][k]].it if k < W[slot].size() else null
	return sack[W[slot]].it if W.get(slot, -1) >= 0 else null


func shield():
	return worn_item("off")


## put an item on: it goes to its own slot, and what was there goes back to your pack. Returns false if it can't be worn.
func wear(it: Dictionary) -> bool:
	var s := DB.wr_slot(it)
	if s == "": return false
	if s == "off" and two_handed():
		if g_ref: g_ref.say_now("%s needs both hands. Put it away to hold a shield." % DB.full_name(right()), Color("#ff9a7a"))
		return false
	var W := worn()
	var out = null
	if DB.WRCAP[s] == 1 and W[s] >= 0:
		out = sack[W[s]].it; sack.remove_at(W[s])
	elif DB.WRCAP[s] > 1 and W[s].size() >= DB.WRCAP[s]:
		var gi: int = W[s][-1]; out = sack[gi].it; sack.remove_at(gi)
	if out != null: bag.append(out)
	if s == "off" and lhand != null:
		bag.append(lhand); lhand = null
		if g_ref: g_ref.say("Your left weapon went back to your pack: the shield takes your left hand.", Color("#ffcf8a"))
	sack.append({"it": it, "x": 0, "y": 0})
	sync_hands()
	return true


## the old name for wearing something
func auto_place(it: Dictionary) -> bool:
	return wear(it)


func _off_shield(why: String) -> void:
	var W := worn()
	if W.off < 0: return
	var sh = sack[W.off].it
	sack.remove_at(W.off); bag.append(sh)
	if g_ref: g_ref.say("%s went back to your pack: you need %s." % [DB.full_name(sh), why], Color("#ffcf8a"))


## how your gear looks on your body (wrLookOf / wrDress): for Folk.make_dressed
func gear_look() -> Dictionary:
	var L := Chars.body_look()   # your body as made in Lefisha's Lounge
	var steel := func(r: int) -> String: return ["#3e4248", "#464a50", "#4e5258", "#565a60", "#5e6268", "#666a70", "#53575d", "#767a80", "#7e8288", "#868a90"][clampi(r, 0, 9)]
	var h = worn_item("head")
	if h != null:
		var D: Dictionary = DB.IT.ARMS.get(h.bases[0], {})
		L.hat = [D.get("lk", "kettle"), D.get("lc", steel.call(h.rar))]
	var c = worn_item("chest")
	if c != null:
		var n: String = str(c.get("name", "")).to_lower()
		var t := "cuirass"
		var re := RegEx.new()
		for pr in [["robe|vestment|mantle|shroud", "robe"], ["chain|mail|scale|tidecaller|dragonscale", "mail"], ["leather|vest|garb|hide|rig|serpent|ranger|voidwalker", "jerkin"], ["gambeson|padded", "gambeson"]]:
			re.compile(pr[0])
			if re.search(n) != null: t = pr[1]; break
		var col: String = steel.call(c.rar)
		for pr in [["golden|gilded|gild", "#a8843a"], ["infernal|magma|blood", "#5a2a22"], ["glacier|rime|frost", "#6a8494"], ["sun|holy|phoenix", "#b09850"], ["shadow|night|void|dread", "#2a2630"],
				["bone", "#a89c80"], ["jade|verdant", "#4a6a4a"], ["rose", "#6a2a3a"], ["cinder", "#5a2a1a"], ["arcane|robe", "#2e2a4a"]]:
			re.compile(pr[0])
			if re.search(n) != null: col = pr[1]; break
		if t == "jerkin" and col == steel.call(c.rar): col = "#5a3e26"
		L.torso = [t, col]
	var lg = worn_item("legs")
	if lg != null:
		var D2: Dictionary = DB.IT.ARMS.get(lg.bases[0], {})
		L.legs = [D2.get("lk", "plate"), D2.get("lc", steel.call(lg.rar))]
	var ft = worn_item("feet")
	if ft != null:
		var b: String = ft.bases[0]
		var k := "sandal" if b in ["sandals", "pilgrim"] else ("plate" if b in ["ironboots", "greaves", "gildboots"] else "leather")
		var fc: String = "#a8843a" if b == "gildboots" else (steel.call(ft.rar) if b == "ironboots" else ("#8aa0b0" if b == "frostboots" else ("#4a2a1e" if b in ["emberboots", "bloodboots"] else ("#2a2a32" if b in ["shadeboots", "stormboots"] else "#3e2c1c"))))
		L.feet = [k, fc]
	var sh = shield()
	if sh != null:
		var D3: Dictionary = DB.IT.ARMS.get(sh.bases[0], {})
		L.shield = [D3.get("lk", "shield"), D3.get("lc", "#5a2420")]
	for i in worn().trk:
		match sack[i].it.bases[0]:
			"cloak": L.cloak = true
			"gloves": L.gloves = true
			"belt": L.belt = true
	L.arm = {}   # the worn models of what you wear (keys of data/armour_items.json), for the art pack's body
	for s in ["head", "chest", "legs", "feet", "off"]:
		var a = worn_item(s)
		var aid := Folk.armour_id(a) if a != null else ""
		if aid != "": L.arm[s] = aid
	return L


## keep it honest: one item per slot (the best stay when an old save wore more), the rest to the pack;
## a shield and a left-hand weapon never both; a two-handed weapon leaves no hand for a shield
func wr_fix() -> int:
	var order: Array = sack.duplicate()
	order.sort_custom(func(a, b): return int(a.it.rar) > int(b.it.rar))
	var cnt := {}; var keep: Array = []; var spill := 0
	for c in order:
		var s := DB.wr_slot(c.it)
		if s == "": bag.append(c.it); spill += 1; continue
		cnt[s] = cnt.get(s, 0) + 1
		if cnt[s] <= DB.WRCAP[s]: keep.append(c)
		else: bag.append(c.it); spill += 1
	sack = sack.filter(func(c): return c in keep)    # the best stay, in the order you put them on
	if shield() != null and (lhand != null or two_handed()):
		var W := worn(); bag.append(sack[W.off].it); sack.remove_at(W.off); spill += 1
	sync_hands()
	return spill


## the sack cell an item sits in, or -1
func sack_at(x: int, y: int) -> int:
	for i in sack.size():
		if sack[i].x == x and sack[i].y == y: return i
	return -1


## trinkets boost every weapon you hold and your armor
func compute_boosts() -> void:
	BST = {}
	var trs: Array = gear_list().filter(func(it): return it.cat == "trk")
	var arms: Array = gear_list().filter(func(it): return it.cat == "arm")
	var af: float = min(1.0, 2.0 / max(1, arms.size()))
	for t in trs:
		var q: float = 1.0 + t.rar * 0.3
		var b := {"w": 0.1 + 0.06 * t.rar, "a": 0.15 + 0.07 * t.rar}
		for base in t.bases:
			var X: Dictionary = DB.IT.TRKS.get(base, {}).get("bx", {})
			for k in X: b[k] = b.get(k, 0.0) + float(X[k]) * q
		for w in weapons:
			var v: Dictionary = BST.get(w, {"w": 0.0, "a": 0.0, "n": 0})
			for k in b: v[k] = v.get(k, 0.0) + b[k]
			v.n += 1; BST[w] = v
		for a in arms:
			var v2: Dictionary = BST.get(a, {"w": 0.0, "a": 0.0, "n": 0})
			v2.a += b.a * af; v2.n += 1; BST[a] = v2


func bst_of(it) -> Dictionary:
	return BST.get(it, {"w": 0.0, "a": 0.0, "n": 0})


func ab_q(it: Dictionary) -> float:
	var m := DB.mod_of(it)
	return (1.0 + it.rar * 0.3) * (1.0 + float(m.get("p", 0.0))) * ((1.0 + bst_of(it).a) if it.cat == "arm" else 1.0)


## recompute everything after gear changes
func recompute() -> void:
	compute_boosts()
	# a shield (or the Mirror Charm) can turn shots back at their shooters
	defl = 0.0; dfb = 0.0
	for it in gear_list():
		var BB: Dictionary = (DB.IT.ARMS if it.cat == "arm" else DB.IT.TRKS).get(it.bases[0], {})
		if BB.has("defl"):
			defl += float(BB.defl) * (1.0 + 0.15 * it.rar); dfb = max(dfb, float(BB.get("dfb", 0.3)))
	defl = min(0.45, defl)
	A = {}
	for it in gear_list():
		var B: Dictionary = DB.IT.ARMS if it.cat == "arm" else DB.IT.TRKS
		for b in it.bases:
			var k: String = B.get(b, {}).get("ab", "")
			if k != "": A[k] = A.get(k, 0.0) + ab_q(it)
	var t := {}
	for k in STAT_KEYS: t[k] = 0.0
	t.crit = 0.05
	t.mana = 100.0; t.manaR = 4.0; t.stam = 100.0; t.stamR = 1.0
	# tribe set bonuses: 2, 4 and 6 items of one tribe
	var tc := {}
	for it in gear_list() + weapons:
		var tr := DB.tribe_of(it); tc[tr] = tc.get(tr, 0) + 1
	for tr in tc:
		for tier in DB.IT.TRIBES[tr].t:
			if tc[tr] >= tier[0]:
				for k in tier[1]: t[k] += float(tier[1][k])
	for it in gear_list():
		var mm: float = (1.0 + float(DB.mod_of(it).get("p", 0.0))) * ((1.0 + bst_of(it).a) if it.cat == "arm" else 1.0)
		if it.has("forged") and it.has("durMax") and float(it.get("dur", 1.0)) <= 0.0: mm *= 0.5   # broken forged armor: half as good
		for k in it.s: t[k] += float(it.s[k]) * mm
	# Site of Grace levels (lvStats) and trophies from the Hall (+3% damage each, up to 3)
	if g_ref and g_ref.prog is Dictionary:
		Skills.stats(g_ref, t)   # the twelve skills (the old Site of Grace attributes are folded into them)
		t.dmg += 0.03 * mini(3, g_ref.prog.get("trophies", {}).size())
		Realms.stats(g_ref, t)   # your pledged kingdom's levels
		Roads.stats(g_ref, t)    # elixirs from the towns' alchemists
		if g_ref.king: g_ref.king.stats(t)   # Yusoshi's lasting gifts
		if g_ref.div: g_ref.div.stats(t)     # the freed Gods' boons, relics and mantles
		if g_ref.story: g_ref.story.stats(t)   # the storylines' endings
		if g_ref.blades: g_ref.blades.stats(t)   # Living Plate and the Surges
		if g_ref.spec: g_ref.spec.stats(t)   # the traditions' passives and buffs
		if g_ref.powers: g_ref.powers.stats(t)
		if g_ref.quests: g_ref.quests.stats(t)   # guild rank perks
	t.cdr += 0.06 * A.get("fury", 0.0); t.hp += 20.0 * A.get("giant", 0.0); t.ls += 0.025 * A.get("leech", 0.0); t.luck += 0.15 * A.get("light", 0.0)
	if g_ref: Chars.stats(t)   # age: elders are a little frailer and slower
	t.maxhp = 100.0 + t.hp
	if g_ref and g_ref.people: t.maxhp = roundf(t.maxhp * g_ref.people.hp_mul())   # someone to come home to
	if g_ref and g_ref.king and g_ref.div: t.maxhp = roundf(t.maxhp * (1.0 + g_ref.king.hp_pct() + g_ref.div.hp_pct()))
	if g_ref and g_ref.spec: t.maxhp = roundf(t.maxhp * g_ref.spec.hp_mul())
	if g_ref and g_ref.powers: t.maxhp = roundf(t.maxhp * g_ref.powers.hp_mul())
	t.cdr = min(t.cdr, 0.6); t.spd = min(t.spd, 1.5); t.ls = min(t.ls, 0.3)
	st = t
	var was := max_hp
	max_hp = t.maxhp
	if max_hp > was: hp += max_hp - was
	hp = min(hp, max_hp)
	# trinket procs (TPR): each trinket base gives a chance to add a stacking effect
	procs = {}
	for it in gear_list():
		if it.cat != "trk": continue
		for b in it.bases:
			if DB.IT.TPR.has(b):
				var pk: String = DB.IT.TPR[b][0]
				procs[pk] = min(0.6, procs.get(pk, 0.0) + float(DB.IT.TPR[b][1]) * (1.0 + it.rar * 0.25))
	tribe_counts = tc


var tribe_counts := {}


## what a weapon's gems do (port of sockFx): each kind adds its value, 3 of a kind count 1.5x; Ascendant grows past floor 5
func sock_fx(w: Dictionary) -> Dictionary:
	var F := {"scale": 1.0}
	return F   # BATCH 4: gems no longer power weapons; set into a wand, each teaches a spell (keys 1-5)
	var GL: Array = w.get("sock", [])
	if GL.is_empty(): return F
	var cnt := {}
	for g in GL: cnt[g.sk] = cnt.get(g.sk, 0) + 1
	var L := 0.0
	for g in GL:
		var q: float = (1.0 + g.rar * 0.5) * (1.5 if cnt[g.sk] >= 3 else 1.0)
		if g.sk == "scale": L += log(1.0 + float(DB.IT.SHK.scale.v) * q)
		else: F[g.sk] = F.get(g.sk, 0.0) + float(DB.IT.SHK[g.sk].v) * q
	F.scale = exp(L * max(0, (g_ref.floor_n if g_ref else 1) - 5))
	return F


## a weapon's real damage, area, crit and cooldown with everything applied
func w_dmg(w: Dictionary) -> float:
	var M := DB.mod_of(w); var SX := sock_fx(w)
	return float(w.dmg) * (1.0 + float(M.get("dmg", 0.0))) * (1.0 + float(st.get("dmg", 0.0))) * (1.0 + bst_of(w).w) * (1.0 + SX.get("might", 0.0)) * SX.scale * Skills.dmg_mul(g_ref, w) * (1.75 if w.get("heavy", false) else 1.0)


func w_area(w: Dictionary) -> float:
	return 1.0 + float(st.get("area", 0.0)) + float(DB.mod_of(w).get("area", 0.0)) + sock_fx(w).get("vast", 0.0) + (0.4 if "big" in w.traits else 0.0) + float(w.get("cs", {}).get("size", 0.0)) + (g_ref.powers.reach(w) if g_ref and g_ref.powers else 0.0)


func w_crit(w: Dictionary) -> float:
	return float(st.get("crit", 0.05)) + bst_of(w).get("crit", 0.0) + sock_fx(w).get("keen", 0.0) + float(w.get("crit", 0.0)) + float(DB.mod_of(w).get("crit", 0.0)) + float(w.get("cs", {}).get("crit", 0.0))


func w_cd(w: Dictionary) -> float:
	var cut: float = min(0.75, float(st.get("cdr", 0.0)) + bst_of(w).get("cdr", 0.0) + sock_fx(w).get("haste", 0.0) + (g_ref.powers.haste(w) if g_ref and g_ref.powers else 0.0))
	return float(w.cd) * (0.75 if "swift" in w.traits else 1.0) * (1.0 - cut) / (1.0 + float(DB.mod_of(w).get("spd", 0.0)) + float(w.get("cs", {}).get("spd", 0.0)))


## timed abilities: Frost Nova, Stormcall and Arcane Bolts (port of abTick)
func ab_tick(dt: float, g) -> void:
	if g.enemies.is_empty(): return
	var live := func(e): return not e.dormant and e.hp > 0.0
	var dd := func(e): return Vector2(e.x - x, e.z - z).length()
	if A.has("frostnova"):
		nova_t -= dt
		if nova_t <= 0.0:
			nova_t = max(2.5, 8.0 - 0.8 * (A.frostnova - 1.0))
			var d: float = (8.0 + g.floor_n * 2.0) * A.frostnova
			for e in g.enemies:
				if live.call(e) and dd.call(e) < 2.4: g.hit(e, d, g.ABIT, true); e.slow = 1.5
			g.fx_ring(Vector3(x, 0.05, z), 2.4, Color("#9fe4ff"))
	if A.has("storm"):
		storm_t -= dt
		if storm_t <= 0.0:
			storm_t = max(1.2, 4.0 - 0.4 * (A.storm - 1.0))
			var b = null
			for e in g.enemies:
				if live.call(e) and dd.call(e) < 8.0 and (b == null or dd.call(e) < dd.call(b)): b = e
			if b:
				g.fx_line(Vector3(b.x, g.dun.WH, b.z), Vector3(b.x, b.eye_y(g.time), b.z), Color("#ffe88a"))
				g.hit(b, (10.0 + g.floor_n * 3.0) * A.storm, g.ABIT, true)
	if A.has("arcane"):
		arc_t -= dt
		if arc_t <= 0.0:
			arc_t = max(1.0, 3.0 - 0.3 * (A.arcane - 1.0))
			var near: Array = g.enemies.filter(func(e): return live.call(e) and dd.call(e) < 6.0)
			near.sort_custom(func(a, b): return dd.call(a) < dd.call(b))
			for e in near.slice(0, 2):
				g.fx_line(Vector3(x, EYE - 0.2, z), Vector3(e.x, e.eye_y(g.time), e.z), Color("#c46bff"))
				g.hit(e, (6.0 + g.floor_n * 2.0) * A.arcane, g.ABIT, true)



## H: a Healing Potion. Drinking takes a moment (data/foes/_shared.json "you"): you walk slowly and can't strike, and a
## monster that sees it may come at you; a roll or a solid blow breaks it off before it is swallowed (you keep it)
func drink_potion(g) -> void:
	if potions <= 0: g.say_now("No potions left. Buy them from the merchant in Aldmoor.", Color("#ff9a7a")); return
	if hp >= max_hp: g.say_now("You are already at full health."); return
	if pot_cd > 0.0 or drink_t > 0.0: return
	drink_t = Strikes.num("you.drink_s", 0.75); sipped = false
	Sfx.play("potion", -8.0, 0.9)


## it gives back 40% of your max HP and puts out fire and poison (drinkPotion)
func _swallow(g) -> void:
	sipped = true
	if g.blades: g.blades.on_potion()   # a potion fills an Anelse Blade's Riftlight
	potions -= 1; pot_cd = 1.0 * (1.0 - Skills.skill(g_ref, "dex") * 0.004)   # Dexterity: quicker hands
	var heal := max_hp * 0.4
	var hp0 := hp
	mend(heal); burn = 0.0; pT = 0.0
	if g.spec: g.spec.on_potion(hp0)   # the Forbidden Alchemist
	g.say_now("Glug! +%d HP" % roundi(heal), Color("#ff9a9a")); Sfx.play("coin", -6.0, 0.5)


## how far the flask is up at your lips, 0..1 (the hands on screen)
func drink_k() -> float:
	var all := Strikes.num("you.drink_s", 0.75)
	return smoothstep(0.0, 0.2, all - drink_t) * smoothstep(0.0, 0.2, drink_t) if drink_t > 0.0 else 0.0


## a monster's blow lands (strikes.gd): it throws you back by push metres; a solid one knocks the flask from your lips
func jolt(push: Vector2, po: float) -> void:
	if g_ref.myth.creative() or g_ref.mounts.riding() or g_ref.transport.busy(): return
	thrown(push)
	if drink_t > 0.0 and not sipped and po >= Strikes.num("you.spill", 25.0):
		drink_t = 0.0; g_ref.say_now("The blow knocks the potion from your lips.", Color("#ff9a7a"))


## a blow pushes you: `push` metres, quick at first and fading (tick moves you, through the walls' own test). It stops short of
## water, lava and any edge you could fall from; of two at once you get the longer
const SHOVE := 9.0
func thrown(push: Vector2) -> void:
	if g_ref.dying >= 0.0: return
	if g_ref.myth.creative() or g_ref.mounts.riding() or g_ref.transport.busy(): return
	var L := push.length()
	if L < 0.01: return
	var way := push / L; var free := L
	if g_ref.dun == g_ref.wild and not swim and not wading:
		free = 0.0
		while free < L:
			var n := Vector2(x, z) + way * (minf(free + 0.1, L) + RADIUS)
			if g_ref.wild.in_water(n.x, n.y) or Wild.gy(x, z) - Wild.gy(n.x, n.y) > 0.5: break
			free = minf(free + 0.1, L)
	if free * SHOVE > shove.length(): shove = way * free * SHOVE


## the blow that kills you (Game._go_down): your knees give, then you go over, away from it, and lie with your eye at the ground
var down := {}   # {from: where your eye was, jy: how high you were off the ground, look: yaw and pitch, r: over to which side (1 left), off: how far your head comes down beside your feet}
func go_down() -> void:
	strike = {}; swing = 0.0; lswing = 0.0; dash_t = -1.0; roll_t = -1.0; drink_t = 0.0; sprint = false; sh_down = false
	burn = 0.0; pT = 0.0; shove = Vector2.ZERO; vy = 0.0
	if mv: mv.cl = {}; mv.wr = {}; mv.gl = {}; mv.sl = 0.0; mv.grap = {}   # (what you climbed or hung from lets go: it moved you on in Aldmoor)
	down = {"from": position, "jy": jy, "look": Vector2(yaw, pitch), "r": 1.0 if g_ref.feel.last_side() >= 0.0 else -1.0, "off": 0.0}
	if g_ref.mounts.riding(): g_ref.mounts.dismount(true)   # (out of the saddle)
	var left := Vector2(-cos(yaw), sin(yaw)) * float(down.r)
	while down.off < 0.5 and not g_ref.dun.collide(x + left.x * (down.off + 0.1), z + left.y * (down.off + 0.1), 0.15): down.off += 0.1


func fall(g) -> void:
	var T := CombatFeel.num("death.down_s", 0.8)
	var u := clampf(g.dying / T, 0.0, 1.0); var k := pow(u, 2.2)   # slowly while the knees give, then all at once
	yaw = down.look.x; pitch = down.look.y; jy = float(down.jy) * (1.0 - k)
	var from := Vector3(x, down.from.y, z); var roll := float(down.r) * CombatFeel.num("death.roll", 1.2) * smoothstep(0.2, 1.0, u)
	var to := Vector3(x - cos(yaw) * down.r * down.off, ground_y(g) + CombatFeel.num("death.eye", 0.17), z + sin(yaw) * down.r * down.off)
	if g.transport.busy(): to = from + Vector3(0, -0.45, 0); roll *= 0.35   # in a boat or a coach you only slump
	elif swim or wading: to = Vector3(x, minf(from.y, maxf(Wild.bed(x, z) + 0.2, from.y - 1.0)), z); roll *= 0.35   # and in water you go under
	if g.tp and g.tp.on:   # seen from behind: your body falls and the camera sinks after it, level (from higher up the bars hid the body)
		var low: float = EYE - 0.4 if swim or wading or g.transport.busy() else CombatFeel.num("death.eye_behind", 0.35)
		to = Vector3(x, minf(from.y - 0.4, ground_y(g) + low), z); roll = 0.0
		pitch = lerpf(pitch, minf(pitch, 0.0), k)
	position = from.lerp(to, k) + Vector3(0, sin(clampf((g.dying - T) / 0.2, 0.0, 1.0) * PI) * 0.03, 0)   # (your head bounces once)
	rotation = Vector3(lerpf(pitch, 0.08, k) if roll != 0.0 else pitch, yaw, roll)
	if g.tp: g.tp.place_cam(self)
