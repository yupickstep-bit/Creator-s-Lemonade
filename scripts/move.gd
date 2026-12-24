class_name Move
extends RefCounted
## Movement (port of the original's MV system): terrain underfoot, sliding, climbing walls, cliffs, trees and stone
## spires, wall running, gliding, the grappling hook, diving and breath, seven masteries that level as you use them
## (with new techniques at some levels), traversal gear from the outfitter, gear profiles, hidden techniques, and the
## open world's spires and sunken caches. Movement doesn't use your combat skills or your magic.

const P := {"accel": 12.0, "decel": 14.0, "jumpCut": 0.45, "slideT": 0.75, "slideV": 8.5, "slideCd": 1.1, "slideSt": 10.0,
	"climbV": 1.55, "climbSt": 9.0, "climbTop": 5.05, "vault": 4.2, "wallT": 1.1, "wallSt": 7.0, "wallJump": 4.4,
	"glideMax": 14.0, "glideCeil": 40.0, "diveMax": 5.0, "breath": 15.0, "swimDive": 1.6, "airLaunch": 7.0, "xpBase": 60.0, "xpPow": 1.5, "maxL": 10}
const TER := {"grass": ["Grass", 1.0, 1.0], "path": ["Road", 1.05, 1.1], "stone": ["Stone", 1.02, 1.1], "sand": ["Sand", 0.9, 0.8], "snow": ["Snow", 0.88, 0.75], "ice": ["Ice", 1.02, 0.18], "mud": ["Mud", 0.8, 0.6], "shore": ["Wet sand", 0.94, 0.9]}
const MAST := {
	"climb": ["Climbing", "#c8a070", "Scale walls, cliffs, trees and stone spires.", "faster climbing, less stamina", {3: "Climbing leap: press {key:jump} while climbing to lunge upward", 6: "Cling: when your stamina runs out you hang on for 3 seconds", 9: "Summit vault: you clear the top farther and faster"}],
	"grap": ["Grappling", "#d8c8a0", "The hook, its anchors and its swing.", "shorter hook cooldown", {3: "Swing release: press {key:jump} while being pulled to let go early with all your speed", 6: "Anchors hold from farther off", 9: "A latch gives back a second of cooldown if you latch again in the air"}],
	"glide": ["Gliding", "#a8d8ff", "Ride the air down with a glider.", "slower sink, tighter steering", {3: "Flare: look up at speed to trade speed for height", 6: "Updrafts lift you harder", 9: "Dive speed carries farther when you level out"}],
	"swim": ["Swimming", "#5ab8d8", "Surface swimming, diving and currents.", "more breath, faster in water", {3: "Currents push you less", 6: "You see sunken things from farther away", 9: "You surface with a leap"}],
	"dash": ["Dashing", "#ffd84a", "Rolls on the ground and in the air.", "quicker dash recovery", {2: "Dash jump: jump during a dash to carry its speed", 5: "Afterstep: a second of extra speed after a dash", 8: "Dash straight out of a slide"}],
	"wall": ["Wall running", "#ff9a6a", "Run along a wall, then kick off it.", "longer wall runs", {3: "Wall to wall: a kick off one wall refreshes your next run", 6: "You gain speed along a wall", 9: "A hook latch refreshes your wall run"}],
	"fly": ["Flying", "#e8c8f8", "Flight on a winged mount: endurance, turning, wind.", "more flight endurance, steadier in wind", {3: "Tighter turns in the air", 6: "Updrafts refill some endurance", 9: "Storm sense: you read the wind a storm ahead"}]}
const GEAR := {
	"h_basic": ["hook", "Grappling Hook", 800, "A hook on a line: press {key:hook} to throw it. Where it catches, you are pulled there.", {"hook": 1}],
	"g_hemp": ["gloves", "Hemp Wraps", 300, "Climbing costs 15% less stamina.", {"climbSt": 0.85}],
	"g_claw": ["gloves", "Ironclaw Gloves", 1400, "Climb 30% faster. Swim 10% slower.", {"climbV": 1.3, "swimV": 0.9}],
	"g_gecko": ["gloves", "Gecko Mitts", 2600, "Holding still on a wall costs no stamina. Climb 10% slower.", {"cling": 1, "climbV": 0.9}],
	"b_spike": ["boots", "Spiked Boots", 900, "Full grip on ice and no drag in snow. 4% slower on roads.", {"ice": 1, "snow": 1, "path": 0.96}],
	"b_sand": ["boots", "Dune Sandals", 700, "Sand does not slow you. Snow slows you more.", {"sand": 1, "snowBad": 0.92}],
	"b_wall": ["boots", "Runner's Soles", 1800, "Wall runs last 40% longer. Climbing costs 10% more stamina.", {"wallT": 1.4, "climbSt": 1.1}],
	"b_marsh": ["boots", "Marsh Waders", 800, "Mud does not slow you. Swim 10% slower.", {"mud": 1, "swimV": 0.9}],
	"h_long": ["hook", "Longline Hook", 1600, "The hook reaches 8 further. Its cooldown is 0.6 s longer.", {"hook": 1, "hookR": 8, "hookCd": 0.6}],
	"h_quick": ["hook", "Quickreel", 1600, "Hook cooldown 0.8 s shorter. Reach 4 shorter.", {"hook": 1, "hookR": -4, "hookCd": -0.8}],
	"h_swing": ["hook", "Swingline", 2400, "You leave the line 30% faster. The pull itself is 15% slower.", {"hook": 1, "hookOut": 1.3, "hookPull": 0.85}],
	"gl_cloth": ["glider", "Cloth Glider", 600, "A plain glider. Hold {key:jump} in the air.", {"sink": 1.8, "gv": 6.5}],
	"gl_hawk": ["glider", "Hawkwing", 2200, "Sinks slowly and flies faster, but wind pushes it harder.", {"sink": 1.3, "gv": 7.5, "windK": 1.3}],
	"gl_storm": ["glider", "Stormkite", 3800, "Fast and steady in wind, but it drops quickly.", {"sink": 2.2, "gv": 9.0, "windK": 0.5}],
	"gl_feather": ["glider", "Featherfall Cloak", 1500, "Barely sinks at all. Slow, and gains nothing from a dive.", {"sink": 0.9, "gv": 4.5, "noDive": 1}],
	"s_reed": ["swim", "Reed Snorkel", 350, "10 more seconds of breath.", {"breath": 10}],
	"s_fins": ["swim", "Frogskin Fins", 1100, "Swim 35% faster. 3% slower on land.", {"swimV": 1.35, "land": 0.97}],
	"s_bell": ["swim", "Diver's Bell Helm", 2800, "30 more seconds of breath. Swim 15% slower.", {"breath": 30, "swimV": 0.85}],
	"c_lung": ["charm", "Second Wind Charm", 2000, "Climbing, wall running and sliding cost 20% less stamina.", {"stK": 0.8}],
	"c_light": ["charm", "Eelskin Lining", 1800, "Slides go 25% farther and dashes recover 8% sooner.", {"slide": 1.25, "dashCd": 0.92}]}
