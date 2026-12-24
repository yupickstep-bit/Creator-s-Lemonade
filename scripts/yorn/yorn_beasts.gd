class_name YornBeasts
extends Node3D
## The cocoons near you and the Great Beast (docs/Yornlands_Spec.md). The war knows where they are (YornWar, Y.c and Y.b); here they
## stand while you are near. A cocoon grows and glows as it ripens and ends before your eyes, whoever gets to it. The beast goes its own
## way until you come close or strike it, and is as hurt as you left it. What both leave is given here. Duskmane does not die of you: it
## goes down, and you can put a hand on it (the mount itself: scripts/mounts.gd). Numbers and words: data/yornlands.json, fight and loot.
## --yornbeaststest

const WIDE := 1.95    # half a beast's width on its way (6 m x 0.32): it just fits over a bridge, which is 4 m
const REACH := 44     # how far it looks for a way at a time, in steps of 2 m

var g
var y: Yornlands
var cocoons := {}     # cocoon id -> its Enemy (meta "cocoon" = the id)
var beast = null      # the Great Beast near you (meta "yb" = its id)
var b := {}           # ... as the war has it written down (Y.b itself: where it is and how hurt goes in there)
var born := false     # it climbs out of its cocoon: this once it may appear before your eyes
var fights := false   # it has turned on you
var down := -1.0      # Duskmane is on its knees, for so many seconds (below 0: it isn't)
var ridden := {}      # ... and bucks under you now (its row in Mounts.list)
var ends: Array = []  # the cocoons whose end you see: {n, s, how, t, bands, k}
# the way it goes
var way := PackedVector2Array()      # corner by corner
var found := PackedVector2Array()    # what the worker found
var job := -1
var sought := Vector2.INF            # the place that way leads to
var best := INF                      # how near it has come to it
var tries := 0
var mark := Vector2.INF              # where it was a moment ago: does it get on?
var mark_t := 0.0
var rest := 0.0
var spd0 := 0.0                      # its speed in a fight
var grace := 0.0                     # so long your being near doesn't trouble it
var off := 0.0                       # so long you have kept away from the fight
var look_t := 0.0
var plain := false                   # there is ground for it all the way to you
var note_t := 0.0
var shy_t := 0.0
var maul_t := 0.0
var idle0 := "idle"

static func F() -> Dictionary: return YornWar.D().fight
static func L() -> Dictionary: return YornWar.D().loot


func _ready() -> void: _ach.call_deferred()


func _exit_tree() -> void:
	if job >= 0: WorkerThreadPool.wait_for_task_completion(job); job = -1


func _ach() -> void:
	if g == null or g.get("quests") == null: return
	for a in L().achievements:
		if not g.quests.ACH.any(func(x): return x[0] == a[0]): g.quests.ACH.append([str(a[0]), str(a[1]), str(a[2]), str(a[3]), int(a[4])])


func tick(dt: float) -> void:
	var Y := y.war()
	_near_cocoons(Y)
	_see_ends(dt)
	_near_beast(Y, dt)


## you left the open (or went down a ladder): nothing of it stays here
func clear() -> void:
	for id in cocoons.keys(): _off(id)
	for q in ends: q.n.queue_free()
	ends = []; born = false
	_put_away()


# ---------------------------------------------------------------- what both need

## may it be set down there now? Only where you don't see it come, or so far off that it was always there
func _unseen(q: Vector2, d: float, near: float) -> bool: return d > near * 0.85 or g.veil.visible or not g.in_view(q.x, q.y)
## is the land there known? If not, a worker is on it
func _ground(q: Vector2) -> bool: return g.wild.has_ground(q.x - 8.0, q.y - 8.0, q.x + 8.0, q.y + 8.0)


func _spawn(m: Dictionary, x: float, z: float):
	var f0: int = g.floor_n; g.floor_n = maxi(1, Wild.level_at(x, z))
	var e = g.spawn(m, x, z); e.set_meta("lv", g.floor_n)
	g.floor_n = f0
	return e


## its health: so many of your strongest blows (Wyrm.boss_floor). A blow counts for no less than a plain one of this land, or
## whoever comes here with a wooden sword would be through in a minute as well
func _health(e, hits: float) -> void:
	e.max_hp = hits * float(F().plain) * int(e.get_meta("lv")); e.hp = e.max_hp
	g.wyrm.boss_floor(e, hits)


## where what it leaves falls: beside it, on your side
func _by(e, turn := 0.0) -> Vector2:
	var o := Vector2(g.player.x - e.x, g.player.z - e.z)
	var q := Vector2(e.x, e.z) + (o.normalized() if o.length() > 0.1 else Vector2.RIGHT).rotated(turn) * minf(o.length(), 2.4)
	return Vector2(e.x, e.z) if g.dun.is_wall(q.x, q.y) else q


func _pay(id: String) -> void:
	var m: Dictionary = g.craft.MATI[id]; var n: int = g.craft.add_mat(id)
	if n > 0: g.got(m.n, Color(DB.RC[mini(int(m.rar), 9)]), n)


