extends RefCounted
## The routes of the simulated players (owner, 23 Dec 2026: "run 20 simulations at the same time playing through this
## game taking different routes"): twenty different people and, since the two kingdoms came, one for their war and one for their beasts, each with a way of their own.
## A route says where its person goes and what they press, in the words a player reads on the screen. How they walk, fight,
## look things over and click is the player's part (tests/sim/bot.gd). Every route goes on for as long as it is given.
## One route: godot --headless --fixed-fps 30 --audio-driver Dummy --path . -- --simplay, with ROUTE=<name> MIN=<minutes>
## SEED=<n> SIM_OUT=<file.jsonl> in the environment. All at once: tools/sim/run.sh.

## words: the plan it writes down. start: "new", or an older character (OLDER). style: see SimBot.style
const ROUTES := {
	"sword": {"words": "I do what the game tells me, step by step: the King, the shops, the Stair-Keep, then floor after floor with my sword.", "start": "new",
		"style": {"kind": "sword", "react": 0.3, "dodge": 0.55, "greed": 0.6, "drink": 0.4, "care": 0.6, "look": 0.5}},
	"careless": {"words": "I am nine. I click everything, sell what I should keep, never roll, drink too late, and try again when I die.", "start": "new",
		"style": {"kind": "any", "react": 0.6, "dodge": 0.0, "greed": 1.0, "drink": 0.1, "care": 0.0, "look": 0.8}},
	"fists": {"words": "Bare hands only. I sell the sword, buy fist powers as soon as there are any, and punch my way down.", "start": "new",
		"style": {"kind": "fist", "react": 0.22, "dodge": 0.75, "greed": 0.4, "drink": 0.4, "care": 0.4, "look": 0.35}},
	"archer": {"words": "I want a bow. I look for one in every shop, keep my distance, and shoot my way down the floors.", "start": "new",
		"style": {"kind": "bow", "react": 0.28, "dodge": 0.6, "greed": 0.5, "drink": 0.45, "care": 0.8, "look": 0.5}},
	"wand": {"words": "I am a mage: a wand and gems from the Wand Shop, spells on 1 to 5, skills on F5 to F8, and an eye on my mana.", "start": "new",
		"style": {"kind": "wand", "react": 0.3, "dodge": 0.5, "greed": 0.5, "drink": 0.45, "care": 0.7, "look": 0.5}},
	"hammer": {"words": "The biggest hammer they sell, and armour. I do not roll much: I hit first and hard.", "start": "new",
		"style": {"kind": "hammer", "react": 0.4, "dodge": 0.2, "greed": 0.6, "drink": 0.35, "care": 0.25, "look": 0.5}},
	"spear": {"words": "Spear and shield. Careful and slow: I block, back off, rest, and look into every corner.", "start": "new",
		"style": {"kind": "spear", "react": 0.3, "dodge": 0.4, "greed": 0.6, "drink": 0.6, "care": 1.0, "look": 0.95}},
	"walker": {"words": "Out by the West Gate at once. I walk the open world by day and night, to the nearest villages and whatever I see on the way.", "start": "new",
		"style": {"kind": "sword", "react": 0.35, "dodge": 0.5, "greed": 0.6, "drink": 0.45, "care": 0.7, "look": 0.8}},
	"rider": {"words": "I want a horse. Then I ride to all five kingdoms, speak with each ruler and look into the shops there.", "start": "new",
		"style": {"kind": "sword", "react": 0.3, "dodge": 0.55, "greed": 0.3, "drink": 0.45, "care": 0.8, "look": 0.4}},
	"rails": {"words": "I do not like walking. Coaches, waystones and the Old Line take me about, to as many places as I can see.", "start": "new",
		"style": {"kind": "sword", "react": 0.35, "dodge": 0.45, "greed": 0.3, "drink": 0.5, "care": 0.9, "look": 0.4}},
	"gates": {"words": "I hunt ranked gates: the easiest first, one after another, and I try to stop one that breaks.", "start": "new",
		"style": {"kind": "sword", "react": 0.25, "dodge": 0.7, "greed": 0.7, "drink": 0.4, "care": 0.5, "look": 0.5}},
	"story": {"words": "I am here for the story. I follow the tracker and the storylines and talk to everybody they send me to.", "start": "new",
		"style": {"kind": "sword", "react": 0.35, "dodge": 0.5, "greed": 0.5, "drink": 0.45, "care": 0.7, "look": 0.6}},
	"trader": {"words": "I trade and make things: every workshop and shop in Aldmoor, the forge, gems, a house, and a base outside.", "start": "new",
		"style": {"kind": "sword", "react": 0.4, "dodge": 0.4, "greed": 0.9, "drink": 0.5, "care": 0.9, "look": 0.7}},
	"lemon": {"words": "The Gilded Lemon: I drink the potions, spread rumours, buy whispers and do the secret missions.", "start": "new",
		"style": {"kind": "sword", "react": 0.3, "dodge": 0.55, "greed": 0.6, "drink": 0.45, "care": 0.6, "look": 0.6}},
	"ruins": {"words": "Old places: ruins and what lies under them, puzzles, writings, caves, and every chest.", "start": "new",
		"style": {"kind": "sword", "react": 0.3, "dodge": 0.55, "greed": 0.9, "drink": 0.45, "care": 0.7, "look": 1.0}},
	"tamer": {"words": "Animals! I catch them, tame them, stable them, pair them, take a pet along and ride about.", "start": "new",
		"style": {"kind": "sword", "react": 0.35, "dodge": 0.5, "greed": 0.4, "drink": 0.5, "care": 0.8, "look": 0.5}},
	"night": {"words": "I only play at night. By day I sleep, if the game lets me; when it is dark I go out.", "start": "new",
		"style": {"kind": "sword", "react": 0.3, "dodge": 0.55, "greed": 0.6, "drink": 0.45, "care": 0.6, "look": 0.6}},
	"deep": {"words": "I have played for days: level 25, down from floor 8 to the Colossus on floor 10, and on toward 15.", "start": "lv25",
		"style": {"kind": "sword", "react": 0.2, "dodge": 0.8, "greed": 0.6, "drink": 0.45, "care": 0.5, "look": 0.4}},
	"end": {"words": "I want to see the end: level 45, floor 18 to the Forgeborn on floor 20, then Endless.", "start": "lv45",
		"style": {"kind": "sword", "react": 0.18, "dodge": 0.9, "greed": 0.5, "drink": 0.45, "care": 0.4, "look": 0.3}},
	"masher": {"words": "I press everything: any key, any button, any page, in and out, save, title, back again.", "start": "new",
		"style": {"kind": "any", "react": 0.6, "dodge": 0.2, "greed": 0.5, "drink": 0.3, "care": 0.2, "look": 0.5}},
	"war": {"words": "Level 78, and off to the Yornlands: every stronghold I can walk to, whoever talks there, a crown to swear to, a cocoon, and the biggest beast there is.", "start": "lv78",
		"style": {"kind": "sword", "react": 0.2, "dodge": 0.8, "greed": 0.6, "drink": 0.45, "care": 0.6, "look": 0.6}},
	"beasts": {"words": "Level 78 and a full belt: all six Great Beasts, one after another, each to its end or mine.", "start": "lv78",
		"style": {"kind": "sword", "react": 0.2, "dodge": 0.85, "greed": 0.5, "drink": 0.45, "care": 0.0, "look": 0.3}},
}
## An older character, as an honest player would have it by then: gear from the floors just above, two points a level, and a
## purse after shopping. (By EXP alone one who clears every floor once is level 13 on floor 8 and 26 on floor 18: these
## have gone over floors more than once, as the owner's route asks for.)
const OLDER := {
	"lv25": {"L": 25, "floor": 8, "coins": 3500, "kills": 420, "a": {"vig": 16, "str": 16, "end": 8, "agi": 4, "dex": 4}},
	"lv45": {"L": 45, "floor": 18, "coins": 14000, "kills": 1600, "a": {"vig": 28, "str": 28, "end": 14, "agi": 8, "dex": 10}},
	"lv78": {"L": 78, "floor": 40, "coins": 60000, "kills": 5200, "a": {"vig": 48, "str": 48, "end": 24, "agi": 14, "dex": 20}},
}
## the weapon patterns each kind of player looks for in a shop
const PATS := {"sword": ["slash"], "bow": ["bow"], "hammer": ["hammer"], "spear": ["spear"], "wand": ["bolt", "beam", "chain"], "fist": [], "any": []}

var falls := 0               # how often this person has died
var grown := 1               # the level whose points it has spent
var bought := {}             # what has been bought once and need not be again


func run(b, route: String) -> void:
	var R: Dictionary = ROUTES.get(route, {})
	if R.is_empty(): b.note("error", "there is no route called '%s'" % route); return
	b.style.merge(R.style, true)
	if R.start != "new": _older(b, OLDER[R.start])
	b.note("plan", R.words, {"style": b.style, "start": R.start})
	await call("route_" + route, b)


# ---------------------------------------------------------------- 1 to 7: the Depths, each with a weapon of their own

func route_sword(b) -> void:
	await _king(b)
	await _merchant(b)
	await _buy_armor(b, 1200)
	await _depths(b, func(): return b.g.story.er_st() == 2)   # the King wants somebody to stand on floor 2
	await _errand_paid(b)
	await _depths(b)


func route_careless(b) -> void:
	await _click_about(b, "king", 3)
	await _click_about(b, "gamble", 5)
	await _sell(b, "hand", 0)   # the sword: a few coins look better
	await _click_about(b, "shop", 3)
	while await _on(b):
		if b.g.in_depths(): await _floor(b); continue
		if b.g.in_wild:
			await b.explore(40.0)
			if b.rng.randf() < 0.4: await _home(b)
			continue
		if not await _home(b): continue
		var k: float = b.rng.randf()
		if k < 0.5: await _down(b, maxi(1, b.g.best_floor))   # the deepest there is, whatever it did last time
		elif k < 0.75: await _out(b)
		else: await _click_about(b, ["shop", "gamble", "enchant", "wshop", "stable", "armorer", "bank"][b.rng.randi() % 7], 4)


func route_fists(b) -> void:
	await _king(b)
	await _sell(b, "hand", 0)   # the sword only gets in the way
	await b.spend()
	await _merchant(b)
	await _buy_armor(b, 1500)
	await _depths(b)


func route_archer(b) -> void:
	await _king(b)
	if not await _buy_weapon(b, ["bow"], 4200): await _make(b, "Bow")
	await _merchant(b)
	await _depths(b)