const SLOT := {"gloves": "Gloves", "boots": "Boots", "hook": "Hook line", "glider": "Glider", "swim": "Swimming gear", "charm": "Accessory"}
const PROF := {"explore": "Exploration", "combat": "Combat mobility", "mountain": "Mountain traversal", "aerial": "Aerial travel", "water": "Underwater exploration"}
const SEC := {
	"cliff": ["Cliffbreaker", "Somewhere a spire of stone stands higher than any wall.", "You climbed a stone spire to its top without touching the ground.", "Climbing costs 15% less stamina for good."],
	"chain": ["Chain Grappler", "An anchor is only the first link.", "You latched three anchors in a row without touching the ground.", "Hook cooldown is 0.4 s shorter for good."],
	"wind": ["Wind Dancer", "Warm air rises where the land breathes.", "You rode three updrafts in one glide.", "You sink 15% slower when gliding for good."],
	"phantom": ["Wall Phantom", "A wall is a road if you never stop.", "You kicked from wall to wall four times without landing.", "Wall runs last half a second longer for good."],
	"deep": ["Deep Explorer", "Not everything that sinks is lost.", "You found three sunken caches on the lake beds.", "10 more seconds of breath for good."],
	"sky": ["Skybound", "The rings in the sky are meant to be flown through.", "You flew a full ring course on a winged mount.", "Your mounts have 15% more flight endurance for good."]}

var g
var p
var ter := "grass"; var ter_s := 1.0; var ter_a := 1.0; var ter_t := 0.0
var vf := 0.0; var vs := 0.0           # smoothed walking (slippery on ice)
var launch := Vector2.ZERO             # speed you carry through the air (slide jumps, dash jumps, wall kicks, the hook)
var sl := 0.0; var sl_cd := 0.0; var sl_dir := Vector2.ZERO
var cl := {}                           # climbing: {fx, fz, spire, t, leap, hang, g0}
var wr := {}; var wr_lock := 0.0; var wr_side := 0; var wr_used := 0
var gl := {}                           # gliding
var vlt := Vector2.ZERO               # vaulting over the top of a climb
var after := 0.0                       # the afterstep
var dv := 0.0; var br := 0.0; var gasp := 0.0; var was_deep := false
var hook := {}; var grap := {}; var hook_cd := 0.0
var perch := {}
var air0 := 0.0; var wall_n := 0; var chain_n := 0; var anch_hit := false
var space_was := false
var spires: Array = []                 # stone spires near you: {key, x, z, r, h, ledges, node}
var caches: Array = []
var thermals: Array = []
var rings: Array = []                   # sky ring courses near you (Part 51: MVSITE.rings)
var caravan_shop := false              # the Movement page was opened from a trading caravan: you can buy here               # warm columns of rising air: {key, x, z, r, top, lift, node}
var site_t := 0.0
var hook_line: MeshInstance3D = null


func _init(game, player) -> void:
	g = game; p = player


# ---------------------------------------------------------------- saved state: masteries, gear, secrets

func S() -> Dictionary:
	if not (g.prog is Dictionary): return {"m": {}, "gear": [], "eq": {}, "prof": {}, "sec": {}, "ct": {}, "site": {}}
	if not (g.prog.get("mv") is Dictionary): g.prog.mv = {}
	var M: Dictionary = g.prog.mv
	for k in ["m", "eq", "prof", "sec", "ct", "site"]:
		if not (M.get(k) is Dictionary): M[k] = {}
	if not (M.get("gear") is Array): M.gear = []
	for k in MAST:
		if not M.m.has(k): M.m[k] = {"x": 0.0, "l": 0, "c": []}
	return M


func L(k: String) -> int: return int(S().m[k].l)
static func need(l: int) -> int: return roundi(P.xpBase * pow(l + 1, P.xpPow))


## mastery: full XP somewhere new, a tenth where you keep repeating yourself (mvXP)
func xp(k: String, n: float, cx := INF, cz := INF) -> void:
	if n <= 0.0: return
	var M: Dictionary = S().m[k]
	if int(M.l) >= P.maxL: return
	var c := "%d_%d%s" % [floori((p.x if cx == INF else cx) / 16.0), floori((p.z if cz == INF else cz) / 16.0), "" if g.in_wild else "x%d" % g.floor_n]
	var seen: bool = c in M.c
	if not seen:
		M.c.append(c)
		if M.c.size() > 40: M.c.pop_front()
	M.x = float(M.x) + n * (0.1 if seen else 1.0)
	var up := 0
	while int(M.l) < P.maxL and float(M.x) >= need(int(M.l)):
		M.x = float(M.x) - need(int(M.l)); M.l = int(M.l) + 1; up += 1
	if up > 0:
		var T: String = MAST[k][4].get(int(M.l), "")
		g.say("%s mastery %d. %s" % [MAST[k][0], M.l, ("New technique: " + T + ".") if T != "" else "You get better at it: " + MAST[k][3] + "."], Color(MAST[k][1]))
		Sfx.play("stairs", -6.0, 1.4)


## what your traversal gear adds (or multiplies)
func f(key: String, mul := true) -> float:
	var M := S(); var v := 1.0 if mul else 0.0
	for s in M.eq:
		var G: Array = GEAR.get(M.eq[s], [])
		if not G.is_empty() and G[4].has(key): v = v * float(G[4][key]) if mul else v + float(G[4][key])
	return v


func has(key: String) -> Array:
	var M := S()
	for s in M.eq:
		var G: Array = GEAR.get(M.eq[s], [])
		if not G.is_empty() and G[4].has(key): return G
	return []


func secret(id: String) -> void:
	var M := S()
	if M.sec.has(id): return
	M.sec[id] = Time.get_unix_time_from_system()
	g.say("Hidden technique: %s. %s %s" % [SEC[id][0], SEC[id][2], SEC[id][3]], Color("#ffd860"))
	Sfx.play("stairs", -4.0, 1.6)


func tip(k: String, t: String) -> void:
	if S().ct.has(k): return
	S().ct[k] = true; g.say(t, Color("#cfe8ff"))


func st_use(n: float) -> void: p.st_use(n * f("stK"))
func tired() -> bool: return p.exh or p.stam <= 0.0
func out() -> bool: return g.in_wild and not g.in_cave and not Wild.deep
func key(k: Key) -> bool: return p.key(k)
var force_fwd := false   # tests (and a controller's stick) hold forward
func fwd() -> bool: return force_fwd or key(KEY_W) or key(KEY_UP) or p.pad_move.x > 0.4
func back() -> bool: return key(KEY_S) or key(KEY_DOWN) or p.pad_move.x < -0.4
func busy() -> bool: return not cl.is_empty() or not wr.is_empty() or not gl.is_empty() or sl > 0.0 or not grap.is_empty()


func give(id: String) -> bool:
	var M := S()
	if not GEAR.has(id) or id in M.gear: return false
	M.gear.append(id)
	if not M.eq.has(GEAR[id][0]): M.eq[GEAR[id][0]] = id
	return true


func equip(id: String) -> void:
	var M := S()
	if not id in M.gear: return
	var s: String = GEAR[id][0]
	if M.eq.get(s, "") == id: M.eq.erase(s)
	else: M.eq[s] = id
	ter_t = 0.0


func buy(id: String) -> String:
	var M := S()
	if not GEAR.has(id) or id in M.gear: return ""
	if not g.in_town and not caravan_shop: return "Outfitters only deliver inside a kingdom (or from a trading caravan): come back to Aldmoor."
	if p.coins < int(GEAR[id][2]): return "Not enough coins."
	p.coins -= int(GEAR[id][2]); give(id); Sfx.play("coin")
	return "You bought %s." % GEAR[id][1]