func _item(q: Vector2, it: Dictionary) -> void: g.add_pickup("item", q.x, q.y, {"it": it})


# ---------------------------------------------------------------- cocoons

func _near_cocoons(Y: Dictionary) -> void:
	var C: Dictionary = F().cocoon; var p = g.player; var at := Vector2(p.x, p.z); var ids: Array = YornWar.gone.map(func(q): return int(q[0]))
	for c: Dictionary in Y.c:
		var id := int(c.id); var q := Vector2(float(c.x), float(c.z)); var d := at.distance_to(q); ids.append(id)
		if not cocoons.has(id):
			if d < float(C.near) and _unseen(q, d, float(C.near)) and _ground(q) and g.turn(): _stand(Y, c)
			continue
		var e = cocoons[id]
		if d > float(C.gone) or not is_instance_valid(e): _off(id); continue
		var k := _ripens(Y, c, e); var st := YornWar.stage(Y, c)
		if st > int(e.get_meta("told", 0)) and d < float(C.gather): e.set_meta("told", st); y.troops.gather(id, q.x, q.y, st)
		if st == 3 and beast == null and d < float(C.raid) and not e.has_meta("raid"):
			e.set_meta("raid", true); var n: Array = YornHolds.N().raid_n
			g.shattered.raid(q.x, q.y, randi_range(int(n[0]), int(n[1])), int(e.get_meta("lv")))
		var o := at - Vector2(e.x, e.z); var r: float = float(C.r) * k + p.RADIUS   # you can't walk through it
		if o.length() < r and p.jy < 2.0: o = o.normalized() * (r - o.length()); g.dun.move(p, o.x, o.y, p.RADIUS)
	for id in cocoons.keys():
		if not id in ids: _off(id)   # the war knows nothing of it any more (another save)


func _stand(Y: Dictionary, c: Dictionary) -> void:
	var C: Dictionary = F().cocoon
	var e = _spawn({"no": int(C.no), "name": C.n, "body": "golem", "boss": false, "s": float(C.s), "hp": 1.0, "c": C.c, "acc": C.acc, "el": "", "shot": "single", "rate": 9.0, "dmg": 1.0,
		"minF": 1, "fly": false, "elder": false}, float(c.x), float(c.z))
	e.inert = true; e.set_meta("cocoon", int(c.id)); _health(e, float(C.hits))
	cocoons[int(c.id)] = e
	_ripens(Y, c, e)


## taken up, unseen
func _off(id: int) -> void:
	var e = cocoons[id]; cocoons.erase(id)
	if is_instance_valid(e): g.enemies.erase(e); e.queue_free()
	y.troops.disperse(id)


## how far along it is, as you see it: one of five shapes, then bigger, brighter, its pulse quicker. Gives how big it is
func _ripens(Y: Dictionary, c: Dictionary, e) -> float:
	var C: Dictionary = F().cocoon; var r := YornWar.ripe(Y, c); var k := 5 if r >= float(C.last) else YornWar.stage(Y, c) + 1
	var jolt: float = e.get_meta("jolt", INF)
	if not e.has_meta("look"): _wear(e, k)
	elif g.time >= jolt: e.remove_meta("jolt"); e.flash = 0.3; _wear(e, k)
	elif jolt == INF and int(e.get_meta("look")) != k: e.set_meta("jolt", g.time + 0.35); _crumbs(e.x, e.z, 2.0)   # (the plates jump from shape to shape: they do so in dust and a flash, after a shudder)
	var s = e.get_node_or_null("shell")
	if s == null: return 1.0
	s.rotation.z = 0.02 * sin(g.time * 90.0) if e.has_meta("jolt") else 0.0
	s.scale = Vector3.ONE * lerpf(C.size[0], C.size[1], r) * float(C.great[c.k])
	_glow(s, lerpf(C.glow[0], C.glow[1], r) * (0.7 + 0.4 * sin(g.time * TAU / lerpf(C.beat[0], C.beat[1], r))) + e.flash * 6.0)
	return s.scale.x


func _crumbs(x: float, z: float, k: float, quiet := false) -> void: g.kit.play("slam", Vector3(x, 0.0, z), {"look": "stone", "k": k, "quiet": quiet})