func route_wand(b) -> void:
	await _king(b)
	await _buy_wand(b)
	if not bought.has("weapon"): await _buy_weapon(b, PATS.wand, 2500)   # the Merchant now and then has a plain one
	await _buy_armor(b, 1200)
	await _tradition(b)
	await _merchant(b)
	await _depths(b)


func route_hammer(b) -> void:
	await _king(b)
	if not await _buy_weapon(b, ["hammer"], 3000): await _make(b, "Hammer")
	await _buy_armor(b, 1800)
	await _merchant(b)
	await _depths(b)


func route_spear(b) -> void:
	await _king(b)
	if not await _buy_weapon(b, ["spear"], 2500): await _make(b, "Spear")
	await _buy_armor(b, 1500, ["off"])
	if b.p.worn_item("off") == null: await _make(b, "Shield")
	await _buy_armor(b, 1200)
	await _merchant(b)
	await _depths(b)


# ---------------------------------------------------------------- 8 to 11: the open world

func route_walker(b) -> void:
	var been := {}
	while await _on(b):
		if not b.g.in_wild: await _out(b); continue
		var T := _nearest(b, Realms.towns, been, 3000.0)
		var P := _nearest(b, b.g.structs.list, been, 220.0)   # a landmark near enough to see is worth a turn off the road
		if P.is_empty() and T.is_empty(): await b.explore(40.0); continue
		var at: Dictionary = P if not P.is_empty() else T
		been[at.id] = true
		if at == T: await _village(b, T)
		else: await _landmark(b, P)
		if b.p.potions == 0 and b.p.hp < b.p.max_hp * 0.5: await b.rest()
		await b.gear_up(); await b.spend()


func route_rider(b) -> void:
	await _stable(b, "horse")
	await _merchant(b)
	var been := {}
	while await _on(b):
		if not b.g.in_wild: await _out(b); continue
		if not _has_mount(b): await _catch(b); continue
		var K := _nearest(b, Realms.K.values().filter(func(q): return not q.get("home", false)), been, INF)   # (Aldmoor counts as one there)
		if K.is_empty(): b.note("milestone", "all five kingdoms seen"); await b.explore(60.0); continue
		if not b.g.mounts.riding(): await b.press(KEY_V); await b.wait(1.0)
		if not b.g.mounts.riding(): b.note("cant", "pressed V and no mount came"); await b.wait(3.0)
		if await _kingdom(b, K): been[K.id] = true


func route_rails(b) -> void:
	var been := {}
	await _merchant(b)
	while await _on(b):
		if not b.g.in_wild: await _out(b); continue
		if not b.g.transport.ride.is_empty(): await b.wait(2.0); continue   # sitting back and looking out
		if await _ride_on(b, been): continue
		# nothing here takes me anywhere new: the nearest halt, post or waystone I can see on the map
		var S := _stops(b, been)
		if S.is_empty(): await b.explore(40.0); continue
		been[S.id] = true
		await _walk_to(b, str(S.n), S.x, S.z, 2.2)


func route_gates(b) -> void:
	await _merchant(b)
	await _buy_armor(b, b.p.coins - 1000)
	await _guild(b)
	var tried := {}
	while await _on(b):
		if _inside_gate(b): await _clear_gate(b); continue
		if b.p.potions < 2 and b.p.coins > 400 and b.now - float(bought.get("shopped", 0.0)) > 120.0: await _home(b); await _supplies(b)
		if not b.g.in_wild: await _out(b); continue
		var broken: Array = b.g.gates.broken_gates()
		if not broken.is_empty():
			b.note("milestone", "a gate has broken: I go and fight what came out")
			await _walk_to(b, "the broken gate", broken[0].x, broken[0].z, 14.0)
			await b.clear(30.0); await b.explore(20.0); continue
		var Q: Array = b.g.gates.open_gates().filter(func(q): return int(tried.get(q.id, 0)) < 2 and not b.g.gates.warn(q))
		Q.sort_custom(func(u, v): return b.dist(u.x, u.z) < b.dist(v.x, v.z))
		if Q.is_empty(): await b.explore(30.0); continue
		tried[Q[0].id] = int(tried.get(Q[0].id, 0)) + 1
		await _enter_gate(b, Q[0])


# ---------------------------------------------------------------- 12 to 17: what else there is to do

func route_story(b) -> void:
	await _king(b)
	await _merchant(b)
	await _depths(b, func(): return b.g.story.er_st() == 2)
	await _errand_paid(b)
	while await _on(b): await _story_step(b)


func route_trader(b) -> void:
	await _guild(b)
	await _smithing(b)          # materials from the trader, a blade at the forge
	await _click_about(b, "enchant", 0)
	await _enchant(b)
	await _treasury(b, "Deposit 1000")
	await _house(b)
	for key in ["armorer", "wshop", "manvil", "trophies", "stable", "shrine", "cart", "brandt"]:
		if b.ended: return
		await _click_about(b, key, 1)
	await _gamble(b)
	await _base(b)
	while await _on(b):          # earn some more, make the next thing
		await _depths(b, func(): return b.p.coins > 900 or b.p.bag.size() > 14)
		await _merchant(b)
		await _smithing(b)
		await _house(b)
		await _base(b)


func route_lemon(b) -> void:
	await _lemon_shop(b)
	while await _on(b):
		var A: Array = b.g.lemon.active()
		var ready: Array = A.filter(func(m): return b.g.lemon.ready(m))
		if not ready.is_empty() or A.is_empty() or b.g.lemon.done_n() > int(bought.get("lemon_n", 0)):
			bought.lemon_n = b.g.lemon.done_n()
			if not await _lemon_shop(b): continue
			A = b.g.lemon.active()
		if A.is_empty(): await _depths(b, func(): return b.p.coins > 250); continue   # whispers cost coins
		A.sort_custom(func(u, v): return int(bought.get("m:" + str(u.id), 0)) < int(bought.get("m:" + str(v.id), 0)))
		bought["m:" + str(A[0].id)] = int(bought.get("m:" + str(A[0].id), 0)) + 1
		await _mission(b, A[0])


func route_ruins(b) -> void:
	await _merchant(b)
	await _buy_armor(b, b.p.coins - 1000)
	var been := {}
	while await _on(b):
		if b.g.in_cave: await _under(b); continue
		if not b.g.in_wild: await _out(b); continue
		if b.p.potions == 0 and b.p.coins > 150 and b.dist(b.g.wild.gate.x, b.g.wild.gate.y) < 400.0: await _home(b); await _merchant(b); continue
		var P := _nearest(b, b.g.structs.list.filter(func(q): return b.g.structs.has_way(Structs.T[q.t]) and not Structs.T[q.t].has("locked")), been, 2500.0)
		var C := _nearest(b, Realms.caves + Realms.ruins, been, 2500.0)
		if P.is_empty() and C.is_empty(): await b.explore(40.0); continue
		var at: Dictionary = P if C.is_empty() or (not P.is_empty() and b.dist(P.x, P.z) < b.dist(C.x, C.z)) else C
		been[at.id] = true
		if at == P: await _landmark(b, P)
		else: await _hole(b, C)


func route_tamer(b) -> void:
	await _stable(b, "horse")
	while await _on(b):
		if not b.g.in_wild: await _out(b); continue
		var n: int = b.g.mounts.rhc().horse.size() + b.g.mounts.rhc().beast.size()
		if n < 2 or b.rng.randf() < 0.5: await _catch(b)
		elif not bought.has("pair"):
			await _home(b)
			await _pair(b)
			await _pet(b)
		else:
			await b.press(KEY_V); await b.wait(1.0)
			await b.explore(40.0)


func route_night(b) -> void:
	while await _on(b):
		if _dark(b):
			if not b.g.in_wild and not b.g.in_depths(): await _out(b); continue
			await b.explore(20.0); await b.clear(16.0); await b.loot(10.0)
			await b.gear_up()
			continue
		# daylight: a bed, if there is one, and what can be done in town meanwhile
		if not await _home(b): continue
		if not bought.has("day"): bought.day = true; await _king(b); await _guild(b)
		await b.spend(); await _merchant(b)
		if not bought.has("house") and b.p.coins >= Aldmoor.PRICE.build: await _house(b)
		if bought.has("house") and await _at(b, "hbed"): b.note("say_so", "went to bed by day; the clock stands at %.2f" % b.g.sky.tod)
		await b.close()
		if _dark(b): continue
		b.note("cant", "it is day and nothing I found lets me sleep until dark: I stand and wait")
		var t: float = b.now + 60.0
		while not _dark(b) and b.now < t and not b.ended: await b.wait(1.0)


# ---------------------------------------------------------------- 18 and 19: far on in the game

func route_deep(b) -> void:
	await b.spend()
	await _merchant(b)
	await _depths(b)


func route_end(b) -> void:
	await b.spend()
	await _merchant(b)
	await _depths(b, func(): return b.g.prog.has("endless"))
	b.note("milestone", "Endless is open")
	await _depths(b)


# ---------------------------------------------------------------- 21: the war of the Yornlands

func route_war(b) -> void:
	var ids: Array = YornWar.D().holds.keys(); var been := {}
	await b.spend()
	_up_there(b, ids[b.rng.randi() % ids.size()])
	while await _on(b):
		await _fetch(b)
		if not b.g.in_wild or not b.g.yorn.in_land: _up_there(b, ids[b.rng.randi() % ids.size()]); await b.wait(2.0); continue
		await b.clear(18.0); await b.loot(10.0)
		if b.p.hp < b.p.max_hp * 0.6: await b.rest()
		var Y: Dictionary = b.g.yorn.war()
		var L: Array = ids.map(func(id): return {"id": id, "n": YornWar.hold_name(id), "x": YornWar.at(id).x, "z": YornWar.at(id).y, "hold": id})
		for c in Y.c: L.append({"id": "cocoon %d" % int(c.id), "n": "a cocoon", "x": float(c.x), "z": float(c.z)})
		if Y.b != null: L.append({"id": "beast %s" % Y.b.id, "n": str(YornWar.beast_d(Y.b.id).n), "x": float(Y.b.x), "z": float(Y.b.z)})
		var q := _nearest(b, L, been, INF)
		if q.is_empty(): b.note("milestone", "seen the whole war once"); been = {}; await b.explore(60.0); continue
		been[q.id] = true
		if b.dist(q.x, q.z) > 400.0:   # the strongholds lie some ten minutes' walk apart
			if q.has("hold"): _up_there(b, q.hold); await b.wait(2.0)
			else: b.g.enter_wild(b.g.lemon.open_near(Vector2(q.x, q.z) + Vector2.from_angle(b.rng.randf() * TAU) * 60.0)); await b.wait(2.0)
		if not await _walk_to(b, q.n, q.x, q.z, 12.0 if q.has("hold") else 5.0): continue
		if q.has("hold"):
			await _hold(b, q.hold)
			if b.rng.randf() < 0.4: await _chasm(b)
			continue
		b.note("milestone", "at %s, with %d soldiers near" % [q.n, b.g.yorn.troops.units.size()])
		await b.clear(26.0); await b.loot(12.0); await b.explore(15.0)


