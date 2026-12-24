extends Node
## characters: five per world with their own saves, the shared world, ages and birthdays, elders, the Tears of
## Immortality, Hardcore deaths, Lefisha's Lounge, the title screen's "playing as" and the character list.
## Run: -- --chartest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	# keep the machine's own characters safe
	var keep: String = FileAccess.get_file_as_string(Chars.PATH) if FileAccess.file_exists(Chars.PATH) else ""
	Saves.forget(Chars.PATH)
	Chars.load_all(true)
	check(Chars.list.size() == 1 and Chars.me().name == "Sir Knight" and Chars.me().legacy, "the first character is your original knight")
	check(Chars.sfx() == "" and Saves.run_path(2) == "user://slot_2.json", "who keeps the old save names, so old saves are theirs")
	check(Chars.age_pts(16) == 0 and Chars.age_pts(24) == 24 and Chars.age_pts(60) == 60 and Chars.age_pts(100) == 60, "3 points a year to 24, then 1 a year to 60")
	check(Chars.stage(17) == "teen" and Chars.stage(25) == "young" and Chars.stage(40) == "adult" and Chars.stage(70) == "elder", "teen, young adult, adult, elder")
	# the knight plays slot 3, opening a ruin of the shared world
	Saves.delete_slot(3)
	g.new_game(3); await frames(2)
	g.prog.ruins = {"r1": 123.0}
	g.prog.bank = 500
	g.save_now()
	# Lefisha's Lounge
	g.to_title(); await frames(1)
	var L = g.lounge
	L.open(func(_m): pass)
	await frames(2)
	check(L.visible and L.body != null, "Lefisha's Lounge opens, with your new self in the light")
	L.act("go")
	check(L.msg.contains("name") and Chars.list.size() == 1, "every soul needs a name")
	L.name_box.text = "Mira"
	L.set_age(30)
	check(Chars.age_pts(30) == 30, "a 30-year-old gets 30 starting points")
	L.act("pt", ["int", 5]); L.act("pt", ["vig", 5]); L.act("pt", ["vig", -1])
	check(L.used() == 9, "spending starting points (+5, +5, -1)")
	L.act("skin", Chars.SKINS[6]); L.act("build", "broad"); L.act("beard", null); L.act("hard", null)
	L.set_age(16)
	check(L.used() == 0, "too young for those points: they come back")
	L.set_age(30); L.act("pt", ["int", 5]); L.act("pt", ["vig", 4])
	await frames(2)
	# your body: sex, styles and the shape sliders (looks only)
	var old_look := {"skin": "#c8906a", "hair": "#2a1a10", "build": "heavy", "beard": true, "hairOn": true}   # a character from before the sliders
	var OS0 := Chars.shape_of(old_look)
	check(is_equal_approx(OS0.wt, 0.85) and is_equal_approx(OS0.ht, 0.5) and OS0.size() == Chars.SHAPE.size(), "an older character's build still gives its shape (weight %.2f)" % OS0.wt)
	var OL: Dictionary = Folk.new()._dressed_look(old_look, 1)
	check(OL.sex == "m" and is_equal_approx(float(OL.keys.get("build_heavy", 0.0)), 0.7) and is_equal_approx(float(OL.height), 1.0) and OL.parts.any(func(q): return q.part == "beard_short") and OL.bone_scale.is_empty() and OL.bone_reach.is_empty(), "and they look as they did: heavy, bearded, of middle height")
	check(Chars.shape_of(L.look).mus > 0.5, "the broad build is a preset for muscle")
	L.act("shape", ["ht", Rect2(100, 0, 200, 8), 300.0]); L.act("shape", ["arm", Rect2(100, 0, 200, 8), 100.0]); L.act("shape", ["mus", Rect2(100, 0, 200, 8), 151.0])
	var S1 := Chars.shape_of(L.look)
	check(is_equal_approx(S1.ht, 1.0) and is_equal_approx(S1.arm, 0.0) and is_equal_approx(S1.mus, 0.25), "the sliders set height, arms and muscle (in steps)")
	var DL: Dictionary = Folk.new()._dressed_look(L.look, 1)
	check(is_equal_approx(float(DL.height), 1.1) and float(DL.bone_scale["upper_arm.L"][0]) < 0.9 and is_equal_approx(float(DL.keys.build_muscular), 0.25), "and the body is built to them")
	# chest and rear reshape the body itself, with whatever is worn over it
	check(not OL.has("chest") and not OL.has("butt"), "an older character's chest and rear are untouched")
	var CL: Dictionary = Folk.new()._dressed_look({"sex": "f", "shape": {"chest": 1.0, "butt": 0.0}}, 1)
	check(is_equal_approx(float(CL.chest), 1.0) and is_equal_approx(float(CL.butt), -1.0), "the chest and rear sliders reach the body (%s, %s)" % [CL.get("chest"), CL.get("butt")])
	var plain: Node3D = PeopleKit.build_look({"sex": "f", "parts": [{"part": "tunic_sleeveless"}]})
	var full: Node3D = PeopleKit.build_look({"sex": "f", "parts": [{"part": "tunic_sleeveless"}], "chest": 1.0, "butt": 1.0})
	var m0: MeshInstance3D = plain.get_meta("body"); var m1: MeshInstance3D = full.get_meta("body")
	if DisplayServer.get_name() == "headless":   # no mesh data without a renderer: the body must simply be left whole
		check(m1.mesh == m0.mesh and m1.find_blend_shape_by_name("build_heavy") >= 0, "with no renderer the body is left as made")
	else:
		var box0: AABB = m0.mesh.get_aabb(); var box1: AABB = m1.mesh.get_aabb()
		check(m1.mesh != m0.mesh and box1.end.z > box0.end.z + 0.01 and box1.position.z < box0.position.z - 0.02, "a fuller chest and rear stand further out (front %.3f -> %.3f)" % [box0.end.z, box1.end.z])
		check(m1.mesh.get_blend_shape_count() == m0.mesh.get_blend_shape_count() and m1.mesh.get_surface_count() == m0.mesh.get_surface_count() and m1.find_blend_shape_by_name("build_heavy") >= 0, "and the body keeps its shape keys")
		var worn := 0
		for q in full.find_children("*", "MeshInstance3D", true, false):
			if q != m1 and (q as MeshInstance3D).skin != null and (q as MeshInstance3D).mesh.get_aabb().end.z > box0.end.z + 0.02: worn += 1
		check(worn >= 1, "what she wears is reshaped with her")
	plain.free(); full.free()
	L.act("hstyle", 1); L.act("hstyle", 1)
	check(L.look.hstyle == Chars.HAIRSTYLES[2], "hair styles step round")
	L.act("sex", "f")
	check(L.look.sex == "f" and not L.look.beard, "a woman's body, and no beard")
	L.act("beard", null)
	check(not L.look.beard, "the beard stays off")
	var FL: Dictionary = Folk.new()._dressed_look(L.look, 1)
	check(FL.sex == "f" and FL.parts.any(func(q): return q.part == "tunic_sleeveless") and not FL.parts.any(func(q): return str(q.part).begins_with("beard")), "she starts in a rough shift")
	# with nothing on you must look dressed at a glance (owner: "the loincloth doesn't show, so your character looks naked"): cloth
	# that hangs, a rope belt round it, and none of it the colour of anybody's skin (the old brown was that of three of the eight)
	var far := func(a: String, b: String) -> float: var x := Color(a); var y := Color(b); return Vector3(x.r - y.r, x.g - y.g, x.b - y.b).length()
	for sx: String in ["m", "f"]:
		var NL: Dictionary = Folk.new()._dressed_look({"sex": sx}, 1)
		var part := func(id: String) -> Dictionary:
			for q in NL.parts: if q.part == id: return q
			return {}
		var rag: Dictionary = part.call("loincloth_rough" if sx == "m" else "tunic_sleeveless"); var rope: Dictionary = part.call("rope_belt")
		check(not rag.is_empty() and not rope.is_empty(), "%s with nothing on wears a rough %s and a rope belt" % (["he", "loincloth"] if sx == "m" else ["she", "shift"]))
		if rag.is_empty() or rope.is_empty(): continue
		var near := 9.0
		for q in NL.parts:
			if q.part in ["loincloth", "loincloth_rough", "tunic_sleeveless"]:
				for k in Chars.SKINS: near = minf(near, far.call(q.tint, k))
		check(near >= 0.16 and far.call(rag.tint, rope.tint) >= 0.16, "the cloth is no skin's colour and the rope stands out on it (%.2f, %.2f)" % [near, far.call(rag.tint, rope.tint)])
		var who: Node3D = PeopleKit.build_look(NL); var low := 9.0; var ring := Vector3.ZERO
		for q: MeshInstance3D in who.find_children("*", "MeshInstance3D", true, false):
			if q.name.begins_with("loincloth_rough") or q.name.begins_with("tunic_sleeveless"): low = minf(low, q.mesh.get_aabb().position.y)
			if q.name.begins_with("rope_belt"): ring = q.mesh.get_aabb().size
		check(low < 0.67 and ring.x > 0.3 and ring.z > 0.2, "the cloth hangs down the thighs and the rope goes all the way round (hem at %.2f m, rope %.2f x %.2f m)" % [low, ring.x, ring.z])
		who.free()
	var names := func(l: Dictionary) -> Array: return (Folk.new()._dressed_look(l, 1).parts as Array).map(func(q): return str(q.part))
	for sx: String in ["m", "f"]:
		var lo: Array = names.call({"sex": sx, "arm": {"legs": "leathbreech"}}); var ch: Array = names.call({"sex": sx, "arm": {"chest": "leather"}})
		check(not lo.any(func(q): return q.begins_with("loincloth") or q == "rope_belt" or q == "tunic_sleeveless") and lo.has("shirt_short") == (sx == "f"), "%s: trousers take the loincloth's place%s" % [sx, "" if sx == "m" else ", and the shift is a shirt tucked into them"])
		check(ch.has("loincloth") and not ch.has("loincloth_rough") and not ch.has("rope_belt"), "%s: under a cuirass the close-fitting one goes, with no rope to stick through it" % sx)
	# a coat follows the body in between the legs, where the loincloth hangs straight: it stood out through the front of the long
	# ones, so under a coat it starts at the coat's hem
	for q in [["shadow", "m", 0.798], ["thornhide", "f", 0.818], ["plate", "m", 999.0], ["chain", "f", 999.0]]:
		var NL: Dictionary = Folk.new()._dressed_look({"sex": q[1]}, 1); NL.armour = {"chest": q[0]}
		NL.parts = [{"part": "loincloth", "tint": Folk.RAG}]
		var on: Node3D = PeopleKit.build_look(NL); var top = null
		for m: MeshInstance3D in on.find_children("*", "MeshInstance3D", true, false):
			if m.name.begins_with("loincloth"): top = (m.material_override as ShaderMaterial).get_shader_parameter("top_y")
		check(top != null and is_equal_approx(float(top), q[2]), "under %s the loincloth shows %s (%s)" % [q[0], "whole" if q[2] > 2.0 else "from %.3f m down" % q[2], top])
		on.free()
	# a plate's skirt of rings lies inside the seat behind, so it is drawn in front only: the loincloth or leg plates came through it
	for q in [["plate", 0.896], ["aegis", 0.856], ["leather", 0.0], ["bone", 0.0]]:
		var on: Node3D = PeopleKit.build_look({"sex": "m", "armour": {"chest": q[0]}, "parts": []})
		var m: MeshInstance3D = on.find_child("slot_chest", true, false).find_children("*", "MeshInstance3D", true, false)[0]
		check(is_equal_approx(float((m.material_override as ShaderMaterial).get_shader_parameter("skirt_y")), q[1]), "%s: its skirt of plates starts at %.3f m" % q)
		on.free()
	# what is inside a boot isn't drawn (toes came through the caps, trousers through the sides), so every kind of footwear says how high it closes
	for a: Dictionary in PeopleKit.armour.values().filter(func(v): return v is Dictionary and v.get("slot", "") == "feet"):
		if a.style != "sandal" and not PeopleKit.cover.boot_top.has(a.style): check(false, "footwear of the kind %s doesn't say how high it closes round the leg (part_cover.json boot_top)" % a.style)
	for q in [[{"parts": [{"part": "pants"}, {"part": "boots"}]}, 0.31], [{"parts": [{"part": "pants"}], "armour": {"feet": "saelith_boots"}}, 0.41], [{"parts": [{"part": "pants"}, {"part": "shoes"}]}, 0.06], [{"parts": [{"part": "pants"}], "armour": {"feet": "sandals"}}, 0.0]]:
		var on: Node3D = PeopleKit.build_look((q[0] as Dictionary).merged({"sex": "m"})); var from := []
		for m: MeshInstance3D in on.find_children("*", "MeshInstance3D", true, false):
			if m == on.get_meta("body") or m.name.begins_with("pants"): from.append(float((m.material_override as ShaderMaterial).get_shader_parameter("boot_y")))
		check(from.size() == 2 and from.all(func(v): return is_equal_approx(v, q[1])), "the leg and the trousers are drawn from %.2f m up in %s" % [q[1], q[0].get("armour", {}).get("feet", q[0].parts[-1].part)])
		on.free()
	await frames(3)
	check(L.body != null and is_instance_valid(L.body), "your new self is rebuilt in the light")
	L.act("sex", "m"); L.act("beard", null)
	L.act("go")
	check(Chars.me().look.get("shape") is Dictionary and is_equal_approx(float(Chars.me().look.shape.ht), 1.0) and Chars.me().look.sex == "m" and Chars.me().look.hstyle == Chars.HAIRSTYLES[2], "the character keeps its body")
	L.look.shape.ht = 0.0
	check(is_equal_approx(float(Chars.me().look.shape.ht), 1.0), "and it is its own copy")
	await frames(1)
	var c := Chars.me()
	check(not L.visible and Chars.list.size() == 2 and c.name == "Mira" and int(c.id) == 2, "stepping into the light makes Mira and plays her")
	check(c.hard and c.look.build == "broad" and c.look.beard and int(c.ptsFree) == 21, "with her look, Hardcore and 21 points still free")
	check(Saves.run_path(3) == "user://slot_3_c2.json", "she has her own saves")
	# Mira in slot 3: her own run, but the same world
	g.new_game(3); await frames(2)
	var K := Skills.sk(g)
	check(int(K.a.get("int", 0)) == 5 and int(K.a.get("vig", 0)) == 4 and int(K.pts) == 21, "she starts with the skills she chose")
	check(g.prog.get("ruins", {}).has("r1"), "the world is shared: the knight's opened ruin is open for her too")
	check(int(g.prog.get("bank", 0)) == 0, "but the knight's treasury is his own")
	# ages
	var p = g.player
	c.age = 29.999
	Chars.tick(10.0, g)
	check(floori(float(c.age)) == 30 and g.msgs.any(func(m): return m.t.begins_with("Happy birthday")), "a year passes every 2 hours: happy birthday")
	var hp0: float = p.max_hp; var sp0: float = p.st.spd
	c.age = 80.0; p.recompute()
	check(p.max_hp < hp0 and p.st.spd < sp0, "an elder is a little frailer and slower (%.0f hp)" % p.max_hp)
	check(Chars.body_look().hair == "#c8c8c8", "and greying")
	c.age = 40.0; p.recompute()
	# the Tears of Immortality
	g.stations.open("grace"); g.stations.queue_redraw(); await frames(1)
	g.stations.act("tears", null)
	check(not c.imm, "the Tears ask twice")
	g.stations.act("tears", null)
	check(c.imm, "you drink them")
	var a0: float = c.age
	Chars.tick(7200.0, g)
	check(c.age == a0, "and never age again")
	g.stations.close()
	# magic belongs to the character
	var mp0: float = c.mp
	Skills.mag_grow(g, 50.0)
	check(c.mp > mp0, "magic grows on the character")
	# Hardcore: Mira dies and is gone
	g.save_now()
	check(FileAccess.file_exists(Saves.run_path(3)), "Mira's save exists")
	g.leave_town(1); await frames(2)
	for e in g.enemies: e.dormant = true
	CombatFeel.D().death.s = 0.0   # (no slow fall here: --feeltest walks through one)
	p.hp = 0.0
	await frames(2)
	check(g.over and g.hard_fallen and c.dead, "a Hardcore character who dies is gone")
	check(not Saves.there(Saves.run_path(3)), "and so are their saves")
	check(FileAccess.file_exists(Saves.world_path(3)), "the world goes on")
	await frames(1)
	g.to_title(); await frames(1)
	check(not g.over and g.in_title, "back to the title")
	# the title screen: playing as, the character list
	g.title.queue_redraw(); await frames(1)
	check(g.title.buttons.any(func(b): return b.act == "chars"), "the title shows who you're playing as, with a Characters button")
	g.title._act("chars", 0); g.title.queue_redraw(); await frames(1)
	check(g.title.picking and g.title.buttons.any(func(b): return b.act == "lounge"), "the character list, with a way to the Lounge")
	g.title._act("play", 1); g.title.queue_redraw(); await frames(1)
	check(Chars.cur == 1 and not g.title.picking and g.title.rows[2][0], "choosing the knight again, and the page shows his saves")
	var shown: Array = g.title.rows
	await frames(3)
	check(is_same(shown, g.title.rows), "the saves are read once, not on every frame")
	g.title._act("chars", 0)
	g.title._act("cdel", 2); g.title._act("cdel", 2)
	check(Chars.list.size() == 1, "deleting Mira (asks twice)")
	g.title._act("back", 0)
	# the knight's own slot is untouched
	check(int(Saves.load_prog(3).get("bank", 0)) == 500, "the knight's save is untouched")
	# a brand-new player makes a character before their first game
	Chars.me().erase("chosen")
	Chars.list = [Chars.knight()]; Chars.cur = 1
	g.title._act("new", 4)
	check(g.lounge.visible, "a brand-new player's New game opens the Lounge first")
	g.lounge.close(false)
	# five at most
	for i in 4: Chars.create("Extra %d" % i, 20, Chars.knight().look, {}, false)
	check(Chars.list.size() == 5 and Chars.create("Sixth", 20, {}, {}, false).is_empty(), "five characters at most")
	# a backup carries the characters who play in it (another computer, or one deleted since)
	Chars.list = [Chars.knight()]; Chars.cur = 1
	Chars.create("Mira", 30, Chars.knight().look, {}, false)
	g.new_game(3); await frames(2); p.coins = 777; g.save_now(); p.coins = 777; g.save_now()
	var nm: String = g.final.backup(3)
	Chars.remove(2)
	check(Chars.list.size() == 1 and not Saves.there(Saves.run_path(3, 2)), "a deleted character's saves go with every copy")
	check(g.final.restore(nm, 3) and Chars.list.size() == 2 and Chars.list[1].name == "Mira" and int(Saves._read(Saves.run_path(3, 2), {}).get("coins", 0)) == 777, "a backup brings back a deleted character with their save")
	Chars.remove(2); Chars.create("Pip", 20, Chars.knight().look, {}, false); Saves.put(Saves.run_path(3, 2), '{"coins": 5}')
	check(g.final.restore(nm, 3) and Chars.me().name == "Mira" and int(Chars.me().id) == 3 and int(Saves.load_run(3).coins) == 777 and int(Saves._read(Saves.run_path(3, 2), {}).get("coins", 0)) == 5, "her number is someone else's now: she gets a new one, you go on as her, and their save is untouched")
	Chars.me().hard = true; Chars.hard_death("floor 1")
	check(g.final.restore(nm, 3) and not Saves.there(Saves.run_path(3, 3)) and Chars.list.size() == 3, "a Hardcore death stays for good")
	Chars.remove(3)
	while Chars.list.size() < Chars.MAX: Chars.create("Extra", 20, Chars.knight().look, {}, false)
	check(not g.final.restore(nm, 3) and g.final.bmsg.contains("five at most") and Chars.list.size() == Chars.MAX, "no room for her: it says so and changes nothing")
	Chars.list = [Chars.knight()]; Chars.cur = 1
	Chars.list[0].chosen = false
	check(Chars.take_in([{"id": 1, "legacy": true, "name": "Sir Knight", "chosen": true, "age": 44}]) == {1: 1} and floori(float(Chars.me().age)) == 44, "on a new computer the knight nobody has played yet is the one in the backup")
	DirAccess.remove_absolute(g.final.backup_dir() + "/" + nm)
	# put the machine's characters back
	Saves.delete_slot(3); Saves.forget(Chars.PATH)
	if keep != "": Saves.put(Chars.PATH, keep)
	for n in range(2, 12):
		for s in range(1, 6): Saves.forget(Saves.run_path(s, n)); Saves.forget(Saves.prog_path(s, n))
	Chars.load_all(true)
	print("CHARTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
