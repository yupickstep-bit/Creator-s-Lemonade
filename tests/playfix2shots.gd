extends Node
## Pictures for play-test round 1's fixes, in the game's own renderer: a dragon's breath and its burning ground, what
## you shoot (spear, arrow, bolt), a punch, the sack, the West Gate's signpost, hands on the reins, a horse from behind,
## the gate's clear card. PF2_ONLY=breath,shots,punch,sack,sign,ride,card picks some.
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --playfix2shots
var g
var out := ""
var only: PackedStringArray = []


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	only = OS.get_environment("PF2_ONLY").split(",", false)
	await _wait(5)
	Saves.delete_slot(4); g.new_game(4); g.talk_ui.no_intros = true
	await _wait(10)
	if g.tp.on: g.tp.toggle()
	var p = g.player
	if _want("shots") or _want("punch") or _want("breath") or _want("sack") or _want("card"):
		g.leave_town(5)
		await _wait(15)
		var B = g.guard   # Cinderwing
		for e in g.enemies.duplicate():
			if e != B: g.enemies.erase(e); e.queue_free()
		_arena()
		B.x = p.x; B.z = p.z - 30.0
		var gob = null
		for m in DB.MONS:
			if m.body == "goblin" and not m.get("boss", false) and not m.get("elder", false) and gob == null: gob = m
		if _want("shots"):
			for pat in ["spear", "bow", "bolt", "boomerang"]:
				var e = _foe(gob, 4.5)
				_hold(pat); await _wait(12)
				p.try_fire(g, 0)
				await _wait(3); await _shot("shot_" + pat)
				_gone(e)
		if _want("punch"):
			for d in [1.1, 5.0]:
				var e = _foe(gob, d)
				for i in 9: p.hot[i] = null
				p.lhand = null; p.sync_hands(); p.pitch = -0.15
				await _wait(12)
				if d < 2.0:
					p.wcd = [0.0, 0.0]; var h0: float = e.hp
					p.try_fire(g, 0)
					for i in 40:
						await _wait(1)
						if e.hp < h0: break
				else: g.hit(e, 23.0, _weapon("bow"))
				await _shot("hit_%dm" % int(d)); await _wait(2); await _shot("hit_%dm_b" % int(d))
				_gone(e)
			p.pitch = 0.0
		if _want("sack"):
			p.hot[0] = _weapon("slash"); p.sync_hands()
			var G: Dictionary = g.graves.make("on floor 5")
			g.graves.pos[G.id] = Vector2(p.x + 0.4, p.z - 2.4)
			p.pitch = -0.35; await _wait(12); await _shot("sack"); p.pitch = 0.0
			g.graves.list().clear(); g.graves.reset_view()
		if _want("breath"):
			B.x = p.x; B.z = p.z - 6.0; B.dormant = false; B.aggro = true; B.cd = 99.0
			await _wait(8)
			B.fa = g.aim_e(B); B.flameT = 2.0
			g.hz({"kind": "pool", "x": p.x + 1.6, "z": p.z - 3.2, "R": 1.3, "life": 60.0, "dmg": 0.0, "el": "fire", "src": B, "c": "#ff6a2a"})
			g.hz({"kind": "pool", "x": p.x - 1.8, "z": p.z - 3.0, "R": 0.9, "life": 60.0, "dmg": 0.0, "el": "poison", "src": B, "c": "#7ad04a"})
			await _wait(6); await _shot("breath_a"); await _wait(6); await _shot("breath_b")
			g.hazards.map(func(h): h.life = 0.0)
			B.flameT = 0.0; B.x = p.x; B.z = p.z - 30.0; await _wait(4)
		if _want("card"):
			var q := {"rank": "D", "shown": "D", "theme": "ember", "stats": {"coins": 312, "xp": 860, "t": 412.0, "kills": 31, "pts": 40, "mats": {"gate.ember.1": 3}}, "first": {"rank": true, "theme": true}}
			g.gates.card = q; g.gates.card_t = 14.0
			await _wait(6); await _shot("card")
			g.gates.card_t = 0.0
	if _want("sign"):
		g.enter_wild(); await _wait(30); await _shot("sign_out")
		p.x = Wild.KX - 4.5; p.z = Wild.KZ + 21.0; p.yaw = PI / 2.0 - 0.35; await _wait(8); await _shot("sign_near")
	if _want("ride"):
		if not g.in_wild: g.enter_wild(); await _wait(10)
		p.x = Wild.KX - 95.0; p.z = Wild.KZ + 24.0; await _wait(30)
		var M: Mounts = g.mounts
		p.coins = 100000; M.build_stable("horse")
		var w: Dictionary = M.spawn_near("horse", 3.0)
		await _wait(12)
		p.yaw = atan2(-(w.x - p.x), -(w.z - p.z)); await _wait(6); await _shot("wild_horse")
		var c := Mounts.roll("horse"); M.rhc().horse.append(c); M.rhc().act = c.id
		_hold("slash")
		M.call_mount(); await _wait(30)
		for pt in [0.0, -0.45]:
			p.pitch = pt; await _wait(20); await _shot("ride_%d" % int(absf(pt) * 100))
		p.pitch = -0.15; p.wcd = [0.0, 0.0]; p.try_fire(g, 0); await _wait(5); await _shot("ride_swing")
		await _wait(40); await _shot("ride_after")
	if _want("road"):   # the plains' road by the West Gate, from the side of it
		if not g.in_wild: g.enter_wild(); await _wait(10)
		g.mounts.dismount(true); p.x = Wild.KX - 6.0; p.z = Wild.KZ + 22.0; p.yaw = PI / 2.0; p.pitch = -0.12; await _wait(30); await _shot("road")
	if _want("town"):   # a road town's sign and lamps, by day and by night
		if not g.in_wild: g.enter_wild(); await _wait(10)
		var T: Dictionary = Realms.towns[0]
		p.x = T.x + 0.5; p.z = T.z + 17.0; p.yaw = 0.0; p.pitch = 0.0; await _wait(60); await _shot("town_sign")
		p.x = T.x + 4.6; p.z = T.z + 8.4; p.yaw = -0.7; await _wait(12); await _shot("town_lamp")
		p.x = T.x - 6.9; p.z = T.z - 5.6; p.yaw = 0.35; p.pitch = 0.35; await _wait(12); await _shot("lantern")
	if _want("thermal"):
		if not g.in_wild: g.enter_wild(); await _wait(10)
		g.mounts.dismount(true); p.x = Wild.KX - 6.0; p.z = Wild.KZ + 22.0; await _wait(20)
		var th: Dictionary = g.player.mv._build_thermal({"key": "t", "x": p.x - 26.0, "z": p.z})
		p.yaw = PI / 2.0; p.pitch = 0.25; await _wait(10); await _shot("thermal_day")
		g.sky.tod = 0.75; await _wait(30); await _shot("thermal_night"); g.sky.tod = 0.2
		th.node.queue_free()
	if _want("inv"):
		p.bag = []
		for i in 24: p.bag.append(DB.make_weapon(DB.WEAPONS[(i * 13) % DB.WEAPONS.size()], 1 + i % 6))
		g.inv.open() if g.inv.has_method("open") else g.inv.toggle(); await _wait(6); await _shot("inv")
	print("PLAYFIX2SHOTS OK")
	get_tree().quit()