func profile(k: String, save: bool) -> String:
	var M := S()
	if save: M.prof[k] = M.eq.duplicate(); return "Saved your gear as the %s profile." % PROF[k]
	if not M.prof.has(k): return "That profile is empty. Equip what you want, then press Save."
	M.eq = {}
	for s in M.prof[k]:
		if M.prof[k][s] in M.gear: M.eq[s] = M.prof[k][s]
	M.cur = k; ter_t = 0.0
	return "%s profile equipped." % PROF[k]


func breath_max() -> float:
	return P.breath + f("breath", false) + 2.0 * L("swim") + (10.0 if S().sec.has("deep") else 0.0)


# ---------------------------------------------------------------- terrain underfoot (checked five times a second)

func terrain() -> void:
	var k := "stone"
	if out():
		var land := Wild.land_at(p.x, p.z)
		var t: int = g.wild.tile(floori(p.x), floori(p.z))
		if t in [Wild.T_PATH, Wild.T_PLAZA, Wild.T_BRIDGE]: k = "path"
		elif land == "desert": k = "sand"
		elif land == "frost":
			k = "snow"
			for d in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
				if g.wild.in_water(p.x + d.x, p.z + d.y): k = "ice"; break
		elif land in ["hell", "shattered", "wyrm"]: k = "stone"
		else:
			k = "grass"
			if g.sky.weather == "rain" and g.sky.wx_k > 0.5 and land in ["forest", "plains"]: k = "mud"
		# the wet sand and mud band at a shore (wading itself slows you through player.wade)
		if k in ["grass", "mud"] and not p.wading and not p.swim and g.wild.wet_at(p.x, p.z) > 0.5: k = "shore"
	elif g.in_town: k = "path"
	ter = k
	var s: float = TER[k][1]; var a: float = TER[k][2]
	if k == "ice" and f("ice", false) > 0.0: a = 1.0
	if k == "snow": s = 1.0 if f("snow", false) > 0.0 else s * f("snowBad")
	if k == "sand" and f("sand", false) > 0.0: s = 1.0
	if (k == "mud" or k == "shore") and f("mud", false) > 0.0: s = 1.0; a = 1.0   # Marsh Waders
	if k == "path": s *= f("path")
	s *= f("land")
	ter_s = s; ter_a = a


# ---------------------------------------------------------------- the frame

## called from the player's tick: returns true if movement took over walking this frame
func tick(dt: float, fwd_in: float, side_in: float, sp: float) -> bool:
	ter_t -= dt
	if ter_t <= 0.0: ter_t = 0.2; terrain()
	site_t -= dt
	if site_t <= 0.0: site_t = 1.0; sites_tick()
	sl_cd -= dt; after -= dt; wr_lock -= dt; hook_cd -= dt
	if sl > 0.0:
		sl -= dt
		if p.jy > 0.3 or p.swim: sl = 0.0
	var air = p.jy > 0.001
	if not air:
		if air0 > 0.0: wr_used = 0; wall_n = 0; chain_n = 0; vlt = Vector2.ZERO; launch = Vector2.ZERO
		air0 = 0.0
		if not gl.is_empty(): glide_end()
		wr = {}
	else: air0 += dt
	# a perch: standing on top of a spire
	if not perch.is_empty():
		var dpp := Vector2(p.x - perch.x, p.z - perch.z).length()
		if dpp < perch.r and grap.is_empty() and gl.is_empty() and p.vy <= 1.0: p.jy = perch.h; p.vy = 0.0
		else: perch = {}
	# spires are solid until you're on top of them
	if cl.is_empty() and perch.is_empty():
		for A in spires:
			var dx: float = p.x - A.x; var dz: float = p.z - A.z; var d := Vector2(dx, dz).length()
			if d < A.r + 0.3 and p.jy < A.h - 0.5 and d > 0.001:
				p.x = A.x + dx / d * (A.r + 0.3); p.z = A.z + dz / d * (A.r + 0.3)
	# take hold of a wall: forward and Space
	var space := key(KEY_SPACE) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if cl.is_empty() and not p.swim and grap.is_empty() and perch.is_empty() and space and fwd() and not tired():
		var W := wall_ahead(0.6)
		if not W.is_empty() and (air or not space_was): climb_start(W)
	var moved := false
	if not cl.is_empty(): climb_tick(dt); moved = true
	else:
		wall_tick(dt)
		glide_tick(dt, space)
	swim_tick(dt)
	hook_tick(dt)
	space_was = space
	if moved: return true
	# the ways movement carries you instead of walking
	if not grap.is_empty():
		_mv(grap.vx * dt, grap.vz * dt)
		grap.t -= dt
		if grap.t <= 0.0:
			launch = Vector2(grap.vx, grap.vz) * 1.15 * float(grap.get("out", 1.0))
			p.vy = max(p.vy, 5.2); p.jy = max(0.001, p.jy); grap = {}
		return true
	if not gl.is_empty(): _mv(gl.vx * dt, gl.vz * dt); return true
	if vlt != Vector2.ZERO and p.jy > 0.3:
		_mv((vlt.x + (sin(-p.yaw) * fwd_in + cos(p.yaw) * side_in) * 2.0) * dt, (vlt.y + (-cos(p.yaw) * fwd_in - sin(p.yaw) * side_in) * 2.0) * dt); return true
	if sl > 0.0:
		var k: float = sl / P.slideT
		var v: float = P.slideV * f("slide") * (0.45 + 0.55 * k)
		var sx: float = sl_dir.x + cos(p.yaw) * side_in * 0.25; var sz: float = sl_dir.y - sin(p.yaw) * side_in * 0.25
		g.dun.move(p, sx * v * dt, sz * v * dt, p.RADIUS); return true
	if not wr.is_empty(): g.dun.move(p, wr.dx * wr.v * dt, wr.dz * wr.v * dt, p.RADIUS); return true
	if launch != Vector2.ZERO and air:
		var x0: float = p.x; var z0: float = p.z
		var dx: float = (-sin(p.yaw) * fwd_in + cos(p.yaw) * side_in) * sp * 0.6; var dz: float = (-cos(p.yaw) * fwd_in - sin(p.yaw) * side_in) * sp * 0.6
		_mv(launch.x * dt + dx, launch.y * dt + dz)
		if absf(p.x - x0) < absf(launch.x * dt) * 0.4: launch.x = 0.0
		if absf(p.z - z0) < absf(launch.y * dt) * 0.4: launch.y = 0.0
		return true
	return false


## how walking feels: smoothed on slippery ground, and terrain changes your speed
func walk_mod(dt: float, fwd_in: float, side_in: float) -> Array:
	if p.jy <= 0.001:
		var ra: float = P.accel * ter_a; var rd: float = P.decel * ter_a
		var stp := func(c: float, t: float) -> float:
			var r: float = (ra if absf(t) > absf(c) or t * c < 0.0 else rd) * dt
			return c + clampf(t - c, -r, r)
		vf = stp.call(vf, fwd_in); vs = stp.call(vs, side_in)
		fwd_in = vf; side_in = vs
	else: vf = fwd_in; vs = side_in
	var k: float = ter_s if p.jy <= 0.001 else 1.0
	if after > 0.0: k *= 1.2
	if p.swim: k *= f("swimV") * (1.0 + 0.03 * L("swim"))
	return [fwd_in, side_in, k]


