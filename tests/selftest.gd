extends Node
## Automated play-through used to check the port: run with
##   godot --headless --path . -- --selftest
var g
var t := 0.0
var step := 0
var pats: Array = []
var pi := 0
var errors := 0
var floors_done := 0
var atks := ["single","spread","spread5","burst","homing","homing3","ring","special","acid","screech","spores","bone","laser","spiral","wail","web","fireball","fissure","runes","boulder","slash","dagger","mine","sling","pounce","roll","charge","flame","fireballs","axe","slam","warcry","raise","brood","stomp","quake","web3","meteors","hellfire"]
var ai_i := 0
var hurt_total := 0.0
var fx_i := 0
var gi := 0
var abil_seen := {}
var inv_moves := 0
var seen_extras := {}
var colo10_done := false
var rush_forced := false
var colo_steps := 0
var colo_ab := 0
var dead_frames := 0

func _ready() -> void:
	g = get_parent()
	g.new_game(5)
	print("started in town: ", g.in_town)
	g.leave_town(1)
	g.player.procs = {"burn": 0.3, "shock": 0.3, "weaken": 0.2, "sap": 0.2}
	print("effects=%d procs=%d" % [DB.FXD.size(), DB.PROC.size()])
	for w in DB.WEAPONS:
		if not pats.has(w.pat): pats.append(w.pat)
	print("SELFTEST mons=%d bosses=%d weapons=%d pats=%s" % [DB.MONS.size(), DB.BOSSES.size(), DB.WEAPONS.size(), pats])

func _process(dt: float) -> void:
	t += dt
	if floors_done >= 20 and not colo10_done:
		_colo10_test(); return
	var p = g.player
	hurt_total += max(0.0, p.max_hp - p.hp)
	p.hp = p.max_hp  # stay alive for the test
	# give the player each pattern in turn and fire at the nearest foe
	var pool := DB.WEAPONS.filter(func(w): return w.pat == pats[pi % pats.size()])
	var keep: Array = p.weapons[0].sock if not p.fists() else []
	var nw := DB.make_weapon(pool.pick_random(), g.floor_n); nw.sock = keep
	p.hot[p.hsel] = nw; p.sync_hands()
	if step % 30 == 0:
		# wear every armor and trinket type over the run, and socket gems
		var ak: Array = DB.IT.ARMS.keys(); var tk: Array = DB.IT.TRKS.keys()
		p.sack = []
		for j in 6: p.wear(DB.make_gear("arm", randi() % 6, g.floor_n, ak[(gi + j * 7) % ak.size()]))
		for j in 5: p.wear(DB.make_gear("trk", randi() % 6, g.floor_n, tk[(gi + j * 5) % tk.size()]))
		p.wr_fix()
		gi += 1
		if p.weapons[0].sock.size() < 3: p.weapons[0].sock.append(DB.make_gem(randi() % 6))
		p.recompute(); abil_seen.merge(p.A)
	pi += 1
	var e = g.nearest(p.x, p.z, 99.0, [], false)
	if e:
		p.yaw = atan2(-(e.x - p.x), -(e.z - p.z))
		if Vector2(e.x - p.x, e.z - p.z).length() > 2.0:
			p.x = lerp(p.x, e.x, 0.02); p.z = lerp(p.z, e.z, 0.02)
		e.dormant = false; e.aggro = true
		g.player_fire(p.weapons[0])
		e.hp -= e.max_hp * 0.02
		if step % 3 == 0:
			g.attack(e, atks[ai_i % atks.size()]); ai_i += 1
		if step % 50 == 0: g.boss_special(e)
		# every effect and every stack
		e.add_fx(DB.FXK[fx_i % DB.FXK.size()], 20.0, g); fx_i += 1
		e.add_stack(DB.PROC.keys()[fx_i % DB.PROC.size()], 15.0, g)
		if g.guard and is_instance_valid(g.guard): g.guard.add_fx(DB.FXK.pick_random(), 20.0, g)
	p.try_jump(); if randf() < 0.05: p.try_dash()
	if g.near_pick and g.near_pick.kind != "elevator": g.interact()
	if g.elev_ui.visible: g.elev_ui.close()
	if g.forge_ui.visible: g.forge_ui.close(); seen_extras.deep_forge = true   # an Ancient Dwarven Forge's page stops the game till it is closed
	# open chests directly
	for q in g.pickups:
		if q.kind == "chest":
			g.near_pick = q; g.interact(); break
	step += 1
	if step % 120 == 60: _inv_test()
	_extras_test(p)
	if step % 240 == 0 or g.enemies.is_empty():
		print("floor %d: hurt=%d hz=%d enemies=%d pshots=%d eshots=%d fx=%d pickups=%d kills=%d coins=%d hp=%d fps=%d" % [g.floor_n, hurt_total, g.hazards.size(), g.enemies.size(), g.pshots.size(), g.eshots.size(), g.fx.size(), g.pickups.size(), p.kills, p.coins, p.hp, Engine.get_frames_per_second()])
		for en in g.enemies.duplicate(): en.hp = 0
		g._process(0.016)
		g.player.x = g.dun.stairs.cx + 0.5; g.player.z = g.dun.stairs.cz + 0.5
		g._process(0.016)
		floors_done += 1
	if colo10_done:
		print("abilities used: %d/%d %s" % [abil_seen.size(), DB.IT.ABIL.size(), abil_seen.keys()])
		print("stats: ", p.st)
		print("inventory rounds: %d  sack=%d bag=%d vault=%d" % [inv_moves, p.sack.size(), p.bag.size(), g.vault.size()])
		print("extras seen: ", seen_extras.keys())
		print("SELFTEST DONE floor=%d" % g.floor_n)
		get_tree().quit()


