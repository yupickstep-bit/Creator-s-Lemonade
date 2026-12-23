extends Node
## Aldmoor's townsfolk and their days, goals, overheard talk, the Shrine and Church of Lefisha, courting,
## rings, weddings, married life, Lefisha's Lounge, the People page and tracking. Run: -- --peopletest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(3)
	var p = g.player
	var PE: People = g.people
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	check(g.in_town and PE.list.size() == 14, "fourteen townsfolk live in Aldmoor (%d)" % PE.list.size())
	check(g.town.stations.any(func(s): return s.key == "shrine"), "the Shrine of Lefisha stands in the plaza")
	# their days
	var f = PE.list.filter(func(o): return o.fid == "aldo")[0]
	g.prog.rgoal = {}
	check(PE.plan(f, 5, 3.0).k == "home", "at three in the morning, Aldo is at home")
	var kinds = {}
	for hr in [7.0, 10.0, 12.5, 15.0, 19.0]: kinds[PE.plan(f, 9, hr).k] = true
	check(kinds.size() >= 3, "through the day: %s" % ", ".join(kinds.keys()))
	var pfrom: Vector2 = AldmoorMap.PEOPLE.fountain; var pto: Vector2 = AldmoorMap.PEOPLE.market
	var pa = PE.path(pfrom, pto)
	check(not pa.is_empty() and pa.back().distance_to(pto) < 0.8, "they find their way through the streets, fountain to Market Row (%d legs)" % pa.size())
	g.sky.tod = (10.0 - 6.0) / 24.0
	for o in PE.list: o.hr = -1
	var pos0 = PE.list.map(func(o): return Vector2(o.x, o.z))
	await frames(60)
	var moved = 0
	for i in PE.list.size():
		if Vector2(PE.list[i].x, PE.list[i].z).distance_to(pos0[i]) > 0.05: moved += 1
	check(moved >= 3, "they walk about (%d moved)" % moved)
	# goals that last for days
	var jory = PE.list.filter(func(o): return o.fid == "jory")[0]
	g.prog.rgoal = {"jory": {"k": "travel", "start": PE.day(), "end": PE.day() + 2, "fid": "jory"}}
	check(PE.plan(jory, PE.day(), 10.0).k == "away", "Jory is away travelling for a couple of days")
	g.prog.rgoal = {"aldo": {"k": "build", "start": PE.day(), "end": PE.day() + 3, "fid": "aldo"}}
	var ap = PE.plan(f, PE.day(), 10.0)
	check(ap.k == "goal" and ap.at == "hall", "Aldo spends his days repairing the Guild's stonework")
	f.plan = ap
	check(PE.sched("folk:aldo").begins_with("Today I'm repairing"), "and he tells you so")
	# talking to them
	f.x = p.x + 1.0; f.z = p.z; f.node.position = Vector3(f.x, 0, f.z); f.vis = true; f.node.visible = true
	await frames(1)
	var tt = g.talk_target()
	check(tt != null and tt.key.begins_with("folk:"), "you can talk to townsfolk (%s)" % (tt.name if tt else "?"))
	g.talk_open()
	check(g.talk_ui.visible and tt.folk.get("hold", false), "they stop to talk")
	g.talk_ui.send("what are you doing today?")
	check(g.talk_ui.chat.get_parsed_text().contains("stonework"), "\"what are you doing today?\"")
	g.talk_ui.close()
	check(not tt.folk.hold, "and walk on afterwards")
	# overheard
	var a = PE.list[0]; var b = PE.list[1]
	a.x = p.x + 2.0; a.z = p.z; b.x = p.x + 3.0; b.z = p.z; a.path = []; b.path = []; a.vis = true; b.vis = true
	PE.chat_t = 0.0; PE.chat_last = ""
	var n0 = g.msgs.size()
	PE._overheard(0.016)
	check(g.msgs.size() > n0 and str(g.msgs.back().t).contains("(to "), "you overhear them: " + (str(g.msgs.back().t) if g.msgs.size() > n0 else "?"))
	# the Church of Lefisha
	check(PE.pray(0).begins_with("Take the vow"), "you must take the vow before you pray")
	PE.vow()
	p.hp = 20.0
	check(PE.pray(0).begins_with("Your prayer") and p.hp > 40.0, "Morning Prayer heals")
	check(PE.pray(0).contains("already"), "each prayer once a day")
	var pots = p.potions
	Skills.sk(g).a.fth = 5
	PE.pray(1)
	check(p.potions == pots + 1, "Blessing of Bread: a potion")
	check(PE.pray(4).contains("Faith"), "Mercy needs Faith 30")
	Skills.sk(g).a.fth = 150
	PE.pray(2)
	check(absf(PE.dmg_mul() - 1.1) < 0.001, "Light of Lefisha: +10% damage")
	PE.pray(4); p.hp = 0.0
	check(PE.mercy() and p.hp > 0.0, "Mercy: the blow that would kill you leaves you standing")
	check(PE.rank() == 5, "Faith 150: Voice of Lefisha")
	g.stations.open("church"); await frames(2); g.stations.close()
	# courting, rings and a wedding
	var iso = PE.persona_of(PE.list.filter(func(o): return o.fid == "isolde")[0].d)
	var M = Talk.rel(g, iso.key)
	M.a = 80.0; M.r = 75.0; M.n = 5
	var r = Talk.reply(g, iso, "will you go on a date with me?")
	check(M.st == "dating", "courting Isolde: \"%s\"" % r.text)
	r = Talk.reply(g, iso, "will you marry me?")
	check(M.st == "dating" and r.text.length() > 3, "no ring, no wedding: \"%s\"" % r.text)
	p.coins = 200000
	g.stations.open("people"); g.stations.act("pring", null)
	check(p.coins == 200000 and Talk.st(g).rings == 0, "one click on a wedding ring only asks")
	g.stations.act("pring", null); g.stations.close()
	check(p.coins == 195000 and Talk.st(g).rings == 1, "the second click buys it (5,000)")
	M.a = 80.0; M.r = 75.0
	r = Talk.reply(g, iso, "will you marry me?")
	check(M.st == "engaged" and r.eng and Talk.st(g).rings == 0, "engaged! \"%s\"" % r.text)
	g.stations.open("people"); await frames(2); g.stations.close()
	var hp0 = p.max_hp
	PE.wedding(iso.key)
	await frames(1)
	check(M.st == "married" and Talk.st(g).wed == iso.key and g.talk_ui.intro_box.visible, "the wedding at the shrine")
	g.talk_ui.intro_end()
	check(p.max_hp > hp0, "married: a little stronger (%d → %d health)" % [hp0, p.max_hp])
	var sg = PE.spouse_gift(iso.key)
	check(sg != "" and PE.spouse_gift(iso.key) == "", "your spouse looks after you once a day: " + sg)
	r = Talk.reply(g, PE.persona_of(PE.list[1].d), "any news?")
	check(PE.divorce() == "You are divorced." and Talk.st(g).get("wed") == null and M.st == "ex", "divorce")
	# Lefisha's Lounge
	PE.open_lounge()
	await frames(3)
	check(PE.lounge != null and PE.lounge.visible, "Lefisha's Lounge")
	var pp = p.potions
	check(PE.rest().contains("+2") and p.potions == pp + 2 and PE.rest().contains("already"), "resting beside her, once a day")
	PE.lounge.leave()
	await frames(1)
	check(PE.lounge == null, "and back to Aldmoor")
	# tracking
	var nell = PE.list.filter(func(o): return o.fid == "nell")[0]
	nell.vis = true
	Talk.st(g).track = "folk:nell"
	check(PE.track_pos() != null, "tracking someone puts a marker over their head")
	await frames(2)
	# it saves
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("church", {}).get("m", false) and prg.get("rgoal") is Dictionary and prg.get("rel", {}).get("r", {}).has(iso.key), "the church, goals and everyone's memory save")
	Saves.delete_slot(5)
	print("PEOPLETEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
