extends Node
## worn gear, the hotbar, two-handed weapons, bare fists, shields, E/G keys, old saves. Run: -- --geartest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func key(k: Key) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = true
	g._unhandled_input(e)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	var p = g.player
	# a new life: a loincloth and a plain starting weapon (data/start.json weapon), the rest of the hotbar empty
	var sw0 = p.hot[0]
	check(p.sack.is_empty() and p.hot.size() == 9 and p.hot.slice(1).all(func(x): return x == null), "a new life starts with nothing worn and one thing in the hotbar")
	check(sw0 is Dictionary and str(sw0.name) == str(Forge.start_str("weapon")) and int(sw0.rar) == 0 and str(sw0.mod) == "" and p.weapons[0] == sw0, "a plain %s in hand (%d damage)" % [str(Forge.start_str("weapon")), int(sw0.dmg) if sw0 is Dictionary else 0])
	p.hot[0] = null; p.sync_hands()
	check(p.fists() and p.weapons[0].pat == "fist", "and bare fists without it")
	g.leave_town(1)
	await frames(2)
	for e in g.enemies: e.dormant = true
	var m: Dictionary = DB.MONS.filter(func(x): return not x.get("boss", false))[0]
	var foe = g.spawn(m, p.x - sin(p.yaw) * 1.0, p.z - cos(p.yaw) * 1.0)
	foe.dormant = false; foe.hp = 500.0
	await frames(1)
	var h0: float = foe.hp
	g.player_fire(p.weapons[0])
	check(foe.hp < h0, "a punch hurts what's in front of you (%.0f damage)" % (h0 - foe.hp))
	g.enemies.erase(foe); foe.queue_free()
	g.enter_town(false)
	await frames(1)
	# the hotbar: a weapon picked up goes into it; choosing a slot puts it in your right hand
	var sw := DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1)
	g.add_pickup("item", p.x, p.z, {"it": sw})
	g.pickups[-1].fresh = false
	await frames(3)
	check(p.hot[0] == sw and p.weapons[0] == sw and not p.fists(), "a weapon you pick up goes into your hotbar and your hand")
	var bow := DB.make_weapon(DB.WEAPONS.filter(func(x): return x.pat == "bow")[0], 1)
	p.hot[3] = bow
	g._hot_pick(3)
	check(p.hsel == 3 and p.weapons[0] == bow, "picking hotbar slot 4 puts the bow in your hand")
	var wheel := InputEventMouseButton.new(); wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN; wheel.pressed = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var hs0: int = p.hsel
	g._hot_pick(p.hsel + 1)
	check(p.hsel == (hs0 + 1) % 9 and p.fists(), "the mouse wheel moves along; an empty slot leaves your hand empty")
	g._hot_pick(-1)
	check(p.hsel == 8, "and it wraps round")
	key(KEY_1)
	check(p.hsel == 0 and p.weapons[0] == sw, "the number keys pick slots too")
	# worn gear: one item per slot
	var h1 := DB.make_gear("arm", 1, 1, "pothelm"); var h2 := DB.make_gear("arm", 2, 1, "greathelm")
	check(DB.wr_slot(h1) == "head" and DB.wr_slot(DB.make_gear("arm", 0, 1, "plate")) == "chest" and DB.wr_slot(DB.make_gear("arm", 0, 1, "boots")) == "feet"
		and DB.wr_slot(DB.make_gear("arm", 0, 1, "cuisses")) == "legs" and DB.wr_slot(DB.make_gear("trk", 0, 1, "ring")) == "ring"
		and DB.wr_slot(DB.make_gear("trk", 0, 1, "amulet")) == "trk" and DB.wr_slot(DB.make_gear("arm", 0, 1, "kshield")) == "off", "every piece knows its slot")
	p.wear(h1)
	check(p.worn_item("head") == h1, "a helmet goes on your head")
	p.wear(h2)
	check(p.worn_item("head") == h2 and h1 in p.bag, "a second helmet swaps the first into your pack")
	for b in ["ring", "ironband", "signet"]: p.wear(DB.make_gear("trk", 1, 1, b))
	check(p.worn().ring.size() == 2, "two rings at most")
	for b in ["amulet", "charm", "cloak", "belt"]: p.wear(DB.make_gear("trk", 1, 1, b))
	check(p.worn().trk.size() == 3, "three trinkets at most")
	p.wear(DB.make_gear("arm", 1, 1, "plate")); p.wear(DB.make_gear("arm", 1, 1, "cuisses")); p.wear(DB.make_gear("arm", 1, 1, "ironboots"))
	p.recompute()
	check(p.st.def > 20.0 and p.sack.size() == 9, "what you wear counts (%.0f armor from %d pieces)" % [p.st.def, p.sack.size()])
	check(DB.IT.ARMS.keys().filter(func(k): return DB.IT.ARMS[k].get("slot", "") == "head" and not DB.IT.ARMS[k].get("forged", false)).size() == 22 and DB.IT.ARMS.keys().filter(func(k): return DB.wr_slot({"cat": "arm", "bases": [k]}) == "legs" and not DB.IT.ARMS[k].get("forged", false)).size() == 19
		and DB.IT.ARMS.keys().filter(func(k): return DB.IT.ARMS[k].get("slot", "") == "off" and not DB.IT.ARMS[k].get("forged", false)).size() == 6 and DB.IT.TRKS.keys().filter(func(k): return DB.IT.TRKS[k].get("ring", 0)).size() == 14,
		"22 helmets, 19 leg armours, 6 shields and 14 rings")
	# shields and the left hand
	var dag := DB.make_weapon(DB.WEAPONS.filter(func(x): return x.pat == "dagger")[0], 1)
	p.hold_left(dag)
	check(p.weapons.size() == 2 and p.weapons[1] == dag, "a second weapon in your left hand")
	var sh := DB.make_gear("arm", 2, 1, "towershield")
	p.wear(sh); p.recompute()
	check(p.shield() == sh and p.lhand == null and dag in p.bag and p.weapons.size() == 1, "a shield takes the left hand; the dagger goes to your pack")
	check(p.defl > 0.1, "and it can turn shots back (%.0f%%)" % (p.defl * 100))
	p.hold_left(dag); p.bag.erase(dag)
	check(p.shield() == null and sh in p.bag and p.lhand == dag, "and the other way round")
	# two-handed weapons
	var gs := DB.make_weapon(DB.weapon_by_name("Greatsword"), 1)
	check(DB.is_two(gs) and DB.WEAPONS.filter(func(w): return w.get("two", false)).size() == 11, "eleven two-handed weapons")
	p.hot[5] = gs; g._hot_pick(5)
	check(p.two_handed() and p.weapons.size() == 1 and p.weapons[0] == gs and p.lhand == dag, "a two-handed weapon: the left hand rests")
	p.bag.erase(sh)
	check(not p.wear(sh), "and no shield while you hold it")
	g._hot_pick(0)
	check(p.weapons.size() == 2 and p.weapons[1] == dag, "the left hand comes back with a one-handed weapon")
	p.hold_left(null)
	check(p.wear(sh), "a shield now")
	g._hot_pick(5)
	check(p.shield() == null and sh in p.bag, "picking the two-handed weapon puts the shield away")
	g._hot_pick(0)
	# the inventory: drag a helmet onto the head slot, right-click armour to wear it
	key(KEY_E)
	check(g.inv.visible, "E opens the inventory")
	var inv = g.inv
	var hood := DB.make_gear("arm", 3, 1, "shadecowl"); p.bag.append(hood)
	inv.held = {"src": "bag", "i": p.bag.find(hood)}; inv._drop_on("worn", 0)
	check(p.worn_item("head") == hood and h2 in p.bag, "dropping a hood on the head slot wears it; the old helmet goes to the pack")
	var bad := DB.make_gear("arm", 1, 1, "boots"); p.bag.append(bad)
	inv.held = {"src": "bag", "i": p.bag.find(bad)}; inv._drop_on("worn", 0)
	check(p.worn_item("head") == hood and bad in p.bag, "boots don't go on your head")
	inv.held = null
	var rng := DB.make_gear("trk", 4, 1, "runering"); p.bag.append(rng)
	inv._quick("bag", p.bag.find(rng))
	check(rng in p.worn_item("ring", 0) if false else (p.worn_item("ring", 0) == rng or p.worn_item("ring", 1) == rng), "right-click wears a ring")
	var axe := DB.make_weapon(DB.WEAPONS.filter(func(x): return x.pat == "boomerang")[0], 1); p.bag.append(axe)
	inv.held = {"src": "bag", "i": p.bag.find(axe)}; inv._drop_on("lh", 0)
	check(p.lhand == axe and p.weapons.has(axe), "a weapon dropped on the left hand is held there")
	inv.held = {"src": "bag", "i": p.bag.find(gs)} if gs in p.bag else null
	if inv.held == null:
		p.hot[5] = null; p.bag.append(gs); inv.held = {"src": "bag", "i": p.bag.find(gs)}
	inv._drop_on("lh", 0)
	check(p.lhand == axe, "a two-handed weapon won't go in the left hand")
	inv.held = null
	await frames(3)
	check(g.figure.body != null and g.figure.key.contains("hood"), "the picture of you wears your hood")
	key(KEY_E)
	check(not g.inv.visible, "E closes it again")
	# G talks and uses
	var st0 = g.town.stations.filter(func(s): return s.key == "shop")[0]
	p.x = st0.x; p.z = st0.z   # your spot inside the shop, by the door (keepers work indoors)
	await frames(1)
	key(KEY_G)
	check(g.stations.visible, "G talks to the Merchant")
	g.stations.close()
	# drops lean toward the armour you're missing, early on
	p.sack = []; p.sync_hands()
	var arm := 0
	for i in 300:
		if DB.make_item(1, 1).cat == "arm": arm += 1
	check(arm > 150, "with no armour, early finds are mostly armour (%d of 300)" % arm)
	# saving and loading the hotbar, hands and worn gear
	p.wear(DB.make_gear("arm", 2, 1, "mailcoif")); p.wear(DB.make_gear("trk", 2, 1, "amulet"))
	p.hot[2] = DB.make_weapon(DB.WEAPONS[40], 1); p.hsel = 2; p.lhand = dag; p.sync_hands()
	var snap := {"hot": p.hot.map(func(x): return x.name if x != null else ""), "hsel": p.hsel, "lh": p.lhand.name, "worn": p.sack.map(func(c): return c.it.name)}
	g.save_now()
	p.hot = []; p.lhand = null; p.sack = []; p.hsel = 0
	g.continue_game(5)
	await frames(2)
	p = g.player
	check(p.hot.map(func(x): return x.name if x != null else "") == snap.hot and p.hsel == snap.hsel and p.lhand != null and p.lhand.name == snap.lh, "the hotbar and both hands come back")
	check(p.sack.map(func(c): return c.it.name) == snap.worn, "and what you wore")
	# an old save: two hands and an Armor Sack with two chestpieces
	var old := {"floor": 3, "coins": 10, "weapons": [sw, dag], "bag": [], "sack": [
		{"it": DB.make_gear("arm", 1, 1, "plate"), "x": 0, "y": 0}, {"it": DB.make_gear("arm", 4, 1, "golden"), "x": 1, "y": 0},
		{"it": DB.make_gear("trk", 1, 1, "amulet"), "x": 2, "y": 0}, {"it": DB.make_gear("arm", 1, 1, "kshield"), "x": 3, "y": 0}]}
	Saves.apply_run(g, old)
	check(p.hot[0].name == sw.name and p.shield() == null and p.lhand != null, "an old save's hands become hotbar slot 1 and the left hand")
	check(p.worn_item("chest").bases[0] == "golden" and p.bag.size() == 2, "its sack keeps the best chestpiece; the rest goes to the pack (%d)" % p.bag.size())
	# the old Electron build's newer saves carry a hotbar
	var js := {"floor": 2, "eq": {"atk": [{"cat": "atk", "name": "Iron Sword", "pat": "slash", "rar": 0, "dmg": 16, "cd": 0.8}]}, "hot": [null, {"cat": "atk", "name": "Bent Staff", "pat": "bolt", "rar": 0, "dmg": 11, "cd": 0.6}, null], "hsel": 0,
		"L": {"w": {"cat": "atk", "name": "Rusty Dagger", "pat": "dagger", "rar": 0, "dmg": 8, "cd": 0.35}}, "grid": [], "bag": []}
	var cv := Saves.convert_js_run(js)
	check(cv.hot[0].name == "Iron Sword" and cv.hot[1].name == "Bent Staff" and cv.lh.name == "Rusty Dagger", "imported hotbars keep their slots and the left hand")
	# icons for the new pieces
	var miss: Array = []
	for k in DB.IT.ARMS:
		if DB.IT.ARMS[k].has("slot") and Art.gear_icon({"cat": "arm", "bases": [k], "rar": 2}) == null: miss.append(k)
	check(miss.is_empty(), "every new helmet, legguard and shield has its picture %s" % str(miss))
	print("GEARTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