func _wear(e, k: int) -> void:
	e.set_meta("look", k)
	var path := str(F().cocoon.model).format({"k": k})
	if not ResourceLoader.exists(path): return   # it has no model of its own: it keeps the old shape
	var s0 = e.get_node_or_null("shell"); var s: Node3D = load(path).instantiate()
	if s0 != null: s.scale = s0.scale; s.rotation.y = s0.rotation.y; e.remove_child(s0); s0.queue_free()
	else: s.rotation.y = atan2(e.x - g.player.x, e.z - g.player.z) + randf_range(-0.5, 0.5)   # it opens toward the side you come from
	s.name = "shell"; s.position.y = -float(e.m.s) * 0.5
	e.add_child(s); e.body_mesh.visible = false
	var mats: Array = []
	for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m = mi.get_active_material(i)
			if not m is BaseMaterial3D or not m.emission_enabled: continue
			m = m.duplicate(); m.emission = Color.WHITE; m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY; mi.set_surface_override_material(i, m)   # (its own, and its glow map alone shines)
			mats.append([m, m.emission_energy_multiplier])
	s.set_meta("mats", mats)
	var l := OmniLight3D.new(); l.name = "lamp"; l.light_color = Color(F().cocoon.acc); l.omni_range = 8.0; l.shadow_enabled = g.quality in ["full", "high"]; s.add_child(l)   # (with shadows it falls out through the cracks alone)
	var core = s.find_child("core", true, false); l.position = core.position if core != null else Vector3(0, 1.4, 0)   # (the model marks its heart)
	l.distance_fade_enabled = true; l.distance_fade_begin = 60.0; l.distance_fade_length = 20.0


func _glow(s: Node3D, k: float) -> void:
	for q in s.get_meta("mats", []): q[0].emission_energy_multiplier = float(q[1]) * k
	var l = s.get_node_or_null("lamp")
	if l != null: l.light_energy = k * k * float(F().cocoon.light)   # (a young one keeps it to itself)


## you broke it open
func _broken(e) -> void:
	var Y := y.war(); var id := int(e.get_meta("cocoon")); var c := YornWar.cocoon(Y, id); var T: Dictionary = L().cocoon
	var i := clampi(int(e.get_meta("look", 1)) - 1, 0, 4); var K: Dictionary = T.kinds[c.get("k", "common")]; var q := _by(e)
	for n in randi_range(int(T.hearts[i][0]), int(T.hearts[i][1])) + int(K.n): _pay("shattered.gemheart.%d" % clampi(int(T.best[i]) + int(K.t) - randi() % 2, 0, 4))
	g.drop_coins(float(T.coins[i]) * float(K.coins), q.x, q.y)
	_item(_by(e, 0.5), DB.make_item(int(T.gear[i]), int(e.get_meta("lv"))))
	if randf() < float(T.blade[i]) and not g.blades.too_early(): q = _by(e, -0.5); g.blades.drop("dead", q.x, q.y)
	g.say_now(T.say, Yornlands.PINK); Sfx.play("stairs")
	cocoons.erase(id); _end(e, "cut")
	YornWar.broke(Y, id, y.me()); y.court.broke_cocoon(); y.troops.disperse(id)


## the war is through with a cocoon: cut open (Varrowmark), sealed (Saelith), hatched, or gone dark. If it stands here, you see it
func gone(cid: int, how: String, x: float, z: float) -> void:
	var Y := y.war(); var e = cocoons.get(cid)
	if e == null or not is_instance_valid(e): return
	if how == "hatch" and beast == null and ridden.is_empty() and Y.b != null and int(Y.b.at) == int(Y.n): born = true; Y.b.x = x; Y.b.z = z   # (it had already walked on)
	cocoons.erase(cid); g.enemies.erase(e); _end(e, how); e.queue_free()
	y.troops.disperse(cid)


## what you see of its end. Its shell stays behind for a few seconds: broken open (cut, or hatched), in iron bands, or dead
func _end(e, how: String) -> void:
	if how in ["cut", "hatch"] and int(e.get_meta("look")) != 5: _wear(e, 5)   # (the last of its shapes is the open one)
	var n := Node3D.new(); n.position = Vector3(e.x, Wild.gy(e.x, e.z), e.z); add_child(n)
	var s = e.get_node_or_null("shell"); var k := 1.0
	if s != null: k = s.scale.y; s.reparent(n)
	else: s = e.body_mesh.duplicate(); n.add_child(s); s.visible = true; s.position.y = float(e.m.s) * 0.5   # (the old shape)
	var bands: Array = []; var at := Vector3(e.x, 0.1, e.z)
	if how == "sealed":
		for i in 3:
			var t := TorusMesh.new(); t.inner_radius = 0.95; t.outer_radius = 1.0; t.rings = 28; t.ring_segments = 6
			var mi := MeshInstance3D.new(); mi.mesh = t; mi.material_override = HouseKit.mat("world/iron", Color(0.5, 0.45, 0.42)); mi.position.y = (0.75 + 0.75 * i) * k; mi.rotation = Vector3(0.1 * (i - 1), i, 0.08); n.add_child(mi); bands.append(mi)
	ends.append({"n": n, "s": s, "how": how, "t": 0.0, "bands": bands, "k": k})
	var big := how == "hatch"
	g.fx_ring(at, 7.0 if big else 3.5, Yornlands.PINK if how != "sealed" else Color("#9aa0b0")); _crumbs(e.x, e.z, 2.6 if big else 1.8, true)
	if big: g.shake(1.1); Sfx.play("rumble", 0.0)
	Sfx.play_at("fight", "blast_big" if big else "crack", n.position + Vector3.UP, 0.0, 0.8, 90.0)