## move freely high over the open world (over the top of a cliff), or normally. Where you already stand in solid ground
## (you came down on the mountainside, or something pushed you into a tree) you walk on until you are clear of it.
func _mv(dx: float, dz: float) -> void:
	var nx: float = p.x + dx; var nz: float = p.z + dz
	if p.jy > 4.8 and out():
		if not g.wild.in_water(nx, nz) or p.jy > 6.0: p.x = nx; p.z = nz
		return
	if out() and _way_out(nx, nz): p.x = nx; p.z = nz; return
	g.dun.move(p, dx, dz, p.RADIUS)


const NATURE := [Wild.T_TREE, Wild.T_ROCK, Wild.T_CLIFF]
## touching a solid tile already: may you step to (nx, nz)? Never into one from open ground, and from inside one only
## out, or on over the same hillside: not through a wall behind it
func _way_out(nx: float, nz: float) -> bool:
	var W: Wild = g.wild; var r: float = p.RADIUS
	var i := floori(p.x); var j := floori(p.z); var ni := floori(nx); var nj := floori(nz)
	if not W.tile_wall(i, j):   # only its edge (a house's thin wall doesn't count)
		return W.collide(p.x, p.z, r) and not W.is_wall(nx, nz) \
			and [[-r, -r], [r, -r], [-r, r], [r, r]].any(func(a): return W.tile_wall(floori(p.x + a[0]), floori(p.z + a[1])))
	if not W.tile_wall(ni, nj): return true
	var a0 := W.tile(i, j); var a1 := W.tile(ni, nj)
	return a0 == a1 or (a0 in NATURE and a1 in NATURE)


# ---------------------------------------------------------------- jumping, dashing, sliding

## Space: climbing leap or letting go, wall kick, slide jump, dash jump. Returns true if it used the press.
func on_jump() -> bool:
	if not cl.is_empty():
		var C := cl
		if back():
			climb_end(); launch = Vector2(-C.fx, -C.fz) * 4.0; p.vy = 3.2; return true
		if L("climb") >= 3 and not tired(): st_use(14); C.leap = 0.28; Sfx.play("dash", -14.0, 1.2)
		return true
	if not wr.is_empty() or (wr_lock > 0.0 and wr_side != 0):
		var sdn: int = wr.side if not wr.is_empty() else wr_side
		wr = {}; wr_lock = 0.25; wr_side = 0
		p.vy = P.wallJump; p.jy = max(0.05, p.jy)
		launch = Vector2(-sdn * cos(p.yaw) * 4.2 - sin(p.yaw) * 5.5, sdn * sin(p.yaw) * 4.2 - cos(p.yaw) * 5.5)
		wall_n += 1
		if L("wall") >= 3: wr_used = 0
		Sfx.play("dash", -12.0, 1.3); xp("wall", 6)
		if wall_n >= 4: secret("phantom")
		return true
	if p.jy <= 0.001 and not p.swim:
		if sl > 0.0:
			var v: float = P.slideV * f("slide")
			launch = sl_dir * v * 1.05; sl = 0.0
			p.vy = 4.6; p.jy = 0.02; Sfx.play("dash", -12.0, 1.3); return true
		if p.dash_t > 0.0 and L("dash") >= 2:
			launch = p.dash_dir * P.airLaunch
			p.vy = p.JUMP_V; p.jy = 0.02; xp("dash", 4); return true
	if p.swim and dv > 0.3: return true
	return false


## a short hop or the full jump: letting go of Space early cuts the rise
func on_jump_release() -> void:
	if p.vy > 1.5 and p.jy > 0.0 and grap.is_empty() and cl.is_empty() and gl.is_empty(): p.vy *= P.jumpCut


func on_dash() -> void:
	sl = 0.0
	p.dash_cd *= (1.0 - 0.03 * L("dash")) * f("dashCd")
	if L("dash") >= 5: after = 1.0 + p.dash_t
	for e in g.enemies:
		if e.aggro and Vector2(e.x - p.x, e.z - p.z).length() < 6.0: xp("dash", 5); break
	if not gl.is_empty(): glide_end()
	wr = {}


func can_dash() -> bool:
	return cl.is_empty() and (sl <= 0.0 or L("dash") >= 8)


## X while sprinting: a slide
func slide_try() -> void:
	if sl > 0.0 or sl_cd > 0.0 or p.jy > 0.001 or p.swim or not cl.is_empty() or not p.sprint or tired(): return
	sl = P.slideT; sl_cd = P.slideCd
	sl_dir = Vector2(-sin(p.yaw), -cos(p.yaw))
	st_use(P.slideSt); Sfx.play("dash", -10.0, 0.8)
	tip("slide", "You slide. Jump out of it for a long jump.")


# ---------------------------------------------------------------- climbing

func wall_ahead(d: float) -> Dictionary:
	var fx := -sin(p.yaw); var fz := -cos(p.yaw)
	for A in spires:
		var dx: float = A.x - p.x; var dz: float = A.z - p.z; var dd := Vector2(dx, dz).length()
		if dd < A.r + 0.75 and dx * fx + dz * fz > 0.0: return {"fx": dx / dd, "fz": dz / dd, "spire": A}
	if not out(): return {}
	if g.wild.is_wall(p.x + fx * d, p.z + fz * d) and not g.wild.in_water(p.x + fx * d, p.z + fz * d): return {"fx": fx, "fz": fz}
	return {}


func climb_start(W: Dictionary) -> void:
	cl = {"fx": W.fx, "fz": W.fz, "spire": W.get("spire", {}), "t": 0.0, "leap": 0.0, "hang": 0.0, "g0": p.jy < 1.0}
	gl = {}; wr = {}; launch = Vector2.ZERO
	p.vy = 0.0; p.jy = max(0.02, p.jy)
	tip("climb", "You take hold and climb. Hold {key:fwd} to go up, {key:back} to go down. {key:jump} lunges, and {key:back} with {key:jump} lets go.")


func climb_end() -> void:
	cl = {}


func climb_tick(dt: float) -> void:
	var C := cl; var Lc := L("climb")
	if p.swim or not grap.is_empty() or (C.spire.is_empty() and not out()): climb_end(); return
	C.t += dt; p.vy = 0.0
	var top: float = C.spire.h if not C.spire.is_empty() else P.climbTop
	var up := (1.0 if fwd() else 0.0) - (1.0 if back() else 0.0)
	var v: float = P.climbV * f("climbV") * (1.0 + 0.06 * Lc)
	var rest := false
	if not C.spire.is_empty():
		for ly in C.spire.ledges:
			if absf(p.jy - ly) < 0.5: rest = true
	if C.leap > 0.0: C.leap -= dt; p.jy += 6.5 * dt
	elif tired() and not rest:
		if Lc >= 6 and C.hang < 3.0: C.hang += dt
		else:
			p.jy -= 3.2 * dt
			if p.jy <= 0.02: p.jy = 0.0; climb_end(); return
	else:
		var mv := clampf(up, -1.0, 1.0)
		if mv != 0.0:
			p.jy += mv * v * dt
			if not rest: st_use(P.climbSt * f("climbSt") * (0.85 if S().sec.has("cliff") else 1.0) * (1.0 - 0.04 * Lc) * dt)
			if mv > 0.0: xp("climb", dt * 2.2, p.x, p.z + floorf(p.jy) * 16.0)
		elif not rest and f("cling", false) <= 0.0: st_use(P.climbSt * 0.35 * dt)
		if rest: p.stam = min(p.stam_max(), p.stam + 30.0 * dt); p.st_cd = 0.0; C.hang = 0.0
	if p.jy <= 0.01 and up < 0.0: p.jy = 0.0; climb_end(); return
	if not C.spire.is_empty():
		var A: Dictionary = C.spire
		var dx: float = p.x - A.x; var dz: float = p.z - A.z; var d := maxf(0.001, Vector2(dx, dz).length())
		p.x = A.x + dx / d * (A.r + 0.45); p.z = A.z + dz / d * (A.r + 0.45)
		if p.jy >= A.h:
			p.jy = A.h; p.x = A.x; p.z = A.z; climb_end(); perch = A; spire_top(A, C)
		return
	if p.jy >= top:
		var vv: float = 4.2 * (1.35 if Lc >= 9 else 1.0)
		climb_end(); p.vy = 2.2; vlt = Vector2(C.fx, C.fz) * vv
		xp("climb", 10); Sfx.play("dash", -12.0, 1.1)


