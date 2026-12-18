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
	for k in ["hips", "spine", "head", "sh_l", "sh_r", "el_l", "el_r", "hip_l", "hip_r", "kn_l", "kn_r"]:
		if not f.parts.has(k): check(false, "joint " + k)
	check(f.parts.size() >= 11, "a jointed rig (%d joints)" % f.parts.size())
	var king = g.town.stations.filter(func(s): return s.key == "king")[0].node
	check(king.get_child_count() > 0 and king.position.y > 0.2, "King Aldric stands on his dais")
	# walking makes the legs move
	var w := Folk.make("villager"); add_child(w)
	w.position = Vector3(0, 0, 0)
	for i in 30:
		w.position.x += 0.3
		await get_tree().process_frame
	check(w.walk > 0.3 and abs(w.parts.hip_l.rotation.x) + abs(w.parts.hip_r.rotation.x) > 0.01, "walking swings the legs (walk %.2f)" % w.walk)
	for i in 60: await get_tree().process_frame
	check(w.walk < 0.2, "standing still, it idles")
	# a wave when you come close
	w.player_ref = p; p.x = w.position.x + 1.0; p.z = w.position.z
	var waved := false
	for i in 400:
		await get_tree().process_frame
		if w.wave_t > 0.0: waved = true; break
	check(waved, "it waves when you come close")
	w.attack()
	await get_tree().process_frame
	check(w.atk_t > 0.0, "it can swing")
	# shared meshes: two people share their boxes
	var w2 := Folk.make("villager"); add_child(w2)
	var m1: Mesh = (w.parts.hips.get_child(0) as MeshInstance3D).mesh
	var m2: Mesh = (w2.parts.hips.get_child(0) as MeshInstance3D).mesh
	check(m1 == m2, "meshes are shared between people")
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
	check(g.vm_parts.rh.rotation.distance_to(r0) > 0.3, "the hand swings with the attack")
	# kingdoms and camps use bodies too
	g.enter_wild()
	var k: Dictionary = Realms.K.thornwood
	p.x = k.x + 0.5; p.z = k.z + 5.5
	for i in 30: await get_tree().process_frame
	check(g.realm_world.guards.all(func(q): return q.node is Folk), "the kingdom's people have bodies (%d)" % g.realm_world.guards.size())
	var C: Dictionary = Realms.camps[0]
	p.x = C.x + 0.5; p.z = C.z + 12.5
	for i in 30: await get_tree().process_frame
	check(g.shattered.allies.size() > 0 and g.shattered.allies.all(func(a): return a.node is Folk), "the princes' soldiers too")
	print("BODYTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