func _see_ends(dt: float) -> void:
	var stay := float(F().cocoon.stay)
	for q in ends.duplicate():
		var t: float = q.t; q.t = t + dt
		var dim := maxf(0.0, 1.0 - t / (2.4 if q.how == "dark" else 0.9))   # its light goes out: in a blaze as it hatches, flickering if it only goes dark
		_glow(q.s, dim * (2.4 if q.how == "hatch" else 0.35 if q.how == "dark" and fmod(t, 0.37) < 0.14 else 1.0))
		if q.how == "dark": q.s.rotation.z = 0.12 * smoothstep(0.6, 2.4, t)
		for i in q.bands.size(): q.bands[i].scale = Vector3(1.0, 3.4, 1.0) * q.k * lerpf(3.4, 1.55 - 0.15 * i, smoothstep(0.15 * i, 0.7 + 0.15 * i, t))   # the bands draw tight
		if t > stay: q.n.position.y -= dt * 1.6
		if t <= stay and q.t > stay: _crumbs(q.n.position.x, q.n.position.z, 1.5, true)
		if t > stay + 2.5: ends.erase(q); q.n.queue_free()


# ---------------------------------------------------------------- the Great Beast

func _near_beast(Y: Dictionary, dt: float) -> void:
	if not ridden.is_empty(): _bucks(Y); return
	if beast != null and (not is_instance_valid(beast) or not is_same(Y.b, b)): _put_away()   # (the war knows another now: another save)
	var p = g.player; var you := Vector2(p.x, p.z)
	if beast == null:
		if Y.b == null: born = false; return
		var q := Vector2(float(Y.b.x), float(Y.b.z)); var far := q.distance_to(you); var near := float(YornWar.D().beast.near)
		if far < near and (born or _unseen(q, far, near)) and _ground(q) and g.turn(): wake(str(Y.b.id), q.x, q.y)
		return
	var e = beast; var d := you.distance_to(Vector2(e.x, e.z)); var B := YornWar.beast_d(b.id)
	b.x = e.x; b.z = e.z
	if down >= 0.0: _kneels(dt, d); return
	note_t -= dt; grace -= dt
	if note_t <= 0.0: note_t = 1.0; b.hp = e.hp / e.max_hp
	if B.get("tame", false) and e.hp <= e.max_hp * float(YornWar.D().beast.subdue): _kneel(); return
	if d > float(F().far): _put_away(); return
	var struck: bool = e.pz_t < 1.0 if e.sk_on == 1 else e.flash > 0.0 and g.powers.yours(e)   # (by you: Strikes.struck)
	if fights: _in_fight(dt, d, you, struck)
	elif struck or (grace <= 0.0 and d < float(F().shy if B.ways == "shy" else F().meet)): _turns()
	else: _walks(dt, Y, B)
	if e.ai == "colo": e._settle(dt, g, g.time, b.x, b.z)   # (among tents it is moved from here: _tread)


## set down as a monster. Out of a cocoon near you, or where the war has it; if the war has none, it has this one now
func wake(id: String, x: float, z: float):
	var Y := y.war()
	if Y.b == null: YornWar.hatch(Y, {"x": x, "z": z, "k": "common"}, id)
	if str(Y.b.id) != id: return null
	_put_away()
	b = Y.b; b.x = x; b.z = z
	var e = _spawn(mon(id), x, z); e.set_meta("yb", id)
	g.strikes.ask(e)
	_health(e, float(F().hits) * float(e.m.hp) / float(F().mid)); e.hp = e.max_hp * clampf(float(b.get("hp", 1.0)), 0.02, 1.0)
	e.aggro = true; e.pz_t = 99.0; e.cd = 3.0; spd0 = e.spd; grace = 2.5; note_t = 0.0; rest = 1.5 if born else 0.0; maul_t = float(F().maul[0]) * 0.5
	beast = e; YornWar.beast_live = true; _stays(e)
	if born: born = false; g.dust(x, z, 20)
	return e


## away with it. The war has it again, where it stands and as hurt as it is
func _put_away() -> void:
	YornWar.beast_live = false; fights = false; _new_way(); rest = 0.0
	if not ridden.is_empty():
		b.hp = float(F().down.hp)
		if is_same(g.mounts.ride.get("w"), ridden): g.mounts.dismount(true)   # (down a ladder: it doesn't come along)
		g.mounts._remove(ridden); ridden = {}
	if beast != null:
		if is_instance_valid(beast):
			b.x = beast.x; b.z = beast.z; b.hp = float(F().down.hp) if down >= 0.0 else clampf(beast.hp / beast.max_hp, 0.02, 1.0)
			_unguard(); g.enemies.erase(beast); beast.queue_free()
		y.drop(self)
	beast = null; b = {}; down = -1.0


func _unguard() -> void:
	if is_same(g.guard, beast): g.guard = null; g.boss_fight = false