## (nobody walks 5,000 paces for a test: this one is set down at a gate)
func _up_there(b, id: String) -> void:
	var G := YornHolds.gates(id); var at := YornWar.at(id)
	b.g.enter_wild(at if G.is_empty() else (G[0] as Vector2) + ((G[0] as Vector2) - at).normalized() * 6.0)
	b.note("milestone", "at the gate of %s" % YornWar.hold_name(id))


## a sack left out there: a player walks back for it, to this one it is brought; and the belt is filled while it is in Aldmoor
func _fetch(b) -> void:
	for G in b.g.graves.list().filter(func(q): return str(q.fr) == "W"):
		b.g.graves._recover(G); b.g.graves.list().erase(G)
		await b.gear_up()
		if b.g.in_town: await _merchant(b)


## down the nearest ladder, a look round at the bottom, and up the next one
func _chasm(b) -> void:
	for way in ["down", "up"]:
		var best := Vector3.INF; var px := floori(b.p.x); var pz := floori(b.p.z)
		for dz in range(-40, 41):
			for dx in range(-40, 41):
				var d: Vector2i = b.g.wild.ladder_at(px + dx, pz + dz)
				if d == Vector2i.ZERO: continue
				var q := Vector2(px + dx + 0.5, pz + dz + 0.5) + (Vector2(d) if way == "down" else Vector2.ZERO); var far: float = b.dist(q.x, q.y)
				if far < best.z: best = Vector3(q.x, q.y, far)
		if best.z == INF: b.note("no_way", "no ladder %s within 40 paces" % way); return
		if not await b.go(best.x, best.y, 0.9): b.note("no_way", "could not get to the ladder %s, %d paces off: %s" % [way, int(best.z), b.why]); return
		await b.use(); await b.wait(1.0)
		b.note("milestone", "climbed %s, with %d soldiers and %d monsters about" % [way, b.g.yorn.troops.units.size(), b.g.enemies.size()])
		if way == "down": await b.clear(14.0); await b.explore(20.0)


## a stronghold: whose it is, everything and everybody in it that can be used or spoken with
func _hold(b, id: String) -> void:
	var o: Dictionary = b.g.yorn.war().o[id]
	b.note("milestone", "%s, held by %s: garrison %d, damage %.1f, %d soldiers to be seen" % [YornWar.hold_name(id), o.own if o.own != "" else "nobody", int(o.gar), float(o.dmg), b.g.yorn.troops.units.size()])
	for s in b.g.yorn.stations.filter(func(q): return str(q.get("camp", "")) == id):
		if _out_of_it(b): return
		if not await b.go(s.x, s.z, minf(1.8, float(s.get("r", 2.4)) * 0.8)) or b.g.yorn.near_station() != s:   # (somebody else stands nearer still)
			await b.go(s.x, s.z, 0.8)
			if b.g.yorn.near_station() != s: b.note("no_way", "could not get to %s in %s: %s" % [s.n, YornWar.hold_name(id), b.why]); continue   # (before a throne you stand two paces off)
		if s.has("talk") and b.rng.randf() < 0.5:
			if await b.talk(""): await _read(b); await b.wait(1.0); b.note("shop", "%s: %s" % [s.n, ", ".join(b.labels().map(func(q): return str(q.s)))]); await b.close()
		await b.use(); await b.wait(0.6); await _read(b)
		if b.page() == "": b.note("no_page", "used %s in %s and nothing opened" % [s.n, YornWar.hold_name(id)]); continue
		b.note("shop", "%s: %s" % [s.n, ", ".join(b.labels().map(func(q): return str(q.s)))])
		if b.g.stations.mode == "yruler":
			if not bought.has("oath") and await b.pick("Swear"): bought.oath = true; await b.wait(1.0)
			await b.pick("Ask for a task"); await b.wait(1.0)
		await _answer(b); await b.close()


# ---------------------------------------------------------------- 22: the six Great Beasts

func route_beasts(b) -> void:
	await b.spend()
	while await _on(b):
		for id in YornWar.D().beasts:
			await _fetch(b)
			var Y: Dictionary = b.g.yorn.war(); var at := YornWar.at("thal")
			Y.c.clear(); Y.b = null   # (no other business about)
			b.g.enter_wild(YornWar.open_near(at.x, at.y, 120.0, 260.0)); await b.wait(3.0)
			b.p.hp = b.p.max_hp; b.p.potions = 5
			var q := YornWar.open_near(b.p.x, b.p.z, 24.0, 40.0); var n := str(YornWar.beast_d(id).n)
			var e = b.g.yorn.beasts.wake(id, q.x, q.y); var t: float = b.now; var fell := falls
			b.note("milestone", "%s wakes %d paces off: %d health at level %d" % [n, roundi(b.dist(q.x, q.y)), roundi(e.max_hp), int(e.get_meta("lv"))])
			var left := 1.0; var how := ""
			while is_instance_valid(e) and e.hp > 0.0 and b.g.yorn.beasts.down < 0.0 and b.now - t < 420.0 and not _out_of_it(b):   # (Duskmane goes down on its knees instead)
				if not await b.go(e.x, e.z, 6.0 + e.cr, {"fight": false}) and _out_of_it(b): break
				if not is_instance_valid(e): break
				left = e.hp / e.max_hp; how = await b.fight(e, 90.0)
			if is_instance_valid(e): left = maxf(0.0, e.hp / e.max_hp)
			b.note("milestone", "%s: %s after %d s, %d%% of its health left, %d%% of mine, %d potions, %d falls" % [n, how, roundi(b.now - t), roundi(left * 100.0), roundi(b.p.hp / b.p.max_hp * 100.0), b.p.potions, falls - fell])
			if id == "duskmane" and not _out_of_it(b):
				await b.wait(1.0)
				if await b.use(): b.note("milestone", "used what stood there by Duskmane; tamed: %s" % str(b.g.life.get("yornsix", "nothing"))); await b.close()
			if not await _on(b): return


# ---------------------------------------------------------------- 20: the masher

const MASH_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_SHIFT, KEY_CTRL, KEY_X, KEY_Z, KEY_F, KEY_V, KEY_F3, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9,
	KEY_T, KEY_P, KEY_K, KEY_1, KEY_2, KEY_3, KEY_9, KEY_TAB, KEY_I, KEY_E, KEY_G, KEY_C, KEY_J, KEY_L, KEY_U, KEY_O, KEY_N, KEY_Y, KEY_H, KEY_R, KEY_B, KEY_M, KEY_ENTER, KEY_ESCAPE]
## what the masher keeps its hands off: leaving the program, codes, a fancier picture (it would only slow the machine), other computers
const MASH_NOT := ["enter a code", "quality", "epic", "ultra", "cinematic", "fullscreen", "host", "join", "import", "export", "backup"]

func route_masher(b) -> void:
	var g = b.g
	var same := ""; var since: float = b.now; var told := false
	while not b.ended:
		await b.frames(1)
		if b.dead_now and g.death_t <= 0.0: b.dead_now = false
		var pg: String = b.page()
		if pg != same: same = pg; since = b.now; told = false
		elif pg != "" and b.now - since > 90.0 and not told: told = true; b.note("dead_end", "90 seconds of pressing everything and '%s' is still open" % pg)
		var k: float = b.rng.randf()
		if pg == "net": await b.press(KEY_ESCAPE)
		elif pg != "" and k < 0.6:
			var L: Array = b.labels().filter(func(q): return str(q.s) != "Quit" and str(q.get("act", "")) != "quit" and not MASH_NOT.any(func(w): return w in str(q.s).to_lower()))
			if L.is_empty(): await b.press(KEY_ESCAPE); continue
			var q: Dictionary = L[b.rng.randi() % L.size()]
			await _click_at(b, q.at)
		elif k < 0.8: await b.press(MASH_KEYS[b.rng.randi() % MASH_KEYS.size()], b.rng.randf_range(0.03, 0.4))
		elif pg == "" and k < 0.9: await b.click(1 + b.rng.randi() % 2, b.rng.randf_range(0.03, 0.5))
		elif pg == "" and k < 0.97:
			var a: float = b.rng.randf() * TAU
			b.face(b.p.x + cos(a), b.p.z + sin(a)); b.hold(KEY_W, true); await b.wait(b.rng.randf_range(0.5, 3.0)); b.hold(KEY_W, false)
		elif pg == "":   # in and out of places, and the title and back
			if g.in_town and b.rng.randf() < 0.7: await b.go_to(str(g.town.stations[b.rng.randi() % g.town.stations.size()].key)); await b.use()
			else: await b.press(KEY_ESCAPE); await b.wait(0.2); await b.pick("Save & quit to title")
		await b.wait(b.rng.randf_range(0.02, 0.35))


# ---------------------------------------------------------------- the beat of a route

## once round every route's loop: a breath, up again after a fall, and whether there is time left
func _on(b) -> bool:
	await b.wait(0.3)
	if b.dead_now or b.p.hp <= 0.0:
		var t: float = b.now
		while (b.g.death_t > 0.0 or b.p.hp <= 0.0) and b.now - t < 60.0 and not b.ended: await b.wait(0.5)
		await b.wait(1.5)
		falls += 1
		b.dead_now = false
		b.note("back", "up again after fall %d, in %s, with %d coins" % [falls, b.place(), b.p.coins])
		if b.p.weapons.is_empty() or b.p.fists(): await b.gear_up()
	elif int(Skills.sk(b.g).get("L", 1)) > grown and b.route != "masher" and b.page() == "" and b.foes(12.0).is_empty():   # a level gained: the tip says to open the bag
		grown = int(Skills.sk(b.g).L); await b.gear_up(); await b.spend()
	return not b.ended


func _out_of_it(b) -> bool: return b.dead_now or b.ended or b.p.hp <= 0.0   # (going down takes a moment: `dead_now` comes only once you are in Aldmoor)


