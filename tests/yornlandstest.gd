extends Node
## The Yornlands near you (scripts/yorn/yornlands.gd, yorn_holds.gd): the war's clock wherever you are, a month away, the clock
## set back, the headline as you come in, a stronghold in its owner's colours, one that changes hands or is left while you stand
## in it, what the war leaves near you, the line at the top, both maps, the journal, and nothing left behind when you leave.
## The numbers themselves: --yornwartest. Run: -- --yornlandstest
var g
var y: Yornlands
var p
var Y: Dictionary
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func told(t: String) -> bool: return g.msgs.any(func(m): return t in str(m.t))


## go and stand somewhere, with the ground made and what stands there built
func go(x: float, z: float) -> void:
	p.x = x; p.z = z; g.wild.stream(x, z, true)
	for i in 30:
		p.x = x; p.z = z; await get_tree().process_frame


func signs(n: Node) -> String:
	var L := n.find_children("*", "Label3D", true, false)
	return " | ".join(L.map(func(l): return l.text.replace("\n", ", ")))


func banners(n: Node, k: String) -> int: return n.find_children("banner_%s*" % k, "Node3D", true, false).size()


## who holds it, and once it stands there: what it looks like
func hold(id: String, own: String, dmg := 0.0) -> void:
	Y.o[id].own = own; Y.o[id].dmg = dmg; Y.o[id].gar = 100.0; Y.o[id].until = 0
	if y.holds.built.has(id): y.holds.unbuild(id)
	await frames(4)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5); g.new_game(5)
	seed(4711); YornWar.rng.seed = 4711
	y = g.yorn; p = g.player; p.max_hp = 1e9; p.hp = 1e9
	Y = y.war(); var now := Time.get_unix_time_from_system()
	# ---------------------------------------------------------------- the clock
	Y.last = now - 61.0; var n0 := int(Y.n); g.realm_t = 0.0
	await frames(3)
	check(int(Y.n) == n0 + 1 and YornWar.here == Vector2.INF, "a minute gone by in Aldmoor: one step of the war")
	var len0: int = g.msgs.size()
	Y.last = now - 30.0 * 86400.0; n0 = int(Y.n)
	y.clock()
	check(int(Y.n) == n0 + 240 and g.msgs.size() == len0 and YornWar.shout.is_empty() and YornWar.events.is_empty(), "a month away: 240 steps at most, and nobody shouts the war at you in town")
	Y.last = now + 9999.0; n0 = int(Y.n)
	y.clock()
	check(int(Y.n) == n0 and absf(float(Y.last) - now) < 60.0, "the clock set back: the war goes on from now")
	# ---------------------------------------------------------------- you come in
	for c in Y.c.duplicate(): Y.c.erase(c)
	Y.b = null; Y.old = 1
	var W := YornWar.at("thal")
	Y.last = Time.get_unix_time_from_system() - 30.0 * 86400.0
	g.enter_wild(W + Vector2(0, 12)); y.clock()
	await frames(8)
	check(y.in_land and told("have knelt to two crowns") and told("Word of the war, ") and not Y.has("old"), "as you come in: what became of the ten camps you knew, and the latest headline")
	check(g.msgs.filter(func(m): return m.c == Yornlands.NEWS).size() == 2, "a month of war is told in one line")
	g.quests._jr_tick()
	check(g.quests.jr().has("sp_war"), "the journal writes the war down")
	Y.c.clear(); Y.b = null; YornWar.shout.clear(); YornWar.gone.clear()
	Y.last = Time.get_unix_time_from_system() + 3000.0   # the war stands still from here on
	# ---------------------------------------------------------------- a stronghold in its owner's colours
	await hold("thal", "varrowmark"); await go(W.x, W.y + 12.0)
	var B: Dictionary = y.holds.built
	check(B.has("thal") and B.thal.own == "varrowmark" and B.thal.look == "clean" and B.size() == 1, "Cinderwatch stands, and nothing else (%s)" % [B.keys()])
	check(banners(B.thal.n, "varrowmark") == 4 and banners(B.thal.n, "saelith") == 0 and "Cinderwatch, held by Varrowmark" in signs(B.thal.n), "its banners and its board say whose it is (%s)" % signs(B.thal.n))
	check(YornWar.live == ["thal"], "the war in the background leaves it to what you see")
	check(y.place() == ["Cinderwatch  ·  held by Varrowmark", false] and YornHolds.at(p.x, p.z) == "thal", "the line at the top: %s" % [y.place()])
	check(g.soundtrack.natural() == "camp", "with a camp's music in it (%s)" % g.soundtrack.natural())
	# it changes hands while you stand in it
	YornWar.take(Y, "thal", "saelith"); await frames(5)
	check(B.thal.own == "saelith" and banners(B.thal.n, "saelith") == 4 and banners(B.thal.n, "varrowmark") == 0 and "held by Saelith" in signs(B.thal.n), "Saelith takes it before your eyes: other cloth, other banners, other words")
	check(y.holds.get_child_count() == 1, "... and nothing of the old one is left (%d)" % y.holds.get_child_count())
	await hold("thal", "saelith", 0.9)
	check(B.thal.look == "worn", "much fought over, it looks it")
	YornWar.leave(Y, "thal", "abandon", 1.0); await frames(5)
	check(B.thal.look == "empty" and banners(B.thal.n, "") == 0 and "nobody holds it" in signs(B.thal.n) and B.thal.n.find_children("*", "OmniLight3D", true, false).is_empty(), "left behind: tents down, the fire out")
	check(y.place() == ["Cinderwatch  ·  nobody holds it", false], "and the line at the top says so")
	# its walls never change, whoever holds it
	var tk := Shattered.tent_at(Shattered.tents()[0])
	check(g.wild.is_wall(W.x + tk.x, W.y + tk.z), "its solid things stay where they were")
	# ---------------------------------------------------------------- what the war leaves near you
	var a := await _open_ground()
	check(y.find("merchant") and y.stations.size() == 1 and y.stations[0].key == "cart", "a trader crosses the plateaus with a cart")
	if not y.stations.is_empty():
		var s: Dictionary = y.stations[0]
		check(Vector2(s.x, s.z).distance_to(a) < 50.0 and Wild.sp_f(int(s.x) >> 2, int(s.z) >> 2) == 0 and not g.wild.is_wall(s.x, s.z), "near you, on firm ground")
		p.x = s.x + 1.0; p.z = s.z; await frames(2)
		check(is_same(y.near_station(), s), "you can use it")
		Wild.deep = true; check(y.near_station() == null and y.talk_rows().is_empty(), "but not through the rock, from the chasm floor below"); Wild.deep = false
		var tt: Dictionary = g.talk_target()
		check(tt.get("name", "") == YornWar.D().finds.trader, "and talk (%s)" % tt.get("name", ""))
		check(y.use() and g.craft.visible and g.craft.mode == "trade", "the use key opens the material trade")
		g.craft.close()
		p.x = s.x + 180.0; y._finds(0.1)
		check(y.finds.is_empty() and y.stations.is_empty(), "far enough away, the trader is gone")
		p.x = a.x; p.z = a.y
	var ch0: int = g.pickups.size()
	g.best_floor = 3
	check(y.find("rumour"), "an old blade in the rubble")
	var IT: Array = g.pickups.slice(ch0).filter(func(q): return q.kind == "item")
	check(IT.size() == 1 and not IT[0].it.has("sb"), "before floor 10 it is an ordinary one")
	y._lost("rumour")
	g.best_floor = 12
	ch0 = g.pickups.size()
	check(y.find("rumour"), "another")
	IT = g.pickups.slice(ch0).filter(func(q): return q.kind == "item")
	check(not g.blades.too_early() and IT.size() == 1 and IT[0].it.has("sb"), "later it is one of Anelse's (%s)" % [IT.map(func(q): return q.it.get("name", ""))])
	y._lost()
	# news comes one line at a time
	g.msgs.clear(); YornWar.shout.assign(["First line.", "Second line."]); y._say_t = 0.0
	await frames(3)
	check(told("First line.") and not told("Second line."), "news is told one line at a time")
	YornWar.shout.clear()
	# ---------------------------------------------------------------- the maps
	Y.o.thal.own = "varrowmark"; Y.o.gath.own = ""
	Y.c.append({"id": 901, "k": "common", "x": a.x + 30.0, "z": a.y, "at": int(Y.n), "len": 9999, "cl": {"varrowmark": 0.0, "saelith": 0.0}})
	Y.b = {"id": "thornmaw", "x": a.x - 700.0, "z": a.y, "hx": a.x, "hz": a.y, "tx": a.x, "tz": a.y, "at": int(Y.n)}
	var M := y.mini_marks()
	check(M.any(func(m): return m[1] == Yornlands.PINK) and M.any(func(m): return m[1] == Yornlands.ORANGE), "the small map has the cocoon and the Great Beast")
	g.world2.fog.fill(1); g.world2.fog_dirty = true
	g.worldmap.open(); g.worldmap.zoom = 0.4; g.worldmap.queue_redraw(); await frames(3)
	var said: Array = g.worldmap.names.map(func(q): return str(q.s))
	var all := " ".join(said)
	check(["Cinderwatch", "Hollow Bastion"].all(func(t): return t in all) and int(g.worldmap.drawn.get("warcamp", 0)) == 8 and int(g.worldmap.drawn.get("kingdom", 0)) >= 2, "the world map draws ten strongholds with their names (%s)" % [g.worldmap.drawn])
	check("Thornmaw" in all, "and the Great Beast with its own")
	check(int(g.worldmap.drawn.get("key:warcamp", 0)) == 2, "the key names both crowns")
	g.worldmap.close(); await frames(1)
	Y.c.clear(); Y.b = null
	# ---------------------------------------------------------------- away
	await go(W.x, W.y + 12.0)
	check(y.holds.built.has("thal"), "back at Cinderwatch")
	y.find("merchant")
	g.enter_town(false, true); await frames(3)
	check(y.holds.get_child_count() == 0 and y.stations.is_empty() and y.finds.is_empty() and YornWar.live.is_empty() and not y.in_land and y.get_children().all(func(c): return c is YornHolds or c is YornTroops or c is YornBeasts or c is YornCourt), "in town nothing of it is left standing")
	# ---------------------------------------------------------------- saved
	Y.o.thal.own = "saelith"; Y.sworn = "saelith"
	g.save_now(); g.to_title(); g.continue_game(5); await frames(2)
	check(g.yorn.war().o.thal.own == "saelith" and g.yorn.war().sworn == "saelith" and "yorn" in Chars.WORLD_KEYS, "the war is saved with the world")
	Saves.delete_slot(5)
	print("YORNLANDSTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


## open plateau ground, away from every stronghold, with you standing on it
func _open_ground() -> Vector2:
	var W := YornWar.at("thal")
	for r in range(60, 400, 10):
		for k in 24:
			var q := W + Vector2.from_angle(k * TAU / 24.0) * r
			if YornWar.open_at(q.x, q.y) and not g.wild.is_wall(q.x, q.y):
				await go(q.x, q.y); return q
	return W
