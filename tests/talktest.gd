extends Node
## talking to anyone: personalities, reading what you type, replies in their own style, memory of you,
## rudeness and apologies, topics and true facts, rumours, favours and gifts, the chat window, and first-time
## introductions. And the words themselves (owner's list, 23 Dec 2026): no text names a thing that was taken out of the
## game, what the words say about where things are is so on the map, and a new character who does what the first
## words say gets there on foot. Run: -- --talktest

## what is not in this game (any more), and the files where it may be named: only a tale there, or an old save's words
const GONE := {"Armor Sack": ["saves.gd"], "Site of Grace": [], "Sites of Grace": [], "fountain": [], "fuse weapons": [], "Sockets": [], "dungeon portals by": [], "Hallowed Lands": [], "Frostlands": [],
	"Brother Anselm": [], "Martha": [], "Old Tomas": [], "Oakmere": [], "Briarholt": [], "Rimeford": [], "Ashpit": [], "Dawnmere": [], "Saltwind": [],
	"hundred floors": ["chronicle.json"], "hundredth floor": ["chronicle.json"], "hundred and one floors": [],   # the story ends on floor 20; the deed of clearing floor 100 stays
	"Wizard Tower": [], "Dungeon Gate": ["vast.json"],
	"Shattered Plains": ["saves.gd"], "Voidbringer": ["saves.gd"], "void-thing": [], "Highprince": [], "highprince": [], "Heartgem": [], "heartgem": [], "Gemheart": [], "gemheart": [], "Desolation": [],
	"Stormwarden": ["saves.gd"], "Lightweave": [], "ten heartbeats": [], "Ashborn": [], "Balrog": ["saves.gd"], "Shattered Ideal": ["saves.gd"], "Lirael": ["saves.gd"], "Iron Throne": ["saves.gd"], "Ten Crowns": []}
const ART := ["looks.json", "creatures.json", "items_catalog.json", "weapon_parts.json"]   # art catalogues: nobody reads their names
## a key that can be moved, called by the letter it starts on ("press G", "(U)", "V calls your mount"). A text writes {key:<name>}
const LETTER := "\\b(?:[Pp]ress|[Hh]old|[Tt]ap) (?:[B-HJ-PR-Z]|F[5-9]|F10|Ctrl|Space)\\b(?!')|(?<![\\w{'’.:/+-])(?:[B-HJ-PR-Z]|F[5-9]|F10|Ctrl) (?:to|at|by|opens|closes|shows|hides|calls|talks|drinks|drops|rows|works)\\b|\\((?:[^()]*[ ,:])?(?:[B-HJ-PR-Z]|F[5-9]|F10|F%d|Ctrl)\\)"
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## every sentence the game can show: the strings with a space in them, of the data files and the scripts (no comments)
func sentences() -> Dictionary:
	var rx := RegEx.create_from_string("\"([^\"\\\\]*(?:\\\\.[^\"\\\\]*)*)\"|'(?:[^'\\\\]|\\\\.)*'|#.*")
	var out := {}
	var dirs: Array = ["res://data", "res://scripts"]
	for d in DirAccess.get_directories_at("res://scripts"): dirs.append("res://scripts/" + d)
	for d: String in dirs:
		for f in DirAccess.get_files_at(d):
			if not f.get_extension() in ["json", "gd"] or f in ART: continue
			var L: Array = []
			for m in rx.search_all(FileAccess.get_file_as_string(d + "/" + f)):
				if " " in m.get_string(1): L.append(m.get_string(1))
			out[f] = out.get(f, []) + L   # scripts/people.gd and scripts/people/people.gd share a name
	return out


func spot(key: String) -> Vector2:
	for s in g.town.stations: if s.key == key: return Vector2(s.x, s.z)
	return Vector2.INF


## the middle of a land, from the world plan
func land(id: String) -> Vector2:
	var s := Vector2.ZERO; var n := 0
	for x in range(100, 8500, 200):
		for z in range(100, 8500, 200):
			if Wild.land_at(x, z) == id: s += Vector2(x, z); n += 1
	return s / maxi(n, 1)


## which way b lies from a, and the land you come to walking that way out of the middle of a land
func way(a: Vector2, b: Vector2) -> String: return Transport.dir_name(b.x - a.x, b.y - a.y)
func beyond(id: String, d: Vector2) -> String:
	var q := land(id)
	while Wild.land_at(q.x, q.y) == id: q += d * 50.0
	return Wild.land_at(q.x, q.y)