# ---------------------------------------------------------------- it fights you

func _turns() -> void:
	fights = true; off = 0.0; _new_way(); beast.spd = spd0; beast.cd = 1.2
	g.say_now(F().say[b.id], Color(beast.m.c).lightened(0.35)); g.shake(0.5); beast.voice("alert")


func _in_fight(dt: float, d: float, you: Vector2, struck: bool) -> void:
	var e = beast; var lose: Array = F().lose
	if not is_instance_valid(g.guard): g.guard = e; g.boss_fight = true   # the bar at the top, the music, no travelling off
	off = 0.0 if struck or d < float(F().meet) else off + dt
	if off > float(lose[1]) or (off > 3.0 and d > float(lose[0])): fights = false; _unguard(); _new_way(); rest = 2.0; return
	if e.ai == "colo":   # it was walking through a stronghold: at you through the tents, until it has room to stand
		if g.dun.collide(e.x, e.z, e.wall_r()): _tread(dt, you, spd0); return
		_solid()
	if Strikes.busy(e) or e.stag > 0.0: mark = Vector2.INF; return
	# straight at you where there is ground all the way: its own mind does that. Else round by the bridges: it doesn't stand at an edge and look over
	look_t -= dt
	if look_t <= 0.0:
		look_t = 0.4; plain = d < 14.0; var at := Vector2(e.x, e.z)
		for i in range(1, int(d - 3.0)): plain = plain and not g.dun.collide(lerpf(at.x, you.x, i / d), lerpf(at.y, you.y, i / d), e.wall_r() - 0.1)
	if plain or d < 4.0: _new_way(); return
	if rest > 0.0: rest -= dt; return
	if _go(dt, you, 4.0, spd0): e.led = Vector2.INF; rest = 4.0; _new_way()   # you stand where it can't come


# ---------------------------------------------------------------- it goes its own way

func _walks(dt: float, Y: Dictionary, B: Dictionary) -> void:
	var e = beast; var at := Vector2(e.x, e.z); var hold := YornHolds.at(e.x, e.z); var M: Array = F().maul
	e.aggro = true   # (not awake, it would stand there and heal)
	if hold != "" and Y.o[hold].own != "":
		maul_t += dt
		if maul_t >= float(M[0]):
			maul_t = 0.0; YornWar.maul(Y, hold, float(M[1])); g.dust(e.x, e.z, 16); g.shake(0.4)
			if e.look != null: e.look.play_once("attack")
	else: maul_t = float(M[0]) * 0.5
	if y.troops.mark(e) != Vector2.INF and (e.ai != "colo" or not g.dun.collide(e.x, e.z, e.wall_r())): _solid(); e.spd = spd0; _new_way(); return   # soldiers: it fights them, with its own attacks
	e.cd = maxf(e.cd, 3.0)   # it isn't after you
	if B.ways == "shy": _shies(dt, at)
	if rest > 0.0: rest -= dt; _stays(e); return
	if _go(dt, Vector2(float(b.tx), float(b.tz)), 10.0, float(B.speed), B.ways == "camps"):
		rest = randf_range(float(F().rest[0]), float(F().rest[1])); YornWar.beast_goal(Y); _new_way()


## Duskmane keeps away from you and from soldiers
func _shies(dt: float, at: Vector2) -> void:
	shy_t -= dt
	if shy_t > 0.0: return
	shy_t = 3.0
	var K: Array = F().keep; var o := Vector2.ZERO; var L0: Array = [[Vector2(g.player.x, g.player.z), float(K[0])]]
	for u in y.troops.units: L0.append([Vector2(u.x, u.z), float(K[1])])
	for q in L0:
		if at.distance_to(q[0]) < q[1]: o += q[0].direction_to(at)
	if o == Vector2.ZERO: return
	for t in 5:
		var q := at + o.normalized().rotated((t - 2) * 0.5) * 90.0; q = YornWar.open_near(q.x, q.y, 0.0, 30.0)
		if q != Vector2.INF and q.distance_to(L0[0][0]) > at.distance_to(L0[0][0]): b.tx = q.x; b.tz = q.y; rest = 0.0; _new_way(); return


func _stays(e) -> void: e.led = Vector2(e.x, e.z) + Vector2(sin(e.yaw), cos(e.yaw)) * 0.5   # it stands, and looks where it looked


func _new_way() -> void: way = PackedVector2Array(); best = INF; tries = 0; mark = Vector2.INF; sought = Vector2.INF


