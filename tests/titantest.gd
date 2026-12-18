extends Node
## the Titans and the plains' four great bosses: arenas and lairs, waking, hordes and roars, fleeing,
## victory, rewards and respawn timers. Run: -- --titantest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func _go(x: float, z: float) -> void:
	var p = g.player
	p.x = x; p.z = z
	while g.dun.is_wall(p.x, p.z): p.x += 1.0

func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	var p = g.player; var W: Wild = g.wild; var RW: RealmWorld = g.realm_world
	check(Realms.TITANS.size() == 18 and Realms.TITANS.all(func(T): return T.x >= 0), "18 Titans have arenas")
	check(Realms.TITANS.all(func(T): return Wild.land_at(T.x, T.z) == T.land), "each in its own land")
	check(Realms.lairs.size() == 4, "four lairs in the plains")
	g.enter_wild()
	# a Titan
	var T: Dictionary = Realms.TITANS.filter(func(t): return t.id == "samurai")[0]
	check(W.tile(T.x, T.z) == Wild.T_PLAZA and W.tile(roundi(T.x + 22), T.z) == Wild.T_RUIN, "its arena: a stone floor in a ring of standing stones")
	check(abs(W.height(T.x, T.z)) < 0.2, "on flat ground")
	_go(T.x + 40.0, T.z)
	for i in 30: await get_tree().process_frame
	check(RW.giants.has("t:samurai"), "the arena is built as you come near")
	check(RW.fight.is_empty(), "the Titan sleeps until you come close")
	_go(T.x + 15.0, T.z + 0.5)
	for i in 5: await get_tree().process_frame
	check(RW.fight.get("kind", "") == "titan" and g.boss_fight, "%s awakens" % T.name)
	var boss = RW.fight.boss
	check(boss.m.name == T.name and boss.m.kit == T.kit, "with its own kit %s" % [T.kit])
	check(g.enemies.filter(func(e): return e.has_meta("horde")).size() >= 6, "its horde answers")
	p.hp = p.max_hp
	# roar heals the horde
	var hs: Array = g.enemies.filter(func(e): return e.has_meta("horde"))
	for e in hs: e.hp = e.max_hp * 0.2
	RW.fight.cmd = -1.0
	for i in 3: await get_tree().process_frame
	check(hs.any(func(e): return is_instance_valid(e) and e.hp > e.max_hp * 0.4), "the Titan roars and heals its horde")
	# flee and it resets
	_go(T.x + 90.0, T.z)
	for i in 3: await get_tree().process_frame
	check(RW.fight.is_empty() and g.enemies.filter(func(e): return e.has_meta("giant")).is_empty() and not g.boss_fight, "fleeing ends the fight")
	# fight again and win
	_go(T.x + 15.0, T.z + 0.5)
	for i in 3: await get_tree().process_frame
	boss = RW.fight.boss
	p.mats = {}; var pot0: int = p.potions; var it0: int = g.pickups.filter(func(q): return q.kind == "item").size()
	boss.hp = 0.0; p.hp = p.max_hp
	for i in 3: await get_tree().process_frame
	check(Realms.titan_dead(g, "samurai"), "%s has fallen" % T.name)
	check(p.potions == pot0 + 2 and p.mats.size() > 0, "two potions and materials")
	check(g.pickups.filter(func(q): return q.kind == "item").size() >= it0 + 2, "and two items")
	for i in 3: await get_tree().process_frame
	check(g.enemies.filter(func(e): return e.has_meta("giant")).is_empty(), "the horde crumbles")
	_go(T.x + 40.0, T.z); for i in 2: await get_tree().process_frame
	_go(T.x + 15.0, T.z + 0.5); for i in 3: await get_tree().process_frame
	check(RW.fight.is_empty(), "it stays down for an hour")
	# the goblin warcamp
	var L: Dictionary = Realms.lairs.filter(func(l): return l.type == "goblin")[0]
	_go(L.x + 40.0, L.z); for i in 2: await get_tree().process_frame
	_go(L.x + 20.0, L.z + 0.5)
	for i in 3: await get_tree().process_frame
	check(RW.fight.get("id", "") == "goblin" and RW.fight.left >= 95, "the Goblin Warcamp: 100 goblins (%d still in the tents)" % RW.fight.left)
	RW.fight.left = 3
	for i in 400:
		for e in g.enemies:
			if e.has_meta("army"): e.hp = 0.0
		p.hp = p.max_hp
		await get_tree().process_frame
		if RW.fight.get("king", false): break
	check(RW.fight.get("king", false) and RW.fight.boss != null and RW.fight.boss.m.name == "Grubnak the Goblin King", "then Grubnak the Goblin King charges")
	p.mats = {}
	RW.fight.boss.hp = 0.0
	for i in 3: await get_tree().process_frame
	check(Realms.lair_dead(g, "goblin") and p.mats.get("plains.trophy.0", 0) >= 6, "the warcamp falls: %d goblin ears" % p.mats.get("plains.trophy.0", 0))
	# the dragon's crags
	var Ld: Dictionary = Realms.lairs.filter(func(l): return l.type == "dragon")[0]
	check(W.tile(roundi(Ld.x + 27), Ld.z) == Wild.T_RUIN and not W.is_wall(Ld.x, Ld.z + 27), "the dragon's crags ring its lair, open to the south")
	_go(Ld.x, Ld.z + 20.5)
	for i in 3: await get_tree().process_frame
	check(RW.fight.get("id", "") == "dragon" and RW.fight.boss.m.name == "Ignathrax the Elder Dragon", "Ignathrax rises")
	RW.fight.boss.hp = 0.0; p.hp = p.max_hp
	for i in 3: await get_tree().process_frame
	check(Realms.lair_dead(g, "dragon"), "Ignathrax is slain")
	g.save_now()
	var pr := Saves.load_prog(5)
	check(pr.get("giants", {}).get("titan", {}).has("samurai") and pr.get("giants", {}).get("lair", {}).has("dragon"), "the fallen are remembered in the save")
	print("TITANTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
