extends Node3D
class_name Myth
## Rare things (Part 45):
## - Alpha monsters (RALPHA, rAlpha): one common monster in 12 is an Alpha: half again as strong, bigger, with red
##   eyes; twice the EXP and coins, and always a material
## - Water monsters (AQK, aquaSpawn, aquaTick): sharks, piranhas, eels, jellies, crabs, sea serpents and the Deep
##   Kraken live in the lakes and the sea and never leave the water
## - Mythical items (MYTH): Prismpaw (a sword that hurls bouncing star-cats), Zephyr Treads (boots that fly) and the
##   Riftcaller Wand (click to teleport); rare drops from bosses and chests
## - The Coin Cave (caveTick): from the Stair-Keep every 30 minutes, three waves, every kill drops double coins
## - Creative mode (creativeUI): F10. You can't be hurt; coins, potions, every kind of item, monsters and any floor

const ALPHA_CH := 0.08
const AQK := {"shark": {"n": "Reef Shark", "base": "spider", "ai": ["chase", 3.3], "h": 1.5, "d": 1.5, "s": 1.35},
	"piranha": {"n": "Razor Piranha", "base": "imp", "ai": ["scurry", 3.9], "h": 0.45, "d": 0.9, "s": 0.62},
	"eel": {"n": "Storm Eel", "base": "wisp", "ai": ["juke", 2.7], "h": 1.1, "d": 1.1, "s": 1.15, "el": "shock"},
	"jelly": {"n": "Drift Jelly", "base": "shroom", "ai": ["hover", 1.3], "h": 0.9, "d": 1.0, "s": 1.0, "el": "poison"},
	"crab": {"n": "Ironclaw Crab", "base": "spider", "ai": ["skitter", 2.6], "h": 2.0, "d": 1.2, "s": 1.05},
	"serpent": {"n": "Sea Serpent", "base": "imp", "ai": ["skirmish", 2.4], "h": 4.2, "d": 1.6, "s": 2.1, "elder": true},
	"kraken": {"n": "The Deep Kraken", "base": "golem", "ai": ["brute", 1.2], "h": 11.0, "d": 2.2, "s": 3.1, "elder": true}}
const MYTHS := {"prism": ["Prismpaw", "Main hand only. Each swing cuts in front of you and hurls three star-cats that bounce off walls up to five times, pierce through foes and leave a rainbow trail."],
	"sky": ["Zephyr Treads", "Hold jump to fly up for up to 8 seconds. Every second on the ground gives a second back. Every second in the air makes you 25% faster (up to +200%) until you land."],
	"rift": ["Riftcaller Wand", "Main hand only. Click to teleport to the spot you are looking at, up to 10 tiles away. 0.5 second recharge."]}
## the Special items, from the Creative page (SPIT, MYTH.meteor/storm/hole/magnet/lantern/cloak)
const SPECIAL := {"meteor": ["Meteor Gauntlet", "Main hand only. Click to call a burning meteor down on the spot you look at, up to 25 tiles away: 3× your best weapon's damage in a wide circle, and it burns. 1.2 second recharge."],
	"storm": ["Stormcaller Staff", "Main hand only. Click to throw lightning at the foe you aim at; it leaps from foe to foe, up to 8 of them, each hit for 1.6× your best weapon's damage. 0.7 second recharge."],
	"hole": ["Black Hole Orb", "Main hand only. Click to throw a black hole up to 14 tiles. For 2 seconds it drags every foe nearby into it, then collapses for 5× your best weapon's damage. 5 second recharge."],
	"magnet": ["Treasure Magnet", "Pulls potions, hearts, coins and dropped gear to you from up to 14 tiles away. Works while you wear it."],
	"lantern": ["Lantern of Truth", "Shows the whole dungeon floor on your map. Works while you wear it."],
	"cloak": ["Shadow Cloak", "Stand still and don't attack for a moment and you vanish: foes lose sight of you. Works while you wear it."]}
const CAVE_WAVES := [16, 22, 28]
const CAVE_REFRESH := 1800.0

var g
var aq_t := 1.3
var rip_t := 0.0
var fuel := 8.0                 # Zephyr Treads: seconds of flight left
var air_t := 0.0
var flying := false
var rift_cd := 0.0
var cave := {}                  # the Coin Cave while you're in it: {state, wave, queue, left, t, room}
var _aqm := {}
var sp_cd := {}                 # special weapons' recharges
var mets: Array = []            # falling meteors: {node, x, z, y, d}
var holes: Array = []           # black holes: {node, x, z, t, pulse, d}
var still_t := 0.0
var _lp := Vector2.INF
var _lantern_f := -1


# ---------------------------------------------------------------- alpha monsters

