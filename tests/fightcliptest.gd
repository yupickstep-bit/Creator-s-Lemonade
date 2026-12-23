extends Node
## The monsters' fighting clips (data/fight_clips.json via FolkClips, one baked library a body in assets/anims/fight):
## every body on the people skeleton has them all, loops join, a blow is drawn back at "raise" and lands in front at "hit"
## with the hand at its fastest, nothing snaps, feet stay on the floor, steps cover the ground they say. Prints the cost.
## Run: -- --fightcliptest
var g
var fails := 0
const DT := 1.0 / 60.0
const BODIES := ["people:knight", "people:ghost", "people:cultist", "people:dknight", "goblin", "imp", "kobold", "gnome", "golem", "minotaur", "lich", "orc", "troll", "ogre", "demon", "skeleton"]
const WANTED := ["guard", "guard_shield", "guard_big", "step_f", "step_b", "step_l", "step_r", "stalk",
	"swipe_r", "swipe_l", "stab", "chop", "heavy_over", "heavy_side", "lunge", "leap_slam", "spin", "back_swing", "shove", "claw_two", "throw", "cast_up", "cast_ground",
	"stagger", "flinch_l", "flinch_r", "roar", "notice", "look", "taunt", "phase"]
const LEFT := ["shove"]                     # the left hand (or its shield) strikes
const BEHIND := {"back_swing": -1.0}        # which way the blow lands, if not in front
const DOWN := ["cast_ground"]               # driven into the ground at its feet, not out in front
const SNAP := 55.0                          # degrees a bone may turn in a 60th of a second
const GRIP := 60.0                          # degrees the weapon stands out of the hand's line in these clips, to the thumb's side