## a step on the way to a place. True: it is within `close` metres of it, or can come no nearer. thru: tents and palisades don't stop it
func _go(dt: float, to: Vector2, close: float, pace: float, thru := false) -> bool:
	var e = beast; var at := Vector2(e.x, e.z)
	_stays(e)
	if job >= 0 and WorkerThreadPool.is_task_completed(job):
		WorkerThreadPool.wait_for_task_completion(job); job = -1
		if sought.distance_to(to) < 8.0: way = found; mark = Vector2.INF
	while not way.is_empty() and at.distance_to(way[0]) < 0.6: way.remove_at(0)
	if job < 0 and (way.is_empty() or sought.distance_to(to) > 8.0):
		if way.is_empty() and at.distance_to(to) < close: return true
		if sought.distance_to(to) > 8.0: best = INF; tries = 0
		if at.distance_to(to) < best - 8.0: best = at.distance_to(to); tries = 0
		tries += 1
		if tries > 3: return true
		_seek(at, to, thru)
	if way.is_empty(): return false
	var u := at.direction_to(way[0])
	if not _ground(at + u * 8.0): return false   # the land ahead is being made
	mark_t -= dt
	if mark == Vector2.INF: mark = at; mark_t = 2.0
	elif mark_t <= 0.0:
		var on := at.distance_to(mark) > pace * 0.8; mark = Vector2.INF
		if not on: way = PackedVector2Array(); return false   # something stands in its way: it looks for another
	if thru and (_camp(at) or _camp(at + u * 4.0)): _tread(dt, way[0], pace); return false
	_solid()
	e.spd = pace / (float(e.sk_row.get("run", 1.0)) if e.sk_on == 1 and at.distance_to(Vector2(g.player.x, g.player.z)) > 4.0 else 1.0)
	e.led = way[0] + u * 1.5   # (Enemy.tick stops a metre and a half short of where it is led)
	return false


## the ground of an outpost, and a body's width round it
func _camp(q: Vector2) -> bool:
	return Realms.camps.any(func(C): return not YornWar.is_cap(C.id) and Vector2(C.x + 0.5, C.z + 0.5).distance_to(q) < YornHolds.radius(C.id) + 3.0)


## through tents and palisades as if they were grass: nothing there holds it, so it is moved from here (Enemy.tick leaves a "colo" to its script).
## It turns first and then walks: a step to the side looks like sliding
func _tread(dt: float, to: Vector2, pace: float) -> void:
	var at := Vector2(beast.x, beast.z); var askew := absf(angle_difference(beast.yaw, atan2(to.x - at.x, to.y - at.y)))
	at = at.move_toward(to, pace * dt * clampf(1.4 - askew, 0.0, 1.0))
	beast.ai = "colo"; beast.x = at.x; beast.z = at.y; beast.led = to


func _solid() -> void:
	if beast.ai == "colo": beast.ai = DB.AI[beast.m.body][0]; beast.led = Vector2.INF


func _seek(at: Vector2, to: Vector2, thru: bool) -> void:
	var T := {}; var shut: Array = []; var open: Array = []; var R := REACH * 2.0 + 8.0
	for cj in range(floori((at.y - R) / Wild.CH), floori((at.y + R) / Wild.CH) + 1):
		for ci in range(floori((at.x - R) / Wild.CH), floori((at.x + R) / Wild.CH) + 1):
			var k := Wild.chunk_key(ci, cj)
			if g.wild.data.has(k): T[k] = g.wild.data[k].tiles
	for C in Realms.camps:
		var q := Vector2(C.x + 0.5, C.z + 0.5); var r := YornHolds.radius(C.id) + 3.0
		if thru and not YornWar.is_cap(C.id): open.append(Vector3(q.x, q.y, r))
		elif not fights and at.distance_to(q) > r + 3.0: shut.append(Vector3(q.x, q.y, r + 3.0))   # it goes round a stronghold (one it stands in doesn't hold it)
	sought = to
	job = WorkerThreadPool.add_task(func(): found = find_way(at, to, T, shut, open), true)


