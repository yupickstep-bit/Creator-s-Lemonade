extends Node
## Hints for new players (scripts/hints.gd, data/hints.json): every tip has words and fits, keys follow your bindings,
## each comes up when its thing does (talk, shop, bag, map, a foe, a blow, a level, skills, lemonade, a mount, a gate,
## swimming), shows once, waits while a menu is open, saves per character (prog.hints), an older seasoned character
## starts with them all seen, and the setting turns them off. Also the menus' defaults: the deep-blue theme is off,
## an old settings file's untouched "on" moves to off once, a choice made since is kept.
## Run: -- --hintstest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## run the tips' clock until `id` is on screen (or give up)
func shows(H: Hints, id: String) -> bool:
	for i in 400:
		H._process(0.1)
		if H.cur == id: return true
	return false


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	# ---- settings: the menus' look and the hints switch
	check(Settings.DEFAULTS.blueTheme == false and Settings.DEFAULTS.hints == true, "defaults: deep-blue theme off (warm wood and gold), hints on")
	check(Settings.CHECKS.any(func(c): return c[0] == "hints") and Settings.CHECKS.any(func(c): return c[0] == "blueTheme"), "both are in the settings page")
	var keep := FileAccess.get_file_as_string(Settings.PATH) if FileAccess.file_exists(Settings.PATH) else ""
	var f := FileAccess.open(Settings.PATH, FileAccess.WRITE); f.store_string(JSON.stringify({"blueTheme": true, "music": 0.5})); f.close()
	Settings.load_all()
	check(Settings.val("blueTheme") == false and is_equal_approx(float(Settings.val("music")), 0.5), "an older settings file: its untouched deep-blue default moves to off, other choices stay")
	Settings.S.blueTheme = true; Settings.save_all(); Settings.load_all()
	check(Settings.val("blueTheme") == true, "turning it back on is kept through a reload")
	Settings.S.blueTheme = false; Settings.save_all(); Settings.load_all()
	check(Settings.val("blueTheme") == false, "and off again")
	if keep != "":
		f = FileAccess.open(Settings.PATH, FileAccess.WRITE); f.store_string(keep); f.close()
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	Settings.load_all(); Settings.S.hints = true
	# ---- the data
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var H: Hints = g.hints
	check(H != null and H.g == g, "the hints run in the game")
	var L: Dictionary = H.D.get("list", {})
	var want_ids := ["attack", "dodge", "bag", "level", "shop", "talk", "map", "ride", "skills", "lemon", "gate", "swim"]
	check(want_ids.all(func(k): return L.has(k)), "a tip for each: attack, block/dodge, bag, level up, shops, talking, map, riding, skills, lemonade, gates, swimming")
	var ok_text := true; var ok_fit := true
	for k in L:
		var s := H.text(k)
		if s == "" or s.contains("{") or s.contains("}"): ok_text = false; print("  bad text ", k, ": ", s)
		if UIKit.measure("Tip: " + s, 17) > 760.0 * 2.0: ok_fit = false; print("  too long ", k)
	check(ok_text, "every tip has words, with every {key:...} filled in")
	check(ok_fit, "every tip is short: at most two lines on the HUD")
	check(H.text("skills").contains("F9") and H.text("skills").contains("F5") and H.text("skills").contains("F8"), "the skills tip names F9 and F5 to F8")
	check(H.text("lemon").contains("R"), "the lemonade tip names R")
	g.final.bind("talk", KEY_Y)
	check(H.text("talk").begins_with("Press Y"), "a rebound key shows in the tip")
	g.final.reset_keys()
	# every key a tip names, as it is, moved to another key, and taken by another action (they change places): never a blank
	# ("Hold  move the mouse", owner, 23 Dec 2026)
	var F: Final = g.final
	var blank := RegEx.create_from_string("  |\\(\\)| [.,:]|[{}]|^ | $")
	var bad: Array = []; var n := 0
	for k in L:
		for part in str(L[k].t).split("{key:").slice(1):
			var id := part.get_slice("}", 0); n += 1
			if blank.search(H.text(k)) != null or H.text(k).contains("(no key)"): bad.append("as it is: " + H.text(k))
			if F.default_of(id) == 0: continue   # a name for several keys at once (Final.NAMES)
			F.bind(id, KEY_F11)
			if blank.search(H.text(k)) != null or not H.text(k).contains("F11"): bad.append("%s on F11: %s" % [id, H.text(k)])
			var by := "net" if id != "net" else "chat"
			F.reset_keys(); F.bind(by, F.default_of(id))
			if blank.search(H.text(k)) != null or not H.text(k).contains(OS.get_keycode_string(F.default_of(by) as Key)): bad.append("%s taken: %s" % [id, H.text(k)])
			F.reset_keys()
	for s in Final.TIPS:
		if blank.search(Final.keys(s)) != null or Final.keys(s).contains("(no key)"): bad.append("loading: " + Final.keys(s))
	check(n > 10 and bad.is_empty(), "the %d keys the tips name are always named: as they are, on another key, taken by another action %s" % [n, bad.slice(0, 5)])
	# ---- a new character: nothing seen
	check((H.S().seen as Dictionary).is_empty() and g.prog.get("hints") is Dictionary, "a new character has seen no tips (prog.hints)")
	# ---- the first one a new character sees, in the first minute and a half in the great hall, and it is true
	var p = g.player
	H.reset(); H.queue = []
	var first: Array = []
	for i in 900:
		H._process(0.1)
		if H.cur != "" and (first.is_empty() or first[-1] != H.cur): first.append(H.cur)
	print("  in the first 90 seconds: ", first.map(func(k): return H.text(k)))
	check(not first.is_empty() and first[0] in ["talk", "bag"], "a new character's first tip is about talking, or the bag (%s)" % [first])
	(H.S().seen as Dictionary).clear(); H.cur = ""
	# ---- each comes up when its thing does
	H.reset(); H.queue = []
	H.want("talk")
	check(H.queue == ["talk"], "talking queues its tip")
	check(shows(H, "talk"), "and it shows")
	check(H.seen("talk"), "shown means seen")
	H.cur = ""; H.want("talk")
	check(H.queue.is_empty(), "a tip never comes twice")
	# while a menu is open it waits
	H.want("ride")
	g.inv.open()
	for i in 30: H._process(0.1)
	check(H.cur != "ride" and H.queue.has("ride"), "a tip waits while a menu is open")
	g.inv.close()
	check(shows(H, "ride"), "and shows once it closes")
	var V0 := Vector2(1280, 800); var up: bool = H.plate_rect(V0).has_area(); g.stations.open("guild")
	check(up and not H.plate_rect(V0).has_area(), "a tip that is up doesn't stand half behind a page you open")
	g.stations.close()
	var left := H.t; g.death_t = 3.0; H._process(0.1)
	check(H.t == left and H.plate_rect(Vector2(1280, 800)).size == Vector2.ZERO, "none stands on the card that says you died")
	g.death_t = 0.0; H.want("swim"); g.dying = 0.5; H._process(0.1)
	check(H.cur == "" and H.queue.is_empty(), "when you go down, what waited is forgotten: it was about that place")
	g.dying = -1.0
	# you opened the page by yourself: the tip about it has nothing left to tell you, whether it waits, shows or has yet to come
	for q in [["bag", func(): g.inv.open()], ["shop", func(): g.stations.open("shop")], ["level", func(): g.stations.open("grace")], ["skills", func(): g.stations.open("skills")]]:
		for how in ["waits", "is up", "has yet to come"]:
			(H.S().seen as Dictionary).erase(q[0]); H.cur = ""; H.queue = []
			if how == "waits": H.want(q[0])
			elif how == "is up": H.cur = q[0]; H.t = 0.0
			q[1].call(); await frames(2); g.inv.close(); g.stations.close()
			H.want(q[0])
			if H.cur == q[0] or H.queue.has(q[0]): bad.append("%s, when it %s" % [q[0], how])
	check(bad.is_empty(), "no tip about the bag, a shop, your level or your skills once you have had that page open %s" % str(bad))
	for id in ["ride", "bag", "shop", "level", "skills"]: (H.S().seen as Dictionary).erase(id)
	H.cur = ""; H.queue = []
	# building, the piece in your hands is named where a tip stands: it moves up
	var y0 := H.top_y(g.hud.size); g.base.on = true; check(H.top_y(g.hud.size) < y0 - 60.0, "a tip stands above the plate that names what you build"); g.base.on = false
	# in the wild: the map, a foe, a blow, swimming
	g.enter_wild()
	await frames(4)
	H.cur = ""; H.queue = []
	H.look()
	check(not H.queue.has("map"), "just outside the West Gate (the Outer Ward) it does not say you are in the wild yet")
	p.x = Wild.KX - 60.0; p.z = Wild.KZ + 90.0
	H.cur = ""; H.queue = []
	H.look()
	check(H.queue.has("map") or H.seen("map"), "the wild brings the map tip")
	var m: Dictionary = DB.MONS.filter(func(x): return x.body == "rat" and x.el == "")[0]
	var e: Enemy = g.spawn(m, p.x + 5.0, p.z)
	H.look()
	check(H.queue.has("attack"), "a foe close by brings the attack tip")
	p.hurt = 0.5
	H.look()
	check(H.queue.has("dodge"), "a blow taken brings the roll / dodge tip")
	p.hurt = 0.0
	g.enemies.erase(e); e.queue_free()
	p.swim = true; H.look(); p.swim = false
	check(H.queue.has("swim"), "swimming brings its tip")
	var O: Array = H.D.order
	var sorted := true
	for i in range(1, H.queue.size()): sorted = sorted and O.find(H.queue[i - 1]) <= O.find(H.queue[i])
	check(sorted, "several at once queue in the data's order")
	# levels, skills, lemonade, mounts, gates
	Skills.sk(g).L = 2
	H.look()
	check(H.queue.has("level") and H.queue.has("skills"), "a level up brings the level and skills tips")
	g.lemon.S().bag["sunburst"] = 1
	H.look()
	check(H.queue.has("lemon"), "lemonade in the satchel brings the R tip")
	g.lemon.S().bag.erase("sunburst")
	H.want("ride"); H.want("gate"); H.want("shop")
	check(H.queue.has("ride") and H.queue.has("gate") and H.queue.has("shop"), "mounts, gates and shops queue theirs")
	var n0: int = H.queue.size()
	var shown: Array = []
	for i in 2000:
		H._process(0.1)
		if H.cur != "" and not shown.has(H.cur): shown.append(H.cur)
		if H.queue.is_empty() and H.cur == "": break
	check(shown.size() >= n0, "they show one at a time, every one (%d)" % shown.size())
	# the HUD draws one
	H.cur = ""; H.queue = []; (H.S().seen as Dictionary).erase("gate"); H.want("gate"); H.gap = 0.0
	H._process(0.1); H._process(1.0)
	g.hud.queue_redraw()
	await frames(2)
	check(H.cur == "gate", "the HUD has a tip to draw")
	# ---- saved with the character
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("hints", {}).get("seen", {}).has("talk") and prg.hints.seen.has("gate"), "what was shown is saved (prog.hints)")
	# ---- the setting turns them off
	Settings.S.hints = false
	H.cur = "gate"; H._process(0.1)
	(H.S().seen as Dictionary).erase("swim"); H.want("swim")
	check(H.cur == "" and H.queue.is_empty(), "the setting turns them off (and clears the one showing)")
	Settings.S.hints = true
	# ---- older saves
	g.prog.erase("hints")
	Skills.sk(g).L = 6
	check((H.S().seen as Dictionary).size() == L.size() - 1 and not H.seen("powers"), "an older seasoned character starts with every tip seen but the powers' (new to everybody)")
	g.prog.erase("hints")
	Skills.sk(g).L = 1
	check((H.S().seen as Dictionary).is_empty(), "an older beginner gets them")
	Saves.delete_slot(5)
	print("HINTSTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