func check(ok: bool, what: String) -> void:
	if not ok or not what.begins_with("  "): print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var D: Dictionary = FolkClips.fight_data().clips
	for n in WANTED: check(D.has(n), "  %s is in data/fight_clips.json" % n)
	check(FolkClips.fight_def("fight/guard") == D.guard and FolkClips.fight_def("no such clip").is_empty(), "fight_def finds a clip by either name, {} for an unknown one")
	for n in D:
		var c: Dictionary = D[n]
		if c.has("raise"):
			var gap: float = c.hit - c.get("off", c.raise)
			check(c.raise < c.hit and c.hit < c.open and c.open < c.len and gap > 0.119 and gap < (0.5 if c.has("off") else 0.221), "  %s: raise %.2f hit %.2f open %.2f len %.2f" % [n, c.raise, c.hit, c.open, c.len])
	# what a body's first appearance costs, once the worker has read the libraries (while the title shows)
	var t1 := Time.get_ticks_msec()
	while FolkClips.fight_data().bodies.values().any(func(b): return ResourceLoader.load_threaded_get_status(FolkClips.FIGHTS % b) == ResourceLoader.THREAD_LOAD_IN_PROGRESS) and Time.get_ticks_msec() - t1 < 30000: await get_tree().process_frame
	print("FIGHTCLIPS read ahead: all there %.1f s after the start" % (Time.get_ticks_msec() / 1000.0))
	var cost: Array[float] = []
	for b in BODIES:
		var L := _look(b); if L == null: check(false, b + " builds"); continue
		var an := AnimationPlayer.new(); L.model.add_child(an)
		var t0 := Time.get_ticks_usec(); FolkClips.attach_fight(an, b); cost.append((Time.get_ticks_usec() - t0) / 1000.0)
		L.free()
	FolkClips._libs.clear(); cost.sort()
	var c0 := Time.get_ticks_usec(); var cold: AnimationLibrary = ResourceLoader.load(FolkClips.FIGHTS % "man", "", ResourceLoader.CACHE_MODE_IGNORE)
	print("FIGHTCLIPS cost: %.2f ms when a body appears, %.2f at most (read ahead on a worker); %.2f ms if it had to read its file then; %d clips" % [cost[cost.size() / 2], cost[-1], (Time.get_ticks_usec() - c0) / 1000.0, cold.get_animation_list().size()])
	check(cost[cost.size() / 2] < 4.0, "a body's first appearance costs under 4 ms")   # the middle one: a full machine stalls one now and then
	for b in BODIES: _body(b, D)
	print("FIGHTCLIPTEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(0 if fails == 0 else 1)


func _look(b: String) -> EnemyLook:
	var L := EnemyLook.new(); L.id = b
	if L._build({"s": 1.8, "body": b}): return L
	L.free(); return null


func _body(b: String, D: Dictionary) -> void:
	var L := _look(b); if L == null: return
	add_child(L); L.set_process(false)
	var an := L.anim; an.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if not an.has_animation_library("fight"): check(false, b + " has the fight library"); L.free(); return
	var S: Skeleton3D = L.model.find_children("*", "Skeleton3D", true, false)[0]
	var n0 := fails; var most := 0.0; var most_at := ""; var deep := 0.0; var deep_at := ""
	var I := {}
	for i in S.get_bone_count(): I[S.get_bone_name(i)] = i
	var rest := func(n: String) -> Vector3: return S.get_bone_global_rest(I[n]).origin
	var arm: float = rest.call("upper_arm.R").distance_to(rest.call("forearm.R")) + rest.call("forearm.R").distance_to(rest.call("hand.R"))
	var leg: float = rest.call("thigh.R").distance_to(rest.call("shin.R")) + rest.call("shin.R").distance_to(rest.call("foot.R"))
	var sole: float = 0.017 if b.begins_with("people:") else EnemyLook._measure(L.model).position.y
	# a point out along the weapon in the right fist (how MonsterGear holds it), for how the blow travels
	var fy: Vector3 = S.get_bone_rest(I["fingers.R"]).basis.y
	var along := Basis(Vector3.UP, -PI / 2.0 + atan2(-fy.z, fy.x) + deg_to_rad(14.0)) * Vector3(-sin(deg_to_rad(GRIP)), cos(deg_to_rad(GRIP)), 0) * arm
	# the heel and the tip of the toes, carried by their bones
	var soles: Array = []
	for sd in [".L", ".R"]:
		for w in [["foot" + sd, -0.055 * leg], ["toe" + sd, 0.075 * leg]]:
			var r: Transform3D = S.get_bone_global_rest(I[w[0]]); soles.append([I[w[0]], r.affine_inverse() * Vector3(r.origin.x, sole, r.origin.z + w[1])])
	for n in D:
		var c: Dictionary = D[n]; var cn: String = "fight/" + n
		if not an.has_animation(cn): check(false, "%s has %s" % [b, cn]); continue
		var L0: float = an.get_animation(cn).length
		check(absf(L0 - c.len) < 0.001 and (an.get_animation(cn).loop_mode == Animation.LOOP_LINEAR) == c.loop, "  %s %s: baked from this data" % [b, n])
		an.play(cn, 0.0)
		var steps := int(round(L0 / DT)); var was: Array = []; var first: Array = []; var hand: Array = []; var tip: Array = []; var chest: Array = []; var low: Array = []
		var hb: int = I["hand.L" if n in LEFT else "hand.R"]
		for k in steps + 1:
			an.seek(minf(k * DT, L0 - (0.00001 if c.loop else 0.0)), true)
			var now: Array = []
			for i in S.get_bone_count(): now.append(S.get_bone_global_pose(i))
			if was.is_empty(): first = now
			else:
				for i in now.size():
					var a := rad_to_deg((was[i] as Transform3D).basis.get_rotation_quaternion().angle_to((now[i] as Transform3D).basis.get_rotation_quaternion()))
					if a > most: most = a; most_at = "%s %.2f s %s" % [n, k * DT, S.get_bone_name(i)]
			was = now; hand.append((now[hb] as Transform3D).origin); chest.append((now[I["chest"]] as Transform3D).origin)
			tip.append(hand[-1] if n in LEFT else (now[hb] as Transform3D) * along)
			var f: Array = []
			for q in soles:
				var p: Vector3 = (now[q[0]] as Transform3D) * (q[1] as Vector3); f.append(p)
				if p.y - sole < deep: deep = p.y - sole; deep_at = "%s %.2f s" % [n, k * DT]
			low.append(f)
		if c.loop:
			var gap := 0.0
			for i in was.size(): gap = maxf(gap, rad_to_deg((was[i] as Transform3D).basis.get_rotation_quaternion().angle_to((first[i] as Transform3D).basis.get_rotation_quaternion())))
			check(gap < 1.0 and (was[I.hips] as Transform3D).origin.distance_to((first[I.hips] as Transform3D).origin) < 0.005 * leg, "  %s %s joins without a jump (%.2f deg)" % [b, n, gap])
		if c.has("raise"):
			var way: float = BEHIND.get(n, 1.0); var kr := int(round(c.raise / DT)); var kh := int(round(c.hit / DT))
			var need := 0.6 if n in LEFT else 1.2
			var from: float = (tip[kr].z - chest[kr].z) * way / arm; var to: Vector3 = tip[kh] - chest[kh]
			check(tip[kr].y - chest[kr].y > 0.9 * arm or (hand[kh].z - hand[kr].z) * way > 0.5 * arm or from < 0.4, "  %s %s: drawn back or up at the raise (its point %.2f forward; the hand goes %.2f, in arm lengths)" % [b, n, from, (hand[kh].z - hand[kr].z) * way / arm])
			if n in DOWN: check(hand[kh].y - sole < 0.45 * leg, "  %s %s: down by the floor at the hit (%.2f leg lengths)" % [b, n, (hand[kh].y - sole) / leg])
			else: check(to.z * way > need * arm, "  %s %s: well out in front at the hit (%.2f arm lengths)" % [b, n, to.z * way / arm])
			var v: Array = [0.0]
			for k in range(1, tip.size()): v.append((tip[k] as Vector3).distance_to(tip[k - 1]) / DT)
			var top: float = v.max(); var near := 0.0
			for k in range(maxi(1, kh - 2), mini(v.size(), kh + 3)): near = maxf(near, v[k])
			check(near > 0.9 * top, "  %s %s: fastest at the hit (%.1f of %.1f m/s)" % [b, n, near / arm * 0.58, top / arm * 0.58])
		if c.has("v"):
			# the ground a planted foot covers, against the speed the clip says
			var sum := 0.0; var cnt := 0; var way2 := Vector3(1, 0, 0) if n in ["step_l", "step_r"] else Vector3(0, 0, 1)
			for k in range(1, low.size()):
				for q in [0, 2]:
					if absf(low[k][q].y - sole) < 0.012 * leg and absf(low[k - 1][q].y - sole) < 0.012 * leg: sum += absf((low[k][q] - low[k - 1][q]).dot(way2)) / DT; cnt += 1
			var got := sum / maxf(1, cnt) / leg * 0.8253
			check(cnt > 6 and absf(got - c.v) < 0.12 * c.v, "  %s %s: planted feet cover %.2f m/s, it says %.2f" % [b, n, got, c.v])
	check(most < SNAP, "  %s: no bone snaps (%.0f deg in a frame at most: %s)" % [b, most, most_at])
	check(deep > -0.03 * leg / 0.8253, "  %s: feet stay out of the floor (%.1f cm: %s)" % [b, deep * 100.0, deep_at])
	check(fails == n0, "%s: %d clips; fastest turn %.0f deg a frame (%s), soles %.1f cm under at most (%s)" % [b, D.size(), most, most_at, -deep * 100.0, deep_at])
	L.free()