func at(place: String) -> Vector2:
	var P: Dictionary = g.lemon.place(place)
	return Vector2(P.x, P.z) if not P.is_empty() else Vector2.INF


func words() -> void:
	var T := sentences()
	for w: String in GONE:
		var bad: Array = []
		for f in T: if not f in GONE[w]: bad.append_array(T[f].filter(func(s): return w in s).map(func(s): return "%s: %s" % [f, s.left(90)]))
		if w in Talk.PLACES: bad.append("talk.gd PLACES")
		check(bad.is_empty(), "no text names \"%s\" %s" % [w, "" if bad.is_empty() else str(bad)])
	var kx := RegEx.create_from_string(LETTER); var named: Array = []
	for f in T: named.append_array(T[f].filter(func(s): return kx.search(s) != null and not ("stick" in s or s.begins_with("A picks up") or s.begins_with("shader_type"))).map(func(s): return "%s: %s" % [f, s.left(90)]))   # (two are the controller's, one is a drawing program)
	check(kx.search("Call it (V)") != null and kx.search("press G to sit") != null and named.is_empty(), "no text calls a key you can move by its first letter %s" % ["" if named.is_empty() else str(named)])
	# where the words say things are: [the words as they stand in the game, whether it is so]
	Realms.ensure(); Wyrm.ensure()
	# a name of one word is no sentence: whatever the game calls something today, a save's old names are not in it
	var names: Array = g.craft.MATS.map(func(m): return m.n) + Realms.camps.map(func(c): return c.name) + g.shattered.VOID.values().map(func(m): return m.name) + Wild.WNAME.values() + Blades.LIST.map(func(d): return d.name) + DB.WEAPONS.map(func(w): return w.name)
	var stale: Array = names.filter(func(n): return Saves.fix_words(n) != n)
	check(stale.is_empty(), "no material, camp, monster, land or weapon wears a name that is gone %s" % str(stale))
	var home := Vector2(Wild.KX + 40, Wild.KZ + 40)
	var on := func(key: String, side: String) -> bool: var q := spot(key); return AldmoorMap.district(q.x, q.y) == "the Plaza" and side in way(Vector2(40.5, 39.5), q)
	var ward := func(q: Vector2) -> String: return AldmoorMap.district(q.x, q.y)
	var ch: Array = AldmoorMap.HOMES.chapel.r; var en: Array = AldmoorMap.SHOPS.enchant.r; var tv: Array = AldmoorMap.HOMES.tavern.r
	var poi := func(k: String) -> Vector2: var o: Dictionary = Wyrm.pois.filter(func(q): return q.k == k)[0]; return Vector2(o.x, o.z)
	var col: Dictionary = Structs.list.filter(func(q): return "Broken Colossus" in q.name)[0]
	var hill := Vector2(Vast.GSITE.face.x, Vast.GSITE.face.z)
	var nests: Array = Wyrm.pois.filter(func(q): return q.k == "gnest"); nests.sort_custom(func(a, b): return a.x < b.x)
	var all := ""
	for f in T: all += "\n".join(T[f]) + "\n"
	for S: Array in [
		["The Stair-Keep on the south side of the plaza has the stairs down", on.call("stairs", "south")],
		["King Aldric holds court on his dais in the plaza, before the castle wall", ward.call(spot("king")) == "the Plaza" and absf(spot("king").x - AldmoorMap.CURTAIN_X) < 7.0],
		["There is a shrine to Lefisha in the plaza now", ward.call(spot("shrine")) == "the Plaza"],
		["eleven marks cut into the stones of the plaza, beside Lefisha's shrine", ward.call(spot("dv:marks")) == "the Plaza" and spot("dv:marks").distance_to(spot("shrine")) < 4.0],
		["at the Crafting Table in the plaza", ward.call(spot("craft")) == "the Plaza"],
		["The chapel is north of the plaza, just behind the Enchanter's house", ch[1] + ch[3] <= en[1] and en[1] - ch[1] - ch[3] < 4 and ch[0] < en[0] + en[2] and en[0] < ch[0] + ch[2]],
		["The tavern is in the south-west corner of town", tv[0] < 20 and tv[1] > 50],
		["at his shop on the north side of the plaza", on.call("shop", "north")], ["at her house on the north side of the plaza", on.call("enchant", "north")],
		["Orsolya's Wand Shop is on the road in from the West Gate", ward.call(spot("wshop")) == "the Gate Ward" and absf(spot("wshop").y - AldmoorMap.SPOT.gate.y) < 9.0],
		["in Aldmoor's Market Row and in each kingdom", ward.call(spot("guild")) == "Market Row"],
		["sent Holt south-west with two hundred of us", way(home, land("ashen")) == "south-west"],
		["the ground moved in the south-west. Three towns stood there", way(home, land("ashen")) == "south-west"],
		["The Drowned Kingdom, far to the south, past Ashenfall", beyond("ashen", Vector2.DOWN) == "drowned"],
		["East of the Celestial Heights the land goes dark and red", beyond("divine", Vector2.RIGHT) == "wyrm"],
		["They lie in one long line across the far north, Astraveth's in the west and Regnathar's in the east", nests[0].god == "space" and nests[-1].god == "ruler" and nests.all(func(q): return q.z < 900.0) and nests[-1].x - nests[0].x > 1200.0],
		["It lies in the Forest west of here, under a hill that is not a hill", way(home, hill) == "west" and Wild.land_at(hill.x, hill.y) == "forest"],
		["The woods it kept are the Verdant Expanse, south-west of there", way(hill, land("verdant")) == "south-west"],
		["The far north-east, past the Celestial Heights", way(home, poi.call("anelse")) == "north-east"],
		["a cathedral that rings every hour, east of the storms", beyond("thunder", Vector2.RIGHT) == "hour"],
		["in the north of what is now the Sunscorch Desert", poi.call("vking").y < land("desert").y],
		["South. Always south. Toward the Broken Colossus", way(land("forest"), Vector2(col.x, col.z)).begins_with("south")],
		["the old stones far south-east of the town", way(at("town:Snowvale"), at("ruin:frostr0")) == "south-east"],
		["in the old stones' well, north past Halo's Rest", way(at("town:Halo's Rest"), at("ruin:diviner0")) == "north"],
		["at the old stones south of Aldmoor", way(home, at("ruin:plainsr0")) == "south"],
		["The old stones out that way, past Millbrook", way(home, at("town:Millbrook")) == "west" and way(home, at("ruin:plainsr1")) == "west"],
		["Somebody took them east a long time ago", way(home, at("king:sandhaven")) == "east"],
	]:
		check(S[0] in all and S[1], "\"%s\"%s%s" % [S[0], "" if S[1] else ": not so on the map", "" if S[0] in all else ": not in the game's words"])
	var far: Dictionary = Wyrm.RGQ.space[6]   # nothing points the way there, so the words must do
	check("north-west edge of the world" in str(far.d) and float(far.x) < 500.0 and float(far.z) < 500.0, "the Space Dragon's north-west edge of the world is its north-west corner (%d, %d)" % [far.x, far.z])
	var old: Dictionary = g.myth.make_special("magnet"); old.desc = "Pulls coins to you. Works in your Armor Sack."
	check(Saves.fix_item(old).desc == "Pulls coins to you. Works while you wear it.", "a trinket from an old save says so in today's words")
	# the creator tells what you start with, as data/start.json has it
	for sx in ["m", "f"]:
		var W: String = load("res://scripts/lounge.gd").start_words(sx)
		check(str(Forge.start_str("weapon")) in W and str(g.start_coins()) in W and not "bare fists" in W and ("loincloth" if sx == "m" else "shift") in W, "the creator: \"%s\"" % W)
		check(UIFont.at(12).get_string_size(W, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= 392.0, "and it fits its panel")


## on foot to a keeper of Aldmoor and G: the townsfolk's way through the streets, on the game's own collision
func walk_to(key: String) -> bool:
	var p = g.player
	for q: Vector2 in g.people._way(Vector2(p.x, p.z), spot(key)):
		for i in 1500:
			var d := q - Vector2(p.x, p.z)
			if d.length() < 0.1: break
			p.yaw = atan2(-d.x, -d.y)
			d = d.limit_length(0.08)
			g.dun.move(p, d.x, d.y, p.RADIUS); g.town.tick(0.05)
	var st = g.town.near_station()
	print("  at (%.1f, %.1f), looking for %s at %s: %s" % [p.x, p.z, key, spot(key), "nothing" if st == null else st.key])
	if st == null or st.key != key: return false
	g.interact()
	return true


## everyone a storyline sends you to in Aldmoor stands where you can walk up and press G (Elowen's spot by the Housing
## Office was missing, then lay in the tavern's wall)
func story_people() -> void:
	g.new_game(5); g.first_steps()
	await frames(3)
	var S: Dictionary = g.story.S().s
	for who in Story.D.STYN:
		if not Story.D.STYN[who].spot.has("town"): continue
		S.clear()
		for id in Story.D.ALL:
			for i in Story.D.ALL[id].st.size():
				if S.is_empty() and Story.D.ALL[id].st[i].at == who: S[id] = {"st": 1, "i": i, "q": 0}
		g.story._people()
		check(walk_to("sty:" + who), "%s waits %s, and answers" % [Story.D.STYN[who].n, g.people.SPOTN.get(Story.D.STYN[who].spot.town, "NOWHERE")])
		g.stations.close()


## the first hour, doing just what the words say: the first lines, the quest list, the King, a shop, the Stair-Keep
func first_hour() -> void:
	g.new_game(5)
	g.msgs.clear()
	g.first_steps()   # as the title screen does
	await frames(3)
	check(g.msgs.any(func(m): return "Go out through its doors: the King holds court in the plaza" in m.t), "the first words: go out of the hall, the King holds court in the plaza")
	var first: Array = g.story.lines()[0]
	check("King Aldric holds court in the plaza" in str(first[1]), "the quest list says the same (%s: %s)" % [first[0], first[1]])
	check(walk_to("king") and g.stations.mode == "story" and "through the Stair-Keep" in str(g.story.dlg.lines), "on foot from the castle hall to the King, who sends you down through the Stair-Keep")
	g.stations.act("syopt", 0); g.stations.close()
	check(g.msgs.any(func(m): return "the way down is in the Stair-Keep" in m.t), "and the errand says where the way down is")
	check(walk_to("shop") and g.stations.visible and g.stations.mode == "shop", "on foot to the Merchant, whose shop opens")
	g.stations.close()
	check(walk_to("stairs") and g.stations.visible and g.stations.mode == "stairs", "on foot to the Stair-Keep, whose stairs open")
	g.stations.act("descend", 1)
	await frames(2)
	check(not g.in_town and g.floor_n == 1, "and down to floor 1")


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	var p = g.player
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	g.prog.erase("rel"); g.prog.erase("intro")
	Talk.setup()
	check(Talk.D.T5TOP.size() > 30 and Talk.D.SYM.size() > 200 and Talk.RX.intents.size() > 30, "the phrase banks, topics and patterns load (%d phrases, %d topics, %d patterns)" % [Talk.D.SYM.size(), Talk.D.T5TOP.size(), Talk.RX.intents.size()])
	var dag = Talk.persona("n:Dagrun Ironfoot", "Dagrun Ironfoot")
	check(dag.sty == "gruff" and dag.job == "a dwarf adventurer" and dag.first == "Dagrun" and "weapon" in dag.likes, "Dagrun Ironfoot is gruff and loves a good weapon")
	var a1 = Talk.persona("test:x1", "Edda Vane"); Talk.CACHE.erase("test:x1")
	var a2 = Talk.persona("test:x1", "Edda Vane")
	check(a1.food == a2.food and a1.sty == a2.sty and a1.likes == a2.likes, "a stranger's personality is always the same (%s, loves %s)" % [a2.sty, ", ".join(a2.likes)])
	# reading what you typed
	var R = Talk.parse("Hi! My name is Arlo and I really like fishing. I'm so tired.", [])
	check(R.I.has("greet") and R.name == "arlo" and R.like == "fishing" and R.feel == "tired", "reading: a greeting, your name, what you like, how you feel")
	check(Talk.fix(Talk.norm("tell me about the dragn")).contains("dragon"), "typos are forgiven (dragn → dragon)")
	check(Talk.tidy("hello there , a apple.  yes") == "Hello there, an apple. Yes", "tidying: " + Talk.tidy("hello there , a apple.  yes"))
	# talking
	var P = Talk.persona("n:the Merchant", "the Merchant")
	var M = Talk.rel(g, P.key)
	var r = Talk.reply(g, P, "hello")
	check(r.text.length() > 3 and M.n == 1, "meeting the Merchant: \"%s\"" % r.text)
	r = Talk.reply(g, P, "My name is Arlo")
	check(Talk.st(g).pf.get("name", "") == "Arlo" and M.kn == 1, "telling them your name: \"%s\"" % r.text)
	r = Talk.reply(g, P, "what do you do?")
	check(r.text.length() > 3, "asking what they do: \"%s\"" % r.text)
	r = Talk.reply(g, P, "what do you think about dragons?")
	check(M.get("lt", "") != "" and r.text.length() > 3, "a topic (%s): \"%s\"" % [M.get("lt", ""), r.text])
	check(["what do you think about varrowmark?", "who holds the strongholds?", "have you been to the yornlands?"].all(func(w): return "war" in Talk.parse(w, []).tops), "they know the war of the two crowns by its names")
	var a0: float = M.a
	r = Talk.reply(g, P, "you are stupid and ugly")
	check(M.a < a0 and M.ins == 1, "an insult hurts (%.0f → %.0f): \"%s\"" % [a0, M.a, r.text])
	var a3: float = M.a
	r = Talk.reply(g, P, "I am sorry")
	check(M.a > a3, "an apology helps: \"%s\"" % r.text)
	r = Talk.reply(g, P, "any news?")
	check(r.text.length() > 10, "rumours: \"%s\"" % r.text)
	r = Talk.reply(g, P, "can you give me some advice?")
	check(r.text.length() > 10, "advice: \"%s\"" % r.text)
	r = Talk.reply(g, P, "tell me a joke")
	check(r.text.length() > 10, "a joke: \"%s\"" % r.text)
	# talking alone can only do so much in a day
	for i in 10: Talk.reply(g, P, "you are wonderful and so wise")
	check(M.dg <= 12.0, "talking alone can only win so much friendship a day (%.0f)" % M.dg)
	# favours and gifts
	M.want = null
	var got = false
	for i in 6:
		Talk.reply(g, P, "do you need any help?")
		if M.get("want") != null: got = true; break
	check(got and g.craft.MATI.has(M.want), "a favour: they want %s" % Talk.mat_name(g, M.want))
	if got:
		for id in g.craft.MATI:   # the hardest case: a thing they dislike, but asked for
			if (Talk.D.T5MTOP.get(g.craft.MATI[id].line, []) as Array).any(func(tp): return tp in P.dis): M.want = id
		p.mats[M.want] = 1
		var aw: float = M.a; var cw: int = p.coins
		var gt = Talk.give(g, P, {"t": "mat", "id": M.want})
		check(M.a >= aw + 12.0 - 0.01 or M.a >= 100.0, "bringing it means a lot: \"%s\"" % gt)
		check(p.coins > cw and M.get("want") == null, "and they reward you")
	p.coins = 5000
	var P2 = Talk.persona("n:the Gambler", "the Gambler")
	var M2 = Talk.rel(g, P2.key)
	var c0: int = p.coins
	var gt2 = Talk.give(g, P2, {"t": "coins", "n": 100})
	check(p.coins == c0 - 100 and M2.a > 0, "a gift of coins: \"%s\"" % gt2)
	check(Talk.give(g, P2, {"t": "coins", "n": 999999}) == "", "you can't give what you don't have")
	# the King won't be wooed
	var K = Talk.persona("n:King Aldric", "King Aldric")
	r = Talk.reply(g, K, "you are so beautiful, kiss me")
	check(Talk.rel(g, K.key).st == "" and r.text.length() > 3, "the King declines your advances: \"%s\"" % r.text)
	check(Talk.status(M, P) != "", "how you stand: %s" % Talk.STN[Talk.status(M, P)])
	# the window and introductions in Aldmoor
	var shop
	for s in g.town.stations: if s.key == "shop": shop = s
	p.x = shop.x; p.z = shop.z   # your spot inside the shop, by the door (keepers work indoors)
	await frames(2)
	var tt = g.talk_target()
	check(tt != null and tt.name == "the Merchant", "near the Merchant: [T] talk")
	g.talk_open()
	await frames(2)
	check(g.talk_ui.visible and g.talk_ui.chat.get_parsed_text().length() > 5, "the chat window opens and they speak first")
	g.talk_ui.send("how are you?")
	await frames(2)
	check(g.talk_ui.chat.get_parsed_text().contains("how are you?"), "you type, they answer")
	g.talk_ui.toggle_gifts()
	check(g.talk_ui.giftbox.get_child_count() > 0, "the Give list")
	g.talk_ui.close()
	check(not g.talk_ui.visible, "Leave closes it")
	g.interact()
	await frames(1)
	check(g.talk_ui.visible and g.talk_ui.intro_box.visible and not g.stations.visible, "the first time at a station, its keeper tells you what they do")
	g.talk_ui.intro_end()
	await frames(1)
	check(g.stations.visible and g.stations.mode == "shop", "then the shop opens")
	g.stations.close()
	g.interact()
	await frames(1)
	check(not g.talk_ui.visible and g.stations.visible, "after that, it opens straight away")
	g.stations.close()
	words()
	# it saves
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("rel", {}).get("r", {}).has("n:the Merchant") and prg.rel.pf.get("name", "") == "Arlo" and prg.get("intro", {}).has("shop"), "everyone's memory of you saves with your character")
	g.talk_ui.no_intros = true
	await story_people()
	await first_hour()
	Saves.delete_slot(5)
	print("TALKTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
