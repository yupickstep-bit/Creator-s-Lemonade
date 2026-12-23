extends Node
## what monsters hold and throw (scripts/monster_gear.gd, data/monster_gear.json, assets/models/monster_gear):
## weapons in hands, shots that are real things, goblin kinds and how each attacks, drifting spore clouds.
## Run: -- --monstergeartest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func foe(body: String, dist: float):
	var p = g.player
	var L: Array = DB.MONS.filter(func(x): return x.get("body", "") == body and not x.get("boss", false) and not x.get("elder", false))
	if L.is_empty(): L = DB.MONS.filter(func(x): return x.get("body", "") == body)
	var at := Vector2(p.x + dist, p.z)
	for k in 16:
		var a := k * TAU / 16.0
		var c := Vector2(p.x + cos(a) * dist, p.z + sin(a) * dist)
		if not g.dun.collide(c.x, c.y, 0.6) and g.dun.los(p.x, p.z, c.x, c.y): at = c; break
	var e = g.spawn(L[0], at.x, at.y)
	e.dormant = false; e.aggro = true; e.cd = 99.0
	return e


func clear_foes() -> void:
	for e in g.enemies.duplicate():
		g.enemies.erase(e); e.queue_free()
	for q in g.eshots.duplicate():
		q.mesh.queue_free(); g.eshots.erase(q)
	for h in g.hazards.duplicate():
		h.mesh.queue_free(); g.hazards.erase(h)


