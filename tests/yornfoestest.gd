extends Node
## The fights of the six Great Beasts (data/foes: name_thornmaw, big_gb_*). Each finds its own table, and the Chasm Leviathan and Nyx keep
## theirs; each has an answer for whoever stands before it, keeps off, rolls too early or gets behind it, and keeps two attacks and longer
## combinations for its second half; every row, begun as near and as far off as it may be, hurts whoever stands still, at its moment and not
## before. And three things a row may say since: from how far off a table attacks ("far"), that a flier hovers and comes down for its blow
## ("hover"), where a mouth lies ("mouth"). Run: -- --yornfoestest (FOES=Strider,.. only these)
const Foe := preload("res://tests/foemon.gd")
const DT := 1.0 / 60.0
const MID := Vector2(38.5, 38.5)   # the middle of an open hall 72 m wide
var g
var p
var fails := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func step() -> void:
	g.time += DT; p.inv = maxf(0.0, p.inv - DT); p.hp = p.max_hp
	g.strikes._ask_t = 9.0
	g.strikes.tick(DT); g.mind.tick(DT)
	for e in g.enemies.duplicate():
		e.tick(DT, g)
		if e.look: e.look.process_mode = Node.PROCESS_MODE_DISABLED; e.look._process(DT); e.look.anim.advance(DT)   # (its body goes with the steps, not with the frames: a shot leaves its mouth where the mouth then is)
	g._tick_eshots(DT); g._tick_hazards(DT); g.kit.tick(DT)