## the open page's button that does `act` (for `arg`): where many rows say the same words ("48 coins"), this tells them apart
func _tap(b, act: String, arg = null) -> bool:
	for q in b.labels():
		if str(q.act) == act and (arg == null or str(q.get("arg")) == str(arg)): await _click_at(b, q.at); return true
	b.why = "no button for %s %s" % [act, arg if arg != null else ""]
	return false


func _click_at(b, at: Vector2) -> void:
	b.mouse_ev(1, true, at); await b.wait(0.06); b.mouse_ev(1, false, at); await b.frames(4)


## the first-time words of a keeper: read, then on with them
func _read(b) -> void:
	for i in 14:
		if b.page() != "intro": return
		await b.wait(lerpf(0.4, 2.2, b.style.look)); await b.press(KEY_ENTER); await b.wait(0.25)


## walks up to a keeper or a thing of Aldmoor and uses it. True when its page is open
func _at(b, key: String, tab := "") -> bool:
	if not await _home(b): return false
	if not await b.go_to(key): b.note("no_way", "could not get to '%s': %s" % [key, b.why]); return false
	await _read(b)   # (the first time you stand in the Gilded Lemon it tells its story by itself)
	await b.use(); await b.wait(0.4)
	await _read(b)
	if b.page() == "":
		if key != "hbed": b.note("no_page", "used '%s' and nothing opened" % key)
		return key == "hbed"
	await b.wait(lerpf(0.5, 2.5, b.style.look))   # looks at the page
	if tab != "": await b.pick(tab); await b.wait(0.4)
	return true


# ---------------------------------------------------------------- getting about

## to the streets of Aldmoor, from wherever this is
func _home(b) -> bool:
	var g = b.g
	for i in 5:
		if _out_of_it(b): return false
		if b.page() != "": await b.close()
		if g.in_town:
			if g.town.inside == "": return true
			await b.go_to("exit"); await b.use()
		elif g.in_cave: await _leave_under(b)
		elif g.in_wild:
			if await _walk_to(b, "Aldmoor", g.wild.gate.x - 2.4, g.wild.gate.y, 0.8) and not await _step_through(b, g.wild.gate.x + 1.0, g.wild.gate.y, func(): return g.in_town, 4.0): await b.use()
		else: await _lift(b, -1)
		await b.wait(1.0)
	return g.in_town and g.town.inside == ""


## out into the wild by the West Gate
func _out(b) -> bool:
	if b.g.in_wild: return true
	if not await _home(b) or not await b.go_to("gate"): return false
	if not await _step_through(b, b.p.x - 6.0, b.p.z, func(): return b.g.in_wild): return false
	# what was lost out here lies where they fell, for ten minutes: they go back for it, twice at most
	for G in b.g.graves.list().filter(func(q): return str(q.fr) == "W"):
		var k := "lost " + str(G.id)
		if int(bought.get(k, 0)) >= 2 or not b.g.in_wild: continue
		bought[k] = int(bought.get(k, 0)) + 1
		if await _walk_to(b, "the things I lost", G.x, G.z, 0.7): b.note("milestone", "back at what I lost: %s" % ("mine again" if not G in b.g.graves.list() else "it is still there"))
	return b.g.in_wild


## walks straight on through a door, a gate or down a stair, until the place has changed
func _step_through(b, x: float, z: float, done: Callable, s := 6.0) -> bool:
	b.face(x, z); b.hold(KEY_W, true)
	var t: float = b.now + s
	while b.now < t and not done.call() and not _out_of_it(b): await b.frames(1)
	b.let_go(); await b.wait(0.5)
	return done.call()


## a long way over open country, fighting what comes
func _walk_to(b, what: String, x: float, z: float, reach := 4.0) -> bool:
	var t: float = b.now
	if b.dist(x, z) > 40.0: b.note("way", "sets out for %s, %d paces %s" % [what, roundi(b.dist(x, z)), Gates.compass(x - b.p.x, z - b.p.z)])
	for i in 8:
		if _out_of_it(b): return false
		if await b.go(x, z, reach, {"run": true}):
			if b.now - t > 8.0: b.note("milestone", "reached %s after %d s" % [what, roundi(b.now - t)])
			return true
		if _out_of_it(b): return false
		await b.clear(14.0); await b.loot(6.0)
		if b.p.hp < b.p.max_hp * 0.5: await b.rest()
	b.note("no_way", "gave up on %s, still %d paces off: %s" % [what, roundi(b.dist(x, z)), b.why])
	return false


## the nearest of these not been to yet ({} when there is none within r)
func _nearest(b, L: Array, been: Dictionary, r: float) -> Dictionary:
	var best := {}; var bd := r
	for q in L:
		var d: float = b.dist(q.x, q.z)
		if d < bd and not been.has(q.id): bd = d; best = q
	return best


func _dark(b) -> bool: return b.g.sky.tod > 0.5 or b.g.sky.tod < 0.02


# ---------------------------------------------------------------- the Depths

## the Stair-Keep's page: down to floor f
func _down(b, f: int) -> bool:
	if not await _at(b, "stairs"): return false
	if not await _tap(b, "descend", f): b.note("cant", "no way down to floor %d: %s" % [f, b.why]); await b.close(); return false
	await b.wait(1.5)
	return b.g.in_depths()


## the elevator beside where you come in: to a floor, or up to Aldmoor (-1)
func _lift(b, f: int) -> bool:
	if not await b.go_to("elevator"): b.note("no_way", "could not get to the elevator: %s" % b.why); return false
	await b.use(); await b.wait(0.5)
	if b.page() != "elev_ui": b.note("no_page", "used the elevator and nothing opened"); return false
	if f < 0: await b.pick("Ride up to Aldmoor")
	if b.page() == "elev_ui" and not await _tap(b, str(f)): await b.close(); return false
	await b.wait(1.5)
	return b.g.in_town if f < 0 else b.g.floor_n == f


## floor after floor, the way this person does it, with trips home to sell and buy. Until `until` says so, or the time is up
func _depths(b, until := Callable()) -> void:
	var fell := falls
	while await _on(b):
		if until.is_valid() and until.call(): return
		if b.g.in_depths():
			if (b.p.potions == 0 and b.p.coins >= 100) or b.p.bag.size() > 45:
				if await _lift(b, -1): continue
			await b.gear_up(); await b.spend(); await _tradition(b); await _powers(b)
			await _floor(b)
			continue
		if not await _home(b): continue
		await _supplies(b)
		# back for the things they lost (the sack lies a step from the stairs of that floor), then on from there;
		# somebody careful goes over an easier floor first when it has been too much for them twice
		var lost: Array = b.g.graves.list().filter(func(G): return str(G.fr) == "X")
		var f := maxi(1, b.g.best_floor)
		if not lost.is_empty():
			f = int(lost[-1].fl)
			if await _down(b, f) and falls - fell >= 2 and b.style.care > 0.5:
				fell = falls
				await _sack(b)
				b.note("plan", "floor %d has killed me twice: I take my things and go over the floor above first" % f)
				if await _lift(b, -1): await _supplies(b); await _down(b, maxi(1, f - 1))
			continue
		if falls - fell >= 2 and b.style.care > 0.5: f = maxi(1, f - 1); fell = falls
		await _down(b, f)


## what was left behind on this floor: the sack lies a step from where you come in
func _sack(b) -> void:
	for id in b.g.graves.pos.keys():
		var at = b.g.graves.pos.get(id)
		if at != null: await b.go(at.x, at.y, 0.7)


## one floor: fights what comes, looks about as much as this person cares to, and goes down. True on the next floor
func _floor(b) -> bool:
	var g = b.g; var p = b.p; var n: int = g.floor_n; var t0: float = b.now
	var enough := lerpf(40.0, 240.0, b.style.look)
	if not bought.has("floor%d" % n): bought["floor%d" % n] = true; b.note("milestone", "floor %d reached" % n)
	await _sack(b)
	while g.in_depths() and g.floor_n == n and not _out_of_it(b):
		await b.clear(13.0)
		if g.floor_n != n or _out_of_it(b): break
		if g.boss_fight and is_instance_valid(g.guard):
			var who: String = g.guard.m.name
			b.note("milestone", "%s of floor %d: %s" % [who, n, await b.fight(g.guard, 240.0)])
			continue
		if p.hp < p.max_hp * 0.55: await b.rest()
		await b.loot(lerpf(4.0, 14.0, b.style.greed))
		if b.now - t0 < enough:
			var seen: int = g.dun.seen.count(1)
			await b.explore(10.0)
			if g.floor_n == n and g.dun.seen.count(1) == seen and b.foes(14.0).is_empty(): enough = 0.0   # all of it seen: on down
			continue
		if g.stairs_sealed and is_instance_valid(g.guard):   # only its fall opens the way down
			if not await b.go(g.guard.x, g.guard.z, 5.0): await b.explore(10.0)
			continue
		if not await b.go_to("down"): await b.explore(15.0)
		await b.wait(0.6)
	return g.in_depths() and g.floor_n > n


## home between two trips: sells, fills the belt, looks for what is still missing
func _supplies(b) -> void:
	if b.now - float(bought.get("shopped", -999.0)) < 120.0: return   # they have only just been
	await b.gear_up(); await b.spend()
	await _merchant(b)
	var K: Array = PATS.get(b.style.kind, [])
	if not K.is_empty() and not bought.has("weapon") and b.p.coins > 700 and b.style.kind != "sword" and b.now - float(bought.get("looked", 0.0)) > 480.0:
		bought.looked = b.now; await _buy_weapon(b, K, b.p.coins - 200)
	if b.p.coins > 1500: await _buy_armor(b, b.p.coins - 600)
	await b.gear_up()


# ---------------------------------------------------------------- Aldmoor's keepers

## the King in the plaza: his errand, and what he says when it is done; then his own page
func _king(b) -> bool:
	if not await _at(b, "king"): return false
	await _answer(b)
	await b.close()
	b.note("milestone", "met the King")
	return true


func _errand_paid(b) -> void:
	if not await _home(b): return
	await _king(b)
	if await _at(b, "bank"): await _answer(b); await b.close()
	b.note("milestone" if b.g.story.er_st() == 4 else "cant", "the King's errand: stage %d of 4" % b.g.story.er_st())


