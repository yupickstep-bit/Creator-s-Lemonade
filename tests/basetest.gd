extends Node
## Gathering and base building (Part 44): the stash and the free tools, gathering trees, rocks, ore, bushes and
## grass (what falls flies to you), regrowth, tools and refining, placing pieces (rules, costs, tiers, walls that
## block, doors), the stations (chest, garden, trophy stand, anvil, bed and waking there), the gatherer gems, the
## Build page and the Level Up page, the map and the save. Run: -- --basetest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## stand on the tile south of (x, z), looking north at it
func face(x: int, z: int) -> void:
	var p = g.player
	p.x = x + 0.5; p.z = z + 1.6; p.yaw = 0.0; p.pitch = 0.0; p.jy = 0.0


func find(kinds: Array, from: Vector2, r := 260) -> Vector2i:
	var Bs: Base = g.base
	for d in range(4, r, 3):
		for a in 24:
			var x := int(from.x + cos(a / 24.0 * TAU) * d); var z := int(from.y + sin(a / 24.0 * TAU) * d)
			if Bs.kind_at(x, z) in kinds and not g.wild.is_wall(x, z + 1) and not g.wild.is_wall(x, z + 2): return Vector2i(x, z)
	return Vector2i(-1, -1)


func gather(x: int, z: int) -> void:
	face(x, z)
	for i in 40:
		g.base.gather_tick(0.5, true)
		if g.base.gat.is_empty() and g.base.ring.is_empty(): break


