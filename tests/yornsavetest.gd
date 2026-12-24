extends Node
## Saves from before the two kingdoms (tests/old_saves/ten_warlords.json: four real ones, written by the last version with the ten
## warlords) load, stand you on free ground, keep the storyline where it was, and hand your standing on to the crowns.
## Run: -- --yornsavetest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## put one of them into slot 5 and press Continue
func load_it(q: Dictionary) -> void:
	if g.in_wild: g.leave_wild()
	Saves.delete_slot(5)
	Saves.put(Saves.run_path(5), JSON.stringify(q.slot)); Saves.put(Saves.prog_path(5), JSON.stringify(q.prog)); Saves.put(Saves.world_path(5), JSON.stringify(q.world))
	g.continue_game(5)
	g.player.max_hp = 1e9; g.player.hp = 1e9
	await frames(40)


## you stand where a person can stand, and can walk away from it
func free_ground() -> bool:
	var p = g.player
	if g.wild.is_wall(p.x, p.z): return false
	return range(8).any(func(i):
		var v := Vector2.from_angle(i * TAU / 8.0)
		return range(1, 9).all(func(k): return not g.wild.is_wall(p.x + v.x * k * 0.5, p.z + v.y * k * 0.5)))


## a cabin you had built in a corner of Varrowhold's plateau, where the city stands now
func _cabin(q: Dictionary) -> void:
	var C := YornWar.at("calloway"); var x := floori(C.x) + 33; var z := floori(C.y) + 33; var P: Array = []
	for i in 9: P.append(["foundation", "wood", x + i % 3, z + i / 3, 0, 100, 0])
	P.append_array([["chest", "wood", x, z, 0, 100, 0], ["bed", "wood", x + 2, z, 0, 100, 0], ["wall", "wood", x + 1, z + 2, 0, 100, 0]])
	var r := q.duplicate(true); r.world.base = {"p": P, "bed": {"x": x + 2, "z": z}, "s": {"stone": 7}}; r.slot.wx = x + 1.5; r.slot.wz = z + 1.5
	await load_it(r); await frames(60)
	var b = g.base; var p = g.player
	check(b.B().p.size() == 12 and b.have("stone") == 7 and free_ground(), "a cabin of yours where the city stands now: all of it is still yours, and you can walk")
	p.x = x + 0.5; p.z = z + 1.9; p.yaw = 0.0; p.pitch = 0.0; await frames(3)
	var said: String = b.demolish()
	check("taken down" in said and b.B().p.size() == 11, "  and it can be taken down (%s)" % said)


func _ready() -> void:
	g = get_parent()
	g.talk_ui.no_intros = true
	await frames(3)
	var L: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/old_saves/ten_warlords.json"))
	var St: Story = g.story; var p = g.player; var D := YornWar.D()
	for i in L.size():
		var q: Dictionary = L[i]
		await load_it(q)
		var Y: Dictionary = g.yorn.war(); var was := Vector2(q.slot.wx, q.slot.wz); var at := Vector2(p.x, p.z)
		print("  %s: stood at %s, stands at %s%s" % [q.what, was, at.snapped(Vector2(0.1, 0.1)), ", in the chasm" if Wild.deep else ""])
		check(g.in_wild and at.distance_to(was) < 60.0 and free_ground(), "%s: it loads, and you can walk (%.1f m from where you were)" % [q.what, at.distance_to(was)])
		check(Y.o.size() == 10 and YornWar.KS.all(func(k): return D.kingdoms[k].houses.all(func(h): return Y.o[h].own in YornWar.KS)), "  the war begins: ten strongholds, each with a crown")
		check(Y.sworn == "" and int(p.coins) == int(q.slot.coins), "  sworn to nobody, and your coins are all there")
		var c0: Dictionary = q.prog.get("story", {}).get("s", {})
		check(c0.keys().all(func(id): return int(St.S().s[id].i) == int(c0[id].i) and int(St.S().s[id].st) == int(c0[id].st)) and JSON.stringify(St.S().dec) == JSON.stringify(q.prog.get("story", {}).get("dec", {})),
			"  every storyline is at the step it was, with every choice")
		match i:
			0:
				check(int(Y.st.saelith) == 30 and int(Y.st.varrowmark) == 45, "  an ally of Vos is known in Saelith (%d), Reyne's Sworn Shield in Varrowmark (%d)" % [Y.st.saelith, Y.st.varrowmark])
				check("{" not in St.prog_text("conqueror") and "warlord" not in St.prog_text("conqueror").to_lower(), "  the next step reads right (%s)" % St.prog_text("conqueror"))
				check(g.msgs.any(func(m): return str(m.t) == str(D.news.kneel[0])) or not Y.has("old"), "  somebody tells you what became of the ten camps")
			2: check(St.done("conqueror") and str(St.S().s.conqueror.get("end", "")) == "unifier", "  the storyline is finished, and you are still the Unifier")
			3: check(int(Y.st.varrowmark) == 0 and Y.o.kord.own == "varrowmark", "  too little standing to carry over, and the fallen camp is a stronghold again")
		# ---- saved by this version and loaded again: the same war
		var own := {}
		for id in Y.o: own[id] = Y.o[id].own
		g.save_now(); g.leave_wild(); g.continue_game(5); await frames(10)
		var Z: Dictionary = g.yorn.war()
		check(own.keys().all(func(id): return Z.o[id].own == own[id]) and YornWar.KS.all(func(k): return int(Z.st[k]) == int(Y.st[k])) and Z.has("old") == Y.has("old"), "  saved and loaded again: the same war, the same standing")
	await _cabin(L[0])
	if g.in_wild: g.leave_wild()
	Saves.delete_slot(5)
	print("YORNSAVETEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails else 0)
