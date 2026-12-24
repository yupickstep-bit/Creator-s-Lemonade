class_name Extras
extends Node3D
## Dungeon extras (port of placeTraps/trapTick, addSecret/secretStuff/breakCrack, addSpawner/SWARM,
## computeDoors and the door logic, addElevator/elevUI, rushFloor/rushTick, and the Colossus: coloFloor,
## coloBuild, coloTick, coloStart, coloAct, coloDie).

const RUSHW := [30, 45, 60]
const RUSHCAP := 35
const COLO_PARTS := ["armR", "armL", "legR", "legL", "hips", "chest", "back", "head"]
const COLO_NAMES := ["The Sleeping Colossus", "The Stirring Colossus", "The Waking Colossus", "The Cracking Colossus", "The Striding Colossus",
	"The Breaking Colossus", "The Burning Colossus", "The Shattered Colossus", "The Unbound Colossus", "The Forgeborn, Fully Awakened"]
const COLO_POW := [["Quake Ring", "Shockwaves roll across the floor. Jump over them."], ["Fist Slam", "Its right arm is free: it smashes the ground in front of it."],
	["Boulder Toss", "Both arms are free: it slams with either and hurls boulders."], ["Fissure Stomp", "One leg is free: it limps after you and stomps cracks toward you."],
	["Leap Smash", "It can walk now, and leaps onto you from across the room."], ["Stonelings", "Its hips are free: it shakes loose stone minions."],
	["Core Beam", "Its chest is open: a low beam sweeps the room. Jump over it."], ["Spike Volley", "Its back is free: it fires rings of burning spikes."],
	["Eye of Ruin", "Its head is free: homing fire orbs and lava where you stand."], ["Meteor Storm", "Fully awakened: meteors, wing gusts, and it never stops."]]
const COLO_MOVE := ["quake", "slamR", "boulder", "fissure", "leap", "summon", "beam", "spikes", "orbs", "meteor"]   # the move each of those is

var g
var traps: Array = []
var trap_cd := 0.0
var secret = null          # {cx, cz, nx, nz, sx, sz, open, decal}
var near_crack := false
var rush = null            # {wave, queue, t, boss, done}
var colo = null            # the Colossus fight
var elevator = null        # {x, z, node}
var boss_room = null
var _spike_mesh: Mesh
var _spike_mat: Material
var _base_mat: Material
var _mats := {}


func clear() -> void:
	for c in get_children(): c.queue_free()
	traps = []; secret = null; rush = null; colo = null; elevator = null; boss_room = null; near_crack = false


# ---------------------------------------------------------------- spike traps

## spike tiles in the corridors and rooms, away from the start and the boss hall (placeTraps)
func place_traps(start: Dictionary, boss) -> void:
	var dun = g.dun
	var n := mini(12, 2 + g.floor_n / 3)
	if _spike_mesh == null:
		var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 0.07; cm.height = 0.3; cm.radial_segments = 4
		_spike_mesh = cm
		_spike_mat = HouseKit.mat("world/iron", Color(1.2, 1.22, 1.28)); _base_mat = HouseKit.mat("world/rusted_iron", Color(0.5, 0.46, 0.44))
	var k := 0; var t := 0
	while k < n and t < 200:
		t += 1
		var x: int = 1 + randi() % (dun.N - 2); var z: int = 1 + randi() % (dun.N - 2)
		if dun.map[z * dun.N + x] or (x == dun.stairs.cx and z == dun.stairs.cz): continue
		if Vector2(x - start.cx, z - start.cz).length() < 5.0: continue
		if boss != null and x >= boss.x - 1 and x <= boss.x + boss.w and z >= boss.z - 1 and z <= boss.z + boss.h: continue
		if traps.any(func(q): return abs(q.x - x) + abs(q.z - z) < 3) or dun.door_at.has(z * dun.N + x): continue
		var root := Node3D.new(); root.position = Vector3(x + 0.5, 0, z + 0.5); add_child(root)
		var base := MeshInstance3D.new(); var bm2 := BoxMesh.new(); bm2.size = Vector3(0.86, 0.025, 0.86)
		base.mesh = bm2; base.material_override = _base_mat; base.position.y = 0.012; root.add_child(base)
		var sp := Node3D.new(); root.add_child(sp)
		for i in 3:
			for j in 3:
				var c := MeshInstance3D.new(); c.mesh = _spike_mesh; c.material_override = _spike_mat
				c.position = Vector3(-0.25 + i * 0.25, 0.15, -0.25 + j * 0.25); sp.add_child(c)
		sp.position.y = -0.32
		traps.append({"x": x, "z": z, "sp": sp, "off": randf() * 2.6})
		k += 1


func trap_tick(dt: float) -> void:
	var p = g.player
	trap_cd -= dt
	for q in traps:
		var t: float = fmod(g.time + q.off, 2.6)
		var up := t > 1.85
		var y := 0.0 if up else (-0.2 if t > 1.55 else -0.32)
		q.sp.position.y += (y - q.sp.position.y) * min(1.0, dt * (30.0 if up else 8.0))
		if up and trap_cd <= 0.0 and p.jy < 0.22 and abs(p.x - q.x - 0.5) < 0.42 and abs(p.z - q.z - 0.5) < 0.42:
			trap_cd = 0.7; p.hurt_by(6.0 * DB.diff(g.floor_n), ""); g.say_p("spikes!", Color("#ff8a7a"))


# ---------------------------------------------------------------- the secret room

## a 3x3 room hidden behind a cracked wall of one of the rooms (addSecret); call before building
func add_secret() -> void:
	var dun = g.dun; var N: int = dun.N
	for t in 60:
		var r: Dictionary = dun.rooms.slice(1).pick_random()
		var side: String = ["e", "w", "n", "s"].pick_random()
		var cx: int; var cz: int; var sx: int; var sz: int; var nx := 0; var nz := 0
		match side:
			"e": cx = r.x + r.w; cz = r.cz; sx = cx + 1; sz = cz - 1; nx = -1
			"w": cx = r.x - 1; cz = r.cz; sx = cx - 3; sz = cz - 1; nx = 1
			"n": cx = r.cx; cz = r.z - 1; sx = cx - 1; sz = cz - 3; nz = 1
			_: cx = r.cx; cz = r.z + r.h; sx = cx - 1; sz = cz + 1; nz = -1
		var ok: bool = sx >= 2 and sz >= 2 and sx + 3 <= N - 2 and sz + 3 <= N - 2 and dun.map[cz * N + cx] == 1
		if ok:
			for j in range(sz - 1, sz + 4):
				for i in range(sx - 1, sx + 4):
					if dun.map[j * N + i] == 0: ok = false
		if ok and nx != 0: ok = dun.map[(cz - 1) * N + cx] == 1 and dun.map[(cz + 1) * N + cx] == 1
		if ok and nz != 0: ok = dun.map[cz * N + cx - 1] == 1 and dun.map[cz * N + cx + 1] == 1
		if not ok: continue
		for j in range(sz, sz + 3):
			for i in range(sx, sx + 3): dun.map[j * N + i] = 0
		secret = {"cx": cx, "cz": cz, "nx": nx, "nz": nz, "sx": sx, "sz": sz, "open": false}
		return


## after building: the cracked-wall decal, and the treasure inside (secretStuff)
func secret_stuff(loot := true) -> void:   # loot=false: just the crack (a gate puts its own chest in the room)
	var Q = secret
	var img := Image.create(16, 32, false, Image.FORMAT_RGBA8); img.fill(Color(0, 0, 0, 0))
	var x := 8
	for y in range(4, 30):
		img.set_pixel(x, y, Color("#120c08")); img.set_pixel(clampi(x + 1, 0, 15), y, Color(0.07, 0.05, 0.03, 0.6))
		if randf() < 0.45: x = clampi(x + (1 if randf() < 0.5 else -1), 3, 12)
		if randf() < 0.12:
			for k in 3: img.set_pixel(clampi(x + k + 1, 0, 15), clampi(y + k, 0, 31), Color("#120c08"))
	var mat := StandardMaterial3D.new(); mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var q := QuadMesh.new(); q.size = Vector2(0.9, g.dun.WH * 0.9)
	var m := MeshInstance3D.new(); m.mesh = q; m.material_override = mat
	m.position = Vector3(Q.cx + 0.5 + Q.nx * 0.506, g.dun.WH / 2.0, Q.cz + 0.5 + Q.nz * 0.506)
	m.rotation.y = atan2(Q.nx, Q.nz)
	add_child(m); Q.decal = m
	if not loot: return
	g.add_chest(Q.sx + 1.5, Q.sz + 1.5, 1)
	g.drop_coins(40.0 + g.floor_n * 12.0, Q.sx + 2.3, Q.sz + 2.3)