func gear_of(e) -> Node3D:
	if e.look == null or e.look.model == null: return null
	return e.look.model.find_child("gear", true, false) as Node3D


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var D := MonsterGear.data()
	var missing: Array = []
	for k in D.hold: if not ResourceLoader.exists(MonsterGear.DIR + str(D.hold[k].model) + ".glb"): missing.append(k)
	for k in D.shots: if not ResourceLoader.exists(MonsterGear.DIR + str(D.shots[k].model) + ".glb"): missing.append(k)
	check(missing.is_empty(), "every weapon and shot has its model %s" % [missing])
	var w := MonsterGear.model("goblin_staff", Color("#8fdc3a"))
	var glow := false
	if w:
		for mi in w.find_children("*", "MeshInstance3D", true, false):
			for s in (mi as MeshInstance3D).mesh.get_surface_count():
				var m = (mi as MeshInstance3D).get_surface_override_material(s)
				if m is StandardMaterial3D and m.emission_enabled: glow = true
	check(w != null and glow, "a goblin shaman's staff has a glowing crystal")
	if w: w.free()
	# kinds
	var cnt := {}
	for i in 400:
		var k := MonsterGear.kind_for({"body": "goblin"})
		cnt[k] = cnt.get(k, 0) + 1
	check(cnt.size() == 4 and cnt.get("shaman", 0) > 15 and cnt.get("shaman", 0) < 75 and cnt.get("sword", 0) > cnt.get("archer", 0), "goblins come as sword, archer, bomb and shaman; shamans are about 1 in 10 %s" % [cnt])
	check(MonsterGear.kind_for({"body": "orc"}) == "" and MonsterGear.kind_for({"body": "goblin", "boss": true}) == "", "only ordinary goblins come in kinds")
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	var p = g.player
	g.leave_town(3)
	await frames(3)
	clear_foes()
	# held weapons
	var held := {}
	for b in ["goblin", "kobold", "orc", "troll", "minotaur", "gnome", "lich", "cultist", "knight"]:
		var e = foe(b, 5.0)
		await frames(1)
		var gr := gear_of(e)
		held[b] = gr != null
		if gr != null:
			# its size: a share of the body's height, not a toothpick or a tree
			var box := AABB(); var first := true
			for mi in gr.find_children("*", "MeshInstance3D", true, false):
				var a: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
				box = a if first else box.merge(a); first = false
			var L := maxf(box.size.x, maxf(box.size.y, box.size.z))
			held[b] = L > 0.12 * e.m.s and L < 1.6 * e.m.s
			if not held[b]: print("  ", b, " weapon is ", L, " for size ", e.m.s)
		g.enemies.erase(e); e.queue_free()
	await frames(1)
	var bad := held.keys().filter(func(k): return not held[k])
	check(bad.is_empty(), "monsters hold their weapons, sized to their bodies %s" % [bad])
	# in a closed fist (MonsterGear.Fist): up and forward while the arm hangs, point first in a thrust, never in the floor
	var kn = foe("knight", 5.0)
	await frames(4)
	var ap: AnimationPlayer = kn.look.anim
	var ways := {}
	for c in [["idle", 0.5], ["attack_stab", 0.25], ["attack_heavy", 0.45]]:
		ap.play(c[0], 0.0); ap.seek(c[1], true)
		await frames(2)
		var sw := gear_of(kn).get_child(0) as Node3D
		ways[c[0]] = (kn.look.global_basis.inverse() * sw.global_basis.y).normalized()
		if c[0] == "idle":
			var ln: float = sw.global_basis.y.length() * MonsterGear._longest("knight_sword", sw)
			var wide: float = float(D.hold.knight.len) * kn.look.box_h * kn.look.scale.y
			check(absf(ln - wide) < 0.02, "a held weapon is as long as its table says, however it is turned (%.2f of %.2f m)" % [ln, wide])
	check(ways.idle.y > 0.3 and ways.idle.z > 0.4, "a knight's sword stands up and forward while he waits %s" % ways.idle)
	check(ways.attack_stab.z > 0.85, "its point leads in a thrust %s" % ways.attack_stab)
	check(ways.attack_heavy.z < -0.2, "it tips back over his head before the heavy blow %s" % ways.attack_heavy)
	# the troll's club hung 20 cm into the floor, and no picture showed it
	var low: Array = []
	for b in ["goblin", "orc", "troll", "tyrant", "minotaur", "gnome", "imp", "cultist", "knight", "dknight"]:
		var L := EnemyLook.make({"body": b, "s": 1.8, "c": "#5a4a3a"}, null)
		var stand := Node3D.new(); stand.position.y = 100.9; g.add_child(stand); stand.add_child(L)   # its feet at 100
		var wpn := MonsterGear.hold(L.model, b, "sword" if b == "goblin" else "", L.box_h)
		await frames(3)
		for c in [["idle", 2.4], ["walk", 0.8], ["block", 0.3], ["attack_heavy", 0.9]]:
			L.anim.play(c[0], 0.0); L.anim.seek(c[1], true)
			await frames(2)
			var y := 9.0
			for mi in wpn.find_children("*", "MeshInstance3D", true, false):
				for q in 8: y = minf(y, (mi.global_transform * mi.get_aabb().get_endpoint(q)).y - 100.0)
			if y < -0.03: low.append("%s %s %.2f" % [b, c[0], y])
		stand.queue_free()
	check(low.is_empty(), "nobody's weapon goes through the floor as they stand, walk, wind up or recover %s" % [low])
	# shots are real things
	clear_foes()
	var sk = foe("skull", 5.0)
	g.attack(sk, "bone")
	check(g.eshots.size() > 0 and not (g.eshots[0].mesh is MeshInstance3D and g.eshots[0].mesh.mesh is SphereMesh), "a skull's bone flies as a bone, not a ball")
	clear_foes()
	var sp = foe("spider", 5.0)
	g.attack(sp, "web")
	check(g.eshots.size() > 0 and g.eshots[0].mesh.get_child_count() > 0, "a spider's web is a web")
	clear_foes()
	var ko = foe("kobold", 5.0)
	g.attack(ko, "sling")
	check(g.eshots.size() > 0 and not (g.eshots[0].mesh is MeshInstance3D), "a kobold slings stones")
	var fl := MonsterGear.shot("bone", 1.0)
	fl.scale = Vector3.ONE * 1.3
	for i in 5: MonsterGear.fly(fl, Vector3(3, 1, -4), 0.1)
	var tip := fl.basis.y.normalized()
	check(absf(fl.basis.get_scale().x - 1.3) < 0.01 and tip.dot(Vector3(3, 1, -4).normalized()) > 0.0, "a flying shot keeps its size as it turns end over end")
	fl.free()
	var ar := MonsterGear.shot("arrow", 1.0)
	MonsterGear.fly(ar, Vector3(0, 0, -8), 0.1)
	check(ar.basis.y.normalized().dot(Vector3(0, 0, -1)) > 0.95, "an arrow flies point first")
	ar.free()
	clear_foes()
	# goblin kinds attack as themselves
	var gb = foe("goblin", 6.0)
	gb.gear = "archer"; g.attack(gb, "dagger")
	check(g.eshots.size() == 1 and g.eshots[0].tx == "arrow", "an archer goblin shoots an arrow")
	clear_foes()
	gb = foe("goblin", 6.0)
	gb.gear = "bomb"; g.attack(gb, "dagger")
	check(g.eshots.size() == 1 and g.eshots[0].get("land", "") == "boom" and g.eshots[0].has("g"), "a bomber goblin lobs a bomb that bursts")
	clear_foes()
	gb = foe("goblin", 6.0)
	gb.gear = "shaman"; g.attack(gb, "dagger")
	check(g.eshots.size() == 1 and g.eshots[0].tx == "hex" and g.eshots[0].home > 0.0, "a shaman goblin sends a seeking green hex")
	clear_foes()
	gb = foe("goblin", 6.0)
	gb.gear = "sword"
	var thrown := 0
	for i in 200:
		g.attack(gb, "dagger")
		thrown += g.eshots.size()
		for q in g.eshots.duplicate(): q.mesh.queue_free(); g.eshots.erase(q)
	check(thrown > 20 and thrown < 90, "a sword goblin far off only now and then throws a knife (%d of 200)" % thrown)
	gb.x = p.x + 1.2; gb.z = p.z
	p.inv = 0.0; p.dash_t = -1.0
	var hp0: float = p.hp
	g.goblin_cut(gb)
	check(p.hp < hp0 and g.eshots.is_empty(), "up close it cuts you with its sword (%.0f -> %.0f)" % [hp0, p.hp])
	p.hp = p.max_hp
	clear_foes()
	# spore clouds drift in
	var sh = foe("shroom", 6.0)
	g.attack(sh, "spores")
	check(g.eshots.size() >= 1 and g.eshots[0].get("cloud", false) and g.eshots[0].home > 0.0, "a mushroom puffs a spore cloud that comes for you")
	var d0: float = Vector2(g.eshots[0].pos.x - p.x, g.eshots[0].pos.z - p.z).length() if g.eshots.size() > 0 else 0.0
	await wait(1.0)
	var d1: float = Vector2(g.eshots[0].pos.x - p.x, g.eshots[0].pos.z - p.z).length() if g.eshots.size() > 0 else 0.0
	check(g.eshots.is_empty() or d1 < d0, "it drifts closer (%.1f -> %.1f)" % [d0, d1])
	clear_foes()
	print("MONSTERGEARTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