static func alpha_ok(e) -> bool:
	var m: Dictionary = e.m
	if m.get("boss", false) or m.get("guardian", false) or m.get("elder", false) or m.get("unique", false) or m.get("myth", false) or m.has("aq"): return false
	if e.ai == "spawner" or e.dormant or e.minion or m.get("body", "") == "spawner" or m.has("wyrm"): return false
	return true


## sometimes the monster that appears is an Alpha (rAlpha); force=true always
func alpha(e, force := false):
	if e == null or not alpha_ok(e) or (not force and randf() >= ALPHA_CH): return e
	e.set_meta("alpha", true)
	e.m = e.m.duplicate(); e.m.name = "Alpha " + str(e.m.name)
	e.hp *= 1.5; e.max_hp *= 1.5; e.dmg *= 1.5; e.cr *= 1.22
	if e.look:
		e.body_mesh.scale *= 1.22; e.look.alpha_eyes()
	elif e.body_mesh:
		e.body_mesh.scale *= 1.22
		var em := StandardMaterial3D.new(); em.albedo_color = Color("#ff2a1a"); em.emission_enabled = true; em.emission = Color("#ff2a1a"); em.emission_energy_multiplier = 3.0; em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for s in [-1.0, 1.0]:
			var ey := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.045; sm.height = 0.09; sm.radial_segments = 6; sm.rings = 3; ey.mesh = sm; ey.material_override = em
			ey.position = Vector3(s * 0.11, 0.72, 0.28); e.body_mesh.add_child(ey)
	return e


# ---------------------------------------------------------------- water monsters

func aqua_def(k: String) -> Dictionary:
	if _aqm.has(k): return _aqm[k]
	var A: Dictionary = AQK[k]
	var base: Dictionary = {}
	for m in DB.MONS:
		if m.body == A.base and not m.get("boss", false) and not m.get("elder", false) and str(m.get("el", "")) == "": base = m; break
	if base.is_empty(): base = DB.MONS[0]
	var d: Dictionary = base.duplicate(true)
	d.no = 6401 + AQK.keys().find(k); d.name = A.n; d.aq = k; d.el = A.get("el", ""); d.elder = A.get("elder", false)
	d.hp = float(base.hp) * A.h; d.dmg = float(base.dmg) * A.d; d.s = A.s; d.fly = false; d.minF = 1; d.c = "#3a8ab0"
	if k == "kraken": d.boss = true; d.kit = ["quake", "slam", "boulder"]; d.shot = "boss"; d.rate = 1.3
	if k == "crab": d.kit = ["single"]   # its own spit of water, not the spider body's web ("Webbed!" over and over)
	_aqm[k] = d
	return d


func aqua_spawn(k: String, x: float, z: float, lv: int):
	var f0: int = g.floor_n; g.floor_n = lv
	var e = g.spawn(aqua_def(k), x, z, k)   # the aq mark goes on before it is set down, so it is kept to the water
	g.floor_n = f0
	var A: Dictionary = AQK[k]
	e.ai = A.ai[0]; e.spd = float(A.ai[1]) * (1.1 if A.get("elder", false) else 1.0); e.fly = false
	e.set_meta("aq", k); e.set_meta("wild", true); e.set_meta("lv", lv); e.aggro = true
	if k == "kraken":
		g.guard = e; g.boss_fight = true; e.set_meta("krak", true)
		g.say("Something enormous stirs beneath you. THE DEEP KRAKEN rises!", Color("#7ad8ff")); g.shake(0.6); Sfx.play("rumble", 0.0)
	return e


func aqua_spot(p, r0: float, r1: float, big: bool):
	for t in 16:
		var a := randf() * TAU; var r := r0 + randf() * (r1 - r0)
		var x: float = p.x + cos(a) * r; var z: float = p.z + sin(a) * r
		var R := 2 if big else 1; var ok := true
		if SafeZone.near(g, x, z): continue   # not in the pond by a village
		for dz in range(-R, R + 1):
			for dx in range(-R, R + 1):
				if not g.wild.in_water(x + dx, z + dz): ok = false; break
			if not ok: break
		if ok: return Vector2(x, z)
	return null


func near_water(p, r: float) -> bool:
	for i in 28:
		var a := i / 28.0 * TAU; var d := r * (0.35 + (i % 4) * 0.22)
		if g.wild.in_water(p.x + cos(a) * d, p.z + sin(a) * d): return true
	return g.wild.in_water(p.x, p.z)