# ---------------------------------------------------------------- wall running

func wall_tick(dt: float) -> void:
	var rx := cos(p.yaw); var rz := -sin(p.yaw)
	if not wr.is_empty():
		var W := wr
		W.t -= dt
		var wall: bool = g.dun.is_wall(p.x + W.side * rx * 0.62, p.z + W.side * rz * 0.62)
		if not wall or not fwd() or W.t <= 0.0 or p.jy <= 0.001 or tired():
			wr_side = W.side if wall else 0; wr_lock = 0.18; wr = {}; return
		p.vy = max(p.vy, -0.35)
		W.dx = -sin(p.yaw); W.dz = -cos(p.yaw)
		if L("wall") >= 6: W.v = min(9.0, W.v + 1.2 * dt)
		st_use(P.wallSt * dt); xp("wall", dt * 3.0)
		return
	if p.jy < 0.3 or wr_lock > 0.0 or wr_used >= 1 or p.swim or not grap.is_empty() or not cl.is_empty() or not gl.is_empty() or tired() or not fwd(): return
	var v := launch.length()
	if v < 4.2 and not p.sprint: return
	var fx := -sin(p.yaw); var fz := -cos(p.yaw)
	if g.dun.is_wall(p.x + fx * 0.7, p.z + fz * 0.7): return
	for s in [1, -1]:
		if g.dun.is_wall(p.x + s * rx * 0.62, p.z + s * rz * 0.62):
			wr = {"side": s, "t": (P.wallT + 0.12 * L("wall") + (0.5 if S().sec.has("phantom") else 0.0)) * f("wallT"), "v": clampf(v, 5.2, 8.0), "dx": fx, "dz": fz}
			wr_used += 1; launch = Vector2.ZERO; p.vy = max(p.vy, 1.2)
			tip("wall", "You run along the wall. Press {key:jump} to kick off it.")
			return


# ---------------------------------------------------------------- gliding

func glide_end() -> void:
	if gl.is_empty(): return
	var k := 1.0 if L("glide") >= 9 else 0.8
	launch = Vector2(gl.vx, gl.vz) * k; gl = {}


func glide_tick(dt: float, space: bool) -> void:
	var G := has("gv")
	var want: bool = not G.is_empty() and space and p.jy > 0.6 and grap.is_empty() and cl.is_empty() and wr.is_empty() and not p.swim
	var Lg := L("glide")
	if gl.is_empty():
		if not want or p.vy > 0.5: return
		var v0 := launch.length()
		gl = {"sp": clampf(v0, G[4].gv * 0.7, P.glideMax), "vx": 0.0, "vz": 0.0, "d": 0.0, "t": 0.0, "vy": min(0.0, p.vy)}
		vlt = Vector2.ZERO; launch = Vector2.ZERO
		Sfx.play("dash", -14.0, 0.7)
		tip("glide", "Your glider opens. Look down to dive and gain speed, look up to flare. Let go of {key:jump} to drop.")
	if not want: glide_end(); return
	var g0 := gl
	g0.t += dt
	var base: float = G[4].gv * (1.0 + 0.02 * Lg)
	var sink: float = G[4].sink * (1.0 - 0.03 * Lg) * (0.85 if S().sec.has("wind") else 1.0)
	var vyT := -sink
	if p.pitch < -0.35 and not G[4].has("noDive"):
		var k := minf(1.0, (-p.pitch - 0.35) / 0.6); vyT = -sink - 5.5 * k; g0.sp = min(P.glideMax, g0.sp + 7.0 * k * dt)
	elif p.pitch > 0.25 and Lg >= 3 and g0.sp > base + 1.0:
		var k2 := minf(1.0, (p.pitch - 0.25) / 0.5); vyT = 1.8 * k2; g0.sp -= 5.5 * k2 * dt
	else: g0.sp += (base - g0.sp) * minf(1.0, dt * 0.6)
	# the wind drifts a glider; warm air over a thermal lifts it (wndAt)
	var W: Dictionary = g.mounts.wind_at(p.x, p.z, p.jy) if g.mounts else {"x": 0.0, "z": 0.0, "up": 0.0}
	if W.up > 0.0: vyT = maxf(vyT, W.up * 0.8)
	if p.jy >= P.glideCeil: vyT = min(vyT, 0.0)
	g0.vy += (vyT - g0.vy) * minf(1.0, dt * 4.0)
	g.dun.move(p, W.x * 0.8 * dt, W.z * 0.8 * dt, p.RADIUS)
	p.vy = g0.vy + p.GRAV * dt
	var fx := -sin(p.yaw); var fz := -cos(p.yaw)
	var turn := minf(1.0, dt * (2.2 + 0.25 * Lg))
	g0.vx += (fx * g0.sp - g0.vx) * turn; g0.vz += (fz * g0.sp - g0.vz) * turn
	g0.d += g0.sp * dt
	if g0.d > 12.0: xp("glide", g0.d * 0.25); g0.d = 0.0


# ---------------------------------------------------------------- swimming: diving, breath, currents

func swim_tick(dt: float) -> void:
	if not p.swim:
		if dv > 0.0:
			dv = max(0.0, dv - 4.0 * dt)
			if dv == 0.0: br = 0.0
		return
	var Ls := L("swim")
	var moving := fwd() or back() or key(KEY_A) or key(KEY_D) or absf(p.pad_move.y) > 0.4
	if moving and p.pitch < -0.5: dv = min(P.diveMax, dv + P.swimDive * (1.0 + 0.05 * Ls) * dt)
	elif (moving and p.pitch > 0.3) or not moving: dv = max(0.0, dv - (P.swimDive if moving else 0.7) * dt)
	if dv > 0.6:
		br += dt
		tip("dive", "You dive. Look up and swim to rise. Watch your breath.")
		if moving: xp("swim", dt * 1.6, p.x, p.z + 64.0)
		if br > breath_max():
			p.hp -= p.max_hp * 0.08 * dt; g.feel.seep(p.max_hp * 0.08 * dt)
			if g.time - gasp > 2.0: gasp = g.time; g.say("You are out of air!", Color("#7fd8ff"))
	else:
		if br > 0.0 and was_deep and Ls >= 9: p.vy = 3.6; p.jy = 0.06
		br = max(0.0, br - dt * 6.0)
		if moving: xp("swim", dt * 0.5)
	was_deep = dv > 0.6
	# currents: some stretches of water pull you along
	var ci := floori(p.x / 32.0); var cj := floori(p.z / 32.0)
	if _h(ci, cj, 77) <= 0.38:
		var a := _h(ci, cj, 78) * TAU; var k := (0.45 if Ls >= 3 else 0.85) * dt
		g.dun.move(p, cos(a) * k, sin(a) * k, p.RADIUS)
	caches_tick()


