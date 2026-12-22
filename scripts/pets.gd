class_name Pets
extends Node3D
## A pet (port of the original's PETS / petTick / petXP): a Wisp that zaps foes from range, a Wolf that pounces
## and bites hard, or a Bat that darts in with many quick hits. It goes a few steps ahead of you and to one side,
## where you can see it, keeps out of walls (Dungeon.move), runs at whatever is fighting you, fights beside you
## (never in Aldmoor), and grows a level every few kills, up to level 20. The Stablemaster in Aldmoor sells them.

const PETS := {
	"wisp": {"n": "Wisp", "d": "floats beside you and zaps foes with magic from range", "cd": 1.1, "rng": 6.0, "mult": 1.0, "c": "#9fe4ff"},
	"wolf": {"n": "Wolf", "d": "pounces on foes that come close and bites hard", "cd": 0.85, "rng": 2.8, "mult": 1.7, "c": "#d0c0a0"},
	"bat": {"n": "Bat", "d": "darts at foes with many quick, light hits", "cd": 0.42, "rng": 5.0, "mult": 0.42, "c": "#c09ae8"},
}
const MAXL := 20
const FOLLOW := Vector2(1.1, 4.0)   # where it walks: a little to your right and ahead (past Tactics' 3 m aim cone, between your hands in view)
const ENGAGE_R := 9.0               # a foe fighting you this close: the pet goes for it
const BODY_R := 0.25                # its size against walls

var g
var node: Node3D = null
var R := {}          # the pet's body: {root, pk} for the art-pack model (PackBeast), or a small Mounts model if it has none
var wings: Array = []
var kind := ""
var px := INF
var pz := 0.0
var py := 0.0
var cd := 0.0
var lunge := 0.0
var lx := 0.0
var sunk := 0.0      # how deep it swims
var lz := 0.0
var x: float:   # Dungeon.move / free_spot move a body by its x and z
	get: return px
	set(v): px = v
var z: float:
	get: return pz
	set(v): pz = v


func pet():
	var P = g.prog.get("pet")
	return P if P is Dictionary and PETS.has(P.get("kind", "")) else null


func price() -> int:
	return roundi(150.0 * g.stations.shop_f())


func buy(k: String) -> String:
	var p = g.player
	var cur = pet()
	if cur != null and cur.kind == k: return "Your %s is already with you." % PETS[k].n
	var c := price()
	if p.coins < c: return "Not enough coins."
	p.coins -= c
	g.prog.pet = {"kind": k, "lvl": 1, "xp": 0}
	Sfx.play("stairs")
	return "A %s joins you!" % PETS[k].n


func send_home() -> String:
	var cur = pet()
	if cur == null: return ""
	g.prog.erase("pet")
	return "Your %s goes back to the Stablemaster's yard." % PETS[cur.kind].n


func on_kill() -> void:
	var P = pet()
	if P == null: return
	P.xp = int(P.get("xp", 0)) + 1
	if int(P.lvl) < MAXL and int(P.xp) >= int(P.lvl) * 8:
		P.xp = 0; P.lvl = int(P.lvl) + 1
		Sfx.play("stairs", -6.0, 1.3)
		g.say("Your %s reached level %d!" % [PETS[P.kind].n, P.lvl], Color(PETS[P.kind].c))


