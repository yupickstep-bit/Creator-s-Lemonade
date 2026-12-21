extends Node
## The architecture pass (ArchKit, data/arch.json, assets/models/arch): every piece builds at every quality setting
## (potato, light, full, high) without errors: houses in each kingdom's style (closed, open and stone keeps), a dungeon
## floor's stonework (and a broken wall takes its trim with it), a kingdom's towers, gates, walls and kerbed streets,
## Aldmoor's walls, and the wild places' kit. Potato draws less than Ultra; nothing changes a wall, a tile or a solid.
## Run: -- --archtest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func count(n: Node) -> int:
	var c := 0
	for m in n.find_children("*", "GeometryInstance3D", true, false):
		if m is MultiMeshInstance3D: c += (m as MultiMeshInstance3D).multimesh.instance_count
		else: c += 1
	return c


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(4)
	g.new_game(4)
	Realms.ensure()
	var old_q = Settings.val("quality")
	var D := ArchKit.data()
	check(D.styles.size() >= 6 and D.levels.size() == 4, "arch.json: %d styles, %d quality levels" % [D.styles.size(), D.levels.size()])
	for id in ["col_base", "col_shaft", "col_cap", "arch_round", "arch_pointed", "cornice", "plinth", "quoin", "win_frame", "dormer", "finial",
			"cap_cone", "cap_dome", "cap_pyramid", "battlement", "merlon", "buttress"]:
		check(ArchKit.raw_mesh(id) != null, "model %s loads" % id)
	var totals := {}
	for q in ["potato", "light", "full", "high"]:
		Settings.S.quality = q
		var root := Node3D.new(); add_child(root)
		# houses: each style, closed (with storeys and dormers), open (a shop) and a stone keep
		var hn := Node3D.new(); root.add_child(hn)
		var i := 0
		for sid in D.styles:
			HouseKit.build(hn, i * 14.0, 0.0, 9.0, 6.0, 0.0, {"style": sid, "door": "s", "roof": Color("#8a3a22")})
			HouseKit.build(hn, i * 14.0, 10.0, 7.0, 5.0, 0.0, {"style": sid, "door": "e", "hollow": true})
			HouseKit.build(hn, i * 14.0, 20.0, 12.0, 7.0, 0.0, {"style": sid, "door": "s", "stone": true, "h": 4.2, "rise": 2.8, "chimney": false})
			i += 1
		check(hn.get_child_count() == D.styles.size() * 3, "%s: %d houses built in every style" % [q, hn.get_child_count()])
		# a dungeon floor: the map is the same before and after; a broken wall takes its trim
		var dn := Dungeon.new(); root.add_child(dn)
		seed(77); dn.generate(); dn.compute_doors()
		var map0 := dn.map.duplicate()
		dn.build(DB.biome_of(3))
		check(dn.map == map0, "%s: the dungeon's walls are unchanged by its stonework" % q)
		check(not dn.trim_at.is_empty(), "%s: skirting on the dungeon's walls (%d walls)" % [q, dn.trim_at.size()])
		var key: int = dn.trim_at.keys()[0]
		var tr: Array = dn.trim_at[key][0]
		dn.break_wall(key % dn.N, key / dn.N)
		check(tr[0] is MultiMesh and not dn.trim_at.has(key) and dn.map[key] == 0, "%s: a broken wall's trim goes with it" % q)
		# a kingdom: towers, gate arches, merlons, buttresses, streets
		var kn := Node3D.new(); root.add_child(kn)
		for kid in ["thornwood", "frosthelm", "cindergate", "lumenspire", "sandhaven"]:
			var k: Dictionary = Realms.K[kid]
			ArchKit.kingdom(kn, k, ArchKit.style(kid))
			ArchKit.tower(kn, Vector3(k.x - 7.5, 0, k.z0 + 4.5), 1.5, 7.5, ArchKit.style(kid), true)
			ArchKit.gate_arch(kn, Vector3(k.x + 0.5, 0, k.z0 + 0.5), 3.0, 1.0, 0.0, ArchKit.style(kid))
		check(kn.get_child_count() > 0, "%s: the kingdoms' walls, gates and streets build" % q)
		# Aldmoor's walls
		var an := Node3D.new(); root.add_child(an)
		ArchKit.aldmoor(an, 40)
		check(an.get_child_count() > 0, "%s: Aldmoor's towers and mouldings build" % q)
		# the wild places' kit: the same solids with and without the detail
		var sv := 0; var same := true
		for t in ["r_temple", "r_library", "r_palace", "t_watch", "t_wizard", "t_prison", "r_village", "s_farm", "m_camp", "m_fort", "n_tree", "u_vault"]:
			var p := {"id": "x", "t": t, "x": 0, "z": 0, "land": "plains", "seed": 4242, "cond": "weathered", "name": "", "nf": 0, "rot": 0.0}
			var K = Structs.Kit.new(p, false)
			var Kd = Structs.Kit.new(p, true)
			if K.solid.keys() != Kd.solid.keys() or K.strips != Kd.strips or K.rooms.size() != Kd.rooms.size(): same = false
			sv += K.V.size()
		check(same, "%s: the wild places stand on the same solid tiles and thin walls" % q)
		totals[q] = count(root) + sv / 100
		print("  %s: %d pieces" % [q, totals[q]])
		root.free()
		await get_tree().process_frame
	check(totals.potato < totals.light and totals.light <= totals.full and totals.full <= totals.high, "more detail at each higher quality (%s)" % str(totals))
	# a real kingdom, built the game's way, and back
	Settings.S.quality = old_q
	g.realm_world.build("lumenspire")
	check(g.realm_world.built.has("lumenspire") and ArchKit.style_now == "", "Lumenspire builds in its own style and the style is put back")
	g.realm_world.unbuild("lumenspire")
	print("ARCHTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
