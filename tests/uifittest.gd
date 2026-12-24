extends Node
## UI boxes fit their text and the game (task #30): UIKit's measuring, wrapping and fitting, every drawn menu's text
## stays inside its panel, every button's label fits its button at a readable size, the small station windows are
## sized to what they show, HUD messages wrap on plates that stay on screen, the talk intro box fits its page, and
## Godot's own windows wear the game's theme and lettering.
## Run: -- --uifittest     (tests/menushots.gd runs the same screens and takes pictures)
var g
var fails := 0
var shoot := false
var out := ""
var tag := ""


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n:
		if g.player: g.player.hp = g.player.max_hp
		await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	# measuring and wrapping
	var long := "The quick brown fox jumps over the lazy dog while the torches gutter in the long dark hall of the Forgeborn Depths"
	var L := UIKit.wrap_lines(long, 200.0, 14)
	var ok := L.size() > 2
	for ln in L: ok = ok and UIKit.measure(ln, 14) <= 200.0
	check(ok, "wrap_lines breaks long text into lines no wider than the box (%d lines)" % L.size())
	var W := UIKit.wrap_lines("Supercalifragilisticexpialidociousandmore", 60.0, 14)
	ok = W.size() > 1
	for ln in W: ok = ok and UIKit.measure(ln, 14) <= 60.0
	check(ok, "a single word wider than the box is split too")
	check(UIKit.wrap_lines("", 100.0, 14).is_empty() and UIKit.wrap_lines("a\nb", 100.0, 14).size() == 2, "empty text has no lines; a new line starts a line")
	var z := UIKit.fit_size(long, 120.0, 14)
	check(z == int(UIKit.n("font", "button_min", 11)), "fit_size stops at the smallest readable size")
	check(UIKit.fit_size("Go", 120.0, 14) == 14, "a short label keeps its size")
	check(UIKit.measure(UIKit.cut(long, 150.0, 13), 13) <= 150.0 and UIKit.cut(long, 150.0, 13).ends_with("…"), "cut fits a width with an ellipsis")
	for k in ["wood", "inset", "parchment", "plate", "button", "button_hover", "button_hot", "button_off"]:
		check(UIKit.style(k) != null, "painted frame '%s' loads" % k)
	# the game
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(4)
	if shoot:
		out = OS.get_environment("SHOTS_DIR")
		if out == "": out = ProjectSettings.globalize_path("user://shots")
		DirAccess.make_dir_recursive_absolute(out)
		g.player.coins = 123456
	UIKit.debug = true
	# Control windows wear the theme
	var T := UIKit.theme()
	check(g.talk_ui.theme == T and g.settings_ui.theme == T and g.net_ui.theme == T, "talk, settings and multiplayer windows wear the game's theme")
	check(T.default_font == UIFont.wide() and T.get_stylebox("normal", "Button") == UIKit.style("button"), "their buttons use the game's lettering and painted planks")
	check(Art.panel_box() == UIKit.style("wood"), "the old stone menu tile is replaced by the oak frame")
	# every sign the game writes (a crown, a tick, a heart) is in a font it ships: the player's computer may have none of them
	var lost := {}; var lit := RegEx.create_from_string("\"(?:[^\"\\\\\\n]|\\\\.)*\"|#[^\\n]*"); var odd := RegEx.create_from_string("[^\\x00-\\x7e]")
	var dirs := ["res://data", "res://scripts"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(d): dirs.append(d + "/" + sub)
		for f in DirAccess.get_files_at(d):
			var t := ""
			if f.ends_with(".json"): t = JSON.stringify(JSON.parse_string(FileAccess.get_file_as_string(d + "/" + f)))
			elif f.ends_with(".gd"):
				for m in lit.search_all(FileAccess.get_file_as_string(d + "/" + f)):
					if not m.get_string().begins_with("#"): t += m.get_string().c_unescape()
			for m in odd.search_all(t):
				var ch := m.get_string(); var u := ch.unicode_at(0)
				if u != 0xfe0f and not (load(UIFont.BODY_PATH) as Font).has_char(u) and not (load(UIFont.SIGNS_PATH) as Font).has_char(u): lost[ch] = f
	check(lost.is_empty(), "every sign the game writes is in its own fonts (missing: %s; tools/art_kit/scripts/sign_font.py)" % str(lost))
	var bold := UIFont.title().get_string_size("Lemonade", HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x - 8.0   # less its pixel a letter
	check(bold > (load(UIFont.TITLE_PATH) as Font).get_string_size("Lemonade", HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x + 2.0, "headings are drawn in the bold cut")
	# every drawn menu, on a normal screen and a small one
	var sizes: Array = [Vector2i(1280, 800), Vector2i(1024, 640)]
	if OS.get_environment("UIFIT_SMALL_ONLY") == "1": sizes = [Vector2i(1024, 640)]   # pictures of the small pass alone
	for VS in sizes:
		get_window().size = VS
		await frames(3)
		tag = "" if VS.x == 1280 else "_small"
		print("screen %s, menus drawn at %s" % [str(VS), str(g.stations.size)])
		check(Vector2i(g.stations.size) == VS, "the menus really are drawn at %s (got %s)" % [str(VS), str(g.stations.size)])
		await menus()
	await level_ups("new")
	await busy_hud()
	# and again for someone who has played for months
	old_hand()
	for VS in sizes:
		get_window().size = VS
		await frames(3)
		tag = "_full" if VS.x == 1280 else "_full_small"
		await menus()
	await level_ups("old")
	await busy_hud()
	get_window().size = Vector2i(1280, 800); await frames(3)
	# the HUD: a long message and the paused screen's controls help
	g.say("A very long message to see that the HUD wraps it and puts a smoky plate behind it, rather than letting it run off the edge of a small screen.", Color("#ffcf8a"))
	g.say("Short note.", Color("#ffcf8a"))
	UIKit.spills.clear(); UIKit.clashes.clear()
	g.hud.queue_redraw(); await frames(3)
	var Vh: Vector2 = g.hud.size
	var pw: float = g.hud._pw()
	var lines := PackedStringArray()
	for m in g.msgs:
		if str(m.t).begins_with("A very long message"): lines = UIKit.wrap_lines(str(m.t), pw, 18)
	var pr := UIKit.plate_rect(Vh.x / 2.0, 160.0, lines, 18)
	check(lines.size() > 1 and pr.position.x >= 0.0 and pr.end.x <= Vh.x and pr.size.x <= pw + 2.0 * UIKit.n("pad", "plate_x", 14) + 0.5, "a long HUD message wraps onto a plate that stays on the screen (%d lines, %s)" % [lines.size(), str(pr)])
	if shoot: await _shot("hud_msg")
	# the centre lines (playtest: four or five stacked mid-screen): three at most, the rest wait their turn, a line
	# already up is not said again, and notices (journal, Chronicle, achievements) go to the small feed at the side
	g.msgs.clear(); g.set_process(false); g.net_ui.open_ = true   # (the test turns their clock)
	for i in 6: g.say("Line %d of a crowd of messages." % i)
	g.say("Line 0 of a crowd of messages.")
	g.say("Journal: Lands — The Grassy Plains", Color("#e8d8a0"), true)
	g.say("New creature: Giant Rat (#3)")
	var said: Array = await hud_says(); var mid := func(L: Array) -> Array: return L.filter(func(s): return s.begins_with("Line ")).map(func(s): return int(s.substr(5, 1)))
	check(mid.call(said) == [0, 1, 2] and g.msgs.size() == 8, "six lines at once: three stand, three wait their turn, and the repeat was dropped (%s up)" % str(mid.call(said)))
	check(g.msgs.filter(func(m): return m.get("feed", false)).size() == 2 and "Journal: Lands — The Grassy Plains" in said, "a journal notice and a new creature go to the side feed, not the middle")
	g._msg_tick(0.5); g.say_now("The doors slam shut!"); said = await hud_says()
	check("The doors slam shut!" in said and mid.call(said).size() == 2 and g.msgs.filter(func(m): return not m.feed)[0].t == "The doors slam shut!" and mid.call(g.msgs.map(func(m): return m.t)).slice(-3) == [3, 4, 5], "what can't wait stands first, at once, however many lines wait, and none of those that wait is lost (%s below it)" % str(mid.call(said)))
	var most := 0; var had := {}
	for k in 24:
		said = await hud_says(); most = maxi(most, mid.call(said).size())
		for i in mid.call(said): had[i] = int(had.get(i, 0)) + 1
		g._msg_tick(1.0)
	check(most <= 3 and had.size() == 5 and had.values().min() >= 3 and g.msgs.is_empty(), "never more than three at a time, and each waiting line still has its three seconds and more (%s)" % str(had))
	for t in ["The lord wakes!", "Too tired to roll!", "No potion left."]: g.say_now(t); g._msg_tick(0.5)
	g.say_now("The lord has fallen!"); said = await hud_says()
	check("The lord has fallen!" in said and not "The lord wakes!" in said and "Too tired to roll!" in said and "No potion left." in said, "a fourth line that can't wait stands at once too, in place of the oldest")
	g.msgs.clear()
	# what you pick up goes to the side, the same things on one line
	for i in 3: g.got("Pebble", Color.WHITE)
	for i in 2: g.got("Iron Ore", Color.WHITE, 2)
	g.got("Iron Sword", Color.WHITE); g._msg_tick(0.5); said = await hud_says()
	check("Pebble × 3" in said and "Iron Ore × 4" in said and "Iron Sword" in said and g.msgs.size() == 3 and g.msgs.all(func(m): return m.feed), "loot stands at the side, the same things joined (%s)" % str(g.msgs.map(func(m): return m.t)))
	g.msgs.clear(); g.set_process(true); g.net_ui.open_ = false
	# keep clear of the quest tracker and the minimap
	var tb := Rect2(Vh.x - 376.0, 188.0, 360.0, 300.0)
	g.story.box = tb
	var mb: Vector2 = g.hud.msg_box(Vh)
	check(mb.x + mb.y / 2.0 + UIKit.n("pad", "plate_x", 14) <= tb.position.x and mb.x - mb.y / 2.0 >= 0.0, "the middle lines stay left of the quest tracker (%d..%d, tracker from %d)" % [int(mb.x - mb.y / 2.0), int(mb.x + mb.y / 2.0), int(tb.position.x)])
	g.story.box = Rect2()
	await cards()
	await char_page()
	# the talk intro fits its page: grows for a long one, shrinks for a short one, never leaves the screen
	var tu = g.talk_ui
	if tu.has_method("pages"):
		var page := "The forge-masters of the Depths kept their fires lit for a thousand years, and every blade they made was named. ".repeat(2)
		tu.pages("A page", [page], func(): pass)
		await frames(4)
		var h_long: float = tu.intro_box.size.y
		var vr: Rect2 = tu.get_viewport_rect()
		check(vr.encloses(tu.intro_box.get_global_rect()), "the intro box stays on the screen (%s)" % str(tu.intro_box.get_global_rect()))
		if shoot: await _shot("talk_intro")
		tu.pages("A page", ["Short."], func(): pass)
		await frames(4)
		var h_short: float = tu.intro_box.size.y
		check(h_short < h_long - 20.0, "the intro box shrinks round a short page (%d < %d)" % [int(h_short), int(h_long)])
		tu.pages("A page", [page.repeat(12)], func(): pass)
		await frames(4)
		check(vr.encloses(tu.intro_box.get_global_rect()) and tu.intro_txt.scroll_active, "a page too tall for the screen keeps the box on it and scrolls (%s)" % str(tu.intro_box.get_global_rect()))
		tu.intro_end()
	# the title screen and its character list
	g.to_title(); await frames(2)
	await look("title", g.title)
	g.title.picking = true
	await look("title_chars", g.title)
	g.title.picking = false
	UIKit.debug = false
	print("UIFITTEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit()


## the words on the play screen as it is now
func hud_says() -> Array:
	var id: int = g.hud.get_instance_id(); var watch := func() -> void: UIKit._seen[id] = []
	g.hud.draw.connect(watch); await frames(2); g.hud.draw.disconnect(watch)
	var L: Array = UIKit._seen[id].filter(func(e): return e.what == "text").map(func(e): return str(e.s))
	UIKit._seen.erase(id)
	return L


## the play screen at its fullest (the simulated players, 23 Dec 2026): a wand with a full row of spells and its name just come up, the
## EXP of a kill, a tip and long lines at once, on foot, in the saddle, taming and building; what you can do where you stand,
## with someone to talk to; the person you look for, behind you; five sacks left where you fell; every piece of gear on and four skills
## at the ready; a boss fight behind a gate, with your eye on another of its monsters
func busy_hud() -> void:
	var hud = g.hud; var p = g.player; var id: int = hud.get_instance_id(); var GT: Gates = g.gates
	var hot0: Array = p.hot.duplicate(); var in0: bool = g.in_town; var graves0: Array = g.graves.list(); var sack0: Array = p.sack.duplicate()
	var eq: Array = g.spec.S().eq; var eq0 := eq.duplicate()
	for i in 4: eq[i] = Spec.SK.keys()[i]
	p.sack.assign(range(10).map(func(i): return {"it": DB.make_item(5, 100, "arm" if i < 5 else "trk"), "x": 0, "y": 0}))
	g.prog.graves = range(Graves.MAX).map(func(i): return {"id": "t%d" % i, "t": Graves.now(), "fr": "X", "fl": 99, "x": 0.0, "z": 0.0, "items": [], "mats": {}, "coins": 1, "where": "in a Rank E gate (The Bone Ossuary)", "slots": {}})
	var watch := func() -> void: UIKit._seen[id] = []; UIKit._clip[id] = Rect2(Vector2.ZERO, hud.size)
	hud.draw.connect(watch)
	var W := Wands.make_wand(7, 100); W.sock = []; W.dmg *= 1000.0   # its card says as much as fits
	for k in ["hatchet", "pick", "sickle", "shovel"]: g.base.B().t[k] = {"l": 0, "d": 1}   # every tool
	var spells: Array = Wands.RGEM.keys(); spells.sort_custom(func(a, b): return UIKit.measure(Wands.spell_of(Wands.make_gem(a, 7))[0], 10) > UIKit.measure(Wands.spell_of(Wands.make_gem(b, 7))[0], 10))
	while W.sock.size() < Wands.slots(W): W.sock.append(Wands.make_gem(spells[W.sock.size() % spells.size()], 7))
	var wide: String = g.hints.D.order[0]   # the tip with the most to say
	for t in g.hints.D.order:
		if UIKit.measure(g.hints.text(t), 17) > UIKit.measure(g.hints.text(wide), 17): wide = t
	var Sps: Array = Mounts.SP.keys(); Sps.sort_custom(func(a, b): return UIKit.measure(Mounts.SP[a].n, 14) > UIKit.measure(Mounts.SP[b].n, 14))
	var flies: String = Sps.filter(func(s): return Mounts.SP[s].ab in ["fly", "fire"])[0]
	for VS in [Vector2i(1024, 640), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		get_window().size = VS; g.net_ui.open_ = true
		var nm := "_%dx%d" % [VS.x, VS.y]
		# in town: the Royal Steward before you, and somebody you look for at your back
		if not g.in_town: g.enter_town(false)
		g.stations.close(); var st: Array = g.town.stations.filter(func(q): return q.key == "person" and q.has("talk"))
		p.x = st[0].x; p.z = st[0].z; p.hsel = 0; p.hot[0] = W; p.sync_hands()
		Talk.st(g).track = "folk:" + People.FOLK[0].fid; await frames(4)
		var tp = g.people.track_pos()
		if tp != null: p.yaw = atan2(tp.x - p.x, tp.z - p.z); await frames(3)   # (the camera looks along -z)
		g.set_process(false)
		check(g.town.near_station() != null and g.talk_target() != null and tp != null and p.cam.is_position_behind(tp), "somebody to speak to, and the one you look for behind you" + nm)
		g.hot_name_t = 1.0; g.xp_fl = [{"n": 61728394, "t": 0.0}]; g.hints.cur = wide; g.hints.t = 0.0
		g.msgs.clear()
		for i in 3: g.say("A line in the middle of the screen, long enough to need all of the room that it is given there, number %d" % i)
		for i in 8: g.got(DB.full_name(W) + " %d" % i, Color.WHITE)
		g._msg_tick(0.5)
		await look("busy_town" + nm, hud)
		Talk.st(g).track = null
		# out in the wild: the same wand on foot, riding, flying, taming and building, as the EXP floats up
		g.enter_wild(); g.set_process(true); p.x = g.wild.gate.x - 40.0; p.z = g.wild.gate.y; await frames(6); g.set_process(false)
		for how in ["foot", "ride", "fly", "tame", "build"]:
			var c := Mounts.roll(flies if how == "fly" else Sps[0])
			g.mounts.ride = {} if how in ["foot", "build"] else {"w": {"c": c, "mine": false}, "c": c, "tame": how == "tame", "b": 0.0, "v": 0.0, "trust": 0.5, "t": 0.0, "sp": 0.0, "lx": p.x, "lz": p.z, "br": 0.0, "bt": 0.0}
			g.base.on = how == "build"
			for t in [0.0, 0.8, 1.5]:
				g.hot_name_t = 1.0; g.xp_fl = [{"n": 61728394, "t": t}]; g.hints.cur = wide; g.hints.t = 0.0
				await look("busy_%s_%d%s" % [how, t * 10, nm], hud)
			if how == "build": g.net_ui.open_ = false; await look("busy_build_click" + nm, hud); g.net_ui.open_ = true   # its help lies where the piece you build is named
		g.mounts.ride = {}; g.base.on = false
		# an animal to tame, with its name and how rare it is
		g.mounts.near_w = {"c": Mounts.roll(Sps[0])}; await look("busy_animal" + nm, hud); g.mounts.near_w = null
		# behind a gate: its master awake, and you look at one of the others
		g.set_process(true); GT.enter(GT.debug_spawn("S", "drowned_crypt", {"red": true, "double": false, "mismatch": true})); await frames(3)
		GT.debug_to_boss(); await frames(2)
		var boss = GT.masters()[0]; boss.dormant = false; boss.aggro = true; await frames(2)
		g.set_process(false); g.guard = boss; g.boss_fight = true
		var E: Array = g.enemies.filter(func(e): return e != boss and not e.has_meta("elite")); E.sort_custom(func(a, b): return str(a.m.name).length() > str(b.m.name).length())
		GT.make_elite(E[0], ["regenerating", "explosive", "armored"])   # the longest name there is
		g.look_t = E[0]; await look("busy_boss" + nm, hud); g.look_t = null
		g.set_process(true); g.boss_fight = false; g.guard = null; GT.leave(); await frames(3)
	hud.draw.disconnect(watch); UIKit._seen.erase(id); UIKit._clip.erase(id)
	g.msgs.clear(); g.xp_fl.clear(); g.hints.cur = ""; g.net_ui.open_ = false; g.hot_name_t = 0.0
	p.sack.assign(sack0); eq.assign(eq0); p.hot.assign(hot0); p.sync_hands(); g.prog.graves = graves0
	if in0: g.enter_town(false)
	get_window().size = Vector2i(1280, 800); await frames(3)


## the HUD again, noting where every line of text lands
class Noted extends "res://scripts/hud.gd":
	var said: Array = []   # [the line, its box]

	func _draw() -> void:
		said = []
		super()

	func _txt(p: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, _w := -1.0) -> void:
		var tw := UIKit.measure(s, size)
		if tw <= (_w if _w > 0.0 else (self.size.x - 40.0 if _w == 0.0 and align == HORIZONTAL_ALIGNMENT_CENTER else INF)):   # not one it breaks up: those come back line by line
			var f := UIFont.at(size)
			said.append([s, Rect2(p.x - tw * {HORIZONTAL_ALIGNMENT_CENTER: 0.5, HORIZONTAL_ALIGNMENT_RIGHT: 1.0}.get(align, 0.0), p.y - f.get_ascent(size) * 0.8, tw, f.get_ascent(size) * 0.8 + f.get_descent(size) * 0.5)])
		super(p, s, size, c, align, _w)


## the cards in the middle of the screen: you died (with the longest place names), a Hardcore character is gone, you fell, click to
## play. All of it is there, on the page, clear of the quest list, the minimap, the tip, the hotbar and of every other line
func cards() -> void:
	var H := Noted.new(); H.g = g; H.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.hud.get_parent().add_child(H); g.hud.visible = false
	var by_w := func(a, b): return UIKit.measure(a, 40) > UIKit.measure(b, 40)
	var th: Array = g.gates.TH.themes.map(func(t): return str(t.name)); th.sort_custom(by_w)
	var ru: Array = Structs.list.map(func(t): return str(t.name)); ru.sort_custom(by_w)
	var gate := "in a Rank E gate (%s × %s)" % [th[0], th[1]]
	var sack := "Left where you fell: 37 items, 1234 materials, 12345678 coins.\nGet back within 10 minutes to recover it all. You wake in Aldmoor."
	var kept := "You keep your 12345678 coins. Left where you fell: 37 items, 1234 materials.\nGet back within 10 minutes to recover it all. You wake in Aldmoor."
	var was: String = Chars.me().name; var scale0 = Settings.val("uiScale")
	Chars.me().name = "Wilhelmina Marrowhammer".left(22); Chars.me().diedWhere = gate
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	g.enter_town(false); g.story.qt = true
	var st: Array = g.town.stations.filter(func(q): return q.key == "shop")   # somebody's prompt in the middle too
	if not st.is_empty(): g.player.x = st[0].x; g.player.z = st[0].z
	for VS in [Vector2i(1024, 640), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		for k in [1.0, 1.25]:
			Settings.S.uiScale = k; get_window().size = VS
			await frames(4)
			for c in [["on floor 3", "You died on floor 3", kept], ["in a ruin", "You died in " + ru[0], sack], ["in a gate", "You died " + gate, sack], ["Hardcore", "%s has fallen" % Chars.me().name, "Died " + gate], ["fell", "You fell on floor %d" % g.floor_n, "Your Vault is safe"], ["click", "Creator's Lemonade", "Click to play · Q to save"]]:
				g.over = c[0] in ["Hardcore", "fell"]; g.hard_fallen = c[0] == "Hardcore"
				g.death_msg = [c[1], c[2]]; g.death_t = 0.0 if g.over or c[0] == "click" else 4.0
				g.hints.cur = "skills"; g.hints.t = 1.0
				for i in 4: g.say("A notice at the side that takes up all the room that it is given, number %d" % i, Color.WHITE, true)
				for i in 3: g.say("Something else that was just said in the middle of the screen, long enough for two lines on a small page, number %d" % i)
				await frames(2)
				var V: Vector2 = H.size; var bad: Array = []
				var from: int = -1   # the card is drawn last of all
				for i in H.said.size():
					if from < 0 and str(c[1]).begins_with(str(H.said[i][0])) and str(H.said[i][0]).length() > 7: from = i
				var mine: Array = H.said.slice(from) if from >= 0 else []
				var all := " ".join(mine.map(func(l): return l[0])).replace("\n", " ")
				for part in [c[1], str(c[2]).replace("\n", " ")]:
					if not all.contains(part): bad.append("not there: '%s'" % part)
				var clear := {"the hotbar": Rect2(V.x / 2.0 - 220.0, V.y - 58.0, 440.0, 58.0)}
				if not g.over:
					if not g.story.box.has_area(): bad.append("(no quest list to keep clear of)")
					if H.mini_end < 100.0 or g.story.box.position.y < H.mini_end: bad.append("the quest list lies on the minimap's frame (%.0f, %.0f)" % [g.story.box.position.y, H.mini_end])
					clear.merge({"the quest list": g.story.box, "the minimap": Rect2(V.x - 206.0, 14.0, 206.0, 196.0)})
					if c[0] != "click": clear["the tip"] = g.hints.plate_rect(V)   # (no tip while that one is up)
				for i in mine.size():
					var r: Rect2 = mine[i][1]
					if not Rect2(Vector2(8, 8), V - Vector2(16, 16)).encloses(r): bad.append("off the page: '%s' %s" % [str(mine[i][0]).left(40), r])
					for q in clear:
						if (clear[q] as Rect2).intersects(r): bad.append("'%s' over %s" % [str(mine[i][0]).left(40), q])
					for j in H.said.size():
						if j >= from + i: break
						if (H.said[j][1] as Rect2).grow(-1.0).intersects(r): bad.append("'%s' on '%s'" % [str(mine[i][0]).left(40), str(H.said[j][0]).left(40)])
				check(bad.is_empty(), "the card %s at %d x %d, size of text %.2f (page %d x %d): readable, clear of everything%s" % [c[0], VS.x, VS.y, k, V.x, V.y, "" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 4))])
				if g.over and not mine.is_empty() and absf((mine[0][1] as Rect2).get_center().x - V.x / 2.0) > 1.0: check(false, "... and in the very middle")
				if shoot: await _shot("card_%s_%d_%d" % [c[0].validate_filename().replace(" ", "_"), VS.x, k * 100])
	g.over = false; g.hard_fallen = false; g.death_t = 0.0; g.hints.cur = ""
	Chars.me().name = was; Chars.me().erase("diedWhere"); Settings.S.uiScale = scale0
	H.queue_free(); g.hud.visible = true
	get_window().size = Vector2i(1280, 800); await frames(3)


## the character page (C) is a part of the HUD: with something in every slot, both hands full and the most to say about each, all of
## it is inside the page, nothing on anything else, and the page does not cut the quest list in two
func char_page() -> void:
	var p = g.player; var hud = g.hud; var id: int = hud.get_instance_id(); var scale0 = Settings.val("uiScale")
	var long := func(it: Dictionary) -> int: return DB.full_name(it).length() + 24 * (it.get("s", {}) as Dictionary).size()
	var most := func(make: Callable) -> Dictionary:
		var best: Dictionary = make.call()
		for i in 30:
			var it: Dictionary = make.call()
			if long.call(it) > long.call(best): best = it
		return best
	p.sack.clear(); p.lhand = null; p.hsel = 0; p.hot[0] = DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1, 0); p.sync_hands()
	for b in DB.IT.ARMS.keys().filter(func(k): return not DB.IT.ARMS[k].get("special", false)):
		if p.worn()[DB.wr_slot({"cat": "arm", "bases": [b]})] < 0: p.wear(most.call(func(): return DB.make_gear("arm", 7, 100, b)))
	for ring in [1, 0]:
		var B: Array = DB.IT.TRKS.keys().filter(func(k): return int(DB.IT.TRKS[k].get("ring", 0)) == ring and not DB.IT.TRKS[k].get("special", false))
		for i in 3 - ring: p.wear(most.call(func(): return DB.make_gear("trk", 7, 100, B.pick_random())))
	p.hot[0] = Wands.make_wand(7, 100)
	while p.hot[0].sock.size() < Wands.slots(p.hot[0]): p.hot[0].sock.append(Wands.make_gem("twin", 7))
	p.sync_hands(); p.recompute()
	check(p.gear_list().size() == 10, "something in all ten slots (%d)" % p.gear_list().size())
	g.enter_town(false); g.story.qt = true; g.show_char = true
	var watch := func() -> void: UIKit._clip.erase(id); UIKit._seen.erase(id)
	hud.draw.connect(watch)
	for VS in [Vector2i(1024, 640), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		for k in [1.0, 1.25]:
			Settings.S.uiScale = k; get_window().size = VS
			g.net_ui.open_ = true; await frames(4); g.msgs.clear()
			await look("character_%d_%d" % [VS.x, k * 100], hud)
			check(hud.mini_end > 0.0 and not _panel_rect(hud).grow(UIKit.n("pad", "frame_out", 8)).intersects(Rect2(hud.size.x - 214.0, 10.0, 204.0, 204.0)), "... beside the minimap, not over it")
			check(not g.story.box.has_area(), "... and the quest list is away while it is up")
			g.net_ui.open_ = false
	hud.draw.disconnect(watch)
	var esc := InputEventKey.new(); esc.physical_keycode = KEY_ESCAPE; esc.pressed = true; g._unhandled_input(esc)
	check(not g.show_char and not g.settings_ui.busy(), "Esc closes it, like every other page")
	g.show_char = false; Settings.S.uiScale = scale0; get_window().size = Vector2i(1280, 800); await frames(3)


## every drawn menu
func menus() -> void:
	g.lounge.open(); await look("creator" + tag, g.lounge)
	var she: Array = UIKit._seen[g.lounge.get_instance_id()].filter(func(e): return str(e.s).begins_with("Lefisha: "))
	check(she.size() == 1 and she[0].r.position.y > 40.0 + g.lounge._panel_h() + 2.0 * UIKit.n("pad", "frame_out", 8) and she[0].r.end.y < g.lounge.size.y - 8.0, "Lefisha speaks below the panels, clear of their frame, on the screen (%s)" % str(she.map(func(e): return e.r)))
	var low := 0.0
	for b in g.lounge.buttons: low = maxf(low, b.rect.end.y)
	check(low * g.lounge.scale.y < get_viewport().get_visible_rect().size.y, "the creator's last button is on the screen (%d)%s" % [int(low * g.lounge.scale.y), tag])
	g.lounge.close(false)
	var S = g.stations
	for m in ["shop", "enchant", "gamble", "grace", "bank", "trophies", "stairs", "wands", "wsmith", "armorer", "move", "stable", "people", "church", "housing", "discover", "skills", "powers", "cart", "rxask", "dreamask"]:
		S.open(m)
		await look("stations_" + m + tag, S)
		if m == "shop":
			for t in ["sell", "reforge"]:
				S.tab = t; await look("stations_shop_" + t + tag, S)
		if m == "powers":
			for t in g.powers.ui.TABS: S.act("potab", t); await look("stations_powers_" + t + tag, S)
		S.close()
	# the restoring and trading windows (they need a place) and the inn
	for id in Structs.by:
		var pl: Dictionary = Structs.by[id]
		if S.rx_place == "" and not g.exped.restore_def(pl).is_empty(): S.rx_place = id
	if S.rx_place != "":
		for m in ["rxrest", "rxtrade"]:
			S.open(m); await look("stations_" + m + tag, S); S.close()
	S.tshop = {}
	S.open("inn"); await look("stations_inn" + tag, S); S.close()
	# a road town's shop and the Gilded Lemon: windows as big as what they show (they were the whole screen)
	for sk in ["alch", "arms", "trink"]:
		S.tshop = {"sk": sk, "bk": "plains", "k": str(Realms.K.keys()[0]), "id": "uifit_" + sk, "name": "The %s of Millbrook" % sk.capitalize()}
		S.open("tshop"); await look("stations_tshop_" + sk + tag, S)
		var Rt := _panel_rect(S)
		check(Rt.size.x <= 800.0 and Rt.size.y < S.size.y - 60.0, "a road town's shop is a window round its wares (%s)%s" % [str(Rt.size), tag])
		S.close()
	S.tshop = {}
	for id in ["millbrook", "tollman", "fernwick", "icemere"]: g.lemon.S().m[id] = {"st": "on", "have": 0, "step": 0, "day": 0}
	for lm in [["lemon", "lemon"], ["lemon_rum", "rum"], ["lemon_info", "info"], ["lemon_info", "miss"]]:
		S.open(lm[0]); await frames(1); g.lemon.tab = lm[1]
		await look("stations_lemon_" + lm[1] + tag, S)
		if lm[1] == "miss": check(S.buttons.filter(func(b): return b.act == "lmturn").size() == 4, "the missions page shows all four, their stories wrapped, not cut%s" % tag)
		S.close()
	g.lemon.S().m = {}
	# the Chronicle (L): its tabs, then the chapter's title under them; the Storylines page with a rumour
	for bk in ["forge", "mine"]:
		g.vast.bk = bk; S.open("vbook"); await look("stations_chronicle_" + bk + tag, S); S.close()
	g.story.S().s["ruler"] = {"st": 1, "i": 0, "q": 0}; g.story.sel = "ruler"
	S.open("storylines"); await look("stations_storylines_rumour" + tag, S); S.close()
	g.story.S().s.erase("ruler")
	# the small windows fit what they show
	S.open("dreamask"); await frames(4)
	var R := _panel_rect(S)
	check(R.size.y < S.size.y - 100.0 and R.size.x <= 800.0, "the dream question is a small window, not the whole screen (%s)%s" % [str(R.size), tag])
	S.close()
	for t in ["guild", "journal", "ach", "beasts", "gates"]:
		g.book.open(t); g.book.tab = t
		await look("book_" + t + tag, g.book)
		g.book.close()
	g.forge_ui.open("")
	for pg in ["forge", "repair", "journal", "specs"]:
		g.forge_ui.page = pg
		await look("forge_" + pg + tag, g.forge_ui)
	g.forge_ui.close()
	for cm in ["craft", "trade", "guide"]:
		g.craft.open(cm)
		await look("craft_" + cm + tag, g.craft)
		g.craft.close()
	# the inventory and the vault with an item's details up (deaf to the real pointer, which would take the hover off)
	g.inv.open(); g.inv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.inv.hover = {"src": "hot", "i": 0} if g.player.bag.is_empty() else {"src": "bag", "i": 0}
	await look("inventory" + tag, g.inv)
	g.inv_vault = true
	if not g.vault.is_empty(): g.inv.hover = {"src": "vault", "i": 0}
	await look("vault" + tag, g.inv)
	g.inv.close()
	g.best_floor = maxi(g.best_floor, 23)
	g.elev_ui.open()
	await look("elevator" + tag, g.elev_ui)
	g.elev_ui.close()
	if not Realms.K.is_empty():
		g.realm_ui.open(str(Realms.K.keys()[0]))
		await look("realm" + tag, g.realm_ui)
		g.realm_ui.visible = false; g.realm_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	await more_menus()


## what `Blades._remember` asks of a foe
class Foe:
	var minion := true
	var m := {"name": "Giant Rat"}


## the moment you gain a level, at every window with the menus at their smallest and largest: all the HUD then shows (the level line,
## the message, the tip, the EXP that floats up, and what a tradition, a pet and a blade say when they gain one), then the pages
## it sends you to. The HUD has no panel of its own: its frame is the screen.
func level_ups(who: String) -> void:
	var K := Skills.sk(g); var hud = g.hud; var id: int = hud.get_instance_id(); var S = g.stations; var sp = g.spec
	var watch := func() -> void: UIKit._seen[id] = []; UIKit._clip[id] = Rect2(Vector2.ZERO, hud.size)
	hud.draw.connect(watch)
	if who == "old": K.L = 998; K.pts = 1996
	var L0 := int(K.L); var way: String = Spec.KS[0]   # the tradition with the longest name
	for k in Spec.KS:
		if str(Spec.D.RSPEC[k].xpn).length() > str(Spec.D.RSPEC[way].xpn).length(): way = k
	sp.S().d[way] = 1
	var w: Dictionary = g.blades.make("l3")
	for VS in [Vector2i(1024, 640), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		for size_k in [0.6, 1.25]:
			get_window().size = VS; Settings.S.uiScale = size_k
			g.net_ui.open_ = true   # with no pointer to catch, the HUD's "Click to play" would lie over it all
			await frames(3)
			var nm := "_%s_%dx%d_%d%%" % [who, VS.x, VS.y, roundi(size_k * 100.0)]
			# letters are drawn in whole pixels: boxes sized for anything else are too short for them on a bigger screen
			var k2: float = hud.get_viewport().get_final_transform().get_scale().x; var off := 0.0; var words := "Your companion reaches level 20 and has learned all that you can teach her."
			for z in range(10, 27):
				var f: Font = UIFont.title(UIFont.px(1, k2)) if z >= UIFont.TITLE_FROM else UIFont.body()
				off = maxf(off, absf(UIKit.measure(words, z) - f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, UIFont.px(z, k2)).x / k2))
			check(off < 0.5, "a line is measured as long as it comes out, whatever its size (%.1f off)%s" % [off, nm])
			g.msgs.clear(); g.xp_fl.clear(); K.L = L0; K.xp = 0
			Skills.give_xp(g, Skills.xp_need(L0) + 1.0)
			for i in 3:   # two foes at one blow, and another as that number floats off
				if i == 2: g.xp_fl[0].t = 0.8
				g.xp_up(12 if who == "new" else 61728394)
			w.ideal = 3; w.mem = {"k": 999, "t": [], "lv": 0, "b": 0, "f": 0}; g.blades._remember(w, Foe.new())
			g.prog.pet = {"kind": "wolf", "lvl": 19, "xp": 999}; g.pets.on_kill()
			sp.S().x[way] = {"xp": 0.0, "L": Spec.MAXL - 1}; sp.xp(way, 1.0e6)
			g.hints.cur = "level"; g.hints.t = 0.0
			for m in g.msgs: m.life = float(m.s) - 0.4   # all up at once, and not fading
			check(K.L == L0 + 1 and g.msgs.size() == 4 and g.xp_fl.size() == 1 and g.xp_fl[0].n == 3 * (12 if who == "new" else 61728394), "level %d, and the message, the vow, the pet's and the tradition's lines are up (%d), the EXP of three foes, one after another, in one number (%d)%s" % [K.L, g.msgs.size(), g.xp_fl.size(), nm])
			await look("level_hud" + nm, hud)
			g.net_ui.open_ = false; g.hints.cur = ""
			for m in ["grace", "skills", "move", "stable"]:
				S.open(m); await look("level_" + m + nm, S); S.close()
			g.blades.open_lore(w); await look("level_blade" + nm, S); S.close()
			g.inv.open(); g.inv.mouse_filter = Control.MOUSE_FILTER_IGNORE; await look("level_bag" + nm, g.inv); g.inv.close()
	hud.draw.disconnect(watch); UIKit._seen.erase(id); UIKit._clip.erase(id)
	g.msgs.clear(); g.xp_fl.clear(); Settings.S.uiScale = 1.0


## a character played for months: every number wide, every list long. Then every page has to fit all of it
func old_hand() -> void:
	var p = g.player; var K := Skills.sk(g)
	Chars.me().name = "Wilhelmina Marrowmount"   # as long as the creator lets a name be
	p.coins = 12345678; K.L = 148; K.pts = 214; g.prog.best = 100; g.prog.cleared = 100
	for k in Skills.RSK: K.a[k] = 60
	K.a.fth = 150; g.prog.lv.a.smith = 60; g.prog.forgeSpec = ["blade", "heavy"]
	g.sky.dayn = 4321
	p.bag.clear(); g.vault.clear()
	for i in p.BAGMAX: p.bag.append(DB.make_gem(mini(7, 3 + i % 7)) if i % 4 == 3 else DB.make_item(3 + i % 7, 100, ["atk", "arm", "trk"][i % 4]))
	for i in g.VAULTMAX: g.vault.append(DB.make_item(3 + i % 7, 100, ["atk", "arm", "trk"][i % 3]))
	for i in 9: p.hot[i] = DB.make_item(9, 100, "atk")
	for i in 7: p.bag[i * 4] = Wands.make_wand(i + 1, 100); p.bag[i * 4].sock.append(Wands.make_gem("twin", 7))
	for it in p.bag:   # three enchantments on every weapon
		if it.cat == "atk": it.ench = DB.FXK.slice(0, 3)
	p.bag[28] = g.blades.make("l3")
	p.sync_hands()
	for m in g.craft.MATS: g.craft.add_mat(m.id, 99)
	# the people you know, a wedding in sight, the Church, a pet, full stables, the biggest house
	var i := 0
	for d in People.FOLK:
		var M := Talk.rel(g, "folk:" + d.fid)
		M.n = 1234; M.a = 95.0 - i * 9.0; M.r = 88.0; M.d = 4300; M.lk = {"likes": 1, "food": 1, "dis": 1, "fear": 1, "dream": 1}; i += 1
	Talk.rel(g, "folk:" + People.FOLK[1].fid).st = "engaged"
	Talk.st(g).rings = 12; Talk.st(g).star = 3
	g.people.church().m = true; g.people.church().n = 1234
	g.prog.pet = {"kind": Pets.PETS.keys()[-1], "lvl": 19, "xp": 140}
	var C: Dictionary = g.mounts.rhc(); C.stab = {"horse": true, "beast": true}
	for k in ["horse", "beast"]:
		C[k].clear()
		var sp: Array = Mounts.SP.keys().filter(func(q): return (Mounts.SP[q].st == "horse") == (k == "horse"))
		for j in Mounts.CAP: C[k].append(Mounts.roll(sp[j % sp.size()])); C[k][-1].bond = 0.9
	C.act = C.horse[0].id
	var H := Aldmoor.rh(g); H.tier = 3; H.style = "stone"
	# quests, expeditions, writings, places, the gates you closed
	var G: Dictionary = g.quests.gd(); G.pts = 98765; G.done = 1234
	for j in 3: g.quests.board(true); g.quests.accept(5)
	for pl in Structs.list: g.structs.mark(pl.id).merge({"ex": true, "lore": true, "puz": true, "fl": 99, "t": 1.0}, true)
	for j in 4: g.exped.ql().append(g.exped.make(["explore", "lore"][j % 2], Structs.list[j * 7], "Ilsabet Marrow"))
	g.exped.ql()[1].s = "done"
	g.exped.offer = g.exped.make("explore", Structs.list[3], "Ilsabet Marrow")
	for j in 30: g.exped.write("The %dth Tablet of the Sunken Observatory" % j, "They set the stars down one at a time, and wrote where each had been, so that somebody could put them back.")
	for l in Lands.data().RLAND: g.prog.get_or_add("realmD", {})[l] = 88
	for l in Lands.SURFACE: g.prog.get_or_add("rxLand", {})[l] = 1
	for l in Lands.data().RLEG: g.prog.get_or_add("rflegBP", {})[l] = 1
	# the story: every storyline under way, the first one told; your ward; the Haven; the God Dragons' tasks; the lamp
	var ST: Dictionary = g.story.S(); var ids: Array = Story.D.ALL.keys()
	for id in ids: ST.s[id] = {"st": 2, "i": Story.D.ALL[id].st.size() - 1, "q": 1}
	ST.s[ids[0]] = {"st": 3, "i": 9, "q": 0, "end": Story.D.ALL[ids[0]].ends.keys()[0]}
	ST.titles = ["Warden of the Northern Marches", "Breaker of the Tenfold Pact", "Friend of the First Flight"]
	ST.fl.kd = 1
	var kd: Dictionary = g.story.kd(); kd.tre = 1234567.0; kd.adv = {Story.KADV[0][0]: 1}
	kd.ev = {"t": Story.KEV[0][0], "o": Story.KEV[0][1]}
	for e in Story.KEV:   # the matter with the most to say
		if UIKit.measure(e[0], 14) + 99.0 * (e[1] as Array).size() > UIKit.measure(kd.ev.t, 14) + 99.0 * (kd.ev.o as Array).size(): kd.ev = {"t": e[0], "o": e[1]}
	var V: Dictionary = g.div.S()
	for k in Divinity.gods(): V.free[k] = 1; V.ess[k] = 1
	V.merge({"risen": 1, "hav": 10, "hor": 1, "guard": 1, "heart": 1, "nullk": 1, "rel": 2, "shards": 987}, true)
	for id in Wyrm.RGOD: g.wyrm.G()[id].merge({"met": 1, "pact": 1, "q": 6}, true)
	# the war of the Yornlands: a task, everything still to be had from both crowns, the longest names and news
	var Y: Dictionary = g.yorn.war(); var N: Array = []
	for key in YornWar.D().news:
		for t in YornWar.D().news[key]: N.append([Y.n, str(t).format({"a": "Varrowmark", "r": "Varrowmark", "o": "Riftmouth Post", "b": "The Hollow Matriarch", "p": Talk.char_name(), "k": "Ancient ", "x": "arrows"})])
	N.sort_custom(func(a, b2): return a[1].length() > b2[1].length())
	Y.news = N.slice(0, 6); Y.n = int(Y.n) + 99 * int(YornWar.W().day); Y.st = {"varrowmark": 39, "saelith": -24}; Y.sworn = "varrowmark"; Y.gifts = {}
	Y.task = {"k": "beasts", "by": "varrowmark", "n": 15, "have": 14}; Y.b = {"id": "matriarch", "x": 0.0, "z": 0.0, "hx": 0.0, "hz": 0.0, "tx": 0.0, "tz": 0.0, "at": Y.n}
	# home: everything in the stash, a full chest, every gate of the last month
	var b: Dictionary = g.base.B()
	for m in Base.BMAT: b.s[m] = 9999
	b.c["1,1"] = []
	for j in 27: b.c["1,1"].append(DB.make_item(3 + j % 7, 100, "arm"))
	b.x.g = 9.0e6; b.x.b = 9.0e6
	g.lemon.S().bag = {}
	for q in g.lemon.D.potions: g.lemon.S().bag[q.id] = 99
	# on the move with all the gear there is; every tradition found; every chapter and giant's book open; every creature met
	if p.mv == null: p.mv = Move.new(g, p)
	var mv: Dictionary = p.mv.S()
	for id in Move.GEAR:
		if not id in mv.gear: mv.gear.append(id)
		mv.eq[Move.GEAR[id][0]] = id
	for k in Spec.KS: g.spec.S().d[k] = 1
	for c in Vast.D.RLORE: g.prog.get_or_add("rlore", {})[c.id] = 1
	for q in Vast.giants(): g.vast.st().found[q.id] = 1; g.vast.st().meet[q.id] = 9
	for m in DB.MONS: g.codex[int(m.no)] = 99
	# every power at its highest rank and every fusion found; the four with the longest names worn
	var W := Powers.IDS.duplicate(); W.sort_custom(func(a, b): return UIKit.measure(Powers.R[a].n, 14) > UIKit.measure(Powers.R[b].n, 14))
	for id in W: g.powers.S().own[id] = 5
	for f in Powers.FU: g.powers.S().fus[f] = 1
	g.powers.S().merge({"xp": 98765432, "eq": W.slice(0, 4)}, true); g.powers.touched()


## the pages with something picked or half done: an item at the merchant's, a pair in the breeding pen, each step at the forge
## and the crafting table, every tradition, storyline, chapter and creature
func picked_menus() -> void:
	var S = g.stations; var p = g.player
	var long := {}   # of each kind, the thing in your bag with the longest name
	for i in p.bag.size():
		var it: Dictionary = p.bag[i]; var k: String = "blade" if it.has("sb") else ("wand" if Wands.is_wand(it) else str(it.cat))
		if not long.has(k) or UIKit.measure(DB.full_name(it), 17) > UIKit.measure(DB.full_name(p.bag[long[k]]), 17): long[k] = i
	for k in long:
		for mt in [["shop", "sell"], ["shop", "reforge"], ["enchant", "buy"], ["gamble", "buy"]]:
			S.open(mt[0]); S.tab = mt[1]; S.sel = {"src": "bag", "i": long[k]}
			await look("picked_%s_%s_%s%s" % [mt[0], mt[1], k, tag], S); S.close()
		g.inv.open(); g.inv.mouse_filter = Control.MOUSE_FILTER_IGNORE; g.inv.hover = {"src": "bag", "i": long[k]}
		await look("picked_bag_%s%s" % [k, tag], g.inv); g.inv.close()
	# the breeding pen: a pair that suits, a pair that does not, the young one, its line
	var C: Dictionary = g.mounts.rhc()
	if not C.horse.is_empty():
		var a: Dictionary = C.horse[0]; var b = C.horse.filter(func(c): return c.id != a.id and c.sp == a.sp)[0]
		var bad = (C.horse + C.beast).filter(func(c): return Breed.compat(a, c) == 0)[0]
		S.open("stable"); S.tab = "pen"
		S.bsel = [a.id, b.id]; await look("pen_pair" + tag, S)
		S.bsel = [a.id, bad.id]; await look("pen_bad" + tag, S)
		S.bsel = [null, null]; S.born = {"id": b.id, "msg": "It has its mother's eyes and its father's temper, and a coat like neither."}; await look("pen_born" + tag, S)
		S.born = null; S.lin_id = b.id; S.tab = "lin"; await look("pen_line" + tag, S); S.close()
	# the forge, step by step: a blueprint of every kind, then one thing of each sort all the way
	var FU = g.forge_ui; FU.open(""); FU.page = "forge"
	var tys := {}
	for B in Forge.BP:
		if tys.has(B.ty): continue
		tys[B.ty] = true
		FU.F = Forge.new_state(); FU.F.merge({"ty": B.ty, "step": 2}, true); await look("forge_bp_%s%s" % [str(B.ty).validate_filename(), tag], FU)
	for ty in ["Greatsword", "Chestpiece", "Shield", "Staff"]:
		var B: Dictionary = Forge.BP.filter(func(q): return q.ty == ty)[0]
		FU.F = Forge.new_state(); FU.F.ty = ty; FU.F.bp = B.id
		for sl in Forge.slots(B):
			for id in p.mats:
				if g.craft.MATI.has(id) and Forge.prop(g, id).cat in sl[1]: FU.F.sel[sl[0]] = id
		for st in range(3, 11): FU.F.step = st; await look("forge_%s_%d%s" % [ty.to_lower(), st, tag], FU)
	FU.F = Forge.new_state(); FU.close()
	# the crafting table: each part from three materials, then the whole weapon
	g.craft.open("craft")
	for k in g.craft.PSTEPS:
		g.craft.C.step = k
		if k != "build":
			var ln := {}   # of each line one: three unlike materials offer the most to choose from
			for id in p.mats:
				if g.craft.MATI.has(id) and g.craft.MATI[id].role in g.craft.PARTK[k].role: ln[g.craft.MATI[id].line] = id
			g.craft.C.mats[k] = ln.values().slice(0, 3)
			await look("table_%s%s" % [k, tag], g.craft)
			for q in 7: g.craft.forge_part()
		await look("table_%s_made%s" % [k, tag], g.craft)
	g.craft.close()
	# every tradition with its wordiest skill picked, every storyline under way and told
	var known: Array = Spec.KS.filter(func(k): return g.spec.has_sp(k))
	for k in known:
		var sk: Array = g.spec.SK.values().filter(func(s): return s.sp == k)
		sk.sort_custom(func(a, b): return str(a.d).length() > str(b.d).length())
		g.spec.sel = k; g.spec.pick = sk[0].id; S.open("skills"); await look("skill_%s%s" % [k, tag], S); S.close()
	# every power and every fusion, shown large
	S.open("powers")
	for id in Powers.IDS:
		S.act("potab", Powers.R[id].g); S.act("popick", id); await look("power_%s%s" % [id, tag], S)
		if g.powers.rank(id) > 0 or not Powers.R[id].get("m", 0): continue
		var q: Dictionary = g.powers.ui._row(id)   # the same with its mission under way, and the story told
		q.merge({"started": true, "have": int(q.get("need", 0)) / 2, "story": g.powers.mis.D.missions[id].get("say", "") if g.powers.mis else "A long story. ".repeat(40)}, true)
		await look("mission_%s%s" % [id, tag], S)
	S.act("potab", "fusions")
	for f in Powers.FU: S.act("pofuse", f); await look("fusion_%s%s" % [f, tag], S)
	S.close()
	var ST: Dictionary = g.story.S().s
	for id in ST.keys():
		if not Story.D.ALL.has(id): continue
		var was: Dictionary = ST[id].duplicate(); g.story.sel = id
		S.open("storylines"); await look("story_%s%s" % [id, tag], S)
		ST[id] = {"st": 3, "i": 9, "q": 0, "end": Story.D.ALL[id].ends.keys()[-1]}; await look("story_%s_told%s" % [id, tag], S)
		ST[id] = was; S.close()
	# every chapter of the Chronicle, every page of the giants' books
	for q in ["forge", "chron"] + Vast.giants().map(func(G): return G.id):
		var n: int = Vast.D.RLORE.size() if q == "forge" else (Vast.D.GCHRON if q == "chron" else Vast.giant(q)).pages.size()
		for i in n: g.vast.bk = q; g.vast.bp = i; S.open("vbook"); await look("read_%s_%d%s" % [q, i, tag], S); S.close()
	g.vast.bk = "forge"; g.vast.bp = 0
	# the guild's board at the Guild Master's, and the creature with the most to tell
	g.book.open("guild", true); await look("board" + tag, g.book)
	var best := 0
	for i in DB.MONS.size():
		if str(DB.KIT.get(DB.MONS[i].body, "")).length() + str(DB.MONS[i].name).length() > str(DB.KIT.get(DB.MONS[best].body, "")).length() + str(DB.MONS[best].name).length(): best = i
	g.book.tab = "beasts"; g.book.bsel = best; await look("beast" + tag, g.book); g.book.bsel = -1; g.book.close()


## the pages that need something in hand: a tab, a gate, a coach post, a blade ...
func more_menus() -> void:
	var S = g.stations; var TR = g.transport; var Bs = g.base
	for mt in [["wands", ["gems", "anvil", "craft"]], ["wsmith", ["srep", "sfg"]], ["armorer", ["srep"]], ["stable", ["beast", "pen", "pets"]]]:
		for t in mt[1]:
			S.open(mt[0]); S.tab = t; await look("stations_%s_%s%s" % [mt[0], t, tag], S); S.close()
	for t in ["exp", "writ", "realm", "vast"]:
		S.jt = t; S.open("discover"); await look("stations_discover_" + t + tag, S); S.close()
	S.jt = "places"
	await yorn_pages()
	for pg in ["keys", "backups", "art"]:
		g.final.open(pg); await look("options_" + pg + tag, S); S.close()
	for i in 3:
		Bs.ui = "build"; Bs.bpage = i; S.open("base"); await look("build_%d%s" % [i, tag], S); S.close()
	Bs.bpage = 0
	for u in ["chest", "anvil", "garden"]:
		Bs.ui_k = "1,1"; Bs.ui = u; S.open("base"); await look("base_" + u + tag, S); S.close()
	for m in ["satan", "hire", "kingdom"]:
		S.open(m); await look("stations_" + m + tag, S); S.close()
	for t in ["statues", "cov", "haven", "harish", "council"]:
		g.div.tab = t; S.open("dvaltar"); await look("altar_" + t + tag, S); S.close()
	g.king.open(); await look("lamp" + tag, S); S.close()
	for id in Wyrm.RGOD:
		g.wyrm.open_god(id); await look("dragon_" + id + tag, S); S.close()
	g.myth.set_creative(true); S.open("creative"); await look("creative" + tag, S); S.close(); g.myth.set_creative(false)
	# the bag with a two-handed weapon in hand
	var hot = g.player.hot[g.player.hsel]
	g.player.hot[g.player.hsel] = DB.make_weapon(DB.WEAPONS.filter(func(w): return w.get("two", false))[0], 1, 0); g.player.sync_hands()
	g.inv.open(); g.inv.mouse_filter = Control.MOUSE_FILTER_IGNORE; await look("bag_two_handed" + tag, g.inv); g.inv.close()
	g.player.hot[g.player.hsel] = hot; g.player.sync_hands()
	# every blade's story, the longest first to break
	g.blades.load_data()
	for id in g.blades.D:
		g.blades.open_lore(g.blades.make(id)); await look("blade_" + id + tag, S); S.close()
	# what a ruin's carving says, one of each kind of place
	var kinds := {}
	for id in Structs.by:
		if kinds.has(Structs.by[id].t): continue
		kinds[Structs.by[id].t] = true; S.rst_read = id; S.open("rstlore"); await look("carving_" + str(Structs.by[id].t) + tag, S); S.close()
	# travel: a coach post, a waystone, a landing, a lift, a halt of the Old Line
	var home = TR.post_by_id("aldmoor"); var T: Dictionary = TR.S()
	for P in TR._posts(): T.seen["post:" + P.id] = P.n
	TR.ui = {"kind": "post", "o": home}; S.open("trn"); await look("travel_post" + tag, S); S.close()
	TR.ui = {"kind": "portal", "o": TR.post_portal(home)}; S.open("trn"); await look("travel_waystone" + tag, S); S.close()
	T.seen["dock:98:98"] = "Farshore Landing"; T.seen["xdock:98:98"] = [6400, 6400, 6400.0, 6400.0]
	TR.ui = {"kind": "dock", "o": {"key": "dock:99:99", "n": "Testmere Landing", "x": 6300.0, "z": 6300.0, "wx": 6310.0, "wz": 6300.0}}
	S.open("trn"); await look("travel_landing" + tag, S); S.close()
	TR.ui = {"kind": "lift", "o": {"lift": {"st": [{"x": 6300.0, "z": 6300.0, "n": "Testfall Foot"}, {"x": 6330.0, "z": 6300.0, "n": "Testfall Head"}], "H": 7.8, "key": "lift:0:0"}, "li": 0}}
	S.open("trn"); await look("travel_lift" + tag, S); S.close()
	var rl = null
	for k in range(1, 24):
		if rl == null and TR.rail_at(k, k) != null and not TR.lines_of(TR.rail_at(k, k)).is_empty(): rl = TR.rail_at(k, k)
	var B = TR.build_site("rail", rl)
	TR.ui = {"kind": "rail", "o": B.rail}; S.open("trn"); await look("travel_halt" + tag, S); S.close(); B.node.queue_free(); TR._spots_drop(B)
	await picked_menus()
	# a gate of each theme
	for Th in g.gates.TH.themes:
		g.gates.use(g.gates.make_gate(6300.0, 6340.0, "S", str(Th.id), {"red": true, "double": true, "mismatch": true})); await look("gate_" + str(Th.id) + tag, S); S.close()


## the two rulers of the Yornlands (what they say, the button that asks once more, a task), and a box with a noble and a captain
func yorn_pages() -> void:
	var S = g.stations; var ct: YornCourt = g.yorn.court; var Y: Dictionary = g.yorn.war(); var was: String = Y.sworn; var job = Y.task; var P: Dictionary = YornCourt.C().people
	for k in YornWar.KS:
		var K := YornWar.kd(k); var longest: Array = (P[k].say + [P[k].swore, P[k].left, P[k].beasts, P[k].cocoon, P[k].drop]).map(func(t): return str(t).format({"n": 15, "o": "Riftmouth Post"}))
		longest.sort_custom(func(a, b): return a.length() > b.length())
		ct.open(k); ct.word = longest[0]; await look("ruler_" + k + tag, S)
		Y.sworn = YornWar.foe_of(k); S.act("yoswear", null); ct.word = longest[0]; await look("ruler_" + k + "_sure" + tag, S)
		S.act("yono", null); Y.sworn = was; Y.task = null; S.act("yotask", null); await look("ruler_" + k + "_task" + tag, S); S.close(); Y.task = job
		for q in [[K.nobles[0].n, "noble", P[K.nobles[0].id]], [K.captains[0][0], "captain", YornCourt.C().captains[k]]]:
			var who := {"n": q[0], "k": k, "id": "kord", "role": q[1], "W": q[2]}
			ct.box(who); await look("%s_%s%s" % [q[1], k, tag], S); ct.box(who, true); await look("%s_%s_news%s" % [q[1], k, tag], S); S.close()
	g.story.dlg = {}


## draw a menu a few frames, then check its text and buttons
func look(nm: String, ci: CanvasItem) -> void:
	UIKit.spills.clear(); UIKit.fits.clear()
	ci.queue_redraw(); await frames(3)
	UIKit.spills.clear(); UIKit.fits.clear(); UIKit.clashes.clear()   # the last frame only (fitted windows settle in a frame)
	ci.queue_redraw(); await frames(1)
	var sc := float(UIKit._want.get(ci.get_instance_id(), 1.0))
	if sc < 0.999: print("  %s is drawn at %d%% to fit its panel" % [nm, roundi(sc * 100.0)])
	var sp: Array = UIKit.spills.duplicate()
	var names := ", ".join(sp.slice(0, 4).map(func(e): return ("'%s' (below the bottom: %d > %d)" % [str(e.s).left(40), int(e.y), int(e.bottom)]) if e.has("bottom") else ("'%s' (%d > %d)" % [str(e.s).left(40), int(e.x), int(e.edge)])))
	check(sp.is_empty(), "%s: no text runs past its panel%s" % [nm, "" if sp.is_empty() else ": " + names])
	var cl: Array = UIKit.clashes.duplicate()
	check(cl.is_empty(), "%s: nothing lies on anything else%s" % [nm, "" if cl.is_empty() else " (%d): %s" % [cl.size(), str(cl.slice(0, 5))]])
	var bad: Array = []
	var mn := int(UIKit.n("font", "button_min", 11))
	for f in UIKit.fits:
		if f.w > (f.r as Rect2).size.x - 2.0 or int(f.size) < mn or str(f.s).ends_with(" (cut)"): bad.append(f.s)
	check(bad.is_empty(), "%s: every button label fits its button (%d buttons)%s" % [nm, UIKit.fits.size(), "" if bad.is_empty() else ": " + str(bad.slice(0, 4))])
	if shoot: await _shot(nm)


func _panel_rect(S) -> Rect2:
	return UIKit._clip.get(S.get_instance_id(), Rect2()).grow(UIKit.n("pad", "edge", 6))


func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nm + ".png"))
	print("shot " + nm)