## a story person's words: takes what they ask, hears them out, and makes up its mind when there is something to decide
const LEAVE := ["not now", "let me think", "other business", "goodbye", "close"]
func _answer(b) -> void:
	for i in 10:
		if b.page() != "stations" or b.g.stations.mode != "story" or b.g.story.dlg.is_empty(): return
		var O: Array = b.g.story.dlg.opts.map(func(o): return str(o[0]))
		await b.wait(lerpf(1.0, 5.0, b.style.look))   # reads it
		var real: Array = range(O.size()).filter(func(k): return not LEAVE.any(func(w): return w in O[k].to_lower()))
		var k: int = real[b.rng.randi() % real.size()] if not real.is_empty() else O.size() - 1
		b.note("answer", "%s: \"%s\"" % [b.g.story.dlg.get("who", "?"), O[k]], {"choices": O})
		if not await _tap(b, "syopt", k): return
		await b.wait(0.5)
		if real.is_empty(): return


## the Merchant: sells what is worth little, then potions until the belt is full (5)
func _merchant(b) -> void:
	if not await _at(b, "shop"): return
	bought.shopped = b.now
	if b.p.bag.size() > 2:
		var had: int = b.p.coins
		await b.pick("Sell"); await b.wait(0.5)
		if await b.pick("Sell all Common"): b.note("trade", "sold the junk for %d coins" % (b.p.coins - had))
		await b.pick("Buy"); await b.wait(0.4)
	var k: int = b.g.stock.find_custom(func(it): return it.cat == "potion")
	var n := 0
	while k >= 0 and b.p.potions < 5 and n < 5 and not _out_of_it(b):
		if not await _tap(b, "buy", k): break
		n += 1; await b.wait(0.4)
	if n > 0: b.note("trade", "bought %d potions, %d on the belt, %d coins left" % [n, b.p.potions, b.p.coins])
	elif b.p.potions < 5: b.note("cant", "no potion bought with %d coins: %s" % [b.p.coins, b.why])
	await b.close()


## sells one thing of its own at the Merchant's (src "hand", "hot" or "bag", and its place there)
func _sell(b, src: String, i: int) -> void:
	if not await _at(b, "shop", "Sell"): return
	var had: int = b.p.coins
	if await _tap(b, "sel", {"src": src, "i": i}): await b.wait(0.5); await b.pick("Sell for")
	b.note("trade", "sold a thing of mine for %d coins" % (b.p.coins - had))
	await b.close()


## looks over the Weaponsmith's and the Merchant's rows for a kind of weapon: the hardest hitting one there is money for
func _buy_weapon(b, pats: Array, spend: int) -> bool:
	for shop in ["wsmith", "shop"]:
		if not await _at(b, shop, "Buy"): continue
		var L: Array = Forge.shop_stock(b.g, "wsmith").map(func(o): return [o.it, 0 if not o.sold else 1 << 30, roundi(o.p * Wands.price_mul(b.g))]) if shop == "wsmith" \
			else b.g.stock.map(func(it): return [it, 0, b.g.stations.price(it)])
		var best := -1
		for i in L.size():
			var it: Dictionary = L[i][0]
			if it.cat == "atk" and it.pat in pats and L[i][1] == 0 and L[i][2] <= mini(spend, b.p.coins) and (best < 0 or float(it.dmg) / float(it.cd) > float(L[best][0].dmg) / float(L[best][0].cd)): best = i
		if best >= 0 and await _tap(b, "sbuyit" if shop == "wsmith" else "buy", best):
			bought.weapon = true
			b.note("milestone", "bought %s (%s) for %d coins" % [DB.full_name(L[best][0]), L[best][0].pat, L[best][2]])
			await b.wait(0.5); await b.close(); await b.gear_up()
			return true
		b.note("shop", "%s has nothing for me: %s" % ["the Weaponsmith" if shop == "wsmith" else "the Merchant", ", ".join(L.map(func(o): return "%s %s %d" % [o[0].name, o[0].get("pat", o[0].cat), o[2]]))])
		await b.close()
	return false


## the Armorer: a piece for every empty slot (or those of `only`), as long as the money lasts
func _buy_armor(b, spend: int, only := []) -> void:
	if not await _at(b, "armorer", "Buy"): return
	var L: Array = Forge.shop_stock(b.g, "armorer"); var left := mini(spend, b.p.coins); var n := 0
	for i in L.size():
		var it: Dictionary = L[i].it; var c := roundi(L[i].p * Wands.price_mul(b.g)); var sl := DB.wr_slot(it)
		if L[i].sold or c > left or b.p.worn_item(sl) != null or bought.has("arm:" + sl) or (not only.is_empty() and not sl in only): continue
		if sl == "off" and b.p.two_handed(): continue
		if not await _tap(b, "sbuyit", i): continue
		bought["arm:" + sl] = true; left -= c; n += 1
		b.note("trade", "bought %s (%s) for %d coins" % [DB.full_name(it), sl, c]); await b.wait(0.5)
	if n == 0: b.note("shop", "the Armorer has nothing I need and can pay: %s" % ", ".join(L.map(func(o): return "%s %s %d" % [o.it.name, DB.wr_slot(o.it), roundi(o.p * Wands.price_mul(b.g))])))
	await b.close()
	if n > 0: await b.gear_up()


## the Wand Shop: the best wand there is money for, its gems already set
func _buy_wand(b) -> void:
	if not await _at(b, "wshop", "Buy a wand"): return
	var L: Array = Wands.stock(b.g); var pm: float = Wands.price_mul(b.g); var best := -1
	for i in L.size():
		if roundi(L[i].p * pm) <= b.p.coins and (best < 0 or L[i].p > L[best].p): best = i
	var o: Dictionary = L[best] if best >= 0 else {}   # (another stands on the shelf as soon as it is bought)
	if best >= 0 and await _tap(b, "wbuy", best):
		bought.weapon = true; await b.wait(0.5)
		b.note("milestone", "bought %s with %d gems for %d coins" % [DB.full_name(o.w), o.w.sock.size(), roundi(o.p * pm)])
	else: b.note("cant", "no wand for my %d coins: the cheapest is %d" % [b.p.coins, roundi((L.map(func(o): return o.p).min() if not L.is_empty() else 0) * pm)])
	await b.close(); await b.gear_up()


## F9: clicks what says "learn!" in the trees, learns it, and puts what can be used on F5 to F8
func _tradition(b) -> void:
	if b.g.spec.has_method("state") and not Spec.SK.values().any(func(s): return b.g.spec.state(s) == "avail" and b.g.spec.has_sp(s.sp)): return   # the game says so in a message
	if not await _f9(b, "skills"): return
	for tab in b.labels().filter(func(q): return q.act == "spsel"):
		await _click_at(b, tab.at); await b.wait(0.5)
		for n in 6:
			var L: Array = b.labels().filter(func(q): return q.act == "sppick" and "learn!" in str(q.s))
			if L.is_empty(): break
			await _click_at(b, L[0].at); await b.wait(lerpf(0.5, 2.5, b.style.look))   # reads what it does
			if not await b.pick("Learn"): b.note("cant", "no Learn button for %s" % L[0].s); break
			await b.wait(0.4)   # (what can be used goes on the first free key of F5 to F8 by itself)
			b.note("milestone", "learned %s" % str(L[0].s).get_slice(" active", 0).get_slice(" passive", 0))
	await b.close()


## F9 shows the traditions, or the powers beside them where the game has those: whichever was open last
func _f9(b, mode: String) -> bool:
	await b.press(KEY_F9); await b.wait(1.0)
	if b.page() == "stations" and b.g.stations.mode != mode: await _tap(b, "podoor", mode); await b.wait(0.5)
	if b.page() == "stations" and b.g.stations.mode == mode: return true
	b.note("no_page", "F9 did not show the page of the %s" % mode); await b.close()
	return false


## the Powers page (not in every build yet): buys what the purse of Power EXP can pay for, this person's kind first, and
## puts it in a slot
const SUITS := {"fist": ["fists"], "bow": ["hunter"], "wand": ["elements"], "hammer": ["body"], "spear": ["body"], "sword": ["hunter"], "any": []}
func _powers(b) -> void:
	var P = b.g.get("powers")
	if P == null or P.get("ui") == null or not P.ui.invites() or P.why_not() != "" or not await _f9(b, "powers"): return
	for tab in SUITS[b.style.kind] + ["body", "hunter", "speed", "elements"]:
		while P.ui.invites(tab) and not _out_of_it(b):
			await _tap(b, "potab", tab); await b.wait(0.5)
			var L: Array = P.ui.order(tab).filter(func(id): return P.rank(id) == 0 and P.cost(id) > 0 and P.cost(id) <= P.purse())
			if L.is_empty() or not await _tap(b, "popick", L[0]): break
			await b.wait(lerpf(0.5, 3.0, b.style.look))   # reads it
			if not await b.pick("Buy for"): b.note("cant", "no Buy button for the power %s" % P._nm(L[0])); break
			await b.wait(0.4); await b.pick("Equip"); await b.wait(0.4)
			if not P.worn(L[0]): await _tap(b, "poslot", b.rng.randi() % 4)   # all four full: over one of them
			b.note("milestone", "bought the power %s%s" % [P._nm(L[0]), "" if P.worn(L[0]) else ", and could not equip it"])
	await b.close()


## the Guild Master: a quest or three
func _guild(b) -> void:
	if not await _at(b, "guild"): return
	if b.g.stations.mode == "story":   # he has a story of his own to tell first
		await _answer(b); await b.close()
		if not await _at(b, "guild"): return
	for i in 3:
		if not await b.pick("Accept"): break
		await b.wait(0.6)
	b.note("milestone", "guild quests taken: %d" % b.g.quests.gd().q.size())
	await b.close()


func _treasury(b, words: String) -> void:
	if not await _at(b, "bank"): return
	await _answer(b)
	b.note("trade" if await b.pick(words) else "cant", "at the Treasury: %s" % words)
	await b.close()


func _gamble(b) -> void:
	if not await _at(b, "gamble"): return
	var had: int = b.p.coins
	await b.pick("Bet 50"); await b.wait(0.3); await b.pick("Bet"); await b.wait(2.5)
	b.note("trade", "the gambler: %+d coins" % (b.p.coins - had))
	await b.close()


func _enchant(b) -> void:
	if not await _at(b, "enchant"): return
	if await _tap(b, "sel"): await b.wait(0.8)
	if await _tap(b, "ench"): b.note("milestone", "enchanted a weapon")
	else: b.note("cant", "could not enchant: %s, with %d coins" % [b.why, b.p.coins])
	await b.close()


## opens a keeper's page and clicks n of its buttons at random, as a child or somebody curious does
func _click_about(b, key: String, n: int) -> void:
	if not await _at(b, key): return
	for i in n:
		if b.page() == "" or _out_of_it(b): return
		var L: Array = b.labels()
		if L.is_empty(): break
		var q: Dictionary = L[b.rng.randi() % L.size()]
		b.note("click", "clicked '%s' at %s" % [q.s, key])
		await _click_at(b, q.at); await b.wait(0.6)
	await b.close()