func _build(k: String) -> void:
	if node != null: node.queue_free()
	node = Node3D.new(); add_child(node); wings = []; R = {}; kind = k
	var col := Color(PETS[k].c)
	# the art-pack pet (pet_wolf, pet_bat, the pet wisp); the code-built one below if it has none or fails to load
	var pk := PackBeast.make("pet:" + k)
	if pk != null:
		pk.auto = false; node.add_child(pk); R = {"root": pk, "pk": pk}
		return
	match k:
		"wisp":
			var m := StandardMaterial3D.new(); m.albedo_color = col; m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 2.5
			var core := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.09; s.height = 0.18; core.mesh = s; core.material_override = m; node.add_child(core)
			var halo := MeshInstance3D.new(); var s2 := SphereMesh.new(); s2.radius = 0.16; s2.height = 0.32; halo.mesh = s2
			var hm := StandardMaterial3D.new(); hm.albedo_color = Color(col, 0.25); hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			halo.material_override = hm; node.add_child(halo)
			var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 0.8; l.omni_range = 2.5; node.add_child(l)
		"bat":
			var bm := Mounts._m(Color("#5a3a88"))
			Mounts._ell(0.07, 0.07, 0.09, bm, Vector3.ZERO, node)
			var em := Mounts._m(Color("#ff4a4a")); em.emission_enabled = true; em.emission = Color("#ff4a4a")
			for sd in [-1.0, 1.0]:
				Mounts._ell(0.012, 0.012, 0.012, em, Vector3(sd * 0.03, 0.02, 0.08), node)
				var w := Node3D.new(); w.position = Vector3(sd * 0.05, 0.02, 0); node.add_child(w)
				var wi := MeshInstance3D.new(); var bx := BoxMesh.new(); bx.size = Vector3(0.18, 0.01, 0.1); wi.mesh = bx; wi.material_override = Mounts._m(Color("#3a2a58")); wi.position.x = sd * 0.09
				w.add_child(wi); w.set_meta("s", sd); wings.append(w)
		"wolf":
			R = Mounts.model({"sp": "wolf", "coat": "#a89880", "mane": "#6a5a48", "size": 0.42})
			node.add_child(R.root)


## the foe fighting you that matters most (Tactics' pick: one winding up at you, hurt, a shooter), within ENGAGE_R
## of you; else the nearest awake one there
func _foe():
	var p = g.player
	var ok := func(e): return e.ai != "spawner" and e.aggro
	if g.tactics: return g.tactics.pick_target(p.x, p.z, ENGAGE_R, not g.in_wild, ok)
	var best = null; var bd := ENGAGE_R
	for e in g.enemies:
		if not is_instance_valid(e) or e.dormant or e.hp <= 0.0 or not ok.call(e): continue
		var d := Vector2(e.x - p.x, e.z - p.z).length()
		if d < bd: bd = d; best = e
	return best


func clear() -> void:
	if node != null: node.queue_free(); node = null
	kind = ""; px = INF