## a way over the plateaus for a body as wide as a beast, as its corners; to as near as it gets if there is none. Arithmetic only: a
## worker does it. It steps 2 m at a time, so there is a line of steps along the middle of every bridge. T: the tiles of the land that
## is known (chunk key -> tiles), of the rest only the chasms are. shut, open: circles (x, z, r) it keeps out of, or that can't stop it
static func find_way(from: Vector2, to: Vector2, T: Dictionary, shut := [], open := []) -> PackedVector2Array:
	var c := Vector2i((from / 2.0).round()) - Vector2i.ONE * REACH; var side := REACH * 2 + 1   # its first step, steps a side
	var o := c * 2 - Vector2i.ONE * 2; var n := side * 2 + 2   # the first tile, tiles a side
	var near := func(q: Vector3) -> bool: return Vector2(q.x, q.y).distance_to(from) < REACH * 3.0 + q.z
	shut = shut.filter(near); open = open.filter(near)
	# how many tiles it can't stand on lie north-west of each tile: any square is then counted in four looks
	var S := PackedInt32Array(); S.resize((n + 1) * (n + 1))
	var key := -1; var D = null; var pits := {}
	for j in n:
		var z := o.y + j; var row := 0
		for i in n:
			var x := o.x + i; var k := Wild.chunk_key(x / Wild.CH, z / Wild.CH); var bad: bool
			if k != key: key = k; D = T.get(k)
			if D != null: var t: int = D[(z % Wild.CH) * Wild.CH + x % Wild.CH]; bad = t in Wild.SOLID or t == Wild.T_CHASM
			else:
				var q := Vector2i(x >> 2, z >> 2)
				if not pits.has(q): pits[q] = Wild.sp_f(q.x, q.y) == 1
				bad = pits[q]
			bad = bad or Interiors.wild.has(z * Wild.WSIZE + x)
			if bad and not open.is_empty(): bad = not open.any(func(q): return Vector2(q.x - x, q.y - z).length() < q.z)
			row += int(bad); S[(j + 1) * (n + 1) + i + 1] = S[j * (n + 1) + i + 1] + row
	var fits := func(q: Vector2) -> bool:
		var x0 := floori(q.x - WIDE) - o.x; var x1 := floori(q.x + WIDE) - o.x + 1; var z0 := floori(q.y - WIDE) - o.y; var z1 := floori(q.y + WIDE) - o.y + 1
		if x0 < 0 or z0 < 0 or x1 > n or z1 > n: return false
		return S[z1 * (n + 1) + x1] - S[z0 * (n + 1) + x1] - S[z1 * (n + 1) + x0] + S[z0 * (n + 1) + x0] == 0 and not shut.any(func(s): return Vector2(s.x, s.y).distance_to(q) < s.z)
	var G := AStarGrid2D.new(); G.region = Rect2i(0, 0, side, side); G.cell_size = Vector2(2, 2); G.offset = Vector2(c * 2)
	G.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; G.update()
	var a := Vector2i.ONE * REACH; var bd := INF
	for j in side:
		for i in side:
			var q := Vector2(c.x + i, c.y + j) * 2.0; var ok: bool = fits.call(q)
			if not ok: G.set_point_solid(Vector2i(i, j))
			elif q.distance_to(from) < minf(bd, 4.0): bd = q.distance_to(from); a = Vector2i(i, j)   # where it starts: the nearest step it can stand on
	G.set_point_solid(a, false)
	var P := G.get_point_path(a, Vector2i((to / 2.0).round() - Vector2(c)).clamp(Vector2i.ZERO, Vector2i.ONE * (side - 1)), true)
	# only its corners: straight on as far as the body fits
	var out := PackedVector2Array(); var at := from; var k := 0
	while k < P.size():
		var e := k
		while e + 1 < P.size() and e - k < 30:
			var len := at.distance_to(P[e + 1]); var ok := true
			for s in range(1, ceili(len) + 1):
				if not fits.call(at.lerp(P[e + 1], minf(1.0, s / len))): ok = false; break
			if not ok: break
			e += 1
		out.append(P[e]); at = P[e]; k = e + 1
	return out


# ---------------------------------------------------------------- it dies, or it doesn't

func on_kill(e) -> void:
	if e.has_meta("cocoon"): _broken(e)
	elif beast != null and is_same(e, beast): _slain(e)


func _slain(e) -> void:
	var Y := y.war(); var id := str(b.id); var B: Dictionary = YornWar.D().beast; var lv := int(e.get_meta("lv")); var q := _by(e)
	_unguard(); g.say_now(DB.said(e.m.name) + " has fallen!", Color("#ffdf6b"))
	_pay("yorn.gemheart." + id)
	g.drop_coins(float(B.coins), q.x, q.y)
	_item(_by(e, 0.5), DB.make_item(randi_range(int(L().gear[0]), int(L().gear[1])), lv))
	if randf() < float(B.piece): _item(_by(e, -0.5), piece(id, lv))
	var r := randf(); q = _by(e, 1.0)
	if not g.blades.too_early():
		for k in B.blades:   # one roll for all three; whoever has every Honor Blade gets the next best
			if r < float(k[1]) and g.blades.drop(str(k[0]), q.x, q.y) != null: break
			r = maxf(0.0, r - float(k[1]))
	beast = null; b = {}; fights = false; _new_way()
	YornWar.beast_done(Y, false, y.me()); _all_met(Y)


## all six slain or tamed: news, once, and an achievement
func _all_met(Y: Dictionary) -> void:
	if not YornWar.all_beasts(Y) or int(g.life.get("yornsix", 0)) > 0: return
	g.quests.life_set("yornsix", 1); YornWar.note(Y, "allbeasts", {"p": y.me()})


## would it die of this? Duskmane doesn't, however hard the blow (Game.kill asks)
func yields(e) -> bool:
	if beast == null or not is_same(e, beast) or not YornWar.beast_d(b.id).get("tame", false): return false
	if down < 0.0: _kneel()
	return true