## spawn them near water; the more water, the more of them (aquaTick)
func aqua_tick(dt: float) -> void:
	if not g.in_wild or g.in_cave or Wild.deep: return
	var p = g.player
	rip_t -= dt
	if rip_t <= 0.0:
		rip_t = 0.7
		for e in g.enemies.duplicate():
			if not e.has_meta("aq"): continue
			if not e.has_meta("krak") and SafeZone.near(g, e.x, e.z):   # quiet ground (Lower Aldmoor's pond): it dives and swims off
				g.fx_ring(Vector3(e.x, 0.05, e.z), e.m.s, Color("#d8f0ff")); g.enemies.erase(e); e.queue_free(); continue
			if Vector2(e.x - p.x, e.z - p.z).length() < 26.0: g.fx_ring(Vector3(e.x, 0.05, e.z), e.m.s * 0.7, Color("#d8f0ff"))
	if g.guard != null and is_instance_valid(g.guard) == false: g.guard = null
	aq_t -= dt
	if aq_t > 0.0: return
	aq_t = 1.3
	var sea: bool = Wild.land_at(p.x, p.z) == "sea"; var swim: bool = p.swim
	if not swim and not near_water(p, 16.0): return
	if SafeZone.near(g, p.x, p.z): return   # none come while you stand on a settlement's quiet ground
	var tgt := (7 if sea else 5) if swim else 3
	var have: int = g.enemies.filter(func(e): return e.has_meta("aq") and e.hp > 0.0).size()
	if have >= tgt: return
	var lv := Wild.level_at(p.x, p.z); var r := randf(); var k: String
	var SA := StartArea.aqua(p.x, p.z)   # near Aldmoor: only small ones, and few (scripts/start_area.gd)
	if not SA.is_empty():
		if have >= int(SA.max): return
		k = str((SA.kinds as Array).pick_random())
		var P0 = aqua_spot(p, 12.0 if swim else 9.0, 26.0 if swim else 22.0, false)
		if P0 == null: return
		if k == "piranha":
			for i in mini(2, int(SA.max) - have): aqua_spawn(k, P0.x + (randf() - 0.5) * 1.2, P0.y + (randf() - 0.5) * 1.2, lv)
		else: aqua_spawn(k, P0.x, P0.y, lv)
		return
	if sea and swim and r < 0.035 and not g.enemies.any(func(e): return e.has_meta("krak")): k = "kraken"
	elif r < (0.16 if sea else 0.07): k = "serpent"
	elif r < 0.34: k = "shark"
	elif r < 0.5: k = "piranha"
	elif r < 0.66: k = "eel"
	elif r < 0.83: k = "jelly"
	else: k = "crab"
	var P = aqua_spot(p, 12.0 if swim else 9.0, 26.0 if swim else 22.0, k in ["kraken", "serpent"])
	if P == null: return
	if k == "piranha":
		for i in 3: aqua_spawn(k, P.x + (randf() - 0.5) * 1.2, P.y + (randf() - 0.5) * 1.2, lv)
	else: aqua_spawn(k, P.x, P.y, lv)


# ---------------------------------------------------------------- mythical items

func make(k: String) -> Dictionary:
	if SPECIAL.has(k): return make_special(k)
	var it: Dictionary
	match k:
		"sky":
			it = DB.make_gear("arm", 7, maxi(10, g.floor_n), "windboots")
			it.s.spd = float(it.s.get("spd", 0.0)) + 0.1
		"rift":
			it = DB.make_weapon(DB.weapon_by_name("Willow Wand") if DB.WEAPONS.any(func(w): return w.name == "Willow Wand") else DB.WEAPONS[0], maxi(10, g.floor_n), 7)
			it.dmg = 1.0; it.cd = 0.5; it.ench = []; it.mod = ""
		_:
			var sw: Dictionary = DB.WEAPONS[0]
			for w in DB.WEAPONS:
				if w.pat == "slash" and int(w.rar) >= 3: sw = w; break
			it = DB.make_weapon(sw, maxi(10, g.floor_n), 7)
			it.dmg = roundf(46.0 * (1.0 + (maxi(10, g.floor_n) - 1) * 0.12) * 2.4); it.cd = 0.42; it.pat = "slash"
	it.name = MYTHS[k][0]; it.myth = k; it.rar = 8; it.lock = true; it.desc = MYTHS[k][1]
	if it.cat == "atk": it.traits = []; it.ench = []; it.mod = ""   # a Mythical item is exactly itself
	else: it.mod = ""
	return it


