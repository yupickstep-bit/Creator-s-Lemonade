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
	if FileAccess.file_exists(Chars.PATH): DirAccess.remove_absolute(Chars.PATH)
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
	p.hp = 0.0
	await frames(2)
	check(g.over and g.hard_fallen and c.dead, "a Hardcore character who dies is gone")
	check(not FileAccess.file_exists(Saves.run_path(3)), "and so are their saves")
	check(FileAccess.file_exists(Saves.world_path(3)), "the world goes on")
	await frames(1)
	g.to_title(); await frames(1)
	check(not g.over and g.in_title, "back to the title")
	# the title screen: playing as, the character list
	g.title.queue_redraw(); await frames(1)
	check(g.title.buttons.any(func(b): return b.act == "chars"), "the title shows who you're playing as, with a Characters button")
	g.title._act("chars", 0); g.title.queue_redraw(); await frames(1)
	check(g.title.picking and g.title.buttons.any(func(b): return b.act == "lounge"), "the character list, with a way to the Lounge")
	g.title._act("play", 1)
	check(Chars.cur == 1 and not g.title.picking, "choosing the knight again")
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
	# put the machine's characters back
	Saves.delete_slot(3)
	if keep != "":
		var f := FileAccess.open(Chars.PATH, FileAccess.WRITE); f.store_string(keep); f.close()
	elif FileAccess.file_exists(Chars.PATH): DirAccess.remove_absolute(Chars.PATH)
	for n in range(2, 7):
		for s in range(1, 6):
			for pth in ["user://slot_%d_c%d.json" % [s, n], "user://prog_%d_c%d.json" % [s, n]]:
				if FileAccess.file_exists(pth): DirAccess.remove_absolute(pth)
	Chars.load_all(true)
	print("CHARTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
