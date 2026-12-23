extends Node
## The huge things' new models (MegaArt, data/mega.json): every model loads with its parts and painted surfaces, and
## every system that draws a huge thing now builds it from its new model: the Vast, the Colossus, Anelse and the God
## Dragons' nests, the Chained King, Orrin's Silence. Run: -- --megatest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func meshes(n: Node) -> int:
	var c := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh != null: c += 1
	return c


func textured(n: Node) -> bool:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var M := mi as MeshInstance3D
		if M.mesh == null: continue
		for i in M.mesh.get_surface_count():
			var m = M.get_surface_override_material(i)
			if m == null: m = M.material_override
			if m is StandardMaterial3D and (m as StandardMaterial3D).albedo_texture != null: return true
	return false


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var D := MegaArt.data()
	check(MegaArt.on(), "data/mega.json is on")
	# every model, its parts, and the painted sets
	for id in D.models:
		var n := MegaArt.scene(id)
		var parts: Array = D.models[id].parts
		var miss: Array = parts.filter(func(p): return n == null or MegaArt.part(n, p) == null)
		check(n != null and miss.is_empty() and meshes(n) >= 1, "%s loads with its parts %s%s" % [id, parts, "" if miss.is_empty() else " (missing %s)" % [miss]])
		if n != null:
			# every surface names its slot: a file written without names falls back to plain stone all over
			var bad: Array = []
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				for i in ((mi as MeshInstance3D).mesh.get_surface_count() if (mi as MeshInstance3D).mesh != null else 0):
					var sm := (mi as MeshInstance3D).mesh.surface_get_material(i)
					var sl := sm.resource_name if sm != null else ""
					if not D.slots.has(sl) and not (id == "colossus" and sl in ["body", "wing", "eye"]): bad.append(sl)
			check(bad.is_empty(), "%s's surfaces name their slots%s" % [id, "" if bad.is_empty() else " (bad: %s)" % [bad]])
			MegaArt.dress(n, id)
			check(textured(n), "%s wears painted surfaces" % id)
			n.free()
	for s in D.sets:
		var m := MegaArt.mat(s, 1.0)
		check(m.albedo_texture != null and m.normal_texture != null and m.roughness_texture != null, "the %s surface has its maps" % s)
	# the Vast
	var V: Vast = g.vast
	for id in ["walkers", "ribs", "sword", "face", "sleeper", "whale", "deep"]:
		var n := V.model(id)
		check(n.has_meta("mega") and textured(n), "the Vast: %s is the new model" % id)
		if id == "walkers":
			var legs: Array = n.get_meta("legs"); var arms: Array = n.get_meta("arms")
			check(legs.size() == 2 and arms.size() == 2 and legs.all(func(l): return l != null) and arms.all(func(a): return a != null)
				and is_equal_approx(legs[0].position.x, -0.2) and is_equal_approx(arms[1].position.y, 1.82), "the Wanderers' legs and arms turn at their old pivots")
		if id == "face":
			var lids: Array = n.get_meta("lids")
			check(lids.size() == 2 and lids[0] != null and lids[0].position.distance_to(Vector3(-0.5, 0.68, 0.66)) < 0.01, "Ommorak's lids open from their old hinges")
		n.free()
	var eye := V.model("eye")
	check(not eye.has_meta("mega") and eye.has_meta("pupil"), "the Rift-Eye keeps its painted face")
	eye.free()
	# the Colossus: every waking tier
	var X: Extras = g.extras
	for t in [1, 5, 9, 10]:   # (at 9 every part is awake and there is none to crack next: it had no body on floor 90)
		var B: Dictionary = X._colo_build(t)
		var P: Dictionary = B.P
		var ok: bool = B.g.has_meta("mega") and P.has("legR") and P.has("armL") and P.has("head") and P.has("core") and P.has("light")
		ok = ok and is_equal_approx(P.up.position.y, 2.6) and P.armR.position.distance_to(Vector3(-2.45, 2.75, 0)) < 0.01
		var arm_m: Material = (P.armR as MeshInstance3D).get_surface_override_material(0)
		var head_m: Material = (P.head as MeshInstance3D).get_surface_override_material(0)
		ok = ok and arm_m.resource_name == ("mega_flesh" if t >= 2 else "mega_crack") and head_m.resource_name == ("mega_flesh" if t >= 9 else "mega_stone")
		check(ok and (P.has("wings") == (t >= 10)), "the Colossus, tier %d: new model, parts at their pivots, woken parts are flesh" % t)
		if t >= 10: check(P.wings.all(func(w): return w.get_surface_override_material(0) != null and w.get_surface_override_material(1).resource_name == "mega_flesh"), "its wings are dark skin on bones of flesh (they stayed the model's plain white)")
		B.g.free()
	for st in ["crack", "flesh"]:   # a glow map is multiplied, never added to white (the floor-10 Colossus's arm was a bright white slit)
		var gm := MegaArt.mat(st, 0.35)
		check(not gm.emission_enabled or gm.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY, "the %s set glows only where its map says" % st)
	# the Wyrmreach
	var W: Wyrm = g.wyrm
	Wyrm.ensure()
	var an: Node3D = W._build(Wyrm.poi("anelse"))
	var ang := an.get_node_or_null("angel")
	check(ang != null and ang.has_meta("mega") and textured(ang), "Anelse is the carved angel")
	an.free()
	var ns: Node3D = W._build(Wyrm.poi("gnest", "time"))
	var spikes := ns.find_children("*", "MeshInstance3D", false, false).filter(func(mi): return (mi as MeshInstance3D).mesh == MegaArt.mesh_of("nest_spike", "nest_spike"))
	check(spikes.size() == 16, "a God Dragon's nest: sixteen carved spikes")
	ns.free()
	# the Chained King
	var Kg: King = g.king
	var kb := Kg._king_model()
	check(kb.has_meta("mega") and kb.get_node_or_null("head") != null and textured(kb), "the Chained King is the new model, his head still turns")
	kb.free()
	if King.K.is_empty(): Wyrm.ensure()
	g.enter_wild(); await frames(3)
	var near: Node3D = Kg._build_near()
	check(near.find_children("*", "Node3D", false, false).filter(func(c): return c.has_meta("mega")).size() == 6, "his six pillars are the new model")
	near.free()
	# Orrin's Silence
	var O: Orrin = g.orrin
	var kinds := {}
	for m in Orrin.marks():
		var key: String = str(m.k) + (":fallen" if m.get("fallen", false) else "") + (":gap" if m.get("gap", false) else "")
		if kinds.has(key): continue
		var A: Dictionary = O._build(m)
		kinds[key] = A.node.get_child(0).has_meta("mega") and A.mat.albedo_texture != null
		A.node.free()
	check(kinds.size() >= 10 and kinds.values().all(func(v): return v), "every wonder of Orrin's Silence is a new model %s" % [kinds])
	var sd: Dictionary = O._strider(0)
	check(sd.node.has_meta("mega") and sd.legs.size() == 4 and sd.legs.all(func(l): return l != null), "a Strider: new model, four legs that swing")
	sd.node.free()
	var wh: Dictionary = O._whale(0)
	check(wh.node.get_child(0).has_meta("mega"), "a skywhale: new model")
	wh.node.free()
	var bk: Node3D = O._back_mesh(Orrin.backs()[0])
	check(bk.has_meta("mega"), "a Stoneback: new model")
	bk.free()
	# close to: a finer layer on the big stone that is gone in its small mip levels, and things to read at the foot
	var nm := MegaArt.mat("sand", 0.1, Color.WHITE, 5.0); var nt := MegaArt.near_tex("sand")
	var far_px := Color.WHITE
	if nt != null:
		var im := nt.get_image()
		var by := im.get_data(); var at0 := im.get_mipmap_offset(6); far_px = Color8(by[at0], by[at0 + 1], by[at0 + 2], by[at0 + 3])
	check(nt == null or (nm.detail_enabled and far_px.a < 0.01 and far_px.r > 0.99), "the close-up layer is on the big stone and fades to nothing with distance (%s)" % [far_px if nt != null else "no pictures here"])
	var K0: Dictionary = g.king.K; var t0 := Time.get_ticks_msec()
	var nn: Node3D = g.king._build_near(); var ms := Time.get_ticks_msec() - t0
	var cnt := {}; var off := 0
	for mi: MultiMeshInstance3D in nn.find_children("foot_*", "MultiMeshInstance3D", true, false):
		var w := str(mi.name).trim_prefix("foot_").rstrip("0123456789"); cnt[w] = int(cnt.get(w, 0)) + mi.multimesh.instance_count
		for i in mi.multimesh.instance_count:
			var o := mi.position + mi.multimesh.get_instance_transform(i).origin; var up := o.y - Wild.gy(o.x, o.z)
			if up < 0.5 or up > 9.5: off += 1
	check(cnt.size() == 3 and cnt.values().min() > 20 and off == 0, "carved panels, chain and armour round the Chained King's foot, at the height of the land there %s, %d off it (%d ms)" % [cnt, off, ms])
	nn.free()
	var sm: Dictionary = Orrin.marks().filter(func(m): return m.k == "statue" and not m.fallen)[0]
	var SA: Dictionary = O._build(sm); t0 = Time.get_ticks_msec(); O._foot_of(SA)
	check(SA.foot > 20, "and round a statue of the Standing Court (%d panels, %d ms)" % [SA.foot, Time.get_ticks_msec() - t0])
	SA.node.free()
	# off switch: the old builds still work
	MegaArt.D["on"] = false
	var old := V.model("walkers")
	check(not old.has_meta("mega") and old.has_meta("legs"), "with mega.json off, the old block builds come back")
	old.free()
	MegaArt.D["on"] = true
	Saves.delete_slot(5)
	print("MEGATEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