## push items around the inventory the way a player would
func _inv_test() -> void:
	var p = g.player; var inv = g.inv
	inv.open(); g.inv_vault = true
	while p.bag.size() < 12: p.bag.append(DB.make_item(randi() % 6, g.floor_n))
	p.bag.append(DB.make_gem(randi() % 6))
	# right-click everything in the first few pack slots (equip / socket)
	for k in 6: inv._quick("bag", 0)
	# pick up and place: pack -> gear slot, gear -> pack, pack -> vault, vault -> pack, hotbar and hands
	var wi: int = p.bag.find(p.bag.filter(func(it): return DB.wr_slot(it) == "chest").front()) if p.bag.any(func(it): return DB.wr_slot(it) == "chest") else -1
	if wi >= 0: inv.held = {"src": "bag", "i": wi}; inv._drop_on("worn", 1)
	inv.held = {"src": "worn", "i": 1}; inv._drop_on("bag", 3)
	inv.held = {"src": "bag", "i": 1}; inv._drop_on("vault", 0)
	if g.vault.size() > 0: inv.held = {"src": "vault", "i": 0}; inv._drop_on("bag", 0)
	if g.vault.size() < 40: g.vault.append(DB.make_item(2, g.floor_n))
	inv.held = {"src": "hot", "i": p.hsel}; inv._drop_on("hot", (p.hsel + 1) % 9)
	p.hsel = (p.hsel + 1) % 9; p.sync_hands()
	var lw := DB.roll_weapon(g.floor_n, 1); p.bag.append(lw)
	inv.held = {"src": "bag", "i": p.bag.size() - 1}; inv._drop_on("lh", 0)
	inv._quick("lh", 0)
	inv.held = null
	# drop something on the floor
	if p.bag.size() > 0:
		var it = p.bag.pop_back(); g.drop_on_floor(it)
	while p.bag.size() > 40: p.bag.pop_back()
	if p.fists(): p.hold(DB.roll_weapon(g.floor_n, 1))
	inv.close(); inv_moves += 1


func _extras_test(p) -> void:
	var X = g.extras
	if X.traps.size() > 0: seen_extras.traps = true
	if g.dun.doors.size() > 0: seen_extras.doors = true
	if X.elevator != null: seen_extras.elevator = true
	if X.secret != null and not X.secret.open:
		X.break_crack(); seen_extras.secret = true
	for e in g.enemies.duplicate():
		if e.ai == "spawner" and not e.sp_disabled:
			g.hit(e, 10.0, p.weapons[0]); e.sp_hit_cd = 0.0; g.hit(e, 10.0, p.weapons[0]); seen_extras.spawner = true
	if X.colo != null: seen_extras["colossus_t%d" % X.colo.t] = true
	if X.rush != null: seen_extras.rush = true
	# walk the player onto a trap now and then
	if X.traps.size() > 0 and step % 97 == 0:
		var q = X.traps[0]; p.x = q.x + 0.5; p.z = q.z + 0.5
	# force one Mob Rush past floor 10, and run its waves
	if g.floor_n == 11 and not rush_forced:
		rush_forced = true
		g._clear(); X.rush_floor(); g._floor_done(DB.biome_of(11))
	if X.rush != null and not X.rush.done:
		X.rush.t = 0.0
	# use the elevator once
	if g.floor_n == 6 and not seen_extras.has("elevator_ride"):
		seen_extras.elevator_ride = true
		g.elev_ui.open(); g.elev_ui.queue_redraw(); g.elev_ui.close()


## the fully awakened Colossus, every one of its attacks
func _colo10_test() -> void:
	if colo_steps == 0:
		g.over = false
		g.prog.creative = true   # truly untouchable (a dodge's timer ran out between frames under load: you fell and woke in Aldmoor, no Colossus left)
		g.floor_n = 100; g.start_floor()
		print("colossus tier: ", g.extras.colo.t, " name: ", g.extras.colo.e.m.name)
	colo_steps += 1
	var C = g.extras.colo
	var p = g.player; p.hp = p.max_hp; p.dash_t = 0.0   # untouchable for the test
	if colo_steps == 2: p.z = 20.0   # wake it
	var abs := ["quake", "rubble", "slamR", "slamL", "boulder", "fissure", "leap", "summon", "beam", "spikes", "orbs", "meteor", "gust"]
	# run the fight in 0.05 s steps so every attack gets its full time
	for i in 8:
		p.hp = p.max_hp; p.dash_t = 0.0
		if C.st == "idle" and not C.dead and colo_ab < abs.size():
			g.extras._colo_start(abs[colo_ab]); seen_extras["colo_" + abs[colo_ab]] = true; colo_ab += 1
		g._process(0.05)
	if colo_ab >= abs.size() and C.st == "idle" and not C.dead and C.e.hp > 0.0:
		C.e.hp = 0.0
	if C.dead and C.bits.size() > 0 and colo_steps > 5:
		dead_frames += 1
		if dead_frames > 20: check_colo_dead()


func check_colo_dead() -> void:
	print("colossus dead: ", g.extras.colo.dead, " stairs sealed: ", g.stairs_sealed, " bits: ", g.extras.colo.bits.size())
	colo10_done = true