## one of them d metres before you (from middle to middle), awake, turned this many degrees away from you
func foe(nm: String, d: float, turn := 0.0):
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	for h in g.hazards.duplicate(): h.mesh.queue_free(); g.hazards.erase(h)
	for s in g.eshots.duplicate(): s.mesh.queue_free(); g.eshots.erase(s)
	g.strikes.kinds.clear(); g.strikes.force = ""
	p.x = MID.x; p.z = MID.y; p.yaw = 0.0; p.inv = 0.0; p.jy = 0.0; p.slow_t = 0.0; p.burn = 0.0; p.pT = 0.0; p.max_hp = 1e6; p.hp = 1e6
	var e = Foe.put(g, "name:" + nm, p.x, p.z - d, 70)
	e.x = p.x; e.z = p.z - d; e.dormant = false; e.no_token = false; e.aggro = true; e.max_hp = 1e9; e.hp = 1e9
	e.yaw = atan2(p.x - e.x, p.z - e.z) + deg_to_rad(turn); e.yaw_v = 0.0; e.cd = 99.0
	g.mind.sense(e, 0.0, d, true)
	return e


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5); g.new_game(5)
	for i in 2: await get_tree().process_frame
	p = g.player; g.talk_ui.no_intros = true; g.feel.dodge_cd = 1e9
	g.leave_town(3)
	for i in 3: await get_tree().process_frame
	g.set_process(false); g.set_physics_process(false)
	g.dun.custom(76, Rect2i(2, 2, 72, 72), [], Vector2i(73, 73)); g.extras.traps.clear()
	seed(7)
	var only := OS.get_environment("FOES").split(",", false)
	for file in Foe.OUT:
		var nm := str(Foe.OUT[file])
		if not YornWar.D().beasts.has(nm.to_lower()) or not (only.is_empty() or nm in only): continue
		whole(nm, file); await lands(nm, file)
	others(); far_off(); hovers(); mouth()
	print("YORNFOESTEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)


func whole(nm: String, file: String) -> void:
	var m := YornBeasts.mon(nm.to_lower()); var e = foe(nm, 6.0)
	check(e.m.name == m.name and e.sk_row == Strikes.table(file) and Strikes.file_of("name_" + str(m.name)) == file or e.sk_row == Strikes.table(file) and "big_" + str(e.look.id) == file, "%s fights by its own table, %s" % [m.name, file])
	var U := {}; var late := 0; var links := 0; var out: Array = []
	for q in e.sk_row.attacks:
		for u in q.get("use", []): U[u] = true
		if int(q.get("phase", 1)) > 1: late += 1
		for n in q.get("next", []): if n.size() > 2: links += 1
		if float(q.range[1]) > float(e.sk_row.far) - 2.0 and float(q.get("weight", 1.0)) > 0.0: out.append(q.name)   # (its skin is two metres from its middle)
	check(U.has_all(["quick", "delayed", "gap", "ranged", "around"]), "%s: a quick blow, a delayed one, one that closes in, one from afar and one round it or behind it" % nm)
	check(late >= 2 and links >= 1 and e.sk_row.has("phase"), "%s: %d attacks and %d links of its combinations wait for its second half" % [nm, late, links])
	check(out.is_empty(), "%s: no row waits for you farther off than it attacks from (%.0f m) %s" % [nm, e.sk_row.far, out if not out.is_empty() else ""])


func lands(nm: String, file: String) -> void:
	var bad: Array = []; var n := 0
	for q in Strikes.table(file).attacks:
		if str(q.get("kind", "")) in ["call", "blink"]: continue
		if q.has("you"):   # a ring round you spares whoever stands still: what comes after it comes in the middle
			if q.get("next", []).is_empty(): bad.append("%s: nothing comes in the middle of its ring" % q.name)
			continue
		await get_tree().process_frame
		var A = q.get("angle", 50.0); var turn: float = 0.5 * (float(A[0]) + float(A[1])) if A is Array else 0.0
		for s in [maxf(0.45, float(q.range[0])), float(q.range[1])]:
			var e = foe(nm, 1.92 + s, turn)
			if not g.strikes.begin(e, q): bad.append("%s would not begin" % q.name); continue
			e.sk_went = true   # (this one alone, not what may follow it)
			var t := 0.0; var T := 0.0; var at := -1.0
			while t < 9.0 and at < 0.0 and not (e.sk_ph <= 0 and g.eshots.is_empty() and g.strikes.kinds.live.is_empty() and g.hazards.is_empty()):
				step(); t += DT; e.cd = 99.0
				if e.sk_ph == 1: T = maxf(T, e.sk_T)
				if p.hp < p.max_hp - 0.0001: at = t
			n += 1
			if at < 0.0: bad.append("%s from %.1f m never finds whoever stands still" % [q.name, s])
			elif at < T - 0.03 or T < 0.45: bad.append("%s from %.1f m hurts at %.2f s, its moment is %.2f" % [q.name, s, at, T])
	check(bad.is_empty(), "%s: every blow finds whoever stands still, from its nearest and its farthest, at its moment and not before (%d tried) %s" % [nm, n, bad if not bad.is_empty() else ""])


func others() -> void:
	for file in ["big_gb_thornmaw", "name_nyx_the_starless"]:
		var e = Foe.put(g, Foe.who(g, file), p.x + 5.0, p.z, 70)
		check(e != null and e.sk_row == Strikes.table(file), "%s still fights by %s" % [e.m.name if e != null else "?", file])


## one that attacks from afar begins at 13.4 m, one whose table says nothing waits until you are within ten
func far_off() -> void:
	for nm in ["Strider", "Leviathan"]:
		var e = foe(nm, 13.4); e.spd = 0.0; e.cd = 0.0
		var begun := false
		for i in 600: step(); begun = begun or e.sk_ph > 0
		check(begun == (nm == "Strider"), "%s, 13.4 m from you, %s" % [nm, "attacks" if nm == "Strider" else "does not attack yet"])


func hovers() -> void:
	var e = foe("Glasswing", 4.6)
	for i in 150: step()
	var up: float = e.look._hov
	g.strikes.begin(e, Strikes.find(e.sk_row, "bite"))
	while e.sk_t < e.sk_T: step()
	check(up > 2.5 and e.look._hov == 0.0 and e.sk_ph > 0, "Glasswing hovers between its blows (%.1f) and is on its feet for one (%.1f)" % [up, e.look._hov])


func mouth() -> void:
	var e = foe("Strider", 8.0); step(); step()
	var m := AttackFx.muzzle(e); var ahead := Vector2(m.x - e.x, m.z - e.z).dot(Vector2(sin(e.yaw), cos(e.yaw)))
	check(ahead > 3.4 and ahead < 5.0 and m.y > 5.0 and m.y < 7.5, "the Strider's fire leaves the end of its neck: %.1f m ahead of it, %.1f m up" % [ahead, m.y])