func make_special(k: String) -> Dictionary:
	var it: Dictionary
	if k in ["magnet", "lantern", "cloak"]:
		it = DB.make_gear("trk", 7, maxi(10, g.floor_n))
	else:
		var want: String = {"meteor": "fist", "storm": "beam", "hole": "nova"}[k]
		var base: Dictionary = DB.WEAPONS[0]
		for w in DB.WEAPONS:
			if w.pat == want: base = w; break
		it = DB.make_weapon(base, maxi(10, g.floor_n), 7)
		it.dmg = 1.0; it.traits = []; it.ench = []
	it.mod = ""
	it.name = SPECIAL[k][0]; it.myth = k; it.rar = 9; it.lock = true; it.desc = SPECIAL[k][1]
	return it


## special weapons hit as hard as a multiple of your best ordinary weapon (spD)
func sp_dmg(mult: float) -> float:
	var b := 20.0; var p = g.player
	for w in p.hot + p.bag:
		if w is Dictionary and w.get("cat", "") == "atk" and int(w.get("rar", 0)) < 8: b = maxf(b, float(w.get("dmg", 0.0)))
	return b * mult * (1.0 + float(p.st.get("dmg", 0.0)))


func aim_point(maxD: float) -> Vector2:
	var p = g.player; var A: Vector3 = p.aim_dir()
	var hl := maxf(0.001, Vector2(A.x, A.z).length()); var d := maxD
	if A.y < -0.03: d = minf(maxD, (Player.EYE + p.jy) / -A.y * hl)
	var ux := A.x / hl; var uz := A.z / hl; var L := 0.0
	while L + 0.25 <= d and not g.dun.is_wall(p.x + ux * (L + 0.25), p.z + uz * (L + 0.25)): L += 0.25
	return Vector2(p.x + ux * L, p.z + uz * L)