## the Housing Office: a cottage when there is money, then a bed (it comes with it) and what makes it a home
func _house(b) -> void:
	if not await _at(b, "housing"): return
	if int(Aldmoor.rh(b.g).tier) <= 0:
		if await b.pick("Build a"): await b.wait(0.6)
		if int(Aldmoor.rh(b.g).tier) > 0: bought.house = true; b.note("milestone", "built a cottage; %d coins left" % b.p.coins)
		else: b.note("cant", "no house for %d coins: a cottage costs %d" % [b.p.coins, Aldmoor.PRICE.build])
	elif b.p.coins > 600: b.note("trade" if await _tap(b, "hfurn") else "cant", "a thing for the house: %s" % b.why)
	await b.close()


## nobody sells one: then make it. If the forge asks for more Smithing (it does for a bow or a hammer), the first points go there
func _make(b, what: String) -> bool:
	b.note("shop", "nobody in Aldmoor sells a %s I can pay: I try to make one" % what)
	if not await _smithing(b, what):
		await _raise(b, "smith", 2)
		if not await _smithing(b, what): b.note("cant", "no %s: not in a shop, and I cannot make one" % what); return false
	bought.weapon = true
	return true


## the Level Up page (the bag's page, then its button): n points into one skill
func _raise(b, skill: String, n: int) -> void:
	await b.press(KEY_E); await b.wait(0.6)
	if b.page() != "inv" or not b.g.inv.lv_btn.has_area(): b.note("no_page", "no Level Up button on the bag's page"); await b.close(); return
	await _click_at(b, b.g.inv.lv_btn.get_center() * b.get_window().content_scale_factor); await b.wait(0.8)
	var got := 0
	for i in n:
		if not await _tap(b, "skup", [skill, 1]): break
		got += 1; await b.wait(0.3)
	b.note("skills" if got == n else "cant", "raised %s by %d of %d" % [skill, got, n])
	await b.close()


## buys what a thing needs from the Material Trader and makes it at the forge, all ten steps
func _smithing(b, what := "Sword") -> bool:
	if not await _at(b, "craft"): return false
	if b.page() != "forge_ui": b.note("no_page", "the workshop opened '%s'" % b.page()); await b.close(); return false
	var F
	for step in 2:   # the first look says what is needed; the second time there is something to work with
		await _tap(b, "step", 1); await b.wait(0.5)
		if not await b.pick(what): b.note("cant", "the forge will not make a %s for me: %s" % [what, ", ".join(b.labels().filter(func(q): return q.act == "ty").map(func(q): return str(q.s)))]); await b.close(); return false
		await b.wait(0.8)
		if not await _tap(b, "bp"): b.note("cant", "no blueprint I may use"); break
		await b.wait(0.8)
		F = b.g.forge_ui.F
		var miss: Array = []
		for S in Forge.slots(Forge.bp(F.bp)):
			var own: Array = b.p.mats.keys().filter(func(id): return b.g.craft.MATI.has(id) and Forge.prop(b.g, id).cat in S[1] and int(b.p.mats[id]) >= int(S[2]))
			if own.is_empty(): miss.append(S)
			else: await _tap(b, "sel", [S[0], own[0]]); await b.wait(0.4)
		if miss.is_empty(): break
		if step == 1: b.note("cant", "still missing parts for %s: %s" % [F.bp, miss.map(func(S): return S[0])]); await b.close(); return false
		await b.close()
		if not await _materials(b, miss): return false
		if not await _at(b, "craft"): return false
	if b.g.forge_ui.F.bp == "": await b.close(); return false
	await _tap(b, "step", 5); await b.wait(0.4)
	await b.pick("Start shaping")
	var t: float = b.now
	while b.g.forge_ui.M.get("phase", "") in ["heat", "strike"] and b.now - t < 40.0 and not _out_of_it(b):
		var M: Dictionary = b.g.forge_ui.M   # what the bar on the screen shows
		if (M.phase == "heat" and M.heat < 0.56) or (M.phase == "strike" and absf(M.mark - 0.5) < 0.06): await b.press(KEY_SPACE, 0.03); await b.wait(0.12)
		else: await b.frames(1)
	await _tap(b, "step", 10); await b.wait(1.0)
	var had: int = b.p.coins
	var ok: bool = await b.pick("Forge it") and b.g.forge_ui.made != null
	if ok: b.note("milestone", "forged %s for %d coins" % [b.g.forge_ui.made.name, had - b.p.coins])
	else: b.note("cant", "the forge would not: %s" % b.g.forge_ui.msg)
	await b.close(); await b.gear_up()
	return ok


## the Material Trader: for each missing part the cheapest thing on the table that will do
func _materials(b, miss: Array) -> bool:
	if not await _at(b, "mtrade"): return false
	var ok := true
	for S in miss:
		var ids: Array = b.g.craft.buttons.filter(func(q): return q.get("act", "") == "mbuy" and q.get("on", true) and Forge.prop(b.g, q.arg).cat in S[1]).map(func(q): return q.arg)
		if ids.is_empty(): b.note("cant", "the Material Trader has nothing that will do for the %s (%s)" % [S[0], S[1]]); ok = false; continue
		for i in int(S[2]):
			if not await _tap(b, "mbuy", ids[0]): ok = false; break
			await b.wait(0.15)
		b.note("trade", "bought %d %s, %d coins left" % [int(b.p.mats.get(ids[0], 0)), b.g.craft.MATI[ids[0]].n, b.p.coins])
	await b.close()
	return ok


# ---------------------------------------------------------------- outside

## a road town: its inn, then each of its shops
func _village(b, T: Dictionary) -> bool:
	if not await _walk_to(b, str(T.name), T.x, T.z, 8.0): return false
	await b.wait(1.0)
	await _doors(b, str(T.id), str(T.name))
	return true


## through every door of a town or a market with a keeper behind it
func _doors(b, id: String, words: String) -> void:
	var S: Array = b.g.roads.stations.filter(func(s): return str(s.get("town", "")) == id)
	b.note("milestone", "%s: %d doors with a keeper" % [words, S.size()])
	for s in S:
		if _out_of_it(b): return
		if not await b.go(s.x, s.z, 1.0): b.note("no_way", "could not get in to %s in %s: %s" % [s.n, words, b.why]); continue
		await _shop_here(b, str(s.n))


## the keeper in front of you: a rest and a round at an inn, else the first thing there is money for
func _shop_here(b, what: String) -> void:
	await b.use(); await b.wait(0.5); await _read(b)
	if b.page() == "": b.note("no_page", "used %s and nothing opened" % what); return
	await b.wait(lerpf(0.5, 2.0, b.style.look))
	var had: int = b.p.coins
	if b.g.stations.mode == "inn":
		await b.pick("Buy a round"); await b.wait(1.5)
		if b.p.hp < b.p.max_hp * 0.8: await b.pick("Rest the night")
	elif b.style.greed > 0.4: await _tap(b, "tbuy")
	b.note("trade", "%s: %+d coins" % [what, b.p.coins - had])
	await b.close()


## a place on the way: walks up to it, and in when there is a way in
func _landmark(b, P: Dictionary) -> void:
	if not await _walk_to(b, str(P.name), P.x, P.z, 12.0): return
	if not Structs.has_way(Structs.T[P.t]) or Structs.T[P.t].has("locked") or b.style.look < 0.5:
		await b.go(P.x, P.z, 4.0); await b.clear(16.0); await b.loot(12.0); return
	var W := Structs.world_of(P, Structs.entry_at(P))
	if not await b.go(W.x, W.y, 1.0): b.note("no_way", "could not get to the way into %s: %s" % [P.name, b.why]); return
	if not b.g.in_cave: await _step_through(b, W.x, W.y, func(): return b.g.in_cave, 3.0)
	if b.g.in_cave: await _under(b)
	else: b.note("no_way", "stood on the way into %s and stayed outside" % P.name)


## a cave, or a ring of stones round a chest
func _hole(b, C: Dictionary) -> void:
	var cave: bool = C in Realms.caves
	if not await _walk_to(b, "a cave" if cave else "a ruin", C.x + 0.5, C.z + (7.5 if cave else 0.5), 2.0 if cave else 6.0): return
	if not cave: await b.clear(16.0); await b.loot(8.0); return
	await _step_through(b, C.x + 0.5, C.z, func(): return b.g.in_cave)
	if b.g.in_cave: await _under(b)
	else: b.note("no_way", "walked into the mouth of a cave and stayed outside")


## under a ruin or in a cave: fights, reads, opens, solves, goes on down, and comes out again
func _under(b) -> void:
	var g = b.g; var t0: float = b.now; var used := {}
	b.note("milestone", "inside: %s, floor %d" % [str(Structs.by[g.cave.st].name) if g.cave.has("st") else "a cave", int(g.cave.get("fl", 0)) + 1])
	while g.in_cave and not _out_of_it(b) and b.now - t0 < lerpf(60.0, 330.0, b.style.look):
		await b.clear(13.0)
		if _out_of_it(b) or not g.in_cave: return
		if b.p.hp < b.p.max_hp * 0.5: await b.rest()
		await b.loot(14.0)
		var L: Array = g.structs.inside.filter(func(s): return not used.has("%s%s,%s,%s" % [s.key, s.x, s.z, g.cave.get("fl", 0)]) and s.key != "puz" and g.dun.los(b.p.x, b.p.z, s.x, s.z))
		L.sort_custom(func(u, v): return (u.key == "next") < (v.key == "next") if (u.key == "next") != (v.key == "next") else b.dist(u.x, u.z) < b.dist(v.x, v.z))
		if L.is_empty():
			var seen: int = g.dun.seen.count(1)
			await b.explore(12.0)
			if g.in_cave and g.dun.seen.count(1) == seen and b.foes(14.0).is_empty(): break   # the map shows nothing more: out again
			continue
		if L[0].key == "next" and b.now - t0 < 40.0: await b.explore(12.0)   # not before the rest has been seen
		used["%s%s,%s,%s" % [L[0].key, L[0].x, L[0].z, g.cave.get("fl", 0)]] = true
		if not await b.go(L[0].x, L[0].z, 1.0): b.note("no_way", "could not get to '%s'" % L[0].n); continue
		await b.use(); await b.wait(0.6)
		b.note("find", "used '%s'" % L[0].n)
		if L[0].key == "clue": await b.wait(2.0); await b.close(); await _solve(b)
		await b.close()
	await _leave_under(b)