## Duskmane goes down: nothing strikes it or aims at it now, and it strikes nothing
func _kneel() -> void:
	var e = beast; var K: Dictionary = F().down
	g.strikes.stop(e); e.hp = maxf(1.0, e.max_hp * float(YornWar.D().beast.subdue)); e.burn = 0.0; e.pT = 0.0; e.stunT = 0.0; e.flash = 0.0; e.led = Vector2.INF; e._set_look(Color.WHITE, 0.0)
	_unguard(); fights = false; _new_way(); g.enemies.erase(e)
	down = float(K.secs); idle0 = _idles("subdued")
	y.stations.append({"own": self, "key": "duskmane", "n": "Duskmane", "x": e.x, "z": e.z, "camp": "", "node": e, "ask": "put a hand on Duskmane", "go": _hand, "r": float(K.r)})
	for w in g.mounts.list:
		if Vector2(w.x - e.x, w.z - e.z).length() < 12.0: w.flee = 5.0   # (whatever grazes beside it would be the one you reach for)
	g.say_now(F().say.down, Color(e.m.c).lightened(0.35))


func _kneels(dt: float, d: float) -> void:
	beast._settle(dt, g, g.time, beast.x, beast.z)
	down -= dt
	if down > 0.0 and d < 60.0: return
	var e = beast; down = -1.0; y.drop(self)
	e.hp = e.max_hp * float(F().down.hp); e.aggro = true; e.pz_t = 99.0; grace = 15.0; rest = 0.0; shy_t = 0.0; note_t = 0.0
	g.enemies.append(e); _idles(idle0); g.say_now(F().say.up, Color(e.m.c).lightened(0.35))


## another clip to stand with; the one it had
func _idles(clip: String) -> String:
	var lk = beast.look
	if lk == null or not lk._has(clip): return idle0
	var was := str(lk.C.get("idle", "idle")); lk.C.idle = clip; lk._set_loops(); lk.cur = ""; lk.once_t = 0.0
	return was


## you put a hand on it: if a stable of yours has room, it lets you on, and bucks like any other (Mounts). It is yours when it stands there
func _hand() -> void:
	var M = g.mounts
	if not M.room("horse") and not M.room("beast"):
		down = maxf(down, 60.0); g.say_now(F().say.full if M.rhc().stab.values().any(func(q): return bool(q)) else F().say.none); return
	if M.riding(): M.dismount(true)
	var e = beast; beast = null; down = -1.0; y.drop(self); e.queue_free()
	ridden = M.add(Mounts.roll("duskmane", {"name": "Duskmane", "size": 1.25}), e.x, e.z)
	M.mount(ridden, true)


## under you, or it has thrown you and runs. Yours once it stands in your stable (Mounts.tame_done); lost out of sight it is the war's again
func _bucks(Y: Dictionary) -> void:
	b.x = ridden.x; b.z = ridden.z
	if ridden.mine: ridden = {}; b = {}; YornWar.beast_done(Y, true, y.me()); _all_met(Y)
	elif not g.mounts.list.any(func(w): return is_same(w, ridden)): _put_away()


# ---------------------------------------------------------------- what they are

## the Great Beasts' yornhearts: what the best of the others does, stronger, in each one's own element (Craft._ready calls this, before a save is read)
static func setup_mats(craft) -> void:
	var H: Dictionary = L().heart
	for id in L().hearts:
		var k := "yorn.gemheart." + str(id); var B := YornWar.beast_d(id)
		if craft.MATI.has(k): continue
		var m: Dictionary = craft.MATI[H.like].duplicate(true)
		m.merge({"id": k, "n": L().hearts[id], "b": "yorn", "t": int(H.t), "rar": int(H.rar), "lv": int(H.lv), "c": B.c, "el": B.el, "no": craft.MATS.size() + 1}, true)
		craft.MATS.append(m); craft.MATI[k] = m


## the piece of Wardplate that was on a beast: always the same one, with the same name
static func piece(id: String, lv: int) -> Dictionary:
	var P: Dictionary = L().pieces[id]; var N: Dictionary = L().piece
	var it: Dictionary = DB.make_gear(P.cat, int(N.rar), maxi(lv, int(N.lv)), P.base)
	for k in it.s: if k in N.flat: it.s[k] = float(it.s[k]) * float(N.k)
	for k in P.add: it.s[k] = float(it.s.get(k, 0.0)) + float(P.add[k])
	it.name = P.n; it.mod = ""; it.lock = true; it.custom = "yorn"
	return it


## a Great Beast as a monster (its attacks: data/foes, by its name or by the model it wears). No more than 6 m of it counts
## for walls and blows, or it could not cross the land's bridges; it is drawn at its own size (`drawn`)
static func mon(id: String) -> Dictionary:
	var B: Dictionary = YornWar.beast_d(id); var F: Dictionary = YornWar.D().fight
	var m := {"no": int(F.no) + YornWar.D().beasts.keys().find(id), "name": B.n, "boss": true, "elder": false, "minF": 1, "s": float(F.s), "hp": float(B.hp), "dmg": float(B.dmg), "el": B.el, "c": B.c,
		"acc": B.c, "shot": "boss", "rate": 1.15, "fly": false, "kit": []}
	m.merge(F.mons[id], true)
	return m