static func _h(a: int, b: int, c: int) -> float:
	var h := (a * 374761393 + b * 668265263 + c * 2147483647) & 0xffffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
	h ^= h >> 16
	return float(h & 0xffffffff) / 4294967296.0


# ---------------------------------------------------------------- the grappling hook (F)

func hook_fire() -> bool:
	if has("hook").is_empty():
		g.say("You have no grappling hook. The outfitter (Movement page) sells one.", Color("#d8c8a0")); return false
	if not hook.is_empty() or not grap.is_empty(): return false
	if hook_cd > 0.0: Sfx.play("hurt", -20.0, 1.6); return false
	var A: Vector3 = p.aim_dir()
	var y0: float = Player.EYE - 0.15 + p.jy
	hook = {"x": p.x, "y": y0, "z": p.z, "vx": A.x * 42.0, "vy": A.y * 42.0, "vz": A.z * 42.0, "d": 0.0, "st": "fly", "t": 0.0}
	Sfx.play("swing", -6.0, 1.4)
	return true


func hook_tick(dt: float) -> void:
	_hook_draw()
	if hook.is_empty(): return
	var H := hook
	var Lg := L("grap")
	if H.st == "fly":
		var steps := maxi(1, ceili(42.0 * dt / 0.25))
		for i in steps:
			var nx: float = H.x + H.vx * dt / steps; var ny: float = H.y + H.vy * dt / steps; var nz: float = H.z + H.vz * dt / steps
			H.d += Vector3(H.vx, H.vy, H.vz).length() * dt / steps
			# anchors: the rings on a spire's ledges and its top
			var R := 1.3 + (0.8 if Lg >= 6 else 0.0)
			for A in spires:
				for y in A.ledges + [A.h]:
					var ax: float = A.x + (0.0 if y == A.h else A.r + 0.7)
					if Vector2(nx - ax, nz - A.z).length() < R + A.r and absf(ny - y) < R:
						_latch(ax, y, A.z, true); return
			var hit_wall: bool = g.dun.is_wall(nx, nz)
			if ny <= 0.02 or hit_wall:
				_latch(H.x if hit_wall else nx, maxf(0.0, ny), H.z if hit_wall else nz, false); return
			H.x = nx; H.y = ny; H.z = nz
			if H.d > 22.0 + f("hookR", false): hook = {}; hook_cd = 0.6; return
	else:
		H.t -= dt
		if H.t <= 0.0: hook = {}


func _latch(x: float, y: float, z: float, anchor: bool) -> void:
	var H := hook
	H.x = x; H.y = y; H.z = z; H.st = "pull"; H.t = 0.18
	Sfx.play("hit", -6.0, 1.2)
	var dx: float = x - p.x; var dz: float = z - p.z; var dist := maxf(1.0, Vector2(dx, dz).length())
	var spd := minf(26.0, dist / 0.42 + 3.0) * f("hookPull")
	grap = {"vx": dx / dist * spd, "vz": dz / dist * spd, "t": minf(0.6, dist / spd + 0.05) / f("hookPull"), "out": f("hookOut")}
	if anchor: p.vy = minf(17.0, sqrt(2.0 * 12.5 * maxf(0.0, y + 1.2 - p.jy)) + 1.5)
	else: p.vy = minf(9.0, 3.4 + maxf(0.0, y - (Player.EYE - 0.8)) * 1.6 + dist * 0.12)   # measured from the old 0.8 eye, so a taller you pulls the same
	p.jy = max(0.001, p.jy)
	var Lg := L("grap")
	hook_cd = 2.0 + f("hookCd", false) - 0.08 * Lg - (0.4 if S().sec.has("chain") else 0.0)
	if Lg >= 9 and air0 > 0.0 and chain_n > 0: hook_cd -= 1.0
	xp("grap", 10.0 if anchor else 5.0, x, z)
	if anchor:
		chain_n += 1
		if chain_n >= 3: secret("chain")
	if L("wall") >= 9: wr_used = 0
	gl = {}; climb_end()


## let go of the line early with all your speed (swing release, Grappling 3)
func hook_release() -> bool:
	if grap.is_empty() or L("grap") < 3: return false
	launch = Vector2(grap.vx, grap.vz) * 1.2 * float(grap.get("out", 1.0))
	p.vy = max(p.vy, 5.4); grap = {}
	return true


func _hook_draw() -> void:
	if hook.is_empty():
		if hook_line: hook_line.visible = false
		return
	if hook_line == null:
		hook_line = MeshInstance3D.new(); hook_line.mesh = ImmediateMesh.new()
		var m := StandardMaterial3D.new(); m.albedo_color = Color("#d8c8a0"); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hook_line.material_override = m; g.add_child(hook_line)
	hook_line.visible = true
	var im: ImmediateMesh = hook_line.mesh
	im.clear_surfaces(); im.surface_begin(Mesh.PRIMITIVE_LINES)
	im.surface_add_vertex(Vector3(p.x, Player.EYE - 0.25 + p.jy + Wild.gy(p.x, p.z), p.z))
	im.surface_add_vertex(Vector3(hook.x, hook.y + Wild.gy(hook.x, hook.z), hook.z))
	im.surface_end()


# ---------------------------------------------------------------- sites: stone spires and sunken caches

func _free(x: int, z: int) -> bool:
	return not g.wild.is_wall(x + 0.5, z + 0.5) and not g.wild.in_water(x + 0.5, z + 0.5) and Wild.land_at(x, z) != "sea"


## one jittered spot per sector, so the same world always has the same places
const SITE_K := {"spire": [230, 0.75, 1], "cache": [170, 0.8, 2], "thermal": [150, 0.8, 3], "rings": [420, 0.7, 4],
	# transport sites (scripts/transport.gd)
	"aportal": [520, 0.7, 5], "hportal": [900, 0.6, 6], "dock": [200, 0.9, 7], "lift": [380, 0.75, 8], "rail": [300, 0.8, 9]}

## the five spots a sector would try, best first; none when it has no such place
func _cands(kind: String, si: int, sj: int) -> Array:
	var SS: int = SITE_K[kind][0]
	var id: int = SITE_K[kind][2]
	if _h(si + id * 7919, sj, 1) > float(SITE_K[kind][1]): return []
	return range(5).map(func(k: int) -> Vector2i: return Vector2i(int((si + 0.2 + _h(si + id * 7919, sj, 10 + k) * 0.6) * SS), int((sj + 0.2 + _h(si + id * 7919, sj, 20 + k) * 0.6) * SS)))