func secret_tick() -> void:
	near_crack = false
	if secret == null or secret.open: return
	var Q = secret
	near_crack = Vector2(Q.cx + 0.5 + Q.nx * 0.6 - g.player.x, Q.cz + 0.5 + Q.nz * 0.6 - g.player.z).length() < 1.15


func break_crack() -> void:
	g.quests.life_add("secrets")
	var Q = secret
	if Q == null or Q.open: return
	Q.open = true
	g.dun.break_wall(Q.cx, Q.cz)
	if Q.decal: Q.decal.queue_free()
	g.shake(0.3); Sfx.play("kill", -4.0, 0.6)
	g.fx_ring(Vector3(Q.cx + 0.5, 0.05, Q.cz + 0.5), 1.2, Color("#c0a080"))
	g.say("The cracked wall crumbles: a secret room!", Color("#f6cf4e"))
	if g.in_cave and g.cave.has("gate"): g.gates.secret_opened()
	if g.in_cave and g.cave.has("st"): g.structs.mark(str(g.cave.st))["sec%d" % int(g.cave.get("fl", 0))] = true   # remembered in places (Part 51)


# ---------------------------------------------------------------- doors

func doors_tick(dt: float) -> void:
	var dun = g.dun; var p = g.player; var R = boss_room
	var out: bool = R == null or not Rect2(R.x, R.z, R.w, R.h).has_point(Vector2(p.x, p.z))   # (outside a hall that has shut, its doors still let you in)
	for d in dun.doors:
		var cx: float = d.x + 0.5; var cz: float = d.z + 0.5
		var pd := Vector2(cx - p.x, cz - p.z).length()
		var busy: bool = pd < 0.8 or g.enemies.any(func(e): return Vector2(cx - e.x, cz - e.z).length() < 0.8)
		var want: bool = busy or (pd < 1.7 and (out or not d.lock)) or (not d.lock and g.enemies.any(func(e): return e.aggro and Vector2(cx - e.x, cz - e.z).length() < 1.2))
		d.open = clamp(d.open + (3.0 if want else -2.2) * dt, 0.0, 1.0)
		if d.mesh:
			d.mesh.position.y = dun.WH / 2.0 + d.open * (dun.WH - 0.06)
	# walking into the boss hall wakes its guardian and slams the doors (port of the bossR check)
	var gd = g.guard
	if gd != null and is_instance_valid(gd) and gd.dormant and R != null and colo == null:
		if p.x > R.x + 0.35 and p.x < R.x + R.w - 0.35 and p.z > R.z + 0.35 and p.z < R.z + R.h - 0.35:
			gd.dormant = false; gd.aggro = true; g.on_boss_wake(gd)


func lock_boss_doors(on: bool) -> void:
	if boss_room == null: return
	var n := 0
	for d in g.dun.doors:
		if d.room == boss_room: d.lock = on; n += 1
	if on and n > 0: g.say_now("The doors slam shut!", Color("#ff6a5a"))


# ---------------------------------------------------------------- spawners and the swarm room

## monsters that come in fast swarms (SWARM)
func swarm_pool() -> Array:
	var ms: Array = DB.MONS.filter(func(m): return not m.boss and m.minF <= g.floor_n and DB.AI.get(m.body, ["", 0])[0] in ["hop", "swoop", "chase", "juke", "scurry", "skitter"])
	return ms if not ms.is_empty() else [DB.MONS[0]]


## a glowing portal on a wall of the room that keeps letting monsters out until you hit it twice (addSpawner)
func add_spawner(R: Dictionary) -> void:
	var dun = g.dun
	for t in 40:
		var side: String = ["w", "e", "n", "s"].pick_random()
		var v := side == "w" or side == "e"
		var L: int = R.h if v else R.w
		if L < 3: continue
		var off := 1.5 + floorf(randf() * (L - 2))
		var x: float; var z: float; var nx := 0; var nz := 0; var bx: int; var bz: int
		match side:
			"w": x = R.x + 0.04; z = R.z + off; nx = 1; bx = R.x - 1; bz = int(z)
			"e": x = R.x + R.w - 0.04; z = R.z + off; nx = -1; bx = R.x + R.w; bz = int(z)
			"n": x = R.x + off; z = R.z + 0.04; nz = 1; bx = int(x); bz = R.z - 1
			_: x = R.x + off; z = R.z + R.h - 0.04; nz = -1; bx = int(x); bz = R.z + R.h
		if not dun.wall_raw(bx, bz): continue
		if v and not (dun.wall_raw(bx, bz - 1) and dun.wall_raw(bx, bz + 1)): continue
		if not v and not (dun.wall_raw(bx - 1, bz) and dun.wall_raw(bx + 1, bz)): continue
		if dun.doors.any(func(d): return Vector2(d.x + 0.5 - x, d.z + 0.5 - z).length() < 2.2): continue
		if g.enemies.any(func(e): return e.ai == "spawner" and Vector2(e.x - x, e.z - z).length() < 1.6): continue
		var sm := {"no": 3000, "name": "Spawner", "body": "spawner", "hp": 200.0, "s": 1.25, "shot": "single", "rate": 99.0, "dmg": 0.0,
			"c": "#5b2a7a", "acc": "#c46bff", "el": "", "boss": false, "elder": false, "fly": false}
		var e = g.spawn(sm, x + nx * 0.35, z + nz * 0.35)
		e.sp_nx = nx; e.sp_nz = nz
		e.portal_face(nx, nz)
		return


func spawner_hit(e) -> void:
	if e.sp_disabled or e.sp_hit_cd > 0.0: return
	e.sp_hit_cd = 0.35; e.sp_hits += 1; e.flash = 0.2
	if e.sp_hits >= 2:
		e.sp_disabled = true; e.dormant = true; e.portal_off()
		g.drop_coins(25.0 + g.floor_n * 7.0, e.x, e.z)
		var left: int = g.enemies.filter(func(o): return o.ai == "spawner" and not o.sp_disabled).size()
		g.say_now("Spawner disabled! %d to go." % left if left > 0 else "All spawners are down. The swarm stops.", Color("#c46bff"))
	else:
		g.say_now("Spawner cracked! One more hit shuts it down.", Color("#c46bff"))


# ---------------------------------------------------------------- the elevator

