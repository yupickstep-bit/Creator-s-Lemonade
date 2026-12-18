extends Node
## movement: terrain, sliding and slide jumps, short hops, climbing cliffs and spires, wall running, gliding, the hook,
## diving and breath, masteries, gear, profiles, hidden techniques, the Movement page. Run: -- --movetest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func hold(k: Key, on: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on
	Input.parse_input_event(e)


## a wild tile next to a cliff/rock with open ground behind the player
func find_wall_spot(p) -> Vector3:
	for r in range(4, 160):
		for a in 24:
			var x := floori(p.x + cos(a / 24.0 * TAU) * r); var z := floori(p.z + sin(a / 24.0 * TAU) * r)
			if g.wild.is_wall(x + 0.5, z + 0.5) or g.wild.in_water(x + 0.5, z + 0.5): continue
			for d in [[1, 0, -PI / 2.0], [-1, 0, PI / 2.0], [0, 1, PI], [0, -1, 0.0]]:
				if g.wild.is_wall(x + d[0] + 0.5, z + d[1] + 0.5) and not g.wild.is_wall(x - d[0] + 0.5, z - d[1] + 0.5):
					return Vector3(x + 0.5 + d[0] * 0.25, z + 0.5 + d[1] * 0.25, d[2])
	return Vector3.INF


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	var p = g.player
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var M: Move = p.mv
	check(M != null and M.S().m.size() == 7 and Move.need(0) == 60, "seven movement masteries (60 to level 1)")
	# masteries: full XP somewhere new, a tenth where you repeat yourself
	M.xp("dash", 10)
	var x1: float = M.S().m.dash.x
	M.xp("dash", 10)
	check(x1 == 10.0 and absf(M.S().m.dash.x - 11.0) < 0.01, "mastery grows less where you keep repeating yourself")
	M.xp("dash", 400, 5000, 5000)
	check(M.L("dash") >= 2, "and levels up (Dashing %d)" % M.L("dash"))
	# gear: buying in Aldmoor, equipping, profiles
	p.coins = 50000
	check(M.buy("gl_cloth").begins_with("You bought") and M.S().eq.glider == "gl_cloth", "the outfitter sells a glider; it goes on")
	M.buy("h_basic"); M.buy("b_spike"); M.buy("s_reed")
	check(M.f("breath", false) == 10.0 and M.breath_max() == 25.0, "a Reed Snorkel: 10 more seconds of breath (25)")
	M.profile("explore", true)
	M.equip("b_spike")
	check(not M.S().eq.has("boots"), "taking boots off")
	M.profile("explore", false)
	check(M.S().eq.get("boots", "") == "b_spike", "a profile puts them back on")
	# the Movement page draws
	g.stations.open("move"); g.stations.queue_redraw(); await frames(2)
	check(g.stations.buttons.size() > 10, "the Movement page")
	g.stations.close()
	# sliding: X while sprinting, then a long jump out of it
	g.leave_town(2); await frames(2)
	for e in g.enemies: e.dormant = true
	p.stam = 100.0; p.sprint = true
	M.slide_try()
	check(M.sl > 0.0 and p.stam < 100.0, "X while sprinting: a slide")
	p.try_jump()
	check(M.launch.length() > 8.0 and p.jy > 0.0, "jumping out of it: a long jump (%.1f)" % M.launch.length())
	await frames(40)
	p.sprint = false
	# short hops: letting go of Space cuts the jump
	p.jy = 0.0; p.vy = 0.0; M.launch = Vector2.ZERO
	p.try_jump()
	var v0: float = p.vy
	M.on_jump_release()
	check(p.vy < v0 * 0.5, "let go of Space early: a short hop")
	await frames(30)
	# dash jump (Dashing 2)
	p.jy = 0.0; p.dash_cd = 0.0; p.stam = 100.0; p.exh = false
	p.try_dash()
	p.try_jump()
	check(M.launch.length() >= 6.9, "jumping mid-roll carries its speed (Dashing 2)")
	await frames(30)
	# the open world: climbing a cliff
	g.enter_town(false); await frames(1)
	g.enter_wild(); await frames(4)
	var W := find_wall_spot(p)
	check(W != Vector3.INF, "found a cliff, rock or tree to climb")
	if W != Vector3.INF:
		p.x = W.x; p.z = W.y; p.yaw = W.z; p.jy = 0.0; p.vy = 0.0; p.stam = 100.0; p.exh = false
		M.launch = Vector2.ZERO
		var wa := M.wall_ahead(0.6)
		check(not wa.is_empty(), "facing it")
		M.climb_start(wa)
		M.force_fwd = true
		for i in 200:
			M.climb_tick(0.05)
			if M.cl.is_empty(): break
		M.force_fwd = false
		check(M.cl.is_empty() and M.vlt != Vector2.ZERO and (M.S().m.climb.x > 0.0 or M.L("climb") > 0), "climbing up and over the top (Climbing %.0f xp)" % M.S().m.climb.x)
		await frames(60)
	# wall running: a wall beside you while you're in the air
	var Wr := find_wall_spot(p)
	if Wr != Vector3.INF:
		p.x = Wr.x; p.z = Wr.y; p.yaw = Wr.z + PI / 2.0; p.jy = 1.0; p.vy = 0.0; p.stam = 100.0
		var rx := cos(p.yaw); var rz := -sin(p.yaw)
		var side := 1 if g.dun.is_wall(p.x + rx * 0.62, p.z + rz * 0.62) else -1
		M.cl = {}
		M.wr = {"side": side, "t": 1.0, "v": 6.0, "dx": -sin(p.yaw), "dz": -cos(p.yaw)}
		M.on_jump()
		check(M.wr.is_empty() and M.launch.length() > 4.0 and p.vy > 4.0, "kicking off a wall")
		await frames(40)
	# gliding: hold Space in the air with a glider
	p.jy = 12.0; p.vy = 0.0; p.pitch = 0.0; M.launch = Vector2.ZERO; M.cl = {}; M.wr = {}; M.grap = {}; p.swim = false
	M.glide_tick(0.016, true)
	check(not M.gl.is_empty(), "the glider opens")
	var fall := 0.0
	for i in 60:
		M.glide_tick(0.016, true)
		fall += -p.vy * 0.016
	check(M.gl.sp > 4.0 and fall < 2.5, "a glide sinks slowly (%.1f m in a second)" % fall)
	p.pitch = -0.9
	var s0: float = M.gl.sp
	for i in 30: M.glide_tick(0.016, true)
	check(M.gl.sp > s0, "diving picks up speed")
	M.glide_tick(0.016, false)
	check(M.gl.is_empty() and M.launch.length() > 0.0, "letting go of Space drops you, with your speed")
	p.pitch = 0.0; p.jy = 0.0; p.vy = 0.0; M.launch = Vector2.ZERO
	# the hook: F throws it; where it catches, you're pulled there
	if Wr != Vector3.INF:
		p.x = Wr.x; p.z = Wr.y; p.yaw = Wr.z; p.pitch = 0.0; p.jy = 0.0; M.grap = {}; M.hook = {}
		M.hook_cd = 0.0
		check(M.hook_fire(), "F throws the hook")
		for i in 300:
			await frames(1)
			if not M.grap.is_empty() or M.hook.is_empty(): break
		check(not M.grap.is_empty() or M.hook_cd > 0.0, "it catches and pulls you (%s %s %.2f)" % [M.hook.get("st", "-"), M.hook.get("d", 0), M.hook_cd])
		await frames(40)
		p.pitch = 0.0
	# a stone spire: climb it to the top
	var A := M._build_spire({"key": "spire:t:1", "x": p.x + 3.0, "z": p.z, "si": 9, "sj": 9})
	M.spires.append(A)
	p.jy = 0.0; p.yaw = -PI / 2.0; M.grap = {}; M.hook = {}; M.launch = Vector2.ZERO
	M.climb_start({"fx": 1.0, "fz": 0.0, "spire": A})
	var c0: int = p.coins
	p.jy = A.h - 0.2; p.stam = 100.0; p.exh = false
	M.force_fwd = true
	for i in 60:
		M.climb_tick(0.05)
		if M.cl.is_empty(): break
	M.force_fwd = false
	check(not M.perch.is_empty() and p.coins > c0 and M.S().site.has("spire:t:1"), "the top of a stone spire: coins in a climber's tin (%d)" % (p.coins - c0))
	check(M.S().gear.size() >= 5, "and a piece of gear wedged in the rock")
	M.perch = {}; p.jy = 0.0
	# ledges let you rest
	M.climb_start({"fx": 1.0, "fz": 0.0, "spire": A}); p.jy = A.ledges[0]; p.stam = 10.0; p.exh = false
	M.climb_tick(0.5)
	check(p.stam > 10.0, "resting on a ledge brings your breath back")
	M.climb_end(); p.jy = 0.0
	# diving and breath
	p.swim = true; p.pitch = -0.9; M.dv = 0.0; M.br = 0.0
	M.force_fwd = true
	for i in 120: M.swim_tick(0.05)
	M.force_fwd = false
	check(M.dv > 2.0 and M.br > 3.0, "looking down and swimming: you dive (breath %.0f s used)" % M.br)
	var hp0: float = p.hp
	M.br = M.breath_max() + 1.0
	M.swim_tick(0.5)
	check(p.hp < hp0, "out of air, you drown")
	p.swim = false; p.pitch = 0.0; M.swim_tick(1.0); M.dv = 0.0; M.br = 0.0
	# hidden techniques
	M.wall_n = 3; M.wr = {"side": 1, "t": 1.0, "v": 6.0, "dx": 0.0, "dz": -1.0}; p.jy = 1.0
	M.on_jump()
	check(M.S().sec.has("phantom"), "kicking from wall to wall four times: Wall Phantom")
	# terrain: ice is slippery, spiked boots grip it
	p.jy = 0.0; M.perch = {}
	M.ter = "ice"; M.ter_a = Move.TER.ice[2]; M.vf = 0.0
	M.walk_mod(0.1, 1.0, 0.0)
	var slip: float = M.vf
	M.vf = 0.0; M.ter_a = 1.0
	M.walk_mod(0.1, 1.0, 0.0)
	check(slip < M.vf, "ice: you get going slowly (%.2f vs %.2f)" % [slip, M.vf])
	# it all saves
	g.save_now()
	var pr := Saves.load_prog(5)
	check(pr.get("mv", {}).get("gear", []).has("gl_cloth") and pr.mv.sec.has("phantom"), "gear, masteries and techniques save")
	Saves.delete_slot(5)
	print("MOVETEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
