extends Node
## every town station, the trip down and back up, trophies and saving in town. Run: -- --towntest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(3)
	g.new_game(3)
	var p = g.player; var S = g.stations
	p.hold(DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1))   # a new life starts with bare fists
	check(g.in_town, "new game starts in Aldmoor")
	check(g.town.stations.size() == 36, "36 stations, no Site of Grace (the Old Kings' Hall door, the Housing Office, Ilsabet, Brannoch, Ysolde, the eleven marks, the keep's court, the Hall's people and board, the Gilded Lemon's three), with the Wand Shop, the smiths, Brandt, the Stablemaster and the Shrine (%d)" % g.town.stations.size())
	check(not g.town.stations.any(func(s): return str(s.key) in ["door:castle", "door:hall", "door:lemon", "door:house"]), "the keep, the Hall, the Lemon and your house have no door station: you walk in")
	check(g.pickups.any(func(q): return q.kind == "vault"), "the Vault is in town")
	check(p.potions == 2, "start with 2 potions")
	check(g.stock.size() >= 7 and g.stock[0].cat == "potion", "merchant has stock (%d)" % g.stock.size())
	p.coins = 100000
	# merchant
	S.open("shop"); S.act("buy", 0)
	check(p.potions == 3, "bought a potion")
	var n0: int = p.bag.size(); S.act("buy", 1)
	check(p.bag.size() == n0 + 1, "bought an item")
	S.sel = {"src": "bag", "i": p.bag.size() - 1}
	var it = p.bag[p.bag.size() - 1]; var coins0: int = p.coins; var rc0: int = S.reforge_cost(it); var mod0: String = it.mod
	S.act("reforge", null)
	check(p.coins == coins0 - rc0 and it.mod != mod0, "reforge charged %d and changed the modifier (%s -> %s)" % [rc0, mod0, it.mod])
	coins0 = p.coins; S.sel = {"src": "bag", "i": p.bag.size() - 1}; var sv: int = S.sell_val(p.bag[p.bag.size() - 1]); S.act("sell", null)
	check(p.coins == coins0 + sv, "sold for %d" % sv)
	S.close()
	# enchanter
	S.open("enchant"); S.sel = {"src": "hand", "i": 0}
	var w = p.weapons[0]
	S.ensure_offers(w)
	var off: Array = w.get("offers", [])
	check(off.size() == 3, "3 enchantment offers")
	if off.size() > 0: S.act("ench", off[0])
	check(w.ench.size() >= 1, "weapon enchanted: %s" % [w.ench])
	S.close()
	# gambler
	S.open("gamble")
	var c1: int = p.coins; S.act("bet", 100)
	check(abs(p.coins - c1) == 100, "bet won or lost exactly 100")
	p.bag.append(DB.make_gear("trk", 1, 1, "ring"))
	S.sel = {"src": "bag", "i": p.bag.size() - 1}; var r0: int = p.bag[p.bag.size() - 1].rar
	for k in 20:
		if p.bag[p.bag.size() - 1].rar > r0: break
		S.sel = {"src": "bag", "i": p.bag.size() - 1}; S.act("gup_item", null)
	check(p.bag[p.bag.size() - 1].rar > r0, "upgrade in place eventually works (rar %d)" % p.bag[p.bag.size() - 1].rar)
	S.sel = {"src": "bag", "i": 0}; var nb: int = p.bag.size(); S.act("gitem", null)
	check(p.bag.size() == nb or p.bag.size() == nb - 1, "staking an item resolves")
	S.close()
	# Site of Grace
	var hp0: float = p.max_hp
	Skills.give_xp(g, 50 + Skills.xp_need(2))   # two levels from EXP
	S.open("grace"); S.act("skup", ["vig", 2]); S.close()
	check(int(g.prog.lv.L) == 3 and int(g.prog.sk.a.vig) == 2, "two levels of EXP, two points into Vigor")
	check(abs(p.max_hp - hp0 - 12.0) < 0.01, "Vigor adds 6 max HP per point (%.1f -> %.1f)" % [hp0, p.max_hp])
	# treasury
	S.open("bank"); S.act("dep", 1000); S.close()
	check(int(g.prog.bank) == 1000, "deposited 1000")
	# down and back up: interest
	g.leave_town(1)
	check(not g.in_town and g.floor_n == 1 and g.enemies.size() > 0, "the Stair-Keep takes you to floor 1")
	g.enter_town(true)
	check(int(g.prog.bank) == 1050, "5%% interest on the way back (%d)" % int(g.prog.bank))
	# a named boss trophy
	g.leave_town(5)
	var gd = g.guard
	check(gd != null and g.floor_n == 5, "floor 5 has its named boss")
	var dmg0: float = p.st.dmg
	gd.hp = 0.0; g._process(0.016)
	check(g.prog.get("trophies", {}).size() == 1, "trophy earned: %s" % [g.prog.get("trophies", {}).keys()])
	check(abs(p.st.dmg - dmg0 - 0.03) < 0.001, "trophy gives +3%% damage")
	# save in town and continue
	g.enter_town(true); g.save_now()
	var sv2 = Saves.load_run(3)
	check(sv2 != null and sv2.town == true, "saved while in town")
	g.to_title(); g.continue_game(3)
	check(g.in_town and int(g.prog.lv.L) >= 3 and int(g.prog.sk.a.vig) == 2 and g.prog.trophies.size() == 1, "continue puts you back in Aldmoor with levels, skills and trophies")
	check(Saves.describe(3).begins_with("In Aldmoor"), "title line: " + Saves.describe(3))
	# a potion
	p.hp = p.max_hp * 0.3; var pots: int = p.potions; p.pot_cd = 0.0; p.drink_potion(g)
	while p.drink_t > 0.0: p.tick(1.0 / 60.0, g)   # drinking takes a moment
	check(p.potions == pots - 1 and p.hp > p.max_hp * 0.69, "potion heals 40%")
	# the keep's double doors open as you walk up, and you walk on into its Great Hall: the same streets, nothing rebuilt
	var T = g.town
	check(T.castle_doors.size() == 2 and T.gate_doors.size() == 2, "the keep's entrance and the West Gate have their double doors")
	var dx: float = AldmoorMap.KEEP_DOOR.position.x + AldmoorMap.KEEP_DOOR.size.x / 2.0
	var dz: float = float(AldmoorMap.KEEP_DOOR.end.y)
	var folk0: Array = g.people.list.map(func(f): return f.node)
	p.x = dx; p.z = dz + 2.5
	for i in 60: T.tick(1.0 / 30.0)
	check(T.castle_open > 0.9 and absf(T.castle_doors[0].rotation.y) > 1.0, "the keep's doors swing open as you come up (%.2f)" % T.castle_open)
	var ok_in := true
	for i in 120:
		var nz: float = p.z - 0.08
		if g.dun.collide(p.x, nz, 0.3): ok_in = false; break
		p.z = nz; T.tick(1.0 / 30.0)
		if T.room == "castle" and p.z < dz - 3.0: break
	check(ok_in and T.room == "castle" and T.inside == "", "walking on through the open doors takes you into the Great Hall, a real room in the streets (%s at %.1f)" % [T.room, p.z])
	for i in 120:
		var nz2: float = p.z + 0.08
		if g.dun.collide(p.x, nz2, 0.3): ok_in = false; break
		p.z = nz2; T.tick(1.0 / 30.0)
		if p.z > dz + 3.0: break
	var folk1: Array = g.people.list.map(func(f): return f.node)
	check(ok_in and T.room == "" and g.in_town and folk0 == folk1, "and straight back out onto the forecourt, with the same townsfolk (nothing rebuilt)")
	# the West Gate: open as you walk up, out into the wild as you walk through; back in through the wild side's open gate
	p.x = T.gate_at.x + 2.0; p.z = T.gate_at.y
	for i in 60: T.tick(1.0 / 30.0)
	check(T.gate_open > 0.9, "the West Gate opens by itself as you walk up (%.2f)" % T.gate_open)
	p.x = T.gate_at.x - 0.7; T.tick(1.0 / 30.0)
	check(g.in_wild and not g.in_town, "walking through the open gate takes you out into the wild lands")
	p.x = g.wild.gate.x + 2.5; p.z = g.wild.gate.y
	for i in 60: g.world2.gate_tick(1.0 / 30.0)
	p.x = g.wild.gate.x; g.world2.gate_tick(1.0 / 30.0)
	check(g.in_town, "and walking back through Aldmoor's open gate from outside takes you home, no key")
	print("TOWNTEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	Saves.delete_slot(3)
	get_tree().quit()
