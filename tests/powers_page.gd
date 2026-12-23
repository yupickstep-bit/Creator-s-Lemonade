extends Node
## What you see of the powers (scripts/powers_ui.gd), used as you use it: the Powers page is drawn and its buttons are clicked
## where they stand. Buying, ranks, the four slots and their refusals; nothing gives a ??? away; the HUD's slots lie on
## nothing; banners take turns; the tip and the admin lines. A part of --powerstest (PW=page)
var t
var g
var P: Powers
var ui
var S


func run(test) -> void:
	t = test; g = t.g; P = t.P; ui = P.ui; S = g.stations
	ui.set_process(false)   # (its clock is ours)
	var was := get_window().size; get_window().size = Vector2i(1280, 800); await frames(3)
	await buying(); await slots(); await hidden(); await on_screen(); banners(); tip(); admin()
	ui._ban.clear(); ui._up = 0.0; ui._low = 0.0; ui.set_process(true); get_window().size = was


func frames(n := 2) -> void:
	for i in n: await get_tree().process_frame


## click what the page shows for an act, in the middle of where it stands. False: there is no such button, or it is off
func click(a: String, arg = null) -> bool:
	S.queue_redraw(); await frames()
	for b in S.buttons:
		if b.act != a or b.arg != arg: continue
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = b.rect.get_center()
		var k = UIKit._sc.get(S.get_instance_id())
		if k != null: e.position = k[1] + (e.position - k[1]) * k[0]
		S._gui_input(e); await frames(1)
		return b.on
	return false


## the words a page or the HUD shows
func words(ci: CanvasItem) -> String:
	UIKit.debug = true
	ci.queue_redraw(); await frames(2)
	var L: Array = UIKit._seen.get(ci.get_instance_id(), []).map(func(e): return str(e.s))
	UIKit.debug = false
	return "\n".join(L)


func buying() -> void:
	t.fresh(); P.S().xp = 0; g.prog.powers.erase("pg")
	S.open("skills"); await frames()
	t.check(await click("podoor", "powers") and S.mode == "powers" and P.S().pg == "powers", "the Skills page has a door to the Powers page, and F9 remembers which you used last")
	var w: String = await words(S)
	t.check("0 Power EXP" in w and "All the EXP you earn" in w, "with nothing yet, one line says how Power EXP comes")
	await click("potab", "speed"); await click("popick", "fast_feet")
	t.check(ui.sel == "fast_feet" and not await click("pobuy") and P.rank("fast_feet") == 0, "too poor: the button is off and nothing is bought")
	S.act("pobuy", null)
	t.check(P.rank("fast_feet") == 0 and P.purse() == 0 and "Not enough" in S.msg, "and the act itself refuses too (%s)" % S.msg)
	P.earn(P.cost("fast_feet") + 5)
	t.check(await click("pobuy") and P.rank("fast_feet") == 1 and P.purse() == 5, "with enough it is yours, and the purse pays its price once (%d left)" % P.purse())
	t.check(await click("poslot", 0) and P.S().eq[0] == "fast_feet", "what you just bought goes into the next slot you click")
	P.S().xp = 1e6
	for r in [2, 3, 4, 5]:
		var c := P.cost("fast_feet"); var n := P.purse()
		t.check(await click("pobuy") and P.rank("fast_feet") == r and P.purse() == n - c, "rank %d for %d" % [r, c])
	t.check(not await click("pobuy") and "the highest" in await words(S), "at rank 5 there is nothing left to pay for")
	S.close()