## an elevator beside you at the start of each floor: ride to any floor you've reached (addElevator)
func add_elevator() -> void:
	var p = g.player; var dun = g.dun
	var fx := -sin(p.yaw); var fz := -cos(p.yaw)
	var bx := -1; var bz := -1
	for a in [[-fx, -fz], [fz, -fx], [-fz, fx], [fx, fz]]:
		for d in [1.8, 2.4, 1.3]:
			var x := int(floor(p.x + a[0] * d)); var z := int(floor(p.z + a[1] * d))
			if x < 1 or z < 1 or x >= dun.N - 1 or z >= dun.N - 1 or dun.map[z * dun.N + x]: continue
			if x == int(p.x) and z == int(p.z): continue
			if x == dun.stairs.cx and z == dun.stairs.cz: continue
			if dun.door_at.has(z * dun.N + x): continue
			if g.pickups.any(func(q): return q.kind == "vault" and Vector2(q.x - x - 0.5, q.z - z - 0.5).length() < 1.9): continue   # not in the Vault, nor against its door
			bx = x; bz = z; break
		if bx >= 0: break
	if bx < 0: return
	dun.map[bz * dun.N + bx] = 1
	var root := Node3D.new(); root.position = Vector3(bx + 0.5, 0, bz + 0.5)
	root.rotation.y = atan2(p.x - root.position.x, p.z - root.position.z)
	add_child(root)
	# a caged iron lift (home_props.py elevator): a brass lattice gate, its name on the boarded frieze over it, a lamp inside
	var H: float = min(2.3, dun.WH - 0.1)
	var lift := HomeKit.model("res://assets/models/props/elevator.glb")
	if lift != null: lift.scale.y = H / 2.28; root.add_child(lift)
	else:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1, H, 1); mi.mesh = bm; mi.material_override = _lam(Color("#3a3d45")); mi.position.y = H / 2.0; root.add_child(mi)
	Signs.board(root, "Elevator", Vector3(0, 1.99 * H / 2.28, 0.5), 0.0, Color("#ffcf5a"), 0.8, 0.17)
	var l := OmniLight3D.new(); l.light_color = Color("#ffc070"); l.light_energy = 0.9; l.omni_range = 2.6; l.position = Vector3(0, 1.7, 0.75); root.add_child(l)
	elevator = {"x": bx + 0.5, "z": bz + 0.5, "node": root}
	g.pickups.append({"kind": "elevator", "node": root, "x": bx + 0.5, "z": bz + 0.5 + 0.0, "ph": 0.0, "keep": true})


