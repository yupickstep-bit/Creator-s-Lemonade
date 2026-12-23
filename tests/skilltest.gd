extends Node
## skills and EXP, stamina and mana, sprinting and the dodge roll, the Level Up page, heavy two-handed attacks,
## magic that grows, Charisma prices, graves and loot that fades. Run: -- --skilltest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	# an old save's coin-bought Site of Grace attributes fold into the skills, smithing stays where it was
	g.prog = {"lv": {"L": 9, "a": {"vig": 4, "str": 3, "area": 2, "smith": 2}}}
	var K := Skills.sk(g)
	check(K.L == 9 and K.a.vig == 4 and K.a.str == 3 and K.pts == 2, "old Grace levels fold into skills (unknown ones come back as points)")
	check(Skills.skill(g, "smith") == 2 and g.craft.smith_level() == 3, "Smithing stays with the Crafting Table")
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	var p = g.player
	K = Skills.sk(g)
	check(K.L == 1 and K.xp == 0 and K.pts == 0, "a new save starts at level 1")
	check(is_equal_approx(p.max_hp, 100.0) and is_equal_approx(p.stam_max(), 100.0) and is_equal_approx(p.mana_max(), 100.0), "100 health, 100 stamina, 100 mana")
	check(is_equal_approx(float(p.st.regen), 2.0) and float(p.st.crit) < 0.001, "2 health back a second and no critical hits")
	check(Skills.xp_need(1) == 50 and Skills.xp_need(10) == roundi(50.0 * pow(10, 1.55)), "EXP to the next level grows (50 at level 1)")
	# EXP from kills
	g.leave_town(3)
	await frames(2)
	for e in g.enemies: e.dormant = true
	var m: Dictionary = DB.MONS.filter(func(x): return not x.get("boss", false) and not x.get("elder", false))[0]
	var foe = g.spawn(m, p.x + 30, p.z)
	var fx: float = Skills.xp_for(g, foe)
	foe.hp = 0.0
	var x0 := float(K.xp)
	await frames(2)
	check(float(Skills.sk(g).xp) > x0 and absf(fx - 6.0 * pow(4.0, 1.25)) < 0.5, "a kill gives EXP (%.1f on floor 3)" % fx)
	check(not g.xp_fl.is_empty(), "and a +EXP number floats up")
	g.xp_fl.clear()
	foe = g.spawn(m, p.x + 30, p.z); foe.worth = 2.0; foe.hp = 0.0
	await frames(2)
	check(not g.xp_fl.is_empty() and absi(int(g.xp_fl[-1].n) - roundi(fx * 2.0)) <= 1, "one that stands for two gives twice as much")
	K = Skills.sk(g); K.L = 1; K.xp = 0; K.pts = 0   # (that was a level: back to the first)
	var bm: Dictionary = DB.MONS.filter(func(x): return x.get("boss", false))[0]
	var bf = g.spawn(bm, p.x + 30, p.z + 3)
	check(absf(Skills.xp_for(g, bf) - 10.0 * fx) < 0.5, "bosses give ten times as much")
	g.enemies.erase(bf); bf.queue_free()
	var up := Skills.give_xp(g, 400.0)
	K = Skills.sk(g)
	check(up >= 2 and K.L == 1 + up and K.pts == 2 * up, "levelling up gives 2 skill points a level (%d levels)" % up)
	# spending points
	var hp0: float = p.max_hp
	check(Skills.raise(g, "vig", 1) == 1 and is_equal_approx(p.max_hp, hp0 + 6.0), "Vigor: +6 health a point")
	Skills.raise(g, "end", 1)
	check(is_equal_approx(p.stam_max(), 102.0), "Endurance: +2 stamina")
	Skills.raise(g, "int", 1)
	check(is_equal_approx(p.mana_max(), 103.0), "Intelligence: +3 mana")
	K = Skills.sk(g)
	var left := int(K.pts)
	check(Skills.raise(g, "str", 99) == left and int(K.pts) == 0, "you can't spend points you don't have")
	K.pts = 500; K.a.lck = 149
	check(Skills.raise(g, "lck", 5) == 1 and Skills.skill(g, "lck") == 150, "every skill stops at 150")
	K.pts = 0
	# the Level Up page draws, and respec gives every point back
	g.stations.open("grace"); g.stations.queue_redraw(); await frames(2)
	check(g.stations.visible and g.stations.mode == "grace", "the Level Up page opens")
	g.stations.close()
	p.coins = 1000000
	var spent := 0
	for k in K.a: spent += int(K.a[k])
	check(Skills.respec(g) and int(Skills.sk(g).pts) == spent and Skills.skill(g, "vig") == 0, "unlearning every skill gives the points back for coins")
	# stamina: swinging costs it, running dry leaves you out of breath until a quarter is back
	var sw := DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1)
	p.hot[0] = sw; p.select_hot(0); p.sync_hands()
	p.stam = 100.0; p.wcd = [0.0, 0.0]
	p.try_fire(g, 0)
	check(absf(p.stam - (100.0 - Skills.stam_cost("slash"))) < 0.01, "a sword swing costs stamina (%.1f)" % Skills.stam_cost("slash"))
	p.stam = 1.0; p.wcd = [0.0, 0.0]; p.try_fire(g, 0)
	check(p.exh and p.stam == 0.0, "running out leaves you out of breath")
	p.wcd = [0.0, 0.0]; var cd0: float = p.wcd[0]; p.try_fire(g, 0)
	check(p.wcd[0] == cd0, "and you can't swing until you catch it")
	for i in 60: p.bars_tick(0.05)
	check(not p.exh and p.stam > 25.0, "stamina comes back (%.0f after 3 s)" % p.stam)
	# mana: spells cost mana and make your magic grow
	var staff := DB.make_weapon(DB.weapon_by_name("Bent Staff"), 1)
	check(Skills.magic(staff.pat), "a staff is a spell weapon")
	p.hot[1] = staff; p.select_hot(1); p.sync_hands()
	p.mana = 100.0; p.wcd = [0.0, 0.0]
	var mp0 := float(Chars.me().mp)
	p.try_fire(g, 0)
	check(absf(p.mana - (100.0 - Skills.mana_cost(g, staff.pat))) < 0.01 and float(Chars.me().mp) > mp0, "a spell costs mana and your magic grows")
	var mp_keep: float = Chars.me().mp; Chars.me().mp = 100.0
	check(absf(Skills.mag_pow(g) - 2.5) < 0.001, "magic power is 1 + 0.15·√(magic)")
	var d_low: float = p.w_dmg(staff)
	Skills.sk(g).a.int = 50; p.recompute()
	check(p.w_dmg(staff) > d_low * 1.5, "Intelligence makes spells hit harder")
	var dsw0: float = p.w_dmg(sw)
	Skills.sk(g).a.str = 50; p.recompute()
	check(absf(p.w_dmg(sw) / dsw0 - 1.5) < 0.01, "Strength makes weapons hit harder (+1% a point)")
	p.mana = 1.0; p.wcd = [0.0, 0.0]; p.try_fire(g, 0)
	check(p.mana == 1.0, "no mana, no spell")
	# the dodge roll: costs stamina, nothing can touch you for a moment
	p.stam = 100.0; p.exh = false; p.dash_cd = 0.0
	p.try_dash()
	check(p.dash_t > 0.3 and p.inv >= 0.42 and p.stam < 100.0 and p.roll_t == 0.0, "the dodge roll: a longer tumble, untouchable, costs stamina")
	var hp1: float = p.hp
	p.hurt_by(30.0, "")
	check(p.hp == hp1, "nothing hurts you mid-roll")
	p.dash_t = -1.0; p.dash_cd = 0.0; p.stam = 5.0
	p.try_dash()
	check(p.dash_t < 0.0, "too tired to roll on an empty bar")
	p.dash_t = -1.0
	# sprinting
	p.stam = 100.0; p.exh = false
	p.sh_down = true; p.sh_t = 0.5
	p.sprint = true
	var s0: float = p.stam
	p.bars_tick(0.5)
	check(p.stam < s0, "sprinting uses stamina")
	p.sprint = false; p.sh_down = false
	# heavy attacks with a two-handed weapon
	var gs := DB.make_weapon(DB.weapon_by_name("Greatsword"), 1)
	p.hot[2] = gs; p.select_hot(2); p.sync_hands()
	check(p.two_handed(), "holding a two-handed weapon")
	var f2 = g.spawn(m, p.x - sin(p.yaw) * 1.0, p.z - cos(p.yaw) * 1.0); f2.dormant = false; f2.hp = 5000.0
	await frames(1)
	p.stam = 100.0; p.wcd = [0.0, 0.0]
	var cdn: float = p.w_cd(gs)
	p.try_fire(g, 0, true)
	check(absf(p.wcd[0] - cdn * 1.75) < 0.01 and absf(p.stam - (100.0 - Skills.stam_cost(gs.pat, true))) < 0.01 and p.hvy_t > 0.0, "a heavy attack: slower, costs 2.4× the stamina")
	if not p.strike.is_empty(): p.land_strike(g)   # melee damage lands at the strike frame of the swing
	check(g.shake_t > 0.3, "and shakes the ground")
	var wh := gs.duplicate(); wh.heavy = true
	check(absf(p.w_dmg(wh) / p.w_dmg(gs) - 1.75) < 0.01, "and lands 1.75× as hard")
	g.enemies.erase(f2); f2.queue_free()
	# Charisma makes the merchant cheaper; selling still goes by the full value
	var it := DB.make_item(2, 3)
	var pr0: int = g.stations.price(it); var sv0: int = g.stations.sell_val(it)
	Skills.sk(g).a.cha = 100
	check(g.stations.price(it) < pr0 and g.stations.sell_val(it) == sv0, "Charisma lowers prices (%d → %d)" % [pr0, g.stations.price(it)])
	# graves: everything you carry stays where you fell
	g.enter_town(false); await frames(1)
	g.leave_town(4); await frames(2)
	for e in g.enemies: e.dormant = true
	p.bag = [DB.make_item(1, 4), DB.make_item(2, 4)]
	p.coins = 321; p.mats = {"iron": 3}
	var worn_before: int = p.sack.size()
	CombatFeel.D().death.s = 0.0   # (no slow fall here: --feeltest walks through one)
	p.hp = 0.0
	await frames(2)
	check(g.in_town and not g.over and p.hp == p.max_hp, "you die and wake in Aldmoor")
	check(p.bag.is_empty() and p.coins == 0 and p.mats.is_empty() and p.fists(), "with nothing in your pack, hands or purse")
	check(p.sack.size() == worn_before, "but still wearing your gear")
	var G: Dictionary = g.graves.list()[0] if g.graves.list().size() > 0 else {}
	check(G.get("fr", "") == "X" and int(G.get("fl", 0)) == 4 and G.items.size() == 5 and G.coins == 321, "a grave on floor 4 holds it all (%d items)" % G.get("items", []).size())
	check(g.death_t > 0.0 and g.death_msg[0].contains("floor 4"), "the death card says where")
	check(g.graves.lines().size() == 1 and g.graves.lines()[0].t.contains("left"), "the tracker counts it down")
	check(Saves.load_run(5) != null, "the run carries on: its save is kept")
	g.leave_town(4); await frames(3)
	check(g.graves.mesh.size() == 1, "back on floor 4, the sack waits near where you come in")
	var at: Vector2 = g.graves.pos.values()[0]
	p.x = at.x; p.z = at.y
	await frames(2)
	check(g.graves.list().is_empty() and p.bag.size() == 2 and not p.fists() and p.hot.filter(func(h): return h != null).size() + (1 if p.lhand != null else 0) == 3 and p.coins >= 321 and int(p.mats.get("iron", 0)) == 3, "walking to it takes everything back, weapons to the hands and slots they came from")
	# the first floors leave you your coins (data/start.json keep_coins_floors); deeper down, the wild and gates take them
	var kf := int(Forge.start_num("keep_coins_floors", 0.0))
	check(kf == 3, "you keep your coins on the first three floors (%d)" % kf)
	for at2 in [1, 3, 4, "the wild", "a gate"]:
		p.bag = []; p.set_hands([DB.make_item(0, 1, "atk")]); p.mats = {}; p.coins = 974; g.prog.graves = []
		g.enter_town(false); await frames(1)
		if at2 is int: g.leave_town(at2)
		else: g.enter_wild()
		await frames(2)
		if str(at2) == "a gate": g.gates.enter(g.gates.make_gate(p.x + 6.0, p.z, "E", "")); await frames(3)
		g.stock = g.stock.filter(func(o): return o.cat == "arm")   # all his weapons and potions are sold
		p.hp = 0.0; await frames(3)
		var keep: bool = at2 is int and at2 <= 3
		var S2: Dictionary = g.graves.list()[-1]
		var said := str(g.death_msg[1])
		check(p.coins == (974 if keep else 0) and int(S2.coins) == (0 if keep else 974) and S2.items.size() == 1 and p.fists(), "you die in %s: the coins %s, the weapon in the sack" % ["floor %d" % at2 if at2 is int else at2, "stay yours" if keep else "are in the sack too"])
		check(said.contains("You keep your 974 coins") == keep and said.contains("1 item") and said.contains("974 coins"), "and the card says so: \"%s\"" % said.replace("\n", " / "))
		if at2 is String or at2 > 1: continue
		# with them you can go back down at once: a weapon and potions, then the sack
		var stk: Array = g.stock
		check(stk.any(func(o): return o.cat == "potion") and stk.any(func(o): return o.cat == "atk" and str(o.name) in g.stations.PLAIN and g.stations.price(o) < 200), "the Merchant has potions and a plain weapon again")
		var pot: int = p.potions
		g.stations.open("shop")
		g.stations.act("buy", stk.find(stk.filter(func(o): return o.cat == "potion")[0]))
		g.stations.act("buy", stk.find(stk.filter(func(o): return o.cat == "atk")[0]))
		g.stations.close()
		check(p.potions == pot + 1 and p.bag.is_empty() and p.right() != null and not p.fists(), "you buy one of each, and the weapon goes into your empty hand (%d coins left)" % p.coins)
		g.leave_town(1); await frames(3)
		var back: Vector2 = g.graves.pos.values()[0]
		var by: Array = g.pickups.filter(func(o): return o.kind == "vault").map(func(o): return Vector2(o.x, o.z).distance_to(back))
		check(by.size() == 1 and by[0] > 1.2 and not g.dun.is_wall(back.x, back.y), "the sack stands clear of the Vault, not inside it (%.1f m)" % (by + [0.0])[0])
		p.x = back.x; p.z = back.y; await frames(2)
		check(g.graves.list().is_empty() and p.hot.filter(func(o): return o != null).size() == 2 and p.bag.is_empty() and not g.msgs.any(func(m): return str(m.t).contains("0 coins")), "and your first weapon is back on the hotbar too (%s)" % [g.msgs.map(func(m): return m.t)])
	# dead with nothing: the card doesn't send you back for it
	g.enter_town(false); p.bag = []; p.set_hands([]); p.mats = {}; p.coins = 5; g.prog.graves = []
	g.leave_town(1); await frames(2); p.hp = 0.0; await frames(3)
	check(g.graves.list().is_empty() and not str(g.death_msg[1]).contains("Get back") and p.coins == 5, "nothing lost, nothing to fetch: \"%s\"" % str(g.death_msg[1]).replace("\n", " / "))
	# a saved stock kept no potion: he always has some
	g.save_now(); g.continue_game(5); await frames(2)
	check(g.stock.any(func(o): return o.cat == "potion"), "the Merchant still has potions after a load (%s)" % [g.stock.map(func(o): return o.cat)])
	g.enter_town(false); g.leave_town(4); await frames(2)
	for e in g.enemies: e.dormant = true
	# a grave left too long crumbles
	p.bag = [DB.make_item(1, 4)]
	g.graves.make("test")
	var sk: Dictionary = g.graves.list()[0]; sk.left = 300.0
	await frames(3)
	var l1: float = sk.left
	g.inv.open(); await frames(5)
	check(g.paused() and l1 < 300.0 and sk.left == l1, "its time runs while you play (%.2f s left of 300) and stands still while the game does" % l1)
	g.inv.close(); await frames(1)
	g.save_now(); sk = {}
	var f0: Dictionary = Saves.load_run(5); var p0: Dictionary = Saves.load_prog(5)
	f0.t -= 86400.0; p0.graves[0].t -= 86400.0   # you come back a day later
	Saves._write(Saves.run_path(5), f0); Saves.save_prog(5, p0)
	g.continue_game(5); await frames(2)
	for e in g.enemies: e.dormant = true
	check(g.graves.list().size() == 1 and absf(float(g.graves.list()[0].left) - l1) < 1.0, "a day with the game closed takes nothing off it (%s)" % [g.graves.list().map(func(o): return o.left)])
	p0.graves[0].erase("left"); p0.graves[0].t = float(f0.t) - 200.0   # a sack of an older save: it had 400 s to go when you stopped
	Saves._write(Saves.run_path(5), f0); Saves.save_prog(5, p0)
	g.continue_game(5); await frames(2)
	for e in g.enemies: e.dormant = true
	check(g.graves.list().size() == 1 and absf(float(g.graves.list()[0].left) - 400.0) < 1.0, "an older save's sack keeps the time it had (%s)" % [g.graves.list().map(func(o): return o.left)])
	g.graves.list()[0].left = 0.01
	await frames(2)
	check(g.graves.list().is_empty(), "after 10 minutes it crumbles to dust")
	check(g.graves.list().size() <= Graves.MAX, "no more than 5 at once")
	# dropped loot fades
	g.add_pickup("coin", p.x + 5, p.z, {"v": 3})
	var pc = g.pickups.back()
	await frames(1)
	pc.age = 590.0
	g.graves.despawn_tick(0.0)
	await frames(1)
	g.graves.despawn_tick(0.0)
	check(pc in g.pickups, "dropped coins blink in their last 30 seconds")
	pc.age = 601.0
	g.graves.despawn_tick(0.0)
	check(not (pc in g.pickups), "and fade after 10 minutes")
	# it all saves
	g.save_now()
	var pr: Dictionary = Saves.load_prog(5)
	check(pr.get("sk") is Dictionary and int(pr.sk.a.get("cha", 0)) == 100 and float(Chars.me().mp) > 0.0, "skills save with the slot, magic with the character")
	Chars.me().mp = 0.0; Chars.save()
	print("SKILLTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