func _orb(c: Color, r: float, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 2.0; mi.mesh = sm
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mi.material_override = m
	mi.position = at; add_child(mi); return mi


## a click with a Special weapon (XPAT.meteorg, stormw, holew)
func fire_special(w: Dictionary) -> bool:
	var k: String = w.get("myth", "")
	if not k in ["meteor", "storm", "hole"]: return false
	if float(sp_cd.get(k, 0.0)) > 0.0: return true
	var p = g.player
	match k:
		"meteor":
			var t := aim_point(25.0)
			mets.append({"node": _orb(Color("#ff7a20"), 0.6, Vector3(t.x, Wild.gy(t.x, t.y) + 7.0, t.y)), "x": t.x, "z": t.y, "y": 7.0, "d": sp_dmg(3.0)})
			g.fx_ring(Vector3(t.x, 0.05, t.y), 3.4, Color("#ff7a20")); sp_cd[k] = 1.2; Sfx.play("magic", -8.0, 0.7)
		"storm":
			var e = g.aim_target()
			if e == null: var t2 := aim_point(14.0); e = g.nearest(t2.x, t2.y, 4.0, [], false)
			if e == null: return true
			sp_cd[k] = 0.7
			var hitS: Array = []; var from := Vector3(p.x, Player.EYE - 0.3 + p.jy, p.z); var cur = e; var d := sp_dmg(1.6)
			for i in 8:
				if cur == null: break
				hitS.append(cur)
				var to := Vector3(cur.x, cur.eye_y(g.time), cur.z)
				g.fx_line(from, to, Color("#9fe0ff"))
				g.hit(cur, d, w, true); cur.slow = maxf(cur.slow, 1.0)
				from = to; cur = g.nearest(cur.x, cur.z, 6.0, hitS, false)
			Sfx.play("magic", -6.0, 1.4)
		"hole":
			var t3 := aim_point(14.0)
			holes.append({"node": _orb(Color("#0a0410"), 0.7, Vector3(t3.x, Wild.gy(t3.x, t3.y) + 1.0, t3.y)), "x": t3.x, "z": t3.y, "t": 2.0, "pulse": 0.0, "d": sp_dmg(5.0)})
			sp_cd[k] = 5.0; Sfx.play("magic", -6.0, 0.5)
	p.swing = 0.3
	return true


func special_tick(dt: float) -> void:
	for k in sp_cd: sp_cd[k] = float(sp_cd[k]) - dt
	var sw: Dictionary = {"cat": "atk", "name": "Special", "pat": "bolt", "elems": ["fire"], "traits": [], "dmg": 1.0, "rar": 9, "ench": [], "sock": [], "mod": ""}
	for M in mets.duplicate():
		M.y = float(M.y) - dt * 14.0
		M.node.position.y = Wild.gy(M.x, M.z) + float(M.y)
		if float(M.y) <= 0.3:
			for e in g.enemies.duplicate():
				if is_instance_valid(e) and not e.dormant and Vector2(e.x - M.x, e.z - M.z).length() < 3.4 + e.cr: g.hit(e, M.d, sw, true); e.burn = maxf(e.burn, 3.0)
			g.fx_ring(Vector3(M.x, 0.05, M.z), 3.4, Color("#ffd860")); g.shake(0.35); Sfx.play("rumble", -8.0)
			M.node.queue_free(); mets.erase(M)
	for H in holes.duplicate():
		H.t = float(H.t) - dt; H.pulse = float(H.pulse) - dt
		var sc := 1.0 + sin(g.time * 14.0) * 0.15 + (2.0 - float(H.t)) * 0.25; H.node.scale = Vector3.ONE * sc
		if float(H.pulse) <= 0.0: H.pulse = 0.35; g.fx_ring(Vector3(H.x, 0.05, H.z), 7.5, Color("#a040ff"))
		for e in g.enemies:
			if e.ai == "spawner" or e.dormant: continue
			var dx: float = H.x - e.x; var dz: float = H.z - e.z; var d := Vector2(dx, dz).length()
			if d < 7.5 and d > 0.3: var kk := minf(d, (2.5 if e.m.get("boss", false) else 7.0) * dt); g.dun.move(e, dx / d * kk, dz / d * kk, e.wall_r())
		if float(H.t) > 0.0: continue
		var sw2 := sw.duplicate(); sw2.elems = ["void"]
		for e in g.enemies.duplicate():
			if is_instance_valid(e) and Vector2(e.x - H.x, e.z - H.z).length() < 3.8 + e.cr: g.hit(e, H.d, sw2, true)
		g.fx_ring(Vector3(H.x, 0.05, H.z), 3.8, Color("#c070ff")); g.shake(0.4); Sfx.play("rumble", -6.0)
		H.node.queue_free(); holes.erase(H)
	# the trinkets that work on their own (specTick)
	var p = g.player
	if wearing("magnet"):
		for q in g.pickups:
			if q.kind in ["chest", "elevator", "dforge", "vault", "ore"] or not is_instance_valid(q.node): continue
			var dx2: float = p.x - q.x; var dz2: float = p.z - q.z; var d2 := Vector2(dx2, dz2).length()
			if d2 < 14.0 and d2 > 0.3: var k2 := minf(d2, 9.0 * dt); q.x += dx2 / d2 * k2; q.z += dz2 / d2 * k2; q.node.position.x = q.x; q.node.position.z = q.z
	if wearing("lantern") and not g.in_wild and not g.in_town and g.dun and g.dun.seen.size() > 0 and _lantern_f != g.floor_n: _lantern_f = g.floor_n; g.dun.seen.fill(1)
	var here := Vector2(p.x, p.z)
	var firing: bool = p.pad_fire or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	if here.distance_to(_lp) > 0.02 or firing: still_t = 0.0
	else: still_t += dt
	_lp = here
	if wearing("cloak") and still_t > 1.2:
		for e in g.enemies:
			if not e.m.get("boss", false): e.aggro = false


func hidden() -> bool: return wearing("cloak") and still_t > 1.2


func wearing(k: String) -> bool:
	for it in g.player.gear_list():
		if it is Dictionary and it.get("myth", "") == k: return true
	return false


## the Riftcaller: teleport to where you look, up to maxD tiles (blinkTo)
func blink(maxD: float) -> bool:
	var p = g.player; var A: Vector3 = p.aim_dir()
	var hl := maxf(0.001, Vector2(A.x, A.z).length())
	var d := maxD
	if A.y < -0.03: d = minf(maxD, (Player.EYE + p.jy) / -A.y * hl)
	var ux := A.x / hl; var uz := A.z / hl
	var L := 0.0
	while L + 0.1 <= d and not g.dun.collide(p.x + ux * (L + 0.1), p.z + uz * (L + 0.1), 0.28): L += 0.1
	if L < 0.3: Sfx.play("hurt", -18.0, 1.6); return false
	var x0: float = p.x; var z0: float = p.z
	p.x += ux * L; p.z += uz * L
	g.fx_ring(Vector3(x0, 0.05, z0), 1.0, Color("#40f0ff")); g.fx_ring(Vector3(p.x, 0.05, p.z), 1.3, Color("#1a0028"))
	Sfx.play("swing", -6.0, 1.6)
	p.inv = maxf(p.inv, 0.15)
	return true


## a click with a Mythical weapon: true if it was handled here (the Riftcaller)
func fire(w: Dictionary) -> bool:
	if fire_special(w): return true
	if w.get("myth", "") != "rift": return false
	if rift_cd > 0.0: return true
	if blink(10.0): rift_cd = 0.5
	return true


## after a Prismpaw swing: three bouncing star-cats
func prism(w: Dictionary, d: float) -> void:
	if w.get("myth", "") != "prism": return
	for k in 3: g._shot(w, (k - 1) * 0.25, 13.0, 99, 1.6, 0.12, d * 0.6, {"bounce": 5})


## the Zephyr Treads: hold Space to fly (flyTick)
func fly_max() -> float:
	return maxf(8.0 if wearing("sky") else 0.0, g.blades.fly() if g.blades else 0.0)


func fly_tick(dt: float) -> void:
	var p = g.player
	if fly_max() <= 0.0 or g.in_town:
		flying = false; fuel = minf(maxf(8.0, fly_max()), fuel + dt); return
	var space: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_physical_key_pressed(KEY_SPACE)
	fly_step(dt, space)


func fly_step(dt: float, space: bool) -> void:
	var p = g.player
	if space and fuel > 0.0 and not p.swim:
		flying = true
		fuel = maxf(0.0, fuel - dt)
		if p.jy <= 0.0: p.jy = 0.05
		p.vy = maxf(p.vy, 4.5)
	else:
		flying = false
		if p.jy <= 0.0: fuel = minf(maxf(8.0, fly_max()), fuel + dt)
	if p.jy > 0.0: air_t += dt
	else: air_t = 0.0


## how much faster you are, high up in the Treads
func spd_mul() -> float:
	return 1.0 + minf(2.0, air_t * 0.25) if fly_max() > 0.0 and g.player.jy > 0.0 else 1.0


func drop_boss(e) -> void:
	if randf() < 0.0005: g.add_pickup("item", e.x - 0.6, e.z + 0.6, {"it": make("prism")}); g.shake(0.6); g.say("A black aura... the boss dropped a MYTHICAL weapon: Prismpaw!", Color("#ff80c0"))
	if randf() < 0.01: g.add_pickup("item", e.x + 0.6, e.z - 0.6, {"it": make("sky")}); g.shake(0.6); g.say("Something special drops: the Zephyr Treads!", Color("#40f0ff"))


func on_chest(x: float, z: float) -> void:
	if randf() < 0.005: g.add_pickup("item", x - 0.5, z - 0.4, {"it": make("rift")}); g.say("Inside, wrapped in black cloth: the Riftcaller Wand!", Color("#b890ff"))


func on_kill(e) -> void:
	if e.has_meta("alpha"):
		Skills.give_xp(g, Skills.xp_for(g, e))   # twice the EXP
		g.drop_coins((3.0 + g.floor_n * 2.0), e.x, e.z)
		var lv: float = float(e.get_meta("lv", g.floor_n)); var bk: String = Wild.land_at(e.x, e.z) if g.in_wild else "plains"
		for i in (2 if randf() < 0.5 else 1):
			var m: Dictionary = g.craft.roll_mat(lv, bk if g.craft.WBASE.has(bk) else "plains")
			if g.craft.add_mat(m.id) > 0: g.say("The Alpha drops %s." % m.n, Color(m.get("c", "#ffd860")))
		g.life.alphas = int(g.life.get("alphas", 0)) + 1
	if e.has_meta("krak"):
		if g.guard == e: g.guard = null
		g.boss_fight = false
		g.say("The Deep Kraken sinks back into the black. Something glitters where it fell.", Color("#7ad8ff"))
		g.add_chest(e.x, e.z, 1)
	if e.m.get("boss", false): drop_boss(e)
	if not cave.is_empty() and e.has_meta("coin"): cave.left = maxi(0, int(cave.get("left", 0)) - 1)


# ---------------------------------------------------------------- the Coin Cave

func cave_ready() -> bool:
	return Time.get_unix_time_from_system() - float(g.prog.get("caveT", 0.0)) >= CAVE_REFRESH


func cave_mins() -> int:
	return maxi(1, ceili((CAVE_REFRESH - (Time.get_unix_time_from_system() - float(g.prog.get("caveT", 0.0)))) / 60.0))


func in_cave() -> bool: return g.in_cave and g.cave.get("coin", false)


func enter_cave() -> void:
	if not cave_ready(): g.say("The Coin Cave reopens in %d min." % cave_mins(), Color("#f6cf4e")); return
	g.prog.caveT = Time.get_unix_time_from_system()
	if g.stations.visible: g.stations.close()
	g._clear()
	if g.in_wild: g.leave_wild()
	if g.in_town: g.town.clear_town(); g.in_town = false
	g.dun = g.depths
	var lv: int = maxi(1, mini(g.best_floor, 60))
	# (its place in the world, for a sack and a save: outside the West Gate, as a dream's; it was the far corner of the map)
	g.in_cave = true; g.cave = {"coin": true, "bk": "plains", "lv": lv, "x": Realms.KX - 3.5, "z": Realms.KZ + 17.0}; g.floor_n = lv
	g.sky.enable(false)
	var B := {"n": "the Coin Cave", "wall": "#8a7040", "floor": "#a89060", "ceil": "#605030", "fog": "#120c04", "hemi": "#d8b060", "bodies": []}
	var env: Environment = g.env
	env.background_color = Color(B.fog); env.fog_light_color = Color(B.fog); env.ambient_light_color = Color(B.hemi); env.ambient_light_energy = 0.7; env.fog_depth_end = 16.0
	g.player.jy = 0.0; g.player.vy = 0.0; g.stairs_sealed = false
	g.dun.WH = 3.2
	g.dun.generate(); g.dun.compute_doors(); g.dun.build(B)
	var room: Dictionary = g.dun.rooms[0]
	for r in g.dun.rooms:
		if r.w * r.h > room.w * room.h: room = r
	g.player.x = room.cx + 0.5; g.player.z = room.cz + 0.5; g.player.pitch = 0.0
	cave = {"state": "active", "wave": 0, "queue": 0, "left": 0, "t": 2.0, "room": room}
	g.shake(0.4); Sfx.play("rumble", -4.0)
	g.say("The Coin Cave! Survive 3 waves. Every kill drops double coins.", Color("#f6cf4e"))
	g.play_music("fight_2_ambush")
	g.save_now()


func cave_tick(dt: float) -> void:
	if not in_cave():
		if not cave.is_empty() and cave.get("state", "") != "done": cave = {}
		return
	var C := cave
	if C.is_empty() or C.state != "active": return
	var p = g.player; var A: Dictionary = C.room
	var alive: int = g.enemies.filter(func(e): return e.has_meta("coin") and e.hp > 0.0).size()
	if int(C.queue) > 0 and alive < 16:
		var n: int = mini(int(C.queue), mini(16 - alive, 3))
		var pool: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= maxi(1, g.floor_n))
		for k in n:
			var q: Vector2 = g.dun.random_cell(A)
			for t in 20:
				if Vector2(q.x - p.x, q.y - p.z).length() > 2.6: break
				q = g.dun.random_cell(A)
			var e = alpha(g.spawn(pool.pick_random(), q.x, q.y)); e.aggro = true; e.set_meta("coin", true); e.set_meta("lv", g.floor_n)
		C.queue = int(C.queue) - n
	C.left = alive + int(C.queue)
	if alive == 0 and int(C.queue) == 0:
		C.t = float(C.t) - dt
		if float(C.t) <= 0.0:
			if int(C.wave) < 3:
				C.wave = int(C.wave) + 1; C.queue = CAVE_WAVES[int(C.wave) - 1]; C.t = 2.5
				g.say("Wave %d of 3: %d foes!" % [int(C.wave), CAVE_WAVES[int(C.wave) - 1]], Color("#ffb070")); g.shake(0.3)
			else:
				C.state = "done"
				for k in 2: g.add_chest(A.cx - 0.5 + k * 2, A.cz + 0.5, 1)
				Sfx.play("stairs"); g.shake(0.3)
				g.say("The Coin Cave is cleared! Grab the treasure, then press {key:use} by the light to go back up.", Color("#f6cf4e"))
				g.life.coincave = int(g.life.get("coincave", 0)) + 1
				g.save_now()


