extends Node
## The weapon's reach arc on the ground (scripts/final.gd `_arc_tick`): only in a fight or just after a swing, fades in
## and out, never while swimming, riding, in a boat or with a page open, not for a bow, off with the "reach" setting, and it lies on the ground.
## Run: -- --reacharctest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func ticks(F: Final, n: int, dt := 0.05) -> void:
	for i in n: F._arc_tick(dt)


func shown(F: Final) -> bool: return F.arc != null and F.arc.visible and F.arc_a > 0.0


func clear_foes() -> void:
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var F: Final = g.final
	p.hp = 1e9; p.max_hp = 1e9
	g.enter_wild(); await frames(4)
	var keep_reach = Settings.S.get("reach", true)
	Settings.S["reach"] = true
	var sword: Dictionary = (p.weapons[p.cur] as Dictionary).duplicate(true); sword["pat"] = "slash"
	var bow: Dictionary = sword.duplicate(true); bow["pat"] = "bow"
	p.weapons[p.cur] = sword
	var fo := CombatFeel.num("reach_arc.fade_out_s", 0.5)
	var ln := CombatFeel.num("reach_arc.linger_s", 1.2)
	check(CombatFeel.num("reach_arc.foe_r", -1.0) > 0.0 and ln > 0.0 and fo > 0.0, "the arc's numbers come from data/combat_feel.json")
	check(Settings.DEFAULTS.get("reach", false) == true and Settings.CHECKS.any(func(c): return c[0] == "reach"), "'Weapon reach' is a setting, on by default")

	# 1. out in the open, nothing near: no arc
	clear_foes(); p.swing = 0.0; p.lswing = 0.0; F.arc_a = 0.0
	ticks(F, 40)
	check(not shown(F), "no arc while exploring with nothing near")

	# 2. a foe comes for you: it fades in
	var fm: Dictionary = DB.MONS.filter(func(m): return not m.get("boss", false) and m.body != "spawner")[0]
	var A: Vector3 = p.aim_dir()
	var fe = g.spawn(fm, p.x + A.x * 4.0, p.z + A.z * 4.0); fe.aggro = true; fe.hp = 1e7; fe.max_hp = 1e7
	F._arc_tick(0.05); var a1: float = F.arc_a
	check(shown(F) and a1 < 1.0, "an awake foe near you: the arc starts to show, not at once in full")
	ticks(F, 6)
	check(shown(F) and F.arc_a >= 1.0, "it has faded in")
	var alpha: float = (F.arc.material_override as StandardMaterial3D).albedo_color.a
	check(alpha > 0.0 and alpha <= 0.6, "faint even at full strength (alpha %.2f)" % alpha)
	var b0: int = F.arc_builds; var x0: float = F.arc_line[0].x
	ticks(F, 5)
	check(F.arc_builds == b0, "standing still it isn't rebuilt every frame")
	p.x += 0.5; ticks(F, 1)
	check(F.arc_builds == b0 + 1 and absf(F.arc_line[0].x - x0 - 0.5) < 0.01, "a step and it follows you")
	p.x -= 0.5; ticks(F, 1)
	fe.dormant = true; ticks(F, 2)
	check(F.arc_a < 1.0, "a dormant foe doesn't count")
	fe.dormant = false; ticks(F, 6)

	# 3. the foe goes: it fades out and hides
	g.enemies.erase(fe); fe.queue_free()
	F._arc_tick(0.05)
	check(shown(F) and F.arc_a < 1.0, "the foe gone: it fades rather than vanishing")
	ticks(F, int(ceil((fo + 0.2) / 0.05)))
	check(not shown(F), "and is gone within fade_out_s")

	# 4. a swing with nothing near: it shows for linger_s
	p.swing = 0.25; F._arc_tick(0.05); p.swing = 0.0
	ticks(F, 4)
	check(shown(F), "just after a swing it shows")
	ticks(F, int(ceil((ln + fo + 0.3) / 0.05)))
	check(not shown(F), "and goes after linger_s with nothing near")

	# 5. never while swimming, riding, in a boat or with a page open
	fe = g.spawn(fm, p.x + A.x * 3.0, p.z + A.z * 3.0); fe.aggro = true; fe.hp = 1e7; fe.max_hp = 1e7
	ticks(F, 8)
	check(shown(F), "(a foe near again: shown)")
	p.swim = true; ticks(F, int(ceil((fo + 0.2) / 0.05)))
	check(not shown(F), "hidden while you swim")
	p.swim = false; ticks(F, 8)
	g.mounts.ride = {"fake": true}
	ticks(F, int(ceil((fo + 0.2) / 0.05)))
	var ride_hidden := not shown(F)
	g.mounts.ride = {}
	check(ride_hidden, "hidden while you ride")
	ticks(F, 8)
	g.transport.boat = {"fake": true}
	ticks(F, int(ceil((fo + 0.2) / 0.05)))
	var boat_hidden := not shown(F)
	g.transport.boat = {}
	check(boat_hidden, "hidden in a boat or coach")
	ticks(F, 8)
	var inv_was: bool = g.inv.visible
	g.inv.visible = true
	ticks(F, int(ceil((fo + 0.2) / 0.05)))
	var page_hidden := not shown(F)
	g.inv.visible = inv_was
	check(page_hidden, "hidden while a page (the pack) is open")
	ticks(F, 8)
	check(shown(F), "(and back when it closes)")

	# 6. not for a bow, and not with the setting off
	p.weapons[p.cur] = bow; ticks(F, 2)
	check(not shown(F), "a ranged weapon has no reach arc")
	p.weapons[p.cur] = sword; ticks(F, 8)
	Settings.S["reach"] = false; ticks(F, int(ceil((fo + 0.2) / 0.05)))
	check(not shown(F), "the setting turns it off")
	Settings.S["reach"] = true; ticks(F, 8)
	check(shown(F), "(and back on)")

	# 7. it lies on the ground, also on a slope: find a slope near you
	var best := Vector3(p.x, 0, p.z); var spread := -1.0
	for i in 400:
		var tx: float = p.x + float(i % 20) * 7.0 - 70.0; var tz: float = p.z + float(i / 20) * 7.0 - 70.0
		if g.wild.in_water(tx, tz): continue
		var s := absf(Wild.gy(tx + 1.7, tz) - Wild.gy(tx - 1.7, tz)) + absf(Wild.gy(tx, tz + 1.7) - Wild.gy(tx, tz - 1.7))
		if s > spread: spread = s; best = Vector3(tx, 0, tz)
	p.x = best.x; p.z = best.z
	fe.x = p.x + A.x * 3.0; fe.z = p.z + A.z * 3.0
	ticks(F, 4)
	var worst := 0.0; var lo := 1e9; var hi := -1e9
	for v in F.arc_line:
		worst = maxf(worst, absf(v.y - (Wild.gy(v.x, v.z) + CombatFeel.num("reach_arc.lift", 0.04))))
		lo = minf(lo, v.y); hi = maxf(hi, v.y)
	print("  slope: arc rises %.2f m along its length" % (hi - lo))
	check(F.arc_line.size() == Final.ARC_N + 1 and worst < 0.01, "every point of the arc sits on the ground (off by %.3f m)" % worst)
	check(hi - lo > 0.05, "(the spot found is a slope)")

	g.enemies.erase(fe); fe.queue_free()
	Settings.S["reach"] = keep_reach
	print("REACHARCTEST " + ("OK" if fails == 0 else "FAILED") + " (%d failed)" % fails)
	get_tree().quit()