func slots() -> void:
	t.fresh(); var ids := ["stonebreaker", "iron_blood", "fast_feet", "endless_breath", "drumroll"]
	for id in ids: P.S().own[id] = 1
	S.open("powers"); await frames()
	for id in ids.slice(0, 4): await click("potab", Powers.R[id].g); await click("popick", id); await click("poequip")
	t.check(P.S().eq == ids.slice(0, 4), "Equip fills the next free slot (%s)" % str(P.S().eq))
	await click("potab", "fists"); await click("popick", ids[4]); await click("poequip")
	t.check(P.S().eq == ids.slice(0, 4) and "All four slots are full" in await words(S), "with all four full it asks which one should give way")
	await click("poslot", 2)
	t.check(P.S().eq[2] == ids[4] and not P.worn("fast_feet") and P.rank("fast_feet") == 1, "the slot you click takes it; the other stays yours")
	await click("popick", "stonebreaker"); await click("poslot", 3)
	t.check(P.S().eq == ["stonebreaker", "iron_blood", ids[4], "endless_breath"], "looking at one that is equipped moves nothing")
	await click("poslot", 3); await click("poslot", 1); await click("popick", ids[4])
	t.check(P.S().eq == ["stonebreaker", ids[4], "iron_blood", "endless_breath"], "a slot first, then the power: one from another slot changes places (%s)" % str(P.S().eq))
	await click("pooff")
	t.check(P.S().eq == ["stonebreaker", null, "iron_blood", "endless_breath"], "Take off empties its slot")
	var e = t.foe(6.0); e.aggro = true
	var was: Array = P.S().eq.duplicate(); P.S().xp = 1e6
	await click("popick", ids[4]); await click("poequip"); await click("poslot", 1); await click("poslot", 0)
	t.check(P.S().eq == was and P.why_not() in await words(S), "chased: the slots stay as they are and the page says why (%s)" % P.why_not())
	await click("popick", ids[4])
	t.check(await click("pobuy") and P.rank(ids[4]) == 2, "but you can still buy")
	S.close(); t.no_foes()
	t.fresh(false); t.wear(["stonebreaker"]); S.open("powers")
	var w: String = await words(S)
	t.check("with your weapon" in w and "Bare-handed: x%s" % Powers.num(P.total(true, true)) in w and P.total(true, true) > P.total(true), "with a sword in hand the total also says what your bare hands would do")
	S.close()


## nothing on the page may give a secret power or a fusion away
func hidden() -> void:
	t.fresh(); P.S().fus = {}; S.open("powers")
	var all := ""
	for tab in ui.TABS:
		await click("potab", tab); all += await words(S)
		for a in S.buttons.filter(func(b): return b.act in ["popick", "pofuse"]).map(func(b): return [b.act, b.arg]): await click(a[0], a[1]); all += await words(S)
	var secret: Array = Powers.IDS.filter(func(id): return Powers.R[id].get("secret", 0))
	t.check(secret.size() == 2 and secret.all(func(id): return not str(Powers.R[id].n) in all and not Powers.words(id, 1) in all and str(Powers.R[id].hint).left(20) in all), "a secret power shows only ??? and its hint")
	t.check(Powers.FU.values().all(func(q): return not str(q.n) in all), "no fusion is named before you find it")
	t.check(Powers.IDS.all(func(id): return id in secret or str(Powers.R[id].n) in all), "every other power is on the page by name")
	await click("potab", "fusions"); all = await words(S)
	t.check(Powers.FU.values().all(func(q): return not str(Powers.R[q.a].n) in all and not str(Powers.R[q.b].n) in all), "nor does the Fusions tab name their powers")
	var f: String = Powers.FU.keys()[0]
	for k in ["a", "b"]: P.S().own[Powers.FU[f][k]] = 1
	P.equip(0, Powers.FU[f].a); P.equip(1, Powers.FU[f].b)
	all = await words(S)
	t.check(P.known(f) and str(Powers.FU[f].n) in all and "At work" in all, "once both are equipped it is named, and shown at work (%s)" % Powers.FU[f].n)
	S.close()


## the four slots, their counters and the key's name lie on nothing else, whatever the rest of the HUD shows
func on_screen() -> void:
	for VS in [Vector2i(1280, 800), Vector2i(1024, 640), Vector2i(1920, 1080)]:
		get_window().size = VS; t.fresh(false); await frames(3); g.hud.queue_redraw(); await frames(2)
		var V: Vector2 = g.hud.size
		t.check(absf(g.hud._fx_y - (V.y - 76.0)) < 1.0, "no power equipped: the HUD is as it was at %s" % str(VS))   # (_fx_y: how high the bottom left corner is filled)
		t.wear(["static_skin", "momentum", "living_weapon", "skyfall"]); P.shield = 80.0; P.shell = 40.0
		g.hud.queue_redraw(); await frames(2)
		var X: Array = ui.hud_rects(V.y - 76.0); var mine: Array = X[0] + X[1]
		var others := {"skill slots (F5-F8)": Rect2(V.x - 212, V.y - 128, 196, 46), "hotbar": Rect2(V.x / 2 - 224, V.y - 60, 448, 60), "bars": Rect2(V.x / 2 - 224, V.y - 90, 448, 30), "wand's spells": Rect2(V.x / 2 - 170, V.y - 156, 340, 54),
			"weapon cards and gear": Rect2(V.x - 424, V.y - 128, 424, 128), "health": Rect2(24, V.y - 76, 300, 76), "boss bar": Rect2(V.x / 2 - 260, 0, 520, 130), "crosshair": Rect2(V / 2.0 - Vector2(60, 60), Vector2(120, 120)), "minimap": Rect2(V.x - 214, 20, 214, 184)}
		var hit: Array = others.keys().filter(func(k): return mine.any(func(r): return r.intersects(others[k])))
		t.check(X[1].size() == P.counters().size() and X[1].size() >= 3 and hit.is_empty() and mine.all(func(r): return Rect2(Vector2.ZERO, V).encloses(r)), "the slots and %d counters stand clear of the rest at %s %s" % [X[1].size(), str(VS), str(hit)])
		t.check(g.hud._fx_y <= mine.map(func(r): return r.position.y).min(), "and what is hurting you stands above them")
		g.hints.cur = "dodge"; g.hints.t = 3.0; var tp: Rect2 = g.hints.plate_rect(V)
		t.check(tp.has_area() and not ui.hud_rects(V.y - 76.0, tp)[1].any(func(r): return r.intersects(tp)), "a long tip lies on none of the counters"); g.hints.cur = ""
	get_window().size = Vector2i(1280, 800); await frames(3)