func _lam(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not _mats.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.7; m.metallic = 0.3; _mats[k] = m
	return _mats[k]


# ---------------------------------------------------------------- the Mob Rush (1 in 30 floors after 10)

func rush_floor() -> void:
	var pil: Array = []
	for c in [[10, 10], [32, 10], [10, 32], [32, 32]]:
		for d in [[0, 0], [1, 0], [0, 1], [1, 1]]: pil.append(Vector2i(c[0] + d[0], c[1] + d[1]))
	for k in 8:
		var a := k / 8.0 * TAU + TAU / 16.0
		pil.append(Vector2i(roundi(22 + cos(a) * 9), roundi(22 + sin(a) * 9)))
	g.dun.WH = 2.6
	g.dun.custom(44, Rect2i(2, 2, 40, 40), pil, Vector2i(22, 22))
	g.dun.build(DB.biome_of(g.floor_n))
	g.player.x = 4.5; g.player.z = 22.5; g.player.yaw = -PI / 2.0; g.player.pitch = 0.0
	rush = {"wave": 0, "queue": 0, "t": 4.0, "boss": false, "done": false}
	g.stairs_sealed = true
	g.shake(0.5)
	g.say_now("A MOB RUSH! This arena is sealed. Survive 3 waves and their champion.", Color("#ff6a5a"))


func _rush_cell(min_d: float) -> Vector2:
	for t in 60:
		var x := 3.0 + randf() * 38.0; var z := 3.0 + randf() * 38.0
		if not g.dun.collide(x, z, 0.4) and Vector2(x - g.player.x, z - g.player.z).length() >= min_d: return Vector2(x, z)
	return Vector2(22.5, 30.5)


func rush_tick(dt: float) -> void:
	var R = rush
	if R == null or R.done: return
	var alive: int = g.enemies.filter(func(e): return e.ai != "spawner" and e.hp > 0.0).size()
	if R.queue > 0 and alive < RUSHCAP:
		var n: int = mini(R.queue, mini(RUSHCAP - alive, 3))
		var pool: Array = DB.MONS.filter(func(m): return not m.boss and m.minF <= g.floor_n)
		for k in n:
			var c := _rush_cell(7.0)
			var e = g.spawn(pool.pick_random(), c.x, c.y); e.aggro = true; e.set_meta("hunt", true)
		R.queue -= n
	if R.boss:
		if g.guard == null or not is_instance_valid(g.guard) or g.guard.hp <= 0.0:
			R.done = true; g.boss_fight = false; g.stairs_sealed = false
			for k in 3: g.add_chest(20.5 + k * 2, 25.2, 1)
			g.say_now("You survived the Mob Rush! Treasure appears and the stairs open.", Color("#f6cf4e")); g.shake(0.4)
			g.quests.life_add("rushes")
		return
	if alive == 0 and R.queue == 0:
		R.t -= dt
		if R.t <= 0.0:
			if R.wave < 3:
				R.wave += 1; R.queue = RUSHW[R.wave - 1]; R.t = 3.0
				g.say_now("Wave %d of 3: %d foes!" % [R.wave, RUSHW[R.wave - 1]], Color("#ff9a5a")); g.shake(0.3)
			else:
				R.boss = true
				var b: Dictionary = DB.BOSSES.pick_random().duplicate()
				b.dmg *= 1.15; b.name = b.name + ", Rush Champion"
				var c2 := _rush_cell(8.0)
				var e2 = g.spawn(b, c2.x, c2.y); e2.aggro = true
				e2.hp = DB.boss_hp("lord", g.floor_n) * 1.6; e2.max_hp = e2.hp   # by the floor, whichever of the eight comes
				g.guard = e2; g.boss_fight = true
				g.say_now(b.name + " enters the arena!", Color("#ff6a5a")); g.shake(0.5)


# ---------------------------------------------------------------- THE COLOSSUS: every 10th floor, waking further as you fight it

## how deep it stands: how hard it hits and what it leaves go by this. What it can do goes by its stage (colo.t, 1-10)
func colo_tier() -> int:
	return clampi(g.floor_n / 10, 1, 10)


## data/monsters.json _tune.colossus: "stages" by floor (the one it begins at, the one it ends at; past the list it is
## fully awake from the start), one more for each equal share of its health
func colo_floor() -> void:
	var D: Dictionary = DB.mt("colossus", {})
	var S: Array = (D.stages as Dictionary).get(str(g.floor_n), [10, 10])
	var t := int(S[0])
	var pil: Array = []
	for c in [[10, 9], [32, 9], [10, 19], [32, 19], [10, 29], [32, 29]]:
		for d in [[0, 0], [1, 0], [0, 1], [1, 1]]: pil.append(Vector2i(c[0] + d[0], c[1] + d[1]))
	g.dun.WH = 9.0
	g.dun.custom(44, Rect2i(8, 3, 28, 38), pil, Vector2i(22, 5))
	g.dun.build(DB.biome_of(g.floor_n))
	g.player.x = 22.5; g.player.z = 38.5; g.player.yaw = 0.0; g.player.pitch = 0.12
	g.env.fog_depth_end = 34.0
	var base := {"no": 4200 + colo_tier(), "name": COLO_NAMES[t - 1], "body": "golem", "el": "fire", "c": "#4a4640", "acc": "#ff3a1a",
		"hp": 1.0, "dmg": float(D.dmg) * (1.0 + colo_tier() * 0.05), "s": 7.6,
		"boss": true, "colo": true, "rate": 2.0, "shot": "boss", "fly": false, "elder": false}
	var e = g.spawn(base, 22.5, 15.5)
	e.ai = "colo"; e.dormant = true; e.cr = 2.35; e.body_mesh.visible = false; e.shadow_mi.visible = false
	e.hp = DB.boss_hp("colossus", g.floor_n); e.max_hp = e.hp
	g.guard = e
	g.stairs_sealed = true
	var built := _colo_build(t)
	built.g.position = Vector3(e.x, 0, e.z); add_child(built.g)
	colo = {"e": e, "n": e.m.name, "g": built.g, "P": built.P, "t": t, "first": t, "top": int(S[1]), "new": COLO_MOVE[t - 1], "yaw": 0.0, "st": "sleep", "T": 0.0, "cd": 3.0, "last": "", "waves": [], "bits": [],
		"walk": 0.0, "lift": 0.0, "dead": false, "std_dmg": e.dmg, "enr": false, "ab": "", "dur": 1.8, "done": 0.0, "shed": true}
	_colo_decor(t)
	g.say("Floor %d. %s towers over the hall. %s" % [g.floor_n, COLO_NAMES[t - 1], "It looks like nothing but stone..." if t == 1 else ("It is fully awake." if t >= 10 else "Part of it is no longer stone.")], Color("#ffb070"))


func _colo_mats() -> Dictionary:
	if _mats.has("_colo"): return _mats["_colo"]
	var rng := RandomNumberGenerator.new(); rng.seed = 42
	var stone_img := func(crack: bool) -> Image:
		var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 16:
				var v := 110 + rng.randi() % 26
				im.set_pixel(x, y, Color8(v, v - 3, v - 9))
		var cx := rng.randi() % 16
		for y in 16:
			im.set_pixel(cx, y, Color("#4a4640"))
			if rng.randf() < 0.4: cx = (cx + (1 if rng.randf() < 0.5 else 15)) % 16
		if crack:
			for k in 2:
				var x2 := rng.randi() % 16
				for y in 16:
					im.set_pixel(x2, y, Color("#ff4a1a"))
					if rng.randf() < 0.45: x2 = (x2 + (1 if rng.randf() < 0.5 else 15)) % 16
		return im
	var flesh := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var v := 14 + rng.randi() % 16
			flesh.set_pixel(x, y, Color8(v + 6, v - 2, v))
	for k in 3:
		var x3 := rng.randi() % 16; var y3 := rng.randi() % 16
		for s in 14:
			flesh.set_pixel(x3, y3, Color("#ff2a10"))
			if rng.randf() < 0.5: x3 = (x3 + (1 if rng.randf() < 0.5 else 15)) % 16
			else: y3 = (y3 + 1) % 16
	var mk := func(im: Image, em: Color, ee: float) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		var tex := ImageTexture.create_from_image(im)
		m.albedo_texture = tex; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; m.uv1_triplanar = true; m.uv1_scale = Vector3(0.9, 0.9, 0.9)
		m.albedo_color = Color("#d8d4cc")
		if ee > 0.0:
			m.emission_enabled = true; m.emission = em; m.emission_energy_multiplier = ee
			m.emission_texture = tex; m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		return m
	# the statue's stone is the original's Blender-baked rock (r_fix: "painted 256-pixel surfaces instead")
	var stone_m: StandardMaterial3D = Art.surface("rock", Color("#d8d4cc"), 0.45)
	var crack_m: StandardMaterial3D = stone_m.duplicate()
	crack_m.emission_enabled = true; crack_m.emission = Color("#ff3a10"); crack_m.emission_energy_multiplier = 1.2
	crack_m.emission_texture = ImageTexture.create_from_image(stone_img.call(true)); crack_m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	var M := {"stone": stone_m, "crack": crack_m,
		"flesh": mk.call(flesh, Color("#ff2a10"), 2.0), "eye": g._mat(Color("#ff3a1a")), "eyeDim": g._mat(Color("#5a2010")), "eyeStone": _lam(Color("#3a3632"))}
	_mats["_colo"] = M
	return M


## the statue, built from blocks; parts that have woken are veined flesh, the next one to wake is cracked (coloBuild)
func _colo_build(t: int) -> Dictionary:
	var M := _colo_mats()
	var awake: Array = COLO_PARTS.duplicate() if t >= 10 else COLO_PARTS.slice(0, t - 1)
	var nxt: String = COLO_PARTS[t - 1] if t <= COLO_PARTS.size() else ""   # at 9 every part is awake: only its wings are left
	var mat_for := func(k: String): return M.flesh if k in awake else (M.crack if k == nxt else M.stone)
	var mg := _colo_mega(t, M, awake, nxt)
	if not mg.is_empty(): return mg
	var root := Node3D.new(); var P := {}
	var grp := func(par: Node3D, x: float, y: float, z: float) -> Node3D:
		var o := Node3D.new(); o.position = Vector3(x, y, z); par.add_child(o); return o
	var box := func(par: Node3D, w: float, h: float, d: float, x: float, y: float, z: float, m: Material, part := "") -> MeshInstance3D:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(w, h, d); mi.mesh = bm; mi.material_override = m
		mi.position = Vector3(x, y, z); par.add_child(mi)
		if part != "" and part in awake and randf() < 0.9:
			# chunks of stone still clinging to freed parts
			for k in 3:
				var s := 0.25 + randf() * 0.35
				var c := MeshInstance3D.new(); var cb := BoxMesh.new(); cb.size = Vector3(s, s * (0.6 + randf() * 0.8), s); c.mesh = cb; c.material_override = M.stone
				var f := randi() % 3; var sd := -1.0 if randf() < 0.5 else 1.0
				c.position = Vector3(x + (sd * w / 2 if f == 0 else (randf() - 0.5) * w * 0.8), y + (sd * h / 2 if f == 1 else (randf() - 0.5) * h * 0.8), z + (sd * d / 2 if f == 2 else (randf() - 0.5) * d * 0.8))
				c.rotation = Vector3(randf(), randf(), randf()); par.add_child(c)
		return mi
	var body: Node3D = grp.call(root, 0, 0, 0); P.body = body
	for L in [["legR", -1], ["legL", 1]]:
		var leg: Node3D = grp.call(body, L[1] * 0.85, 2.7, 0); P[L[0]] = leg
		var m: Material = mat_for.call(L[0])
		box.call(leg, 1.15, 1.35, 1.2, 0, -0.68, 0, m, L[0]); box.call(leg, 1.05, 1.25, 1.05, 0, -1.95, 0, m, L[0])
		box.call(leg, 1.35, 0.42, 1.75, 0, -2.49, 0.2, m, L[0]); box.call(leg, 1.25, 0.35, 0.35, 0, -1.35, 0.62, m)
	var up: Node3D = grp.call(body, 0, 2.6, 0); P.up = up
	box.call(up, 2.7, 0.95, 1.55, 0, 0.3, 0, mat_for.call("hips"), "hips"); box.call(up, 1.1, 0.5, 0.3, 0, 0.15, 0.85, mat_for.call("hips"))
	var ch: Material = mat_for.call("chest")
	box.call(up, 3.7, 2.3, 2.05, 0, 1.9, 0, ch, "chest"); box.call(up, 2.5, 0.6, 1.7, 0, 0.95, 0.05, ch)
	box.call(up, 1.1, 1.1, 0.25, 0, 2.05, 1.08, M.flesh if "chest" in awake else M.stone)
	P.core = box.call(up, 0.7, 0.7, 0.12, 0, 2.05, 1.22, M.eye if "chest" in awake else M.eyeStone)
	var bk: Material = mat_for.call("back")
	for sp in [[0, 2.9, 0.9], [-0.8, 2.4, 0.7], [0.8, 2.4, 0.7], [0, 1.8, 0.6]]:
		var cn := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = sp[2] * 0.45; cm.height = sp[2] * 1.6; cm.radial_segments = 4
		cn.mesh = cm; cn.material_override = bk; cn.position = Vector3(sp[0], sp[1], -1.25); cn.rotation.x = -1.1; up.add_child(cn)
	for sx in [-1, 1]: box.call(up, 1.45, 0.75, 1.75, sx * 2.25, 3.05, 0, bk, "back")
	for A in [["armR", -1], ["armL", 1]]:
		var arm: Node3D = grp.call(up, A[1] * 2.45, 2.75, 0); P[A[0]] = arm
		var m2: Material = mat_for.call(A[0])
		box.call(arm, 1, 1.9, 1, 0, -0.95, 0, m2, A[0]); box.call(arm, 1.12, 1.8, 1.12, 0, -2.8, 0, m2, A[0])
		box.call(arm, 1.5, 1.25, 1.5, 0, -4.3, 0, m2, A[0]); box.call(arm, 0.35, 0.35, 1.6, A[1] * 0.6, -4.3, 0, m2)
	var hd: Node3D = grp.call(up, 0, 3.1, 0.15); P.head = hd
	var hm: Material = mat_for.call("head")
	box.call(hd, 1.65, 1.55, 1.6, 0, 0.85, 0, hm, "head"); box.call(hd, 1.8, 0.35, 1.7, 0, 0.25, 0.05, hm)
	for sx in [-1, 1]: box.call(hd, 0.38, 0.16, 0.08, sx * 0.38, 1.0, 0.82, M.eye if "head" in awake else M.eyeStone)
	if "head" in awake:
		for sx in [-1, 1]:
			var hn := MeshInstance3D.new(); var hc := CylinderMesh.new(); hc.top_radius = 0.0; hc.bottom_radius = 0.22; hc.height = 1.3; hc.radial_segments = 5
			hn.mesh = hc; hn.material_override = M.flesh; hn.position = Vector3(sx * 0.7, 1.9, 0); hn.rotation.z = -sx * 0.5; hd.add_child(hn)
	if t >= 10:
		P.wings = []
		for sx in [-1, 1]:
			var W: Node3D = grp.call(up, sx * 0.9, 2.6, -1.1)
			var pts := PackedVector2Array([Vector2(0, 0), Vector2(sx * 4.6, 1.9), Vector2(sx * 5.4, 0.2), Vector2(sx * 4.2, -0.6), Vector2(sx * 3.2, 0.1), Vector2(sx * 2.4, -0.9), Vector2(sx * 1.4, -0.2), Vector2(0, -0.8)])
			var poly := CSGPolygon3D.new(); poly.polygon = pts; poly.depth = 0.06
			var wm := StandardMaterial3D.new(); wm.albedo_color = Color("#1a1014"); wm.emission_enabled = true; wm.emission = Color("#5a0a04"); wm.cull_mode = BaseMaterial3D.CULL_DISABLED
			poly.material = wm; W.add_child(poly); P.wings.append(W)
	var light := OmniLight3D.new(); light.light_color = Color("#ff3a1a"); light.light_energy = 0.5 + t * 0.18; light.omni_range = 9.0
	light.position = Vector3(0, 4.6, 1.6); root.add_child(light); P.light = light
	return {"g": root, "P": P}


## the carved Colossus (MegaArt "colossus", same pivots as the block build): each part wears stone, cracked stone or
## veined flesh as it wakes; returns {} if the model is missing (then the block build runs)
func _colo_mega(t: int, M: Dictionary, awake: Array, nxt: String) -> Dictionary:
	var root := MegaArt.scene("colossus")
	if root == null: return {}
	var k := float(MegaArt.data().get("tiles", {}).get("colossus", 0.35))
	var MM := {"stone": MegaArt.mat("stone", k, Color("#c8c2b8")), "crack": MegaArt.mat("crack", k, Color("#c8c2b8")), "flesh": MegaArt.mat("flesh", k)}
	var mat_for := func(part: String) -> Material: return MM.flesh if part in awake else (MM.crack if part == nxt else MM.stone)
	var P := {"body": root}
	for nm in ["legR", "legL", "up", "armR", "armL", "head"]: P[nm] = MegaArt.part(root, nm)
	for nm in COLO_PARTS:
		var pn := MegaArt.part(root, nm)
		MegaArt.set_part_mat(pn, mat_for.call(nm))
		if nm in awake and pn is MeshInstance3D and (pn as MeshInstance3D).mesh != null:
			# chunks of stone still clinging to freed parts, in the same places each time it wakes further
			var bb: AABB = (pn as MeshInstance3D).mesh.get_aabb()
			var rng := RandomNumberGenerator.new(); rng.seed = hash(nm)
			for c in 3:
				var sz := 0.25 + rng.randf() * 0.35
				var ch := MeshInstance3D.new(); var cb := BoxMesh.new(); cb.size = Vector3(sz, sz * (0.6 + rng.randf() * 0.8), sz); ch.mesh = cb; ch.material_override = MM.stone
				ch.position = bb.position + Vector3(rng.randf(), rng.randf(), rng.randf()) * bb.size; ch.rotation = Vector3(rng.randf(), rng.randf(), rng.randf()); pn.add_child(ch)
	P.core = MegaArt.part(root, "core")
	MegaArt.set_part_mat(P.core, M.eye if "chest" in awake else M.eyeStone)
	MegaArt.set_part_mat(MegaArt.part(root, "eyes"), M.eye if "head" in awake else M.eyeStone)
	var horns := MegaArt.part(root, "horns")
	MegaArt.set_part_mat(horns, MM.flesh); horns.visible = "head" in awake
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color("#1a1014"); wm.emission_enabled = true; wm.emission = Color("#5a0a04"); wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ws: Array = []
	for nm in ["wing_n", "wing_p"]:
		var W := MegaArt.part(root, nm)
		if t >= 10: MegaArt.dress(W, "colossus", {"wing": wm, "body": MM.flesh}); ws.append(W)
		else: W.queue_free()
	if t >= 10: P.wings = ws
	for mi in root.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var light := OmniLight3D.new(); light.light_color = Color("#ff3a1a"); light.light_energy = 0.5 + t * 0.18; light.omni_range = 9.0
	light.position = Vector3(0, 4.6, 1.6); root.add_child(light); P.light = light
	return {"g": root, "P": P}


## a lump of the statue's own stone
func _colo_rock() -> MeshInstance3D:
	var M := _colo_mats()
	var stone: Material = M.stone; var crack: Material = M.crack
	if MegaArt.on():
		var k := float(MegaArt.data().get("tiles", {}).get("colossus", 0.35))
		stone = MegaArt.mat("stone", k, Color("#c8c2b8")); crack = MegaArt.mat("crack", k, Color("#c8c2b8"))
	var rock: Mesh = WorldArt.base_mesh("rock_a")   # broken rock; plain blocks if the model is missing
	var s := 0.2 + randf() * 0.55
	var b := MeshInstance3D.new()
	var sz := Vector3(s, s * 0.7, s * 1.1)
	if rock != null: b.mesh = rock; b.scale = sz / rock.get_aabb().size
	else: var bm := BoxMesh.new(); bm.size = sz; b.mesh = bm
	b.material_override = stone if randf() < 0.85 else crack
	b.rotation = Vector3(randf() * 0.6, randf() * 3, randf() * 0.6)
	add_child(b)
	return b


func _colo_decor(t: int) -> void:
	# stone that already broke off the statue lies around its feet
	var n := 6 + (mini(t - 1, 8) if t < 10 else 8) * 7
	for i in n:
		var a := randf() * TAU; var r := 3.0 + randf() * 5.0
		_colo_rock().position = Vector3(22.5 + cos(a) * r, 0.0, 15.5 + sin(a) * r)
	for c in [[14, 30], [31, 30]]:
		var l := OmniLight3D.new(); l.light_color = Color("#ff7a30"); l.light_energy = 1.2; l.omni_range = 16.0; l.position = Vector3(c[0], 3, c[1]); add_child(l)
	var top := OmniLight3D.new(); top.light_color = Color("#cfd6e6"); top.light_energy = 1.5; top.omni_range = 26.0; top.position = Vector3(22.5, 7.0, 25)
	top.light_specular = 0.0; add_child(top)   # no white glare on the ceiling over it


## how hard each attack hits: a slice of your max health (armor counts half), never less than a normal boss (coloHit)
func colo_hit(frac: float) -> float:
	var C = colo; var e = C.e; var st: Dictionary = g.player.st
	e.dmg = max(C.std_dmg * frac * 2.5, g.player.max_hp * (100.0 + float(st.get("def", 0.0)) * 0.5) / 100.0 * frac * (1.0 + colo_tier() * 0.03) * (1.15 if C.enr else 1.0))
	return e.dmg


func _colo_wave(x: float, z: float, spd: float, frac: float) -> void:
	var cm := CylinderMesh.new(); cm.top_radius = 1.0; cm.bottom_radius = 1.0; cm.height = 0.55; cm.radial_segments = 56; cm.cap_top = false; cm.cap_bottom = false
	var mi := MeshInstance3D.new(); mi.mesh = cm
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mat.cull_mode = BaseMaterial3D.CULL_DISABLED; mat.albedo_color = Color(1, 0.35, 0.12, 0.6)
	mi.material_override = mat; mi.position = Vector3(x, 0.27, z); add_child(mi)
	colo.waves.append({"m": mi, "x": x, "z": z, "r": 0.6, "spd": spd, "dmg": colo_hit(frac), "hit": false})


func _colo_abilities(d: float) -> String:
	var C = colo; var t: int = C.t; var L: Array = []
	L.append(["quake", 3]); L.append(["rubble", 2])
	if t >= 2 and d < 7.5: L.append(["slamR", 5])
	if t >= 3 and d < 7.5: L.append(["slamL", 5])
	if t >= 3 and d > 5: L.append(["boulder", 3])
	if t >= 4: L.append(["fissure", 3])
	if t >= 5 and d > 7: L.append(["leap", 4])
	if t >= 6 and g.enemies.filter(func(o): return o.minion).size() < 4: L.append(["summon", 2])
	if t >= 7: L.append(["beam", 3])
	if t >= 8: L.append(["spikes", 3])
	if t >= 9: L.append(["orbs", 3])
	if t >= 10:
		L.append(["meteor", 3])
		if d < 9: L.append(["gust", 2])
	if L.any(func(a): return a[0] == C.new):   # a power it has just woken to comes first
		var fresh: String = C.new; C.new = ""
		return fresh
	var pool := L.filter(func(a): return a[0] != C.last)
	var tot := 0.0
	for a in pool: tot += a[1]
	var r := randf() * tot
	for a in pool:
		r -= a[1]
		if r <= 0.0: return a[0]
	return pool[0][0]


func _colo_start(ab: String) -> void:
	var C = colo; var e = C.e; var p = g.player; var t: int = C.t
	var fw := Vector2(sin(C.yaw), cos(C.yaw))
	C.ab = ab; C.last = ab; C.st = "act"; C.T = 0.0; C.done = 0.0
	match ab:
		"quake": C.dur = 1.6; g.pop_text(e, "QUAKE", Color("#ffb070"))
		"rubble":
			C.dur = 1.3; var n := 4 + mini(6, t); colo_hit(0.15)
			for k in n:
				var a := randf() * TAU; var r := (1.0 + randf() * 4.0) if k else 0.0
				var x: float = p.x + cos(a) * r; var z: float = p.z + sin(a) * r
				if not g.dun.is_wall(x, z): g.hz({"x": x, "z": z, "R": 1.1, "t": 1.1 + k * 0.08, "dmg": e.dmg, "el": "", "src": e, "c": "#c0b8a0", "big": true})
			g.pop_text(e, "FALLING STONE", Color("#d8d0c0"))
		"slamR", "slamL":
			C.dur = 1.75
			var sd := -1.0 if ab == "slamR" else 1.0
			var ox := cos(C.yaw) * sd * -1.0; var oz := -sin(C.yaw) * sd * -1.0
			C.tx = e.x + fw.x * 4.6 + ox * 1.4; C.tz = e.z + fw.y * 4.6 + oz * 1.4
			colo_hit(0.32)
			g.hz({"x": C.tx, "z": C.tz, "R": 2.3, "t": 1.15, "dmg": e.dmg, "el": "fire", "src": e, "c": "#ff5a2a", "big": true, "rocks": 8 if t >= 6 else 0})
		"boulder": C.dur = 1.6; colo_hit(0.2)
		"fissure": C.dur = 1.3; colo_hit(0.17)
		"leap":
			C.dur = 2.1; C.lx = e.x; C.lz = e.z; C.tx = p.x; C.tz = p.z; colo_hit(0.3)
			g.hz({"x": p.x, "z": p.z, "R": 3.2, "t": 1.55, "dmg": e.dmg, "el": "fire", "src": e, "c": "#ff3a2a", "big": true})
			g.pop_text(e, "LEAP", Color("#ff5a3a"))
		"summon": C.dur = 1.4; g.pop_text(e, "STONELINGS", Color("#c0b8a0"))
		"beam":
			C.dur = 3.6; colo_hit(0.12)
			var to_p := atan2(p.z - e.z, p.x - e.x)
			C.ba = to_p - 1.3 * (1.0 if randf() < 0.5 else -1.0)
			C.bs = 1.0 if wrapf(to_p - C.ba, -PI, PI) > 0.0 else -1.0
			g.pop_text(e, "CORE BEAM: JUMP!", Color("#ff3a1a"))
		"spikes": C.dur = 2.2; colo_hit(0.08)
		"orbs": C.dur = 2.0; colo_hit(0.11)
		"meteor":
			C.dur = 2.6; colo_hit(0.24)
			for k in 7:
				var a2 := randf() * TAU; var r2 := (1.5 + randf() * 6.0) if k else 0.0
				var x2: float = p.x + cos(a2) * r2; var z2: float = p.z + sin(a2) * r2
				if not g.dun.is_wall(x2, z2): g.hz({"x": x2, "z": z2, "R": 1.6, "t": 1.2 + k * 0.18, "dmg": e.dmg, "el": "fire", "src": e, "c": "#ff2a10", "big": true, "rocks": 6})
			g.pop_text(e, "METEORS", Color("#ff4a1a"))
		"gust": C.dur = 1.5; colo_hit(0.1); g.pop_text(e, "WING GUST", Color("#ffb0a0"))
	Sfx.play("hurt", -6.0, 0.4)


func _fire_at(at: float, f: Callable) -> void:
	if colo.done < at and colo.T >= at:
		colo.done = at; f.call()


func _colo_act(dt: float) -> void:
	var C = colo; var e = C.e; var p = g.player; var t: int = C.t; var P: Dictionary = C.P; var T: float = C.T
	var k: float = T / C.dur
	match C.ab:
		"quake":
			P.up.rotation.x = sin(min(1.0, k * 1.4) * PI) * -0.25
			_fire_at(0.7, func(): _colo_wave(e.x, e.z, 6.5 + t * 0.25, 0.18); g.shake(0.5))
			if t >= 5: _fire_at(1.2, func(): _colo_wave(e.x, e.z, 7.5 + t * 0.25, 0.18); g.shake(0.4))
		"rubble":
			P.up.rotation.x = -sin(k * PI) * 0.15; P.head.rotation.x = -sin(k * PI) * 0.4
			_fire_at(0.1, func(): g.shake(0.35))
		"slamR", "slamL":
			var A: Node3D = P.armR if C.ab == "slamR" else P.armL
			if T < 1.05:
				var q := T / 1.05; A.rotation.x = -2.7 * sin(q * PI / 2); P.up.rotation.x = 0.15 * q
			elif T < 1.2:
				var q2 := (T - 1.05) / 0.15; A.rotation.x = -2.7 + q2 * 2.15; P.up.rotation.x = 0.15 - q2 * 0.55
			else:
				var q3: float = min(1.0, (T - 1.2) / 0.55); A.rotation.x = -0.55 * (1 - q3); P.up.rotation.x = -0.4 * (1 - q3)
			if t >= 4: _fire_at(1.15, func(): _colo_wave(C.tx, C.tz, 7.0, 0.14))
		"boulder":
			if not C.has("side") or C.side == "": C.side = "R" if randf() < 0.5 else "L"
			var B: Node3D = P.armR if C.side == "R" else P.armL
			B.rotation.x = -3.0 * sin(T / 0.9 * PI / 2) if T < 0.9 else -3.0 + min(1.0, (T - 0.9) / 0.3) * 3.0
			_fire_at(0.95, func():
				var n := 1 + (2 if t >= 7 else (1 if t >= 5 else 0))
				for i in n:
					var ox := (randf() - 0.5) * 4.0 if i else 0.0; var oz := (randf() - 0.5) * 4.0 if i else 0.0
					var q4 = g.e_lob(e, p.x + ox, p.z + oz, {"spd": 7.0, "land": "shards", "n": 6 + t, "tx": "rock", "sz": 3.2, "dm": 1.0, "el": ""})
					if q4: q4.pos.y = 6.5; q4.big = true; q4.rad = 0.9
				Sfx.play("swing", -4.0, 0.5))
			if k >= 0.99: C.side = ""
		"fissure":
			var leg: Node3D = P.legR
			leg.rotation.x = -0.9 * sin(T / 0.7 * PI / 2) if T < 0.7 else -0.9 + min(1.0, (T - 0.7) / 0.15) * 0.9
			_fire_at(0.85, func():
				g.shake(0.55)
				var a0 := atan2(p.z - e.z, p.x - e.x); var n2 := 5 if t >= 8 else 3
				for i in n2: g.fissure(e, a0 + (i - (n2 - 1) / 2.0) * 0.35, 14))
		"leap":
			if T < 0.45:
				P.up.rotation.x = 0.3 * (T / 0.45); C.lift = 0.0
			elif T < 1.55:
				var q5 := (T - 0.45) / 1.1
				e.x = C.lx + (C.tx - C.lx) * q5; e.z = C.lz + (C.tz - C.lz) * q5
				C.lift = sin(q5 * PI) * 5.5; P.up.rotation.x = -0.2; P.armR.rotation.x = -2.4; P.armL.rotation.x = -2.4
			else:
				C.lift = 0.0; var q6: float = min(1.0, (T - 1.55) / 0.5)
				P.up.rotation.x = -0.4 * (1 - q6); P.armR.rotation.x = -0.4 * (1 - q6); P.armL.rotation.x = -0.4 * (1 - q6)
			_fire_at(1.55, func():
				e.x = C.tx; e.z = C.tz
				for i in 12:
					if not g.dun.collide(e.x, e.z, e.cr): break
					e.x += (22.5 - e.x) * 0.15; e.z += (22.0 - e.z) * 0.15
				_colo_wave(e.x, e.z, 8.0, 0.16); g.shake(0.8))
		"summon":
			P.up.rotation.z = sin(T * 18.0) * 0.05 * (1 - k)
			_fire_at(0.6, func():
				g.shake(0.4); g.summon(e, "golem", 2 + (1 if t >= 9 else 0))
				for o in g.enemies:
					if o.minion and not o.get_meta("cl", false): o.set_meta("cl", true); o.hp *= 0.5; o.max_hp *= 0.5)
		"beam":
			if not C.has("beam"):
				var bm := MeshInstance3D.new(); var bb := BoxMesh.new(); bb.size = Vector3(1, 0.32, 0.32); bm.mesh = bb
				var gm := StandardMaterial3D.new(); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; gm.albedo_color = Color(1, 0.19, 0.06, 0.55); bm.material_override = gm
				add_child(bm); C.beam = bm
			var on := T > 0.8
			var a: float = C.ba + C.bs * max(0.0, T - 0.8) / (C.dur - 0.8) * 2.6
			var L: float = g.ray_len(e.x, e.z, a, 40.0)
			var beam: MeshInstance3D = C.beam
			beam.visible = true; beam.scale = Vector3(L, 1.0 if on else 0.25, 1.0 if on else 0.25)
			beam.material_override.albedo_color.a = 0.85 if on else 0.3
			beam.position = Vector3(e.x + cos(a) * L / 2, 0.42, e.z + sin(a) * L / 2); beam.rotation.y = -a
			if on:
				C.btk = C.get("btk", 0.0) - dt
				var dx: float = p.x - e.x; var dz: float = p.z - e.z
				var al := dx * cos(a) + dz * sin(a); var pp: float = abs(-dx * sin(a) + dz * cos(a))
				if C.btk <= 0.0 and al > 0.0 and al < L and pp < 0.55 and p.jy < 0.38:
					C.btk = 0.3; p.hurt_by(e.dmg, "fire", e)
			if k >= 0.99: beam.visible = false
		"spikes":
			P.up.rotation.x = -sin(k * PI) * 0.2
			for at in [0.5, 1.1, 1.7]:
				_fire_at(at, func():
					var n3 := 14 + t; var off := randf() * TAU
					for i in n3:
						if i % 7 == 3: continue
						var a3 := off + float(i) / n3 * TAU
						g.e_proj(e, Vector3(e.x + cos(a3) * 2.4, Player.EYE - 0.25, e.z + sin(a3) * 2.4), Vector3(cos(a3) * 5.2, 0, sin(a3) * 5.2), {"tx": "ember", "sz": 1.6, "el": "fire"}))
		"orbs":
			P.head.rotation.x = -0.25 * sin(k * PI)
			for at2 in [0.4, 0.9, 1.4]:
				_fire_at(at2, func():
					for sd in [-1, 1]:
						var hx: float = e.x + sin(C.yaw) * 1.2 + cos(C.yaw) * sd * 0.4; var hz2: float = e.z + cos(C.yaw) * 1.2 - sin(C.yaw) * sd * 0.4
						g.e_proj(e, Vector3(hx, 6.4 + C.lift, hz2), Vector3(sin(C.yaw) * 3.0, -1.0, cos(C.yaw) * 3.0), {"tx": "flame", "sz": 2.2, "el": "fire", "home": 3.2, "l": 5.0})
					g.hz({"kind": "pool", "x": p.x, "z": p.z, "R": 1.2, "life": 4.0, "dmg": colo_hit(0.05), "el": "fire", "src": e, "c": "#ff4a10"}))
		"meteor":
			P.up.rotation.x = -0.25 * sin(k * PI)
			var arm_k: float = -2.8 * sin(min(1.0, k * 2.0) * PI / 2) * (1.0 - max(0.0, k - 0.7) / 0.3)
			P.armR.rotation.x = arm_k; P.armL.rotation.x = arm_k
		"gust":
			for W in P.get("wings", []): W.rotation.y = sin(T * 9.0) * 0.6
			_fire_at(0.5, func():
				var dx2: float = p.x - e.x; var dz2: float = p.z - e.z; var L2 := maxf(0.001, Vector2(dx2, dz2).length())
				for i in 14: g.dun.move(p, dx2 / L2 * 0.45, dz2 / L2 * 0.45, 0.3)
				if L2 < 10.0: p.hurt_by(e.dmg, "", e)
				g.shake(0.4); g.fx_ring(Vector3(e.x, 0.05, e.z), 6.0, Color("#ffb0a0")))
	if T >= C.dur:
		C.st = "idle"
		C.cd = max(0.7, (2.5 - t * 0.13) * (0.6 if C.enr else 1.0) * (0.85 + randf() * 0.3))
		for part in ["armR", "armL", "legR", "legL"]: P[part].rotation.x = 0.0
		P.up.rotation = Vector3.ZERO; P.head.rotation.x = 0.0; C.lift = 0.0
		if C.has("beam"): C.beam.visible = false


func colo_tick(dt: float) -> void:
	var C = colo
	if C == null: return
	var e = C.e; var p = g.player; var P: Dictionary = C.P
	# waves roll outward; jump to clear them
	for w in C.waves.duplicate():
		w.r += w.spd * dt
		w.m.scale = Vector3(w.r, 1, w.r)
		w.m.material_override.albedo_color.a = max(0.0, 0.75 - w.r / 30.0)
		var d := Vector2(p.x - w.x, p.z - w.z).length()
		if not w.hit and abs(d - w.r) < 0.45 and p.jy < 0.3: w.hit = true; p.hurt_by(w.dmg, "", e)
		if w.r >= 28.0: w.m.queue_free(); C.waves.erase(w)
	for b in C.bits:   # stone falling: off a part that wakes, or all of it at the end
		b.vy -= 9.0 * dt
		b.m.position += Vector3(b.vx, b.vy, b.vz) * dt
		b.m.rotation.x += b.rx * dt; b.m.rotation.z += b.rz * dt
		var low: float = (b.m.transform * b.box).position.y   # (a carved part turns about its joint, not its middle)
		b.down = b.down or low <= 0.0
		if b.down:   # it settles on its broadest side
			b.m.position.y -= low; b.vx *= 0.9; b.vz *= 0.9; b.rx *= 0.8; b.rz *= 0.8; b.vy = 0.0
			var ax: Vector3 = b.m.basis[b.box.get_shortest_axis_index()].normalized()
			b.m.rotate(Vector3(0.001 - ax.z, 0.0, ax.x).normalized(), (1.0 if ax.y >= 0.0 else -1.0) * minf(2.0 * dt, acos(minf(1.0, absf(ax.y)))))
	if C.dead:
		P.light.light_energy = max(0.0, P.light.light_energy - dt * 0.6)
		return
	if not is_instance_valid(e) or (e.hp <= 0.0 and not colo_holds(e)):
		_colo_die(); return
	C.lx = e.x; C.lz = e.z
	var dx: float = p.x - e.x; var dz: float = p.z - e.z; var d2 := maxf(0.001, Vector2(dx, dz).length())
	var t: int = C.t
	if C.st == "sleep":
		if p.z < 31.0 or d2 < 12.0:
			C.st = "wake"; C.T = 0.0; g.boss_fight = true; e.dormant = false; e.aggro = true; g.shake(0.9)
			g.say_now(DB.said(e.m.name) + " wakes!" + (" It has %d powers now." % t if t > 1 else ""), Color("#ff6a5a"))
			g.play_music("calm")
			g.later(3.2, func(): if colo != null and not colo.dead and colo.t == t: g.say("New power: %s. %s" % COLO_POW[t - 1], Color("#ffb070")))
	elif C.st == "wake":
		C.T += dt
		if not C.shed and C.T >= 0.4: _colo_shed(); P = C.P
		var q: float = sin(min(1.0, C.T / (C.dur - 0.2)) * PI)
		P.head.rotation.x = -0.25 * q
		if C.t > C.first:   # it leans back, its free arms wide
			P.up.rotation.x = -0.16 * q; P.armR.rotation.z = -0.55 * q
			if C.t >= 3: P.armL.rotation.z = 0.55 * q
			P.light.light_energy = lerpf(P.light.light_energy, 0.5 + C.t * 0.18, minf(1.0, dt * 3.0))
		if C.T > C.dur: C.st = "idle"; C.cd = 1.0 if C.t == C.first else 0.4
	elif p.hp > 0.0:
		var ty := atan2(dx, dz)
		var da := wrapf(ty - C.yaw, -PI, PI)
		var turn: float = (0.45 if C.st == "act" else 1.1 + t * 0.06) * (0.5 if e.slow > 0.0 else 1.0)
		C.yaw += clamp(da, -turn * dt, turn * dt)
		if C.st == "idle" and C.t < C.first + int((1.0 - e.hp / e.max_hp) * (C.top - C.first + 1)):
			_colo_wake()
		elif C.st == "idle":
			C.cd -= dt
			var legs := 2 if t >= 5 else (1 if t >= 4 else 0)
			if legs > 0 and d2 > 5.5:
				var sp: float = (1.25 + t * 0.05 if legs == 2 else 0.55) * (0.5 if e.slow > 0.0 else 1.0) * (1.2 if C.enr else 1.0)
				g.dun.move(e, sin(C.yaw) * sp * dt, cos(C.yaw) * sp * dt, e.wall_r())
				C.walk += dt * (3.2 if legs == 2 else 2.0)
				P.legR.rotation.x = sin(C.walk) * 0.42; P.legL.rotation.x = -sin(C.walk) * 0.42 if legs == 2 else 0.0
				P.armR.rotation.x = -sin(C.walk) * 0.18 if t >= 2 else 0.0; P.armL.rotation.x = sin(C.walk) * 0.18 if t >= 3 else 0.0
			else:
				P.legR.rotation.x *= 0.9; P.legL.rotation.x *= 0.9
			if not C.enr and e.hp < e.max_hp * 0.5:
				C.enr = true; g.pop_text(e, "ENRAGED!", Color("#ff3a3a"))
			if C.cd <= 0.0: _colo_start(_colo_abilities(d2))
		else:
			C.T += dt; _colo_act(dt)
	C.g.position = Vector3(e.x, C.lift, e.z)
	C.g.rotation.y = C.yaw
	P.up.position.y = 2.6 + sin(g.time * 1.6) * 0.04
	if P.has("wings") and C.ab != "gust":
		for W in P.wings: W.rotation.y = sin(g.time * 1.2) * 0.15


## a share of its health gone: it stops and roars. Whatever of it was still coming at you goes out: it does you no harm
## until the beat is over
func _colo_wake() -> void:
	var C = colo; var e = C.e
	C.t += 1; C.new = COLO_MOVE[C.t - 1]
	C.st = "wake"; C.T = 0.0; C.dur = float((DB.mt("colossus", {}) as Dictionary).wake_s); C.shed = false
	for w in C.waves: w.m.queue_free()
	C.waves = []
	for L: Array in [g.eshots, g.hazards]:
		for q in L.duplicate():
			if is_same(q.get("src"), e): q.mesh.queue_free(); L.erase(q)
	g.player.burn = 0.0
	e.voice("alert"); g.shake(0.4)


## the stone cracks off the part that wakes and falls, and it has that part's power
func _colo_shed() -> void:
	var C = colo; var t: int = C.t
	C.shed = true
	var built := _colo_build(t)
	built.g.transform = C.g.transform; add_child(built.g)
	C.g.queue_free(); C.g = built.g; C.P = built.P
	C.e.m.name = COLO_NAMES[t - 1]
	var part: Node3D = MegaArt.part(C.g, COLO_PARTS[t - 2] if t < 10 else "back")   # (last of all its wings, out of its back)
	var bb := AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	if part is MeshInstance3D: bb = (part as MeshInstance3D).mesh.get_aabb()
	else: part = C.P.up
	for i in 16:
		var b := _colo_rock()
		b.global_position = part.global_transform * (bb.position + Vector3(randf(), randf(), randf()) * bb.size)
		_colo_loose(b, randf() * TAU, 6.0)
	C.P.light.light_energy = 6.0   # the fire inside shows for a moment
	Sfx.play("boom", -3.0, 0.6); g.shake(0.9)
	g.say("New power: %s. %s" % COLO_POW[t - 1], Color("#ffb070"))


## a piece of it comes loose, thrown toward a: colo_tick lets it fall
func _colo_loose(m: MeshInstance3D, a: float, spin: float) -> void:
	colo.bits.append({"m": m, "vx": cos(a) * (0.7 + randf() * 2.3), "vz": sin(a) * (0.7 + randf() * 2.3), "vy": randf() * 2.3,
		"rx": (randf() - 0.5) * spin, "rz": (randf() - 0.5) * spin, "box": m.mesh.get_aabb(), "down": false})


## no one blow fells it before it has woken as far as it does on this floor: a last spark of its health holds until then
func colo_holds(e) -> bool:
	if colo == null or colo.dead or e != colo.e or colo.t >= colo.top: return false
	e.hp = maxf(e.hp, 1.0)
	return true


## it breaks apart: every block falls on its own (coloDie)
func _colo_die() -> void:
	var C = colo
	C.dead = true
	var e = C.e
	# where it fell: from the body, or (if the body is already gone) from where it last stood
	var ep := Vector2(e.x, e.z) if is_instance_valid(e) else Vector2(C.get("lx", g.player.x), C.get("lz", g.player.z))
	g.shake(1.2)
	for w in C.waves: w.m.queue_free()
	C.waves = []
	if C.has("beam"): C.beam.visible = false
	var list: Array = []
	var stack: Array = [C.g]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children(): stack.append(ch)
		if n is MeshInstance3D: list.append(n)
	for o in list:
		var xf: Transform3D = o.global_transform
		if o.name == "back":   # its shoulder plates and spines are one model but no one piece: they come down as stones
			var V: PackedVector3Array = o.mesh.get_faces()
			for i in 16:
				var b := _colo_rock(); b.material_override = o.get_surface_override_material(0)
				b.global_position = xf * V[randi() % V.size()]; _colo_loose(b, randf() * TAU, 6.0)
			o.hide(); continue
		o.get_parent().remove_child(o); add_child(o); o.global_transform = xf
		_colo_loose(o, atan2(xf.origin.z - ep.y, xf.origin.x - ep.x) + (randf() - 0.5), 3.0)
	for k in 2: g.add_chest(ep.x + (1.6 if k else -1.6), ep.y + 1.5, k)
	if colo_tier() >= 5: g.add_chest(ep.x, ep.y + 3.0, 1)
	g.stairs_sealed = false
	g.say_now("%s crumbles! The stairs are open." % DB.said(C.n), Color("#f6cf4e"))   # (its body may be gone already)