## the three stones or bells, once the mural has been read
func _solve(b) -> void:
	var Z: Dictionary = b.g.structs.puz
	if Z.is_empty() or Z.done: return
	var L: Array = b.g.structs.inside.filter(func(s): return s.key == "puz")
	for k in 3:
		var i: int = Z.order[k] if Structs.PZ[Z.k].m != "match" else k
		if not await b.go(L[i].x, L[i].z, 0.9): b.note("no_way", "could not get to '%s'" % L[i].n); return
		for turn in 4:
			if Structs.PZ[Z.k].m == "match" and Z.set[i] == Z.tgt[i]: break
			await b.use(); await b.wait(0.4)
			if Structs.PZ[Z.k].m != "match": break
	b.note("milestone" if Z.done else "cant", "the puzzle of %s (%s): %s" % [Structs.by[Z.id].name, Z.k, "solved" if Z.done else "not solved"])
	await b.loot(12.0)


## out of a cave, a ruin or a gate by the way you came
func _leave_under(b) -> void:
	var g = b.g
	for i in 6:
		if not g.in_cave or _out_of_it(b): return
		if g.cave.has("gate"):
			var E: Array = g.gates.exits
			if not E.is_empty(): await b.go(E[0].x + 0.5, E[0].y + 0.5, 0.4); await b.wait(3.0)
		elif g.dun.stairs.has("cx"):
			await b.go(g.dun.stairs.cx + 0.5, g.dun.stairs.cz + 0.5, 0.5); await b.wait(1.0)
		if g.in_cave: await b.clear(12.0)
	if g.in_cave: b.note("no_way", "could not find the way out: %s" % b.why)


# ---------------------------------------------------------------- ranked gates

func _inside_gate(b) -> bool: return b.g.in_cave and b.g.cave.has("gate")


func _enter_gate(b, q: Dictionary) -> void:
	if not await _walk_to(b, "the Rank %s gate" % q.rank, q.x, q.z, 2.4): return
	await b.clear(12.0)
	await b.go(q.x, q.z, 2.4); await b.use(); await b.wait(0.6)
	if b.page() == "": b.note("no_page", "used a Rank %s gate and nothing opened" % q.rank); return
	await b.wait(1.5)
	await b.pick("Step through the gate"); await b.wait(3.0)
	b.note("milestone" if _inside_gate(b) else "cant", "Rank %s gate, level %d: %s" % [q.rank, q.lv, "inside" if _inside_gate(b) else b.why])


func _clear_gate(b) -> void:
	var g = b.g; var q: Dictionary = g.gates.inside; var t0: float = b.now
	if b.style.care > 0.4: await b.rest()
	while _inside_gate(b) and not _out_of_it(b) and str(q.get("state", "")) != "cleared" and b.now - t0 < 600.0:
		await b.clear(14.0)
		if _out_of_it(b): return
		if b.p.hp < b.p.max_hp * 0.55: await b.rest()
		await b.loot(12.0)
		await b.explore(12.0)
	if _out_of_it(b): return
	b.note("milestone" if str(q.get("state", "")) == "cleared" else "cant", "Rank %s gate: %s after %d s" % [q.rank, q.get("state", "?"), roundi(b.now - t0)])
	await b.loot(16.0); await b.gear_up(); await b.spend()
	await _leave_under(b)


# ---------------------------------------------------------------- mounts, beasts and pets

func _has_mount(b) -> bool:
	var C: Dictionary = b.g.mounts.rhc()
	return not C.horse.is_empty() or not C.beast.is_empty() or b.g.mounts.riding()


## Wenna the stablemaster: a stable to keep what is tamed in
func _stable(b, tab: String) -> void:
	if not await _at(b, "stable", "Horse Stable" if tab == "horse" else "Beast Stable"): return
	if await b.pick("Build the"): await b.wait(0.5)
	b.note("milestone" if b.g.mounts.rhc().stab.get(tab, false) else "cant", "the stable: %d coins left %s" % [b.p.coins, b.why])
	await b.close()


## finds a wild creature, walks up to it without rolling or swinging, leaps on, and keeps the needle in the green
func _catch(b) -> bool:
	var M = b.g.mounts; var t: float = b.now
	if M.riding(): await b.press(KEY_V); await b.wait(1.0)   # nobody leaps from one horse on to the next
	while not _out_of_it(b) and b.now - t < 150.0:
		var W: Array = M.list.filter(func(w): return not w.get("mine", false) and b.dist(w.x, w.z) < 90.0)
		W.sort_custom(func(u, v): return b.dist(u.x, u.z) < b.dist(v.x, v.z))
		if W.is_empty(): await b.explore(12.0); continue
		var w: Dictionary = W[0]
		if not await b.go(w.x, w.z, 2.0): await b.clear(10.0); continue
		if b.dist(w.x, w.z) > 2.4: continue   # it has wandered on
		b.face(w.x, w.z); await b.wait(0.2); await b.use(); await b.wait(0.3)
		if not M.taming(): b.note("cant", "a %s at %.1f paces and G did nothing" % [Mounts.SP[w.c.sp].n, b.dist(w.x, w.z)]); await b.wait(1.0); continue
		var t1: float = b.now
		while M.taming() and not _out_of_it(b):   # the needle on the screen: A pulls it left, D right
			var n := float(M.ride.b) + float(M.ride.v) * 0.25
			b.hold(KEY_A, n > 0.06); b.hold(KEY_D, n < -0.06)
			await b.frames(1)
		b.let_go()
		var ok: bool = M.riding() and not M.taming()
		b.note("milestone" if ok else "cant", "a %s: %s after %.0f s" % [Mounts.SP[w.c.sp].n, "tamed" if ok else "it threw me", b.now - t1])
		if ok: await b.wait(1.0); return true
	b.note("cant", "no creature caught in %d s" % roundi(b.now - t))
	return false


## the breeding pen: the first two that belong together
func _pair(b) -> void:
	if not await _at(b, "stable", "Breeding pen"): return
	bought.pair = true
	await b.pick("First"); await b.wait(0.4); await b.pick("Second"); await b.wait(0.4)
	b.note("milestone" if await b.pick("Pair them") else "cant", "the breeding pen: %s" % b.why)
	await b.close()


func _pet(b) -> void:
	if not await _at(b, "stable", "Pets"): return
	b.note("milestone" if await b.pick("Adopt") else "cant", "a pet for %d coins: %s" % [b.g.pets.price(), b.why])
	await b.close()


# ---------------------------------------------------------------- the kingdoms, coaches and the Old Line

## one of the five: its ruler in the great hall, then the market
func _kingdom(b, K: Dictionary) -> bool:
	if not await _walk_to(b, str(K.name), K.x, K.z, 30.0): return false
	b.note("milestone", "%s, %d paces from Aldmoor" % [K.name, roundi(Vector2(K.x - b.g.wild.gate.x, K.z - b.g.wild.gate.y).length())])
	await b.press(KEY_V); await b.wait(0.6)   # down from the horse
	for s in b.g.realm_world.stations.filter(func(q): return str(q.realm) == str(K.id)):
		if _out_of_it(b): return true
		if not await b.go(s.x, s.z, 1.4): b.note("no_way", "could not get to %s in %s: %s" % [s.n, K.name, b.why]); continue
		await b.use(); await b.wait(0.6); await _read(b)
		if b.page() == "": b.note("no_page", "used %s in %s and nothing opened" % [s.n, K.name]); continue
		await _answer(b)
		b.note("milestone", "%s: %s" % [K.name, s.n])
		if s.key == "ruler": await b.pick("Ask for a royal task"); await b.wait(1.0)
		await b.close()
	await _doors(b, "m:" + str(K.id), "the market of " + str(K.name))
	return true


## every stop near enough to be on the map: coach posts, waystones, halts, landings
func _stops(b, been: Dictionary) -> Dictionary:
	var L: Array = b.g.transport.spots.map(func(s): return {"id": _stop_id(s), "n": s.label, "x": s.x, "z": s.z}) \
		+ b.g.transport.posts.map(func(s): return {"id": "post:" + str(s.id), "n": "the coach post of " + str(s.n), "x": s.x, "z": s.z})
	return _nearest(b, L, been, 500.0)


func _stop_id(s: Dictionary) -> String: return "%s %d,%d" % [s.kind, s.x, s.z]


## uses whatever takes you somewhere from here, each way once. True when it did
func _ride_on(b, been: Dictionary) -> bool:
	var T = b.g.transport
	for s in T.spots.duplicate():
		var id := _stop_id(s)
		if b.dist(s.x, s.z) > 14.0 or int(been.get("used " + id, 0)) > 4: continue
		been["used " + id] = int(been.get("used " + id, 0)) + 1; been[id] = true
		if not await b.go(s.x, s.z, 1.2): continue
		await b.use(); await b.wait(0.8); await _read(b)
		if b.page() == "": b.note("no_page", "used '%s' and nothing opened" % s.label); continue
		b.note("shop", "%s offers: %s" % [s.label, ", ".join(b.labels().map(func(q): return str(q.s)))])
		if await _tap(b, "trnpwake"): await b.wait(1.0); b.note("milestone", "woke the waystone; %d coins left" % b.p.coins)
		var L: Array = b.labels().filter(func(q): return str(q.act) in ["trncoach", "trnrail", "trnlift", "trnferry", "trnpgo", "trnpone"] and not been.has("%s %s %s" % [id, q.act, q.arg]))
		if L.is_empty(): await b.close(); continue
		if s.kind == "rail":   # the page says which halts are new to you: those first
			var R: Dictionary = T.ui.o
			var fresh: Array = L.filter(func(q): return T.lines_of(R).any(func(e): return "%d:%d" % [e.o.si - R.si, e.o.sj - R.sj] == str(q.arg) and not T.S().seen.has(e.o.key)))
			if not fresh.is_empty(): L = fresh
		var q: Dictionary = L[b.rng.randi() % L.size()]
		been["%s %s %s" % [id, q.act, q.arg]] = true
		var from := Vector2(b.p.x, b.p.z); var t: float = b.now
		await _click_at(b, q.at); await b.wait(2.0)
		if b.page() != "": b.note("cant", "%s: '%s' took me nowhere" % [s.label, q.s]); await b.close(); continue
		while not T.ride.is_empty() and not _out_of_it(b) and b.now - t < 400.0: await b.wait(1.0)
		b.note("milestone", "%s took me %d paces in %d s, to %s" % [s.label, roundi(from.distance_to(Vector2(b.p.x, b.p.z))), roundi(b.now - t), b.place()])
		return true
	return false


