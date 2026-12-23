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
	g.msgs.clear()
	for i in 6: g.say("Line %d of a crowd of messages." % i)
	g.say("Line 0 of a crowd of messages.")
	g.say("Journal: Lands — The Grassy Plains", Color("#e8d8a0"), true)
	g.say("New creature: Giant Rat (#3)")
	var up := func(): return g.msgs.filter(func(m): return not m.get("feed", false) and float(m.life) <= float(m.get("s", 5.0)))
	check(up.call().size() == 3 and g.msgs.filter(func(m): return not m.get("feed", false)).size() == 6, "six lines at once: three stand, three wait their turn, and the repeat was dropped (%d up)" % up.call().size())
	check(g.msgs.filter(func(m): return m.get("feed", false)).size() == 2, "a journal notice and a new creature go to the side feed, not the middle")
	var most := 0; var last_up := false
	for k in 160:   # the game's clock on them (Game._process: life -= dt)
		for m in g.msgs: m.life -= 0.1
		g.msgs = g.msgs.filter(func(m): return m.life > 0.0)
		most = maxi(most, up.call().size())
		if up.call().any(func(m): return str(m.t).begins_with("Line 5")): last_up = true
	check(most <= 3 and last_up and g.msgs.is_empty(), "never more than three at a time, and the last waiting line still has its turn")
	# keep clear of the quest tracker and the minimap
	var tb := Rect2(Vh.x - 376.0, 188.0, 360.0, 300.0)
	g.story.box = tb
	var mb: Vector2 = g.hud.msg_box(Vh)
	check(mb.x + mb.y / 2.0 + UIKit.n("pad", "plate_x", 14) <= tb.position.x and mb.x - mb.y / 2.0 >= 0.0, "the middle lines stay left of the quest tracker (%d..%d, tracker from %d)" % [int(mb.x - mb.y / 2.0), int(mb.x + mb.y / 2.0), int(tb.position.x)])
	g.story.box = Rect2()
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


## every drawn menu
func menus() -> void:
	g.lounge.open(); await look("creator" + tag, g.lounge)
	var low := 0.0
	for b in g.lounge.buttons: low = maxf(low, b.rect.end.y)
	check(low * g.lounge.scale.y < get_viewport().get_visible_rect().size.y, "the creator's last button is on the screen (%d)%s" % [int(low * g.lounge.scale.y), tag])
	g.lounge.close(false)
	var S = g.stations
	for m in ["shop", "enchant", "gamble", "grace", "bank", "trophies", "stairs", "wands", "wsmith", "armorer", "move", "stable", "people", "church", "housing", "discover", "skills", "cart", "rxask", "dreamask"]:
		S.open(m)
		await look("stations_" + m + tag, S)
		if m == "shop":
			for t in ["sell", "reforge"]:
				S.tab = t; await look("stations_shop_" + t + tag, S)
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
	# the inventory with a long item under the pointer
	g.inv.open()
	if not g.player.bag.is_empty(): g.inv.hover = {"src": "bag", "i": 0}
	await look("inventory" + tag, g.inv)
	g.inv_vault = true; g.inv.hover = null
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
	check(cl.is_empty(), "%s: no heading sits on other text or a button%s" % [nm, "" if cl.is_empty() else ": " + str(cl.slice(0, 3))])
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