func tick(dt: float) -> void:
	var P = pet()
	if P == null or g.in_title:
		if node != null: clear()
		return
	if kind != P.kind or node == null: _build(P.kind)
	var D: Dictionary = PETS[P.kind]
	var p = g.player
	var fw := Vector2(-sin(p.yaw), -cos(p.yaw)); var rt := Vector2(cos(p.yaw), -sin(p.yaw))
	var want: Vector2 = Vector2(p.x, p.z) + rt * FOLLOW.x + fw * FOLLOW.y   # ahead and to the side: in your view (it trotted behind your shoulder)
	var foe = _foe() if not g.in_town else null
	if foe != null:   # something is fighting you: go to it (the wolf to its far side, the wisp and the bat to their range)
		if P.kind == "wolf" and g.tactics: want = g.tactics.far_spot(foe, px if px != INF else p.x, pz if px != INF else p.z)
		else:
			var away := Vector2(px - foe.x, pz - foe.z) if px != INF else Vector2(p.x - foe.x, p.z - foe.z)
			want = Vector2(foe.x, foe.z) + (away.normalized() if away.length() > 0.01 else rt) * minf(float(D.rng) * 0.7, maxf(1.2, away.length()))
	if g.tactics and not (foe != null and P.kind == "wolf"): want = g.tactics.ally_spot(want)   # out of your swing and off the danger marks (far_spot does it for the wolf)
	var tx := want.x; var tz := want.y
	if px == INF or Vector2(px - p.x, pz - p.z).length() > 14.0:   # left behind (or new): beside you at once
		px = tx; pz = tz
		if g.dun.collide(px, pz, BODY_R): g.dun.free_spot(self, BODY_R, false, 4.0)
	if lunge > 0.0: lunge -= dt
	else: g.dun.move(self, (tx - px) * minf(1.0, dt * 5.0), (tz - pz) * minf(1.0, dt * 5.0), BODY_R)   # walls stop it, as they stop you
	var gy := Wild.gy(px, pz) if g.in_wild else 0.0
	var hgt: float = 0.0 if P.kind == "wolf" else 0.75 + sin(g.time * (14.0 if P.kind == "bat" else 4.0)) * 0.06 + (p.jy if P.kind != "wolf" else 0.0)
	var wet: bool = P.kind == "wolf" and g.in_wild and g.wild.in_water(px, pz)
	sunk = move_toward(sunk, 0.3 if wet else 0.0, dt * 0.9)   # it swims, head and back out (it walked on the water)
	node.position = Vector3(px, gy + hgt - sunk, pz)
	var mvd = Vector2(px - lx, pz - lz).length() / max(dt, 0.001)
	if mvd > 0.05: node.rotation.y = lerp_angle(node.rotation.y, atan2(px - lx, pz - lz), min(1.0, dt * 8.0))
	lx = px; lz = pz
	if R.has("pk"):
		R.pk.speed = mvd if P.kind == "wolf" else 0.0   # the wolf walks and runs; the bat and wisp fly
		R.pk.state = "fly" if P.kind == "bat" else ("swim" if wet else "")
	elif P.kind == "wolf" and not R.is_empty(): Mounts.anim(R, dt, mvd, "walk" if mvd > 0.2 else "idle", g.time)
	for w in wings: w.rotation.z = float(w.get_meta("s")) * sin(g.time * 30.0) * 0.8
	# fight (never in Aldmoor)
	cd -= dt
	if cd > 0.0 or g.in_town: return
	var best = null; var bd: float = D.rng
	if foe != null and Vector2(foe.x - px, foe.z - pz).length() < float(D.rng) and (g.in_wild or g.dun.los(px, pz, foe.x, foe.z)): best = foe
	elif g.tactics:   # the foe that matters most: one winding up at you, near you, hurt, a shooter (scripts/tactics.gd)
		best = g.tactics.pick_target(px, pz, D.rng, not g.in_wild, func(e): return e.ai != "spawner")
	else:
		for e in g.enemies:
			if e.ai == "spawner" or e.dormant or e.hp <= 0.0: continue
			var d := Vector2(e.x - px, e.z - pz).length()
			if d < bd and (g.in_wild or g.dun.los(px, pz, e.x, e.z)): bd = d; best = e
	if best == null: cd = 0.2; return
	cd = D.cd
	var dmg: float = 9.0 * (1.0 + 0.12 * (max(1, g.floor_n) - 1)) * (1.0 + 0.15 * (int(P.lvl) - 1)) * D.mult
	if R.has("pk"): R.pk.one_shot("attack")
	if P.kind == "wolf":
		if g.tactics and g.tactics.active():   # it lands on the far side of the foe, out of your way
			var fs: Vector2 = Vector2(best.x - p.x, best.z - p.z)
			var wf := Tactics.num("allies.wolf_far", 0.6)
			fs = fs.normalized() * wf if fs.length() > 0.01 else Vector2(px - best.x, pz - best.z).normalized() * wf
			px = best.x + fs.x; pz = best.z + fs.y
		else: px = best.x + (px - best.x) * 0.3; pz = best.z + (pz - best.z) * 0.3
		if g.dun.collide(px, pz, BODY_R): g.dun.free_spot(self, BODY_R, false, 2.0)   # never lands in a wall
		lunge = 0.25
	else:
		g.fx_line(node.position, Vector3(best.x, gy + 0.5, best.z), Color(D.c))
	g.hit(best, dmg, {"name": "ability", "elems": [], "pat": "nova"}, true)
	Sfx.play("swing", -20.0, 2.0)