func banners() -> void:
	t.fresh(); ui._ban.clear(); ui._up = 0.0; g.msgs.clear()
	g.say("New power: Iron Blood"); g.say("Something else")
	ui.banner("Iron Blood", "A new power. Open the Powers page to equip it.", "iron_blood")
	var f: String = Powers.FU.keys()[0]
	ui.banner(Powers.FU[f].n, Powers.FU[f].d, "")
	t.check(g.msgs.size() == 1 and str(g.msgs[0].t) == "Something else", "the banner says it: the line in the middle of the screen is taken back")
	t.check(ui._ban[1].ids == [Powers.FU[f].a, Powers.FU[f].b], "a fusion's banner shows both its powers")
	for V in [Vector2(1280, 800), Vector2(1024, 640), Vector2(1920, 1080)]:
		for i in 2:
			var r: Rect2 = ui.ban_rect(V)
			t.check(Rect2(Vector2.ZERO, V).encloses(r) and r.end.y < V.y / 2.0 - 40.0 and r.position.y >= 120.0, "the banner '%s' is on the screen, under the boss's bar and over the crosshair at %s" % [ui._ban[0].t, str(V)])
			ui._ban.reverse()
	g.talk_ui.visible = true; ui._process(1.0)
	t.check(ui._up == 0.0, "it waits while somebody talks to you")
	g.talk_ui.visible = false; ui._process(1.0)
	t.check(ui._up > 0.0 and ui._ban.size() == 2 and ui._low > 150.0, "then the first is up, and the middle lines keep under it")
	ui._process(3.1)
	t.check(ui._ban.size() == 1 and ui._ban[0].t == Powers.FU[f].n, "after 4 seconds the next one follows")
	ui._process(4.1); ui._process(1.0)
	t.check(ui._ban.is_empty() and ui._low <= 0.0 and ui._lay.mouse_filter == Control.MOUSE_FILTER_IGNORE, "then they are gone, and they never took a click")


func tip() -> void:
	t.fresh(); P.S().xp = 0
	var low: int = Powers.IDS.map(func(id): return P.cost(id)).filter(func(c): return c > 0).min()
	P.earn(low - 1); var a: bool = ui.invites(); P.earn(1); var b: bool = ui.invites()
	t.check(not a and b, "the first power can be paid for at %d, not before" % low)
	g.hints.S().seen.erase("powers"); g.hints.queue = []; g.hints.cur = ""; g.hints.look()
	t.check("powers" in g.hints.queue and not "{" in g.hints.text("powers"), "then the tip comes: %s" % g.hints.text("powers"))
	g.hints.queue = []; P.S().own["fast_feet"] = 1; g.hints.S().seen.erase("powers"); g.hints.look()
	t.check(not "powers" in g.hints.queue, "not once you have one")


func admin() -> void:
	t.fresh(); var A = g.settings_ui.admin; A.g = g; var n := P.purse()
	A.run("power_xp")
	t.check(P.purse() == n + 50000, "admin: Power EXP +50,000")
	A.run("powers_all")
	t.check(Powers.IDS.all(func(id): return P.rank(id) == 5), "admin: all %d powers at rank 5, the missions' and the secret ones too" % Powers.IDS.size())
	t.wear(["charge"]); A.run("powers_none")
	t.check(P.owned().is_empty() and P.S().eq == [null, null, null, null] and P.fusions().is_empty() and P.counters().is_empty(), "admin: all forgotten, nothing left at work")
