extends Node
## Part 53: forged weapons show what they're made of, and the Forge shows a turning model of what you're making.
## Run: -- --forgemodeltest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	var p = g.player
	if not g.prog.has("lv"): g.prog.lv = {"L": 1, "a": {}}
	g.prog.lv.a.smith = 8
	p.coins = 100000
	p.mats = {"plains.ore.3": 8, "plains.wood.1": 4, "plains.hide.0": 4, "plains.ore.1": 8}
	var F := Forge.new_state(); F.bp = "arming"; F.sel = {"blade": "plains.ore.3", "core": "plains.ore.1", "grip": "plains.hide.0"}
	var r := Forge.make(g, F)
	check(r.has("it") and r.it.forged.has("col") and r.it.forged.col.has("blade") and r.it.forged.col.has("grip"), "a forged sword keeps its materials' colours")
	var plain: Dictionary = r.it.duplicate(true); plain.erase("forged")
	var m1 := Art.weapon_mesh(r.it, Art.weapon_kind(r.it)); var m0 := Art.weapon_mesh(plain, Art.weapon_kind(plain))
	var c1: PackedColorArray = m1.surface_get_arrays(0)[Mesh.ARRAY_COLOR]; var c0: PackedColorArray = m0.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var diff := false
	for i in mini(c1.size(), c0.size()): if not c1[i].is_equal_approx(c0[i]): diff = true; break
	check(diff, "and its model is coloured by them")
	var U = g.forge_ui
	p.mats = {"plains.ore.3": 8, "plains.wood.1": 4, "plains.hide.0": 4, "plains.ore.1": 8}
	U.open(); U.F = F.duplicate(true); U.F.step = 3; await frames(3)
	check(U.pv_box != null and U.pv_box.visible and (U.pv_mi.mesh != null or U.pv_pack != null), "the Forge shows a turning model of what you're making")
	check(U.pv_pack != null and U.pv_pack.find_children("*", "MeshInstance3D", true, false).size() >= 3, "built from the art pack's weapon parts")
	var a0: float = U.pv_mi.get_parent().rotation.y
	await frames(3)
	check(U.pv_mi.get_parent().rotation.y != a0, "and it turns")
	U.close(); await frames(2)
	check(not U.pv_box.visible, "gone when you close the Forge")
	Saves.delete_slot(5)
	print("FORGEMODELTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
