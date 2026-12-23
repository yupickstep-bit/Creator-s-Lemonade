extends Node
## townsfolk bodies and their animation, and the first-person hands per weapon. Run: -- --bodytest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	var p = g.player
	var keepers: Array = g.town.stations.filter(func(s): return s.get("node") is Folk)
	check(keepers.size() >= 8, "Aldmoor's keepers have bodies (%d)" % keepers.size())
	var f: Folk = keepers[0].node
	# the art pack's rigged people (Batch 3): one skeleton, the body's own clips
	check(keepers.all(func(s): return s.node.model != null and s.node.anim != null), "every keeper is drawn with the pack's rigged body")
	var sk: Skeleton3D = f.model.find_children("*", "Skeleton3D", true, false)[0]
	for b in ["hips", "spine", "head", "upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R", "thigh.L", "thigh.R", "shin.L", "shin.R"]:
		if sk.find_bone(b) < 0: check(false, "bone " + b)
	check(sk.get_bone_count() >= 20, "a full skeleton (%d bones)" % sk.get_bone_count())
	for c in ["idle", "walk", "run", "talk", "wave", "attack_slash", "rider_idle"]:
		if not f.anim.has_animation(c): check(false, "clip " + c)
	check(f.find_children("*", "BoxMesh", true, false).is_empty() and f.parts.is_empty(), "no box figure left on a keeper")
	var king = g.town.stations.filter(func(s): return s.key == "king")[0].node
	check(king.get_child_count() > 0 and king.position.y > 0.2, "King Aldric stands on his dais")
	check(king.model.find_child("slot_head", true, false) != null, "and wears his crown")
	var fl: Array = g.people.list.filter(func(o): return o.fid == "wren")
	check(not fl.is_empty() and fl[0].node.model.get_meta("sex", "") == "male", "Wren, the forge's lad, keeps his own look on a man's body")
	# walking plays the walk; standing still, the idle
	var w := Folk.make("villager", "", "", 1.0, 41); add_child(w)
	w.position = Vector3(0, 0, 0)
	for i in 30:
		w.position.x += 0.3
		await get_tree().process_frame
	check(w.walk > 0.3 and w.anim.current_animation in ["walk", "run"], "walking plays the walk (walk %.2f, %s)" % [w.walk, w.anim.current_animation])
	var wsk: Skeleton3D = w.model.find_children("*", "Skeleton3D", true, false)[0]
	var th := wsk.find_bone("thigh.L")
	var q0 := wsk.get_bone_pose_rotation(th)
	var swing := 0.0
	for i in 8:
		w.anim.advance(0.1); swing = maxf(swing, wsk.get_bone_pose_rotation(th).angle_to(q0))
	check(swing > 0.1, "and it swings the legs (%.2f rad)" % swing)
	for i in 60: await get_tree().process_frame
	check(w.walk < 0.2 and w.anim.current_animation in ["idle", "talk"], "standing still, it idles")
	# a wave when you come close
	w.player_ref = p; p.x = w.position.x + 1.0; p.z = w.position.z
	var waved := false
	for i in 400:
		await get_tree().process_frame
		if w.wave_t > 0.0: waved = true; break
	# lively folk (task #45) greet from their role's pool (a wave, a nod, a small wave, a curtsy)
	var greets: Array = ["wave"] if w.motion == null else FolkMotion.arr("roles.%s.greet" % w.motion.role) + FolkMotion.arr("roles.%s.greet_f" % w.motion.role) + ["folk/greet_nod"]
	check(waved and w.anim.current_animation in greets, "it greets you when you come close (%s)" % w.anim.current_animation)
	w.attack()
	await get_tree().process_frame
	check(w.atk_t > 0.0 and w.anim.current_animation.begins_with("attack"), "it can swing")
	# shared meshes: two people share the body's mesh
	var w2 := Folk.make("villager", "", "", 1.0, 41); add_child(w2)
	var m1: Mesh = (w.model.get_meta("body") as MeshInstance3D).mesh
	var m2: Mesh = (w2.model.get_meta("body") as MeshInstance3D).mesh
	check(m1 == m2, "meshes are shared between people")
	# a guard carries a spear; the old box body still stands in if the pack can't be used
	var gd := Folk.make("guard", "", "", 1.0, 3); add_child(gd)
	check(gd.model.find_child("held", true, false) != null, "a guard holds his spear")
	Folk.use_pack = false
	var old := Folk.make("villager"); add_child(old)
	Folk.use_pack = true
	check(old.model == null and old.parts.size() >= 11, "without the pack: the old jointed box body")
	# your own body in your gear (third person, the worn-gear picture)
	var lk: Dictionary = p.gear_look()
	lk.arm = {"chest": "plate", "head": "greathelm", "off": "kiteshield"}
	var me := Folk.make_dressed(lk, 11); add_child(me)
	check(me.model != null and me.model.find_child("slot_chest", true, false) != null and me.model.find_child("slot_head", true, false) != null and me.model.find_child("slot_shield", true, false) != null, "your worn armour shows on your body")
	check(Folk.armour_id({"cat": "arm", "bases": ["fchest_H"], "forged": {"bp": "gothic"}}) == "f_gothic" and Folk.armour_id({"cat": "arm", "bases": ["aegis"]}) == "aegis", "forged and found armour have worn models")
	# the first-person hands
	var fams := {}
	for pat in ["slash", "spear", "bow", "bolt", "hammer", "dagger"]:
		var wp := DB.make_weapon(DB.WEAPONS.filter(func(x): return x.pat == pat)[0], 1)
		p.weapons[p.cur] = wp
		g._update_view_model(0.016)
		# the original's model when there is one, the block weapon otherwise: either way the family's hand holds it
		var vis: Array = g.vm_parts.W.keys().filter(func(k): return g.vm_parts.W[k].visible).map(func(k): return str(k))
		if g.vm_parts.bow.visible: vis.append("bow")
		if g.vm_parts.has("real") and is_instance_valid(g.vm_parts.real): vis = [g.vm_fam]
		fams[pat] = vis
	check(fams.slash == ["sword"] and fams.spear == ["spear"] and fams.bow == ["bow"] and fams.bolt == ["staff"] and fams.hammer == ["hammer"], "each weapon shows in hand: %s" % [fams])
	p.weapons[p.cur] = DB.make_weapon(DB.WEAPONS.filter(func(x): return x.pat == "slash")[0], 1)
	g._update_view_model(0.016)
	var r0: Vector3 = g.vm_parts.rh.rotation
	p.swing = 0.15
	g._update_view_model(0.016)
	p.swing = 0.075   # half way through the blow (its first frame starts from the guard, so the hand never jumps)
	g._update_view_model(0.016)
	check(g.vm_parts.rh.rotation.distance_to(r0) > 0.3, "the hand swings with the attack")
	# kingdoms and camps use bodies too
	g.enter_wild()
	var k: Dictionary = Realms.K.thornwood
	p.x = k.x + 0.5; p.z = k.z + 5.5
	for i in 30: await get_tree().process_frame
	check(g.realm_world.guards.all(func(q): return q.node is Folk and q.node.model != null), "the kingdom's people have bodies (%d)" % g.realm_world.guards.size())
	var C: Dictionary = Realms.camps[0]
	p.x = C.x + 0.5; p.z = C.z + 12.5
	for i in 30: await get_tree().process_frame
	check(g.shattered.allies.size() > 0 and g.shattered.allies.all(func(a): return a.node is Folk and a.node.model != null), "the warlords' soldiers too")
	print("BODYTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