# ---------------------------------------------------------------- the storylines

## what the tracker says next: somebody to talk to, or something to do
func _story_step(b) -> void:
	var St = b.g.story; var S: Dictionary = St.S()
	var ids: Array = S.s.keys().filter(func(id): return int(S.s[id].st) in [1, 2] and St.D.ALL.has(id))
	ids.sort_custom(func(u, v): return int(bought.get("s:" + str(u), 0)) < int(bought.get("s:" + str(v), 0)))
	if ids.is_empty():   # no lead yet: they come to those who live a little
		await _depths(b, func(): return S.s.values().any(func(q): return int(q.st) in [1, 2]) or b.now > float(bought.get("wait", 0.0)))
		bought.wait = b.now + 90.0
		return
	var id: String = ids[0]; var q: Dictionary = S.s[id]
	bought["s:" + id] = int(bought.get("s:" + id, 0)) + 1
	var step = St.cur(id)
	if int(q.st) == 1 or int(q.q) != 1:
		var who: String = St.lead_who(id) if int(q.st) == 1 else str(step.at)
		b.note("quest", "%s: to %s" % [St.D.ALL[id].n, St.who_plain(who)])
		await _story_person(b, who)
		return
	b.note("quest", "%s: %s" % [St.D.ALL[id].n, St.prog_text(id)])
	var c := str(step.get("obj", {}).get("c", ""))
	if c in ["floor", "dfloor", "kill", "boss", "big", "level"]:
		var was: String = St.prog_text(id); var t: float = b.now
		await _depths(b, func(): return int(q.q) != 1 or (b.now - t > 240.0 and St.prog_text(id) == was))
	elif c in ["places", "inside", "writ"]:
		if not b.g.in_wild: await _out(b)
		var P := _nearest(b, b.g.structs.list, bought, 3000.0)
		if not P.is_empty(): bought[P.id] = true; await _landmark(b, P)
	else:   # paces, lands, beasts: out into the world
		if not b.g.in_wild: await _out(b)
		await b.explore(60.0)


## a story person: "k:king" is the King's own station; the others stand about in Aldmoor or the lands ("sty:<id>")
func _story_person(b, who: String) -> void:
	var key := who.trim_prefix("k:") if who.begins_with("k:") else "sty:" + who
	if await _at(b, key): await _answer(b)
	await b.close()


# ---------------------------------------------------------------- the Gilded Lemon

## Tansy for a potion or two, Pip to spread a rumour, Wren for whispers and to hand in what is done
func _lemon_shop(b) -> bool:
	if not await _at(b, "lemon"): return false
	var had: int = b.p.coins
	if b.p.coins > 400 and await _tap(b, "lmbuy"): await b.wait(0.5); await b.pick("Drink")
	await b.close()
	if b.p.coins > 500 and not bought.has("rumour") and await _at(b, "lemon_rum"): bought.rumour = true; await b.pick("Spread it"); await b.wait(0.6); await b.close()
	if not await _at(b, "lemon_info"): return false
	if await b.pick("Secret missions"):
		await b.wait(0.6)
		for i in 4:
			if not await _tap(b, "lmturn"): break
			b.note("milestone", "handed in a secret mission"); await b.wait(0.8)
	await b.pick("Whispers"); await b.wait(0.6)
	for i in 3:
		if b.p.coins < 120 or not await b.pick("Listen"): break
		await b.wait(0.8)
	b.note("milestone", "the Gilded Lemon: %+d coins, missions: %s" % [b.p.coins - had, b.g.lemon.active().map(func(m): return str(m.id))])
	await b.close()
	return true


## a secret mission: to its place, and there what its line on the tracker says
func _mission(b, m: Dictionary) -> void:
	var L = b.g.lemon; var G: Dictionary = L.goal(m); var t: float = b.now
	b.note("quest", "%s: %s" % [m.n, L.goal_text(m)])
	if str(G.t) == "floor":
		await _depths(b, func(): return L.ready(m) or b.now - t > 300.0); return
	if str(G.t) == "bring" and await _at(b, "mtrade"):   # the Material Trader sells what grows on the plains
		var had: int = b.p.coins
		while not L.ready(m) and await _tap(b, "mbuy", str(G.mat)): await b.wait(0.2)
		await b.close()
		if L.ready(m): b.note("milestone", "bought what they asked for at the Material Trader: %d coins" % (had - b.p.coins)); return
	if not await _out(b): return
	var P: Dictionary = L.place(L.at_of(m))
	if P.is_empty(): b.note("cant", "the mission does not say where: %s" % L.goal_text(m)); await b.explore(40.0); return
	if not await _walk_to(b, str(P.name), P.x, P.z, 5.0): return
	t = b.now
	var k := 0
	while not L.ready(m) and b.now - t < 200.0 and not _out_of_it(b):
		await b.clear(24.0); await b.loot(14.0)
		if L.ready(m): break
		k += 1   # nothing at the spot itself: round it, a little wider each time
		if str(G.t) in ["hunt", "visit"]: await b.go(P.x + cos(k * 1.1) * (12.0 + k * 4.0), P.z + sin(k * 1.1) * (12.0 + k * 4.0), 3.0)
		else: await b.explore(12.0)
	b.note("milestone" if L.ready(m) else "cant", "secret mission %s after %d s there: %s" % [m.n, roundi(b.now - t), L.goal_text(m)])


# ---------------------------------------------------------------- a base outside

## bushes and logs by hand, a tree with the Flint Hatchet everybody starts with; thatch made of the fiber; then B, and what that pays for
func _base(b) -> void:
	if not await _out(b): return
	var B = b.g.base; var t: float = b.now; var tried := {}
	await _walk_to(b, "a quiet spot", b.g.wild.gate.x - 60.0, b.g.wild.gate.y + 25.0, 6.0)
	while (B.have("fiber") + 3 * B.have("thatch") < 27 or B.have("wood") < 3) and b.now - t < 240.0 and not _out_of_it(b):   # a Thatch Foundation
		await b.clear(12.0)
		var N := _growing(b, ["bush"] if B.have("fiber") < 27 else ["log", "tree"], tried)
		if N.is_empty(): await b.explore(5.0); continue
		tried[N.at] = true
		if not await b.go(N.at.x + 0.5, N.at.y + 0.5, 1.5): continue
		await b.look_at(N.at.x + 0.5, 0.3, N.at.y + 0.5)
		await b.click(1, float(Base.node_of(N.k)[0]) + 0.5)   # attack held on it, until it gives
		await b.wait(0.6)                                     # and what falls comes sliding over
	b.note("trade", "gathered in %d s: %s" % [roundi(b.now - t), B.B().s])
	if _out_of_it(b): return
	await b.press(KEY_B); await b.wait(1.0)
	if b.page() == "": b.note("no_page", "B opened nothing"); return
	await b.pick("Refine"); await b.wait(0.6)
	while B.have("fiber") >= 3 and await _tap(b, "bdref", "thatch"): await b.wait(0.15)
	if not await _tap(b, "bdref", "planks"): b.note("cant", "no Planks out of %d Wood: the page wants a Workbench for it, and a Workbench costs 12 Planks" % B.have("wood"))
	await b.pick("Pieces"); await b.wait(0.6)
	var had: int = B.B().p.size()
	if await _tap(b, "bdpick", "foundation" if B.have("thatch") >= 9 else "torch"):
		for i in 12:   # turns about until it says "Click to place"
			b.face(b.p.x + sin(i * TAU / 12.0) * 3.0, b.p.z + cos(i * TAU / 12.0) * 3.0, -0.2); await b.wait(0.7)
			if B.why == "": await b.click(); await b.wait(0.5); break
		await b.press(KEY_B)
	b.note("milestone" if B.B().p.size() > had else "cant", "the base has %d pieces: %s" % [B.B().p.size(), B.why])
	await b.close()


## the nearest of these kinds of things to gather within sight that has not been tried
func _growing(b, kinds: Array, tried: Dictionary) -> Dictionary:
	var best := {}; var bd := INF; var c := Vector2i(floori(b.p.x), floori(b.p.z))
	for dz in range(-14, 15):
		for dx in range(-14, 15):
			var at := c + Vector2i(dx, dz); var d := Vector2(dx, dz).length()
			if d >= bd or tried.has(at): continue
			var k: String = b.g.base.kind_at(at.x, at.y)
			if k in kinds: bd = d; best = {"at": at, "k": k}
	return best


# ---------------------------------------------------------------- an older character

func _older(b, O: Dictionary) -> void:
	var g = b.g; var p = b.p
	seed(b.rng.seed)   # the gear comes from the game's own dice
	g.prog.sk = {"L": O.L, "xp": 0, "pts": 2 * (int(O.L) - 1) - O.a.values().reduce(func(m, v): return m + v, 0), "a": O.a.duplicate()}
	g.prog.lv = {"L": O.L, "a": {"smith": 0}}
	g.prog.best = O.floor; g.best_floor = O.floor; g.life.maxFloor = O.floor; g.life.kills = O.kills; p.kills = O.kills
	p.hot = []; p.ensure_hot(); p.hsel = 0
	p.hot[0] = DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1)
	# the best of what a chest, the lord's own chest and the lord gave on every floor somebody of that level has been through (or
	# as good a place), as fight/stakes_chars.txt has it: a level 16 on floor 10, 32 on 20. A weapon counts as a sword as good
	for f in range(1, int(O.L * 0.55)):
		for rar in [DB.roll_rar(0.0, f), DB.roll_rar(0.0, f, 2), [2, 2, 3, 3, 4].pick_random()]:
			var it: Dictionary = DB.make_item(rar, f)
			if it.cat == "atk":
				it = DB.make_weapon(DB.weapon_by_name("Iron Sword"), f, it.rar)
				if b.worth(it) > b.worth(p.hot[0]): p.hot[0] = it
			elif b._better(it, null): p.wear(it)
	p.bag = []   # (the rest is sold)
	p.sync_hands(); p.recompute()
	p.hp = p.max_hp; p.potions = 5; p.coins = O.coins
	b.note("older", "starts as an honest level %d: %s; %d health, %d coins, the lift goes to floor %d" % [O.L, ", ".join(p.gear_list().map(func(it): return DB.full_name(it))) + ", " + DB.full_name(p.hot[0]), roundi(p.max_hp), p.coins, O.floor],
		{"skills": O.a, "dmg": p.hot[0].dmg})