var _near := {}   # sector -> its site, once it has been worked out
## the site of this sector if it can lie within r of you, without ever stopping the game: a sector out of reach reads no
## ground at all, one whose ground isn't made yet answers null and is asked again (the every-second search for what
## stands around you; it made the ground of whole 900 m sectors on the main thread, some of it over and over)
func site_near(kind: String, si: int, sj: int, r: float):
	var key := "%s:%d:%d" % [kind, si, sj]
	if not _near.has(key):
		if kind != "rail" or Transport.plan().halts.is_empty():   # (the Old Line's halts are baked)
			var C := _cands(kind, si, sj)
			if not C.is_empty() and C.all(func(c: Vector2i) -> bool: return Vector2(c.x - p.x, c.y - p.z).length() > r + 1.0): return null
			for c: Vector2i in C:
				if not g.wild.has_ground(c.x - 2, c.y - 2, c.x + 3, c.y + 3): return null
				if _fits(kind, c): break
		_near[key] = site_at(kind, si, sj)
	var s = _near[key]
	return s if s != null and Vector2(s.x - p.x, s.z - p.z).length() <= r and g.wild.has_ground(s.x, s.z, s.x, s.z, 3 if r == INF else 2) else null   # (a place a ride goes to doesn't wait its turn)


func site_at(kind: String, si: int, sj: int):
	if kind == "rail" and not Transport.plan().halts.is_empty():   # the Old Line is baked, halts and all (data/rail_ways.json)
		var q = Transport.plan().halts.get(Vector2i(si, sj))
		return {"key": "rail:%d:%d" % [si, sj], "x": q.x, "z": q.y, "si": si, "sj": sj} if q != null else null
	for c: Vector2i in _cands(kind, si, sj):
		if _fits(kind, c): return {"key": "%s:%d:%d" % [kind, si, sj], "x": c.x + 0.5, "z": c.y + 0.5, "si": si, "sj": sj}
	return null


func _fits(kind: String, c: Vector2i) -> bool:
	for id: String in YornCity.IDS:   # nothing of the road's inside a capital's walls (a sky ring's circle stands 26 m round its site)
		var d := (Vector2(c) - YornWar.at(id)).abs()
		if maxf(d.x, d.y) < (73.0 if kind == "rings" else 46.0): return false
	for j in range(-2, 3):
		for i in range(-2, 3):
			if kind != "cache" and kind != "dock" and not _free(c.x + i, c.y + j): return false
			if kind == "dock" and absi(i) <= 1 and absi(j) <= 1 and not _free(c.x + i, c.y + j): return false
			if kind == "cache" and not g.wild.in_water(c.x + i + 0.5, c.y + j + 0.5): return false
	return true


func sites_tick() -> void:
	if not out():
		if not spires.is_empty() or not caches.is_empty() or not thermals.is_empty() or not rings.is_empty(): sites_clear()
		return
	for R in rings.duplicate():
		if Vector2(R.x - p.x, R.z - p.z).length() > 260.0: R.node.queue_free(); rings.erase(R)
	var SR: float = SITE_K.rings[0]
	for sj in range(floori((p.z - 200) / SR), floori((p.z + 200) / SR) + 1):
		for si in range(floori((p.x - 200) / SR), floori((p.x + 200) / SR) + 1):
			var s0 = site_near("rings", si, sj, 200.0)
			if s0 == null or rings.any(func(a): return a.key == s0.key): continue
			rings.append(_build_rings(s0))
	for R in rings: _ring_tick(R)
	for A in spires.duplicate():
		if Vector2(A.x - p.x, A.z - p.z).length() > 190.0: A.node.queue_free(); spires.erase(A)
	for C in caches.duplicate():
		if Vector2(C.x - p.x, C.z - p.z).length() > 190.0: caches.erase(C)
	for T in thermals.duplicate():
		if Vector2(T.x - p.x, T.z - p.z).length() > 190.0: T.node.queue_free(); thermals.erase(T)
	for kind in ["spire", "cache", "thermal"]:
		var SS: float = SITE_K[kind][0]
		for sj in range(floori((p.z - 150) / SS), floori((p.z + 150) / SS) + 1):
			for si in range(floori((p.x - 150) / SS), floori((p.x + 150) / SS) + 1):
				var s = site_near(kind, si, sj, 150.0)
				if s == null: continue
				var L0: Array = spires if kind == "spire" else (caches if kind == "cache" else thermals)
				if L0.any(func(a): return a.key == s.key): continue
				if kind == "spire": spires.append(_build_spire(s))
				elif kind == "thermal": thermals.append(_build_thermal(s))
				elif not S().site.has(s.key): caches.append(s)


func sites_clear() -> void:
	for R in rings: R.node.queue_free()
	rings = []
	for A in spires: A.node.queue_free()
	for T in thermals: T.node.queue_free()
	spires = []; caches = []; thermals = []; perch = {}


## six golden rings in the sky, to be flown through in order on a winged mount (MVSITE.rings, wndRingTick)
func _build_rings(s: Dictionary) -> Dictionary:
	var n := Node3D.new(); g.wild.add_child(n)
	var y0 := Wild.gy(s.x, s.z)
	n.position = Vector3(s.x, y0, s.z)
	var tor := TorusMesh.new(); tor.inner_radius = 2.46; tor.outer_radius = 2.74; tor.rings = 20; tor.ring_segments = 6
	var L: Array = []
	for i in 6:
		var a := i / 6.0 * TAU
		var x: float = s.x + cos(a) * 26.0; var z: float = s.z + sin(a) * 26.0; var y: float = 12.0 + _h(int(s.si), int(s.sj), 40 + i) * 12.0
		var mi := MeshInstance3D.new(); mi.mesh = tor
		var m := StandardMaterial3D.new(); m.albedo_color = Color("#f6cf4e"); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mi.material_override = m
		mi.position = Vector3(x - s.x, y, z - s.z); mi.rotation = Vector3(PI / 2.0, -a, 0); n.add_child(mi)
		L.append({"x": x, "y": y0 + y, "z": z, "m": m})
	Signs.post(n, "Sky rings", Vector3.ZERO, 0.0, Color("#f6cf4e"), 1.3)
	return {"key": s.key, "x": s.x, "z": s.z, "node": n, "rs": L, "i": 0, "on": false, "t": 0.0}


func _ring_tick(C: Dictionary) -> void:
	var M = g.mounts
	var winged: bool = M != null and M.riding() and Mounts.SP.get(M.ride.c.sp, {}).get("ab", "") == "fly"
	if Vector2(C.x - p.x, C.z - p.z).length() > 120.0: return
	if C.on and g.time - float(C.t) > 90.0:
		C.on = false; C.i = 0; g.say("Too slow. The rings reset.", Color("#ffb070"))
		for q in C.rs: q.m.albedo_color = Color("#f6cf4e")
	var r: Dictionary = C.rs[int(C.i)]
	r.m.albedo_color = Color.WHITE
	var py: float = Wild.gy(p.x, p.z) + p.jy + 1.0
	if winged and Vector2(p.x - r.x, p.z - r.z).length() < 3.0 and absf(py - float(r.y)) < 3.2:
		if not C.on: C.on = true; C.t = g.time
		r.m.albedo_color = Color("#6ad86a"); C.i = int(C.i) + 1; Sfx.play("coin", -6.0); xp("fly", 15.0, r.x, r.z)
		if int(C.i) >= C.rs.size():
			C.i = 0; C.on = false
			var first: bool = not S().site.has(C.key)
			S().site[C.key] = Time.get_unix_time_from_system()
			var coins := 900 if first else 150
			p.coins += coins
			g.say("Ring course flown! +%d coins." % coins, Color("#f6cf4e"))
			secret("sky")
			for q in C.rs: q.m.albedo_color = Color("#f6cf4e")