func _want(k: String) -> bool: return only.is_empty() or k in only


func _arena() -> void:
	var p = g.player; var D = g.dun; var c := int(D.N / 2)
	var R: Dictionary = D.rooms[1]
	for r in D.rooms:
		if r.get("big", false): R = r
	p.x = R.cx + 0.5; p.z = R.cz + 3.0
	for q in g.pickups.duplicate():
		if Vector2(q.x - p.x, q.z - p.z).length() < 9.0 and q.get("node") != null: q.node.queue_free(); g.pickups.erase(q)
	p.yaw = 0.0; p.pitch = 0.0


func _foe(m: Dictionary, d: float) -> Enemy:
	var p = g.player
	var e = g.spawn(m, p.x + 0.05, p.z - d)
	e.dormant = false; e.stunT = 1e4; e.cd = 1e6; e.hp = 1e5; e.max_hp = 1e5; e.x = p.x + 0.05; e.z = p.z - d
	return e


func _gone(e) -> void:
	g.enemies.erase(e); e.queue_free()
	for q in g.pshots: q.mesh.queue_free()
	g.pshots.clear()


func _weapon(pat: String) -> Dictionary:
	return DB.make_weapon(DB.WEAPONS.filter(func(x): return x.pat == pat)[0], 3, 0)


func _hold(pat: String) -> void:
	var p = g.player
	for i in 9: p.hot[i] = null
	p.lhand = null; p.hsel = 0; p.hot[0] = _weapon(pat); p.sync_hands(); p.wcd = [0.0, 0.0]; p.mana = 100.0; p.stam = 100.0


func _wait(n: int) -> void:
	for i in n:
		if g.player: g.player.hp = g.player.max_hp
		await get_tree().process_frame


func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + nm + ".png")
	print("shot ", nm)