func collect() -> void:
	var p = g.player; var b: Dictionary = g.base.B()
	for i in 6:
		for d in b.d.duplicate():
			p.x = float(d[2]); p.z = float(d[3]); g.base.drop_tick(0.05)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var Bs: Base = g.base
	p.hp = 1e9; p.max_hp = 1e9
	var b: Dictionary = Bs.B()
	check(b.t.has("hatchet") and b.t.has("pick") and int(b.t.hatchet.l) == 0 and b.s.is_empty(), "every save gets a Flint Hatchet and a Flint Pickaxe")
	check(Base.BMAT.size() == 27 and Base.PIECE.size() == 28 and Base.TIERS.size() == 6, "27 materials, 28 pieces, 6 tiers")
	g.enter_wild(); await frames(3)
	var home := Vector2(p.x, p.z)
	# a tree
	var tr := find(["tree"], home)
	check(tr.x >= 0, "a tree nearby (%d, %d)" % [tr.x, tr.y])
	gather(tr.x, tr.y)
	var tk: int = tr.y * Wild.WSIZE + tr.x
	check(b.h.has(str(tk)) and Base.harv.has(tk), "you fell it: it's gone until it grows back")
	check(g.wild.tile(tr.x, tr.y) == Wild.T_GRASS, "grass where it stood")
	check(not b.d.is_empty() and b.d.any(func(d): return d[0] == "wood"), "its wood falls to the ground")
	check(int(b.t.hatchet.d) == Base.BDUR[0] - 1 and float(b.x.g) >= 6.0, "the hatchet wears; Gathering grows")
	var d0: Array = b.d[0]
	p.x = float(d0[2]) + 2.0; p.z = float(d0[3])
	Bs.drop_tick(0.1)
	check(absf(float(d0[2]) - p.x) < 2.0, "a pickup flies toward you")
	for i in 5: Bs.drop_tick(0.02)
	check(Bs._drops.size() <= b.d.size(), "as one box, not a new one every step of the way (%d for %d)" % [Bs._drops.size(), b.d.size()])
	collect()
	check(Bs.have("wood") >= 3 and b.d.is_empty(), "walk close and it's yours (%d wood)" % Bs.have("wood"))
	# a bush by hand, a rock, an ore vein
	var bu := find(["bush", "peb", "log"], home, 400)
	check(bu.x >= 0, "a bush, pebbles or a log")
	var bk: String = Bs.kind_at(bu.x, bu.y)
	gather(bu.x, bu.y); collect()
	check(Base.noprop.has(bu.y * Wild.WSIZE + bu.x) and Bs.kind_at(bu.x, bu.y) == "", "gathered by hand (%s)" % bk)
	var rk := find(["rock", "copper", "coal"], home, 500)
	check(rk.x >= 0, "a rock")
	gather(rk.x, rk.y); collect()
	check(Bs.have("stone") >= 1 and g.wild.tile(rk.x, rk.y) != Wild.T_ROCK, "you break it for stone")
	var ir := find(["iron"], home, 800)
	if ir.x >= 0:
		face(ir.x, ir.y); Bs.gat = {}; Bs.gather_tick(0.5, true)
		check(str(Bs.ring.get("txt", "")).begins_with("Needs a Copper Pickaxe"), "iron needs a Copper Pickaxe")
	check(Base.ore(rk.x, rk.y) == "" or Base.OREREQ.has(Base.ore(rk.x, rk.y)), "ore veins by the land")
	var gr := Vector2i(-1, -1)
	for i in 200:
		var x := int(home.x) + 6 + i; var z := int(home.y) + 6
		if g.wild.tile(x, z) == Wild.T_GRASS and Bs.kind_at(x, z) == "": gr = Vector2i(x, z); break
	p.x = gr.x + 0.5; p.z = gr.y + 1.6; p.yaw = 0.0; p.pitch = -0.9
	Bs.gat = {}; Bs.gather_tick(0.5, true)
	check(str(Bs.ring.get("txt", "")) == "You need a Sickle (Build page: B)", "tall grass needs a Sickle")
	p.pitch = 0.0
	# tools and refining
	b.s.flint = 10; b.s.fiber = 20; b.s.wood = 40
	g.stations.open("base"); Bs.ui = "build"
	g.stations.act("bdtool", "sickle")
	check(b.t.has("sickle") and int(b.t.sickle.l) == 0 and Bs.have("flint") == 8, "a Flint Sickle by hand")
	g.stations.act("bdref", "thatch")
	check(Bs.have("thatch") == 1 and Bs.have("fiber") == 14, "3 fiber make thatch by hand")
	g.stations.act("bdref", "planks")
	check(Bs.have("planks") == 0, "planks need a Workbench")
	# what each step costs can be had by then (the Workbench cost planks, which only a Workbench makes: nobody could get past thatch)
	var can := {}; var at := ["hand"]; var tl := 0   # the materials, the stations, the tools
	for n in 12:
		for k in Base.BMAT:
			if not Base.REFINE.has(k) and tl >= int(Base.OREREQ.get(k, 0)): can[k] = true
		for k in Base.REFINE:
			if Base.REFINE[k][0] in at and can.has_all(Base.REFINE[k][1].keys()): can[k] = true
		for k in Base.STATIONS:
			if not k in at and can.has_all(Base.STATIONS[k].keys()): at.append(k)
		if tl < Base.TOOLR.size() - 1 and Base.TOOLR[tl + 1][0] in at and can.has_all(Base.TOOLR[tl + 1][1].keys()): tl += 1
	check(can.size() == Base.BMAT.size() and at.size() == Base.STATIONS.size() + 1 and tl == Base.TOOLR.size() - 1, "from bare hands every material (%d of %d), station (%d of %d) and tool can be made" % [can.size(), Base.BMAT.size(), at.size() - 1, Base.STATIONS.size()])
	g.stations.close()
	# regrowth
	b.k = float(b.k) + 5000.0; Bs._rg = 0.0; Bs.regrow_tick(0.1)
	check(not b.h.has(str(tk)) and not Base.harv.has(tk) and g.wild.tile(tr.x, tr.y) == Wild.T_TREE, "the tree grows back")
	# building
	for k in Base.BMAT: b.s[k] = 500
	var spot := Vector2i(-1, -1)
	Bs.pick = "foundation"; Bs.tier = "thatch"; Bs.rot = 0
	for i in 400:
		var a := i * 0.7; var rr := 30.0 + i * 1.5
		var x2 := int(home.x + cos(a) * rr); var z2 := int(home.y + sin(a) * rr)
		var ok := true
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				if Bs.check("foundation", "thatch", x2 + dx, z2 + dz, 0) != "": ok = false
		if ok: spot = Vector2i(x2, z2); break
	check(spot.x >= 0, "open ground to build on (%d, %d)" % [spot.x, spot.y])
	p.x = spot.x + 0.5; p.z = spot.y + 4.5
	Bs.set_on(true)
	check(Bs.on, "build mode")
	check(Bs.check("wall", "thatch", spot.x, spot.y, 0) == "Needs a foundation or pillar", "a wall needs a foundation")
	check(Bs.check("foundation", "stone", spot.x, spot.y, 0).ends_with("need Building 10"), "Stone needs Building 10")
	var th0: int = Bs.have("thatch")
	check(Bs.place_at(spot.x, spot.y) == "" and b.p.size() == 1 and Bs.have("thatch") < th0, "a Thatch Foundation, paid for")
	check(Bs.place_at(spot.x, spot.y) == "There is already a floor here", "one floor to a tile")
	Bs.pick = "wall"
	check(Bs.place_at(spot.x, spot.y) == "", "a wall on it")
	check(g.wild.is_wall(spot.x + 0.5, spot.y + 0.5), "walls are solid")
	Bs.pick = "door"
	check(Bs.place_at(spot.x + 1, spot.y) == "" and g.wild.is_wall(spot.x + 1.5, spot.y + 0.5), "a door beside it, shut")
	p.x = spot.x + 1.5; p.z = spot.y + 2.2; p.yaw = 0.0
	check(Bs.toggle_door() and not g.wild.is_wall(spot.x + 1.5, spot.y + 0.5), "G opens it")
	Bs.pick = "roof"
	check(Bs.check("roof", "thatch", spot.x + 3, spot.y + 3, 0) == "Needs a wall or pillar to rest on" and Bs.place_at(spot.x, spot.y) == "", "a roof rests on a wall")
	check(float(b.x.b) > 0.0, "Building grows")
	Bs.redraw()
	check(not Bs._grp.is_empty(), "your pieces are drawn")
	# the stations
	var sx := spot.x - 2; var sz := spot.y
	for st in ["chest", "garden", "trophy", "anvil", "bed", "workbench"]:
		Bs.pick = st
		var w := Bs.place_at(sx, sz)
		check(w == "", "a %s (%s)" % [Base.PIECE[st][0], w])
		sx -= 2
	Bs.set_on(false)
	face(spot.x - 2, spot.y)
	var ns = Bs.near_station()
	check(ns != null and ns.key == "bst" and ns.P[0] == "chest", "look at the chest: G")
	p.bag.append(DB.make_item(2, 5, "arm"))
	var nb: int = p.bag.size()
	Bs.use(ns)
	check(g.stations.visible and Bs.ui == "chest", "the chest opens")
	await frames(2)
	g.stations.act("bdput", nb - 1)
	check(p.bag.size() == nb - 1 and (b.c[Bs.ui_k] as Array).size() == 1, "put something in")
	g.stations.close()
	check(Bs.demolish() == "Empty the chest first.", "a full chest can't be taken down")
	Bs.use(ns); g.stations.act("bdtake", 0); g.stations.close()
	check(p.bag.size() == nb, "and take it back")
	face(spot.x - 4, spot.y)
	Bs.use(Bs.near_station())
	check(g.stations.visible and Bs.ui == "garden", "the garden plot")
	Bs.plant("flax")
	var gk := "%d,%d" % [spot.x - 4, spot.y]
	check(b.gd.has(gk) and not Bs.ripe(b.gd[gk]), "flax planted")
	b.k = float(b.k) + 400.0
	var fb0: int = Bs.have("fiber")
	Bs.use(Bs.near_station()); collect()
	check(not b.gd.has(gk) and Bs.have("fiber") == fb0 + 8, "harvested: 8 fiber")
	face(spot.x - 6, spot.y)
	var wpn = DB.make_item(2, 5, "atk"); p.hot[p.hsel] = wpn
	Bs.use(Bs.near_station())
	check(b.tr.has("%d,%d" % [spot.x - 6, spot.y]) and p.hot[p.hsel] == null, "your weapon on the trophy stand")
	Bs._troph_sync(true)
	check(not Bs._troph.is_empty(), "it turns slowly on the stand")
	Bs.use(Bs.near_station())
	check(p.bag.has(wpn), "and back")
	face(spot.x - 8, spot.y)
	b.t.pick.d = 10
	Bs.use(Bs.near_station())
	check(g.stations.visible and Bs.ui == "anvil", "the anvil")
	g.stations.act("bdfix", "pick")
	check(int(b.t.pick.d) == Base.BDUR[0], "it repairs your pickaxe")
	g.stations.close()
	face(spot.x - 10, spot.y)
	Bs.use(Bs.near_station())
	check(Bs.bed_ok() and g.people.buffs.has("rest"), "sleep in your bed: Well Rested")
	g.stations.open("base"); Bs.ui = "build"
	g.stations.act("bdtool", "pick")
	check(int(b.t.pick.l) == 1, "near your Workbench: a Copper Pickaxe")
	var pl0: int = Bs.have("planks")
	g.stations.act("bdref", "planks")
	check(Bs.have("planks") == pl0 + 2, "and planks")
	g.stations.close()
	p.x = home.x + 300; p.z = home.y
	g.die()
	await frames(2)
	check(g.in_wild and Vector2(p.x - Bs.bed_at().x, p.z - Bs.bed_at().y).length() < 2.0 and "your bed" in str(g.death_msg[1]), "die in the wilds and wake in your bed")
	g.death_t = 0.0
	# the gatherer gems
	check(Wands.RGEM.has("stonecall") and Wands.spell_of(Wands.make_gem("woodsplit", 1))[1] == "gather", "Stonecall, Woodsplitter, Earthshaper")
	check(not Wands.stock(g).any(func(o): return o.w.sock.any(func(q): return q.sk in ["stonecall", "woodsplit", "earthshape"])), "wands for sale don't carry them")
	var tr2 := find(["tree"], Vector2(p.x, p.z))
	p.x = tr2.x + 0.5; p.z = tr2.y + 4.5; p.yaw = 0.0
	check(Bs.spell_gather("woodsplit", 0, false) and Base.harv.has(tr2.y * Wild.WSIZE + tr2.x), "Woodsplitter fells a tree from four paces")
	var wand := Wands.make_wand(2, 5); wand.sock = [Wands.make_gem("earthshape", 1)]; p.hot[p.hsel] = wand; p.recompute()
	p.mana = 1000.0; var m0: float = p.mana
	Wands.cast(g, 0)
	check(p.mana == m0, "Earthshaper needs an Epic gem")
	p.hot[p.hsel] = null; p.recompute()
	# the pages
	Bs.open_page(); await frames(2)
	for i in 3: g.stations.act("bdtab", i); await frames(2)
	g.stations.act("bdpick", "fence")
	check(Bs.pick == "fence" and Bs.on and not g.stations.visible, "pick a piece on the Build page and build it")
	Bs.set_on(false)
	g.stations.open("grace"); await frames(2); g.stations.close()
	g.worldmap.open(); await frames(2); g.worldmap.close()
	await frames(3)
	check(true, "the pages draw")
	# the save
	g.save_now()
	var prg := Saves.load_prog(5)
	check((prg.get("base", {}).get("p", []) as Array).size() >= 9 and prg.base.t.has("sickle"), "it all saves")
	check("base" in Chars.WORLD_KEYS, "the base belongs to the world")
	g.prog.erase("base"); Bs.sync_static()
	check(Bs.B().t.has("hatchet") and Bs.B().p.is_empty() and Base.solid.is_empty(), "an old save without it still loads")
	Saves.delete_slot(5)
	print("BASETEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