## rising air: soft at its edges, its foot and its top, drifting upward, lit by the day (it was a hard-edged pale tube that
## glowed at night)
const THERMAL := "shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
uniform vec3 tint : source_color = vec3(0.85, 0.94, 1.0);
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	float ends = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.8, UV.y);
	float wisp = 0.55 + 0.45 * sin(UV.x * 31.0 + sin(UV.y * 9.0 + TIME * 0.7) * 2.0) * sin(UV.y * 14.0 + TIME * 1.6);
	ALBEDO = tint;
	ALPHA = 0.26 * edge * ends * wisp;
}"
static var _thermal_sh: Shader = null
## a warm column of rising air: a faint shimmer; gliders and wings ride it up (MVSITE.thermal)
func _build_thermal(s: Dictionary) -> Dictionary:
	var land := Wild.land_at(s.x, s.z)
	var hot := land in ["desert", "hell"]
	var r := 7.0; var top := 38.0 if hot else 30.0
	var n := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = r * 0.8; cm.bottom_radius = r * 0.35; cm.height = top; cm.cap_top = false; cm.cap_bottom = false; cm.radial_segments = 12
	n.mesh = cm
	if _thermal_sh == null: _thermal_sh = Shader.new(); _thermal_sh.code = THERMAL
	var m := ShaderMaterial.new(); m.shader = _thermal_sh; m.set_shader_parameter("tint", Color("#ffd8a0") if hot else Color("#d8f0ff"))
	n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = Vector3(s.x, Wild.gy(s.x, s.z) + top / 2.0, s.z)
	g.add_child(n)
	return {"key": s.key, "x": s.x, "z": s.z, "r": r, "top": top, "lift": 4.2 if hot else 3.2, "node": n}


func _build_spire(s: Dictionary) -> Dictionary:
	var h := 22.0 + roundf(_h(s.si, s.sj, 5) * 3.0) * 4.0
	var r := 1.5
	var land := Wild.land_at(s.x, s.z)
	var col := Color("#a8b8c8") if land == "frost" else (Color("#b89868") if land == "desert" else (Color("#4a2a26") if land == "hell" else Color("#7a7468")))
	var n := Node3D.new(); n.position = Vector3(s.x, Wild.gy(s.x, s.z), s.z); g.add_child(n)
	var m := Art.surface("rock", col, 0.5)
	var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = r * 0.92; cm.bottom_radius = r * 1.15; cm.height = h; cm.radial_segments = 9
	c.mesh = cm; c.material_override = m; c.position.y = h / 2.0; n.add_child(c)
	var ledges: Array = [roundf(h / 3.0), roundf(h * 2.0 / 3.0)]
	var gold := StandardMaterial3D.new(); gold.albedo_color = Color("#d8c060"); gold.emission_enabled = true; gold.emission = Color("#6a5010")
	for ly in ledges:
		var l := MeshInstance3D.new(); var lm := CylinderMesh.new(); lm.top_radius = r + 0.75; lm.bottom_radius = r + 0.55; lm.height = 0.3; lm.radial_segments = 9
		l.mesh = lm; l.material_override = Art.surface("rock", col.darkened(0.25), 0.5); l.position.y = ly - 0.15; n.add_child(l)
		var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.17; tm.outer_radius = 0.27; ring.mesh = tm; ring.material_override = gold
		ring.position = Vector3(r + 0.7, ly + 0.5, 0); ring.rotation.z = PI / 2.0; n.add_child(ring)
	var top := MeshInstance3D.new(); var tpm := CylinderMesh.new(); tpm.top_radius = r + 0.5; tpm.bottom_radius = r * 0.92; tpm.height = 0.35; top.mesh = tpm
	top.material_override = Art.surface("rock", col.darkened(0.25), 0.5); top.position.y = h - 0.17; n.add_child(top)
	var done: bool = S().site.has(s.key)
	var fl := MeshInstance3D.new(); var fm := CylinderMesh.new(); fm.top_radius = 0.0; fm.bottom_radius = 0.25; fm.height = 0.9; fl.mesh = fm
	var flm := StandardMaterial3D.new(); flm.albedo_color = Color("#8a8a8a") if done else Color("#f6cf4e")
	if not done: flm.emission_enabled = true; flm.emission = Color("#7a5a10")
	fl.material_override = flm; fl.position.y = h + 0.6; n.add_child(fl)
	Signs.post(n, "Stone spire" + ("  ·  climbed" if done else ""), Vector3(0.4, 0, r + 0.9), 0.0, Color("#e8dcc0"), 1.7)
	# the spire is solid: you climb it, you don't walk through it
	return {"key": s.key, "x": s.x, "z": s.z, "r": r, "h": h, "ledges": ledges, "node": n, "flag": flm}


func spire_top(A: Dictionary, C: Dictionary) -> void:
	var M := S()
	if M.site.has(A.key): g.say("The top again. Step off the edge to drop, or open a glider.", Color("#e8dcc0")); return
	M.site[A.key] = true
	var n = M.site.keys().filter(func(k): return str(k).begins_with("spire")).size()
	var coins: int = 400 + 200 * mini(8, n)
	p.coins += coins
	xp("climb", 60)
	var got := ""
	for id in ["gl_cloth", "g_hemp", "h_basic", "h_long", "b_wall", "g_gecko"]:
		if give(id): got = " You find %s wedged in the rock: it is yours." % GEAR[id][1]; break
	A.flag.albedo_color = Color("#8a8a8a"); A.flag.emission_enabled = false
	g.say("Spire climbed! %d coins in an old climber's tin.%s" % [coins, got], Color("#f6cf4e"))
	Sfx.play("coin")
	if C.get("g0", false): secret("cliff")


func caches_tick() -> void:
	var see := 5.0 + (5.0 if L("swim") >= 6 else 0.0)
	for C in caches.duplicate():
		var d := Vector2(C.x - p.x, C.z - p.z).length()
		if d < see and dv <= 0.6 and not C.get("hint", false): C.hint = true; g.say("Something glints on the bottom below you.", Color("#7fd8ff"))
		if d < 1.6 and dv >= 2.5:
			var M := S(); M.site[C.key] = true; caches.erase(C)
			var coins := 250 + randi() % 300
			p.coins += coins
			var got := ""
			for id in ["s_reed", "s_fins", "b_marsh"]:
				if give(id): got = " Inside: %s." % GEAR[id][1]; break
			g.say("A sunken cache! %d coins.%s" % [coins, got], Color("#7fd8ff")); Sfx.play("chest")
			xp("swim", 30)
			if M.site.keys().filter(func(k): return str(k).begins_with("cache")).size() >= 3: secret("deep")


## the HUD line: what you're doing now
func hud_line() -> String:
	var Lb: Array = []
	if not cl.is_empty(): Lb.append("Climbing" + (" · %d / %d m" % [roundi(p.jy), roundi(cl.spire.h)] if not cl.spire.is_empty() else ""))
	if not wr.is_empty(): Lb.append("Wall run")
	if sl > 0.0: Lb.append("Sliding")
	if not gl.is_empty(): Lb.append("Gliding · %d km/h · %d m" % [roundi(gl.sp * 3.6), roundi(p.jy)])
	if dv > 0.6: Lb.append("Breath %d s" % ceili(maxf(0.0, breath_max() - br)))
	if ter == "ice" and cl.is_empty() and p.jy <= 0.001 and f("ice", false) <= 0.0: Lb.append("Ice")
	if hook_cd > 0.0 and not has("hook").is_empty(): Lb.append("Hook %.1f s" % hook_cd)
	return "  ·  ".join(Lb)