func coin_mul() -> float: return 2.0 if in_cave() else 1.0


func near_station():
	if not in_cave() or cave.get("state", "") != "done": return null
	var A: Dictionary = cave.room
	if Vector2(A.cx + 0.5 - g.player.x, A.cz + 0.5 - g.player.z).length() < 3.0: return {"key": "coinexit", "n": "go back up to Aldmoor"}
	return null


func leave_cave() -> void:
	cave = {}
	g.in_cave = false; g.cave = {}
	g.enter_town(false)


func draw_hud(h, V: Vector2) -> void:
	if in_cave() and not cave.is_empty():
		var t := "COIN CAVE · wave %d of 3 · %d left" % [int(cave.wave), int(cave.left)] if cave.state == "active" else Final.keys("COIN CAVE CLEARED · {key:use} by the light to go back up")
		h.draw_rect(Rect2(V.x / 2 - 260, 96, 520, 34), Color(0, 0, 0, 0.55))
		h._txt(Vector2(V.x / 2, 119), t, 18, Color("#f6cf4e"), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if g.blades and g.blades.main() != null: h._txt(Vector2(24, 122), g.blades.hud_txt(), 14, Color(Blades.K[g.blades.kind()].c))
	if g.spec and not g.over: g.spec.hud(h, V)   # the skill bar (Part 48)
	if fly_max() > 0.0 and not g.in_town:
		h._txt(Vector2(24, 104), ("Zephyr Treads" if wearing("sky") else "Flight") + ": %.1f s of flight%s" % [fuel, ("  ·  +%d%% speed" % roundi((spd_mul() - 1.0) * 100.0)) if spd_mul() > 1.0 else ""], 14, Color("#40f0ff"))


# ---------------------------------------------------------------- Creative mode

func creative() -> bool: return g.prog.get("creative", false) == true


func set_creative(v: bool) -> void:
	g.prog.creative = v
	g.say("Creative mode ON: you can't be hurt. {key:creative} opens the Creative page." if v else "Creative mode OFF.", Color("#7de07d"))


var crar := 5

func draw_creative(s0, R: Rect2, x: float, y: float) -> void:
	var on := creative()
	s0._txt(Vector2(x, y), "Creative mode", 24, Color("#7de07d"))
	s0._btn(Rect2(x + 230, y - 22, 220, 28), "Creative mode: " + ("ON" if on else "OFF"), "mycr", null, true, on)
	y += 22
	if not on:
		s0._wrap(Vector2(x, y + 10), "Turn it on to be unhurtable, take any item, spawn any monster and go to any floor. Achievements and records still count what you do.", 14, Color("#a8a2b4"), 900)
		return
	var acts := [["+10,000 coins", "coins"], ["Fill potions", "pot"], ["Kill all monsters", "kill"], ["Empty pack", "bag"], ["Floor +10", "floor"], ["Mythical items", "myth"], ["Special items", "special"]]
	for i in acts.size(): s0._btn(Rect2(x + i * 146, y + 6, 140, 28), acts[i][0], "mycx", acts[i][1])
	y += 50
	s0._txt(Vector2(x, y), "Items: pick a rarity, then a kind; one of them goes in your pack (%d/%d)" % [g.player.bag.size(), g.player.BAGMAX], 14, Color("#efe6d6")); y += 10
	for i in 8: s0._btn(Rect2(x + i * 112, y, 106, 24), DB.RN[i], "myrar", i, true, crar == i)
	y += 34
	var cats := {"atk": "A weapon", "arm": "Some armor", "trk": "A trinket"}
	for i in 3: s0._btn(Rect2(x + i * 112, y, 106, 26), cats.values()[i], "myitem", cats.keys()[i])
	y += 44
	s0._txt(Vector2(x, y), "Monsters: click one to spawn it in front of you", 14, Color("#efe6d6")); y += 8
	var L: Array = DB.MONS.filter(func(m): return m.body != "spawner")
	for i in mini(L.size(), 80):   # with a picture of each, as the original's creative menu has (Part 50)
		var r := Rect2(x + (i % 8) * 130, y + (i / 8) * 33, 126, 30)
		s0._btn(r, "", "myegg", i)
		s0.draw_texture_rect(Tex.monster(L[i]), Rect2(r.position + Vector2(2, 2), Vector2(26, 26)), false)
		s0._txt(r.position + Vector2(31, 19), UIKit.cut(str(L[i].name), 92, 11), 11, Color.WHITE)


func creative_act(s0, a: String, arg) -> void:
	var p = g.player
	match a:
		"mycr": set_creative(not creative())
		"myrar": crar = int(arg)
		"myitem":
			if p.bag.size() >= p.BAGMAX: s0.say("Your pack is full."); return
			p.bag.append(DB.make_item(crar, maxi(1, g.floor_n), arg)); Sfx.play("coin", -10.0)
		"myegg":
			var L: Array = DB.MONS.filter(func(m): return m.body != "spawner")
			var A: Vector3 = p.aim_dir(); var e = g.spawn(L[int(arg)], p.x + A.x * 3.0, p.z + A.z * 3.0); e.set_meta("lv", g.floor_n)
			if g.in_wild: e.set_meta("wild", true)
			s0.close()
		"mycx":
			match arg:
				"coins": p.coins += 10000
				"pot": p.potions = maxi(p.potions, 9)
				"kill":
					for e in g.enemies.duplicate():
						if not e.dormant: e.hp = 0.0; g.kill(e)
				"bag": p.bag = p.bag.filter(func(it): return it.get("lock", false))
				"floor":
					s0.close(); g.floor_n = maxi(1, g.floor_n) + 10
					if g.in_town: g.leave_town(g.floor_n)
					else: g.start_floor()
				"myth":
					for k in MYTHS: p.bag.append(make(k))
				"special":
					for k in SPECIAL: p.bag.append(make(k))
	g.save_now()


func tick(dt: float) -> void:
	if creative() and not g.over: g.player.hp = g.player.max_hp
	rift_cd -= dt
	special_tick(dt)
	aqua_tick(dt)
	fly_tick(dt)
	cave_tick(dt)
