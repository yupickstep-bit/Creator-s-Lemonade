extends Node
## The monsters' art-pack models (scripts/creatures/enemy_look.gd, data/enemy_models.json): every common
## monster, dungeon boss, titan, Wyrmreach dragon, God Dragon and water monster wears its pack model with
## working clips; the size, hitbox and ids stay what they were; the old body comes back when there is no model.
## Run: -- --monstertest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	g.leave_town(1)
	await frames(5)
	var p = g.player
	p.hp = 1e9; p.max_hp = 1e9
	var D := EnemyLook.data()
	check(not D.is_empty() and D.has("by_body") and D.has("models"), "the model table loads")
	# every monster the game can spawn has a model, or is listed as keeping its old body
	var defs: Array = DB.MONS.duplicate()
	for T in Realms.TITANS: defs.append({"name": T.name, "body": T.body, "s": float(T.s), "c": T.c, "el": T.el, "boss": true})
	for k in Wyrm.RWY: defs.append(Wyrm.def(k, 1))
	for k in Wyrm.RGOD: defs.append(g.wyrm._god_def(k))
	for k in Myth.AQK: defs.append(g.myth.aqua_def(k))
	var missing: Array = []; var bad_model: Array = []
	for m in defs:
		var r := EnemyLook.resolve(m)
		if r == "":
			if m.body != "spawner": missing.append(m.name)
			continue
		if r == "wisp" or r.begins_with("people:"):
			if r.begins_with("people:") and not D.people.has(r.substr(7)): bad_model.append(m.name)
			continue
		if not ResourceLoader.exists(EnemyLook.MODELS % [r, r]): bad_model.append("%s (%s)" % [m.name, r])
	check(missing.is_empty(), "every monster, boss, titan, dragon and water monster has a pack model %s" % [missing])
	check(bad_model.is_empty(), "and every model it names exists %s" % [bad_model])
	# every clip a model's table names is in that model
	var no_clip: Array = []
	for mid in D.models:
		if mid == "wisp": continue
		var ps: PackedScene = load(EnemyLook.MODELS % [mid, mid])
		var n: Node = ps.instantiate()
		var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
		var L := EnemyLook.new(); L.id = mid
		var C: Dictionary = L._clips(mid)
		for slot in C:
			if slot in ["rig", "k", "kl", "fit", "y", "yaw", "tint", "h", "ground", "walk_v", "run_v", "speed_k", "steps", "forward", "pale", "aim", "hover", "mouth", "fall"]: continue   # (ground, steps, forward, pale: flags; walk_v/run_v/speed_k: clip speeds; aim: how far it turns in a clip; hover, mouth, fall: metres)
			var v = C[slot]
			for cn in (v if v is Array else [v]):
				if ap == null or not ap.has_animation(str(cn)): no_clip.append("%s.%s=%s" % [mid, slot, cn])
		L.free(); n.free()
	check(no_clip.is_empty(), "every clip in the table is in its model %s" % [no_clip])
	# a common monster: the model, the same size and hitbox as before
	var gob: Dictionary = DB.MONS.filter(func(x): return x.body == "goblin" and x.el == "" and not x.elder)[0]
	var e = g.spawn(gob, p.x + 3, p.z)
	check(e.look != null and e.body_mesh == e.look and e.look.anim != null, "a goblin wears the goblin model")
	check(is_equal_approx(e.cr, float(gob.s) * 0.32), "its hitbox is the old one")
	var top: float = e.look.global_position.y + e.look._boxes["goblin"].end.y * e.look.scale.y
	check(absf(e.look.global_position.y + e.look._boxes["goblin"].position.y * e.look.scale.y - Wild.gy(e.x, e.z)) < 0.05, "its soles stand on the floor")
	check(absf(top - e.look.global_position.y - float(gob.s) * 0.95) < 0.15, "and is as tall as its old picture")
	e.look.attack("dagger")
	check(e.look.cur == "attack" and e.look.once_t > 0.0, "attacking plays an attack clip")
	e.moved = true; e.look.once_t = 0.0; e.look._process(0.016)
	check(e.look.cur in ["walk", "run"], "moving plays its walk")
	e.tilt = 0.0; e.flash = 0.2; e.look._fl0 = 0.0; e.look.hit_cd = 0.0; e.look._process(0.016)
	check(e.look.cur in ["walk", "run"] and e.tilt > 0.0, "a light hit on the move leans it back, its legs keep going")
	e.flash = 0.0; e.look._process(0.016)
	e.big_hit = true; e.flash = 0.2; e.look._fl0 = 0.0; e.look._process(0.016)
	check(e.look.cur == "hit", "a big hit makes it flinch")
	e._set_look(Color.WHITE, 1.0)
	check(e.look.meshes.all(func(mi): return mi.material_overlay != null), "and flash white")
	e._set_look(Color.WHITE, 0.0)
	check(e.look.meshes.all(func(mi): return mi.material_overlay == null), "then the flash goes")
	var lk = e.look
	e.hp = 0.0; g.kill(e)
	await frames(2)
	check(is_instance_valid(lk) and lk.dead and lk.get_parent() == g and lk.anim.current_animation == "death", "it dies where it stood, playing its death")
	# an elemental version is tinted
	var emb: Dictionary = DB.MONS.filter(func(x): return x.body == "goblin" and x.el == "fire")[0]
	var e2 = g.spawn(emb, p.x + 3, p.z + 1)
	var mi: MeshInstance3D = e2.look.meshes[0]
	check(mi.get_surface_override_material(0) != null, "an Ember goblin takes the fire colour")
	g.enemies.erase(e2); e2.queue_free()
	# a boss, a dragon, a water monster, a wisp and a knight
	var b = g.spawn(DB.BOSSES[0], p.x + 6, p.z)
	check(b.look != null and b.look.id == "dragon" and b.fly, "Cinderwing wears the dragon model and flies")
	check(b.look.global_position.y + b.look._boxes["dragon"].position.y * b.look.scale.y >= Wild.gy(b.x, b.z) - 0.2, "above the ground")
	g.enemies.erase(b); b.queue_free()
	var w = g.spawn(Wyrm.def("ice", 2), p.x + 6, p.z)
	check(w.look != null and w.look.id == "w_ice", "an Elder Rime Dragon wears the Rime Dragon")
	g.enemies.erase(w); w.queue_free()
	var sh = g.spawn(g.myth.aqua_def("shark"), p.x + 4, p.z)
	check(sh.look != null and sh.look.id == "shark", "a Reef Shark wears the shark")
	g.enemies.erase(sh); sh.queue_free()
	var wi = g.spawn(DB.MONS.filter(func(x): return x.body == "wisp" and x.el == "frost")[0], p.x + 4, p.z)
	check(wi.look != null and wi.look.wisp != null and wi.look.wisp.kind == "wisp_rime", "a Rime Wisp is a rime-coloured wisp")
	g.enemies.erase(wi); wi.queue_free()
	var kn = g.spawn(DB.MONS.filter(func(x): return x.body == "knight")[0], p.x + 4, p.z)
	check(kn.look != null and kn.look.id == "people:knight" and kn.look.anim != null, "a Knight is a person in plate")
	g.enemies.erase(kn); kn.queue_free()
	# Alphas still grow
	var a = g.spawn(gob, p.x + 3, p.z - 1); var s0: Vector3 = a.body_mesh.scale
	g.myth.alpha(a, true)
	check(a.body_mesh.scale.x > s0.x, "an Alpha's model is bigger")
	g.enemies.erase(a); a.queue_free()
	# no model: the spawner portal and the player's own body art keep the old look
	check(EnemyLook.resolve({"name": "Spawner", "body": "spawner"}) == "", "the spawner keeps its portal")
	check(EnemyLook.resolve({"name": "Yornheart Cocoon", "body": "golem"}) == "", "the cocoon keeps its old body")
	await frames(2)
	Saves.delete_slot(5)
	print("MONSTERTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
